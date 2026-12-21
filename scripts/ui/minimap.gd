class_name Minimap
extends Control
## Heading-up minimap drawn from the real street graph: water, roads, a GPS
## route line along the streets to the waypoint (or the active mission
## objective), Liam, shops and his destination pin. The map turns with Liam
## so the way ahead is always the top of the circle, and `N` on the rim shows
## where north is.
##
## Geometry is clipped to the circle and stored in pixels around the map
## centre once per refresh. A redraw then only sets one rotation transform and
## draws the cached arrays, so turning the map costs almost no script time.

const RADIUS_METRES: float = 340.0
const REFRESH: float = 0.18
## Redraw while the heading changes by more than this many radians.
const HEADING_REDRAW: float = 0.012
## Sides of the polygon used to clip the map to its circle.
const CIRCLE_SEGMENTS: int = 28

var car: Car
var player: Player
var map_screen: MapScreen
var home: HomeManager
var shops: ShopManager
var respray_pos: Vector2 = Vector2.ZERO
var show_respray: bool = false
var cop_positions: PackedVector2Array = PackedVector2Array()

var _heading: float = 0.0
var _drawn_heading: float = 0.0
var _heading_ready: bool = false
var _timer: float = 0.0
var _cached_origin: Vector2 = Vector2.ZERO
var _px_per_m: float = 1.0
var _radius_px: float = 118.0
# Map layers in pixels relative to the map centre, clipped to the circle.
var _road_pts: Array[PackedVector2Array] = []
var _road_colors: Array[Color] = []
var _road_widths: PackedFloat32Array = PackedFloat32Array()
var _water_px: Array[PackedVector2Array] = []
var _route_runs: Array[PackedVector2Array] = []
var _planner: RoutePlanner = RoutePlanner.new()
var _route: PackedVector2Array = PackedVector2Array()
var _has_dest: bool = false
var _dest_world: Vector2 = Vector2.ZERO
var _dest_is_waypoint: bool = true
var _street_label: String = ""
var _pill_style: StyleBoxFlat = null


func _ready() -> void:
	custom_minimum_size = Vector2(240.0, 240.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pill_style = StyleBoxFlat.new()
	_pill_style.bg_color = Color(0.03, 0.045, 0.07, 0.88)
	_pill_style.border_color = Color(1.0, 1.0, 1.0, 0.24)
	_pill_style.set_border_width_all(1)
	_pill_style.set_corner_radius_all(8)
	set_process(true)


## Heading (radians) that puts the way ahead at the top of the circle.
## Liam's look yaw and the car's forward yaw use the same convention: a
## positive angle turns left, and forward is (-sin, -cos) on the map plane.
static func heading_for(on_foot: bool, look_yaw: float, car_yaw: float) -> float:
	return look_yaw if on_foot else car_yaw


func _process(delta: float) -> void:
	if car == null and player == null:
		return
	var on_foot: bool = player != null and player.active_on_foot
	var look: float = player.look_yaw if player != null else 0.0
	var car_yaw: float = car.heading_yaw() if car != null else 0.0
	var target_heading: float = heading_for(on_foot, look, car_yaw)
	if _heading_ready:
		_heading = lerp_angle(_heading, target_heading, 1.0 - exp(-14.0 * delta))
	else:
		_heading = target_heading
		_heading_ready = true
	var redraw: bool = absf(angle_difference(_drawn_heading, _heading)) > HEADING_REDRAW
	_timer -= delta
	if _timer <= 0.0:
		_timer = REFRESH
		redraw = true
		if on_foot:
			_cached_origin = Vector2(player.global_position.x, player.global_position.z)
		else:
			_cached_origin = Vector2(car.global_position.x, car.global_position.z)
		# Inside the house or a shop: centre the map on that building instead of
		# the hidden interior room far outside the city.
		if map_screen != null and map_screen.has_player_override():
			_cached_origin = map_screen.player_override_world()
		_refresh_street_label()
		_update_route()
		_cache_geometry()
	if redraw:
		_drawn_heading = _heading
		queue_redraw()


## Name of the street under the arrow (or HOME inside the house) for the pill
## at the bottom of the minimap.
func _refresh_street_label() -> void:
	if map_screen != null and map_screen.has_player_override() and home != null \
			and map_screen.player_override_world().distance_to(home.house_center()) < 30.0:
		_street_label = "HOME · 139 CRUIKSHANK ST"
		return
	var hit: Dictionary = WorldData.nearest_road(_cached_origin, 45.0)
	if hit.is_empty():
		_street_label = "OFF ROAD"
		return
	var road: RoadData = hit["road"] as RoadData
	if float(hit["distance"]) > road.width * 0.5 + 10.0:
		_street_label = "OFF ROAD"
		return
	_street_label = (road.road_name if not road.road_name.is_empty() else road.display_class()).to_upper()


## Destination = the waypoint if one is set, else the mission objective.
## The route follows real roads and the planner throttles the recomputes.
func _update_route() -> void:
	_has_dest = false
	if map_screen != null:
		if map_screen.has_waypoint():
			_has_dest = true
			_dest_world = map_screen.waypoint_world()
			_dest_is_waypoint = true
		elif map_screen.has_objective():
			_has_dest = true
			_dest_world = map_screen.objective_world()
			_dest_is_waypoint = false
	if _has_dest:
		var now: float = float(Time.get_ticks_msec()) * 0.001
		_route = _planner.update(_cached_origin, _dest_world, now)
	else:
		_route = PackedVector2Array()
		_planner.clear()


## Rebuild the cached pixel-space map layers around the current centre.
func _cache_geometry() -> void:
	var rect_size: float = minf(size.x, size.y)
	_px_per_m = (rect_size * 0.5) / RADIUS_METRES
	_radius_px = maxf(rect_size * 0.5 - 5.0, 10.0)
	_cache_roads()
	_cache_water()
	_cache_route()


func _cache_roads() -> void:
	_road_pts.clear()
	_road_colors.clear()
	_road_widths = PackedFloat32Array()
	var indices: Array[int] = WorldData.roads_in_radius(_cached_origin, RADIUS_METRES, 140)
	for road_index: int in indices:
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
		pts.resize(road.points.size())
		for i in range(road.points.size()):
			pts[i] = (road.points[i] - _cached_origin) * _px_per_m
		for run: PackedVector2Array in _clip_polyline_circle(pts, _radius_px):
			_road_pts.append(run)
			_road_colors.append(color)
			_road_widths.append(width)


## Clip the water polygons to the view square and then to the map circle,
## once per refresh, so redrawing while the map turns never re-clips them.
func _cache_water() -> void:
	_water_px.clear()
	var view_rect: Rect2 = Rect2(_cached_origin - Vector2.ONE * RADIUS_METRES, Vector2.ONE * RADIUS_METRES * 2.0)
	var clip_circle: PackedVector2Array = _circle_polygon(_radius_px)
	var water_bounds: Array[Rect2] = WorldData.water_bounds
	for wi in range(WorldData.water_polygons.size()):
		if wi < water_bounds.size() and not water_bounds[wi].intersects(view_rect):
			continue
		var poly: PackedVector2Array = WorldData.water_polygons[wi]
		if poly.size() < 3:
			continue
		var clipped: PackedVector2Array = _clip_to_view(poly, view_rect)
		if clipped.size() < 3:
			continue
		var rel: PackedVector2Array = PackedVector2Array()
		rel.resize(clipped.size())
		for i in range(clipped.size()):
			rel[i] = (clipped[i] - _cached_origin) * _px_per_m
		var inside: PackedVector2Array = _clip_convex(rel, clip_circle)
		if inside.size() >= 3:
			_water_px.append(inside)


func _cache_route() -> void:
	_route_runs.clear()
	if _route.size() < 2:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(_route.size())
	for i in range(_route.size()):
		pts[i] = (_route[i] - _cached_origin) * _px_per_m
	_route_runs = _clip_polyline_circle(pts, _radius_px)


func _circle_polygon(radius: float) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(CIRCLE_SEGMENTS)
	for i in range(CIRCLE_SEGMENTS):
		var a: float = TAU * float(i) / float(CIRCLE_SEGMENTS)
		out[i] = Vector2(cos(a), sin(a)) * radius
	return out


func _draw() -> void:
	if car == null and player == null:
		return
	var font: Font = ThemeDB.fallback_font
	var rect_size: float = minf(size.x, size.y)
	var origin_offset: Vector2 = Vector2(size.x, size.y) * 0.5
	var scale: float = (rect_size * 0.5) / RADIUS_METRES

	# clipped frame
	draw_circle(origin_offset, rect_size * 0.5, Color(0.05, 0.06, 0.08, 0.86))

	# Water, roads and route are cached in pixels around the centre: one
	# transform turns the whole layer with the heading.
	draw_set_transform(origin_offset, _heading, Vector2.ONE)
	for poly: PackedVector2Array in _water_px:
		draw_colored_polygon(poly, Color(0.10, 0.22, 0.30))
	for i in range(_road_pts.size()):
		var road_w: float = _road_widths[i]
		# Only the main roads are antialiased: fewer triangles every redraw.
		draw_polyline(_road_pts[i], _road_colors[i], road_w, road_w >= 2.2)
	if not _route_runs.is_empty():
		for pass_i in range(2):
			var rcol: Color = Color(0.01, 0.07, 0.14, 0.88) if pass_i == 0 else Color(0.20, 0.74, 1.0, 0.97)
			var rwidth: float = 8.5 if pass_i == 0 else 5.2
			for run: PackedVector2Array in _route_runs:
				draw_polyline(run, rcol, rwidth, true)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_arc(origin_offset, rect_size * 0.5 - 1.0, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.16), 2.0, true)

	# Destination pin on the rim (or on the spot) and mission marker.
	if _has_dest:
		var rel: Vector2 = (_dest_world - _cached_origin).rotated(_heading) * scale
		var max_r: float = rect_size * 0.5 - 15.0
		var dist_px: float = rel.length()
		var far_away: bool = dist_px > max_r
		var shown_rel: Vector2 = rel.normalized() * max_r if far_away else rel
		var pin: Vector2 = origin_offset + shown_rel
		if _dest_is_waypoint:
			draw_line(pin + Vector2(0.0, 1.0), pin + Vector2(-5.5, -9.0), Color(0.05, 0.04, 0.04, 0.85), 5.5, true)
			var head_pos: Vector2 = pin + Vector2(0.0, -11.0)
			draw_circle(head_pos, 8.5, Color(0.05, 0.04, 0.04, 0.85))
			draw_circle(head_pos, 6.5, Color(0.95, 0.27, 0.20))
			draw_circle(head_pos, 2.4, Color(1.0, 1.0, 1.0))
		else:
			_draw_objective_marker(pin, Color(0.99, 0.80, 0.24))

	# home and shop markers
	if home != null:
		var hrel: Vector2 = (home.house_center() - _cached_origin).rotated(_heading) * scale
		if hrel.length() < rect_size * 0.5 - 10.0:
			var hp: Vector2 = origin_offset + hrel
			draw_circle(hp, 7.5, Color(0.08, 0.06, 0.02, 0.92))
			draw_circle(hp, 5.5, Color(0.98, 0.82, 0.38))
			draw_rect(Rect2(hp + Vector2(-3.0, -1.0), Vector2(6.0, 4.5)), Color(0.2, 0.12, 0.05), true)
			draw_colored_polygon(PackedVector2Array([hp + Vector2(-4.0, -1.5), hp + Vector2(0.0, -4.8), hp + Vector2(4.0, -1.5)]), Color(0.6, 0.14, 0.08))
	if shops != null:
		for spot: Dictionary in shops.spots():
			var srel: Vector2 = ((spot["pos"] as Vector2) - _cached_origin).rotated(_heading) * scale
			if srel.length() > rect_size * 0.5 - 10.0:
				continue
			var sp: Vector2 = origin_offset + srel
			var col: Color = Color(0.25, 0.75, 0.42) if String(spot["kind"]) == "supermarket" else Color(0.96, 0.55, 0.18)
			draw_circle(sp, 6.2, Color(0.04, 0.05, 0.07, 0.9))
			draw_circle(sp, 4.6, col)
	if show_respray:
		var rrel: Vector2 = (respray_pos - _cached_origin).rotated(_heading) * scale
		if rrel.length() < rect_size * 0.5 - 10.0:
			var rp: Vector2 = origin_offset + rrel
			draw_circle(rp, 6.2, Color(0.05, 0.04, 0.07, 0.9))
			draw_circle(rp, 4.6, Color(0.95, 0.35, 0.72))
	# police cars: flashing red/blue blips, alternating like their light bars
	if not cop_positions.is_empty():
		var t_now: float = float(Time.get_ticks_msec()) * 0.001
		for ci in range(cop_positions.size()):
			var crel: Vector2 = (cop_positions[ci] - _cached_origin).rotated(_heading) * scale
			if crel.length() > rect_size * 0.5 - 10.0:
				continue
			var cp: Vector2 = origin_offset + crel
			var red_on: bool = fmod(t_now + float(ci) * 0.23, 0.92) < 0.46
			var ccol: Color = Color(0.96, 0.22, 0.16) if red_on else Color(0.30, 0.52, 1.0)
			draw_circle(cp, 6.2, Color(0.04, 0.05, 0.07, 0.9))
			draw_circle(cp, 4.4, ccol)

	# player arrow: always points straight up because the map turns with Liam
	if player != null or car != null:
		var fwd: Vector2 = Vector2(0.0, -1.0)
		var head: Vector2 = origin_offset + fwd * 11.0
		var left: Vector2 = origin_offset + fwd.rotated(-2.5) * 8.0
		var right_pt: Vector2 = origin_offset + fwd.rotated(2.5) * 8.0
		draw_colored_polygon(PackedVector2Array([head, left, right_pt]), Color(0.3, 0.58, 1.0))
		draw_polyline(PackedVector2Array([head, left, right_pt, head]), Color(0.86, 0.93, 1.0), 1.2, true)
		draw_circle(origin_offset, 2.2, Color(1.0, 1.0, 1.0, 0.95))

	# north marker on the rim; it moves around the circle as the map turns
	var n_dir: Vector2 = Vector2(0.0, -1.0).rotated(_heading)
	var n_pos: Vector2 = origin_offset + n_dir * (rect_size * 0.5 - 16.0)
	draw_circle(n_pos, 9.5, Color(0.04, 0.05, 0.07, 0.86))
	draw_arc(n_pos, 9.5, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.24), 1.2, true)
	draw_string(font, Vector2(n_pos.x - 5.0, n_pos.y + 4.5), "N", HORIZONTAL_ALIGNMENT_CENTER, 10.0, 12, Color(1.0, 1.0, 1.0, 0.92))

	# current street name pill at the bottom of the circle
	if not _street_label.is_empty():
		var fsize: int = 11
		var txt: String = _street_label
		var max_w: float = rect_size - 74.0
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		while tw > max_w and txt.length() > 4:
			txt = txt.substr(0, txt.length() - 2)
			tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var pill_w: float = tw + 22.0
		var pill_y: float = origin_offset.y + rect_size * 0.5 - 34.0
		draw_style_box(_pill_style, Rect2(origin_offset.x - pill_w * 0.5, pill_y - 16.0, pill_w, 21.0))
		draw_string(font, Vector2(origin_offset.x - tw * 0.5, pill_y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.93, 0.96, 1.0, 0.96))


## World XZ point to minimap pixels. The offset from the map centre is turned
## by the heading so the way ahead points up. Snap markers use this; the
## cached layers are turned by an equivalent draw transform.
func _to_map(world: Vector2, origin: Vector2, offset: Vector2, scale: float) -> Vector2:
	return offset + (world - origin).rotated(_heading) * scale


## Largest distance from the map centre of any cached water or road point, in
## pixels. Kept under the circle radius by the clippers; the self-test checks it.
func cached_max_radius() -> float:
	var lo: float = 0.0
	for poly: PackedVector2Array in _water_px:
		for p: Vector2 in poly:
			lo = maxf(lo, p.length())
	for pts: PackedVector2Array in _road_pts:
		for p: Vector2 in pts:
			lo = maxf(lo, p.length())
	for run: PackedVector2Array in _route_runs:
		for p: Vector2 in run:
			lo = maxf(lo, p.length())
	return lo


## Clip a polyline (map pixels around the centre) to the circle. Returns the
## pieces that lie inside, each a connected run of points.
func _clip_polyline_circle(pts: PackedVector2Array, radius: float) -> Array[PackedVector2Array]:
	var runs: Array[PackedVector2Array] = []
	var cur: PackedVector2Array = PackedVector2Array()
	for i in range(pts.size() - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var clipped: Array[Vector2] = _clip_segment_circle(a, b, Vector2.ZERO, radius)
		if clipped.is_empty():
			if cur.size() >= 2:
				runs.append(cur)
			cur = PackedVector2Array()
			continue
		if not cur.is_empty() and cur[cur.size() - 1].distance_squared_to(clipped[0]) > 0.01:
			if cur.size() >= 2:
				runs.append(cur)
			cur = PackedVector2Array()
		if cur.is_empty():
			cur.append(clipped[0])
		cur.append(clipped[1])
		if clipped[1].distance_squared_to(b) > 0.0001:
			# The segment left the circle: this run ends here.
			runs.append(cur)
			cur = PackedVector2Array()
	if cur.size() >= 2:
		runs.append(cur)
	return runs


## Clip a screen-space segment to a circle. Returns [] or [start, end].
func _clip_segment_circle(a: Vector2, b: Vector2, center: Vector2, radius: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	var f: Vector2 = a - center
	var d: Vector2 = b - a
	var a_coef: float = d.length_squared()
	if a_coef < 0.000001:
		if f.length_squared() <= radius * radius:
			out.append(a)
			out.append(b)
		return out
	var b_coef: float = 2.0 * f.dot(d)
	var c_coef: float = f.length_squared() - radius * radius
	var disc: float = b_coef * b_coef - 4.0 * a_coef * c_coef
	if disc < 0.0:
		return out
	var sq: float = sqrt(disc)
	var t1: float = (-b_coef - sq) / (2.0 * a_coef)
	var t2: float = (-b_coef + sq) / (2.0 * a_coef)
	var lo: float = maxf(0.0, t1)
	var hi: float = minf(1.0, t2)
	if lo >= hi:
		return out
	out.append(a + d * lo)
	out.append(a + d * hi)
	return out


## Sutherland-Hodgman clip of a polygon against a convex polygon.
func _clip_convex(poly: PackedVector2Array, clip: PackedVector2Array) -> PackedVector2Array:
	var out: PackedVector2Array = poly
	var n: int = clip.size()
	for i in range(n):
		if out.size() < 3:
			return PackedVector2Array()
		out = _clip_halfplane(out, clip[i], clip[(i + 1) % n])
	return out


func _clip_halfplane(points: PackedVector2Array, a: Vector2, b: Vector2) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var count: int = points.size()
	if count == 0:
		return out
	var edge: Vector2 = b - a
	for i in range(count):
		var cur: Vector2 = points[i]
		var prv: Vector2 = points[(i - 1 + count) % count]
		var cur_in: bool = edge.cross(cur - a) >= 0.0
		var prv_in: bool = edge.cross(prv - a) >= 0.0
		if cur_in:
			if not prv_in:
				out.append(_edge_intersect(prv, cur, a, edge))
			out.append(cur)
		elif prv_in:
			out.append(_edge_intersect(prv, cur, a, edge))
	return out


static func _edge_intersect(p: Vector2, q: Vector2, a: Vector2, edge: Vector2) -> Vector2:
	var d: Vector2 = q - p
	var denom: float = edge.cross(d)
	if absf(denom) < 0.000001:
		return q
	return p + d * (edge.cross(a - p) / denom)


## Gold diamond marker for the mission objective on the minimap.
func _draw_objective_marker(pin: Vector2, color: Color) -> void:
	var c: Vector2 = pin + Vector2(0.0, -2.0)
	var outer: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -12.0), c + Vector2(12.0, 0.0), c + Vector2(0.0, 12.0), c + Vector2(-12.0, 0.0),
	])
	var inner: PackedVector2Array = PackedVector2Array([
		c + Vector2(0.0, -8.5), c + Vector2(8.5, 0.0), c + Vector2(0.0, 8.5), c + Vector2(-8.5, 0.0),
	])
	draw_colored_polygon(outer, Color(0.04, 0.035, 0.03, 0.9))
	draw_colored_polygon(inner, color)
	draw_circle(c, 2.6, Color(0.16, 0.10, 0.02, 0.92))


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
