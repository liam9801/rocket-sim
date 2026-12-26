class_name RoadData
extends RefCounted
## One OSM highway way, projected into local metres.
## points/heights are parallel: heights holds the deck elevation (bridges only).

var points: PackedVector2Array = PackedVector2Array()
var heights: PackedFloat32Array = PackedFloat32Array()
var width: float = 8.0
var road_class: int = 5
var surface: int = 0
var is_bridge: bool = false
var oneway: bool = false
var road_name: String = ""
var length: float = 0.0
var bounds: Rect2 = Rect2()
var node_start: Vector2i = Vector2i.ZERO
var node_end: Vector2i = Vector2i.ZERO
var _cum: PackedFloat32Array = PackedFloat32Array()


func setup(
	p_points: PackedVector2Array,
	p_width: float,
	p_class: int,
	p_surface: int,
	p_bridge: bool,
	p_oneway: bool,
	p_name: String
) -> void:
	points = p_points
	width = p_width
	road_class = p_class
	surface = p_surface
	is_bridge = p_bridge
	oneway = p_oneway
	road_name = p_name
	_cum.resize(points.size())
	length = 0.0
	for i in range(points.size()):
		if i > 0:
			length += points[i - 1].distance_to(points[i])
		_cum[i] = length
	bounds = _compute_bounds()
	heights = _compute_heights()


func _compute_bounds() -> Rect2:
	var lo: Vector2 = points[0]
	var hi: Vector2 = points[0]
	for p in points:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	return Rect2(lo, hi - lo)


## Bridges get a raised deck with ramps easing down to grade over their ends,
## so the car can actually drive up onto the West Gate and the Bolte Bridge.
func _compute_heights() -> PackedFloat32Array:
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(points.size())
	if not is_bridge or length < 40.0:
		for i in range(out.size()):
			out[i] = 0.0
		return out
	# Long spans get a proper high deck; short overpasses get a gentle hump so the
	# car never launches off an over-steep ramp.
	var peak: float = 9.5 if road_class <= 1 else 5.5
	peak = minf(peak, maxf(1.0, length * 0.05))
	var ramp: float = clampf(length * 0.35, 20.0, 95.0)
	var acc: float = 0.0
	for i in range(points.size()):
		if i > 0:
			acc += points[i - 1].distance_to(points[i])
		var up: float = clampf(acc / ramp, 0.0, 1.0)
		var down: float = clampf((length - acc) / ramp, 0.0, 1.0)
		# Smoothstep ramps, flat across the middle of the span.
		up = up * up * (3.0 - 2.0 * up)
		down = down * down * (3.0 - 2.0 * down)
		out[i] = peak * minf(up, down)
	return out


func closest_point(p: Vector2) -> Dictionary:
	var best_distance: float = INF
	var best_offset: float = 0.0
	var best_point: Vector2 = points[0]
	var has_cum: bool = _cum.size() == points.size()
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var ab: Vector2 = b - a
		var seg_len: float = (_cum[i] - _cum[i - 1]) if has_cum else ab.length()
		var l2: float = ab.length_squared()
		var t: float = 0.0 if l2 <= 0.0001 else clampf((p - a).dot(ab) / l2, 0.0, 1.0)
		var q: Vector2 = a + ab * t
		var d: float = p.distance_to(q)
		if d < best_distance:
			best_distance = d
			best_point = q
			best_offset = (_cum[i - 1] if has_cum else 0.0) + seg_len * t
	return {"distance": best_distance, "offset": best_offset, "point": best_point}


## Segment index (1..n-1) containing offset, by binary search over the
## cumulative lengths built in setup(). Offset lookups used to rescan
## every segment with a sqrt per call -- they run thousands of times
## per chunk build and every traffic tick.
func _segment_at(offset: float) -> int:
	var n: int = points.size()
	if n < 2:
		return 0
	if _cum.size() != n:
		_cum.resize(n)
		var acc_c: float = 0.0
		for i_c in range(n):
			if i_c > 0:
				acc_c += points[i_c - 1].distance_to(points[i_c])
			_cum[i_c] = acc_c
	var lo: int = 1
	var hi: int = n - 1
	while lo < hi:
		var mid: int = (lo + hi) / 2
		if _cum[mid] < offset:
			lo = mid + 1
		else:
			hi = mid
	return lo


func _offset_t(segment: int, offset: float) -> float:
	var seg: float = _cum[segment] - _cum[segment - 1]
	return 0.0 if seg <= 0.0001 else clampf((offset - _cum[segment - 1]) / seg, 0.0, 1.0)


func height_at_offset(offset: float) -> float:
	if heights.size() != points.size() or heights.is_empty():
		return 0.0
	if points.size() < 2:
		return heights[0]
	var seg_h: int = _segment_at(offset)
	return lerpf(heights[seg_h - 1], heights[seg_h], _offset_t(seg_h, offset))


func point_at_offset(offset: float) -> Vector2:
	if points.is_empty():
		return Vector2.ZERO
	if points.size() < 2:
		return points[0]
	var seg_p: int = _segment_at(offset)
	return points[seg_p - 1].lerp(points[seg_p], _offset_t(seg_p, offset))


func direction_at_offset(offset: float) -> Vector2:
	if points.size() < 2:
		return Vector2.UP
	var seg_d: int = _segment_at(offset)
	var d: Vector2 = points[seg_d] - points[seg_d - 1]
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.UP


## True for roads a car can sensibly spawn on / drive along.
func is_drivable() -> bool:
	return road_class <= 7 and width >= 3.0


func display_class() -> String:
	match road_class:
		0:
			return "Motorway"
		1:
			return "Freeway"
		2:
			return "Primary road"
		3:
			return "Secondary road"
		4:
			return "Tertiary road"
		5:
			return "Street"
		6:
			return "Service road"
		7:
			return "Laneway"
		_:
			return "Track"
