class_name RadialFinPart
extends RocketPart
## Aerodynamic fin. Mounted radially around a tank: the part's local +X axis
## points away from the stack axis, so the blade sweeps outward.


func _build_visuals() -> void:
	if data == null:
		return
	var height: float = data.height_m
	var reach: float = maxf(data.radius_m * 2.4, 1.2)
	# Root fairing: buries the fin root into the tank skin.
	_add_box(
		"FinRoot",
		Vector3(0.34, height * 0.62, 0.42),
		Vector3(0.02, height * 0.31, 0.0),
		data.accent_color
	)
	# Main blade.
	_add_box(
		"FinBlade",
		Vector3(reach, height * 0.74, 0.15),
		Vector3(reach * 0.5, height * 0.37, 0.0),
		data.body_color
	)
	# Trailing-edge stiffener.
	_add_box(
		"FinStiffener",
		Vector3(reach * 0.90, height * 0.11, 0.22),
		Vector3(reach * 0.47, height * 0.07, 0.0),
		data.accent_color
	)
	# Tip plate.
	_add_box(
		"FinTip",
		Vector3(0.14, height * 0.34, 0.26),
		Vector3(reach * 0.95, height * 0.52, 0.0),
		data.accent_color
	)
