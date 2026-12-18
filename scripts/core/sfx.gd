class_name Sfx
extends RefCounted
## Tiny procedural sound bank (gunshots, crashes, punches, door, till, slurp,
## police siren). Generated once at runtime as 16-bit mono WAV, then cached.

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
	var rate: int = 22050
	var loop: bool = kind == "siren"
	var duration: float = 1.6 if loop else 0.25
	match kind:
		"crash": duration = 0.46
		"shotgun": duration = 0.52
		"rifle": duration = 0.22
		"smg": duration = 0.16
		"pistol": duration = 0.24
		"punch": duration = 0.13
		"door": duration = 0.30
		"cash": duration = 0.34
		"slurp": duration = 0.48
		"horn": duration = 0.5
		"thump": duration = 0.22
	var count: int = int(float(rate) * duration)
	var data: PackedByteArray = PackedByteArray()
	data.resize(count * 2)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var phase: float = 0.0
	for i in range(count):
		var t: float = float(i) / float(rate)
		var s: float = 0.0
		match kind:
			"crash":
				var env: float = exp(-t * 11.0)
				var thump: float = sin(TAU * 62.0 * t) * exp(-t * 16.0) * 0.85
				var crunch: float = rng.randf_range(-1.0, 1.0) * exp(-t * 26.0) * 0.55
				var metal: float = sin(TAU * 410.0 * t + 2.0) * exp(-t * 32.0) * 0.3
				s = thump + crunch + metal
			"shotgun":
				s = (rng.randf_range(-1.0, 1.0) * exp(-t * 12.0) * 0.9) + sin(TAU * 78.0 * t) * exp(-t * 9.0) * 0.8
			"rifle":
				s = (rng.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.8) + sin(TAU * 150.0 * t) * exp(-t * 22.0) * 0.55
			"pistol":
				s = (rng.randf_range(-1.0, 1.0) * exp(-t * 19.0) * 0.7) + sin(TAU * 125.0 * t) * exp(-t * 19.0) * 0.6
			"smg":
				s = (rng.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.65) + sin(TAU * 185.0 * t) * exp(-t * 30.0) * 0.55
			"punch":
				s = sin(TAU * 95.0 * t) * exp(-t * 26.0) * 0.7 + rng.randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.4
			"door":
				s = sin(TAU * 70.0 * t) * exp(-t * 18.0) * 0.6 + rng.randf_range(-1.0, 1.0) * exp(-t * 30.0) * 0.22
			"cash":
				var beep: float = 1250.0 if t < 0.12 else 1720.0
				s = sin(TAU * beep * t) * exp(-fmod(t, 0.16) * 14.0) * 0.45
			"slurp":
				var env2: float = sin(clampf(t / duration, 0.0, 1.0) * PI)
				phase += (420.0 + 520.0 * sin(t * 21.0)) / float(rate)
				s = (sin(TAU * phase) * 0.35 + rng.randf_range(-1.0, 1.0) * 0.25) * env2
			"horn":
				s = (sin(TAU * 392.0 * t) + sin(TAU * 494.0 * t) * 0.7) * 0.35 * minf(1.0, t * 30.0) * minf(1.0, (duration - t) * 12.0)
			"siren":
				# classic wail: 6 siren sweeps across the loop
				var sweep: float = fmod(t * 1.75, 1.0)
				var freq: float = 640.0 + 560.0 * (0.5 - 0.5 * cos(sweep * TAU))
				phase += freq / float(rate)
				var sq: float = 1.0 if sin(TAU * phase) >= 0.0 else -1.0
				s = (sin(TAU * phase) * 0.6 + sq * 0.14) * 0.5
			"thump":
				s = sin(TAU * 58.0 * t) * exp(-t * 20.0) * 0.8 + rng.randf_range(-1.0, 1.0) * exp(-t * 45.0) * 0.3
		var sample: int = int(clampf(s, -1.0, 1.0) * 27000.0)
		data.encode_s16(i * 2, sample)
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = count
	return wav
