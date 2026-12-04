class_name FlightController
extends Node3D
## The vehicle. A custom 6-DOF rigid-body / orbital propagator:
##
## * real thrust, mass flow and dynamic mass (dry + remaining propellant),
## * altitude-dependent Isp and thrust,
## * exponential atmosphere drag that disappears above 70 km,
## * engine gimbal and RCS attitude control,
## * planet-centred state so orbits can be predicted and flown.
##
## The node itself always stays at the world origin: the FloatingOrigin moves the
## planet around it, which keeps float32 precision perfect at any altitude.

const G0 := 9.80665

@export var planet: PlanetData

# --- Planet-centred state ---------------------------------------------------
## Position relative to the planet centre, in meters, held as three 64-bit
## floats. A `Vector3` is float32, so at Earth radius a physics step of a few
## centimetres would round away to nothing and the vehicle would sit on the pad
## through the first seconds of ascent.
var position_x: float = 0.0
var position_y: float = 0.0
var position_z: float = 0.0
## Float32 mirror of the position above, for the render side and the orbital
## helpers. Its half-metre quantisation does not matter there.
var orbital_position: Vector3 = Vector3.ZERO
## Velocity relative to the planet centre, in m/s.
var orbital_velocity: Vector3 = Vector3.ZERO
## Body attitude in the planet-centred frame.
var attitude: Quaternion = Quaternion.IDENTITY
## Body-frame angular velocity in rad/s (x = pitch, y = roll, z = yaw).
var angular_velocity: Vector3 = Vector3.ZERO

# --- Assembly ---------------------------------------------------------------
var parts: Array[RocketPart] = []
var stages: Array[RocketStage] = []
var active_stage: int = 0

# --- Controls ---------------------------------------------------------------
## Commanded throttle 0..1 (touch slider or keyboard).
var throttle_command: float = 0.0
## Actual spooled throttle 0..1.
var throttle: float = 0.0
## Touch joystick axes, written by the HUD every frame.
var touch_pitch: float = 0.0
var touch_yaw: float = 0.0
## Combined input axes after keyboard + touch mixing.
var pitch_command: float = 0.0
var yaw_command: float = 0.0
var roll_command: float = 0.0

## Current gimbal deflection in radians (visual / telemetry only).
var gimbal_pitch: float = 0.0
var gimbal_yaw: float = 0.0

## Multiplier that makes the physical gimbal torque flyable on a touch screen.
var attitude_authority: float = 7.0
## Reaction-control authority, in rad/s^2.
var rcs_authority: float = 0.12
var max_angular_rate: float = 0.5

var mission_time: float = 0.0
## Thrust produced by the last physics step, in newtons.
var thrust_n: float = 0.0
## Launch site in planet-centred coordinates. The lander-free surface frame under
## the floating origin uses it to place separated stages.
var launch_site_eci: Vector3 = Vector3.ZERO

## True until the engines first out-pull the vehicle's weight. Until then the
## launch clamps carry the stack, so a spooling engine cannot sink the vehicle
## into the apron and a vehicle that never reaches TWR 1.0 never falls through
## the planet.
var _on_pad: bool = true

## StagingController (duck-typed to keep the two scripts decoupled).
var staging: Node = null

var _kb_pitch: float = 0.0
var _kb_yaw: float = 0.0
var _kb_roll: float = 0.0
var _initial_fuel_kg: float = 0.0


# --- Setup ------------------------------------------------------------------

## Registers a part with the vessel. Parts are positioned by the assembly builder.
func add_part(part: RocketPart) -> void:
	if part == null:
		return
	add_child(part)
	parts.append(part)


## Builds the stage tree from the parts' `stage_index` after the stack is complete.
func finalise_assembly() -> void:
	stages.clear()
	var highest_stage: int = 0
	for part in parts:
		highest_stage = maxi(highest_stage, part.stage_index)
	for i in range(highest_stage + 1):
		var stage := RocketStage.new()
		stage.index = i
		stages.append(stage)
	for part in parts:
		var stage: RocketStage = stages[clampi(part.stage_index, 0, stages.size() - 1)]
		stage.parts.append(part)
		if part is EnginePart:
			stage.engines.append(part as EnginePart)
		# Any part holding propellant feeds the stage pool: tanks, and strap-on
		# boosters that carry both a bell and their own fuel.
		if part is FuelTankPart or part.fuel_remaining_kg > 0.0:
			stage.tanks.append(part)
		if part is DecouplerPart:
			stage.decoupler = part as DecouplerPart
	for stage in stages:
		stage.initialise()
	if not stages.is_empty():
		stages[0].ignited = true
	_initial_fuel_kg = get_fuel_remaining_kg()
	active_stage = 0


## Places the vehicle on the pad and co-rotates it with the planet surface.
##
## `start_position_eci` is where the stack stands (pad surface + clearance),
## `surface_origin_eci` is the planet-surface point that separated stages and the
## surface frame are referenced to.
func launch(planet_data: PlanetData, start_position_eci: Vector3, surface_origin_eci: Vector3) -> void:
	planet = planet_data
	launch_site_eci = surface_origin_eci
	position_x = start_position_eci.x
	position_y = start_position_eci.y
	position_z = start_position_eci.z
	_sync_orbital_position()
	orbital_velocity = Vector3.ZERO
	if planet != null:
		orbital_velocity = planet.get_omega_vector().cross(orbital_position)
	_on_pad = true
	attitude = Quaternion.IDENTITY
	angular_velocity = Vector3.ZERO
	gimbal_pitch = 0.0
	gimbal_yaw = 0.0
	pitch_command = 0.0
	yaw_command = 0.0
	roll_command = 0.0
	mission_time = 0.0
	throttle = 0.0
	throttle_command = 0.0
	thrust_n = 0.0
	_update_visual_transform()


# --- Physics ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if planet == null:
		return
	mission_time += delta
	_read_keyboard(delta)
	throttle = move_toward(throttle, clampf(throttle_command, 0.0, 1.0), delta * 1.8)

	var altitude: float = get_altitude_m()
	var density: float = Atmosphere.density_at(altitude, planet)
	var pressure_ratio: float = clampf(density / maxf(planet.sea_level_density, 0.001), 0.0, 1.0)
	var mass: float = maxf(get_total_mass_kg(), 1.0)

	var acceleration: Vector3 = OrbitalMath.gravity_acceleration_components(
		position_x, position_y, position_z, planet.mu
	)
	thrust_n = _burn(delta, pressure_ratio)
	if thrust_n > 0.0:
		var thrust_direction: Vector3 = Basis(attitude) * (_gimbal_basis() * Vector3.UP)
		acceleration += thrust_direction * (thrust_n / mass)
	acceleration += _drag_acceleration(density, mass)

	if _on_pad:
		# The clamps hold until thrust beats weight; the engines still burn.
		if acceleration.dot(orbital_position.normalized()) > 0.0:
			_on_pad = false
		else:
			orbital_velocity = planet.get_omega_vector().cross(orbital_position)

	if not _on_pad:
		orbital_velocity += acceleration * delta
		position_x += orbital_velocity.x * delta
		position_y += orbital_velocity.y * delta
		position_z += orbital_velocity.z * delta
		_sync_orbital_position()

	_integrate_attitude(delta, pressure_ratio, mass)
	_update_visual_transform()
	_update_engine_visuals(pressure_ratio)


## Burns propellant for the current throttle and returns the thrust in newtons.
func _burn(delta: float, pressure_ratio: float) -> float:
	var stage: RocketStage = get_active_stage()
	if stage == null or not stage.ignited or throttle <= 0.001:
		return 0.0
	if stage.fuel_remaining_kg <= 0.0:
		return 0.0
	var isp: float = stage.get_isp(pressure_ratio)
	if isp <= 0.0:
		return 0.0
	var thrust: float = stage.get_thrust_n(pressure_ratio) * throttle
	# Fuel burn rate from thrust and Isp: mdot = F / (Isp * g0).
	var mass_flow: float = thrust / (isp * G0)
	stage.consume_fuel(minf(mass_flow * delta, stage.fuel_remaining_kg))
	return thrust


func _drag_acceleration(density: float, mass: float) -> Vector3:
	if density <= 0.0:
		return Vector3.ZERO
	var air_velocity: Vector3 = get_air_velocity()
	var speed: float = air_velocity.length()
	if speed < 0.05:
		return Vector3.ZERO
	var drag_force: float = 0.5 * density * speed * speed * get_drag_area_m2()
	return -air_velocity / speed * (drag_force / mass)


## Gimbal deflection applied to the thrust vector.
func _gimbal_basis() -> Basis:
	# Thrust is deflected opposite to the wanted nose direction: tilting the
	# exhaust towards -Z pitches the nose towards +Z, and vice versa for yaw.
	return Basis(Vector3.RIGHT, -gimbal_pitch) * Basis(Vector3.BACK, gimbal_yaw)


func _integrate_attitude(delta: float, pressure_ratio: float, mass: float) -> void:
	var stage: RocketStage = get_active_stage()
	var max_gimbal: float = deg_to_rad(6.0)
	if stage != null and not stage.engines.is_empty() and stage.engines[0].data != null:
		max_gimbal = deg_to_rad(stage.engines[0].data.max_gimbal_deg)
	var target_pitch: float = clampf(pitch_command, -1.0, 1.0) * max_gimbal
	var target_yaw: float = clampf(yaw_command, -1.0, 1.0) * max_gimbal
	gimbal_pitch = move_toward(gimbal_pitch, target_pitch, delta * max_gimbal * 4.0)
	gimbal_yaw = move_toward(gimbal_yaw, target_yaw, delta * max_gimbal * 4.0)

	var inertia: Vector3 = _inertia_estimate(mass)
	var torque: Vector3 = Vector3.ZERO
	if thrust_n > 1.0:
		# Gimbal force acting at the engine pivot below the centre of mass.
		var lever: Vector3 = get_exhaust_local() - get_center_of_mass_local()
		var force: Vector3 = _gimbal_basis() * (Vector3.UP * thrust_n)
		torque += lever.cross(force) * attitude_authority
	# Reaction control thrusters keep the vehicle steerable while coasting.
	var rcs: Vector3 = Vector3(
		clampf(pitch_command, -1.0, 1.0),
		clampf(roll_command, -1.0, 1.0),
		-clampf(yaw_command, -1.0, 1.0)
	)
	torque += rcs * inertia * rcs_authority

	var damping: float = 0.45 + pressure_ratio * 2.2
	angular_velocity += (torque / inertia) * delta
	angular_velocity *= clampf(1.0 - damping * delta, 0.0, 1.0)
	if angular_velocity.length() > max_angular_rate:
		angular_velocity = angular_velocity.normalized() * max_angular_rate
	_rotate_attitude(angular_velocity, delta)


func _rotate_attitude(omega: Vector3, delta: float) -> void:
	# q' = 0.5 * q * omega  (body-frame angular velocity)
	var omega_quat := Quaternion(omega.x, omega.y, omega.z, 0.0)
	var delta_quat: Quaternion = attitude * omega_quat
	attitude = Quaternion(
		attitude.x + delta_quat.x * 0.5 * delta,
		attitude.y + delta_quat.y * 0.5 * delta,
		attitude.z + delta_quat.z * 0.5 * delta,
		attitude.w + delta_quat.w * 0.5 * delta
	).normalized()


func _update_visual_transform() -> void:
	transform = Transform3D(Basis(attitude), Vector3.ZERO)


## Copies the 64-bit position into its float32 mirror for the render side.
func _sync_orbital_position() -> void:
	orbital_position = Vector3(position_x, position_y, position_z)


func _update_engine_visuals(pressure_ratio: float) -> void:
	for stage in stages:
		var burning: bool = (
			stage.ignited
			and not stage.separated
			and stage.index == active_stage
			and throttle > 0.01
			and stage.fuel_remaining_kg > 0.0
		)
		for engine in stage.engines:
			engine.set_engine_state(burning, throttle if burning else 0.0, pressure_ratio)


## Approximate body inertia (roll, pitch/yaw axes) for a slim cylinder.
func _inertia_estimate(mass: float) -> Vector3:
	var length: float = get_stack_height()
	var radius: float = 1.83
	if not parts.is_empty() and parts[0].data != null:
		radius = parts[0].data.radius_m
	var roll: float = 0.5 * mass * radius * radius
	var pitch: float = mass * (3.0 * radius * radius + length * length) / 12.0
	return Vector3(maxf(pitch, 1000.0), maxf(roll, 500.0), maxf(pitch, 1000.0))


# --- Input ------------------------------------------------------------------

func _read_keyboard(delta: float) -> void:
	_kb_pitch = 0.0
	if Input.is_physical_key_pressed(KEY_W):
		_kb_pitch += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		_kb_pitch -= 1.0
	_kb_yaw = 0.0
	if Input.is_physical_key_pressed(KEY_D):
		_kb_yaw += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		_kb_yaw -= 1.0
	_kb_roll = 0.0
	if Input.is_physical_key_pressed(KEY_E):
		_kb_roll += 1.0
	if Input.is_physical_key_pressed(KEY_Q):
		_kb_roll -= 1.0

	var throttle_axis: float = 0.0
	if Input.is_physical_key_pressed(KEY_SHIFT):
		throttle_axis += 1.0
	if Input.is_physical_key_pressed(KEY_CTRL):
		throttle_axis -= 1.0
	if absf(throttle_axis) > 0.0:
		throttle_command = clampf(throttle_command + throttle_axis * delta * 0.7, 0.0, 1.0)

	pitch_command = clampf(touch_pitch + _kb_pitch, -1.0, 1.0)
	yaw_command = clampf(touch_yaw + _kb_yaw, -1.0, 1.0)
	roll_command = clampf(_kb_roll, -1.0, 1.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match (event as InputEventKey).physical_keycode:
			KEY_SPACE:
				request_stage()
			KEY_T:
				toggle_safety()
			KEY_X:
				throttle_command = 0.0


# --- Staging ----------------------------------------------------------------

## Asks the staging controller to release the current stage and ignite the next.
func request_stage() -> void:
	if staging != null and staging.has_method("request_stage"):
		staging.call("request_stage")


func toggle_safety() -> void:
	if staging != null and staging.has_method("toggle_safety"):
		staging.call("toggle_safety")


## Releases every part of `stage_index` into a rigid body under `debris_root`.
##
## `debris_root` lives inside the floating origin's surface frame (planet-centred
## launch site), so the body keeps small local coordinates next to the camera.
func separate_stage(stage_index: int, debris_root: Node3D) -> DetachedStage:
	if stage_index < 0 or stage_index >= stages.size() or debris_root == null:
		return null
	var stage: RocketStage = stages[stage_index]
	if stage.parts.is_empty():
		return null

	var combined_mass: float = 0.0
	var centre_of_mass := Vector3.ZERO
	for part in stage.parts:
		var part_mass: float = part.get_current_mass()
		combined_mass += part_mass
		centre_of_mass += (part.position + part.get_center_offset()) * part_mass
	if combined_mass <= 0.0:
		return null
	centre_of_mass /= combined_mass

	# Offset from the launch site, computed in 64-bit floats so the debris starts
	# exactly where the spent parts were drawn.
	var local_origin := Vector3(
		position_x - launch_site_eci.x,
		position_y - launch_site_eci.y,
		position_z - launch_site_eci.z
	)
	var body_basis := Basis(attitude)
	var detached := DetachedStage.new()
	detached.name = "DetachedStage%d" % stage_index
	detached.planet = planet
	detached.mass = combined_mass
	detached.drag_area_m2 = maxf(stage.drag_area_m2(), 1.0)
	detached.origin_eci = launch_site_eci
	debris_root.add_child(detached)
	detached.transform = Transform3D(body_basis, local_origin + body_basis * centre_of_mass)

	# Cut the engines before the parts leave the vehicle, otherwise the exhaust
	# particles would keep burning on the spent stage forever.
	for engine in stage.engines:
		engine.set_engine_state(false, 0.0, 0.5)
	for part in stage.parts:
		part.reparent(detached, true)
		parts.erase(part)

	# Separation impulse: a small push along the vehicle's tail plus a tumble.
	var separation_direction: Vector3 = -(body_basis * Vector3.UP)
	detached.linear_velocity = orbital_velocity + separation_direction * 2.5
	detached.angular_velocity = (
		body_basis * angular_velocity
		+ Vector3(0.03, 0.06, -0.04) * randf_range(0.5, 1.5)
	)
	stage.separated = true
	stage.ignited = false
	return detached


## Activates (and ignites) a stage by index.
func activate_stage(stage_index: int) -> void:
	if stage_index < 0 or stage_index >= stages.size():
		return
	active_stage = stage_index
	var stage: RocketStage = stages[stage_index]
	if stage != null and not stage.separated:
		stage.ignited = true


# --- Telemetry --------------------------------------------------------------

func get_active_stage() -> RocketStage:
	if active_stage < 0 or active_stage >= stages.size():
		return null
	return stages[active_stage]


func get_total_mass_kg() -> float:
	var total: float = 0.0
	for part in parts:
		total += part.get_current_mass()
	return maxf(total, 1.0)


func get_fuel_remaining_kg() -> float:
	var total: float = 0.0
	for part in parts:
		total += part.fuel_remaining_kg
	return total


func get_fuel_fraction() -> float:
	if _initial_fuel_kg <= 0.0:
		return 0.0
	return clampf(get_fuel_remaining_kg() / _initial_fuel_kg, 0.0, 1.0)


func get_altitude_m() -> float:
	if planet == null:
		return 0.0
	return orbital_distance_m() - planet.radius_m


## Distance from the planet centre, in 64-bit floats, so altitude reads in
## centimetres instead of snapping to the float32 grid at planet scale.
func orbital_distance_m() -> float:
	return sqrt(position_x * position_x + position_y * position_y + position_z * position_z)


func get_local_gravity() -> float:
	if planet == null:
		return 0.0
	return OrbitalMath.gravity_magnitude_components(position_x, position_y, position_z, planet.mu)


## Velocity relative to the rotating atmosphere / surface.
func get_air_velocity() -> Vector3:
	if planet == null:
		return orbital_velocity
	return orbital_velocity - planet.get_omega_vector().cross(orbital_position)


func get_surface_speed() -> float:
	return get_air_velocity().length()


func get_orbital_speed() -> float:
	return orbital_velocity.length()


## Current thrust divided by local weight (F / (m * g_local)).
func get_twr() -> float:
	var weight: float = get_total_mass_kg() * maxf(get_local_gravity(), 0.001)
	if weight <= 0.0:
		return 0.0
	return thrust_n / weight


func get_drag_area_m2() -> float:
	var total: float = 0.0
	for part in parts:
		total += part.get_drag_area()
	return total


func get_stack_height() -> float:
	var total: float = 0.0
	for part in parts:
		total += part.get_height()
	return total


## Mass-weighted centre of mass in the vessel's local space.
func get_center_of_mass_local() -> Vector3:
	var total_mass: float = 0.0
	var moment := Vector3.ZERO
	for part in parts:
		var part_mass: float = part.get_current_mass()
		total_mass += part_mass
		moment += (part.position + part.get_center_offset()) * part_mass
	if total_mass <= 0.0:
		return Vector3.ZERO
	return moment / total_mass


## Local position where thrust is applied (the lowest engine's exit plane).
func get_exhaust_local() -> Vector3:
	var lowest: float = INF
	for part in parts:
		if part is EnginePart:
			lowest = minf(lowest, part.position.y)
	if lowest == INF:
		return Vector3.ZERO
	return Vector3(0.0, lowest, 0.0)


## Osculating orbital elements, with apsis altitudes already relative to sea level.
func get_orbit_elements() -> Dictionary:
	if planet == null:
		return {"valid": false, "apoapsis_m": -1.0, "periapsis_m": -1.0}
	return OrbitalMath.compute_elements(orbital_position, orbital_velocity, planet.mu, planet.radius_m)
