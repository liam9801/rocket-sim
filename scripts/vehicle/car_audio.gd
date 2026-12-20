class_name CarAudio
extends Node
## Procedural engine note, tyre squeal, wind, road hum and rain, synthesised at
## runtime with AudioStreamGenerator so the project needs no audio assets.
##
## Three generator players run at 22.05 kHz mono:
##  - engine: half-order firing pulses (V6 four-stroke) plus intake noise,
##    brightening with throttle and rising with revs, soft-clipped for growl
##  - tyres: airy wind, low road rumble and an FM wobble squeal when the tyres
##    slip at speed
##  - rain: low-passed hiss with a high-passed sparkle layer
## Values are smoothed per block so gear changes and throttle lifts do not click.

const MIX_RATE: float = 22050.0
const ENGINE_BASE_DB: float = -9.0
const TYRES_BASE_DB: float = -19.0
const RAIN_BASE_DB: float = -19.0
const MAX_BLOCK: int = 1024

var _engine: AudioStreamPlayer
var _tyres: AudioStreamPlayer
var _rain: AudioStreamPlayer

# raw targets from the car
var _rpm: float = 850.0
var _throttle: float = 0.0
var _slip: float = 0.0
var _speed: float = 0.0
var _gear: int = 1
var _rain_level: float = 0.0
var _muted: bool = false

# smoothed values
var _s_rpm: float = 850.0
var _s_throttle: float = 0.0
var _s_slip: float = 0.0
var _s_speed: float = 0.0
var _s_rain: float = 0.0

# engine phases: 0.5, 1.0, 1.5, 2.0, 3.0 and 4.0 times the firing frequency
var _e_phase05: float = 0.0
var _e_phase10: float = 0.0
var _e_phase15: float = 0.0
var _e_phase20: float = 0.0
var _e_phase30: float = 0.0
var _e_phase40: float = 0.0
var _e_lope_phase: float = 0.0
var _e_noise_lp: float = 0.0

# tyre / wind / rain filter state
var _t_phase: float = 0.0
var _t_lfo_phase: float = 0.0
var _t_wind_lp: float = 0.0
var _t_wind_lp2: float = 0.0
var _t_road_lp: float = 0.0
var _t_noise_lp: float = 0.0
var _rain_lp1: float = 0.0
var _rain_lp2: float = 0.0
var _rain_hp: float = 0.0


func _ready() -> void:
	_engine = _make_player(0.14, ENGINE_BASE_DB, MIX_RATE)
	_tyres = _make_player(0.14, TYRES_BASE_DB, MIX_RATE)
	_rain = _make_player(0.20, RAIN_BASE_DB, MIX_RATE)


func _make_player(buffer: float, volume_db: float, mix_rate: float) -> AudioStreamPlayer:
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	var generator: AudioStreamGenerator = AudioStreamGenerator.new()
	generator.mix_rate = mix_rate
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
	if _engine == null:
		return
	var engine_playback: AudioStreamGeneratorPlayback = _engine.get_stream_playback() as AudioStreamGeneratorPlayback
	if engine_playback == null:
		return
	var frames: int = mini(engine_playback.get_frames_available(), MAX_BLOCK)
	if frames <= 0:
		return
	var block_dt: float = float(frames) / MIX_RATE
	var smooth: float = 1.0 - exp(-10.0 * block_dt)
	_s_rpm = lerpf(_s_rpm, clampf(_rpm, 600.0, 7800.0), smooth)
	_s_throttle = lerpf(_s_throttle, clampf(_throttle, 0.0, 1.0), smooth)
	_s_slip = lerpf(_s_slip, clampf(_slip, 0.0, 1.5), smooth)
	_s_speed = lerpf(_s_speed, maxf(_speed, 0.0), smooth)
	_s_rain = lerpf(_s_rain, _rain_level, 1.0 - exp(-3.0 * block_dt))
	if _s_slip < 0.002:
		_s_slip = 0.0
	if _s_throttle < 0.002:
		_s_throttle = 0.0
	_fill_engine(engine_playback, frames)
	_fill_tyres(frames)
	_fill_rain(frames)


## Engine: firing frequency = rpm / 60 * 3 for a four-stroke six cylinder.
func _fill_engine(playback: AudioStreamGeneratorPlayback, frames: int) -> void:
	var rpm: float = _s_rpm
	var throttle: float = _s_throttle
	var rpm_n: float = clampf((rpm - 650.0) / 6800.0, 0.0, 1.0)
	var fire_hz: float = maxf(rpm / 60.0 * 3.0, 14.0)
	var step: float = fire_hz / MIX_RATE
	var idle_lope: float = 1.0 - smoothstep(0.0, 0.28, rpm_n)
	# volume grows with throttle and revs; off-throttle still gives engine braking rumble
	var volume: float = 0.34 + 0.44 * throttle + 0.18 * rpm_n
	# harmonic weights: lumpy idle, brighter exhaust as the throttle opens
	var a05: float = 0.20 + 0.16 * idle_lope
	var a10: float = 0.60 - 0.16 * throttle
	var a15: float = 0.22 + 0.14 * throttle + 0.06 * idle_lope
	var a20: float = 0.26 + 0.12 * throttle
	var a30: float = 0.10 + 0.20 * throttle + 0.06 * rpm_n
	var a40: float = 0.03 + 0.17 * throttle + 0.05 * rpm_n
	var noise_gain: float = 0.10 + 0.62 * throttle + 0.10 * rpm_n
	var lope_inc: float = (4.2 + 7.0 * rpm_n) / MIX_RATE
	# phase-modulation depth gives the exhaust note some organic movement
	var fm_depth: float = 0.25 + 0.35 * throttle
	var p05: float = _e_phase05
	var p10: float = _e_phase10
	var p15: float = _e_phase15
	var p20: float = _e_phase20
	var p30: float = _e_phase30
	var p40: float = _e_phase40
	var lope: float = _e_lope_phase
	var nlp: float = _e_noise_lp
	for i in range(frames):
		p05 += step * 0.5
		if p05 >= 1.0:
			p05 -= 1.0
		p10 += step
		if p10 >= 1.0:
			p10 -= 1.0
		p15 += step * 1.5
		if p15 >= 1.0:
			p15 -= 1.0
		p20 += step * 2.0
		if p20 >= 1.0:
			p20 -= 1.0
		p30 += step * 3.0
		if p30 >= 1.0:
			p30 -= 1.0
		p40 += step * 4.0
		if p40 >= 1.0:
			p40 -= 1.0
		lope += lope_inc
		if lope >= 1.0:
			lope -= 1.0
		var lope_wave: float = sin(lope * TAU)
		var retime: float = sin(p05 * TAU) * fm_depth * idle_lope
		var g: float = sin(p05 * TAU + retime) * a05
		g += sin(p10 * TAU + retime * 0.5) * a10
		g += sin(p15 * TAU) * a15
		g += sin(p20 * TAU + retime * 0.3) * a20
		g += sin(p30 * TAU) * a30
		g += sin(p40 * TAU) * a40
		# lumpy idle wobble and a slow combustion breathing
		g *= 1.0 + 0.05 * idle_lope * lope_wave + 0.03 * sin(p05 * TAU)
		# intake / exhaust turbulence, low-passed white noise riding the throttle
		var white: float = randf() * 2.0 - 1.0
		nlp = lerpf(nlp, white, 0.42)
		var noise_mod: float = 0.7 + 0.3 * sin(p10 * TAU) if throttle > 0.05 else 0.6
		g += nlp * noise_gain * noise_mod
		# soft clip for a rougher exhaust growl (no hard digital clipping)
		g = g / (1.0 + absf(g) * 0.55)
		var sample: float = clampf(g * volume * 0.46, -1.0, 1.0)
		if not _muted:
			playback.push_frame(Vector2(sample, sample))
	_e_phase05 = p05
	_e_phase10 = p10
	_e_phase15 = p15
	_e_phase20 = p20
	_e_phase30 = p30
	_e_phase40 = p40
	_e_lope_phase = lope
	_e_noise_lp = nlp


## Tyres, wind and road: wind rises with speed squared, road rumble is low
## passed, and a vibrato squeal appears when slip is high at speed.
func _fill_tyres(frames: int) -> void:
	if _tyres == null:
		return
	var playback: AudioStreamGeneratorPlayback = _tyres.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var slip: float = minf(_s_slip, 1.0)
	var speed: float = _s_speed
	var speed_n: float = clampf(speed / 50.0, 0.0, 1.0)
	var wind_amp: float = speed_n * speed_n * 0.34
	var road_amp: float = clampf(speed / 34.0, 0.0, 1.0) * 0.30
	var squeal_amp: float = clampf((slip - 0.10) / 0.50, 0.0, 1.0) * clampf(speed / 11.0, 0.0, 1.0) * 0.62
	var squeal_freq: float = 940.0 + 330.0 * slip + 50.0 * speed_n
	var p: float = _t_phase
	var lfo: float = _t_lfo_phase
	var w1: float = _t_wind_lp
	var w2: float = _t_wind_lp2
	var rl: float = _t_road_lp
	var nl: float = _t_noise_lp
	var step_sq: float = squeal_freq / MIX_RATE
	var step_lfo: float = 27.0 / MIX_RATE
	for i in range(frames):
		var white: float = randf() * 2.0 - 1.0
		# airy wind: difference of two low passes gives a soft band-passed rush
		w1 = lerpf(w1, white, 0.11)
		w2 = lerpf(w2, w1, 0.17)
		var air: float = (w1 - w2) * wind_amp * 2.0
		# low road rumble
		rl = lerpf(rl, white, 0.032)
		var road: float = rl * road_amp * 2.4
		var squeal: float = 0.0
		if squeal_amp > 0.0005:
			lfo += step_lfo
			if lfo >= 1.0:
				lfo -= 1.0
			p += step_sq * (1.0 + 0.038 * sin(lfo * TAU)) / MIX_RATE
			if p >= 1.0:
				p -= 1.0
			nl = lerpf(nl, white, 0.50)
			var tone: float = sin(p * TAU) + 0.34 * sin(p * TAU * 2.01 + 0.3) + 0.15 * sin(p * TAU * 3.03 + 0.7)
			var scrub: float = (nl - rl) * 1.6 + (white - nl) * 0.35
			squeal = (tone * 0.52 + scrub * 0.55) * squeal_amp
		var out: float = clampf((air + road + squeal) * 0.62, -1.0, 1.0)
		playback.push_frame(Vector2(out, out))
	_t_phase = p
	_t_lfo_phase = lfo
	_t_wind_lp = w1
	_t_wind_lp2 = w2
	_t_road_lp = rl
	_t_noise_lp = nl


## Rain: low-passed body plus a high-passed sparkle layer, scaled by wetness.
func _fill_rain(frames: int) -> void:
	if _rain == null:
		return
	var playback: AudioStreamGeneratorPlayback = _rain.get_stream_playback() as AudioStreamGeneratorPlayback
	if playback == null:
		return
	var level: float = _s_rain
	var lp1: float = _rain_lp1
	var lp2: float = _rain_lp2
	var hp: float = _rain_hp
	for i in range(frames):
		var white: float = randf() * 2.0 - 1.0
		lp1 = lerpf(lp1, white, 0.24)
		lp2 = lerpf(lp2, lp1, 0.34)
		hp = lerpf(hp, white, 0.80)
		var sample: float = clampf((lp2 * 0.95 + (white - hp) * 0.22 + lp1 * 0.15) * level * 0.62, -1.0, 1.0)
		playback.push_frame(Vector2(sample, sample))
	_rain_lp1 = lp1
	_rain_lp2 = lp2
	_rain_hp = hp


func _exit_tree() -> void:
	for player: AudioStreamPlayer in [_engine, _tyres, _rain]:
		if player != null:
			player.stop()
			player.stream = null


func set_muted(muted: bool) -> void:
	_muted = muted
	if _engine != null:
		_engine.volume_db = -60.0 if muted else ENGINE_BASE_DB
	if _tyres != null:
		_tyres.volume_db = -60.0 if muted else TYRES_BASE_DB
	if _rain != null:
		_rain.volume_db = -60.0 if muted else RAIN_BASE_DB
