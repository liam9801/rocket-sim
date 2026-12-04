class_name ChaseCamera
extends Camera3D
## Tracks the vessel from behind. The rocket never moves in world space (the
## floating origin moves the planet instead), so the camera simply follows the
## vehicle's attitude with smoothing.

@export var target: FlightController
@export var distance: float = 108.0
@export var height: float = 26.0
@export var look_ahead: float = 44.0
@export var follow_speed: float = 2.5

var _initialized: bool = false


func _process(delta: float) -> void:
	if target == null:
		return
	var body_basis: Basis = Basis(target.attitude)
	var desired_position: Vector3 = (
		target.global_position + body_basis * Vector3(0.0, height, -distance)
	)
	if not _initialized:
		global_position = desired_position
		_initialized = true
	else:
		global_position = global_position.lerp(desired_position, 1.0 - exp(-follow_speed * delta))

	var look_target: Vector3 = target.global_position + body_basis * Vector3(0.0, look_ahead, 0.0)
	var direction: Vector3 = look_target - global_position
	if direction.length() < 0.5:
		return
	var up: Vector3 = body_basis * Vector3.UP
	# look_at() fails when the up vector is parallel to the view direction.
	if absf(direction.normalized().dot(up.normalized())) > 0.985:
		up = body_basis * Vector3.BACK
	look_at(look_target, up)
