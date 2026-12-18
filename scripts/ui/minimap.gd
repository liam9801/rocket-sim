class_name Minimap
extends Control
## North-up minimap drawn from the real street graph: water, roads, Liam and
## his waypoint (set on the full map opened with View).

const RADIUS_METRES: float = 340.0
const REFRESH: float = 0.08

var car: Car
var player: Player
var map_screen: MapScreen
var home: HomeManager
var shops: ShopManager

var _timer: float = 0.0
var _cached_roads: Array[int] = []
var _cached_origin: Vector2 = Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(240.0, 240.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	if car == null and player == null:
		return
	var on_foot: bool = player != null and player.active_on_foot
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		if on_foot:
			_cached_origin = Vector2(player.global_position.x, player.global_position.z)
		else:
			_cached_origin = Vector2(car.global_position.x, car.global_position.z)
		_cached_roads = WorldData.roads_in_radius(_cached_origin, RADIUS_METRES, 260)
		queue_redraw()


func _draw() -> void:
	if car == null and player == null:
		return
	var on_foot: bool = player != null and player.active_on_foot
	var font: Font = ThemeDB.fallback_font
	var rect_size: float = minf(size.x, size.y)
	var origin_offset: Vector2 = Vector2(size.x, size.y) * 0.5
	var scale: float = (rect_size * 0.5) / RADIUS_METRES

	# clipped frame
	draw_circle(origin_offset, rect_size * 0.5, Color(0.05, 0.06, 0.08, 0.86))
	draw_arc(origin_offset, rect_size * 0.5 - 1.0, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.16), 2.0, true)

	# water (clipped to the visible square so the huge bay polygon stays cheap)
	var view_rect: Rect2 = Rect2(_cached_origin - Vector2.ONE * RADIUS_METRES, Vector2.ONE * RADIUS_METRES * 2.0)
	for poly: PackedVector2Array in WorldData.water_polygons:
		if poly.size() < 3:
			continue
		var clipped: PackedVector2Array = _clip_to_view(poly, view_rect)
		if clipped.size() < 3:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped:
			pts.append(_to_map(point, _cached_origin, origin_offset, scale))
		draw_colored_polygon(pts, Color(0.10, 0.22, 0.30))

	# roads
	for road_index: int in _cached_roads:
		var road: RoadData = WorldData.roads[road_index]
		if road.road_class > 6:
			continue
		var color: Color = Color(0.62, 0.63, 0.66, 0.55)
		var width: float = 1.0
		if road.road_class <= 1:
			color = Color(0.95, 0.80, 0.42, 0.9)
			width = 3.4
		elif road.road_class == 2:
			color = Color(0.90, 0.74, 0.40, 0.85)
			width = 2.8
		elif road.road_class == 3:
			color = Color(0.86, 0.86, 0.88, 0.8)
			width = 2.2
		elif road.road_class == 4:
			color = Color(0.80, 0.81, 0.84, 0.65)
			width = 1.6
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(0, road.points.size()):
			pts.append(_to_map(road.points[i], _cached_origin, origin_offset, scale))
		if pts.size() >= 2:
			draw_polyline(pts, color, width, true)

	# waypoint from the full map (pin, dotted line, edge marker when far away)
	if map_screen != null and map_screen.has_waypoint():
		var wp: Vector2 = map_screen.waypoint_world()
		var rel: Vector2 = (wp - _cached_origin) * scale
		var max_r: float = rect_size * 0.5 - 15.0
		var dist_px: float = rel.length()
		var far_away: bool = dist_px > max_r
		var shown_rel: Vector2 = rel.normalized() * max_r if far_away else rel
		var pin: Vector2 = origin_offset + shown_rel
		if not far_away:
			var dots: float = dist_px
			var step: float = 13.0
			var walked: float = step
			while walked < dots - 8.0:
				draw_circle(origin_offset + rel.normalized() * walked, 1.8, Color(1.0, 0.92, 0.7, 0.85))
				walked += step
		draw_line(pin + Vector2(0.0, 1.0), pin + Vector2(-5.5, -9.0), Color(0.05, 0.04, 0.04, 0.85), 5.5, true)
		var head_pos: Vector2 = pin + Vector2(0.0, -11.0)
		draw_circle(head_pos, 8.5, Color(0.05, 0.04, 0.04, 0.85))
		draw_circle(head_pos, 6.5, Color(0.95, 0.27, 0.20))
		draw_circle(head_pos, 2.4, Color(1.0, 1.0, 1.0))

	# home and shop markers
	if home != null:
		var hrel: Vector2 = (home.house_center() - _cached_origin) * scale
		if hrel.length() < rect_size * 0.5 - 10.0:
			var hp: Vector2 = origin_offset + hrel
			draw_circle(hp, 7.5, Color(0.08, 0.06, 0.02, 0.92))
			draw_circle(hp, 5.5, Color(0.98, 0.82, 0.38))
			draw_rect(Rect2(hp + Vector2(-3.0, -1.0), Vector2(6.0, 4.5)), Color(0.2, 0.12, 0.05), true)
			draw_colored_polygon(PackedVector2Array([hp + Vector2(-4.0, -1.5), hp + Vector2(0.0, -4.8), hp + Vector2(4.0, -1.5)]), Color(0.6, 0.14, 0.08))
	if shops != null:
		for spot: Dictionary in shops.spots():
			var srel: Vector2 = ((spot["pos"] as Vector2) - _cached_origin) * scale
			if srel.length() > rect_size * 0.5 - 10.0:
				continue
			var sp: Vector2 = origin_offset + srel
			var col: Color = Color(0.25, 0.75, 0.42) if String(spot["kind"]) == "supermarket" else Color(0.96, 0.55, 0.18)
			draw_circle(sp, 6.2, Color(0.04, 0.05, 0.07, 0.9))
			draw_circle(sp, 4.6, col)

	# player arrow
	var rot_y: float = -player.look_yaw if on_foot else car.global_rotation.y
	var fwd: Vector2 = Vector2(-sin(rot_y), -cos(rot_y))
	var head: Vector2 = origin_offset + fwd * 11.0
	var left: Vector2 = origin_offset + fwd.rotated(-2.5) * 8.0
	var right_pt: Vector2 = origin_offset + fwd.rotated(2.5) * 8.0
	draw_colored_polygon(PackedVector2Array([head, left, right_pt]), Color(0.3, 0.58, 1.0))
	draw_polyline(PackedVector2Array([head, left, right_pt, head]), Color(0.86, 0.93, 1.0), 1.2, true)
	draw_circle(origin_offset, 2.2, Color(1.0, 1.0, 1.0, 0.95))

	# north marker
	draw_string(font, Vector2(size.x * 0.5 - 8.0, 18.0), "N", HORIZONTAL_ALIGNMENT_CENTER, 16.0, 12, Color(1.0, 1.0, 1.0, 0.6))
	draw_line(Vector2(size.x * 0.5, 20.0), Vector2(size.x * 0.5, 25.0), Color(1.0, 1.0, 1.0, 0.4), 1.0)


func _to_map(world: Vector2, origin: Vector2, offset: Vector2, scale: float) -> Vector2:
	return offset + (world - origin) * scale


func _clip_to_view(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = poly
	out = _clip_axis(out, 0, rect.position.x, true)
	out = _clip_axis(out, 0, rect.end.x, false)
	out = _clip_axis(out, 1, rect.position.y, true)
	out = _clip_axis(out, 1, rect.end.y, false)
	return out


func _clip_axis(points: PackedVector2Array, axis: int, value: float, keep_greater: bool) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = points.size()
	if n == 0:
		return out
	for i in range(n):
		var cur: Vector2 = points[i]
		var prv: Vector2 = points[(i - 1 + n) % n]
		var cur_v: float = cur.x if axis == 0 else cur.y
		var prv_v: float = prv.x if axis == 0 else prv.y
		var cur_in: bool = cur_v >= value if keep_greater else cur_v <= value
		var prv_in: bool = prv_v >= value if keep_greater else prv_v <= value
		if cur_in:
			if not prv_in:
				out.append(_intersect_axis(prv, cur, axis, value))
			out.append(cur)
		elif prv_in:
			out.append(_intersect_axis(prv, cur, axis, value))
	return out


func _intersect_axis(a: Vector2, b: Vector2, axis: int, value: float) -> Vector2:
	if axis == 0:
		if absf(b.x - a.x) < 0.000001:
			return Vector2(value, a.y)
		var t: float = (value - a.x) / (b.x - a.x)
		return Vector2(value, a.y + (b.y - a.y) * t)
	if absf(b.y - a.y) < 0.000001:
		return Vector2(a.x, value)
	var tz: float = (value - a.y) / (b.y - a.y)
	return Vector2(a.x + (b.x - a.x) * tz, value)
