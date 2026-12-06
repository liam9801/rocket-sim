class_name CarAudio
extends Node
## Procedural engine note, tyre squeal and wind, synthesised at runtime with
## AudioStreamGenerator so the project needs no audio assets.

const MIX_RATE: float = 16000.0

var _engine: AudioStreamPlayer
var _tyres: AudioStreamPlayer
var _engine_playback: AudioStreamGeneratorPlayback
var _tyre_playback: AudioStreamGeneratorPlayback

var _engine_phase: float = 0.0
var _harmonic_phase: float = 0.0
var _tyre_phase: float = 0.0
var _rpm: float = 850.0
var _throttle: float = 0.0
var _slip: float = 0.0
var _speed: float = 0.0
var _gear: int = 1
var _muted: bool = false


func _ready() -> void:
	_engine = _make_player(0.12, -10.0)
	_engine_playback = _engine.get_stream_playback() as AudioStreamGeneratorPlayback
	_tyres = _make_player(0.12, -22.0)
	_tyre_playback = _tyres.get_stream_playback() as AudioStreamGeneratorPlayback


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


func _process(_delta: float) -> void:
	if _engine_playback == null:
		return
	var frames: int = mini(_engine_playback.get_frames_available(), 1024)
	if frames <= 0:
		return
	# firing frequency of a four cylinder engine
	var frequency: float = maxf(_rpm / 60.0 * 2.0, 12.0)
	var phase_step: float = frequency / MIX_RATE
	var volume: float = (0.18 + 0.55 * _throttle) * (0.55 + 0.45 * clampf(_rpm / 7200.0, 0.0, 1.0))
	var tyre_volume: float = clampf(_slip, 0.0, 1.0) * clampf(_speed / 22.0, 0.0, 1.0) * 0.35

	for i in range(frames):
		_engine_phase = fposmod(_engine_phase + phase_step, 1.0)
		_harmonic_phase = fposmod(_harmonic_phase + phase_step * 2.02, 1.0)
		var fundamental: float = sin(_engine_phase * TAU)
		var second: float = sin(_harmonic_phase * TAU) * 0.45
		var grit: float = (randf() * 2.0 - 1.0) * 0.10
		var sample: float = (fundamental * 0.6 + second + grit) * volume * 0.5
		if not _muted:
			_engine_playback.push_frame(Vector2(sample, sample))

	if _tyre_playback != null:
		var tyre_frames: int = mini(_tyre_playback.get_frames_available(), frames)
		for i in range(tyre_frames):
			_tyre_phase = fposmod(_tyre_phase + 1150.0 / MIX_RATE, 1.0)
			var squeal: float = sin(_tyre_phase * TAU) * 0.4 + (randf() * 2.0 - 1.0) * 0.25
			var wind: float = (randf() * 2.0 - 1.0) * clampf(_speed / 60.0, 0.0, 1.0) * 0.12
			var out: float = (squeal * tyre_volume + wind) * 0.5
			_tyre_playback.push_frame(Vector2(out, out))


func set_muted(muted: bool) -> void:
	_muted = muted
	if _engine != null:
		_engine.volume_db = -60.0 if muted else -10.0
	if _tyres != null:
		_tyres.volume_db = -60.0 if muted else -22.0
