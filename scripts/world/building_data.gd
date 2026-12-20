class_name BuildingData
extends RefCounted
## One OSM building footprint, extruded at load time.
##
## Extra fields come from real OpenStreetMap tags when the map has them:
## wall_color / roof_color (0xRRGGBB, -1 when untagged), roof_shape and
## material (codes from tools/convert_osm.py).

var polygon: PackedVector2Array = PackedVector2Array()
var height: float = 9.0
var kind: int = 0
var center: Vector2 = Vector2.ZERO
var radius: float = 6.0
var bounds: Rect2 = Rect2()
var wall_color: int = -1
var roof_color: int = -1
var roof_shape: int = 0
var material: int = 0


func setup(
	p_polygon: PackedVector2Array,
	p_height: float,
	p_kind: int,
	p_wall_color: int = -1,
	p_roof_color: int = -1,
	p_roof_shape: int = 0,
	p_material: int = 0
) -> void:
	polygon = p_polygon
	height = p_height
	kind = p_kind
	wall_color = p_wall_color
	roof_color = p_roof_color
	roof_shape = p_roof_shape
	material = p_material
	var lo: Vector2 = polygon[0]
	var hi: Vector2 = polygon[0]
	for p in polygon:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	bounds = Rect2(lo, hi - lo)
	center = lo + (hi - lo) * 0.5
	radius = 0.0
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
