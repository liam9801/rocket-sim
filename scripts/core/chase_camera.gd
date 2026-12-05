class_name ChaseCamera
extends Camera3D
## Locked chase camera.
##
## The vehicle never moves in world space (the floating origin moves the planet
## instead), so the camera simply tracks the stack's centre. It is deliberately
## close: the stack fills most of the screen height, so pitching over is
## something the player can see instead of a distant needle.
##
## The transform is built every frame from an explicit eye position and a
## look-at basis. There is no accumulated rotation state to drift or to go
## wrong, and the camera snaps onto the vehicle as soon as it is given a target,
## so it can never be left parked at its pose in the scene file pointing the
## wrong way.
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
@export var min_distance: float = 16.0
## Furthest the camera may sit from the stack centre, in metres.
@export var max_distance: float = 4000.0
## Girth margin: the camera never sits closer than this many stack radii.
@export var radius_margin: float = 7.0

## Orbit offsets applied around the vehicle, in degrees.
var orbit_yaw_deg: float = 0.0
var orbit_pitch_deg: float = 0.0
## User zoom multiplier on top of the automatic framing distance.
var zoom: float = 1.0

var _centre: Vector3 = Vector3.ZERO
var _distance: float = 40.0
var _has_target: bool = false


func _ready() -> void:
	near = 0.2
	fov = 60.0
	_ensure_current()
	if target != null:
		snap_to_target()
	else:
		# No vehicle yet: park on the pad instead of on the scene-file pose,
		# which points away from the launch site.
		global_transform = Transform3D(Basis.IDENTITY, Vector3(0.0, 26.0, 70.0))
		look_at(Vector3(0.0, 24.0, 0.0), Vector3.UP)


func _process(delta: float) -> void:
	_ensure_current()
	if target == null:
		return
	_follow_target(delta, false)


## Puts the camera where it belongs immediately, with no easing.
func snap_to_target() -> void:
	if target == null:
		return
	_follow_target(0.0, true)


func _follow_target(delta: float, snap: bool) -> void:
	var rotated: Basis = Basis(target.attitude)
	var up: Vector3 = (rotated * Vector3.UP).normalized()
	if not up.is_finite() or up.length_squared() < 0.5:
		up = Vector3.UP

	# Roll-free follow frame: keep the nose direction, rebuild the right axis
	# from it instead of from the vehicle's roll, so the horizon never spins.
	var back: Vector3 = (rotated * Vector3.BACK).normalized()
	var right: Vector3 = up.cross(back)
	if right.length_squared() < 0.0001:
		right = up.cross(Vector3.FORWARD)
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	right = right.normalized()
	var follow := Basis(right, up, right.cross(up)).orthonormalized()

	var height: float = maxf(target.get_stack_height(), 4.0)
	# World space: the stack hangs off the vessel's own node, not off the world
	# origin, so the camera still finds it if the vessel is ever offset.
	var centre: Vector3 = target.global_position + rotated * Vector3(0.0, height * 0.5, 0.0)

	# Distance that makes the stack fill `view_fill` of the screen height. The
	# half-height of the view cone at distance d is d * tan(fov / 2), so the
	# stack's half-height must equal that times the fill fraction.
	var fill: float = clampf(view_fill, 0.3, 0.95)
	var fit: float = (height * 0.5) / maxf(tan(deg_to_rad(fov * 0.5)), 0.15) / fill
	var girth: float = maxf(target.get_stack_radius(), 1.0) * radius_margin
	var wanted_distance: float = clampf(maxf(fit, girth) * zoom, min_distance, max_distance)
	if not is_finite(wanted_distance) or wanted_distance < 1.0:
		wanted_distance = maxf(height * 1.25, min_distance)
	if not centre.is_finite():
		centre = target.global_position + Vector3(0.0, height * 0.5, 0.0)

	if snap or not _has_target:
		_centre = centre
		_distance = wanted_distance
		_has_target = true
	else:
		var blend: float = 1.0 - exp(-follow_speed * delta)
		_centre = _centre.lerp(centre, blend)
		_distance = lerpf(_distance, wanted_distance, 1.0 - exp(-3.5 * delta))
	_apply(follow)


## Places the camera behind the stack and points it at the stack's centre.
func _apply(follow: Basis) -> void:
	var orbit := Basis(Vector3.UP, deg_to_rad(orbit_yaw_deg)) * Basis(Vector3.RIGHT, deg_to_rad(orbit_pitch_deg))
	var frame: Basis = (follow * orbit).orthonormalized()
	var eye: Vector3 = _centre + frame * Vector3(0.0, 0.0, _distance)
	if not eye.is_finite():
		eye = _centre + Vector3(0.0, _distance * 0.3, _distance)
	var to_centre: Vector3 = _centre - eye
	if to_centre.length_squared() < 0.0001:
		to_centre = frame * Vector3.FORWARD
	var up_hint: Vector3 = (frame * Vector3.UP).normalized()
	if up_hint.length_squared() < 0.5 or absf(to_centre.normalized().dot(up_hint)) > 0.999:
		up_hint = Vector3.UP
	global_transform = Transform3D(Basis.looking_at(to_centre.normalized(), up_hint), eye)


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
	snap_to_target()


func is_reset() -> bool:
	return is_zero_approx(orbit_yaw_deg) and is_zero_approx(orbit_pitch_deg) and is_equal_approx(zoom, 1.0)


## Point the camera is aimed at: the middle of the stack, in world space.
func get_focus_point() -> Vector3:
	return _centre


## Distance from the camera to the middle of the stack, in metres.
func get_view_distance() -> float:
	return _centre.distance_to(global_position)


## One-line summary of what the camera is doing, shown in the pause menu.
func describe() -> String:
	if target == null:
		return "CAMERA: NO TARGET"
	return "CAM %.0f m  %.0f m STACK  %s" % [
		get_view_distance(),
		target.get_stack_height(),
		"ON SCREEN" if is_position_in_frustum(_centre) else "OFF SCREEN",
	]
