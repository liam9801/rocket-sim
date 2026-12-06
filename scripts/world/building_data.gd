class_name BuildingData
extends RefCounted
## One OSM building footprint, extruded at load time.

var polygon: PackedVector2Array = PackedVector2Array()
var height: float = 9.0
var kind: int = 0
var center: Vector2 = Vector2.ZERO
var radius: float = 6.0
var bounds: Rect2 = Rect2()


func setup(p_polygon: PackedVector2Array, p_height: float, p_kind: int) -> void:
	polygon = p_polygon
	height = p_height
	kind = p_kind
	var lo: Vector2 = polygon[0]
	var hi: Vector2 = polygon[0]
	for p in polygon:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	bounds = Rect2(lo, hi - lo)
	center = lo + (hi - lo) * 0.5
	radius = polygon[0].distance_to(polygon[0])
	for p in polygon:
		radius = maxf(radius, center.distance_to(p))


func is_industrial() -> bool:
	return kind == 2 or kind == 5


func kind_tint() -> Color:
	match kind:
		1:
			return Color(0.86, 0.78, 0.68)  # residential brick/render
		2:
			return Color(0.66, 0.68, 0.70)  # warehouse cladding
		3:
			return Color(0.80, 0.79, 0.76)  # retail
		4:
			return Color(0.90, 0.86, 0.76)  # civic / landmark
		5:
			return Color(0.55, 0.55, 0.56)  # shed
		_:
			return Color(0.78, 0.77, 0.74)
