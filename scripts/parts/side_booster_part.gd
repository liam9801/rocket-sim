class_name SideBoosterPart
extends EnginePart
## Strap-on booster pod: a self-contained tank + bell that mounts radially on a
## core tank. It extends EnginePart, so its thrust joins the stage and its
## propellant is drained with the stage's other tanks.


func _build_visuals() -> void:
	if data == null:
		return
	var radius: float = data.radius_m
	var height: float = data.height_m
	var nose_height: float = height * 0.18
	var bell_height: float = height * 0.20
	var body_height: float = height - nose_height - bell_height

	_add_cylinder(
		"BoosterCone",
		nose_height,
		radius * 0.10,
		radius,
		Vector3(0.0, bell_height + body_height + nose_height * 0.5, 0.0),
		data.body_color,
		0.30,
		0.5
	)
	_add_cylinder(
		"BoosterBody",
		body_height,
		radius,
		radius,
		Vector3(0.0, bell_height + body_height * 0.5, 0.0),
		data.body_color,
		0.35,
		0.55
	)
	_add_cylinder(
		"BoosterBand",
		0.22,
		radius * 1.02,
		radius * 1.02,
		Vector3(0.0, bell_height + body_height * 0.84, 0.0),
		data.accent_color,
		0.8,
		0.3
	)
	_add_cylinder(
		"BoosterBell",
		bell_height,
		radius * 0.30,
		radius * 0.46,
		Vector3(0.0, bell_height * 0.5, 0.0),
		data.accent_color,
		0.9,
		0.3
	)
	# Attach struts on the inboard side (local -X faces the core).
	for ratio: float in [0.34, 0.76]:
		_add_box(
			"Strut%d" % int(ratio * 100.0),
			Vector3(0.46, 0.22, 0.22),
			Vector3(-radius * 0.94, height * ratio, 0.0),
			data.accent_color
		)
	_build_effects(radius)
