class_name OrbitalMath
extends RefCounted
## Two-body orbital helpers: gravity and osculating elements.

const G0 := 9.80665


## Gravitational acceleration toward a body centred at the origin.
static func gravity_acceleration(position: Vector3, mu: float) -> Vector3:
	return gravity_acceleration_components(position.x, position.y, position.z, mu)


## Same as `gravity_acceleration`, from the individual position components so a
## 64-bit position keeps its precision at planet scale.
static func gravity_acceleration_components(x: float, y: float, z: float, mu: float) -> Vector3:
	var distance_squared: float = x * x + y * y + z * z
	if distance_squared < 1.0:
		return Vector3.ZERO
	var distance: float = sqrt(distance_squared)
	return Vector3(x, y, z) / distance * (-mu / distance_squared)


## Local gravitational acceleration magnitude.
static func gravity_magnitude(position: Vector3, mu: float) -> float:
	return gravity_magnitude_components(position.x, position.y, position.z, mu)


## Same as `gravity_magnitude`, from the individual position components.
static func gravity_magnitude_components(x: float, y: float, z: float, mu: float) -> float:
	var distance_squared: float = x * x + y * y + z * z
	if distance_squared < 1.0:
		return 0.0
	return mu / distance_squared


## Osculating orbital elements from a planet-centred state vector.
##
## Returns a dictionary with:
## `valid`, `eccentricity`, `semi_major_m`, `apoapsis_m`, `periapsis_m`,
## `period_s`, `specific_energy`. Apoapsis is -1.0 for escape trajectories and
## both apsides are measured as altitude above `body_radius`.
static func compute_elements(
	position: Vector3,
	velocity: Vector3,
	mu: float,
	body_radius: float
) -> Dictionary:
	var result := {
		"valid": false,
		"eccentricity": 0.0,
		"semi_major_m": 0.0,
		"apoapsis_m": -1.0,
		"periapsis_m": -1.0,
		"period_s": 0.0,
		"specific_energy": 0.0,
		"inclination_deg": 0.0,
	}
	var distance: float = position.length()
	if distance < 1.0 or mu <= 0.0:
		return result

	var energy: float = 0.5 * velocity.length_squared() - mu / distance
	var angular_momentum: Vector3 = position.cross(velocity)
	var h_squared: float = angular_momentum.length_squared()
	var eccentricity: float = sqrt(maxf(1.0 + 2.0 * energy * h_squared / (mu * mu), 0.0))

	result["specific_energy"] = energy
	result["eccentricity"] = eccentricity
	result["inclination_deg"] = rad_to_deg(acos(clampf(angular_momentum.normalized().y, -1.0, 1.0)))

	if energy < -1.0:
		# Bound (elliptical) orbit.
		var semi_major: float = -mu / (2.0 * energy)
		result["semi_major_m"] = semi_major
		result["apoapsis_m"] = semi_major * (1.0 + eccentricity) - body_radius
		result["periapsis_m"] = semi_major * (1.0 - eccentricity) - body_radius
		result["period_s"] = TAU * sqrt(semi_major * semi_major * semi_major / mu)
		result["valid"] = true
	else:
		# Parabolic / hyperbolic: only a periapsis exists.
		var semi_latus: float = h_squared / mu
		result["periapsis_m"] = semi_latus / (1.0 + eccentricity) - body_radius
		result["apoapsis_m"] = -1.0
		result["valid"] = true
	return result
