class_name FuelTankPart
extends RocketPart
## Propellant tank. Holds `data.fuel_mass_kg` kilograms of usable fuel which is
## drained by the owning stage during flight.


func _build_visuals() -> void:
	super._build_visuals()
	if data == null:
		return
	# Horizontal frost bands so large cryogenic tanks read as cylinders in flight.
	var ring_count := maxi(2, int(data.height_m / 8.0))
	for i in ring_count:
		var t := (float(i) + 1.0) / (float(ring_count) + 1.0)
		var y := t * data.height_m
		_add_cylinder(
			"FrostBand%d" % i,
			0.16,
			data.radius_m * 1.008,
			data.radius_m * 1.008,
			Vector3(0.0, y, 0.0),
			Color(0.62, 0.68, 0.74, 1.0),
			0.15,
			0.85
		)
	# Raceway strip running the length of the tank.
	_add_box(
		"Raceway",
		Vector3(0.18, data.height_m * 0.92, 0.24),
		Vector3(data.radius_m * 0.98, data.height_m * 0.5, 0.0),
		Color(0.42, 0.45, 0.49, 1.0)
	)
