class_name ChunkBuilder
extends RefCounted
## Builds the merged render geometry for one 256 m world chunk and returns the
## building colliders that belong to it. Everything is generated from OSM data.

const ROAD_Y: float = 0.12
const WALK_Y: float = 0.26
const GREEN_Y: float = 0.035
const RAIL_Y: float = 0.07
const PIER_Y: float = 0.18
const PARAPET: float = 0.55

var road_st: SurfaceTool = SurfaceTool.new()
var walk_st: SurfaceTool = SurfaceTool.new()
var building_st: SurfaceTool = SurfaceTool.new()
var green_st: SurfaceTool = SurfaceTool.new()
var rail_st: SurfaceTool = SurfaceTool.new()
var pier_st: SurfaceTool = SurfaceTool.new()
var colliders: Array[Dictionary] = []

var _world: Node
var _vertex_counts: Dictionary = {}


func _init(world_ref: Node) -> void:
	_world = world_ref
	for st: SurfaceTool in [road_st, walk_st, building_st, green_st, rail_st, pier_st]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)


func build_chunk(key: Vector2i) -> Dictionary:
	var rect: Rect2 = _world.chunk_rect(key)
	var data: Dictionary = _world.chunk_data(key)
	if data.is_empty():
		return {}
	var padded: Rect2 = rect.grow(0.75)

	for idx: Variant in data["roads"] as Array:
		_build_road(_world.roads[int(idx)] as RoadData, padded)
	for idx: Variant in data["green"] as Array:
		var entry: Dictionary = (_world.green[int(idx)] as Dictionary)
		_build_green(entry["poly"] as PackedVector2Array, int(entry["kind"]), padded)
	for idx: Variant in data["piers"] as Array:
		_build_pier(_world.piers[int(idx)] as PackedVector2Array, padded)
	for idx: Variant in data["rails"] as Array:
		_build_rail(_world.rails[int(idx)] as PackedVector2Array, padded)
	for idx: Variant in data["buildings"] as Array:
		if WorldData.excluded_buildings.has(int(idx)):
			continue
		_build_building(_world.buildings[int(idx)] as BuildingData, rect)

	var mesh: ArrayMesh = _commit()
	return {"mesh": mesh, "colliders": colliders}


# ---------------------------------------------------------------------------
# Roads
# ---------------------------------------------------------------------------

func _build_road(road: RoadData, rect: Rect2) -> void:
	var pieces: Array = _clip_polyline(road.points, road.heights, rect)
	if pieces.is_empty():
		return
	var half: float = road.width * 0.5
	var surface_color: Color = Color(
		float(road.road_class) / 8.0,
		float(road.surface) / 2.0,
		road.width / 30.0,
		1.0
	)
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var pts: PackedVector2Array = p["pts"] as PackedVector2Array
		var ys: PackedFloat32Array = p["ys"] as PackedFloat32Array
		if pts.size() < 2:
			continue
		_ribbon(road_st, pts, ys, -half, half, ROAD_Y, surface_color)
		if road.is_bridge:
			# low concrete barriers along the deck
			_wall(walk_st, pts, ys, half - 0.15, ROAD_Y + 0.2, ROAD_Y + 1.0, Color(0.60, 0.59, 0.57), false)
			_wall(walk_st, pts, ys, -half + 0.15, ROAD_Y + 0.2, ROAD_Y + 1.0, Color(0.60, 0.59, 0.57), true)
		elif road.road_class >= 2:
			var walk: float = 2.4 if road.road_class >= 4 else 3.2
			var walk_color: Color = Color(0.40, 0.40, 0.38)
			_ribbon(walk_st, pts, ys, half, half + walk, WALK_Y, walk_color)
			_ribbon(walk_st, pts, ys, -half - walk, -half, WALK_Y, walk_color)
			_wall(walk_st, pts, ys, half, ROAD_Y, WALK_Y, Color(0.55, 0.55, 0.52), false)
			_wall(walk_st, pts, ys, -half, ROAD_Y, WALK_Y, Color(0.55, 0.55, 0.52), true)


func _ribbon(
	st: SurfaceTool,
	pts: PackedVector2Array,
	ys: PackedFloat32Array,
	off_a: float,
	off_b: float,
	lift: float,
	color: Color
) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var normals: PackedVector2Array = _miter_normals(pts)
	var travelled: float = 0.0
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		var seg: float = a.distance_to(b)
		if seg < 0.0001:
			continue
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		var va: Vector2 = a + na * off_a
		var vb: Vector2 = a + na * off_b
		var vc: Vector2 = b + nb * off_b
		var vd: Vector2 = b + nb * off_a
		var ya: float = lift + (ys[i] if ys.size() == n else 0.0)
		var yb: float = lift + (ys[i + 1] if ys.size() == n else 0.0)
		_tri(st, Vector3(va.x, ya, va.y), Vector3(vb.x, ya, vb.y), Vector3(vc.x, yb, vc.y),
			Vector3.UP, Vector2(0.0, travelled), Vector2(1.0, travelled), Vector2(1.0, travelled + seg), color)
		_tri(st, Vector3(va.x, ya, va.y), Vector3(vc.x, yb, vc.y), Vector3(vd.x, yb, vd.y),
			Vector3.UP, Vector2(0.0, travelled), Vector2(1.0, travelled + seg), Vector2(0.0, travelled + seg), color)
		travelled += seg


func _wall(
	st: SurfaceTool,
	pts: PackedVector2Array,
	ys: PackedFloat32Array,
	offset: float,
	y_bottom: float,
	y_top: float,
	color: Color,
	flip: bool
) -> void:
	var n: int = pts.size()
	if n < 2:
		return
	var normals: PackedVector2Array = _miter_normals(pts)
	for i in range(n - 1):
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[i + 1]
		if a.distance_to(b) < 0.0001:
			continue
		var na: Vector2 = normals[i]
		var nb: Vector2 = normals[i + 1]
		var ya: float = (ys[i] if ys.size() == n else 0.0)
		var yb: float = (ys[i + 1] if ys.size() == n else 0.0)
		var va: Vector2 = a + na * offset
		var vb: Vector2 = b + nb * offset
		var n3: Vector3 = Vector3(-na.x if flip else na.x, 0.0, -na.y if flip else na.y).normalized()
		_tri(st, Vector3(va.x, ya + y_bottom, va.y), Vector3(vb.x, yb + y_bottom, vb.y),
			Vector3(vb.x, yb + y_top, vb.y), n3, Vector2.ZERO, Vector2(1.0, 0.0), Vector2(1.0, 1.0), color)
		_tri(st, Vector3(va.x, ya + y_bottom, va.y), Vector3(vb.x, yb + y_top, vb.y),
			Vector3(va.x, ya + y_top, va.y), n3, Vector2.ZERO, Vector2(1.0, 1.0), Vector2(0.0, 1.0), color)


func _miter_normals(pts: PackedVector2Array) -> PackedVector2Array:
	var n: int = pts.size()
	var out: PackedVector2Array = PackedVector2Array()
	out.resize(n)
	for i in range(n):
		var prev: Vector2 = pts[maxi(i - 1, 0)]
		var next: Vector2 = pts[mini(i + 1, n - 1)]
		var d: Vector2 = next - prev
		if d.length_squared() < 0.000001:
			d = Vector2.RIGHT
		d = d.normalized()
		var nrm: Vector2 = Vector2(-d.y, d.x)
		if i > 0 and i < n - 1:
			var d0: Vector2 = (pts[i] - pts[i - 1])
			var d1: Vector2 = (pts[i + 1] - pts[i])
			if d0.length_squared() > 0.000001 and d1.length_squared() > 0.000001:
				d0 = d0.normalized()
				d1 = d1.normalized()
				var n0: Vector2 = Vector2(-d0.y, d0.x)
				var n1: Vector2 = Vector2(-d1.y, d1.x)
				var avg: Vector2 = (n0 + n1)
				if avg.length_squared() > 0.0001:
					avg = avg.normalized()
					var scale: float = clampf(1.0 / maxf(avg.dot(n0), 0.35), 1.0, 2.4)
					nrm = avg * scale
		out[i] = nrm
	return out


# ---------------------------------------------------------------------------
# Buildings
# ---------------------------------------------------------------------------

func _build_building(b: BuildingData, rect: Rect2) -> void:
	if b.polygon.size() < 3:
		return
	if not rect.grow(60.0).intersects(b.bounds):
		return
	var poly: PackedVector2Array = _ensure_ccw(b.polygon)
	var height: float = clampf(b.height, 2.5, 150.0)
	var tint: Color = b.kind_tint()
	var variation: float = _hash01(b.center) * 0.14 - 0.07
	var color: Color = Color(
		clampf(tint.r + variation, 0.0, 1.0),
		clampf(tint.g + variation, 0.0, 1.0),
		clampf(tint.b + variation, 0.0, 1.0),
		clampf(float(b.kind) / 5.0, 0.0, 1.0)
	)

	var perimeter: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var bb: Vector2 = poly[(i + 1) % poly.size()]
		var edge: Vector2 = bb - a
		var edge_len: float = edge.length()
		if edge_len < 0.3:
			continue
		var nrm: Vector2 = Vector2(-edge.y, edge.x).normalized()
		var mid: Vector2 = (a + bb) * 0.5
		if nrm.dot(mid - b.center) < 0.0:
			nrm = -nrm
		var n3: Vector3 = Vector3(nrm.x, 0.0, nrm.y)
		var u0: float = perimeter
		var u1: float = perimeter + edge_len
		_quad(building_st,
			Vector3(a.x, 0.0, a.y), Vector3(bb.x, 0.0, bb.y),
			Vector3(bb.x, height, bb.y), Vector3(a.x, height, a.y),
			n3, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, height), Vector2(u0, height), color)
		# parapet lip
		_quad(building_st,
			Vector3(a.x, height, a.y), Vector3(bb.x, height, bb.y),
			Vector3(bb.x, height + PARAPET, bb.y), Vector3(a.x, height + PARAPET, a.y),
			n3, Vector2(u0, height), Vector2(u1, height), Vector2(u1, height + PARAPET), Vector2(u0, height + PARAPET), color)
		perimeter += edge_len

	# roof
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(poly)
	var roof_color: Color = Color(color.r, color.g, color.b, color.a)
	for i in range(0, tris.size() - 2, 3):
		var p0: Vector2 = poly[tris[i]]
		var p1: Vector2 = poly[tris[i + 1]]
		var p2: Vector2 = poly[tris[i + 2]]
		_tri(building_st,
			Vector3(p0.x, height, p0.y), Vector3(p1.x, height, p1.y), Vector3(p2.x, height, p2.y),
			Vector3.UP, p0, p1, p2, roof_color)

	# oriented collision box
	var longest: float = 0.0
	var dir_x: Vector2 = Vector2.RIGHT
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var bb: Vector2 = poly[(i + 1) % poly.size()]
		var e: Vector2 = bb - a
		if e.length() > longest:
			longest = e.length()
			dir_x = e.normalized()
	var yaw: float = atan2(-dir_x.y, dir_x.x)
	var u: Vector2 = Vector2(cos(yaw), -sin(yaw))
	var v: Vector2 = Vector2(sin(yaw), cos(yaw))
	var min_u: float = INF
	var max_u: float = -INF
	var min_v: float = INF
	var max_v: float = -INF
	for p: Vector2 in poly:
		var du: float = p.dot(u)
		var dv: float = p.dot(v)
		min_u = minf(min_u, du)
		max_u = maxf(max_u, du)
		min_v = minf(min_v, dv)
		max_v = maxf(max_v, dv)
	var center_xz: Vector2 = u * ((min_u + max_u) * 0.5) + v * ((min_v + max_v) * 0.5)
	colliders.append({
		"center": Vector3(center_xz.x, height * 0.5, center_xz.y),
		"size": Vector3(maxf(max_u - min_u, 0.6), height, maxf(max_v - min_v, 0.6)),
		"yaw": yaw,
	})


# ---------------------------------------------------------------------------
# Overlays: landuse, piers, rail
# ---------------------------------------------------------------------------

func _build_green(poly: PackedVector2Array, kind: int, rect: Rect2) -> void:
	var clipped: PackedVector2Array = _clip_polygon(poly, rect)
	if clipped.size() < 3:
		return
	var color: Color = _green_color(kind)
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(clipped)
	if tris.is_empty():
		return
	for i in range(0, tris.size() - 2, 3):
		var p0: Vector2 = clipped[tris[i]]
		var p1: Vector2 = clipped[tris[i + 1]]
		var p2: Vector2 = clipped[tris[i + 2]]
		_tri(green_st,
			Vector3(p0.x, GREEN_Y, p0.y), Vector3(p1.x, GREEN_Y, p1.y), Vector3(p2.x, GREEN_Y, p2.y),
			Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)


func _green_color(kind: int) -> Color:
	match kind:
		1:
			return Color(0.42, 0.39, 0.34)  # port / industrial hardstanding
		2:
			return Color(0.44, 0.44, 0.42)  # commercial
		3:
			return Color(0.40, 0.40, 0.39)  # retail
		4:
			return Color(0.34, 0.37, 0.25)  # residential
		5:
			return Color(0.27, 0.32, 0.20)  # cemetery
		6:
			return Color(0.33, 0.28, 0.24)  # railway
		_:
			return Color(0.28, 0.34, 0.20)  # park / grass


func _build_pier(poly: PackedVector2Array, rect: Rect2) -> void:
	var clipped: PackedVector2Array = _clip_polygon(poly, rect)
	if clipped.size() < 3:
		return
	var tris: PackedInt32Array = Geometry2D.triangulate_polygon(clipped)
	if tris.is_empty():
		return
	var color: Color = Color(0.58, 0.57, 0.54)
	for i in range(0, tris.size() - 2, 3):
		var p0: Vector2 = clipped[tris[i]]
		var p1: Vector2 = clipped[tris[i + 1]]
		var p2: Vector2 = clipped[tris[i + 2]]
		_tri(pier_st,
			Vector3(p0.x, PIER_Y, p0.y), Vector3(p1.x, PIER_Y, p1.y), Vector3(p2.x, PIER_Y, p2.y),
			Vector3.UP, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, color)
	# skirt down to the waterline
	var ccw: PackedVector2Array = _ensure_ccw(clipped)
	for i in range(ccw.size()):
		var a: Vector2 = ccw[i]
		var bb: Vector2 = ccw[(i + 1) % ccw.size()]
		var edge: Vector2 = bb - a
		if edge.length() < 0.4:
			continue
		var nrm: Vector2 = Vector2(-edge.y, edge.x).normalized()
		_quad(pier_st,
			Vector3(a.x, -0.8, a.y), Vector3(bb.x, -0.8, bb.y),
			Vector3(bb.x, PIER_Y, bb.y), Vector3(a.x, PIER_Y, a.y),
			Vector3(nrm.x, 0.0, nrm.y), Vector2.ZERO, Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
			Color(0.46, 0.45, 0.42))


func _build_rail(pts: PackedVector2Array, rect: Rect2) -> void:
	var pieces: Array = _clip_polyline(pts, PackedFloat32Array(), rect)
	for piece: Variant in pieces:
		var p: Dictionary = piece as Dictionary
		var clipped: PackedVector2Array = p["pts"] as PackedVector2Array
		if clipped.size() >= 2:
			_ribbon(rail_st, clipped, PackedFloat32Array(), -1.4, 1.4, RAIL_Y, Color(0.28, 0.26, 0.24))


# ---------------------------------------------------------------------------
# Low level helpers
# ---------------------------------------------------------------------------

func _tri(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, color: Color
) -> void:
	_vertex_counts[st] = int(_vertex_counts.get(st, 0)) + 3
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_color(color)
	st.set_normal(normal)
	st.set_uv(uc)
	st.add_vertex(c)


func _quad(
	st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3,
	ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, color: Color
) -> void:
	_tri(st, a, b, c, normal, ua, ub, uc, color)
	_tri(st, a, c, d, normal, ua, uc, ud, color)


func _commit() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var pairs: Array = [
		[road_st, WorldMaterials.road()],
		[walk_st, WorldMaterials.concrete()],
		[building_st, WorldMaterials.building()],
		[green_st, WorldMaterials.green()],
		[rail_st, WorldMaterials.rail()],
		[pier_st, WorldMaterials.pier()],
	]
	for pair: Variant in pairs:
		var st: SurfaceTool = pair[0] as SurfaceTool
		if int(_vertex_counts.get(st, 0)) == 0:
			continue
		st.set_material(pair[1] as Material)
		st.commit(mesh)
	return mesh


func _ensure_ccw(poly: PackedVector2Array) -> PackedVector2Array:
	if _signed_area(poly) >= 0.0:
		return poly
	var rev: PackedVector2Array = PackedVector2Array(poly)
	rev.reverse()
	return rev


func _signed_area(poly: PackedVector2Array) -> float:
	var total: float = 0.0
	for i in range(poly.size()):
		var a: Vector2 = poly[i]
		var b: Vector2 = poly[(i + 1) % poly.size()]
		total += a.x * b.y - b.x * a.y
	return total * 0.5


func _hash01(p: Vector2) -> float:
	var h: float = sin(p.x * 12.9898 + p.y * 78.233) * 43758.5453
	return h - floor(h)


func _clip_segment(a: Vector2, b: Vector2, rect: Rect2) -> Array:
	# Liang-Barsky
	var t0: float = 0.0
	var t1: float = 1.0
	var dx: float = b.x - a.x
	var dz: float = b.y - a.y
	var checks: Array = [
		[-dx, a.x - rect.position.x],
		[dx, rect.end.x - a.x],
		[-dz, a.y - rect.position.y],
		[dz, rect.end.y - a.y],
	]
	for check: Variant in checks:
		var p: float = (check as Array)[0]
		var q: float = (check as Array)[1]
		if absf(p) < 0.000001:
			if q < 0.0:
				return []
		else:
			var r: float = q / p
			if p < 0.0:
				t0 = maxf(t0, r)
			else:
				t1 = minf(t1, r)
	if t0 > t1:
		return []
	return [
		Vector2(a.x + dx * t0, a.y + dz * t0),
		Vector2(a.x + dx * t1, a.y + dz * t1),
	]


func _seg_t(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab: Vector2 = b - a
	var l2: float = ab.length_squared()
	if l2 < 0.000001:
		return 0.0
	return clampf((p - a).dot(ab) / l2, 0.0, 1.0)


func _clip_polyline(pts: PackedVector2Array, ys: PackedFloat32Array, rect: Rect2) -> Array:
	var pieces: Array = []
	var current: PackedVector2Array = PackedVector2Array()
	var current_ys: PackedFloat32Array = PackedFloat32Array()
	var has_ys: bool = ys.size() == pts.size()
	for i in range(1, pts.size()):
		var a: Vector2 = pts[i - 1]
		var b: Vector2 = pts[i]
		var ya: float = ys[i - 1] if has_ys else 0.0
		var yb: float = ys[i] if has_ys else 0.0
		var seg: Array = _clip_segment(a, b, rect)
		if seg.is_empty():
			_flush_piece(pieces, current, current_ys, has_ys)
			current = PackedVector2Array()
			current_ys = PackedFloat32Array()
			continue
		var ca: Vector2 = seg[0]
		var cb: Vector2 = seg[1]
		if current.size() == 0:
			current.append(ca)
			current_ys.append(lerpf(ya, yb, _seg_t(a, b, ca)))
		elif current[current.size() - 1].distance_to(ca) > 0.05:
			_flush_piece(pieces, current, current_ys, has_ys)
			current = PackedVector2Array()
			current_ys = PackedFloat32Array()
			current.append(ca)
			current_ys.append(lerpf(ya, yb, _seg_t(a, b, ca)))
		current.append(cb)
		current_ys.append(lerpf(ya, yb, _seg_t(a, b, cb)))
	_flush_piece(pieces, current, current_ys, has_ys)
	return pieces


func _flush_piece(pieces: Array, current: PackedVector2Array, ys: PackedFloat32Array, has_ys: bool) -> void:
	if current.size() < 2:
		return
	pieces.append({"pts": current.duplicate(), "ys": ys.duplicate() if has_ys else PackedFloat32Array()})


func _clip_polygon(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var output: PackedVector2Array = PackedVector2Array(poly)
	var x0: float = rect.position.x
	var z0: float = rect.position.y
	var x1: float = rect.end.x
	var z1: float = rect.end.y
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.x >= x0, func(a: Vector2, b: Vector2) -> Vector2: return _ix_x(a, b, x0))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.x <= x1, func(a: Vector2, b: Vector2) -> Vector2: return _ix_x(a, b, x1))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.y >= z0, func(a: Vector2, b: Vector2) -> Vector2: return _ix_z(a, b, z0))
	output = _clip_poly_edge(output, func(p: Vector2) -> bool: return p.y <= z1, func(a: Vector2, b: Vector2) -> Vector2: return _ix_z(a, b, z1))
	return output


func _clip_poly_edge(poly: PackedVector2Array, inside: Callable, intersect: Callable) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = poly.size()
	if n == 0:
		return out
	for i in range(n):
		var cur: Vector2 = poly[i]
		var prv: Vector2 = poly[(i - 1 + n) % n]
		var cur_in: bool = bool(inside.call(cur))
		var prv_in: bool = bool(inside.call(prv))
		if cur_in:
			if not prv_in:
				var hit_a: Vector2 = intersect.call(prv, cur)
				out.append(hit_a)
			out.append(cur)
		elif prv_in:
			var hit_b: Vector2 = intersect.call(prv, cur)
			out.append(hit_b)
	return out


func _ix_x(a: Vector2, b: Vector2, x: float) -> Vector2:
	if absf(b.x - a.x) < 0.000001:
		return Vector2(x, a.y)
	var t: float = (x - a.x) / (b.x - a.x)
	return Vector2(x, a.y + (b.y - a.y) * t)


func _ix_z(a: Vector2, b: Vector2, z: float) -> Vector2:
	if absf(b.y - a.y) < 0.000001:
		return Vector2(a.x, z)
	var t: float = (z - a.y) / (b.y - a.y)
	return Vector2(a.x + (b.x - a.x) * t, z)
