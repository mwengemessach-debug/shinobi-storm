extends Node
## Sound effects and music playback. Autoloaded as `Sfx`.

const SFX_DIR := "res://assets/audio/"
const POOL_SIZE := 14

var muted := false

var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _music: Array[AudioStreamPlayer] = []
var _music_cur := 0
var _music_name := ""
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	for i in POOL_SIZE:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool.append(p)
	for i in 2:
		var m := AudioStreamPlayer.new()
		m.bus = "Music"
		m.volume_db = -60.0
		add_child(m)
		_music.append(m)


func _ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func set_volumes(master: float, music: float, sfx: float) -> void:
	_set_bus("Master", master)
	_set_bus("Music", music)
	_set_bus("SFX", sfx)


func _set_bus(bus_name: String, v: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))
	AudioServer.set_bus_mute(idx, v <= 0.001)


func toggle_mute() -> bool:
	muted = not muted
	var idx := AudioServer.get_bus_index("Master")
	if idx >= 0:
		AudioServer.set_bus_mute(idx, muted)
	return muted


func stream(sound: String) -> AudioStream:
	if not _streams.has(sound):
		var path := SFX_DIR + sound + ".wav"
		var s: AudioStream = null
		if ResourceLoader.exists(path):
			s = load(path)
		_streams[sound] = s
	return _streams[sound]


## Plays a one-shot sound effect with slight random pitch variation.
func play(sound: String, volume_db := 0.0, pitch := 1.0, vary := 0.07) -> void:
	if muted:
		return
	var s := stream(sound)
	if s == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % POOL_SIZE
	p.stream = s
	p.volume_db = volume_db
	p.pitch_scale = maxf(0.1, pitch + randf_range(-vary, vary))
	p.play()


## Crossfades to another music loop. Pass "" to silence the music.
func music(track: String, fade := 0.8) -> void:
	if track == _music_name:
		return
	_music_name = track
	var old := _music[_music_cur]
	_music_cur = 1 - _music_cur
	var cur := _music[_music_cur]
	var s: AudioStream = null
	if track != "":
		s = _music_stream(track)
	if _music_tween != null:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.set_ignore_time_scale(true)
	_music_tween.set_parallel(true)
	_music_tween.tween_property(old, "volume_db", -60.0, fade)
	if s != null:
		cur.stream = s
		cur.volume_db = -40.0
		cur.play()
		_music_tween.tween_property(cur, "volume_db", 0.0, fade)
	_music_tween.chain().tween_callback(old.stop)


func _music_stream(track: String) -> AudioStream:
	var path := SFX_DIR + "music_" + track + ".wav"
	if not ResourceLoader.exists(path):
		return null
	var s: AudioStreamWAV = load(path)
	if s != null:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_begin = 0
		s.loop_end = int(round(s.get_length() * s.mix_rate))
	return s
