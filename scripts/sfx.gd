class_name Sfx
extends Node
# Plays the sounds in audio/ and loops the songs in music/. Names without a file there stay silent:
# the generated sounds are switched off for now and wait in unused/audio/.

const MENU_SONG := "character_selection"
# In dB. The songs were mastered differently; this makes them about equally loud.
const SONGS := {"character_selection": -6.0, "free_software_song": -13.0, "urban_battle": -9.0, "heavy_boss_battle": -9.0,
	"heat_battle": -9.0, "hard_battle": -8.5, "cynic_battle": -10.0, "heavy_battle": -9.0}

var music := AudioStreamPlayer.new()
var pool := []
var playing := ""
var volume := 8   # 0 to 10, applies to everything

func _ready() -> void:
	add_child(music)
	for i in 10:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	set_volume(volume)

func set_volume(v: int) -> void:
	volume = clampi(v, 0, 10)
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume / 10.0, 0.0001)))

static func has(id: String) -> bool:
	return ResourceLoader.exists("res://audio/%s.wav" % id)

func play(id: String) -> void:
	if not has(id):
		return
	for p in pool:
		if not p.playing:
			p.stream = load("res://audio/%s.wav" % id)
			p.pitch_scale = randf_range(0.94, 1.06) if id in ["hit", "heavy", "block", "whoosh", "jump", "land"] else 1.0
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
