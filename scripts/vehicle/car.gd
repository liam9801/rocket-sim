class_name Car
extends RigidBody3D
## Raycast-free arcade-sim car: four analytic suspension struts sample the city
## surface, a torque-curve engine drives the rear wheels through a six speed
## gearbox, and tyre forces work inside a friction circle. Handles bridges,
## grass, gravel and water.

signal sank

const WHEEL_RADIUS: float = 0.35
const WHEEL_WIDTH: float = 0.26
const REST_LENGTH: float = 0.30
const TRAVEL: float = 0.22
const SPRING: float = 48000.0
const DAMPER: float = 4600.0
const BODY_MASS: float = 1380.0
const PEAK_TORQUE: float = 470.0
const IDLE_RPM: float = 850.0
const REDLINE_RPM: float = 7200.0
const FINAL_DRIVE: float = 3.75
const GEAR_RATIOS: Array[float] = [3.55, 2.42, 1.86, 1.48, 1.22, 1.02]
const REVERSE_RATIO: float = 3.10
const MAX_STEER: float = 0.58
const BRAKE_FORCE: float = 24000.0
const DRAG_COEFF: float = 0.62
const ROLLING_RESISTANCE: float = 24.0
const DOWNFORCE: float = 3.4

const WHEEL_LOCAL: Array[Vector3] = [
	Vector3(-0.83, 0.0, -1.30),
	Vector3(0.83, 0.0, -1.30),
	Vector3(-0.85, 0.0, 1.32),
	Vector3(0.85, 0.0, 1.32),
]

var paint_color: Color = Color(0.62, 0.07, 0.08)

var throttle: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var handbrake: bool = false
var autopilot: bool = false

# touch input, written by the on-screen controls
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer_left: float = 0.0
var touch_steer_right: float = 0.0
var touch_handbrake: bool = false

var gear: int = 1
var rpm: float = IDLE_RPM
var speed_mps: float = 0.0
var speed_kmh: float = 0.0
var slip_amount: float = 0.0
var surface_label: String = "asphalt"
var headlights_on: bool = false
var water_time: float = 0.0
var road_wetness: float = 0.0

var _steer_angle: float = 0.0
var _shift_timer: float = 0.0
var _compression: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _prev_compression: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheel_spin: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheel_pivots: Array[Node3D] = []
var _wheel_spins: Array[Node3D] = []
var _headlights: Array[SpotLight3D] = []
var _spawn: Transform3D = Transform3D.IDENTITY
var _flipped_time: float = 0.0
var _audio: CarAudio = null


func _ready() -> void:
	mass = BODY_MASS
	gravity_scale = 1.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, -0.16, 0.0)
	linear_damp = 0.02
	angular_damp = 0.6
	continuous_cd = true
	can_sleep = false
	contact_monitor = false

	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.86, 0.78, 4.24)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.16, 0.0)
	add_child(collision)

	var physics_material: PhysicsMaterial = PhysicsMaterial.new()
	physics_material.friction = 0.55
	physics_material.bounce = 0.05
	physics_material_override = physics_material

	var body_instance: MeshInstance3D = MeshInstance3D.new()
	body_instance.name = "Body"
	body_instance.mesh = CarMesh.build_body(paint_color)
	body_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(body_instance)

	for i in range(4):
		var pivot: Node3D = CarMesh.create_wheel(self, WHEEL_RADIUS, WHEEL_WIDTH)
		pivot.position = WHEEL_LOCAL[i] - Vector3(0.0, REST_LENGTH, 0.0)
		_wheel_pivots.append(pivot)
		_wheel_spins.append(pivot.get_node("Spin") as Node3D)

	for side: float in [-1.0, 1.0]:
		var light: SpotLight3D = SpotLight3D.new()
		light.position = Vector3(0.56 * side, 0.62, -2.05)
		light.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
		light.spot_range = 55.0
		light.spot_angle = 32.0
		light.light_energy = 3.0
		light.light_color = Color(0.92, 0.95, 1.0)
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_headlights.append(light)

	_audio = CarAudio.new()
	_audio.name = "Audio"
	add_child(_audio)

	set_physics_process(true)


func set_spawn(transform_in: Transform3D) -> void:
	_spawn = transform_in
	respawn()


func respawn() -> void:
	global_transform = _spawn
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	gear = 1
	rpm = IDLE_RPM
	_steer_angle = 0.0
	water_time = 0.0
	_flipped_time = 0.0
	for i in range(4):
		_compression[i] = 0.0
		_prev_compression[i] = 0.0


func _physics_process(delta: float) -> void:
	_read_input(delta)
	_update_drivetrain(delta)
	_apply_suspension(delta)

	speed_mps = linear_velocity.dot(-global_transform.basis.z)
	speed_kmh = absf(speed_mps) * 3.6
	surface_label = String(WorldData.surface_at(Vector2(global_position.x, global_position.z)).get("label", "asphalt"))

	var wet: bool = WorldData.is_water(Vector2(global_position.x, global_position.z))
	if wet:
		water_time += delta
		if water_time > 0.9:
			sank.emit()
			water_time = 0.0
	else:
		water_time = 0.0

	if global_position.y < -6.0:
		respawn()

	var up_dot: float = global_transform.basis.y.y
	if up_dot < 0.25:
		_flipped_time += delta
		if _flipped_time > 6.0:
			respawn()
	else:
		_flipped_time = 0.0

	_update_wheel_visuals(delta)
	if _audio != null:
		_audio.update_audio(rpm, throttle, slip_amount, speed_mps, gear)
		_audio.set_rain(road_wetness)


func _read_input(delta: float) -> void:
	if autopilot:
		_steer_angle = move_toward(_steer_angle, _steer_angle, delta)
		return
	throttle = maxf(Input.get_action_strength("accelerate"), touch_throttle)
	brake_input = maxf(Input.get_action_strength("brake"), touch_brake)
	steer_input = clampf(
		Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		+ touch_steer_left - touch_steer_right, -1.0, 1.0)
	handbrake = Input.is_action_pressed("handbrake") or touch_handbrake

	var max_steer: float = lerpf(MAX_STEER, 0.10, clampf(absf(speed_mps) / 46.0, 0.0, 1.0))
	_steer_angle = move_toward(_steer_angle, max_steer * steer_input, delta * 4.5)


func _update_drivetrain(delta: float) -> void:
	_shift_timer = maxf(0.0, _shift_timer - delta)
	var forward: Vector3 = -global_transform.basis.z
	var forward_speed: float = linear_velocity.dot(forward)

	if throttle > 0.05 and brake_input > 0.05:
		throttle *= 0.5

	# reverse handling: holding brake at a standstill selects reverse
	if brake_input > 0.5 and forward_speed < 0.9 and throttle < 0.1:
		if gear > 0 and _shift_timer <= 0.0:
			gear = -1
			_shift_timer = 0.25
	elif gear == -1 and throttle > 0.2 and forward_speed > -0.2:
		gear = 1
		_shift_timer = 0.25

	var ratio: float = REVERSE_RATIO if gear == -1 else GEAR_RATIOS[clampi(gear - 1, 0, GEAR_RATIOS.size() - 1)]
	var wheel_rpm: float = absf(forward_speed) / WHEEL_RADIUS * 60.0 / TAU
	var target_rpm: float = wheel_rpm * ratio * FINAL_DRIVE
	if gear == -1:
		var reverse_speed: float = -forward_speed if forward_speed < -0.2 else 0.0
		target_rpm = reverse_speed / WHEEL_RADIUS * 60.0 / TAU * REVERSE_RATIO * FINAL_DRIVE
	var target: float = clampf(target_rpm, IDLE_RPM + throttle * 900.0, REDLINE_RPM)
	rpm = lerpf(rpm, target, 1.0 - pow(0.0008, delta))

	if gear > 0 and _shift_timer <= 0.0:
		if rpm > 6900.0 and gear < GEAR_RATIOS.size():
			gear += 1
			_shift_timer = 0.42
		elif rpm < 2450.0 and gear > 1:
			gear -= 1
			_shift_timer = 0.5

	# aerodynamic drag, rolling resistance
	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.01:
		apply_central_force(-linear_velocity.normalized() * speed_sq * DRAG_COEFF)

	# downforce
	var speed_norm: float = clampf(absf(forward_speed) / 60.0, 0.0, 1.0)
	apply_central_force(-global_transform.basis.y * speed_norm * speed_norm * DOWNFORCE * BODY_MASS * 0.02)


func _engine_force() -> float:
	var input: float = throttle
	if gear == -1:
		input = brake_input
	if input <= 0.01:
		return 0.0
	var curve: float = _torque_curve(rpm)
	var ratio: float = REVERSE_RATIO if gear == -1 else GEAR_RATIOS[clampi(gear - 1, 0, GEAR_RATIOS.size() - 1)]
	var torque: float = PEAK_TORQUE * curve * input
	var wheel_torque: float = torque * ratio * FINAL_DRIVE * 0.9
	var force: float = wheel_torque / WHEEL_RADIUS
	return force * (-1.0 if gear == -1 else 1.0)


func _torque_curve(rpm_value: float) -> float:
	var x: float = clampf(rpm_value / REDLINE_RPM, 0.0, 1.12)
	# broad plateau from 2500 to 6200 rpm
	var base: float = 1.0 - pow(clampf((x - 0.58) / 0.55, 0.0, 1.0), 1.6) * 0.55
	var low: float = smoothstep(0.05, 0.32, x) * 0.45 + 0.55
	var limiter: float = 1.0 - smoothstep(0.94, 1.06, x) * 0.85
	return clampf(base * low * limiter, 0.12, 1.0)


func _apply_suspension(delta: float) -> void:
	var up: Vector3 = global_transform.basis.y
	var right_axis: Vector3 = global_transform.basis.x
	var forward_axis: Vector3 = -global_transform.basis.z
	var total_drive: float = _engine_force()
	var forward_speed: float = linear_velocity.dot(forward_axis)

	for i in range(4):
		_prev_compression[i] = _compression[i]
		var hp: Vector3 = global_transform * WHEEL_LOCAL[i]
		var ground_y: float = WorldData.driving_surface_height(Vector2(hp.x, hp.z))
		var needed: float = (hp.y - ground_y - WHEEL_RADIUS) / maxf(up.y, 0.3)
		var spring_len: float = clampf(needed, REST_LENGTH - TRAVEL, REST_LENGTH + TRAVEL)
		var touching: bool = needed <= REST_LENGTH + TRAVEL
		var compression: float = maxf(0.0, REST_LENGTH - spring_len)
		_compression[i] = compression

		if not touching:
			continue
		var compression_rate: float = (compression - _prev_compression[i]) / maxf(delta, 0.0001)
		var spring_force: float = SPRING * compression + DAMPER * compression_rate
		spring_force = clampf(spring_force, 0.0, SPRING * (TRAVEL + REST_LENGTH))
		var load: float = maxf(spring_force, 0.0)

		var contact: Vector3 = hp - up * (spring_len + WHEEL_RADIUS)
		var offset: Vector3 = contact - global_position
		apply_force(up * spring_force, offset)

		if load < 20.0:
			continue

		var steer: float = _steer_angle if i < 2 else 0.0
		var wheel_forward: Vector3 = forward_axis.rotated(up, steer)
		var wheel_right: Vector3 = wheel_forward.cross(up).normalized()

		var velocity: Vector3 = linear_velocity + angular_velocity.cross(offset)
		var lateral_speed: float = velocity.dot(wheel_right)
		var longitudinal_speed: float = velocity.dot(wheel_forward)

		var surface: Dictionary = WorldData.surface_at(Vector2(contact.x, contact.z))
		var grip: float = float(surface.get("grip", 0.98))
		grip *= lerpf(1.0, 0.78, clampf(road_wetness, 0.0, 1.0))
		if handbrake and i >= 2:
			grip *= 0.45
		var max_grip: float = load * grip

		var lateral_force: float = clampf(-lateral_speed * 5200.0, -max_grip, max_grip)
		slip_amount = maxf(slip_amount * 0.9, clampf(absf(lateral_speed) / 14.0, 0.0, 1.0))

		var drive: float = 0.0
		if i >= 2:
			drive = total_drive * 0.5
		var braking: float = 0.0
		if brake_input > 0.01:
			braking = BRAKE_FORCE * brake_input * 0.25 * signf(longitudinal_speed)
		if handbrake and i >= 2:
			braking += 11000.0 * signf(longitudinal_speed)
		if gear == -1:
			braking = 0.0

		var rolling: float = longitudinal_speed * ROLLING_RESISTANCE
		var wanted_long: float = drive - braking - rolling
		var available: float = sqrt(maxf(0.0, max_grip * max_grip - lateral_force * lateral_force))
		var long_force: float = clampf(wanted_long, -available, available)

		var tire_force: Vector3 = wheel_right * lateral_force + wheel_forward * long_force
		apply_force(tire_force, offset)

		# anti-roll assistance keeps the car planted without a full ARB model
		if i < 2:
			var other: int = 1 - i
			var diff: float = _compression[i] - _compression[other]
			apply_force(up * diff * SPRING * 0.18, offset)

		_wheel_spin[i] += longitudinal_speed / WHEEL_RADIUS * delta


func _update_wheel_visuals(delta: float) -> void:
	for i in range(4):
		var pivot: Node3D = _wheel_pivots[i]
		var spring_len: float = clampf(REST_LENGTH - _compression[i], REST_LENGTH - TRAVEL, REST_LENGTH + TRAVEL)
		pivot.position = WHEEL_LOCAL[i] - Vector3(0.0, spring_len, 0.0)
		if i < 2:
			pivot.rotation.y = _steer_angle
		var spin: Node3D = _wheel_spins[i]
		spin.rotation.x = _wheel_spin[i]


func set_headlights(enabled: bool) -> void:
	headlights_on = enabled
	for light: SpotLight3D in _headlights:
		light.visible = enabled


func toggle_headlights() -> void:
	set_headlights(not headlights_on)


func reset_to_road() -> void:
	var hit: Dictionary = WorldData.nearest_road(Vector2(global_position.x, global_position.z), 400.0)
	if hit.is_empty():
		respawn()
		return
	var road: RoadData = hit["road"] as RoadData
	var offset: float = float(hit["offset"])
	var point: Vector2 = road.point_at_offset(offset)
	var dir: Vector2 = road.direction_at_offset(offset)
	_spawn = Transform3D(
		Basis(Vector3.UP, atan2(-dir.x, -dir.y)),
		Vector3(point.x, WorldData.driving_surface_height(point) + 0.75, point.y)
	)
	respawn()


func gear_label() -> String:
	if gear == -1:
		return "R"
	if gear == 0:
		return "N"
	return str(gear)


func engine_load() -> float:
	return clampf((rpm - IDLE_RPM) / (REDLINE_RPM - IDLE_RPM), 0.0, 1.0)
