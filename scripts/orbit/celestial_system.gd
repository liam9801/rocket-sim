class_name CelestialSystem
extends RefCounted
## The solar system the flight scene runs in.
##
## Every body is a `PlanetData` resource; this class turns the authored tree
## (`parent_body` + `orbit_radius_km` + `orbit_period_s`) into positions and
## velocities at any simulation time. Bodies move on circular, coplanar orbits,
## which is accurate enough for sphere-of-influence hand-offs and keeps the map
## view and the time warp exact and cheap.
##
## Absolute states use `PackedFloat64Array` of `[x, y, z, vx, vy, vz]` because a
## `Vector3` is only 32-bit and quantises at interplanetary distances. Relative
## positions between a vessel and its sphere of influence stay small enough to
## use `Vector3` safely.

const BODY_PATHS: Array[String] = [
	"res://resources/planets/sun.tres",
	"res://resources/planets/mercury.tres",
	"res://resources/planets/venus.tres",
	"res://resources/planets/earth.tres",
	"res://resources/planets/moon.tres",
	"res://resources/planets/mars.tres",
	"res://resources/planets/jupiter.tres",
	"res://resources/planets/saturn.tres",
	"res://resources/planets/titan.tres",
	"res://resources/planets/uranus.tres",
	"res://resources/planets/neptune.tres",
	"res://resources/planets/pluto.tres",
]

## Every body in the system, root first.
var bodies: Array[PlanetData] = []
## Simulation clock, in seconds since the mission epoch.
var time_s: float = 0.0


## Loads the body resources. `paths` exists so tests can build a smaller system.
func setup(paths: Array[String] = BODY_PATHS) -> void:
	bodies.clear()
	for path in paths:
		var data: PlanetData = load(path) as PlanetData
		if data == null:
			push_error("CelestialSystem: could not load body '%s'" % path)
			continue
		if not bodies.has(data):
			bodies.append(data)
	time_s = 0.0


# --- Lookup -----------------------------------------------------------------

func root_body() -> PlanetData:
	for body in bodies:
		if body.parent_body == null:
			return body
	return null


func get_body(body_name: String) -> PlanetData:
	for body in bodies:
		if body.body_name == body_name:
			return body
	return null


## Direct children of `body`, in load order.
func children_of(body: PlanetData) -> Array[PlanetData]:
	var result: Array[PlanetData] = []
	for candidate in bodies:
		if candidate.parent_body == body:
			result.append(candidate)
	return result


## Number of parent links between `body` and the root.
func depth_of(body: PlanetData) -> int:
	var depth: int = 0
	var current: PlanetData = body
	while current != null and current.parent_body != null:
		depth += 1
		current = current.parent_body
	return depth


# --- Clock ------------------------------------------------------------------

func advance(seconds: float) -> void:
	time_s += seconds


# --- Body states ------------------------------------------------------------

## Absolute state of `body` in the system frame: `[x, y, z, vx, vy, vz]`.
func state_components(body: PlanetData, at_time: float) -> PackedFloat64Array:
	if body == null:
		return PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
	var parent: PlanetData = body.parent_body
	var period: float = body.get_orbit_period_s()
	if parent == null or body.orbit_radius_km <= 0.0 or period <= 0.0:
		return PackedFloat64Array([0.0, 0.0, 0.0, 0.0, 0.0, 0.0])

	var parent_state: PackedFloat64Array = state_components(parent, at_time)
	var omega: float = TAU / period
	var angle: float = deg_to_rad(body.orbit_phase_deg) + omega * at_time
	var radius: float = body.orbit_radius_km * 1000.0
	var c: float = cos(angle)
	var s: float = sin(angle)
	return PackedFloat64Array([
		parent_state[0] + radius * c,
		parent_state[1],
		parent_state[2] + radius * s,
		parent_state[3] - omega * radius * s,
		parent_state[4],
		parent_state[5] + omega * radius * c,
	])


## Position of `target` relative to `reference`, both at `at_time`.
func relative_position(reference: PlanetData, target: PlanetData, at_time: float) -> Vector3:
	var reference_state: PackedFloat64Array = state_components(reference, at_time)
	var target_state: PackedFloat64Array = state_components(target, at_time)
	return Vector3(
		target_state[0] - reference_state[0],
		target_state[1] - reference_state[1],
		target_state[2] - reference_state[2]
	)


## Velocity of `target` relative to `reference`, both at `at_time`.
func relative_velocity(reference: PlanetData, target: PlanetData, at_time: float) -> Vector3:
	var reference_state: PackedFloat64Array = state_components(reference, at_time)
	var target_state: PackedFloat64Array = state_components(target, at_time)
	return Vector3(
		target_state[3] - reference_state[3],
		target_state[4] - reference_state[4],
		target_state[5] - reference_state[5]
	)


## Deepest body whose sphere of influence contains `position` at `at_time`.
##
## Running this every few minutes of warped time is what performs the
## sphere-of-influence hand-off between Earth, the Moon and Mars.
func dominant_body_at(position: PackedFloat64Array, at_time: float) -> PlanetData:
	var best: PlanetData = root_body()
	var best_soi: float = INF
	for body in bodies:
		if body.parent_body == null:
			continue
		var soi: float = body.get_soi_radius_m()
		if not is_finite(soi) or soi >= best_soi:
			continue
		var state: PackedFloat64Array = state_components(body, at_time)
		var dx: float = position[0] - state[0]
		var dy: float = position[1] - state[1]
		var dz: float = position[2] - state[2]
		if dx * dx + dy * dy + dz * dz <= soi * soi:
			best = body
			best_soi = soi
	return best


## How far `position` is from the surface of the nearest other body, in metres.
## Used to shrink the warp step so a rail can never tunnel through a planet.
func clearance_to_other_bodies(
	reference: PlanetData,
	position: Vector3,
	at_time: float
) -> float:
	var clearance: float = INF
	for body in bodies:
		if body == reference:
			continue
		var offset: Vector3 = relative_position(reference, body, at_time)
		clearance = minf(clearance, (position - offset).length() - body.radius_m)
	return clearance
