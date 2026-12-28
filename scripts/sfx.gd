class_name Sfx
extends Node
# Plays the sounds in audio/ and loops the songs in music/. Names without a file there stay silent.

const MENU_SONG := "character_selection"
# In dB. The songs were mastered differently; this makes them about equally loud.
const SONGS := {"character_selection": -6.0, "free_software_song": -13.0, "urban_battle": -9.0, "heavy_boss_battle": -9.0,
	"heat_battle": -9.0, "hard_battle": -8.5, "cynic_battle": -10.0, "heavy_battle": -9.0}

# The same file, but quieter and higher: [file, dB, pitch]. Up to 8 of these come within a second.
const SMALL := {"small_explosion": ["explosion", -20.0, 1.35]}

var music := AudioStreamPlayer.new()
var pool := []
var playing := ""
var music_volume := 8     # 0 to 10
var effects_volume := 8

func _ready() -> void:
	for b in ["Music", "Effects"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
	music.bus = "Music"
	add_child(music)
	for i in 10:
		var p := AudioStreamPlayer.new()
		p.bus = "Effects"
		add_child(p)
		pool.append(p)
	set_music(music_volume)
	set_effects(effects_volume)

func set_music(v: int) -> void:
	music_volume = clampi(v, 0, 10)
	loud("Music", music_volume)

func set_effects(v: int) -> void:
	effects_volume = clampi(v, 0, 10)
	loud("Effects", effects_volume)

func set_volume(v: int) -> void:   # both
	set_music(v)
	set_effects(v)

func loud(bus: String, v: int) -> void:
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(v / 10.0, 0.0001)))

static func has(id: String) -> bool:
	return ResourceLoader.exists("res://audio/%s.wav" % id)

func play(id: String) -> void:
	var as_file: Array = SMALL.get(id, [id, 0.0, 1.0])
	if not has(as_file[0]):
		return
	for p in pool:
		if not p.playing:
			p.stream = load("res://audio/%s.wav" % as_file[0])
			p.volume_db = as_file[1]
			p.pitch_scale = randf_range(0.94, 1.06) if id in ["hit", "heavy", "block", "whoosh", "jump", "land"] else as_file[2]
			p.play()
			return

static func has_song(id: String) -> bool:
	return ResourceLoader.exists("res://music/%s.ogg" % id)

func song(id: String) -> void:
	if playing == id:
		return
	playing = id
	if not has_song(id):
		music.stop()
		return
	var s: AudioStreamOggVorbis = load("res://music/%s.ogg" % id)
	s.loop = true
	music.stream = s
	music.volume_db = SONGS.get(id, -9.0)
	music.play()
