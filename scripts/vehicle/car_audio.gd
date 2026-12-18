class_name CarAudio
extends Node
## Procedural engine note, tyre squeal, wind and rain, synthesised at runtime
## with AudioStreamGenerator so the project needs no audio assets.

const MIX_RATE: float = 16000.0

var _engine: AudioStreamPlayer
var _tyres: AudioStreamPlayer
var _rain: AudioStreamPlayer

var _engine_phase: float = 0.0
var _harmonic_phase: float = 0.0
var _third_phase: float = 0.0
var _sub_phase: float = 0.0
var _tyre_phase: float = 0.0
var _rpm: float = 850.0
var _throttle: float = 0.0
var _slip: float = 0.0
var _speed: float = 0.0
var _gear: int = 1
var _muted: bool = false
var _rain_level: float = 0.0
var _rain_filter: float = 0.0
var _rain_filter2: float = 0.0


func _ready() -> void:
	_engine = _make_player(0.12, -10.0)
	_tyres = _make_player(0.12, -22.0)
	_rain = _make_player(0.15, -20.0)


func _make_player(buffer: float, volume_db: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	var generator: AudioStreamGenerator = AudioStreamGenerator.new()
	generator.mix_rate = MIX_RATE
	generator.buffer_length = buffer
	player.stream = generator
	player.volume_db = volume_db
	add_child(player)
	player.play()
	return player


func update_audio(rpm: float, throttle: float, slip: float, speed: float, gear: int) -> void:
	_rpm = rpm
	_throttle = throttle
	_slip = slip
	_speed = speed
	_gear = gear


func set_rain(amount: float) -> void:
	_rain_level = clampf(amount, 0.0, 1.0)


func _process(_delta: float) -> void:
	var engine_playback: AudioStreamGeneratorPlayback = _engine.get_stream_playback() as AudioStreamGeneratorPlayback
	if engine_playback == null:
		return
	var frames: int = mini(engine_playback.get_frames_available(), 1024)
	if frames <= 0:
		return
	# firing frequency of a four-stroke six cylinder engine
	var frequency: float = maxf(_rpm / 60.0 * 3.0, 16.0)
	var phase_step: float = frequency / MIX_RATE
	var volume: float = (0.16 + 0.52 * _throttle) * (0.50 + 0.50 * clampf(_rpm / 7200.0, 0.0, 1.0))
	var tyre_volume: float = clampf(_slip, 0.0, 1.0) * clampf(_speed / 22.0, 0.0, 1.0) * 0.35

	for i in range(frames):
		_engine_phase = fposmod(_engine_phase + phase_step, 1.0)
		_harmonic_phase = fposmod(_harmonic_phase + phase_step * 2.01, 1.0)
		_third_phase = fposmod(_third_phase + phase_step * 3.0, 1.0)
		_sub_phase = fposmod(_sub_phase + phase_step * 0.5, 1.0)
		var fundamental: float = sin(_engine_phase * TAU) * 0.55
		var second: float = sin(_harmonic_phase * TAU) * 0.30
		var third: float = sin(_third_phase * TAU) * 0.14
		var sub: float = sin(_sub_phase * TAU) * 0.22
		var grit: float = (randf() * 2.0 - 1.0) * (0.05 + 0.10 * _throttle)
		var sample: float = clampf((fundamental + second + third + sub + grit) * volume * 0.45, -1.0, 1.0)
		if not _muted:
			engine_playback.push_frame(Vector2(sample, sample))

	var tyre_playback: AudioStreamGeneratorPlayback = _tyres.get_stream_playback() as AudioStreamGeneratorPlayback
	if tyre_playback != null:
		var tyre_frames: int = mini(tyre_playback.get_frames_available(), frames)
		for i in range(tyre_frames):
			_tyre_phase = fposmod(_tyre_phase + 1150.0 / MIX_RATE, 1.0)
			var squeal: float = sin(_tyre_phase * TAU) * 0.4 + (randf() * 2.0 - 1.0) * 0.25
			var wind: float = (randf() * 2.0 - 1.0) * clampf(_speed / 60.0, 0.0, 1.0) * 0.12
			var out: float = (squeal * tyre_volume + wind) * 0.5
			tyre_playback.push_frame(Vector2(out, out))

	var rain_playback: AudioStreamGeneratorPlayback = _rain.get_stream_playback() as AudioStreamGeneratorPlayback
	if rain_playback != null:
		var rain_frames: int = mini(rain_playback.get_frames_available(), frames)
		for i in range(rain_frames):
			var white: float = randf() * 2.0 - 1.0
			_rain_filter = lerpf(_rain_filter, white, 0.22)
			_rain_filter2 = lerpf(_rain_filter2, _rain_filter, 0.35)
			var rain_sample: float = _rain_filter2 * _rain_level * 0.55
			rain_playback.push_frame(Vector2(rain_sample, rain_sample))


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _tyres, _rain]:
		if player != null:
			player.stop()
			player.stream = null


func set_muted(muted: bool) -> void:
	_muted = muted
	if _engine != null:
		_engine.volume_db = -60.0 if muted else -10.0
	if _tyres != null:
		_tyres.volume_db = -60.0 if muted else -22.0
	if _rain != null:
		_rain.volume_db = -60.0 if muted else -20.0
