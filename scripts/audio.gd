extends Node
## Music (lo-fi), flower-shop ambience and sound effects.

const SFX := ["water", "harvest", "buy", "plant", "error", "event", "squish", "prestige", "click", "order"]

var music: AudioStreamPlayer
var ambience: AudioStreamPlayer
var pool: Array[AudioStreamPlayer] = []
var streams := {}
var music_vol := 0.7
var sfx_vol := 0.8
var ambience_vol := 0.5


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = _make_loop("res://assets/audio/music_lofi.wav")
	ambience = _make_loop("res://assets/audio/ambience_shop.wav")
	for n in SFX:
		var s = load("res://assets/audio/sfx_%s.wav" % n)
		if s:
			streams[n] = s
	for i in 8:
		var p := AudioStreamPlayer.new()
		add_child(p)
		pool.append(p)
	apply_volumes()


func _make_loop(path: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = load(path)
	add_child(p)
	p.finished.connect(p.play)
	return p


func start_background() -> void:
	if music.stream and not music.playing:
		music.play()
	if ambience.stream and not ambience.playing:
		ambience.play()


func set_volumes(m: float, s: float, a: float) -> void:
	music_vol = m
	sfx_vol = s
	ambience_vol = a
	apply_volumes()


func apply_volumes() -> void:
	music.volume_db = _db(music_vol) - 4.0
	ambience.volume_db = _db(ambience_vol) - 10.0
	music.stream_paused = music_vol <= 0.01
	ambience.stream_paused = ambience_vol <= 0.01


func _db(v: float) -> float:
	return linear_to_db(maxf(0.0001, v))


func play(name: String, pitch_jitter := 0.06, volume := 1.0) -> void:
	if sfx_vol <= 0.01 or not streams.has(name):
		return
	for p in pool:
		if not p.playing:
			p.stream = streams[name]
			p.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
			p.volume_db = _db(sfx_vol * volume) - 6.0
			p.play()
			return
