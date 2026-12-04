class_name CommandPodPart
extends RocketPart
## Crew capsule with an integrated nose cone / launch escape fairing.


func _build_visuals() -> void:
	if data == null:
		return
	var radius: float = data.radius_m
	var height: float = data.height_m
	var trunk_height: float = height * 0.42
	var capsule_height: float = height * 0.34
	var nose_height: float = height - trunk_height - capsule_height

	_add_cylinder(
		"Trunk",
		trunk_height,
		radius,
		radius,
		Vector3(0.0, trunk_height * 0.5, 0.0),
		Color(0.80, 0.82, 0.85, 1.0),
		0.35,
		0.6
	)
	_add_cylinder(
		"Capsule",
		capsule_height,
		radius * 0.42,
		radius,
		Vector3(0.0, trunk_height + capsule_height * 0.5, 0.0),
		data.body_color,
		0.30,
		0.55
	)
	_add_cylinder(
		"NoseCone",
		nose_height,
		0.03,
		radius * 0.42,
		Vector3(0.0, trunk_height + capsule_height + nose_height * 0.5, 0.0),
		data.body_color,
		0.35,
		0.45
	)
	# Heat shield lip between trunk and capsule.
	_add_cylinder(
		"HeatShield",
		0.35,
		radius * 1.03,
		radius * 0.98,
		Vector3(0.0, trunk_height + 0.18, 0.0),
		Color(0.18, 0.16, 0.15, 1.0),
		0.5,
		0.7
	)
	# Two small windows on the capsule flank.
	for side: float in [-1.0, 1.0]:
		_add_box(
			"Window%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.06, 0.55, 0.55),
			Vector3(side * radius * 0.34, trunk_height + capsule_height * 0.55, 0.0),
			Color(0.20, 0.42, 0.62, 1.0)
		)
	# Escape tower / antenna mast.
	_add_cylinder(
		"EscapeMast",
		height * 0.16,
		0.06,
		0.10,
		Vector3(0.0, height + height * 0.08, 0.0),
		Color(0.62, 0.64, 0.68, 1.0),
		0.8,
		0.35
	)
