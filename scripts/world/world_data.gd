extends Node
## Autoload: owns the baked Port Melbourne world and answers spatial queries.
##
## The world file (world/port_melbourne.json) is generated from OpenStreetMap by
## tools/convert_osm.py. Coordinates are decimetres in that file and metres here,
## with +x east, +z south, y up. The map is flat at y = 0 apart from bridges.

const CHUNK_SIZE: float = 256.0
const WORLD_FILE: String = "res://world/port_melbourne.json"
const ROAD_SURFACE_Y: float = 0.12
## Raised footpath beside every road of class 2 and up (matches ChunkBuilder.WALK_Y).
const SIDEWALK_Y: float = 0.26
## Low kerb strip along the edge of parks and gardens (matches ChunkBuilder.KERB_Y).
const KERB_Y: float = 0.15
const KERB_WIDTH: float = 0.34
const SPAWN_HINT: Vector2 = Vector2(860.0, 95.0)

var loaded: bool = false
var world_name: String = "Melbourne"
var attribution: String = ""
var origin_latlon: Vector2 = Vector2.ZERO
var bounds: Rect2 = Rect2()
var load_ms: int = 0

var roads: Array[RoadData] = []
var buildings: Array[BuildingData] = []
var water_polygons: Array[PackedVector2Array] = []
var water_bounds: Array[Rect2] = []
var piers: Array[PackedVector2Array] = []
var pier_bounds: Array[Rect2] = []
## Named real places from OpenStreetMap: { "pos": Vector2, "name": String,
## "cat": int }. Category codes match tools/convert_osm.py POI_TAGS.
var pois: Array[Dictionary] = []
## Baked shoreline: bitmask in decimetres plus a signed-distance description
## used by the water shader.
var water_mask: Dictionary = {}
var water_sdf: Dictionary = {}
var green: Array[Dictionary] = []
var green_bounds: Array[Rect2] = []
var rails: Array[PackedVector2Array] = []
## Street furniture from OSM: { "poly": PackedVector2Array, "kind": int, "height": float }.
## Kind codes: 0 timber fence, 1 masonry wall, 2 hedge, 3 guard rail, 4 metal fence.
var barriers: Array[Dictionary] = []
## Footways, cycleways, tracks and steps: { "poly": PackedVector2Array, "kind": int, "width": float }.
## Kind codes: 0 footway, 1 earth track, 2 cycleway, 3 steps, 4 paved plaza.
var paths: Array[Dictionary] = []
## Vector2i chunk -> { "roads": Array[int], "buildings": Array[int],
##                     "green": Array[int], "piers": Array[int], "rails": Array[int],
##                     "barriers": Array[int], "paths": Array[int] }
var chunks: Dictionary = {}
## Vector2i node key -> Array[int] of connected road indices (traffic graph).
var road_links: Dictionary = {}

## Building indices replaced by custom detailed models (e.g. 139 Cruikshank St).
var excluded_buildings: Dictionary = {}

var _grip_cache: Dictionary = {}
var _water_cache: Dictionary = {}
var _kerb_cache: Dictionary = {}
var _bridges: Array[RoadData] = []
var _kerb_chunks: Dictionary = {}


func _ready() -> void:
	load_world()


func load_world() -> void:
	var started: int = Time.get_ticks_msec()
	if not FileAccess.file_exists(WORLD_FILE):
		push_error("WorldData: missing %s" % WORLD_FILE)
		return
	var file: FileAccess = FileAccess.open(WORLD_FILE, FileAccess.READ)
	if file == null:
		push_error("WorldData: could not open %s" % WORLD_FILE)
		return
	var text: String = file.get_as_text()
	file.close()

	var json: JSON = JSON.new()
	var err: int = json.parse(text)
	if err != OK:
		push_error("WorldData: JSON error line %d: %s" % [json.get_error_line(), json.get_error_message()])
		return
	var data: Dictionary = json.data as Dictionary
	if data.is_empty():
		push_error("WorldData: empty world file")
		return

	var meta: Dictionary = data.get("meta", {}) as Dictionary
	world_name = String(meta.get("name", "Melbourne"))
	attribution = String(meta.get("attribution", ""))
	var origin: Array = meta.get("origin", [0.0, 0.0]) as Array
	if origin.size() >= 2:
		origin_latlon = Vector2(float(origin[0]), float(origin[1]))
	var raw_bounds: Array = meta.get("bounds", [0, 0, 0, 0]) as Array
	if raw_bounds.size() >= 4:
		var b: Array = raw_bounds
		bounds = Rect2(
			Vector2(float(b[0]) * 0.1, float(b[1]) * 0.1),
			Vector2((float(b[2]) - float(b[0])) * 0.1, (float(b[3]) - float(b[1])) * 0.1)
		)

	roads.clear()
	for entry: Variant in data.get("roads", []) as Array:
		var e: Dictionary = entry as Dictionary
		var flat: Array = e.get("p", []) as Array
		if flat.size() < 4:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]) * 0.1, float(flat[i + 1]) * 0.1))
		var road: RoadData = RoadData.new()
		road.setup(
			pts,
			float(e.get("w", 80)) * 0.1,
			int(e.get("c", 5)),
			int(e.get("s", 0)),
			int(e.get("b", 0)) == 1,
			int(e.get("one", 0)) == 1,
			String(e.get("n", ""))
		)
		if road.length >= 1.0:
			roads.append(road)

	buildings.clear()
	for entry: Variant in data.get("buildings", []) as Array:
		var e: Dictionary = entry as Dictionary
		var flat: Array = e.get("p", []) as Array
		if flat.size() < 8:
			continue
		var poly: PackedVector2Array = PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			poly.append(Vector2(float(flat[i]) * 0.1, float(flat[i + 1]) * 0.1))
		if poly.size() < 3:
			continue
		var b: BuildingData = BuildingData.new()
		b.setup(
			poly,
			maxf(2.5, float(e.get("h", 90)) * 0.1),
			int(e.get("k", 0)),
			int(e.get("bc", -1)),
			int(e.get("rc", -1)),
			int(e.get("rs", 0)),
			int(e.get("bm", 0))
		)
		buildings.append(b)

	water_polygons.clear()
	water_bounds.clear()
	for entry: Variant in data.get("water", []) as Array:
		var poly: PackedVector2Array = _to_polygon(entry as Array)
		if poly.size() >= 3:
			water_polygons.append(poly)
			water_bounds.append(_polygon_bounds(poly))

	piers.clear()
	pier_bounds.clear()
	for entry: Variant in data.get("piers", []) as Array:
		var e: Dictionary = entry as Dictionary
		var poly: PackedVector2Array = _to_polygon(e.get("p", []) as Array)
		if poly.size() < 3:
			continue
		piers.append(poly)
		pier_bounds.append(_polygon_bounds(poly))

	water_mask = data.get("water_mask", {}) as Dictionary
	water_sdf = data.get("water_sdf", {}) as Dictionary
	if not water_mask.is_empty():
		var raw: String = String(water_mask.get("bits", ""))
		water_mask["data"] = Marshalls.base64_to_raw(raw) if not raw.is_empty() else PackedByteArray()

	green.clear()
	green_bounds.clear()
	for entry: Variant in data.get("green", []) as Array:
		var e: Dictionary = entry as Dictionary
		var poly: PackedVector2Array = _to_polygon(e.get("p", []) as Array)
		if poly.size() < 3:
			continue
		green.append({"poly": poly, "kind": int(e.get("k", 0))})
		green_bounds.append(_polygon_bounds(poly))

	rails.clear()
	for entry: Variant in data.get("rails", []) as Array:
		var flat: Array = entry as Array
		if flat.size() < 4:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for i in range(0, flat.size() - 1, 2):
			pts.append(Vector2(float(flat[i]) * 0.1, float(flat[i + 1]) * 0.1))
		rails.append(pts)

	barriers.clear()
	for entry: Variant in data.get("barriers", []) as Array:
		var e: Dictionary = entry as Dictionary
		var pts: PackedVector2Array = _to_polygon(e.get("p", []) as Array)
		if pts.size() < 2:
			continue
		barriers.append({
			"poly": pts,
			"kind": int(e.get("k", 0)),
			"height": maxf(0.0, float(e.get("h", 0)) * 0.1),
		})

	paths.clear()
	for entry: Variant in data.get("paths", []) as Array:
		var e: Dictionary = entry as Dictionary
		var pts: PackedVector2Array = _to_polygon(e.get("p", []) as Array)
		if pts.size() < 2:
			continue
		paths.append({
			"poly": pts,
			"kind": int(e.get("k", 0)),
			"width": maxf(1.0, float(e.get("w", 18)) * 0.1),
		})

	pois.clear()
	for entry: Variant in data.get("pois", []) as Array:
		var e: Dictionary = entry as Dictionary
		var flat: Array = e.get("p", []) as Array
		var poi_name: String = String(e.get("n", ""))
		if flat.size() < 2 or poi_name.is_empty():
			continue
		pois.append({
			"pos": Vector2(float(flat[0]) * 0.1, float(flat[1]) * 0.1),
			"name": poi_name,
			"cat": int(e.get("c", 0)),
		})

	_build_traffic_graph()
	_build_chunks()
	load_ms = Time.get_ticks_msec() - started
	loaded = true
	print("WorldData: %d roads, %d buildings, %d water polygons, %d places, %d barriers, %d paths, %d ms" % [
		roads.size(), buildings.size(), water_polygons.size(), pois.size(), barriers.size(), paths.size(), load_ms
	])


## Colour used for one real-place category on the map (codes from the converter).
static func poi_color(cat: int) -> Color:
	match cat:
		1, 2:
			return Color(0.95, 0.62, 0.26)  # pub / bar
		3:
			return Color(0.96, 0.50, 0.38)  # restaurant
		4:
			return Color(0.92, 0.80, 0.56)  # cafe
		5:
			return Color(0.46, 0.84, 0.54)  # shop
		6:
			return Color(0.66, 0.64, 0.94)  # school / college
		7:
			return Color(0.55, 0.80, 0.95)  # civic / library / town hall
		8:
			return Color(0.82, 0.72, 0.95)  # place of worship
		9:
			return Color(0.94, 0.56, 0.82)  # arts / museum / theatre
		10:
			return Color(0.96, 0.72, 0.42)  # hotel / hostel
		11:
			return Color(0.60, 0.86, 0.96)  # historic / artwork
		12:
			return Color(0.42, 0.78, 0.62)  # tram / train stop
		13:
			return Color(0.30, 0.88, 0.92)  # ferry
		14:
			return Color(0.44, 0.78, 0.40)  # park / reserve
		15:
			return Color(0.36, 0.76, 0.72)  # sport / marina
		16:
			return Color(0.96, 0.50, 0.52)  # health
		17:
			return Color(0.98, 0.56, 0.30)  # fuel
		18:
			return Color(0.72, 0.78, 0.86)  # named building
		_:
			return Color(0.55, 0.86, 0.96)  # landmark


## Hide a baked OSM building whose centre is closest to `center`, so a custom
## model can take its place without overlapping. Returns the building index.
func exclude_building_near(center: Vector2, tolerance: float = 3.0) -> int:
	var best: int = -1
	var best_d: float = tolerance
	for i in range(buildings.size()):
		var d: float = buildings[i].center.distance_to(center)
		if d < best_d:
			best_d = d
			best = i
	if best >= 0:
		excluded_buildings[best] = true
	return best


func _to_polygon(flat: Array) -> PackedVector2Array:
	var poly: PackedVector2Array = PackedVector2Array()
	for i in range(0, flat.size() - 1, 2):
		poly.append(Vector2(float(flat[i]) * 0.1, float(flat[i + 1]) * 0.1))
	return poly


func _polygon_bounds(poly: PackedVector2Array) -> Rect2:
	var lo: Vector2 = poly[0]
	var hi: Vector2 = poly[0]
	for p in poly:
		lo.x = minf(lo.x, p.x)
		lo.y = minf(lo.y, p.y)
		hi.x = maxf(hi.x, p.x)
		hi.y = maxf(hi.y, p.y)
	return Rect2(lo, hi - lo)


func _node_key(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x * 2.0), roundi(p.y * 2.0))


func _build_traffic_graph() -> void:
	road_links.clear()
	for i in range(roads.size()):
		var road: RoadData = roads[i]
		if not road.is_drivable() or road.is_bridge:
			continue
		road.node_start = _node_key(road.points[0])
		road.node_end = _node_key(road.points[road.points.size() - 1])
		_link(road.node_start, i)
		_link(road.node_end, i)


func _link(key: Vector2i, road_index: int) -> void:
	var list: Array = road_links.get(key, []) as Array
	list.append(road_index)
	road_links[key] = list


func _build_chunks() -> void:
	chunks.clear()
	for i in range(roads.size()):
		var rect: Rect2 = roads[i].bounds.grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["roads"].append(i))
	for i in range(buildings.size()):
		var key: Vector2i = chunk_of(buildings[i].center)
		_chunk(key)["buildings"].append(i)
	for i in range(green.size()):
		var poly: PackedVector2Array = (green[i] as Dictionary)["poly"] as PackedVector2Array
		var rect: Rect2 = _polygon_bounds(poly).grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["green"].append(i))
	for i in range(piers.size()):
		var rect: Rect2 = _polygon_bounds(piers[i]).grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["piers"].append(i))
	for i in range(rails.size()):
		var rect: Rect2 = _polygon_bounds(rails[i]).grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["rails"].append(i))
	for i in range(barriers.size()):
		var poly: PackedVector2Array = (barriers[i] as Dictionary)["poly"] as PackedVector2Array
		var rect: Rect2 = _polygon_bounds(poly).grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["barriers"].append(i))
	for i in range(paths.size()):
		var poly: PackedVector2Array = (paths[i] as Dictionary)["poly"] as PackedVector2Array
		var rect: Rect2 = _polygon_bounds(poly).grow(1.0)
		_for_each_chunk(rect, func(key: Vector2i) -> void: _chunk(key)["paths"].append(i))


func _for_each_chunk(rect: Rect2, callback: Callable) -> void:
	var lo: Vector2i = chunk_of(rect.position)
	var hi: Vector2i = chunk_of(rect.end)
	for cx in range(lo.x, hi.x + 1):
		for cz in range(lo.y, hi.y + 1):
			callback.call(Vector2i(cx, cz))


func _chunk(key: Vector2i) -> Dictionary:
	if not chunks.has(key):
		chunks[key] = {
			"roads": [] as Array[int],
			"buildings": [] as Array[int],
			"green": [] as Array[int],
			"piers": [] as Array[int],
			"rails": [] as Array[int],
			"barriers": [] as Array[int],
			"paths": [] as Array[int],
		}
	return chunks[key] as Dictionary


func chunk_of(p: Vector2) -> Vector2i:
	return Vector2i(floori(p.x / CHUNK_SIZE), floori(p.y / CHUNK_SIZE))


func chunk_rect(key: Vector2i) -> Rect2:
	return Rect2(Vector2(key) * CHUNK_SIZE, Vector2.ONE * CHUNK_SIZE)


func chunk_data(key: Vector2i) -> Dictionary:
	return chunks.get(key, {}) as Dictionary


## Deck elevation at a point: 0 on the flat city, raised on bridges.
func ground_height(p: Vector2) -> float:
	if _bridges.is_empty():
		for road_b: RoadData in roads:
			if road_b.is_bridge:
				_bridges.append(road_b)
	for road in _bridges:
		if not road.bounds.grow(2.0).has_point(p):
			continue
		var hit: Dictionary = road.closest_point(p)
		if float(hit["distance"]) <= road.width * 0.5 + 0.2:
			return ROAD_SURFACE_Y + road.height_at_offset(float(hit["offset"]))
	return 0.0


## True when p lies inside the carriageway of a drivable road other than
## self_road (plus margin), where that road crosses self_road at an angle.
## ChunkBuilder uses it to stop footpaths and kerb faces at junctions, so a
## side street's gutter never runs out across the main road (and the main
## road's kerb stops at the side street mouth). Parallel ways (dual
## carriageways, shared centre lines) do not count as a crossing.
func on_other_road(p: Vector2, self_road: RoadData, margin: float = 0.3) -> bool:
	if self_road == null or self_road.points.size() < 2:
		return false
	var self_dir: Vector2 = Vector2.ZERO
	var base: Vector2i = chunk_of(p)
	for cx in range(base.x - 1, base.x + 2):
		for cz in range(base.y - 1, base.y + 2):
			var data: Dictionary = chunk_data(Vector2i(cx, cz))
			if data.is_empty():
				continue
			for idx: Variant in data["roads"] as Array:
				var road: RoadData = roads[int(idx)]
				if road == self_road or road.is_bridge or not road.is_drivable():
					continue
				if not road.bounds.grow(road.width * 0.5 + margin).has_point(p):
					continue
				var hit: Dictionary = road.closest_point(p)
				if float(hit["distance"]) > road.width * 0.5 + margin:
					continue
				if road.points.size() < 2:
					continue
				if self_dir == Vector2.ZERO:
					var self_hit: Dictionary = self_road.closest_point(p)
					self_dir = self_road.direction_at_offset(float(self_hit["offset"]))
				var other_dir: Vector2 = road.direction_at_offset(float(hit["offset"]))
				if absf(other_dir.dot(self_dir)) > 0.90:
					continue
				return true
	return false


## Height of the surface a car rides on: bridge deck, road, footpath, park
## kerb or open ground.
func driving_surface_height(p: Vector2) -> float:
	var bridge: float = ground_height(p)
	if bridge > 0.0:
		return bridge
	var data: Dictionary = chunk_data(chunk_of(p))
	if not data.is_empty():
		var on_walk: bool = false
		for idx: Variant in data["roads"] as Array:
			var road: RoadData = roads[int(idx)]
			if road.is_bridge or not road.bounds.grow(1.0).has_point(p):
				continue
			var hit: Dictionary = road.closest_point(p)
			var dist: float = float(hit["distance"])
			var half: float = road.width * 0.5
			if dist <= half:
				return ROAD_SURFACE_Y
			if road.road_class >= 2 and dist <= half + (2.4 if road.road_class >= 4 else 3.2):
				on_walk = true
		if on_walk:
			return SIDEWALK_Y
	if is_kerb(p):
		return KERB_Y
	return 0.0


## True when p lies on the low kerb strip inside the edge of a park or garden
## (green kinds 5 and 7, the same polygons ChunkBuilder raises kerbs along).
func is_kerb(p: Vector2) -> bool:
	var key: Vector2i = Vector2i(floori(p.x), floori(p.y))
	var cached: Variant = _kerb_cache.get(key)
	if cached != null:
		return cached as bool
	var on_kerb: bool = _kerb_test(p)
	if _kerb_cache.size() > 80000:
		_kerb_cache.clear()
	_kerb_cache[key] = on_kerb
	return on_kerb


func _kerb_test(p: Vector2) -> bool:
	var segs: PackedFloat32Array = _kerb_segments(chunk_of(p))
	var reach: float = KERB_WIDTH + 0.05
	var reach_sq: float = reach * reach
	var count: int = segs.size() / 6
	for i in range(count):
		var o: int = i * 6
		var ax: float = segs[o]
		var az: float = segs[o + 1]
		var dx: float = segs[o + 2] - ax
		var dz: float = segs[o + 3] - az
		var l2: float = dx * dx + dz * dz
		if l2 < 0.000001:
			continue
		var t: float = clampf(((p.x - ax) * dx + (p.y - az) * dz) / l2, 0.0, 1.0)
		var cx: float = p.x - (ax + dx * t)
		var cz: float = p.y - (az + dz * t)
		var side: float = cx * segs[o + 4] + cz * segs[o + 5]
		if side < -0.02 or side > reach:
			continue
		if cx * cx + cz * cz <= reach_sq:
			return true
	return false


func _kerb_kind(kind: int) -> bool:
	return kind == 5 or kind == 7


## True when p is on a carriageway. Park kerbs never exist there, even when
## the park polygon boundary follows the middle of a street.
func _kerb_on_road(p: Vector2) -> bool:
	var hit: Dictionary = nearest_road(p, 16.0)
	if hit.is_empty():
		return false
	var road: RoadData = hit["road"] as RoadData
	return float(hit["distance"]) < road.width * 0.5 + 0.9


## Kerb segments of one chunk as flat floats: ax, az, bx, bz, inward_x, inward_z.
## Built on first use and kept, because the edge test runs for every wheel.
func _kerb_segments(key: Vector2i) -> PackedFloat32Array:
	if _kerb_chunks.has(key):
		return _kerb_chunks[key] as PackedFloat32Array
	var out: PackedFloat32Array = PackedFloat32Array()
	var data: Dictionary = chunk_data(key)
	if not data.is_empty():
		var rect: Rect2 = chunk_rect(key).grow(1.0)
		for idx: Variant in data.get("green", []) as Array:
			var entry: Dictionary = green[int(idx)]
			if not _kerb_kind(int(entry.get("kind", 7))):
				continue
			var poly: PackedVector2Array = entry["poly"] as PackedVector2Array
			var n: int = poly.size()
			if n < 3:
				continue
			var area2: float = 0.0
			for i in range(n):
				var pa: Vector2 = poly[i]
				var pb: Vector2 = poly[(i + 1) % n]
				area2 += pa.x * pb.y - pb.x * pa.y
			var sgn: float = 1.0 if area2 > 0.0 else -1.0
			for i in range(n):
				var a: Vector2 = poly[i]
				var b: Vector2 = poly[(i + 1) % n]
				var d: Vector2 = b - a
				var dl: float = d.length()
				if dl < 0.25:
					continue
				d /= dl
				var inward: Vector2 = Vector2(-d.y * sgn, d.x * sgn)
				var t0: float = 0.0
				var t1: float = 1.0
				var keep: bool = true
				for axis in range(2):
					var dir_c: float = d.x if axis == 0 else d.y
					var p0: float = a.x if axis == 0 else a.y
					var lo: float = rect.position.x if axis == 0 else rect.position.y
					var hi: float = rect.end.x if axis == 0 else rect.end.y
					if absf(dir_c * dl) < 0.000001:
						if p0 < lo or p0 > hi:
							keep = false
							break
					else:
						var ta: float = (lo - p0) / (dir_c * dl)
						var tb: float = (hi - p0) / (dir_c * dl)
						if ta > tb:
							var tmp: float = ta
							ta = tb
							tb = tmp
						t0 = maxf(t0, ta)
						t1 = minf(t1, tb)
						if t0 >= t1:
							keep = false
							break
				if not keep:
					continue
				var ca: Vector2 = a + d * dl * t0
				var cb: Vector2 = a + d * dl * t1
				if _kerb_on_road((ca + cb) * 0.5):
					continue
				out.append(ca.x)
				out.append(ca.y)
				out.append(cb.x)
				out.append(cb.y)
				out.append(inward.x)
				out.append(inward.y)
	_kerb_chunks[key] = out
	return out


## Grip multiplier and roughness for the tyre model.
func surface_at(p: Vector2) -> Dictionary:
	var key: Vector2i = Vector2i(floori(p.x / 2.0), floori(p.y / 2.0))
	var cached: Variant = _grip_cache.get(key)
	if cached != null:
		return cached as Dictionary
	var result: Dictionary = {"grip": 0.98, "label": "asphalt"}
	var data: Dictionary = chunk_data(chunk_of(p))
	if not data.is_empty():
		for idx: Variant in data["roads"] as Array:
			var road: RoadData = roads[int(idx)]
			if not road.bounds.grow(1.0).has_point(p):
				continue
			var hit: Dictionary = road.closest_point(p)
			if float(hit["distance"]) <= road.width * 0.5 + 0.6:
				if road.surface == 1:
					result = {"grip": 0.62, "label": "gravel"}
				elif road.surface == 2:
					result = {"grip": 0.95, "label": "concrete"}
				else:
					result = {"grip": 0.99, "label": "asphalt"}
				_grip_cache[key] = result
				return result
		if is_kerb(p):
			result = {"grip": 0.86, "label": "kerb"}
			_grip_cache[key] = result
			return result
		for idx: Variant in data.get("paths", []) as Array:
			var pe: Dictionary = paths[int(idx)]
			var pp: PackedVector2Array = pe["poly"] as PackedVector2Array
			if _polyline_near(p, pp, float(pe["width"]) * 0.5 + 0.35):
				if int(pe["kind"]) == 1:
					result = {"grip": 0.72, "label": "gravel"}
				else:
					result = {"grip": 0.95, "label": "concrete"}
				_grip_cache[key] = result
				return result
		for idx: Variant in data.get("green", []) as Array:
			var entry: Dictionary = green[int(idx)]
			var poly: PackedVector2Array = entry["poly"] as PackedVector2Array
			if Geometry2D.is_point_in_polygon(p, poly):
				var gkind: int = int(entry.get("kind", 7))
				if gkind == 0 or gkind == 4 or gkind == 5 or gkind == 7:
					result = {"grip": 0.66, "label": "grass"}
				else:
					result = {"grip": 0.90, "label": "concrete"}
				break
	if _grip_cache.size() > 60000:
		_grip_cache.clear()
	_grip_cache[key] = result
	return result


func _polyline_near(p: Vector2, pts: PackedVector2Array, max_dist: float) -> bool:
	var max_sq: float = max_dist * max_dist
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var ab: Vector2 = pts[i] - a
		var l2: float = ab.length_squared()
		var t: float = clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 0.000001 else 0.0
		if p.distance_squared_to(a + ab * t) <= max_sq:
			return true
	return false


func is_water(p: Vector2) -> bool:
	var key: Vector2i = Vector2i(floori(p.x / 8.0), floori(p.y / 8.0))
	var cached: Variant = _water_cache.get(key)
	if cached != null:
		return cached as bool
	var wet: bool = _mask_water(p)
	if wet:
		for i in range(piers.size()):
			if pier_bounds[i].grow(1.0).has_point(p) and Geometry2D.is_point_in_polygon(p, piers[i]):
				wet = false
				break
	if _water_cache.size() > 60000:
		_water_cache.clear()
	_water_cache[key] = wet
	return wet


func _mask_water(p: Vector2) -> bool:
	if water_mask.is_empty():
		return false
	var origin: Array = water_mask.get("origin", []) as Array
	var size: Array = water_mask.get("size", []) as Array
	if origin.size() < 2 or size.size() < 2:
		return false
	var cell: float = float(water_mask.get("cell", 80.0)) * 0.1
	var col: int = int(floor((p.x - float(origin[0]) * 0.1) / cell))
	var row: int = int(floor((p.y - float(origin[1]) * 0.1) / cell))
	var w: int = int(size[0])
	var h: int = int(size[1])
	if col < 0 or row < 0 or col >= w or row >= h:
		return false
	var data: PackedByteArray = water_mask.get("data", PackedByteArray()) as PackedByteArray
	var index: int = row * w + col
	if index >> 3 >= data.size():
		return false
	return (data[index >> 3] & (1 << (index & 7))) != 0


## Nearest drivable road to a point. Returns {} when nothing is within max_distance.
func nearest_road(p: Vector2, max_distance: float = 120.0) -> Dictionary:
	var best: Dictionary = {}
	var best_distance: float = max_distance
	var base: Vector2i = chunk_of(p)
	var reach: int = int(ceilf(max_distance / CHUNK_SIZE)) + 1
	# Search in expanding rings so best_distance shrinks early and the
	# bounds test rejects most roads without a closest_point scan.
	for ring: int in range(reach + 1):
		for cx in range(base.x - ring, base.x + ring + 1):
			for cz in range(base.y - ring, base.y + ring + 1):
				if ring > 0 and absi(cx - base.x) != ring and absi(cz - base.y) != ring:
					continue
				var data: Dictionary = chunk_data(Vector2i(cx, cz))
				if data.is_empty():
					continue
				for idx: Variant in data["roads"] as Array:
					var road: RoadData = roads[int(idx)]
					if not road.is_drivable():
						continue
					if not road.bounds.grow(best_distance).has_point(p):
						continue
					var hit: Dictionary = road.closest_point(p)
					var d: float = float(hit["distance"])
					if d < best_distance:
						best_distance = d
						best = {
							"road": road,
							"distance": d,
							"offset": float(hit["offset"]),
							"point": hit["point"] as Vector2,
						}
	return best


## All drivable roads whose geometry comes within radius of p (minimap, traffic).
func roads_in_radius(p: Vector2, radius: float, limit: int = 400) -> Array[int]:
	var out: Array[int] = []
	var base: Vector2i = chunk_of(p)
	var reach: int = int(ceilf(radius / CHUNK_SIZE)) + 1
	var search: Rect2 = Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2.0).grow(80.0)
	for cx in range(base.x - reach, base.x + reach + 1):
		for cz in range(base.y - reach, base.y + reach + 1):
			var data: Dictionary = chunk_data(Vector2i(cx, cz))
			if data.is_empty():
				continue
			for idx: Variant in data["roads"] as Array:
				var road: RoadData = roads[int(idx)]
				if road.bounds.intersects(search):
					out.append(int(idx))
					if out.size() >= limit:
						return out
	return out


func random_drivable_road() -> int:
	for _attempt in range(64):
		var idx: int = randi_range(0, roads.size() - 1)
		var road: RoadData = roads[idx]
		if road.is_drivable() and not road.is_bridge and road.length > 18.0:
			return idx
	return 0


## Spawn on Beach Street by Station Pier, facing along the road.
func spawn_transform() -> Transform3D:
	var hint: Vector2 = SPAWN_HINT
	var hit: Dictionary = nearest_road(hint, 600.0)
	if hit.is_empty():
		var idx: int = random_drivable_road()
		var road: RoadData = roads[idx]
		hit = {
			"road": road,
			"distance": 0.0,
			"offset": road.length * 0.5,
			"point": road.point_at_offset(road.length * 0.5),
		}
	var road: RoadData = hit["road"] as RoadData
	var offset: float = float(hit["offset"])
	var point: Vector2 = road.point_at_offset(offset)
	var dir: Vector2 = road.direction_at_offset(offset)
	# the car's forward axis is -Z, so face it along the road direction
	var basis_yaw: float = atan2(-dir.x, -dir.y)
	var y: float = ROAD_SURFACE_Y + road.height_at_offset(offset)
	return Transform3D(Basis(Vector3.UP, basis_yaw), Vector3(point.x, y + 0.10, point.y))
