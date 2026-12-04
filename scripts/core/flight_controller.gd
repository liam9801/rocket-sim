class_name FlightController
extends Node3D
## The vehicle. A custom 6-DOF rigid-body / orbital propagator:
##
## * real thrust, mass flow and dynamic mass (dry + remaining propellant),
## * altitude-dependent Isp and thrust,
## * exponential atmosphere drag that disappears above the atmosphere ceiling,
## * engine gimbal and RCS attitude control,
## * planet-centred state so orbits can be predicted and flown,
## * multi-body gravity with a sphere-of-influence reference body,
## * analytic Keplerian time warp and touchdown detection.
##
## The node itself always stays at the world origin: the FloatingOrigin moves the
## bodies around it, which keeps float32 precision perfect at any altitude.
##
## State is held relative to the current reference body (`planet`), in 64-bit
## float components. Absolute system-frame positions are only built when a
## sphere-of-influence hand-off needs them.

signal touchdown(body_name: String, impact_speed_mps: float)
signal crashed(body_name: String, impact_speed_mps: float)
signal warp_changed(value: int)
signal warp_refused(reason: String)
signal warp_dropped(reason: String)
signal soi_changed(body_name: String)
signal gear_changed(deployed: bool)

const G0 := 9.80665
## Descent speed a hull can survive without legs, in m/s.
const SAFE_TOUCHDOWN_HULL := 1.5
## Descent speed the landing legs are rated for, in m/s.
const SAFE_TOUCHDOWN_GEAR := 6.0
## Maximum horizontal speed at contact, in m/s.
const SAFE_HORIZONTAL_SPEED := 4.0
## Maximum tilt from the local vertical at contact, in degrees.
const SAFE_TOUCHDOWN_TILT_DEG := 25.0
## Warping this close to the ground is refused.
const MIN_WARP_ALTITUDE_M := 3000.0
## Longest step the on-rails propagator takes, in seconds.
const MAX_RAIL_CHUNK_S := 600.0

## System the vessel flies in. Set by the flight scene before `launch()`.
var system: CelestialSystem = null
## Current sphere-of-influence body. Flight code reads `planet` everywhere.
var planet: PlanetData
## Body the mission launched from; the surface frame and debris hang off it.
var launch_planet: PlanetData = null

# --- Planet-centred state ---------------------------------------------------
## Position relative to the reference body's centre, in meters, held as three
## 64-bit floats. A `Vector3` is float32, so at Earth radius a physics step of a
## few centimetres would round away to nothing and the vehicle would sit on the
## pad through the first seconds of ascent.
var position_x: float = 0.0
var position_y: float = 0.0
var position_z: float = 0.0
## Float32 mirror of the position above, for the render side and the orbital
## helpers. Its half-metre quantisation does not matter there.
var orbital_position: Vector3 = Vector3.ZERO
## Velocity relative to the reference body, in m/s.
var orbital_velocity: Vector3 = Vector3.ZERO
## Body attitude in the reference frame.
var attitude: Quaternion = Quaternion.IDENTITY
## Body-frame angular velocity in rad/s (x = pitch, y = roll, z = yaw).
var angular_velocity: Vector3 = Vector3.ZERO

# --- Assembly ---------------------------------------------------------------
var parts: Array[RocketPart] = []
var stages: Array[RocketStage] = []
var landing_legs: Array[LandingLegPart] = []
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
## Launch site in the launch body's frame.
var launch_site_eci: Vector3 = Vector3.ZERO

# --- Mission state ----------------------------------------------------------
var time_warp: int = 1
var landed: bool = false
var destroyed: bool = false
var gear_deployed: bool = false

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

# --- On-rails propagation ---------------------------------------------------
var _rail_elements: Dictionary = {}
var _rail_dirty: bool = true
## Seconds propagated along the current rail since the elements were built. The
## elements are a fixed two-body solution, so every step is computed from them at
## this accumulated time and never from a drifting intermediate state.
var _rail_elapsed: float = 0.0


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
	landing_legs.clear()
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
		if part is LandingLegPart:
			landing_legs.append(part as LandingLegPart)
	for stage in stages:
		stage.initialise()
	if not stages.is_empty():
		stages[0].ignited = true
	_initial_fuel_kg = get_fuel_remaining_kg()
	active_stage = 0
	gear_deployed = false


## Places the vehicle on the pad and co-rotates it with the body surface.
##
## `start_position_eci` is where the stack stands (pad surface + clearance),
## `surface_origin_eci` is the surface point that separated stages and the
## surface frame are referenced to.
func launch(planet_data: PlanetData, start_position_eci: Vector3, surface_origin_eci: Vector3) -> void:
	planet = planet_data
	launch_planet = planet_data
	launch_site_eci = surface_origin_eci
	position_x = start_position_eci.x
	position_y = start_position_eci.y
	position_z = start_position_eci.z
	_sync_orbital_position()
	orbital_velocity = Vector3.ZERO
	if planet != null:
		orbital_velocity = planet.get_omega_vector().cross(orbital_position)
	_on_pad = true
	landed = false
	destroyed = false
	time_warp = 1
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
	_rail_dirty = true
	_update_visual_transform()


# --- Physics ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if planet == null or destroyed:
		return
	if landed:
		_ride_surface(delta)
		mission_time += delta
		_update_visual_transform()
		return
	if time_warp > TimeWarp.PHYSICAL_LIMIT:
		_step_on_rails(delta)
		return
	# Low warp runs the full model once per step, so a 5x warp is simply five
	# physics steps of the same vehicle.
	for _i in maxi(time_warp, 1):
		if landed or destroyed:
			break
		_step_physics(delta)


func _step_physics(delta: float) -> void:
	mission_time += delta
	# The bodies keep moving at real time too, so a slow lunar approach sees the
	# Moon where it actually is when the vessel arrives.
	if system != null:
		system.advance(delta)
	_read_keyboard(delta)
	throttle = move_toward(throttle, clampf(throttle_command, 0.0, 1.0), delta * 1.8)

	var altitude: float = get_altitude_m()
	var previous_altitude: float = altitude
	var density: float = Atmosphere.density_at(altitude, planet)
	var pressure_ratio: float = clampf(density / maxf(planet.sea_level_density, 0.001), 0.0, 1.0)
	var mass: float = maxf(get_total_mass_kg(), 1.0)

	var acceleration: Vector3 = _gravity_acceleration(orbital_position)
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
		if _check_ground_contact(previous_altitude):
			return

	# A hand-off is also possible without time warp, e.g. flying the last
	# thousand kilometres into the Moon's sphere of influence under thrust.
	_update_reference_body()
	_integrate_attitude(delta, pressure_ratio, mass)
	_update_visual_transform()
	_update_engine_visuals(pressure_ratio)


## Gravitational acceleration at `offset` from the reference body's centre.
##
## The reference body's own gravity is joined by every other body, with that
## body's acceleration at the reference centre subtracted. That differential form
## is what makes a sphere-of-influence hand-off continuous: the vessel never
## feels a step when it crosses from Earth's frame into the Moon's.
func _gravity_acceleration(offset: Vector3) -> Vector3:
	var acceleration: Vector3 = OrbitalMath.gravity_acceleration_components(
		offset.x, offset.y, offset.z, planet.mu
	)
	if system == null:
		return acceleration
	for body in system.bodies:
		if body == planet:
			continue
		var body_offset: Vector3 = system.relative_position(planet, body, system.time_s)
		acceleration += _point_gravity(offset - body_offset, body.mu)
		acceleration -= _point_gravity(-body_offset, body.mu)
	return acceleration


static func _point_gravity(offset: Vector3, mu: float) -> Vector3:
	var distance_squared: float = offset.length_squared()
	if distance_squared < 1.0:
		return Vector3.ZERO
	return offset / sqrt(distance_squared) * (-mu / distance_squared)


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
			and not landed
			and not destroyed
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


# --- Time warp --------------------------------------------------------------

## Requests a warp step. Returns false and emits `warp_refused` when the step is
## unsafe, so the HUD can tell the player why nothing happened.
func set_time_warp(value: int) -> bool:
	var target: int = TimeWarp.clamp_step(value)
	if target == time_warp:
		return true
	if destroyed or landed:
		warp_refused.emit("WARP UNAVAILABLE ON THE SURFACE")
		return false
	if target > TimeWarp.PHYSICAL_LIMIT:
		if throttle > 0.01 or throttle_command > 0.01:
			warp_refused.emit("CUT THROTTLE TO WARP")
			return false
		if not can_warp_here():
			warp_refused.emit("TOO LOW TO TIME WARP")
			return false
		throttle = 0.0
		_rail_dirty = true
	time_warp = target
	warp_changed.emit(time_warp)
	return true


## True when the vehicle is high enough for on-rails propagation.
func can_warp_here() -> bool:
	if planet == null or destroyed or landed:
		return false
	var altitude: float = get_altitude_m()
	if altitude < MIN_WARP_ALTITUDE_M:
		return false
	if planet.has_atmosphere() and altitude < planet.atmosphere_height_m + 1000.0:
		return false
	return true


## Steps the clock once with analytic Keplerian motion around the reference body.
func _step_on_rails(delta: float) -> void:
	if _rail_dirty or _rail_elements.is_empty():
		_rail_elements = _osculating_elements()
		_rail_elapsed = 0.0
		_rail_dirty = false
	if not bool(_rail_elements.get("valid", false)):
		_drop_warp("ORBIT TOO DEGENERATE TO WARP")
		return

	var remaining: float = delta * float(time_warp)
	var guard: int = 0
	while remaining > 0.001 and guard < 512:
		guard += 1
		var speed: float = maxf(orbital_velocity.length(), 1.0)
		var clearance: float = _nearest_clearance_m()
		var chunk: float = clampf(clearance * 0.05 / speed, 0.5, MAX_RAIL_CHUNK_S)
		chunk = minf(chunk, remaining)

		var state: Dictionary = Kepler.state_after(_rail_elements, _rail_elapsed + chunk)
		var next_position: Vector3 = state["position"]
		if next_position.length() < 1.0:
			_drop_warp("ORBIT INTEGRATION FAILED")
			return
		_rail_elapsed += chunk
		orbital_position = next_position
		orbital_velocity = state["velocity"]
		position_x = orbital_position.x
		position_y = orbital_position.y
		position_z = orbital_position.z
		system.advance(chunk)
		mission_time += chunk
		remaining -= chunk

		_update_reference_body()
		if _rails_touchdown():
			return
		if _must_drop_warp():
			return
	_update_visual_transform()


## Axis-aligned distance to the nearest surface, used to shrink warp steps so a
## rail can never tunnel through a planet.
func _nearest_clearance_m() -> float:
	var clearance: float = get_altitude_m()
	if system != null:
		clearance = minf(
			clearance,
			system.clearance_to_other_bodies(planet, orbital_position, system.time_s)
		)
	return maxf(clearance, 1.0)


func _must_drop_warp() -> bool:
	if planet == null:
		return true
	var altitude: float = get_altitude_m()
	if planet.has_atmosphere() and altitude < planet.atmosphere_height_m + 1000.0:
		_drop_warp("ATMOSPHERE - WARP CANCELLED")
		return true
	if altitude < MIN_WARP_ALTITUDE_M:
		_drop_warp("TERRAIN PROXIMITY - WARP CANCELLED")
		return true
	return false


func _drop_warp(reason: String) -> void:
	if time_warp != 1:
		time_warp = 1
		warp_changed.emit(time_warp)
		warp_dropped.emit(reason)


## Re-resolves which body's sphere of influence the vessel is inside and rebases
## the state onto it. Safe to call every warp chunk.
func _update_reference_body() -> void:
	if system == null or planet == null:
		return
	var dominant: PlanetData = system.dominant_body_at(_root_position(), system.time_s)
	if dominant == null or dominant == planet:
		return
	var old_state: PackedFloat64Array = system.state_components(planet, system.time_s)
	var new_state: PackedFloat64Array = system.state_components(dominant, system.time_s)
	var absolute_x: float = old_state[0] + position_x
	var absolute_y: float = old_state[1] + position_y
	var absolute_z: float = old_state[2] + position_z
	var absolute_vx: float = old_state[3] + orbital_velocity.x
	var absolute_vy: float = old_state[4] + orbital_velocity.y
	var absolute_vz: float = old_state[5] + orbital_velocity.z

	planet = dominant
	position_x = absolute_x - new_state[0]
	position_y = absolute_y - new_state[1]
	position_z = absolute_z - new_state[2]
	orbital_velocity = Vector3(
		absolute_vx - new_state[3],
		absolute_vy - new_state[4],
		absolute_vz - new_state[5]
	)
	_sync_orbital_position()
	_rail_dirty = true
	soi_changed.emit(planet.body_name)


## The vessel's absolute position in the system frame.
func _root_position() -> PackedFloat64Array:
	var base: PackedFloat64Array = PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	if system != null and planet != null:
		base = system.state_components(planet, system.time_s)
	return PackedFloat64Array([
		base[0] + position_x,
		base[1] + position_y,
		base[2] + position_z,
	])


# --- Touchdown --------------------------------------------------------------

## Detects the surface crossing between two physical steps and resolves it.
func _check_ground_contact(previous_altitude: float) -> bool:
	if _on_pad or planet == null:
		return false
	var altitude: float = get_altitude_m()
	if previous_altitude <= 0.0 or altitude > 0.0:
		return false
	var up: Vector3 = orbital_position.normalized()
	orbital_position = up * planet.radius_m
	position_x = orbital_position.x
	position_y = orbital_position.y
	position_z = orbital_position.z
	return _resolve_touchdown(orbital_velocity, up)


## Same resolution for the on-rails propagator.
func _rails_touchdown() -> bool:
	if planet == null:
		return false
	if get_altitude_m() > 0.0:
		return false
	var up: Vector3 = orbital_position.normalized()
	orbital_position = up * planet.radius_m
	position_x = orbital_position.x
	position_y = orbital_position.y
	position_z = orbital_position.z
	return _resolve_touchdown(orbital_velocity, up)


## Decides between a landing and a crash from the contact conditions.
func _resolve_touchdown(inertial_velocity: Vector3, up: Vector3) -> bool:
	var surface_velocity: Vector3 = planet.get_omega_vector().cross(orbital_position)
	var relative: Vector3 = inertial_velocity - surface_velocity
	var down_speed: float = -relative.dot(up)
	var horizontal: Vector3 = relative - up * relative.dot(up)
	var tilt: float = rad_to_deg(acos(clampf((Basis(attitude) * Vector3.UP).dot(up), -1.0, 1.0)))
	var limit: float = SAFE_TOUCHDOWN_GEAR if gear_deployed else SAFE_TOUCHDOWN_HULL

	if not planet.landable:
		_crash(planet.body_name, maxf(down_speed, 0.0), "THIS BODY CANNOT BE LANDED ON")
		return true
	if down_speed > 0.0 and down_speed <= limit and horizontal.length() <= SAFE_HORIZONTAL_SPEED and tilt <= SAFE_TOUCHDOWN_TILT_DEG:
		_land(planet.body_name, down_speed)
	else:
		_crash(planet.body_name, maxf(down_speed, 0.0), "")
	return true


func _land(body_name: String, impact_speed_mps: float) -> void:
	landed = true
	time_warp = 1
	throttle = 0.0
	throttle_command = 0.0
	thrust_n = 0.0
	orbital_velocity = planet.get_omega_vector().cross(orbital_position)
	angular_velocity = Vector3.ZERO
	_update_engine_visuals(0.0)
	_update_visual_transform()
	warp_changed.emit(time_warp)
	touchdown.emit(body_name, impact_speed_mps)


func _crash(body_name: String, impact_speed_mps: float, reason: String) -> void:
	destroyed = true
	time_warp = 1
	throttle = 0.0
	throttle_command = 0.0
	thrust_n = 0.0
	orbital_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_update_engine_visuals(0.0)
	_update_visual_transform()
	warp_changed.emit(time_warp)
	if not reason.is_empty():
		warp_refused.emit(reason)
	crashed.emit(body_name, impact_speed_mps)


## Holds a landed vehicle in place.
##
## The planet meshes and the surface frame are drawn without spin, so a landed
## vessel is frozen in the body frame: nothing drifts, and the ground under the
## legs stays exactly where it was drawn.
func _ride_surface(_delta: float) -> void:
	orbital_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


# --- Landing gear -----------------------------------------------------------

## Toggles every landing leg on the vehicle.
func toggle_gear() -> void:
	set_gear(not gear_deployed)


func set_gear(deployed: bool) -> void:
	if destroyed:
		return
	gear_deployed = deployed
	for leg in landing_legs:
		leg.set_deployed(deployed)
	gear_changed.emit(gear_deployed)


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
		var key: int = (event as InputEventKey).physical_keycode
		match key:
			KEY_SPACE:
				request_stage()
			KEY_T:
				toggle_safety()
			KEY_X:
				throttle_command = 0.0
			KEY_G:
				toggle_gear()
			KEY_1:
				set_time_warp(1)
			KEY_2:
				set_time_warp(5)
			KEY_3:
				set_time_warp(50)
			KEY_4:
				set_time_warp(1000)
			KEY_5:
				set_time_warp(10000)
			KEY_PERIOD:
				set_time_warp(TimeWarp.faster(time_warp))
			KEY_COMMA:
				set_time_warp(TimeWarp.slower(time_warp))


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
## `debris_root` lives inside the floating origin's surface frame, so the body
## keeps small local coordinates next to the camera.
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

	# Debris is referenced to the launch site while it is over the launch body,
	# otherwise to the current body's centre.
	var frame_origin := Vector3.ZERO
	if planet == launch_planet:
		frame_origin = launch_site_eci
	var local_origin := Vector3(
		position_x - frame_origin.x,
		position_y - frame_origin.y,
		position_z - frame_origin.z
	)
	var body_basis := Basis(attitude)
	var detached := DetachedStage.new()
	detached.name = "DetachedStage%d" % stage_index
	detached.planet = planet
	detached.mass = combined_mass
	detached.drag_area_m2 = maxf(stage.drag_area_m2(), 1.0)
	detached.origin_eci = frame_origin
	debris_root.add_child(detached)
	detached.transform = Transform3D(body_basis, local_origin + body_basis * centre_of_mass)

	# Cut the engines before the parts leave the vehicle, otherwise the exhaust
	# particles would keep burning on the spent stage forever.
	for engine in stage.engines:
		engine.set_engine_state(false, 0.0, 0.5)
	for part in stage.parts:
		if part is LandingLegPart:
			landing_legs.erase(part as LandingLegPart)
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


## Distance from the reference body's centre, in 64-bit floats, so altitude reads
## in centimetres instead of snapping to the float32 grid at planet scale.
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


func get_body_name() -> String:
	return planet.body_name if planet != null else "---"


## Osculating elements around the reference body, ready for the map view.
func _osculating_elements() -> Dictionary:
	if planet == null:
		return {"valid": false}
	return Kepler.elements(orbital_position, orbital_velocity, planet.mu)


## Raw osculating solution, including the perifocal basis, for the map view.
func get_orbit_solution() -> Dictionary:
	return _osculating_elements()


## Osculating orbital elements, with apsis altitudes already relative to sea level.
func get_orbit_elements() -> Dictionary:
	if planet == null:
		return {"valid": false, "apoapsis_m": -1.0, "periapsis_m": -1.0}
	var el: Dictionary = _osculating_elements()
	var result := {
		"valid": bool(el.get("valid", false)),
		"eccentricity": float(el.get("e", 0.0)),
		"semi_major_m": float(el.get("a", 0.0)),
		"apoapsis_m": -1.0,
		"periapsis_m": -1.0,
		"period_s": float(el.get("period_s", 0.0)),
		"inclination_deg": float(el.get("inclination_deg", 0.0)),
		"hyperbolic": bool(el.get("hyperbolic", false)),
	}
	if not bool(result["valid"]):
		return result
	var periapsis: float = float(el["periapsis_m"]) - planet.radius_m
	result["periapsis_m"] = periapsis
	if not bool(el["hyperbolic"]):
		result["apoapsis_m"] = float(el["apoapsis_m"]) - planet.radius_m
	return result


## The live predicted trajectory in the reference body's frame, for the map.
func get_predicted_track(samples: int = 220) -> PackedVector3Array:
	var el: Dictionary = _osculating_elements()
	return Kepler.sample(el, samples)


## Positions of the orbit's apsides relative to the reference body.
func get_apsis_points() -> Dictionary:
	return Kepler.apsis_points(_osculating_elements())


## Predicted close approaches with other bodies over the next `horizon_s`.
##
## Each entry: `body`, `time_s` (from now), `distance_m` to the body centre,
## `altitude_m` above its surface and `position` in the reference frame.
func get_encounters(horizon_s: float = 2592000.0) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if system == null or planet == null:
		return found
	var el: Dictionary = _osculating_elements()
	if not bool(el.get("valid", false)):
		return found
	var horizon: float = horizon_s
	var period: float = float(el.get("period_s", 0.0))
	if period > 0.0:
		horizon = minf(horizon, period * 1.5)
	var steps: int = 200
	var step_time: float = horizon / float(steps)

	for body in system.bodies:
		if body == planet:
			continue
		var soi: float = body.get_soi_radius_m()
		if not is_finite(soi):
			continue
		var best_time: float = -1.0
		var best_distance: float = INF
		var best_position := Vector3.ZERO
		for i in steps + 1:
			var t: float = step_time * float(i)
			var state: Dictionary = Kepler.state_after(el, t)
			var predicted: Vector3 = state["position"]
			var target: Vector3 = system.relative_position(planet, body, system.time_s + t)
			var distance: float = (predicted - target).length()
			if distance < best_distance:
				best_distance = distance
				best_time = t
				best_position = predicted
		# Refine the closest approach inside the bracket before reporting it.
		if best_distance <= soi * 1.5 and best_time >= 0.0:
			for j in 24:
				var t: float = best_time - step_time + step_time * 2.0 * float(j) / 23.0
				if t < 0.0:
					continue
				var state: Dictionary = Kepler.state_after(el, t)
				var predicted: Vector3 = state["position"]
				var target: Vector3 = system.relative_position(planet, body, system.time_s + t)
				var distance: float = (predicted - target).length()
				if distance < best_distance:
					best_distance = distance
					best_time = t
					best_position = predicted
		if best_distance <= soi:
			found.append({
				"body": body,
				"body_name": body.body_name,
				"time_s": best_time,
				"distance_m": best_distance,
				"altitude_m": best_distance - body.radius_m,
				"position": best_position,
			})
	return found


## Bodies the map should label around the current reference body.
func get_map_bodies() -> Array[PlanetData]:
	var result: Array[PlanetData] = []
	if system == null or planet == null:
		return result
	for body in system.bodies:
		if body == planet or not body.render_mesh:
			continue
		result.append(body)
	return result
