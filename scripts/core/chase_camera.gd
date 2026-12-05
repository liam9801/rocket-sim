class_name ChaseCamera
extends Camera3D
## Locked chase camera.
##
## The vehicle never moves in world space (the floating origin moves the planet
## instead), so the camera simply tracks the stack's centre. It is deliberately
## close: the stack fills most of the screen height, the way a sandbox rocket
## builder presents the vehicle, so pitching over is something the player can
## see instead of a distant needle.
##
## * It always looks at the middle of the vehicle and picks a distance from the
##   stack height and girth, so the rocket can never leave the screen or be lost
##   after a turn, a roll or a stage separation.
## * The follow frame keeps the vehicle's pitch and yaw but drops its roll, so
##   the horizon never spins when the player rolls.
##
## Dragging the screen orbits around the vehicle; the vehicle stays centred the
## whole time. Pinching (or the mouse wheel) zooms, `reset_view()` puts the
## camera back behind the stack.

@export var target: FlightController
## Fraction of the screen height the stack fills at the default zoom.
@export_range(0.3, 0.95, 0.01) var view_fill: float = 0.82
## How quickly the camera catches up with the vehicle, in 1/s.
@export var follow_speed: float = 8.0
## Degrees of orbit per point of drag.
@export var orbit_sensitivity: float = 0.18
@export var zoom_min: float = 0.45
@export var zoom_max: float = 3.5
## Closest the camera may get to the stack centre, in metres.
@export var min_distance: float = 12.0
## Girth margin: the camera never sits closer than this many stack radii.
@export var radius_margin: float = 7.0

## Orbit offsets applied around the vehicle, in degrees.
var orbit_yaw_deg: float = 0.0
var orbit_pitch_deg: float = 0.0
## User zoom multiplier on top of the automatic framing distance.
var zoom: float = 1.0

var _rotation: Quaternion = Quaternion.IDENTITY
var _centre: Vector3 = Vector3.ZERO
var _distance: float = 30.0
var _initialized: bool = false


func _ready() -> void:
	near = 0.25
	_ensure_current()


func _process(delta: float) -> void:
	if target == null:
		return
	_ensure_current()

	var rotated: Basis = Basis(target.attitude)
	var up: Vector3 = (rotated * Vector3.UP).normalized()
	var back: Vector3 = (rotated * Vector3.BACK).normalized()

	# Roll-free follow frame: keep the nose direction, rebuild the right axis
	# from it instead of from the vehicle's roll.
	var right: Vector3 = up.cross(back)
	if right.length_squared() < 0.0001:
		right = rotated * Vector3.RIGHT
	right = right.normalized()
	var follow := Basis(right, up, right.cross(up)).orthonormalized()

	var orbit := Basis(Vector3.UP, deg_to_rad(orbit_yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(orbit_pitch_deg))
	var wanted: Basis = (follow * orbit).orthonormalized()

	var height: float = maxf(target.get_stack_height(), 4.0)
	var centre: Vector3 = rotated * Vector3(0.0, height * 0.5, 0.0)
	# Distance that makes the stack fill `view_fill` of the screen height. The
	# half-height of the view cone at distance d is d * tan(fov / 2), so the
	# stack's half-height must equal that times the fill fraction.
	var fill: float = clampf(view_fill, 0.3, 0.95)
	var fit: float = (height * 0.5) / maxf(tan(deg_to_rad(fov * 0.5)), 0.15) / fill
	var girth: float = maxf(target.get_stack_radius(), 1.0) * radius_margin
	var wanted_distance: float = clampf(maxf(fit, girth) * zoom, min_distance, 2.0e7)

	if not _initialized:
		_rotation = wanted.get_rotation_quaternion()
		_centre = centre
		_distance = wanted_distance
		_initialized = true
		_apply()
		return

	var blend: float = 1.0 - exp(-follow_speed * delta)
	_rotation = _rotation.slerp(wanted.get_rotation_quaternion(), blend).normalized()
	_centre = _centre.lerp(centre, blend)
	_distance = lerpf(_distance, wanted_distance, 1.0 - exp(-3.5 * delta))
	_apply()


func _apply() -> void:
	var frame: Basis = Basis(_rotation)
	global_transform = Transform3D(frame, _centre + frame * Vector3(0.0, 0.0, _distance))


func _ensure_current() -> void:
	if not current:
		current = true


## Drags the view around the vehicle. `screen_delta` is in points.
func orbit(screen_delta: Vector2) -> void:
	orbit_yaw_deg = wrapf(orbit_yaw_deg - screen_delta.x * orbit_sensitivity, -180.0, 180.0)
	orbit_pitch_deg = clampf(orbit_pitch_deg - screen_delta.y * orbit_sensitivity * 0.8, -80.0, 70.0)


## Multiplies the viewing distance. `factor` below 1 moves closer.
func zoom_by(factor: float) -> void:
	zoom = clampf(zoom * factor, zoom_min, zoom_max)


## Puts the camera back behind the vehicle at the default zoom.
func reset_view() -> void:
	orbit_yaw_deg = 0.0
	orbit_pitch_deg = 0.0
	zoom = 1.0
	_initialized = false


func is_reset() -> bool:
	return is_zero_approx(orbit_yaw_deg) and is_zero_approx(orbit_pitch_deg) and is_equal_approx(zoom, 1.0)
