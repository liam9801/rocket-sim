class_name CarCamera
extends Node3D
## Chase, bonnet and cinematic cameras with speed-reactive FOV and a little
## suspension feel.

enum Mode { CHASE, HOOD, CINEMATIC }

var target: Car
var camera: Camera3D
var fov_offset: float = 0.0  # pause-menu FOV setting (degrees)
var mode: Mode = Mode.CHASE
var active: bool = true

var _smooth_position: Vector3 = Vector3.ZERO
var _smooth_look: Vector3 = Vector3.ZERO
var _orbit: float = 0.0
var _initialised: bool = false
var _shake_trauma: float = 0.0
var _kick: float = 0.0
var _prev_gear: int = 1
var _dip: float = 0.0
var _drift_pull: float = 0.0
var _prev_surface: float = 0.0
var _surface_init: bool = false


func add_shake(amount: float) -> void:
	_shake_trauma = clampf(_shake_trauma + amount, 0.0, 1.0)


func _ready() -> void:
	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.near = 0.12
	camera.far = 4200.0
	camera.fov = 68.0
	add_child(camera)
	camera.current = true
	set_process(true)


func cycle_mode() -> void:
	mode = ((mode as int) + 1) % 3 as Mode
	_initialised = false


func set_active(on: bool) -> void:
	active = on
	_initialised = false
	if camera != null:
		camera.current = on


func mode_name() -> String:
	match mode:
		Mode.HOOD:
			return "BONNET"
		Mode.CINEMATIC:
			return "CINEMA"
		_:
			return "CHASE"


func _process(delta: float) -> void:
	if target == null or camera == null or not active:
		return
	var speed_ratio: float = clampf(target.speed_kmh / 230.0, 0.0, 1.0)
	var car_transform: Transform3D = target.global_transform
	var forward: Vector3 = -car_transform.basis.z
	var back: Vector3 = car_transform.basis.z
	var car_position: Vector3 = car_transform.origin
	_tick_kick(delta)

	match mode:
		Mode.HOOD:
			var hood_position: Vector3 = car_position + car_transform.basis.y * 1.04 - forward * 1.05
			var hood_look: Vector3 = car_position + forward * 30.0 + car_transform.basis.y * 0.85
			_apply_smooth(hood_position, hood_look, delta, 26.0)
			camera.fov = lerpf(70.0, 88.0, speed_ratio) + fov_offset
		Mode.CINEMATIC:
			_orbit += delta * 0.28
			var radius: float = 11.0 + speed_ratio * 3.0
			var offset: Vector3 = Vector3(cos(_orbit) * radius, 3.4 + sin(_orbit * 0.7) * 1.2, sin(_orbit) * radius)
			_apply_smooth(car_position + offset, car_position + car_transform.basis.y * 0.8, delta, 6.0)
			camera.fov = lerpf(38.0, 48.0, speed_ratio) + fov_offset
		_:
			var distance: float = (6.3 + speed_ratio * 2.6) * (1.0 + _drift_pull * 0.38)
			var height: float = 2.35 + speed_ratio * 0.35 + _drift_pull * 0.5
			var desired: Vector3 = car_position + back * distance + car_transform.basis.y * height
			var look_at: Vector3 = car_position + forward * (8.0 + speed_ratio * 22.0) + car_transform.basis.y * 1.0
			desired.y = maxf(desired.y, WorldData.driving_surface_height(Vector2(desired.x, desired.z)) + 0.85)
			_apply_smooth(desired, look_at, delta, 9.0)
			camera.fov = lerpf(63.0, 82.0, speed_ratio) + fov_offset + _drift_pull * 4.0

	camera.fov += _kick * 2.4
	# subtle shake at speed plus crash impact trauma (decays quickly)
	var shake: float = speed_ratio * speed_ratio * 0.018
	_shake_trauma = maxf(0.0, _shake_trauma - delta * 1.8)
	var trauma_amp: float = _shake_trauma * _shake_trauma * 0.42
	camera.position = Vector3(
		randf_range(-shake, shake) + randf_range(-trauma_amp, trauma_amp),
		randf_range(-shake, shake) + randf_range(-trauma_amp, trauma_amp) - _dip,
		0.0
	)
	if trauma_amp > 0.001:
		camera.rotate_object_local(Vector3(0.0, 0.0, 1.0), randf_range(-trauma_amp, trauma_amp) * 0.35)


## Gear-shift FOV kick and kerb-strike dip: watch the gear for shifts
## and the surface height under the car for sudden kerb rises.
func _tick_kick(delta: float) -> void:
	if target != null and target.gear != _prev_gear:
		if target.gear > 0 and _prev_gear > 0:
			_kick = 1.0
		_prev_gear = target.gear
	_kick = maxf(0.0, _kick - delta * 2.2)
	if target != null:
		var surf: float = WorldData.driving_surface_height(Vector2(target.global_position.x, target.global_position.z))
		if _surface_init:
			var rise: float = surf - _prev_surface
			if rise > 0.07 and target.speed_kmh > 8.0:
				_dip = minf(0.14, _dip + rise * 0.35)
		_prev_surface = surf
		_surface_init = true
	_dip = maxf(0.0, _dip - delta * 0.9)
	if target != null:
		_drift_pull = lerpf(_drift_pull, clampf(target._drift_amount, 0.0, 1.0), clampf(delta * 5.0, 0.0, 1.0))


func _apply_smooth(position: Vector3, look: Vector3, delta: float, rate: float) -> void:
	if not _initialised:
		_smooth_position = position
		_smooth_look = look
		_initialised = true
	var blend: float = 1.0 - exp(-rate * delta)
	_smooth_position = _smooth_position.lerp(position, blend)
	_smooth_look = _smooth_look.lerp(look, blend)
	global_position = _smooth_position
	look_at(_smooth_look, Vector3.UP)
