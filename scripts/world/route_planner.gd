class_name RoutePlanner
extends RefCounted
## Shortest driving route over the baked street graph (WorldData.road_links).
## A* over road end nodes with a Euclidean heuristic and a hard expansion cap,
## then the real road polylines are stitched into one PackedVector2Array
## (world XZ: x = world x, y = world z) from the player to the destination.
## The last route is cached and only recomputed when the destination moves,
## the player leaves the route, or after a throttle interval.

const MAX_EXPANSIONS: int = 6000
const MAX_SNAP: float = 200.0
const WIDE_SCAN_RADIUS: float = 500.0
const DEST_MOVE_DISTANCE: float = 8.0
const OFF_ROUTE_DISTANCE: float = 22.0
const REFRESH_INTERVAL: float = 3.0
const REFRESH_MOVE: float = 55.0
const START_JOIN_MAX: float = 35.0
const END_JOIN_MAX: float = 45.0
const MAX_POINTS: int = 600
const GOAL_KEY: Vector2i = Vector2i(2000000000, 2000000000)

var _route: PackedVector2Array = PackedVector2Array()
var _has_cache: bool = false
var _start: Vector2 = Vector2.ZERO
var _dest: Vector2 = Vector2.ZERO
var _last_time: float = -1000000.0
var _road_index: Dictionary = {}
## Nodes of the largest connected piece of the street graph. Routes are only
## planned inside it, so snapping to a stub road can never leave a blank route.
var _main_nodes: Dictionary = {}
var _main_ready: bool = false

# A* scratch data (one plan at a time).
var _heap_f: Array[float] = []
var _heap_g: Array[float] = []
var _heap_node: Array[Vector2i] = []


## Forget the cached route. The next update() plans a new one.
func clear() -> void:
	_route = PackedVector2Array()
	_has_cache = false
	_dest = Vector2.ZERO
	_last_time = -1000000.0


func route() -> PackedVector2Array:
	return _route


func has_route() -> bool:
	return _route.size() >= 2


func destination() -> Vector2:
	return _dest


## Throttled update used by the minimap and the map. Returns the cached route.
## `now_sec` is a monotonic time in seconds (Time.get_ticks_msec() * 0.001).
func update(from: Vector2, to: Vector2, now_sec: float) -> PackedVector2Array:
	if now_sec < _last_time:
		_last_time = now_sec
	var dest_moved: bool = _has_cache and _dest.distance_to(to) > DEST_MOVE_DISTANCE
	var need: bool = false
	if not _has_cache:
		# No route yet: plan at once for a new destination, otherwise retry
		# twice a second (a failed plan is never kept as a valid cache).
		need = _dest.distance_to(to) > DEST_MOVE_DISTANCE or (now_sec - _last_time) >= 0.5
	else:
		if dest_moved:
			need = true
		elif from.distance_to(_start) > REFRESH_MOVE and (now_sec - _last_time) >= REFRESH_INTERVAL:
			need = true
		elif _distance_to_polyline(from, _route) > OFF_ROUTE_DISTANCE:
			need = true
		elif (now_sec - _last_time) > 60.0:
			need = true
	if need:
		_route = plan(from, to)
		_start = from
		_dest = to
		_last_time = now_sec
		_has_cache = _route.size() >= 2
	return _route


## Plan the shortest route from `from` to `to`. Never cached side effects are
## needed; returns an empty array when no route can be found.
func plan(from: Vector2, to: Vector2) -> PackedVector2Array:
	var empty: PackedVector2Array = PackedVector2Array()
	if from.distance_to(to) < 0.5:
		var tiny: PackedVector2Array = PackedVector2Array()
		tiny.append(from)
		tiny.append(to)
		return tiny
	if WorldData.road_links.is_empty() or WorldData.roads.is_empty():
		return empty
	_ensure_main_component()
	var s: Dictionary = _nearest_graph_road(from)
	var g: Dictionary = _nearest_graph_road(to)
	if s.is_empty() or g.is_empty():
		return empty
	var s_road: RoadData = s["road"] as RoadData
	var g_road: RoadData = g["road"] as RoadData
	var s_idx: int = int(s["index"])
	var g_idx: int = int(g["index"])
	var s_off: float = float(s["offset"])
	var g_off: float = float(g["offset"])
	var goal_point: Vector2 = g["point"] as Vector2
	var start_point: Vector2 = s["point"] as Vector2

	# Same road: simply follow it between the two offsets.
	if s_idx == g_idx:
		var direct: PackedVector2Array = PackedVector2Array()
		if from.distance_to(start_point) <= START_JOIN_MAX:
			_push_point(direct, from)
		else:
			_push_point(direct, start_point)
		_append_road_points(direct, s_road, s_off, g_off)
		_finish(direct, to, goal_point)
		return _simplify(direct)

	# A* from the two ends of the start road to a virtual goal reached from the
	# two ends of the goal road.
	_heap_f.clear()
	_heap_g.clear()
	_heap_node.clear()
	var best_g: Dictionary = {}
	var came_from: Dictionary = {}
	var came_road: Dictionary = {}
	var g_len: float = g_road.length

	var s_start: Vector2i = s_road.node_start
	var s_end: Vector2i = s_road.node_end
	var g_start: Vector2i = g_road.node_start
	var g_end: Vector2i = g_road.node_end
	if s_start == s_end or g_start == g_end:
		return empty
	var s_last: int = s_road.points.size() - 1
	var g_last: int = g_road.points.size() - 1
	var s_costs: Array[float] = [s_off, s_road.length - s_off]
	var s_nodes: Array[Vector2i] = [s_start, s_end]
	var s_xy: Array[Vector2] = [s_road.points[0], s_road.points[s_last]]
	for i in range(2):
		var nk: Vector2i = s_nodes[i]
		var cg: float = s_costs[i]
		if cg + 0.0001 < float(best_g.get(nk, INF)):
			best_g[nk] = cg
			_heap_push(cg + (s_xy[i] as Vector2).distance_to(goal_point), cg, nk)

	var expansions: int = 0
	var found: bool = false
	while not _heap_node.is_empty() and expansions < MAX_EXPANSIONS:
		var popped: Array = _heap_pop()
		var cg2: float = float(popped[0])
		var nk2: Vector2i = popped[1] as Vector2i
		if cg2 > float(best_g.get(nk2, INF)) + 0.0001:
			continue
		expansions += 1
		if nk2 == GOAL_KEY:
			found = true
			break
		# The virtual goal can be entered from either end of the goal road.
		if nk2 == g_start or nk2 == g_end:
			var remaining: float = g_off if nk2 == g_start else g_len - g_off
			var total: float = cg2 + remaining
			if total + 0.0001 < float(best_g.get(GOAL_KEY, INF)):
				best_g[GOAL_KEY] = total
				came_from[GOAL_KEY] = nk2
				came_road[GOAL_KEY] = -1
				_heap_push(total, total, GOAL_KEY)
		var links_v: Variant = WorldData.road_links.get(nk2)
		if links_v == null:
			continue
		for ri_v: Variant in links_v as Array:
			var ri: int = int(ri_v)
			var road: RoadData = WorldData.roads[ri]
			var other: Vector2i
			var other_xy: Vector2
			if nk2 == road.node_start and nk2 != road.node_end:
				other = road.node_end
				other_xy = road.points[road.points.size() - 1]
			elif nk2 == road.node_end and nk2 != road.node_start:
				other = road.node_start
				other_xy = road.points[0]
			else:
				continue
			var ng: float = cg2 + road.length
			if ng + 0.0001 >= float(best_g.get(other, INF)):
				continue
			best_g[other] = ng
			came_from[other] = nk2
			came_road[other] = ri
			_heap_push(ng + other_xy.distance_to(goal_point), ng, other)
	if not found:
		return empty

	# Rebuild the node chain: [start_node, ..., goal_node].
	var chain_nodes: Array[Vector2i] = []
	var chain_roads: Array[int] = []
	var cur: Vector2i = came_from[GOAL_KEY] as Vector2i
	chain_nodes.append(cur)
	var guard: int = 0
	while came_from.has(cur) and guard < 10000:
		guard += 1
		var prev: Vector2i = came_from[cur] as Vector2i
		chain_roads.append(int(came_road[cur]))
		chain_nodes.append(prev)
		cur = prev
	chain_nodes.reverse()
	chain_roads.reverse()
	var first_node: Vector2i = chain_nodes[0]
	var goal_node: Vector2i = chain_nodes[chain_nodes.size() - 1]

	# Stitch the real road geometry.
	var out: PackedVector2Array = PackedVector2Array()
	if from.distance_to(start_point) <= START_JOIN_MAX:
		_push_point(out, from)
	else:
		_push_point(out, start_point)
	# Start road: from the start offset to the chosen end node.
	var s_end_off: float = 0.0 if first_node == s_start else s_road.length
	_append_road_points(out, s_road, s_off, s_end_off)
	# Full roads between nodes.
	for i in range(chain_roads.size()):
		var mid: RoadData = WorldData.roads[chain_roads[i]]
		var from_node: Vector2i = chain_nodes[i]
		if from_node == mid.node_start and from_node != mid.node_end:
			_append_full_road(out, mid, true)
		else:
			_append_full_road(out, mid, false)
	# Goal road: from the entry node to the goal offset.
	var g_from_off: float = 0.0 if goal_node == g_start else g_len
	_append_road_points(out, g_road, g_from_off, g_off)
	_finish(out, to, goal_point)
	return _simplify(out)


# ---------------------------------------------------------------------------
# Graph helpers
# ---------------------------------------------------------------------------

## Find the largest connected set of road end nodes (BFS over the graph).
## Many OSM side roads form small islands that share no end node with the main
## network; snapping to one of those made the A* search fail and the GPS line
## go blank. Cached once per planner.
func _ensure_main_component() -> void:
	if _main_ready:
		return
	_main_ready = true
	_main_nodes.clear()
	if WorldData.road_links.is_empty():
		return
	var visited: Dictionary = {}
	var best: Array[Vector2i] = []
	for key_v: Variant in WorldData.road_links.keys():
		var start: Vector2i = key_v as Vector2i
		if visited.has(start):
			continue
		visited[start] = true
		var comp: Array[Vector2i] = [start]
		var head: int = 0
		while head < comp.size():
			var node: Vector2i = comp[head]
			head += 1
			var links_v: Variant = WorldData.road_links.get(node)
			if links_v == null:
				continue
			for ri_v: Variant in links_v as Array:
				var road: RoadData = WorldData.roads[int(ri_v)]
				var a: Vector2i = road.node_start
				var b: Vector2i = road.node_end
				if a == b:
					continue
				if not visited.has(a):
					visited[a] = true
					comp.append(a)
				if not visited.has(b):
					visited[b] = true
					comp.append(b)
		if comp.size() > best.size():
			best = comp
	for n: Vector2i in best:
		_main_nodes[n] = true


func _is_graph_road(road: RoadData) -> bool:
	if road == null or road.is_bridge or not road.is_drivable():
		return false
	if road.node_start == road.node_end:
		return false
	if road.points.size() < 2:
		return false
	if not _main_nodes.is_empty():
		if not _main_nodes.has(road.node_start) or not _main_nodes.has(road.node_end):
			return false
	return WorldData.road_links.has(road.node_start) and WorldData.road_links.has(road.node_end)


func _index_of(road: RoadData) -> int:
	if _road_index.is_empty():
		for i in range(WorldData.roads.size()):
			_road_index[WorldData.roads[i]] = i
	return int(_road_index.get(road, -1))


## Nearest road that is part of the street graph (not a bridge, linked).
func _nearest_graph_road(p: Vector2) -> Dictionary:
	if WorldData.road_links.is_empty():
		return {}
	var hit: Dictionary = WorldData.nearest_road(p, MAX_SNAP)
	if not hit.is_empty():
		var road: RoadData = hit["road"] as RoadData
		if _is_graph_road(road):
			var idx: int = _index_of(road)
			if idx >= 0:
				return {
					"road": road,
					"index": idx,
					"offset": float(hit["offset"]),
					"point": hit["point"] as Vector2,
					"distance": float(hit["distance"]),
				}
	# The closest road was a bridge, a stub or unlinked: scan around for the
	# nearest road of the main network, then widen the search if needed.
	var best: Dictionary = {}
	var best_d: float = 1.0e9
	for scan: Vector2 in [Vector2(WIDE_SCAN_RADIUS, 1200.0), Vector2(1500.0, 4000.0)]:
		var ids: Array[int] = WorldData.roads_in_radius(p, scan.x, int(scan.y))
		for ri: int in ids:
			var r: RoadData = WorldData.roads[ri]
			if not _is_graph_road(r):
				continue
			if not r.bounds.grow(best_d).has_point(p):
				continue
			var h2: Dictionary = r.closest_point(p)
			var d: float = float(h2["distance"])
			if d < best_d:
				best_d = d
				best = {
					"road": r,
					"index": ri,
					"offset": float(h2["offset"]),
					"point": h2["point"] as Vector2,
					"distance": d,
				}
		if not best.is_empty():
			break
	return best


# ---------------------------------------------------------------------------
# Polyline building
# ---------------------------------------------------------------------------

func _push_point(out: PackedVector2Array, p: Vector2) -> void:
	if out.is_empty():
		out.append(p)
		return
	if out[out.size() - 1].distance_squared_to(p) > 0.04:
		out.append(p)


func _append_full_road(out: PackedVector2Array, road: RoadData, forward: bool) -> void:
	var n: int = road.points.size()
	if n < 2:
		return
	if forward:
		for i in range(n):
			_push_point(out, road.points[i])
	else:
		for i in range(n - 1, -1, -1):
			_push_point(out, road.points[i])


## Append the part of `road` between two offsets along its length, in travel
## order (from_off -> to_off), with exact interpolated ends.
func _append_road_points(out: PackedVector2Array, road: RoadData, from_off: float, to_off: float) -> void:
	if road == null or road.points.size() < 2:
		return
	var length: float = road.length
	var a_off: float = clampf(from_off, 0.0, length)
	var b_off: float = clampf(to_off, 0.0, length)
	if absf(b_off - a_off) < 0.05:
		return
	var forward: bool = b_off > a_off
	var lo: float = a_off if forward else b_off
	var hi: float = b_off if forward else a_off
	var n: int = road.points.size()
	var interior: Array[Vector2] = []
	var acc: float = 0.0
	for i in range(n):
		if i > 0:
			acc += road.points[i - 1].distance_to(road.points[i])
		if acc > lo + 0.06 and acc < hi - 0.06:
			interior.append(road.points[i])
	_push_point(out, road.point_at_offset(a_off))
	if forward:
		for p: Vector2 in interior:
			_push_point(out, p)
	else:
		for i in range(interior.size() - 1, -1, -1):
			_push_point(out, interior[i])
	_push_point(out, road.point_at_offset(b_off))


func _finish(out: PackedVector2Array, to: Vector2, goal_point: Vector2) -> void:
	if out.is_empty():
		_push_point(out, goal_point)
	if to.distance_to(goal_point) <= END_JOIN_MAX:
		_push_point(out, to)
	else:
		_push_point(out, goal_point)


## Drop points that barely move, then cap the point count for cheap drawing.
func _simplify(points: PackedVector2Array) -> PackedVector2Array:
	if points.size() <= 2:
		return points
	var out: PackedVector2Array = PackedVector2Array()
	out.append(points[0])
	var last: Vector2 = points[0]
	for i in range(1, points.size() - 1):
		var p: Vector2 = points[i]
		if p.distance_to(last) >= 1.2:
			out.append(p)
			last = p
	out.append(points[points.size() - 1])
	if out.size() <= MAX_POINTS:
		return out
	var capped: PackedVector2Array = PackedVector2Array()
	var step: float = float(out.size() - 1) / float(MAX_POINTS - 1)
	for i in range(MAX_POINTS - 1):
		capped.append(out[int(round(float(i) * step))])
	capped.append(out[out.size() - 1])
	return capped


# ---------------------------------------------------------------------------
# Small binary min-heap keyed on f
# ---------------------------------------------------------------------------

func _heap_push(f: float, g: float, node: Vector2i) -> void:
	_heap_f.append(f)
	_heap_g.append(g)
	_heap_node.append(node)
	var i: int = _heap_f.size() - 1
	while i > 0:
		var parent: int = (i - 1) >> 1
		if _heap_f[parent] <= _heap_f[i]:
			break
		_swap(i, parent)
		i = parent


## Returns [g, node] for the smallest f.
func _heap_pop() -> Array:
	var g: float = _heap_g[0]
	var node: Vector2i = _heap_node[0]
	var last_i: int = _heap_f.size() - 1
	if last_i > 0:
		_heap_f[0] = _heap_f[last_i]
		_heap_g[0] = _heap_g[last_i]
		_heap_node[0] = _heap_node[last_i]
	_heap_f.pop_back()
	_heap_g.pop_back()
	_heap_node.pop_back()
	var size_now: int = _heap_f.size()
	var i: int = 0
	while true:
		var l: int = i * 2 + 1
		var r: int = l + 1
		var smallest: int = i
		if l < size_now and _heap_f[l] < _heap_f[smallest]:
			smallest = l
		if r < size_now and _heap_f[r] < _heap_f[smallest]:
			smallest = r
		if smallest == i:
			break
		_swap(i, smallest)
		i = smallest
	return [g, node]


func _swap(a: int, b: int) -> void:
	var tf: float = _heap_f[a]
	_heap_f[a] = _heap_f[b]
	_heap_f[b] = tf
	var tg: float = _heap_g[a]
	_heap_g[a] = _heap_g[b]
	_heap_g[b] = tg
	var tn: Vector2i = _heap_node[a]
	_heap_node[a] = _heap_node[b]
	_heap_node[b] = tn


# ---------------------------------------------------------------------------
# Queries
# ---------------------------------------------------------------------------

## Total length of a polyline in metres.
static func polyline_length(points: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(1, points.size()):
		total += points[i - 1].distance_to(points[i])
	return total


## Closest distance from a point to a polyline in metres.
static func _distance_to_polyline(p: Vector2, points: PackedVector2Array) -> float:
	if points.size() == 0:
		return INF
	if points.size() == 1:
		return p.distance_to(points[0])
	var best: float = INF
	for i in range(1, points.size()):
		var a: Vector2 = points[i - 1]
		var b: Vector2 = points[i]
		var ab: Vector2 = b - a
		var l2: float = ab.length_squared()
		var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		var d: float = p.distance_squared_to(a + ab * t)
		if d < best:
			best = d
	return sqrt(best) if best < INF else 0.0
