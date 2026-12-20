class_name ShopSite
extends RefCounted
## Finds real OSM buildings that can become enterable shops, and builds a
## street-facing shopfront inside the building's own footprint. The baked box
## is hidden with WorldData.excluded_buildings, so shops stand where buildings
## (houses, shops, warehouses) really are instead of on random footpath pads.

const MIN_SIDE: float = 4.2
const MAX_SIDE: float = 30.0
const MAX_ROAD_GAP: float = 12.0
const MIN_EDGE: float = 3.4
const INTERACT_RANGE: float = 2.9


## Pick up to `count` shop sites near `anchor` inside [min_d, max_d] metres.
## Used door and centre points keep new shops away from existing ones.
static func pick_sites(
	anchor: Vector2, min_d: float, max_d: float, count: int,
	used_points: Array[Vector2], min_gap: float
) -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	var excluded: Dictionary = WorldData.excluded_buildings
	for i in range(WorldData.buildings.size()):
		if excluded.has(i):
			continue
		var b: BuildingData = WorldData.buildings[i]
		if b.kind == 2 or b.kind == 5:
			continue
		if b.bounds.size.x < MIN_SIDE or b.bounds.size.y < MIN_SIDE:
			continue
		if b.bounds.size.x > MAX_SIDE + 8.0 or b.bounds.size.y > MAX_SIDE + 8.0:
			continue
		var d_anchor: float = b.center.distance_to(anchor)
		if d_anchor < min_d - 35.0 or d_anchor > max_d + 35.0:
			continue
		var site: Dictionary = _make_site(i, b, anchor, d_anchor)
		if not site.is_empty():
			candidates.append(site)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) < float(b["score"])
	)
	var chosen: Array[Dictionary] = []
	for site: Dictionary in candidates:
		if chosen.size() >= count:
			break
		var door: Vector2 = site["door"] as Vector2
		var center: Vector2 = site["center"] as Vector2
		var d_anchor2: float = center.distance_to(anchor)
		if d_anchor2 < min_d or d_anchor2 > max_d:
			continue
		if not clear_of_road(door, 1.2):
			continue
		if WorldData.is_water(door):
			continue
		var ok: bool = true
		for p: Vector2 in used_points:
			if p.distance_to(door) < min_gap:
				ok = false
				break
		if not ok:
			continue
		for other: Dictionary in chosen:
			if (other["door"] as Vector2).distance_to(door) < min_gap:
				ok = false
				break
			if (other["center"] as Vector2).distance_to(center) < 12.0:
				ok = false
				break
		if ok:
			chosen.append(site)
	return chosen


## True when `p` is not on (or right beside) any drivable carriageway.
static func clear_of_road(p: Vector2, margin: float) -> bool:
	var hit: Dictionary = WorldData.nearest_road(p, 18.0)
	if hit.is_empty():
		return true
	var road: RoadData = hit["road"] as RoadData
	return float(hit["distance"]) > road.width * 0.5 + margin


static func _make_site(index: int, b: BuildingData, anchor: Vector2, d_anchor: float) -> Dictionary:
	var poly: PackedVector2Array = b.polygon
	if poly.size() < 3:
		return {}
	# nearest local street (service road to tertiary)
	var roads: Array[int] = WorldData.roads_in_radius(b.center, 46.0, 90)
	var road: RoadData = null
	var road_point: Vector2 = Vector2.ZERO
	var best_gap: float = INF
	for ri: int in roads:
		var r: RoadData = WorldData.roads[ri]
		if not r.is_drivable() or r.is_bridge:
			continue
		if r.road_class < 3 or r.road_class > 6:
			continue
		var hit: Dictionary = r.closest_point(b.center)
		var gap: float = float(hit["distance"]) - r.width * 0.5
		if gap < best_gap:
			best_gap = gap
			road = r
			road_point = hit["point"] as Vector2
	# Keep a footpath's width between the shopfront and the carriageway so the
	# doorstep and outside spawn point are clear of traffic.
	if road == null or best_gap < 2.2 or best_gap > MAX_ROAD_GAP:
		return {}
	# polygon centroid for outward normals
	var centroid: Vector2 = Vector2.ZERO
	for p: Vector2 in poly:
		centroid += p
	centroid /= float(poly.size())
	# front edge = the edge that faces the road and sits closest to it
	var best_score: float = INF
	var front_a: Vector2 = Vector2.ZERO
	var front_b: Vector2 = Vector2.ZERO
	var front_n: Vector2 = Vector2.ZERO
	var n_pts: int = poly.size()
	for i in range(n_pts):
		var a: Vector2 = poly[i]
		var bb: Vector2 = poly[(i + 1) % n_pts]
		var edge: Vector2 = bb - a
		var edge_len: float = edge.length()
		if edge_len < MIN_EDGE:
			continue
		var nrm: Vector2 = Vector2(edge.y, -edge.x).normalized()
		var mid: Vector2 = (a + bb) * 0.5
		if nrm.dot(mid - centroid) < 0.0:
			nrm = -nrm
		var to_road: Vector2 = road_point - mid
		if to_road.length_squared() < 0.01:
			continue
		if nrm.dot(to_road.normalized()) < 0.25:
			continue
		var score: float = to_road.length() - minf(edge_len, 14.0) * 0.2
		if score < best_score:
			best_score = score
			front_a = a
			front_b = bb
			front_n = nrm
	if front_n == Vector2.ZERO:
		return {}
	var u: Vector2 = (front_b - front_a).normalized()
	# Make u point so that a right-handed (x = u, -z = n) frame works out.
	var min_u: float = INF
	var max_u: float = -INF
	var min_n: float = INF
	var max_n: float = -INF
	for p: Vector2 in poly:
		var du: float = p.dot(u)
		var dn: float = p.dot(front_n)
		min_u = minf(min_u, du)
		max_u = maxf(max_u, du)
		min_n = minf(min_n, dn)
		max_n = maxf(max_n, dn)
	var width: float = max_u - min_u
	var depth: float = max_n - min_n
	if width < MIN_SIDE or depth < 4.0 or width > MAX_SIDE or depth > MAX_SIDE:
		return {}
	var center: Vector2 = u * ((min_u + max_u) * 0.5) + front_n * ((min_n + max_n) * 0.5)
	var door_x: float = width * 0.5 - 1.15
	var door: Vector2 = center + u * door_x + front_n * (depth * 0.5 + 1.05)
	# score: prefer shops/retail/unknown kinds, near the anchor, close to the
	# street with a small setback, and a comfortable frontage.
	var kind_bonus: float = 22.0
	if b.kind == 3:
		kind_bonus = 0.0
	elif b.kind == 0:
		kind_bonus = 7.0
	elif b.kind == 4:
		kind_bonus = 15.0
	var score: float = kind_bonus + d_anchor * 0.25 + absf(best_gap - 3.0) * 1.1 + absf(width - 10.0) * 0.35
	if b.height > 20.0:
		score += 6.0
	var left_edge: float = -width * 0.5 + 0.45
	var right_edge: float = door_x - 0.85
	var win_w: float = maxf(1.2, right_edge - left_edge)
	var win_cx: float = (left_edge + right_edge) * 0.5
	return {
		"building": index,
		"center": center,
		"door": door,
		"outward": front_n,
		"yaw": atan2(-front_n.x, -front_n.y),
		"width": width,
		"depth": depth,
		"height": b.height,
		"kind": b.kind,
		"door_x": door_x,
		"win_cx": win_cx,
		"win_w": win_w,
		"score": score,
		"anchor_dist": d_anchor,
	}


## Build the shopfront mesh, signs, glowing doorstep, collider and stream
## anchor for a site. Returns world positions and nodes for the manager.
static func build_shopfront(site: Dictionary, style: Dictionary) -> Dictionary:
	var center: Vector2 = site["center"] as Vector2
	var yaw: float = float(site["yaw"])
	var width: float = float(site["width"])
	var depth: float = float(site["depth"])
	var height: float = clampf(float(site["height"]), 4.7, 26.0)
	var door_x: float = float(site["door_x"])
	var win_cx: float = float(site["win_cx"])
	var win_w: float = float(site["win_w"])
	# Sit the shopfront on the higher ground at its doorstep (footpath height)
	# so the step and the glowing ring are never buried under the pavement.
	var outward_dir: Vector2 = site["outward"] as Vector2
	var along: Vector2 = Vector2(-outward_dir.y, outward_dir.x)
	var door_flat: Vector2 = center + along * door_x + outward_dir * (depth * 0.5 + 0.4)
	var outside_flat: Vector2 = center + along * door_x + outward_dir * (depth * 0.5 + 1.35)
	var gy: float = maxf(
		WorldData.driving_surface_height(center),
		maxf(WorldData.driving_surface_height(door_flat), WorldData.driving_surface_height(outside_flat))
	)

	var root: Node3D = Node3D.new()
	root.name = String(style.get("node_name", "ShopFront"))
	root.position = Vector3(center.x, gy, center.y)
	root.rotation.y = yaw

	var wall_upper: Color = style.get("wall_upper", Color(0.72, 0.68, 0.60)) as Color
	var ground_wall: Color = style.get("ground_wall", Color(0.82, 0.80, 0.74)) as Color
	var fascia_col: Color = style.get("fascia", Color(0.05, 0.28, 0.18)) as Color
	var stripe: Color = style.get("stripe", Color(0.55, 0.82, 0.20)) as Color
	var glass: Color = style.get("glass", Color(0.07, 0.13, 0.16)) as Color
	var frame: Color = Color(0.08, 0.09, 0.10)
	var door_col: Color = style.get("door", Color(0.11, 0.13, 0.15)) as Color
	var concrete: Color = Color(0.60, 0.59, 0.56)
	var roof_col: Color = Color(0.17, 0.18, 0.19)
	var trim_col: Color = Color(0.12, 0.13, 0.14)
	var goods: Array[Color] = [
		Color(0.95, 0.72, 0.16), Color(0.30, 0.62, 0.85), Color(0.82, 0.26, 0.20),
		Color(0.42, 0.78, 0.34), Color(0.92, 0.88, 0.80),
	]
	var accent_goods: Color = style.get("goods", goods[0]) as Color

	var kit: MeshKit = MeshKit.new()
	var zf: float = -depth * 0.5
	var upper_h: float = maxf(1.1, height - 3.4)
	# building mass (inset a little so the shopfront reads as a storey of its own)
	kit.box(Vector3(width, upper_h, depth - 0.14), Vector3(0.0, 3.4 + upper_h * 0.5, 0.07), wall_upper)
	kit.box(Vector3(width - 0.04, 3.46, depth - 0.30), Vector3(0.0, 1.73, 0.15), ground_wall)
	# concrete plinth skirt so the shop never floats above lower ground
	kit.box(Vector3(width + 0.16, 0.60, depth + 0.16), Vector3(0.0, -0.30, 0.0), Color(0.42, 0.41, 0.39))
	# roof slab and parapet
	kit.box(Vector3(width + 0.24, 0.20, depth + 0.24), Vector3(0.0, height + 0.10, 0.0), roof_col)
	kit.box(Vector3(width + 0.10, 0.38, depth + 0.10), Vector3(0.0, height - 0.08, 0.0), trim_col)
	# fascia, stripe and top trim
	kit.box(Vector3(width + 0.06, 0.80, 0.18), Vector3(0.0, 3.12, zf - 0.08), fascia_col)
	kit.box(Vector3(width + 0.08, 0.11, 0.22), Vector3(0.0, 2.68, zf - 0.10), stripe)
	kit.box(Vector3(width + 0.10, 0.13, 0.26), Vector3(0.0, 3.57, zf - 0.08), trim_col)
	# pilasters
	kit.box(Vector3(0.30, 3.44, 0.24), Vector3(-width * 0.5 + 0.15, 1.72, zf - 0.03), fascia_col)
	kit.box(Vector3(0.30, 3.44, 0.24), Vector3(width * 0.5 - 0.15, 1.72, zf - 0.03), fascia_col)
	# shopfront glazing with frame, kick panel and mullions
	kit.box(Vector3(win_w + 0.22, 2.26, 0.12), Vector3(win_cx, 1.40, zf - 0.10), frame)
	kit.box(Vector3(win_w, 2.04, 0.14), Vector3(win_cx, 1.42, zf - 0.12), glass)
	kit.box(Vector3(win_w + 0.22, 0.36, 0.16), Vector3(win_cx, 0.26, zf - 0.10), frame)
	var mullions: int = maxi(1, int(win_w / 1.9))
	for m in range(1, mullions + 1):
		var mx: float = -win_w * 0.5 + win_w * float(m) / float(mullions + 1)
		kit.box(Vector3(0.07, 2.04, 0.14), Vector3(win_cx + mx, 1.42, zf - 0.16), frame)
	# window display: poster + shelves of goods / barred gun-shop window
	kit.box(Vector3(minf(0.62, win_w * 0.4), 1.05, 0.05), Vector3(win_cx - win_w * 0.28, 1.55, zf - 0.20), fascia_col)
	kit.box(Vector3(minf(0.50, win_w * 0.32), 0.22, 0.06), Vector3(win_cx - win_w * 0.28, 1.86, zf - 0.23), stripe)
	kit.box(Vector3(minf(0.50, win_w * 0.32), 0.28, 0.06), Vector3(win_cx - win_w * 0.28, 1.60, zf - 0.23), accent_goods)
	var shelf_n: int = clampi(int(win_w / 1.3), 1, 4)
	for s in range(shelf_n):
		var sx: float = win_cx + win_w * 0.10 + float(s) * 1.15
		if sx + 0.5 > win_cx + win_w * 0.5 - 0.1:
			break
		for row in range(3):
			var gcol: Color = goods[(s + row + int(style.get("palette", 0))) % goods.size()]
			kit.box(Vector3(0.80, 0.17, 0.06), Vector3(sx + 0.35, 1.00 + float(row) * 0.30, zf - 0.20), gcol)
	# door: frame, door, glass slit, handle and doorstep
	kit.box(Vector3(1.22, 2.44, 0.14), Vector3(door_x, 1.22, zf - 0.08), frame)
	kit.box(Vector3(1.04, 2.28, 0.16), Vector3(door_x, 1.14, zf - 0.10), door_col)
	kit.box(Vector3(0.62, 0.95, 0.05), Vector3(door_x, 1.58, zf - 0.19), glass)
	kit.box(Vector3(0.05, 0.34, 0.06), Vector3(door_x - 0.38, 1.10, zf - 0.20), Color(0.80, 0.82, 0.84))
	kit.box(Vector3(1.70, 0.08, 0.90), Vector3(door_x, 0.04, zf - 0.40), concrete)
	# upper-floor windows on the street front
	var storeys: int = int(floor((height - 4.1) / 3.0))
	var cols: int = clampi(int(floor(width / 3.3)), 1, 6)
	for f in range(storeys):
		var wy: float = 4.98 + float(f) * 3.0
		if wy + 0.9 > height - 0.3:
			break
		for c in range(cols):
			var wx: float = -width * 0.5 + (float(c) + 1.0) * width / float(cols + 1)
			kit.box(Vector3(1.42, 1.62, 0.10), Vector3(wx, wy, zf - 0.03), frame)
			kit.box(Vector3(1.24, 1.44, 0.12), Vector3(wx, wy, zf - 0.05), glass)
			kit.box(Vector3(1.50, 0.09, 0.16), Vector3(wx, wy - 0.86, zf - 0.05), concrete)
	kit.commit(root, 0.80, 0.0, true, "ShopFrontMesh")

	# lit fascia sign on the shopfront
	var title: String = String(style.get("name", "SHOP")).to_upper()
	var sign: Label3D = Label3D.new()
	sign.text = title
	sign.font_size = 64
	sign.pixel_size = clampf(width * 0.72 / (maxf(1.0, float(title.length())) * 40.0), 0.0026, 0.0075)
	sign.outline_size = 12
	sign.modulate = style.get("sign_color", Color(0.97, 0.98, 0.92)) as Color
	sign.outline_modulate = fascia_col.darkened(0.6)
	sign.position = Vector3(0.0, 3.12, zf - 0.20)
	root.add_child(sign)

	# tall billboard marker above the roof so shops can be spotted from afar
	var marker_text: String = String(style.get("marker", title))
	var marker: Label3D = Label3D.new()
	marker.text = marker_text
	marker.font_size = 40
	marker.pixel_size = 0.0075
	marker.outline_size = 12
	marker.modulate = style.get("marker_color", Color(1.0, 0.86, 0.24)) as Color
	marker.outline_modulate = Color(0.04, 0.04, 0.05)
	marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.no_depth_test = true
	marker.position = Vector3(0.0, height + 1.05, zf - 0.3)
	root.add_child(marker)

	# glowing doorstep pad
	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: CylinderMesh = CylinderMesh.new()
	ring_mesh.top_radius = 0.82
	ring_mesh.bottom_radius = 0.82
	ring_mesh.height = 0.04
	ring_mesh.radial_segments = 20
	ring.mesh = ring_mesh
	ring.material_override = MeshKit.glow_material(style.get("ring_color", Color(0.30, 0.82, 0.46, 0.6)) as Color, 1.1)
	ring.position = Vector3(door_x, 0.05, zf - 0.72)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# collider for the whole building shell (the doorway is a teleport, like home)
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ShopCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(width + 0.12, height, depth + 0.12)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(cs)
	root.add_child(body)

	# root is not in the scene tree yet, so map the points with its own basis.
	var root_basis: Basis = Basis(Vector3.UP, yaw)
	var door_world: Vector3 = root.position + root_basis * Vector3(door_x, 0.0, zf - 0.10)
	door_world.y = WorldData.driving_surface_height(Vector2(door_world.x, door_world.z))
	var outside_world: Vector3 = root.position + root_basis * Vector3(door_x, 0.0, zf - 1.35)
	outside_world.y = WorldData.driving_surface_height(Vector2(outside_world.x, outside_world.z))
	var outward: Vector2 = site["outward"] as Vector2
	var outside_yaw: float = atan2(-outward.x, -outward.y)
	var stream: Node3D = Node3D.new()
	stream.name = "ShopStreamAnchor"
	stream.position = Vector3(door_x, 0.0, zf - 1.35)
	root.add_child(stream)
	return {
		"root": root,
		"door_pos": door_world,
		"outside_pos": outside_world,
		"outside_yaw": outside_yaw,
		"billboard": marker,
		"sign": sign,
		"ring": ring,
		"stream": stream,
	}
