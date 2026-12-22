class_name Sfx
extends RefCounted
## Procedural sound bank (gunshots, crashes, punches, door, till, slurp, horn,
## police siren, footsteps, reload clicks and radio squelch). Every sound is generated once at runtime as 16-bit mono WAV and
## cached, so the project ships no audio files.

const RATE: int = 22050

static var _streams: Dictionary = {}


static func stream(kind: String) -> AudioStreamWAV:
	if _streams.has(kind):
		return _streams[kind] as AudioStreamWAV
	var wav: AudioStreamWAV = _build(kind)
	_streams[kind] = wav
	return wav


static func play(parent: Node, kind: String, volume_db: float = -8.0, pitch: float = 1.0) -> AudioStreamPlayer:
	if parent == null or not parent.is_inside_tree():
		return null
	var player: AudioStreamPlayer = AudioStreamPlayer.new()
	player.stream = stream(kind)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()
	return player


static func _build(kind: String) -> AudioStreamWAV:
	match kind:
		"pistol", "smg", "shotgun", "rifle":
			return _build_gun(kind)
		"crash":
			return _build_crash()
		"punch":
			return _build_punch()
		"door":
			return _build_door()
		"cash":
			return _build_cash()
		"slurp":
			return _build_slurp()
		"horn":
			return _build_horn()
		"tram_bell":
			return _build_tram_bell()
		"thump":
			return _build_thump()
		"siren":
			return _build_siren()
		"step":
			return _build_step()
		"reload":
			return _build_reload()
		"shell":
			return _build_shell()
		"tyre":
			return _build_tyre()
		"radio_on":
			return _build_radio_on()
		"radio_off":
			return _build_radio_off()
		"hit":
			return _build_hit()
		"holster":
			return _build_holster()
		"splash":
			return _build_splash()
		"whoosh":
			return _build_whoosh()
		"alarm":
			return _build_alarm()
		"thunder":
			return _build_thunder()
		"gull_cry":
			return _build_gull_cry()
		"pluck":
			return _build_pluck()
		"foghorn":
			return _build_foghorn()
		"church_bell":
			return _build_church_bell()
		"jingle":
			return _build_jingle()
		"music":
			return _build_music()
	return _build_default()


# ---------------------------------------------------------------------------
# Shared helpers
# ---------------------------------------------------------------------------

static func _make_out(duration: float) -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(int(float(RATE) * duration))
	return out


## Normalise to a target peak, convert to 16-bit samples and wrap in a WAV.
static func _finish(samples: PackedFloat32Array, peak: float, loop: bool = false) -> AudioStreamWAV:
	var count: int = samples.size()
	var loudest: float = 0.00001
	for i in range(count):
		var a: float = absf(samples[i])
		if a > loudest:
			loudest = a
	var gain: float = peak / loudest
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	for i in range(count):
		var v: float = samples[i] * gain
		# soft knee keeps hard transients from sounding like digital clipping
		if v > 0.85:
			v = 0.85 + (v - 0.85) * 0.45
		elif v < -0.85:
			v = -0.85 + (v + 0.85) * 0.45
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 31000.0))
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav


static func _add_ping(out: PackedFloat32Array, at: float, amp: float, freq: float, decay: float, second_harmonic: float = 0.0) -> void:
	var count: int = out.size()
	var start: int = maxi(0, int(at * float(RATE)))
	var end: int = mini(count, start + int(decay * 7.0 * float(RATE)) + 8)
	var ph: float = 0.0
	for i in range(start, end):
		var t: float = float(i - start) / float(RATE)
		var env: float = exp(-t / decay) * minf(1.0, t * 1400.0)
		ph += freq / float(RATE)
		var s: float = sin(ph * TAU) + second_harmonic * sin(ph * TAU * 2.01 + 0.4)
		out[i] += s * amp * env


static func _add_click(out: PackedFloat32Array, at: float, amp: float, freq: float, decay: float, rng: RandomNumberGenerator) -> void:
	var count: int = out.size()
	var start: int = maxi(0, int(at * float(RATE)))
	var end: int = mini(count, start + int(decay * 7.0 * float(RATE)) + 8)
	var ph: float = 0.0
	var lp: float = 0.0
	for i in range(start, end):
		var t: float = float(i - start) / float(RATE)
		var env: float = exp(-t / decay) * minf(1.0, t * 1600.0)
		ph += freq / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.5)
		out[i] += (sin(ph * TAU) * 0.55 + (white - lp) * 0.6 + lp * 0.2) * amp * env


# ---------------------------------------------------------------------------
# Gunshots: transient crack + mid body + pitch-dropping thump + noisy tail,
# with a simple feedback echo for an outdoor slap-back.
# ---------------------------------------------------------------------------

static func _build_gun(id: String) -> AudioStreamWAV:
	var duration: float = 0.44
	var crack_amp: float = 1.0
	var crack_decay: float = 0.020
	var body_amp: float = 1.0
	var body_decay: float = 0.055
	var low_from: float = 210.0
	var low_to: float = 72.0
	var low_amp: float = 0.85
	var low_decay: float = 0.070
	var tail_amp: float = 0.40
	var tail_decay: float = 0.14
	var tail_lp: float = 0.11
	var echo_gain: float = 0.26
	var echo_time: float = 0.068
	var zing_amp: float = 0.0
	var zing_from: float = 3600.0
	var pump_t1: float = -1.0
	var pump_t2: float = -1.0
	var peak: float = 0.96
	match id:
		"pistol":
			crack_amp = 1.0
			crack_decay = 0.019
			body_amp = 1.0
			body_decay = 0.055
			low_from = 215.0
			low_to = 74.0
			low_amp = 0.85
			low_decay = 0.068
			tail_amp = 0.38
			tail_decay = 0.150
			echo_gain = 0.25
			echo_time = 0.070
		"smg":
			duration = 0.25
			crack_amp = 1.05
			crack_decay = 0.011
			body_amp = 0.9
			body_decay = 0.030
			low_from = 245.0
			low_to = 92.0
			low_amp = 0.62
			low_decay = 0.044
			tail_amp = 0.22
			tail_decay = 0.075
			tail_lp = 0.18
			echo_gain = 0.16
			echo_time = 0.045
			peak = 0.9
		"shotgun":
			duration = 0.66
			crack_amp = 0.85
			crack_decay = 0.046
			body_amp = 1.25
			body_decay = 0.115
			low_from = 112.0
			low_to = 36.0
			low_amp = 1.15
			low_decay = 0.150
			tail_amp = 0.62
			tail_decay = 0.230
			tail_lp = 0.065
			echo_gain = 0.30
			echo_time = 0.088
			pump_t1 = 0.40
			pump_t2 = 0.52
			peak = 0.98
		"rifle":
			duration = 0.54
			crack_amp = 1.2
			crack_decay = 0.009
			body_amp = 0.95
			body_decay = 0.036
			low_from = 170.0
			low_to = 54.0
			low_amp = 0.9
			low_decay = 0.072
			tail_amp = 0.52
			tail_decay = 0.210
			tail_lp = 0.09
			echo_gain = 0.32
			echo_time = 0.078
			zing_amp = 0.42
			zing_from = 3900.0
			peak = 0.97
	var out: PackedFloat32Array = _make_out(duration)
	var count: int = out.size()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(id) & 0x7fffffff
	var lp_body: float = 0.0
	var lp_body2: float = 0.0
	var lp_tail: float = 0.0
	var lp_crack: float = 0.0
	var lp_zing: float = 0.0
	var phase_low: float = 0.0
	var phase_zing: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		# crack: high-passed noise with a very fast decay
		lp_crack = lerpf(lp_crack, white, 0.30)
		var crack: float = (white - lp_crack) * crack_amp * exp(-t / crack_decay)
		# body: band-ish noise (difference of two low passes)
		lp_body = lerpf(lp_body, white, 0.42)
		lp_body2 = lerpf(lp_body2, lp_body, 0.09)
		var body: float = (lp_body - lp_body2) * body_amp * exp(-t / body_decay) * 2.6
		# low thump sweeping down
		var low_f: float = low_to + (low_from - low_to) * exp(-t / maxf(low_decay * 0.65, 0.005))
		phase_low += low_f / float(RATE)
		var low: float = sin(phase_low * TAU) * low_amp * exp(-t / low_decay) * minf(1.0, t * 2500.0)
		# noisy outdoor tail
		lp_tail = lerpf(lp_tail, white, tail_lp)
		var tail: float = lp_tail * tail_amp * exp(-t / tail_decay) * 2.4
		var s: float = crack + body + low + tail
		if zing_amp > 0.0:
			var zf: float = 650.0 + zing_from * exp(-t / 0.024)
			phase_zing += zf / float(RATE)
			lp_zing = lerpf(lp_zing, white, 0.6)
			s += sin(phase_zing * TAU) * zing_amp * exp(-t / 0.030)
		out[i] = s
	# slap-back echo
	var delay: int = maxi(1, int(echo_time * float(RATE)))
	for i in range(delay, count):
		out[i] += out[i - delay] * echo_gain * 0.55
	if pump_t1 > 0.0:
		_add_click(out, pump_t1, 0.30, 760.0, 0.014, rng)
		_add_click(out, pump_t1 + 0.035, 0.22, 1900.0, 0.010, rng)
	if pump_t2 > 0.0:
		_add_click(out, pump_t2, 0.26, 620.0, 0.016, rng)
		_add_click(out, pump_t2 + 0.03, 0.24, 2300.0, 0.009, rng)
	return _finish(out, peak)


# ---------------------------------------------------------------------------
# Crash: low impact boom, metallic crunch, body rumble and glass tinkle.
# ---------------------------------------------------------------------------

static func _build_crash() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.68)
	var count: int = out.size()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x0c4a51
	var lp_crunch: float = 0.0
	var lp_crunch2: float = 0.0
	var lp_rumble: float = 0.0
	var gate: float = 0.5
	var phase_low: float = 0.0
	var phase_metal: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		# impact boom
		var lf: float = 34.0 + 62.0 * exp(-t / 0.060)
		phase_low += lf / float(RATE)
		var boom: float = sin(phase_low * TAU) * 1.0 * exp(-t / 0.095) * minf(1.0, t * 1800.0)
		# crunch: band noise whose level flutters like tearing metal
		lp_crunch = lerpf(lp_crunch, white, 0.46)
		lp_crunch2 = lerpf(lp_crunch2, lp_crunch, 0.11)
		gate = lerpf(gate, absf(rng.randf() * 2.0 - 1.0), 0.035)
		var crunch: float = (lp_crunch - lp_crunch2) * (0.35 + 1.3 * gate) * exp(-t / 0.085) * 2.4
		# body rumble
		lp_rumble = lerpf(lp_rumble, white, 0.045)
		var rumble: float = lp_rumble * 2.8 * exp(-t / 0.24)
		# metal groan partials
		phase_metal += (430.0 - 90.0 * t) / float(RATE)
		var metal: float = (sin(phase_metal * TAU) + 0.5 * sin(phase_metal * TAU * 2.37)) * 0.22 * exp(-t / 0.15)
		# first-contact click
		var snap: float = white * 0.7 * exp(-t / 0.0045)
		out[i] = boom + crunch + rumble + metal + snap
	# glass tinkle scattered through the first quarter second
	for k in range(11):
		var at: float = rng.randf_range(0.025, 0.26)
		var f: float = rng.randf_range(1750.0, 4900.0)
		var d: float = rng.randf_range(0.022, 0.060)
		_add_ping(out, at, rng.randf_range(0.10, 0.26), f, d, 0.25)
	for k in range(3):
		_add_ping(out, rng.randf_range(0.01, 0.07), 0.20, rng.randf_range(520.0, 1250.0), 0.09, 0.5)
	return _finish(out, 0.93)


# ---------------------------------------------------------------------------
# Small foley sounds
# ---------------------------------------------------------------------------

static func _build_punch() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.17)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x9911
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.22)
		phase += (58.0 + 70.0 * exp(-t / 0.035)) / float(RATE)
		var body: float = sin(phase * TAU) * exp(-t / 0.055) * minf(1.0, t * 2200.0)
		var slap: float = lp * 2.2 * exp(-t / 0.024) + white * 0.25 * exp(-t / 0.007)
		out[i] = body * 0.95 + slap
	return _finish(out, 0.82)


static func _build_door() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.36)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4401
	var lp: float = 0.0
	var phase: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.10)
		phase += (52.0 + 34.0 * exp(-t / 0.04)) / float(RATE)
		var thud: float = sin(phase * TAU) * exp(-t / 0.066) * minf(1.0, t * 1500.0)
		var wood: float = lp * 2.4 * exp(-t / 0.055)
		out[i] = thud * 0.9 + wood * 0.7 + white * 0.3 * exp(-t / 0.006)
	_add_click(out, 0.035, 0.35, 1150.0, 0.012, rng)
	_add_click(out, 0.23, 0.42, 780.0, 0.016, rng)
	return _finish(out, 0.72)


static func _build_cash() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.52)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0xca54
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.5)
		lp2 = lerpf(lp2, lp, 0.2)
		# till drawer sliding out, then the clunk of it stopping
		var slide_env: float = 0.0
		if t < 0.11:
			slide_env = sin(clampf(t / 0.11, 0.0, 1.0) * PI) * 0.34
		var slide: float = (lp - lp2) * slide_env * 2.2
		var clunk: float = sin(TAU * 64.0 * t) * exp(-maxf(t - 0.09, 0.0) / 0.035) * (1.0 if t >= 0.09 else 0.0) * 0.6
		out[i] = slide + clunk
	# bright register bell: two pings a few tens of ms apart, with shimmer
	_add_ping(out, 0.105, 0.55, 2093.0, 0.16, 0.42)
	_add_ping(out, 0.118, 0.32, 3136.0, 0.12, 0.30)
	_add_ping(out, 0.135, 0.26, 4186.0, 0.09, 0.0)
	_add_click(out, 0.10, 0.35, 880.0, 0.012, rng)
	return _finish(out, 0.74)


static func _build_slurp() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.52)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x51a2
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.52
		var env: float = sin(clampf(u, 0.0, 1.0) * PI)
		var gurgle: float = 0.55 + 0.45 * sin(t * 44.0 + sin(t * 17.0) * 1.5)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.35 + 0.25 * gurgle)
		lp2 = lerpf(lp2, lp, 0.25)
		phase += (230.0 + 190.0 * gurgle + 240.0 * u) / float(RATE)
		var tone: float = sin(phase * TAU) * 0.42 + sin(phase * TAU * 2.02) * 0.14
		var bubbles: float = (lp - lp2) * 2.4 * gurgle + lp * 0.5
		out[i] = (tone + bubbles) * env
	# last little straw pop
	_add_ping(out, 0.47, 0.35, 520.0, 0.02, 0.3)
	return _finish(out, 0.6)


static func _build_horn() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.52)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4011
	var p1: float = 0.0
	var p2: float = 0.0
	var p3: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var env: float = minf(1.0, t * 55.0) * minf(1.0, (0.52 - t) * 16.0)
		var vib: float = 1.0 + 0.002 * sin(t * 38.0)
		p1 += 392.0 * vib / float(RATE)
		p2 += 494.0 * vib / float(RATE)
		p3 += 587.0 * vib / float(RATE)
		var a: float = sin(p1 * TAU) + 0.42 * sin(p1 * TAU * 2.0) + 0.24 * sin(p1 * TAU * 3.0) + 0.10 * sin(p1 * TAU * 4.0)
		var b: float = sin(p2 * TAU) + 0.42 * sin(p2 * TAU * 2.0) + 0.24 * sin(p2 * TAU * 3.0) + 0.10 * sin(p2 * TAU * 4.0)
		var c: float = sin(p3 * TAU) * 0.3
		var grit: float = (rng.randf() * 2.0 - 1.0) * 0.04
		out[i] = (a * 0.5 + b * 0.42 + c + grit) * env
	return _finish(out, 0.82)


static func _build_tram_bell() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.85)
	# Melbourne tram bell: a bright double ding with metallic partials.
	_add_ping(out, 0.02, 0.85, 1568.0, 0.34, 0.45)
	_add_ping(out, 0.02, 0.38, 2637.0, 0.20, 0.20)
	_add_ping(out, 0.30, 0.68, 1568.0, 0.34, 0.45)
	_add_ping(out, 0.30, 0.30, 2637.0, 0.20, 0.20)
	return _finish(out, 0.80)


static func _build_thump() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.26)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x7a11
	var phase: float = 0.0
	var lp: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.16)
		phase += (44.0 + 52.0 * exp(-t / 0.045)) / float(RATE)
		var body: float = sin(phase * TAU) * exp(-t / 0.085) * minf(1.0, t * 1800.0)
		out[i] = body + lp * 1.6 * exp(-t / 0.045) + white * 0.3 * exp(-t / 0.008)
	return _finish(out, 0.84)


static func _build_step() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.15)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x57e9
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.30)
		lp2 = lerpf(lp2, lp, 0.20)
		# heel, then toe a few ms later
		var heel: float = exp(-t / 0.018) * minf(1.0, t * 900.0)
		var toe_t: float = t - 0.055
		var toe: float = exp(-toe_t / 0.020) * minf(1.0, toe_t * 900.0) if toe_t > 0.0 else 0.0
		var scuff: float = (lp - lp2) * 1.6 * heel + lp * 0.9 * (heel * 0.7 + toe * 0.5)
		var knock: float = sin(TAU * 135.0 * t) * exp(-t / 0.016) * 0.35
		out[i] = scuff + knock
	return _finish(out, 0.5)


static func _build_reload() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.40)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4e10
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.55)
		lp2 = lerpf(lp2, lp, 0.12)
		# magazine sliding out and back in
		var slide: float = 0.0
		if t > 0.02 and t < 0.11:
			slide = (lp - lp2) * sin((t - 0.02) / 0.09 * PI) * 0.55
		elif t > 0.15 and t < 0.24:
			slide = (lp - lp2) * sin((t - 0.15) / 0.09 * PI) * 0.65
		out[i] = slide
	_add_click(out, 0.015, 0.45, 1500.0, 0.008, rng)
	_add_click(out, 0.175, 0.7, 430.0, 0.018, rng)
	_add_click(out, 0.195, 0.45, 1300.0, 0.009, rng)
	_add_click(out, 0.275, 0.55, 900.0, 0.010, rng)
	_add_click(out, 0.315, 0.65, 1500.0, 0.011, rng)
	return _finish(out, 0.58)


static func _build_shell() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.22)
	_add_ping(out, 0.0, 0.6, 3840.0, 0.040, 0.4)
	_add_ping(out, 0.0, 0.35, 5720.0, 0.028, 0.0)
	_add_ping(out, 0.085, 0.3, 4210.0, 0.026, 0.3)
	_add_ping(out, 0.135, 0.18, 4980.0, 0.020, 0.0)
	return _finish(out, 0.36)


static func _build_tyre() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.42)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x7a2e
	var phase: float = 0.0
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var u: float = t / 0.42
		var env: float = sin(clampf(u, 0.0, 1.0) * PI)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.42)
		lp2 = lerpf(lp2, lp, 0.18)
		var f: float = 1420.0 - 260.0 * u + 60.0 * sin(t * 46.0)
		phase += f / float(RATE)
		var squeal: float = sin(phase * TAU) + 0.30 * sin(phase * TAU * 2.0 + 0.5) + 0.12 * sin(phase * TAU * 3.0)
		out[i] = (squeal * 0.42 + (lp - lp2) * 1.4) * env
	return _finish(out, 0.6)


static func _build_hit() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.14)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4817
	var lp: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.07)
		var tick: float = white * 0.8 * exp(-t / 0.0035) + (white - lp) * 0.5 * exp(-t / 0.015)
		out[i] = tick + lp * 1.6 * exp(-t / 0.035) + sin(TAU * 260.0 * t) * 0.35 * exp(-t / 0.018)
	_add_ping(out, 0.008, 0.22, 2100.0, 0.04, 0.6)
	return _finish(out, 0.78)


static func _build_holster() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.26)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x4015
	_add_click(out, 0.0, 0.5, 1750.0, 0.008, rng)
	_add_click(out, 0.07, 0.65, 520.0, 0.014, rng)
	_add_click(out, 0.16, 0.4, 1250.0, 0.009, rng)
	return _finish(out, 0.5)


## Air rushing past at speed: filtered noise swelling and falling.
static func _build_whoosh() -> AudioStreamWAV:
	var dur: float = 0.35
	var out: PackedFloat32Array = _make_out(dur)
	var lp: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	for i in range(out.size()):
		var t: float = float(i) / float(maxi(out.size(), 1))
		var env: float = sin(t * PI)
		var cutoff: float = lerpf(0.06, 0.45, env)
		lp += cutoff * (rng.randf_range(-1.0, 1.0) - lp)
		out[i] = lp * env
	return _finish(out, 0.5)

## Car alarm: two-tone chirps for a couple of seconds after a steal.
static func _build_alarm() -> AudioStreamWAV:
	var dur: float = 2.4
	var out: PackedFloat32Array = _make_out(dur)
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var cyc: float = fmod(t, 0.30)
		if cyc > 0.18:
			continue
		var chirp_idx: int = int(t / 0.30)
		var freq: float = 1250.0 if chirp_idx % 2 == 0 else 950.0
		var env: float = sin(PI * clampf(cyc / 0.18, 0.0, 1.0))
		var ph: float = fmod(t * freq, 1.0) * TAU
		out[i] = (sin(ph) * 0.7 + sin(ph * 2.0) * 0.3) * env * 0.8
	return _finish(out, 0.7)


## Distant thunder: low-passed noise swelling and rolling off over ~2 s,
## with a deep sine rumble underneath. Synthesised on first use.
static func _build_thunder() -> AudioStreamWAV:
	var dur: float = 2.2
	var out: PackedFloat32Array = _make_out(dur)
	var lp: float = 0.0
	var lp2: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var env: float = clampf(t / 0.12, 0.0, 1.0) * exp(-t * 1.6)
		lp += 0.08 * (rng.randf_range(-1.0, 1.0) - lp)
		lp2 += 0.02 * (lp - lp2)
		var rumble: float = sin(t * TAU * 41.0) * 0.35 + sin(t * TAU * 27.0 + 1.7) * 0.25
		out[i] = (lp2 * 2.4 + rumble) * env
	return _finish(out, 0.55)


## Distant seagull: three descending peeps with a fast vibrato, the
## classic harbour cry. Synthesised on first use.
static func _build_gull_cry() -> AudioStreamWAV:
	var dur: float = 1.5
	var out: PackedFloat32Array = _make_out(dur)
	var phase: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var cyc: float = fmod(t, 0.5)
		var chirp_t: float = cyc / 0.34
		if chirp_t >= 1.0:
			continue
		var f: float = lerpf(1500.0, 850.0, chirp_t) * (1.0 + 0.06 * sin(t * 40.0))
		phase += TAU * f / float(RATE)
		var env: float = sin(chirp_t * PI)
		out[i] = (sin(phase) * 0.7 + sin(phase * 2.0) * 0.2) * env * (1.0 - t / dur * 0.3)
	return _finish(out, 0.4)


## One plucked guitar note (pitch-shifted per note by the caller):
## a bright attack decaying over half a second.
static func _build_pluck() -> AudioStreamWAV:
	var dur: float = 0.5
	var out: PackedFloat32Array = _make_out(dur)
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var env: float = exp(-t * 9.0)
		var v: float = sin(t * TAU * 220.0) * 0.75 + sin(t * TAU * 440.0) * 0.30 + sin(t * TAU * 660.0) * 0.12
		out[i] = v * env * clampf(t / 0.004, 0.0, 1.0)
	return _finish(out, 0.5)


## Harbour foghorn: two low saws a fifth apart, swelling in and out
## over about three seconds. Synthesised on first use.
static func _build_foghorn() -> AudioStreamWAV:
	var dur: float = 3.0
	var out: PackedFloat32Array = _make_out(dur)
	var lp: float = 0.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 60606
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var env: float = sin(clampf(t / dur, 0.0, 1.0) * PI)
		env = env * env
		var v: float = sin(t * TAU * 98.0) * 0.6 + sin(t * TAU * 147.0) * 0.5 + sin(t * TAU * 196.0) * 0.25
		lp += 0.18 * (v - lp)
		out[i] = (lp + rng.randf_range(-1.0, 1.0) * 0.03) * env
	return _finish(out, 0.5)


## Church bell: inharmonic partials over a low fundamental, struck and
## left to die away over a few seconds. Synthesised on first use.
## Ice-cream van jingle: a music-box arpeggio over ~7 s, bright
## sine notes with a soft harmonic and a quick decay per note.
static func _build_jingle() -> AudioStreamWAV:
	var dur: float = 7.2
	var out: PackedFloat32Array = _make_out(dur)
	var notes: Array[float] = [659.3, 783.99, 1046.5, 783.99, 880.0, 659.3, 587.33, 659.3, 783.99, 659.3, 523.25, 587.33, 659.3, 783.99, 1046.5, 987.77, 783.99, 880.0, 659.3]
	var note_dur: float = 0.34
	for n: int in range(notes.size()):
		var f: float = notes[n]
		var start: int = int(float(n) * note_dur * float(RATE))
		var len_s: int = int(0.30 * float(RATE))
		for i in range(len_s):
			var idx: int = start + i
			if idx >= out.size():
				break
			var t: float = float(i) / float(RATE)
			var env: float = exp(-t * 9.0)
			var ph: float = TAU * f * t
			out[idx] += (sin(ph) * 0.75 + sin(ph * 3.0) * 0.18) * env * 0.5
	return _finish(out, 0.5)


static func _build_church_bell() -> AudioStreamWAV:
	var dur: float = 3.0
	var out: PackedFloat32Array = _make_out(dur)
	var partials: Array[float] = [1.0, 2.02, 2.74, 3.76, 5.40]
	var gains: Array[float] = [0.55, 0.35, 0.28, 0.16, 0.07]
	var base_hz: float = 174.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var v: float = 0.0
		for k in range(partials.size()):
			v += sin(t * TAU * base_hz * partials[k] + float(k) * 0.7) * gains[k] * exp(-t * (1.1 + float(k) * 0.7))
		out[i] = v * clampf(t / 0.005, 0.0, 1.0)
	return _finish(out, 0.5)


static func _build_splash() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.55)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x59a5
	var lp: float = 0.0
	var lp2: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var env: float = minf(1.0, t * 180.0) * exp(-t / 0.16)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.34)
		lp2 = lerpf(lp2, lp, 0.08)
		out[i] = ((lp - lp2) * 2.0 + lp * 0.9) * env
	for k in range(5):
		_add_ping(out, rng.randf_range(0.03, 0.2), 0.14, rng.randf_range(420.0, 980.0), 0.025, 0.3)
	return _finish(out, 0.6)


# ---------------------------------------------------------------------------
# Radio: squelch bursts, beeps and a formant-synthesised fallback voice.
# ---------------------------------------------------------------------------

static func _build_radio_on() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.26)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x0a11
	var lp: float = 0.0
	var hp: float = 0.0
	var ph: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		# key-up beep: two short tones
		var beep_env: float = 0.0
		if t < 0.035:
			beep_env = minf(1.0, t * 400.0) * minf(1.0, (0.035 - t) * 300.0)
		elif t > 0.045 and t < 0.075:
			beep_env = minf(1.0, (t - 0.045) * 400.0) * minf(1.0, (0.075 - t) * 300.0)
		ph += 1480.0 / float(RATE)
		var beep: float = sin(ph * TAU) * beep_env * 0.5
		# squelch burst after the beep
		var sq_env: float = 0.0
		if t > 0.075:
			sq_env = exp(-(t - 0.075) / 0.050) * minf(1.0, (t - 0.075) * 500.0)
		lp = lerpf(lp, white, 0.38)
		hp = lerpf(hp, white, 0.9)
		var radio_band: float = (lp - hp) * 2.4 + lp * 0.8
		var crackle: float = 1.0 if rng.randf() > 0.22 else rng.randf_range(-1.2, 1.2)
		out[i] = beep + radio_band * crackle * sq_env * 0.8
	return _finish(out, 0.5)


static func _build_radio_off() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0x0ff1
	var lp: float = 0.0
	var hp: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var white: float = rng.randf() * 2.0 - 1.0
		lp = lerpf(lp, white, 0.40)
		hp = lerpf(hp, white, 0.92)
		var env: float = exp(-t / 0.038) * minf(1.0, t * 900.0)
		var crackle: float = 1.0 if rng.randf() > 0.25 else rng.randf_range(-1.4, 1.4)
		var click: float = white * 0.8 * exp(-t / 0.003)
		out[i] = ((lp - hp) * 2.6 + lp * 0.9) * crackle * env * 0.85 + click
	return _finish(out, 0.48)




static func _build_siren() -> AudioStreamWAV:
	# 3.0 s = two 1.5 s wail sweeps. The mean frequency is 930 Hz, so each
	# sweep holds exactly 1395 cycles: the phase lands back on zero at the loop.
	var duration: float = 3.0
	var out: PackedFloat32Array = _make_out(duration)
	var phase: float = 0.0
	for i in range(out.size()):
		var t: float = float(i) / float(RATE)
		var sweep: float = fposmod(t / 1.5, 1.0)
		var freq: float = 650.0 + 560.0 * (0.5 - 0.5 * cos(sweep * TAU))
		phase += freq / float(RATE)
		# soft horn harmonics from a shaped phase
		var s: float = sin(phase * TAU) * 0.58 + sin(phase * TAU * 2.0) * 0.22 + sin(phase * TAU * 3.0) * 0.12 + sin(phase * TAU * 4.0) * 0.06
		# slow swell so the wail breathes like a real siren rotor
		var swell: float = 0.86 + 0.14 * sin(sweep * TAU * 2.0 + 0.6)
		out[i] = s * swell
	return _finish(out, 0.7, true)


static func _build_default() -> AudioStreamWAV:
	var out: PackedFloat32Array = _make_out(0.12)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 0xdefa
	_add_click(out, 0.0, 0.5, 900.0, 0.012, rng)
	return _finish(out, 0.5)


## Looping in-car music: a laid-back Am7 - Fmaj7 - Cmaj7 - G groove (pad
## chords, soft bass pulse and dusty hats), generated once and looped by the
## WAV stream itself. 16 seconds at 22.05 kHz mono keeps it cheap on iPad.
static func _build_music() -> AudioStreamWAV:
	var duration: float = 16.0
	var out: PackedFloat32Array = _make_out(duration)
	var count: int = out.size()
	# [bass root, pad tone 1, pad tone 2, pad tone 3] per chord.
	var chords: Array = [
		[110.00, 220.00, 261.63, 329.63],
		[87.31, 174.61, 220.00, 329.63],
		[130.81, 196.00, 261.63, 493.88],
		[98.00, 196.00, 246.94, 392.00],
	]
	var seg: float = duration / 4.0
	for i in range(count):
		var t: float = float(i) / float(RATE)
		var si: int = int(t / seg) % 4
		var frac: float = fposmod(t, seg) / seg
		var w_next: float = clampf((frac - 0.82) / 0.18, 0.0, 1.0)
		var w_cur: float = 1.0 - w_next
		var v: float = _chord_pad(chords[si] as Array, t) * w_cur \
			+ _chord_pad(chords[(si + 1) % 4] as Array, t) * w_next
		var bass_now: float = float((chords[si] as Array)[0]) * w_cur \
			+ float((chords[(si + 1) % 4] as Array)[0]) * w_next
		var beat_ph: float = fposmod(t, 0.5) / 0.5
		var bass_env: float = 0.55 + 0.45 * exp(-beat_ph * 3.0)
		v += sin(TAU * bass_now * t) * 0.30 * bass_env
		# Dusty hats: hashed noise bursts on eighth notes, accents off-beat.
		var step_ph: float = fposmod(t, 0.25)
		var step_i: int = int(t / 0.25)
		var hn: float = fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0) - 0.5
		var hat_amp: float = exp(-step_ph * 34.0) * (0.55 if step_i % 2 == 0 else 0.30)
		v += hn * hat_amp * 0.10
		out[i] = v
	return _finish(out, 0.42, true)


static func _chord_pad(freqs: Array, t: float) -> float:
	var sum: float = 0.0
	var sway: float = 0.85 + 0.15 * sin(TAU * 0.07 * t)
	for k in range(1, freqs.size()):
		var f: float = float(freqs[k])
		var amp: float = 0.26 / (1.0 + float(k) * 0.45)
		sum += sin(TAU * f * t + float(k) * 1.7) * amp
	return sum * sway
