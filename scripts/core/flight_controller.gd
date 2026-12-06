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
signal assist_changed(mode: int)
signal target_changed(body_name: String)

## Steering assists. They hold the nose on a direction for the player, which is
## how an ascent to orbit is flown without fighting the stick.
## * PROGRADE / RETROGRADE hold the velocity vector,
## * ASCENT flies the gravity turn: vertical off the pad, then over to the east
##   on an altitude schedule, then level at orbital altitude to circularise.
enum Assist { OFF, PROGRADE, RETROGRADE, ASCENT }

## Fastest the assist may swing the nose, in rad/s.
const ASSIST_STEER_RATE := 0.55
## Orbit height that counts as a useful ascent, in metres. At the SIM scale
## Earth is 315 km in radius with a 30 km atmosphere, so a low orbit sits around
## 60 km rather than the 100 km an Earth-sized world needs.
const ASSIST_APOAPSIS_M := 45000.0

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

# --- Aerodynamic heating ----------------------------------------------------
## Share of the Sutton-Graves stagnation-point flux that reaches the skin. A
## long stack keeps most of the stagnation heat in the shock layer, but a
## blunt entry still puts enough into the hull to make it glow.
const HEATING_SHAPE_FACTOR := 0.25
## Sutton-Graves constant for air, in SI units (W/m^2 at 1 kg/m^3, 1 m nose, 1 m/s).
const SUTTON_GRAVES_CONSTANT := 1.7415e-4
## Effective thermal mass of the hull, in joules per square metre per kelvin.
## About a 3 mm aluminium skin, which heats in tens of seconds rather than
## hours, so an entry visibly cooks the vehicle.
const HULL_HEAT_CAPACITY := 3000.0
## Emissivity of the painted skin, used for radiative cooling.
const HULL_EMISSIVITY := 0.85
const STEFAN_BOLTZMANN := 5.670374419e-8
## Ambient air temperature, in kelvin.
const AMBIENT_TEMPERATURE_K := 293.15
## Skin temperature at which the airframe is lost, in degrees Celsius.
const HULL_TEMPERATURE_LIMIT_C := 2200.0
## Dynamic pressure the airframe is rated for, in pascals. This game now flies
## Spaceflight Simulator's parts and ascent profile - small, very powerful
## rockets with little drag - so a normal ascent passes 200-300 kPa and the
## airframe is only lost in a genuinely violent, unguided dive.
const MAX_Q_LIMIT_PA := 900000.0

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
## Active steering assist (`Assist`). Manual stick input clears it.
var assist_mode: int = Assist.OFF

## Current gimbal deflection in radians (visual / telemetry only).
var gimbal_pitch: float = 0.0
var gimbal_yaw: float = 0.0

## Turn rates the stick commands, in rad/s. Roughly 17 deg/s of pitch and yaw
## turns the stack briskly without snapping it out of the camera's view.
var pitch_rate_limit: float = 0.30
var yaw_rate_limit: float = 0.30
var roll_rate_limit: float = 0.90
## How quickly the vehicle reaches the commanded rate, in 1/s.
var attitude_response: float = 9.0

var mission_time: float = 0.0
## Thrust produced by the last physics step, in newtons.
var thrust_n: float = 0.0
## Launch site in the launch body's frame.
var launch_site_eci: Vector3 = Vector3.ZERO

# --- Aerodynamic state ------------------------------------------------------
## Dynamic pressure at the last physics step, in pascals.
var dynamic_pressure_pa: float = 0.0
## Aerodynamic heat flux into the skin at the last physics step, in W/m^2.
var heat_flux_w_m2: float = 0.0
## Bulk skin temperature in degrees Celsius. Rises while the vehicle pushes
## through air and cools by radiation once it is out of the flow.
var hull_temperature_c: float = 20.0
## 0..1 glow strength for the view, from dull red to white hot.
var heat_glow: float = 0.0
## Why the vehicle was lost, empty while it is still flying.
var loss_reason: String = ""
## Impact or break-up speed, in m/s, for the loss report.
var loss_speed_mps: float = 0.0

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

# --- Destination ------------------------------------------------------------
## Body the player picked as a destination in the map. Null when none is set.
var target: PlanetData = null
## Cached destination geometry: the encounter prediction is a few hundred Kepler
## evaluations, so it is refreshed on a timer instead of every HUD frame.
var _target_cache: Dictionary = {}
var _target_cache_ms: int = -100000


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
	assist_mode = Assist.OFF
	dynamic_pressure_pa = 0.0
	heat_flux_w_m2 = 0.0
	hull_temperature_c = 20.0
	heat_glow = 0.0
	loss_reason = ""
	loss_speed_mps = 0.0
	_rail_dirty = true
	_update_visual_transform()


# --- Physics ----------------------------------------------------------------

func _physics_process(delta: float) -> void:
	if planet == null or destroyed:
		return
	if landed:
		# A landed vehicle is not a dead end: open the throttle wide enough to
		# beat local weight and the stack lifts off again. This is what makes a
		# landing on another body part of the flight instead of the end of it.
		if _ready_to_lift_off():
			_lift_off()
		else:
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
	_update_heating(delta, density)
	if destroyed:
		return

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


## Dynamic pressure and skin heating for this step.
##
## The heat flux uses the Sutton-Graves relation for a stagnation point, scaled
## down for a slender stack. The skin then heats by whatever the flux delivers
## and radiates as a grey body, so a long shallow entry cooks the hull while a
## steep one sheds the energy in seconds. Exceeding either limit destroys the
## vehicle with a reason the HUD can show.
func _update_heating(delta: float, density: float) -> void:
	var speed: float = get_air_velocity().length()
	dynamic_pressure_pa = 0.5 * density * speed * speed
	var nose_radius: float = maxf(get_stack_radius(), 0.4)
	if density > 0.0 and speed > 40.0:
		heat_flux_w_m2 = (
			HEATING_SHAPE_FACTOR
			* SUTTON_GRAVES_CONSTANT
			* sqrt(density / nose_radius)
			* speed * speed * speed
		)
	else:
		heat_flux_w_m2 = 0.0

	var skin_kelvin: float = hull_temperature_c + 273.15
	var radiated: float = STEFAN_BOLTZMANN * HULL_EMISSIVITY * (
		pow(skin_kelvin, 4.0) - pow(AMBIENT_TEMPERATURE_K, 4.0)
	)
	var net_flux: float = heat_flux_w_m2 - radiated
	hull_temperature_c += net_flux * delta / HULL_HEAT_CAPACITY
	hull_temperature_c = maxf(hull_temperature_c, -80.0)
	heat_glow = clampf(inverse_lerp(320.0, HULL_TEMPERATURE_LIMIT_C, hull_temperature_c), 0.0, 1.0)

	if hull_temperature_c >= HULL_TEMPERATURE_LIMIT_C:
		_crash(
			planet.body_name,
			speed,
			"HULL BURNED THROUGH AT %.0f KM" % (get_altitude_m() / 1000.0)
		)
		return
	if dynamic_pressure_pa > MAX_Q_LIMIT_PA:
		_crash(
			planet.body_name,
			speed,
			"AIRFRAME FAILED AT %.0f kPa" % (dynamic_pressure_pa / 1000.0)
		)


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


## Turns stick input into a body rate. This is a fly-by-wire controller: the
## stick asks for a turn rate and the vehicle holds exactly that rate, so the
## same input flies the same way on a full first stage, a coasting upper stage
## or an empty tank. Releasing the stick stops the rotation instead of leaving
## the stack tumbling, which is what made the old torque model so hard to fly.
##
## The gimbal deflection still drives the thrust vector, so the exhaust visibly
## swings and the vehicle picks up a small sideways push while turning.
func _integrate_attitude(delta: float, _pressure_ratio: float, _mass: float) -> void:
	# The stick always wins: taking the controls off the assist is what a player
	# expects, and it keeps the assist from fighting a deliberate override.
	if assist_mode != Assist.OFF and _has_manual_attitude_input():
		set_assist(Assist.OFF)
	if assist_mode != Assist.OFF:
		_steer_assist(delta)
		return

	var stage: RocketStage = get_active_stage()
	var max_gimbal: float = deg_to_rad(6.0)
	if stage != null and not stage.engines.is_empty() and stage.engines[0].data != null:
		max_gimbal = deg_to_rad(stage.engines[0].data.max_gimbal_deg)
	var target_pitch: float = clampf(pitch_command, -1.0, 1.0) * max_gimbal
	var target_yaw: float = clampf(yaw_command, -1.0, 1.0) * max_gimbal
	gimbal_pitch = move_toward(gimbal_pitch, target_pitch, delta * max_gimbal * 4.0)
	gimbal_yaw = move_toward(gimbal_yaw, target_yaw, delta * max_gimbal * 4.0)

	var target_rate := Vector3(
		clampf(pitch_command, -1.0, 1.0) * pitch_rate_limit,
		clampf(roll_command, -1.0, 1.0) * roll_rate_limit,
		-clampf(yaw_command, -1.0, 1.0) * yaw_rate_limit
	)
	# Exact exponential approach: direct enough to feel responsive, smooth enough
	# that a tap of the joystick does not spin the vehicle.
	var blend: float = 1.0 - exp(-attitude_response * delta)
	angular_velocity = angular_velocity.lerp(target_rate, blend)
	_rotate_attitude(angular_velocity, delta)


## True when the player is pushing the stick (or a turn key) hard enough that
## the assist should stand down.
func _has_manual_attitude_input() -> bool:
	return (
		absf(pitch_command) > 0.02
		or absf(yaw_command) > 0.02
		or absf(roll_command) > 0.02
	)


## Requests a steering assist. `Assist.OFF` hands the controls back.
func set_assist(mode: int) -> void:
	var wanted: int = clampi(mode, Assist.OFF, Assist.ASCENT)
	if wanted == assist_mode:
		return
	assist_mode = wanted
	assist_changed.emit(assist_mode)


## Toggles one assist: selecting the active one turns it off.
func toggle_assist(mode: int) -> void:
	set_assist(Assist.OFF if assist_mode == mode else mode)


## Swings the nose onto the assist's target direction.
##
## The error is turned into a world rotation axis, brought into the body frame
## and fed to the same rate controller the stick uses, so the assist is as
## smooth as a thumb and never snaps the stack.
func _steer_assist(delta: float) -> void:
	if assist_mode == Assist.ASCENT:
		_run_ascent_autopilot()

	var nose: Vector3 = (Basis(attitude) * Vector3.UP).normalized()
	var target: Vector3 = _assist_target_direction()
	if target.length_squared() < 0.0001:
		target = nose
	target = target.normalized()

	var world_rate := Vector3.ZERO
	var axis: Vector3 = nose.cross(target)
	var angle: float = nose.angle_to(target)
	if axis.length_squared() > 1.0e-8 and angle > 0.001:
		world_rate = axis.normalized() * minf(angle * 2.2, ASSIST_STEER_RATE)
	var body_rate: Vector3 = attitude.inverse() * world_rate

	# The assist steers with the gimbal neutral, so the exhaust keeps pointing
	# down the stack instead of adding an unwanted sideways push.
	gimbal_pitch = move_toward(gimbal_pitch, 0.0, delta * 0.4)
	gimbal_yaw = move_toward(gimbal_yaw, 0.0, delta * 0.4)
	angular_velocity = angular_velocity.lerp(body_rate, 1.0 - exp(-attitude_response * delta))
	_rotate_attitude(angular_velocity, delta)


## Shuts the engine down once the ascent has closed an orbit. The autopilot
## never opens the throttle: the player still flies the burn, and only the
## cut-off that finishes it is automatic.
func _run_ascent_autopilot() -> void:
	var periapsis: float = float(get_orbit_elements().get("periapsis_m", -1.0))
	if periapsis >= ASSIST_APOAPSIS_M:
		throttle_command = 0.0


## Direction the active assist is aiming the nose at.
func _assist_target_direction() -> Vector3:
	match assist_mode:
		Assist.PROGRADE:
			if orbital_velocity.length() > 5.0:
				return orbital_velocity.normalized()
		Assist.RETROGRADE:
			if orbital_velocity.length() > 5.0:
				return -orbital_velocity.normalized()
		Assist.ASCENT:
			return ascent_target_direction()
	return (Basis(attitude) * Vector3.UP).normalized()


## Nose direction the ascent assist wants: a classic gravity turn to the east,
## then level at orbital altitude so the burn raises the periapsis.
## Nose direction for the ascent: a classic gravity turn to the east.
##
## Off the pad the stack climbs straight up, then it is tipped over in steps as
## the air thins. The turn is finished by 26 km, which is just under the top of
## this world's 30 km atmosphere: holding a climb past that would overshoot the
## 60 km orbit the vehicle is aiming for.
func ascent_target_direction() -> Vector3:
	var up: Vector3 = get_up_direction()
	var east: Vector3 = get_east_direction()
	var altitude: float = get_altitude_m()
	var horizontal: Vector3 = orbital_velocity - up * orbital_velocity.dot(up)
	if altitude < 22000.0 or horizontal.length() < 200.0:
		var pitch: float = deg_to_rad(ascent_pitch_deg())
		return (up * cos(pitch) + east * sin(pitch)).normalized()

	# Out of the air the nose is held at the angle whose vertical thrust exactly
	# cancels the weight left over after the centrifugal relief. The rest of the
	# thrust accelerates sideways, the orbit closes, and the same law flattens
	# the stack onto the horizon as the speed approaches orbital.
	var radius: float = orbital_distance_m()
	var centrifugal: float = horizontal.length_squared() / maxf(radius, 1.0)
	# Damping the climb rate as well as the weight keeps the trajectory from
	# ballooning the apoapsis: a stack that is still climbing is pointed flatter
	# until the climb settles, which is what closes the orbit instead of
	# stretching it.
	var vertical_speed: float = orbital_velocity.dot(up)
	var needed: float = maxf(get_local_gravity() - centrifugal - vertical_speed / 25.0, 0.0)
	var accel: float = maxf(thrust_n / maxf(get_total_mass_kg(), 1.0), 0.1)
	var lift: float = clampf(needed / accel, 0.0, 1.0)
	var downrange: Vector3 = horizontal.normalized()
	return (up * lift + downrange * sqrt(maxf(1.0 - lift * lift, 0.0))).normalized()


## Tilt off the local vertical for the atmospheric part of the ascent, degrees.
## This world is 315 km across with a 30 km atmosphere, so the turn has to be
## much flatter than on a real Earth: the stack is 82 degrees off vertical by
## 22 km, which puts the thrust into horizontal speed instead of altitude.
func ascent_pitch_deg() -> float:
	var altitude: float = get_altitude_m()
	if altitude < 500.0:
		return 0.0
	if altitude < 4000.0:
		return 30.0 * (altitude - 500.0) / 3500.0
	if altitude < 12000.0:
		return 30.0 + 35.0 * (altitude - 4000.0) / 8000.0
	if altitude < 22000.0:
		return 65.0 + 17.0 * (altitude - 12000.0) / 10000.0
	return 82.0


## Local vertical, i.e. away from the reference body's centre.
func get_up_direction() -> Vector3:
	if orbital_position.length_squared() < 1.0:
		return Vector3.UP
	return orbital_position.normalized()


## East, the direction the surface turns towards: the cheap way into orbit.
func get_east_direction() -> Vector3:
	var east := Vector3.ZERO
	if planet != null:
		east = planet.get_omega_vector().cross(orbital_position)
	if east.length_squared() < 1.0:
		east = get_up_direction().cross(Vector3.FORWARD)
	if east.length_squared() < 0.0001:
		east = Vector3.RIGHT
	return east.normalized()


## Angle between the nose and the local vertical, in degrees (0 = straight up).
func get_pitch_from_vertical_deg() -> float:
	var nose: Vector3 = (Basis(attitude) * Vector3.UP).normalized()
	return rad_to_deg(acos(clampf(nose.dot(get_up_direction()), -1.0, 1.0)))


## Angle between the nose and the velocity vector, in degrees (0 = prograde).
func get_prograde_offset_deg() -> float:
	if orbital_velocity.length() < 5.0:
		return 0.0
	var nose: Vector3 = (Basis(attitude) * Vector3.UP).normalized()
	return rad_to_deg(acos(clampf(nose.dot(orbital_velocity.normalized()), -1.0, 1.0)))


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


# --- Time warp --------------------------------------------------------------

## Requests a warp step. Returns false and emits `warp_refused` when the step is
## unsafe, so the HUD can tell the player why nothing happened.
func set_time_warp(value: int) -> bool:
	var target: int = TimeWarp.clamp_step(value)
	if target == time_warp:
		return true
	if destroyed:
		warp_refused.emit("WARP UNAVAILABLE")
		return false
	if landed:
		warp_refused.emit("THROTTLE UP TO LIFT OFF FIRST")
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
		# A step may cover a good fraction of the current altitude and still never
		# reach the surface (the body is a sphere, so passing it means covering
		# the clearance first). 0.05 was so conservative that a low orbit needed
		# thousands of rail chunks per warp step, which capped the real warp rate
		# at a few thousand times whatever the ladder said.
		var chunk: float = clampf(clearance * 0.4 / speed, 1.0, MAX_RAIL_CHUNK_S)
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
		return true
	var reason := "IMPACT TOO FAST FOR THE HULL"
	if gear_deployed and down_speed <= SAFE_TOUCHDOWN_GEAR:
		reason = "LEGS BROKE THROUGH THE SURFACE"
	if tilt > SAFE_TOUCHDOWN_TILT_DEG:
		reason = "LOST CONTROL AT TOUCHDOWN - %.0f DEG TILT" % tilt
	elif horizontal.length() > SAFE_HORIZONTAL_SPEED:
		reason = "DRAGGED SIDEWAYS AT %.0f M/S" % horizontal.length()
	elif gear_deployed and down_speed > SAFE_TOUCHDOWN_GEAR:
		reason = "TOO FAST FOR THE LANDING LEGS"
	_crash(planet.body_name, maxf(down_speed, 0.0), reason)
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
	dynamic_pressure_pa = 0.0
	heat_flux_w_m2 = 0.0
	loss_reason = reason
	loss_speed_mps = impact_speed_mps
	orbital_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_update_engine_visuals(0.0)
	_update_visual_transform()
	warp_changed.emit(time_warp)
	if not reason.is_empty():
		warp_refused.emit(reason)
	crashed.emit(body_name, impact_speed_mps)


## True when the engine is lit hard enough to lift the stack off the surface.
## The command is compared at full spool, so a half-open throttle that cannot
## beat local gravity keeps the vehicle on the ground instead of sinking it.
func _ready_to_lift_off() -> bool:
	if not landed or planet == null:
		return false
	var stage: RocketStage = get_active_stage()
	if stage == null or not stage.ignited or stage.separated or stage.fuel_remaining_kg <= 0.0:
		return false
	if throttle_command < 0.2:
		return false
	var weight: float = get_total_mass_kg() * maxf(get_local_gravity(), 0.001)
	return stage.get_thrust_n(1.0) * throttle_command > weight * 1.12


## Releases the vehicle from the surface with the engine already spooled.
func _lift_off() -> void:
	landed = false
	_on_pad = false
	throttle = clampf(throttle_command, 0.0, 1.0)
	orbital_velocity = planet.get_omega_vector().cross(orbital_position)
	_update_reference_body()
	_update_visual_transform()
	_update_engine_visuals(0.5)


## Holds a landed vehicle in place.
##
## The planet meshes and the surface frame are drawn without spin, so a landed
## vessel is frozen in the body frame: nothing drifts, and the ground under the
## legs stays exactly where it was drawn.
func _ride_surface(delta: float) -> void:
	orbital_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	# On the ground there is no airflow, so a hot hull cools by radiation alone.
	heat_flux_w_m2 = 0.0
	dynamic_pressure_pa = 0.0
	hull_temperature_c = move_toward(hull_temperature_c, 20.0, 9.0 * delta)
	heat_glow = clampf(inverse_lerp(320.0, HULL_TEMPERATURE_LIMIT_C, hull_temperature_c), 0.0, 1.0)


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
			KEY_F:
				toggle_assist(Assist.PROGRADE)
			KEY_H:
				toggle_assist(Assist.RETROGRADE)
			KEY_R:
				toggle_assist(Assist.ASCENT)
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
			KEY_6:
				set_time_warp(100000)
			KEY_7:
				set_time_warp(1000000)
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


# --- Destination ------------------------------------------------------------

## Selects `body` as the destination. Selecting the target again clears it.
func set_target(body: PlanetData) -> void:
	if body == null or body == target:
		target = null
	else:
		target = body
	_target_cache.clear()
	_target_cache_ms = -100000
	target_changed.emit(get_target_name())


func clear_target() -> void:
	if target == null:
		return
	target = null
	_target_cache.clear()
	_target_cache_ms = -100000
	target_changed.emit("")


func has_target() -> bool:
	return target != null


func get_target_name() -> String:
	return target.body_name if target != null else ""


## Everything guidance needs to know about the selected destination.
##
## Rebuilt a few times a second rather than per frame: the encounter search is a
## couple of hundred Kepler evaluations and the HUD, the map and the view all
## read the same answer.
func get_target_state() -> Dictionary:
	var now: int = Time.get_ticks_msec()
	if not _target_cache.is_empty() and now - _target_cache_ms < 200:
		return _target_cache
	_target_cache_ms = now
	_target_cache = _compute_target_state()
	return _target_cache


func _compute_target_state() -> Dictionary:
	var state := {
		"valid": false,
		"body_name": "",
		"relation": "",
		"distance_m": 0.0,
		"relative_speed_mps": 0.0,
		"closing_mps": 0.0,
		"inside_soi": false,
		"soi_radius_m": 0.0,
		"encounter_time_s": -1.0,
		"encounter_altitude_m": -1.0,
		"transfer": {},
		"descent": {},
	}
	if target == null or planet == null or system == null:
		return state
	state["body_name"] = target.body_name
	state["soi_radius_m"] = target.get_soi_radius_m()
	state["relation"] = _target_relation()

	var offset := Vector3.ZERO
	var target_velocity := Vector3.ZERO
	if target != planet:
		offset = system.relative_position(planet, target, system.time_s)
		target_velocity = system.relative_velocity(planet, target, system.time_s)
	var distance: float = offset.length()
	state["distance_m"] = distance
	state["inside_soi"] = target == planet or distance <= float(state["soi_radius_m"])
	if distance > 1.0:
		var relative: Vector3 = orbital_velocity - target_velocity
		state["relative_speed_mps"] = relative.length()
		state["closing_mps"] = -relative.dot(offset / distance)

	if target != planet and not bool(state["inside_soi"]):
		var encounter: Dictionary = _target_encounter()
		state["encounter_time_s"] = float(encounter.get("time_s", -1.0))
		state["encounter_altitude_m"] = float(encounter.get("altitude_m", -1.0))
	state["transfer"] = _hohmann_plan()
	state["descent"] = get_descent_state()
	state["valid"] = true
	return state


## How the target sits in the system tree relative to the current body.
func _target_relation() -> String:
	if target == null or planet == null:
		return ""
	if target == planet:
		return "reference"
	if target.parent_body == planet:
		return "moon"
	if target == planet.parent_body:
		return "parent"
	if planet.parent_body != null and target.parent_body == planet.parent_body:
		return "sibling"
	return "other"


## Closest approach with the target over the next orbit, from the same Kepler
## solution the warp will fly.
func _target_encounter() -> Dictionary:
	var result := {"time_s": -1.0, "altitude_m": -1.0, "distance_m": -1.0}
	if target == null or planet == null or system == null:
		return result
	var el: Dictionary = _osculating_elements()
	if not bool(el.get("valid", false)):
		return result
	var horizon: float = 2592000.0
	var period: float = float(el.get("period_s", 0.0))
	if period > 0.0:
		horizon = clampf(period * 1.5, 21600.0, 2592000.0)
	var steps: int = 180
	var step_time: float = horizon / float(steps)

	var best_time: float = -1.0
	var best_distance: float = INF
	for i in steps + 1:
		var t: float = step_time * float(i)
		var state: Dictionary = Kepler.state_after(el, t)
		var predicted: Vector3 = state["position"]
		var at: Vector3 = system.relative_position(planet, target, system.time_s + t)
		var distance: float = (predicted - at).length()
		if distance < best_distance:
			best_distance = distance
			best_time = t
	# Refine the bracket, so the reported encounter is not quantised to a step.
	if best_time >= 0.0:
		for j in 24:
			var t: float = best_time - step_time + step_time * 2.0 * float(j) / 23.0
			if t < 0.0:
				continue
			var state: Dictionary = Kepler.state_after(el, t)
			var predicted: Vector3 = state["position"]
			var at: Vector3 = system.relative_position(planet, target, system.time_s + t)
			var distance: float = (predicted - at).length()
			if distance < best_distance:
				best_distance = distance
				best_time = t
	# A closest approach that never gets near the target is not an encounter. The
	# search always has a minimum somewhere, and reporting it would tell the pilot
	# to coast at a planet that is a hundred million kilometres away.
	var soi: float = target.get_soi_radius_m()
	if not is_finite(soi) or best_distance > soi * 1.5:
		return result
	result["time_s"] = best_time
	result["distance_m"] = best_distance
	result["altitude_m"] = best_distance - target.radius_m
	return result


## Hohmann transfer from the current body's orbit to a sibling body's orbit.
##
## `window_s` counts down to the departure phase angle, `delta_v_mps` is the
## heliocentric burn that starts the transfer and `burn` says which way to point
## it. Only siblings around the same parent have a Hohmann solution; a moon or
## the parent itself is flown with the encounter prediction instead.
func _hohmann_plan() -> Dictionary:
	var plan := {"valid": false}
	if target == null or planet == null or system == null:
		return plan
	# Two shapes of Hohmann transfer: between two bodies around their common
	# parent (Earth to Mars around the Sun), and from the vehicle's own orbit out
	# to a moon of the current body (low Earth orbit to the Moon around Earth).
	var relation: String = _target_relation()
	var centre: PlanetData = null
	var r1: float = 0.0
	var r2: float = 0.0
	var period1: float = 0.0
	var period2: float = target.get_orbit_period_s()
	var start_angle: float = 0.0
	var target_angle: float = 0.0
	if relation == "sibling":
		centre = planet.parent_body
		if centre == null:
			return plan
		r1 = planet.orbit_radius_km * 1000.0
		r2 = target.orbit_radius_km * 1000.0
		period1 = planet.get_orbit_period_s()
		var body_state: PackedFloat64Array = system.state_components(planet, system.time_s)
		var centre_state: PackedFloat64Array = system.state_components(centre, system.time_s)
		var target_state: PackedFloat64Array = system.state_components(target, system.time_s)
		start_angle = atan2(body_state[2] - centre_state[2], body_state[0] - centre_state[0])
		target_angle = atan2(target_state[2] - centre_state[2], target_state[0] - centre_state[0])
	elif relation == "moon":
		centre = planet
		r1 = orbital_distance_m()
		r2 = target.orbit_radius_km * 1000.0
		start_angle = atan2(orbital_position.z, orbital_position.x)
		var offset: Vector3 = system.relative_position(planet, target, system.time_s)
		target_angle = atan2(offset.z, offset.x)
		if r1 > 0.0 and centre.mu > 0.0:
			period1 = TAU * sqrt(r1 * r1 * r1 / centre.mu)
	else:
		return plan
	if r1 <= 0.0 or r2 <= 0.0 or period1 <= 0.0 or period2 <= 0.0 or centre.mu <= 0.0:
		return plan

	var mu: float = centre.mu
	var a_transfer: float = (r1 + r2) * 0.5
	var transfer_time: float = PI * sqrt(a_transfer * a_transfer * a_transfer / mu)
	var v1: float = sqrt(mu / r1)
	var delta_v: float = v1 * (sqrt(2.0 * r2 / (r1 + r2)) - 1.0)
	var n1: float = TAU / period1
	var n2: float = TAU / period2
	# The target must be this far ahead of the departure point when the burn
	# happens, so it arrives at the far side of the transfer at the same time.
	var required_phase: float = PI - n2 * transfer_time
	var phase: float = wrapf(target_angle - start_angle, -PI, PI)

	var synodic: float = n2 - n1
	var window_s: float = -1.0
	if absf(synodic) > 1.0e-12:
		window_s = fposmod(required_phase - phase, TAU) / synodic
		if window_s < 0.0:
			window_s += TAU / absf(synodic)

	plan = {
		"valid": true,
		"centre_name": centre.body_name,
		"parent_name": centre.body_name,
		"transfer_time_s": transfer_time,
		"delta_v_mps": absf(delta_v),
		"burn": "PROGRADE" if delta_v >= 0.0 else "RETROGRADE",
		"phase_deg": rad_to_deg(phase),
		"required_phase_deg": rad_to_deg(required_phase),
		"window_s": window_s,
		"window_open": window_s >= 0.0 and window_s <= 43200.0,
	}
	return plan


## Numbers the landing director needs: how fast the vehicle is falling, how much
## the engines can brake and whether it is already too late to stop.
func get_descent_state() -> Dictionary:
	var result := {
		"altitude_m": 0.0,
		"vertical_mps": 0.0,
		"horizontal_mps": 0.0,
		"available_accel": 0.0,
		"needed_accel": 0.0,
		"brake": false,
		"safe_limit_mps": SAFE_TOUCHDOWN_GEAR if gear_deployed else SAFE_TOUCHDOWN_HULL,
	}
	if planet == null or landed or destroyed:
		return result
	var up: Vector3 = get_up_direction()
	var relative: Vector3 = orbital_velocity - planet.get_omega_vector().cross(orbital_position)
	var vertical: float = relative.dot(up)
	var altitude: float = get_altitude_m()
	var mass: float = maxf(get_total_mass_kg(), 1.0)
	var stage: RocketStage = get_active_stage()
	var available: float = 0.0
	if stage != null and stage.ignited and not stage.separated and stage.fuel_remaining_kg > 0.0:
		available = stage.get_thrust_n(1.0) / mass
	var falling: float = maxf(-vertical, 0.0)
	var needed: float = 0.0
	if altitude > 1.0 and falling > 0.0:
		needed = falling * falling / (2.0 * altitude)
	result["altitude_m"] = altitude
	result["vertical_mps"] = vertical
	result["horizontal_mps"] = (relative - up * vertical).length()
	result["available_accel"] = available
	result["needed_accel"] = needed
	result["brake"] = altitude < 40000.0 and needed > available * 0.55
	result["safe_limit_mps"] = SAFE_TOUCHDOWN_GEAR if gear_deployed else SAFE_TOUCHDOWN_HULL
	return result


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


## Skin temperature in degrees Celsius.
func get_hull_temperature_c() -> float:
	return hull_temperature_c


## Glow strength 0..1, for the view and the HUD heat warning.
func get_heat_glow() -> float:
	return heat_glow


## Dynamic pressure at the last step, in pascals.
func get_dynamic_pressure_pa() -> float:
	return dynamic_pressure_pa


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


## Height of the stacked hull, top of the highest stack part to the bottom of
## the lowest one. Radial parts are left out: a strap-on booster or a mounted
## probe hangs beside the core and does not make the vehicle taller, and
## counting them would shrink the vehicle in the side view.
func get_stack_height() -> float:
	var top: float = 0.0
	var bottom: float = INF
	for part in parts:
		if part.data != null and part.data.radial:
			continue
		top = maxf(top, part.position.y + part.get_height())
		bottom = minf(bottom, part.position.y)
	if bottom == INF:
		return 0.0
	return maxf(top - bottom, 0.0)


## Widest radius in the stack, used to keep the chase camera outside the hull.
func get_stack_radius() -> float:
	var widest: float = 0.0
	for part in parts:
		widest = maxf(widest, part.get_radius())
	return widest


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
