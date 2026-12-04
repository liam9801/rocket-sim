class_name PlanetData
extends Resource
## Physical description of a celestial body. Flight code only reads from this
## resource, so new planets can be added as `.tres` files.

@export var planet_name: String = "Earth"
@export_range(1000.0, 100000000.0, 1.0, "suffix:m") var radius_m: float = 6371000.0
## Gravitational parameter (G * M) in m^3/s^2.
@export var mu: float = 3.986004418e14
@export_range(0.0, 10000000.0, 1.0, "suffix:s") var rotation_period_s: float = 86164.0
@export var rotation_axis: Vector3 = Vector3(0.0, 0.0, 1.0)
@export_range(0.0, 1000000.0, 1.0, "suffix:m") var atmosphere_height_m: float = 70000.0
@export_range(0.0, 100.0, 0.001, "suffix:kg/m³") var sea_level_density: float = 1.225
@export_range(100.0, 50000.0, 10.0, "suffix:m") var scale_height_m: float = 8000.0


## Angular velocity vector of the body, in rad/s.
func get_omega_vector() -> Vector3:
	if rotation_period_s <= 0.0:
		return Vector3.ZERO
	return rotation_axis.normalized() * (TAU / rotation_period_s)
