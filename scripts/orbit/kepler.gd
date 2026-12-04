class_name Kepler
extends RefCounted
## Two-body Keplerian maths shared by the orbit prediction, the map view and the
## on-rails time warp.
##
## Elements are held in a dictionary so the whole solution can be passed around
## without another resource type. The orbital plane's reference pole is +Y, which
## is the system frame's ecliptic normal.

const MIN_RADIUS_M := 1.0
const MIN_ECCENTRICITY := 1e-7


## Osculating orbital elements of a state vector around a body with parameter `mu`.
##
## Always returns a dictionary with the same keys; check `valid` before using the
## numbers. `periapsis_m` and `apoapsis_m` are measured from the body centre.
static func elements(position: Vector3, velocity: Vector3, mu: float) -> Dictionary:
	var result := {
		"valid": false,
		"hyperbolic": false,
		"mu": mu,
		"a": 0.0,
		"e": 0.0,
		"p": 0.0,
		"nu": 0.0,
		"inclination_deg": 0.0,
		"periapsis_m": 0.0,
		"apoapsis_m": -1.0,
		"period_s": 0.0,
		"energy": 0.0,
		"basis_p": Vector3.RIGHT,
		"basis_q": Vector3.BACK,
		"basis_w": Vector3.UP,
	}
	var radius: float = position.length()
	if radius < MIN_RADIUS_M or mu <= 0.0:
		return result

	var h_vec: Vector3 = position.cross(velocity)
	var h: float = h_vec.length()
	if h < 1e-3:
		return result

	var energy: float = 0.5 * velocity.length_squared() - mu / radius
	if absf(energy) < 1e-9:
		# Treat a parabolic state as a very eccentric ellipse so it stays bounded
		# instead of dividing by a near-zero semi-major axis.
		energy = -1e-9

	var a: float = -mu / (2.0 * energy)
	var p: float = h * h / mu
	var e_vec: Vector3 = velocity.cross(h_vec) / mu - position / radius
	var e: float = e_vec.length()
	var w_axis: Vector3 = h_vec / h

	var p_axis: Vector3
	if e > MIN_ECCENTRICITY:
		p_axis = e_vec / e
	else:
		# Circular orbit: pick an in-plane direction that is not parallel to W.
		var reference: Vector3 = Vector3.RIGHT - w_axis * w_axis.x
		if reference.length_squared() < 1e-6:
			reference = Vector3.BACK - w_axis * w_axis.z
		p_axis = reference.normalized()
	var q_axis: Vector3 = w_axis.cross(p_axis)

	result["valid"] = true
	result["hyperbolic"] = energy >= 0.0
	result["a"] = a
	result["e"] = e
	result["p"] = p
	result["nu"] = atan2(position.dot(q_axis), position.dot(p_axis))
	result["inclination_deg"] = rad_to_deg(acos(clampf(w_axis.y, -1.0, 1.0)))
	result["energy"] = energy
	result["periapsis_m"] = p / (1.0 + e)
	result["apoapsis_m"] = a * (1.0 + e) if energy < 0.0 else -1.0
	result["period_s"] = TAU * sqrt(a * a * a / mu) if energy < 0.0 else 0.0
	result["basis_p"] = p_axis
	result["basis_q"] = q_axis
	result["basis_w"] = w_axis
	return result


## State vector `dt` seconds along the orbit described by `el`.
static func state_after(el: Dictionary, dt: float) -> Dictionary:
	var result := {"position": Vector3.ZERO, "velocity": Vector3.ZERO}
	if not bool(el.get("valid", false)):
		return result

	var mu: float = float(el["mu"])
	var a: float = float(el["a"])
	var e: float = float(el["e"])
	var p: float = float(el["p"])
	var nu: float = float(el["nu"])
	var p_axis: Vector3 = el["basis_p"]
	var q_axis: Vector3 = el["basis_q"]

	var nu_new: float = nu
	var radius: float = p / (1.0 + e * cos(nu))
	if bool(el["hyperbolic"]):
		if e <= 1.0:
			return result
		var n: float = sqrt(mu / pow(-a, 3.0))
		var h0: float = asinh(_sinh_from_true(nu, e))
		var mean: float = e * sinh(h0) - h0 + n * dt
		var h_anomaly: float = _solve_hyperbolic(mean, e)
		nu_new = 2.0 * atan2(
			sqrt(e + 1.0) * sinh(h_anomaly * 0.5),
			sqrt(e - 1.0) * cosh(h_anomaly * 0.5)
		)
		radius = a * (1.0 - e * cosh(h_anomaly))
	else:
		if a <= 0.0:
			return result
		var n: float = sqrt(mu / (a * a * a))
		var mean: float = fposmod(_mean_from_true(nu, e) + n * dt, TAU)
		var ecc: float = _solve_elliptic(mean, e)
		nu_new = 2.0 * atan2(
			sqrt(1.0 + e) * sin(ecc * 0.5),
			sqrt(1.0 - e) * cos(ecc * 0.5)
		)
		radius = a * (1.0 - e * cos(ecc))

	if not is_finite(radius) or radius < 0.0:
		return result

	var speed_factor: float = sqrt(mu / p)
	result["position"] = (p_axis * cos(nu_new) + q_axis * sin(nu_new)) * radius
	result["velocity"] = speed_factor * (-sin(nu_new) * p_axis + (e + cos(nu_new)) * q_axis)
	return result


## Polyline of the whole orbit in the body-centred frame, for the map view.
static func sample(el: Dictionary, count: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	if not bool(el.get("valid", false)) or count < 2:
		return points
	var a: float = float(el["a"])
	var e: float = float(el["e"])
	var p: float = float(el["p"])
	var p_axis: Vector3 = el["basis_p"]
	var q_axis: Vector3 = el["basis_q"]

	if bool(el["hyperbolic"]):
		var nu_max: float = acos(-1.0 / maxf(e, 1.000001)) - 0.02
		for i in count + 1:
			var nu: float = lerpf(-nu_max, nu_max, float(i) / float(count))
			var r: float = p / (1.0 + e * cos(nu))
			points.append((p_axis * cos(nu) + q_axis * sin(nu)) * r)
	else:
		var minor: float = a * sqrt(maxf(1.0 - e * e, 0.0))
		for i in count + 1:
			var ecc: float = TAU * float(i) / float(count)
			points.append(
				p_axis * (a * (cos(ecc) - e)) + q_axis * (minor * sin(ecc))
			)
	return points


## Apsis positions in the body-centred frame: {apoapsis, periapsis}.
static func apsis_points(el: Dictionary) -> Dictionary:
	var result := {"apoapsis": Vector3.ZERO, "periapsis": Vector3.ZERO, "has_apoapsis": false}
	if not bool(el.get("valid", false)):
		return result
	var p_axis: Vector3 = el["basis_p"]
	var e: float = float(el["e"])
	var p: float = float(el["p"])
	result["periapsis"] = p_axis * (p / (1.0 + e))
	if not bool(el["hyperbolic"]):
		result["apoapsis"] = p_axis * (-float(el["a"]) * (1.0 + e))
		result["has_apoapsis"] = true
	return result


## Seconds until the orbit next passes true anomaly `nu_target`, starting from the
## state the elements were built from. Always positive and wraps for ellipses.
static func time_to_anomaly(el: Dictionary, nu_target: float) -> float:
	if not bool(el.get("valid", false)):
		return -1.0
	var mu: float = float(el["mu"])
	var a: float = float(el["a"])
	var e: float = float(el["e"])
	var current: float = float(el["nu"])
	if bool(el["hyperbolic"]):
		return -1.0
	var mean_now: float = _mean_from_true(current, e)
	var mean_target: float = _mean_from_true(nu_target, e)
	var delta: float = fposmod(mean_target - mean_now, TAU)
	return delta / sqrt(mu / (a * a * a))


static func _mean_from_true(nu: float, e: float) -> float:
	var ecc: float = 2.0 * atan2(
		sqrt(maxf(1.0 - e, 0.0)) * sin(nu * 0.5),
		sqrt(1.0 + e) * cos(nu * 0.5)
	)
	return ecc - e * sin(ecc)


static func _solve_elliptic(mean: float, e: float) -> float:
	var ecc: float = mean + e * sin(mean)
	for i in 12:
		var residual: float = ecc - e * sin(ecc) - mean
		var derivative: float = 1.0 - e * cos(ecc)
		if absf(derivative) < 1e-9:
			break
		ecc -= residual / derivative
		if absf(residual) < 1e-12:
			break
	return ecc


static func _solve_hyperbolic(mean: float, e: float) -> float:
	var h: float = 0.0
	if absf(mean) > 1.0:
		h = signf(mean) * log(2.0 * absf(mean) / maxf(e, 1.000001) + 1.8)
	for i in 20:
		var residual: float = e * sinh(h) - h - mean
		var derivative: float = e * cosh(h) - 1.0
		if absf(derivative) < 1e-9:
			break
		h -= residual / derivative
		if absf(residual) < 1e-10:
			break
	return h


static func _sinh_from_true(nu: float, e: float) -> float:
	var tan_half: float = sqrt(maxf(e - 1.0, 1e-9) / (e + 1.0)) * tan(nu * 0.5)
	var cosh_half: float = 1.0 / sqrt(maxf(1.0 - tan_half * tan_half, 1e-12))
	var sinh_half: float = tan_half * cosh_half
	return 2.0 * sinh_half * cosh_half
