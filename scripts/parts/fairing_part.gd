class_name FairingPart
extends RocketPart
## Payload fairing: a barrel base and a tapered cone that caps the stack.


func _build_visuals() -> void:
	if data == null:
		return
	var radius: float = data.radius_m
	var height: float = data.height_m
	var base_height: float = height * 0.26
	var cone_height: float = height - base_height

	_add_cylinder(
		"FairingBase",
		base_height,
		radius,
		radius,
		Vector3(0.0, base_height * 0.5, 0.0),
		data.body_color,
		0.25,
		0.5
	)
	_add_cylinder(
		"FairingCone",
		cone_height,
		radius * 0.05,
		radius * 0.99,
		Vector3(0.0, base_height + cone_height * 0.5, 0.0),
		data.body_color,
		0.25,
		0.45
	)
	# Separation ring where the two fairing halves split from the stack.
	_add_cylinder(
		"FairingRing",
		0.30,
		radius * 1.012,
		radius * 1.012,
		Vector3(0.0, base_height, 0.0),
		data.accent_color,
		0.8,
		0.32
	)
	# Longitudinal seams down both halves.
	for side: float in [-1.0, 1.0]:
		_add_box(
			"Seam%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.09, height * 0.60, 0.12),
			Vector3(side * radius * 0.62, base_height + height * 0.30, radius * 0.60),
			data.accent_color
		)
