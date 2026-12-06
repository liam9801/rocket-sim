class_name BeetleProbePart
extends EnginePart
## Astrophage-powered probe pod.
##
## The Beetles are the small autonomous probes the Hail Mary carries: a compact
## hexagonal body, a single astrophage bell and their own propellant. It extends
## EnginePart, so a mounted Beetle adds its thrust to the host stage and burns
## the stage's astrophage with everything else.

const BODY_TAPER := 0.72


func _build_visuals() -> void:
	if data == null:
		return
	var radius: float = data.radius_m
	var height: float = data.height_m
	var cap_height: float = height * 0.18
	var bell_height: float = height * 0.22
	var body_height: float = height - cap_height - bell_height

	# Hexagonal canister, capped at both ends.
	_add_cylinder(
		"ProbeBody",
		body_height,
		radius * BODY_TAPER,
		radius * BODY_TAPER,
		Vector3(0.0, bell_height + body_height * 0.5, 0.0),
		data.body_color,
		0.55,
		0.35
	)
	_add_cylinder(
		"ProbeCap",
		cap_height,
		radius * 0.16,
		radius * BODY_TAPER,
		Vector3(0.0, bell_height + body_height + cap_height * 0.5, 0.0),
		data.body_color,
		0.55,
		0.30
	)
	_add_cylinder(
		"ProbeBand",
		0.16,
		radius * BODY_TAPER * 1.05,
		radius * BODY_TAPER * 1.05,
		Vector3(0.0, bell_height + body_height * 0.78, 0.0),
		data.accent_color,
		0.80,
		0.25
	)
	_add_cylinder(
		"ProbeBell",
		bell_height,
		radius * 0.26,
		radius * 0.44,
		Vector3(0.0, bell_height * 0.5, 0.0),
		data.accent_color.darkened(0.25),
		0.90,
		0.30
	)
	# Pylon that ties the probe to the host hull (local -X faces the stack).
	_add_box(
		"ProbePylon",
		Vector3(0.42, 0.20, 0.20),
		Vector3(-radius * 0.62, height * 0.62, 0.0),
		data.accent_color
	)
	_build_effects(radius * 0.4)
