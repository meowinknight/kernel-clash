class_name Updater
extends Node
# Looks for a newer release on GitHub and installs it: the version row of the title menu.
# The new files wait in a folder next to the game and only take their places when it restarts or is closed,
# because the running game keeps reading from its own file.

signal changed
signal said(text)

const REPO := "meowinknight/kernel-clash"
const API := "https://api.github.com/repos/" + REPO + "/releases/latest"
const FILES := "https://github.com/" + REPO + "/releases/download/"
const PAGE := "https://github.com/" + REPO + "/releases/latest"
const HEADERS := ["User-Agent: KernelClash", "Accept: application/vnd.github+json"]
const PACKED := {"Linux": "kernel-clash-linux.tar.gz", "Windows": "kernel-clash-windows.zip"}
const GAME := {"Linux": "kernel-clash.x86_64", "Windows": "kernel-clash.exe"}   # in there
const STAGE := ".update"      # the folder for the new files
const OLD := ".old"           # what is added to the name of the game it replaces
const BIGGEST := 600000000    # bytes, unpacked
const AGAIN := 300.0          # seconds until it looks again by itself; GitHub allows 60 an hour
const AGAIN_OFFLINE := 60.0
const SOON := 60.0            # the same when somebody comes back to the title menu

var state := "idle"           # idle, checking, newest, offline, found, loading, unpacking, ready
var found := {}               # {version, url, size, hash}
var exe := OS.get_executable_path()   # asked now: once it is renamed the system gives the new name
var request: HTTPRequest
var thread: Thread
var since := 0.0              # seconds since the last answer
var looking := false          # an answer is on its way

static func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", "0"))

# "v0.10" is newer than "0.9.3.1".
static func newer(a: String, b: String) -> bool:
	var x := a.trim_prefix("v").split(".")
	var y := b.trim_prefix("v").split(".")
	for n in maxi(x.size(), y.size()):
		var p := int(x[n]) if n < x.size() else 0
		var q := int(y[n]) if n < y.size() else 0
		if p != q:
			return p > q
	return false

func _ready() -> void:
	if installed():
		clean(exe)
		check()

# False when it runs from the source code: then there is nothing here that could be replaced.
func installed() -> bool:
	return OS.has_feature("template") and PACKED.has(OS.get_name())

func row() -> String:
	match state:
		"checking": return "Checking for updates..."
		"newest": return "Version %s: newest" % version()
		"offline": return "Version %s: offline" % version()
		"found": return "Update to %s" % found.version
		"loading": return "Downloading: %d%%" % percent()
		"unpacking": return "Unpacking..."
		"ready": return "Restart into %s" % found.version
	return "Version %s" % version()

func waiting() -> bool:
	return state in ["found", "ready"]

func percent() -> int:
	return clampi(int(100.0 * request.get_downloaded_bytes() / maxf(found.size, 1)), 0, 100) if request else 0

func press() -> void:
	match state:
		"idle", "newest", "offline": check()
		"found": load_it()
		"ready": restart()

func turn(to: String, why := "") -> void:
	state = to
	changed.emit()
	if why != "":
		said.emit(why)

func ask(url: String, file := "") -> Array:
	request = HTTPRequest.new()
	request.timeout = 8.0 if file == "" else 0.0
	request.download_file = file
	request.body_size_limit = 2000000 if file == "" else BIGGEST
	add_child(request)
	var answer := [HTTPRequest.RESULT_CANT_CONNECT, 0, [], PackedByteArray()]
	if request.request(url, HEADERS) == OK:
		answer = await request.request_completed
	request.queue_free()
	request = null
	return answer

# quiet: by itself while the game runs. The row only changes when there is something to say.
func check(quiet := false) -> void:
	if not quiet:
		turn("checking")
	if looking:   # the answer to that will do
		return
	looking = true
	var answer := await ask(API)
	looking = false
	since = 0.0
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		if state != "newest":
			turn("offline")
		return
	found = read(answer[3].get_string_from_utf8(), OS.get_name())
	turn("found" if not found.is_empty() and newer(found.version, version()) else "newest")

# What GitHub says about the newest release, or {} when there is nothing for this system.
static func read(text: String, system: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not json.data.get("assets") is Array:
		return {}
	for a in json.data.assets:
		if not a is Dictionary or a.get("name") != PACKED.get(system, ""):
			continue
		var url := str(a.get("browser_download_url", ""))
		var sum := str(a.get("digest", ""))
		if url.begins_with(FILES) and sum.begins_with("sha256:") and sum.length() == 71:
			return {"version": str(json.data.get("tag_name", "")).trim_prefix("v"), "url": url, "size": int(a.get("size", 0)), "hash": sum.trim_prefix("sha256:")}
	return {}

func load_it() -> void:
	if not installed():
		OS.shell_open(PAGE)
		return
	var stage := exe.get_base_dir().path_join(STAGE)
	clean(exe)
	if DirAccess.make_dir_absolute(stage) != OK:
		turn("found", "Can't write to the folder of the game")
		OS.shell_open(PAGE)
		return
	var file := stage.path_join("packed")
	turn("loading")
	var answer := await ask(found.url, file)
	if answer[0] != HTTPRequest.RESULT_SUCCESS or answer[1] != 200:
		clean(exe)
		turn("found", "The download did not finish. Is there still internet?")
		return
	turn("unpacking")
	thread = Thread.new()
	thread.start(unpack.bind(file, stage, found.hash, GAME[OS.get_name()]))
	while thread.is_alive():
		await get_tree().process_frame
	var wrong: String = thread.wait_to_finish()
	thread = null
	if wrong != "":
		clean(exe)
	turn("found" if wrong != "" else "ready", wrong)

func look_again(after: float) -> void:
	if state in ["newest", "offline"] and since >= after and not looking and installed():
		check(true)

func _process(dt: float) -> void:
	since += dt
	look_again(AGAIN if state == "newest" else AGAIN_OFFLINE)
	if state == "loading" and Engine.get_process_frames() % 15 == 0:
		changed.emit()

# Checks the packed file and lays out what is in it, without its outer folder. Returns what went wrong, or "".
static func unpack(file: String, stage: String, sum: String, game: String) -> String:
	if FileAccess.get_sha256(file) != sum:
		return "The download is damaged"
	var all := read_zip(file) if game.ends_with(".exe") else read_tar(file)
	DirAccess.remove_absolute(file)
	if not all.has(game) or all[game].is_empty():
		return "The download is not what it should be"
	for name in all:
		var to := stage.path_join(name)
		DirAccess.make_dir_recursive_absolute(to.get_base_dir())
		var out := FileAccess.open(to, FileAccess.WRITE)
		if out == null or not out.store_buffer(all[name]):
			return "Can't write the new files. Is the disk full?"
		out.close()
		if out.get_error() not in [OK, ERR_FILE_EOF, ERR_UNCONFIGURED] or FileAccess.get_size(to) != all[name].size():
			return "Can't write the new files. Is the disk full?"
	if not game.ends_with(".exe"):
		FileAccess.set_unix_permissions(stage.path_join(game), 0x1ED)   # rwxr-xr-x
	return ""

# The path without the outer folder, or "" when it has no business here.
static func inner(path: String) -> String:
	var parts := path.trim_prefix("./").split("/")
	if parts.size() < 2 or path.contains("\\") or path.contains(":") or parts.has("..") or parts.has("."):
		return ""
	return "/".join(parts.slice(1))

static func read_zip(file: String) -> Dictionary:
	var all := {}
	var zip := ZIPReader.new()
	if zip.open(file) != OK:
		return all
	for path in zip.get_files():
		var name := inner(path)
		if name != "" and not name.ends_with("/"):
			all[name] = zip.read_file(path)
	zip.close()
	return all

static func read_tar(file: String) -> Dictionary:
	var all := {}
	var packed := FileAccess.get_file_as_bytes(file)
	if packed.size() < 20 or packed[0] != 0x1F or packed[1] != 0x8B:
		return all
	var data := packed.decompress_dynamic(BIGGEST, FileAccess.COMPRESSION_GZIP)
	var at := 0
	while at + 512 <= data.size() and data[at] != 0:
		var path := data.slice(at, at + 100).get_string_from_utf8()
		var size := data.slice(at + 124, at + 135).get_string_from_ascii()
		var bytes := 0
		for c in size.strip_edges():
			bytes = bytes * 8 + int(c)
		var name := inner(path)
		if name != "" and data[at + 156] in [0, 48] and at + 512 + bytes <= data.size():   # an ordinary file
			all[name] = data.slice(at + 512, at + 512 + bytes)
		at += 512 + (bytes + 511) / 512 * 512
	return all

# Puts the new files in place. The old game keeps running under another name until it ends.
static func install(game: String, packed_name: String) -> bool:
	var home := game.get_base_dir()
	var stage := home.path_join(STAGE)
	var fresh := stage.path_join(packed_name)
	if not FileAccess.file_exists(fresh):
		return false
	if FileAccess.file_exists(game + OLD):
		DirAccess.remove_absolute(game + OLD)
	if DirAccess.rename_absolute(game, game + OLD) != OK:
		return false
	if DirAccess.rename_absolute(fresh, game) != OK:
		DirAccess.rename_absolute(game + OLD, game)
		return false
	for name in listed(stage):   # the texts that come with it
		DirAccess.make_dir_recursive_absolute(home.path_join(name).get_base_dir())
		DirAccess.rename_absolute(stage.path_join(name), home.path_join(name))
	return true

static func listed(dir: String, under := "") -> Array:
	var all := []
	for f in DirAccess.get_files_at(dir.path_join(under)):
		all.append(under.path_join(f))
	for d in DirAccess.get_directories_at(dir.path_join(under)):
		all.append_array(listed(dir, under.path_join(d)))
	return all

# Removes what an update left behind: only its own folder and the game it replaced.
static func clean(game: String) -> void:
	if FileAccess.file_exists(game + OLD) and FileAccess.file_exists(game):
		DirAccess.remove_absolute(game + OLD)
	var stage := game.get_base_dir().path_join(STAGE)
	if DirAccess.dir_exists_absolute(stage):
		for name in listed(stage):
			DirAccess.remove_absolute(stage.path_join(name))
		for d in DirAccess.get_directories_at(stage):
			DirAccess.remove_absolute(stage.path_join(d))
		DirAccess.remove_absolute(stage)

func restart() -> void:
	if not install(exe, GAME[OS.get_name()]):
		turn("ready", "Can't replace the game. Is it open twice?")
		return
	turn("done")
	OS.create_process(exe, OS.get_cmdline_args())
	get_tree().quit()

func _exit_tree() -> void:
	if thread:
		thread.wait_to_finish()
	if state == "ready":   # closed instead of restarted
		install(exe, GAME[OS.get_name()])
