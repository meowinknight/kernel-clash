class_name Sfx
extends Node
# Plays the sounds in audio/ and loops the music. Names without a file there stay silent:
# the generated sounds are switched off for now and wait in unused/audio/.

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

func song(id: String) -> void:
	if playing == id:
		return
	playing = id
	if not has(id):
		music.stop()
		return
	var s: AudioStreamWAV = load("res://audio/%s.wav" % id)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_begin = 0
	s.loop_end = int(s.get_length() * s.mix_rate)
	music.stream = s
	music.volume_db = -9
	music.play()
