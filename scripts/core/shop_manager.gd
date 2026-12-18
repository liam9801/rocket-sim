class_name ShopManager
extends Node3D
## Supermarkets (selling Zombik energy drinks and snacks) and gun shops. Each
## shop is a small shopfront on a footpath, with a glowing pad and a map marker.

const INTERACT_RANGE: float = 3.4
const ZOMBIK_MAX: int = 8

var _spots: Array[Dictionary] = []
var _avoid: Array[Vector2] = []


func setup(origin: Vector3, avoid_points: Array[Vector2] = []) -> void:
	if not _spots.is_empty():
		return
	_avoid = avoid_points.duplicate()
	var origin2: Vector2 = Vector2(origin.x, origin.z)
	var home_anchor: Vector2 = Vector2(1918.2, -484.3)
	# 0: supermarket near spawn, 1: supermarket near home, 2: gun shop near
	# home, 3: gun shop on the way across town.
	_place_shop(0, "supermarket", "Garden City Market", origin2, 45.0, 190.0, 40.0)
	_place_shop(1, "supermarket", "Cruikshank Corner Store", home_anchor, 30.0, 170.0, 40.0)
	_place_shop(2, "gun_shop", "Cruikshank Firearms", home_anchor, 25.0, 190.0, 30.0)
	_place_shop(3, "gun_shop", "Port Gun & Ammo", origin2, 120.0, 480.0, 40.0)


func _place_shop(index: int, kind: String, shop_name: String, anchor: Vector2, min_d: float, max_d: float, min_gap: float) -> void:
	var candidates: Array[int] = WorldData.roads_in_radius(anchor, max_d + 40.0, 700)
	if candidates.is_empty():
		return
	# deterministic ordering: closest roads to the anchor first
	var ranked: Array[Dictionary] = []
	for idx: int in candidates:
		var road: RoadData = WorldData.roads[idx]
		if not road.is_drivable() or road.is_bridge:
			continue
		if road.road_class < 4 or road.road_class > 6 or road.length < 24.0:
			continue
		var hit: Dictionary = road.closest_point(anchor)
		ranked.append({"idx": idx, "road": road, "dist": float(hit["distance"]), "offset": float(hit["offset"])})
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	var chosen: Dictionary = {}
	for pass_index in range(2):
		for info: Dictionary in ranked:
			var road: RoadData = info["road"] as RoadData
			var offset: float = clampf(float(info["offset"]), 6.0, road.length - 6.0)
			# try a few offsets around the closest point if the first is taken
			var offsets: Array[float] = [offset, clampf(offset + 9.0, 6.0, road.length - 6.0), clampf(offset - 9.0, 6.0, road.length - 6.0)]
			for off: float in offsets:
				var point: Vector2 = road.point_at_offset(off)
				var dir: Vector2 = road.direction_at_offset(off)
				var right: Vector2 = Vector2(-dir.y, dir.x)
				for side: float in [1.0, -1.0]:
					var spot_pos: Vector2 = point + right * side * (road.width * 0.5 + 2.0)
					if spot_pos.distance_to(anchor) < min_d or spot_pos.distance_to(anchor) > max_d:
						continue
					if WorldData.is_water(spot_pos) or WorldData.is_water(point):
						continue
					if _near_carriageway(spot_pos):
						continue
					if _blocked(spot_pos, min_gap if pass_index == 0 else 22.0):
						continue
					chosen = {"pos": spot_pos, "face": -right * side, "dir": dir}
					break
				if not chosen.is_empty():
					break
			if not chosen.is_empty():
				break
		if not chosen.is_empty():
			break
	if chosen.is_empty():
		return
	_create_shop(index, kind, shop_name, chosen["pos"] as Vector2, chosen["face"] as Vector2)


func _blocked(spot_pos: Vector2, gap: float) -> bool:
	for spot: Dictionary in _spots:
		if (spot["pos"] as Vector2).distance_to(spot_pos) < gap:
			return true
	for p: Vector2 in _avoid:
		if p.distance_to(spot_pos) < 12.0:
			return true
	return false


func _near_carriageway(p: Vector2) -> bool:
	var nearby: Array[int] = WorldData.roads_in_radius(p, 16.0, 40)
	for idx: int in nearby:
		var r: RoadData = WorldData.roads[idx]
		if not r.is_drivable():
			continue
		var hit: Dictionary = r.closest_point(p)
		if float(hit["distance"]) <= r.width * 0.5 + 1.15:
			return true
	return false


func _create_shop(index: int, kind: String, shop_name: String, pos: Vector2, face_dir: Vector2) -> void:
	var gy: float = WorldData.driving_surface_height(pos)
	var root: Node3D = Node3D.new()
	root.name = "Shop_%d_%s" % [index, kind]
	add_child(root)
	root.position = Vector3(pos.x, gy, pos.y)
	var yaw: float = atan2(-face_dir.x, -face_dir.y)
	root.rotation.y = yaw

	var supermarket: bool = kind == "supermarket"
	var kit: MeshKit = MeshKit.new()
	var wall: Color = Color(0.80, 0.78, 0.70) if supermarket else Color(0.26, 0.25, 0.25)
	var fascia: Color = Color(0.05, 0.27, 0.17) if supermarket else Color(0.07, 0.07, 0.08)
	var stripe: Color = Color(0.55, 0.82, 0.20) if supermarket else Color(0.95, 0.52, 0.12)
	var glass: Color = Color(0.07, 0.12, 0.15) if supermarket else Color(0.05, 0.07, 0.09)
	var frame: Color = Color(0.09, 0.10, 0.11)
	var door_col: Color = Color(0.12, 0.14, 0.16)
	var shelf_a: Color = Color(0.95, 0.72, 0.16)
	var shelf_b: Color = Color(0.30, 0.62, 0.85)
	var shelf_c: Color = Color(0.80, 0.26, 0.20)

	# building shell
	kit.box(Vector3(4.4, 3.0, 2.0), Vector3(0.0, 1.50, 0.0), wall)
	kit.box(Vector3(4.6, 0.72, 2.16), Vector3(0.0, 3.16, 0.0), fascia)
	kit.box(Vector3(4.62, 0.14, 2.18), Vector3(0.0, 2.78, 0.0), stripe)
	kit.box(Vector3(4.68, 0.14, 2.24), Vector3(0.0, 3.56, 0.0), Color(0.14, 0.15, 0.16))
	# front glazing on local -Z
	kit.box(Vector3(2.55, 1.62, 0.08), Vector3(-0.80, 1.62, -1.02), frame)
	kit.box(Vector3(2.37, 1.46, 0.10), Vector3(-0.80, 1.62, -1.03), glass)
	# window display / posters
	if supermarket:
		kit.box(Vector3(0.62, 1.12, 0.04), Vector3(-1.65, 1.62, -1.09), Color(0.06, 0.16, 0.09))
		kit.box(Vector3(0.50, 0.22, 0.05), Vector3(-1.65, 1.95, -1.10), Color(0.45, 0.90, 0.25))
		kit.box(Vector3(0.50, 0.30, 0.05), Vector3(-1.65, 1.72, -1.10), Color(0.86, 0.92, 0.84))
		for sx: float in [-0.85, 0.0]:
			kit.box(Vector3(0.70, 0.16, 0.05), Vector3(sx, 1.18, -1.09), shelf_a if sx < -0.4 else shelf_b)
			kit.box(Vector3(0.70, 0.16, 0.05), Vector3(sx, 1.44, -1.09), shelf_c if sx < -0.4 else shelf_a)
			kit.box(Vector3(0.70, 0.16, 0.05), Vector3(sx, 1.70, -1.09), shelf_b if sx < -0.4 else shelf_c)
	else:
		# barred gun-shop window with a couple of display rifle silhouettes
		for bx: float in [-1.98, -1.28, -0.62, 0.0]:
			kit.box(Vector3(0.05, 1.50, 0.06), Vector3(bx, 1.62, -1.10), frame)
		kit.box(Vector3(1.25, 0.12, 0.05), Vector3(-0.82, 1.72, -1.09), Color(0.22, 0.23, 0.25))
		kit.box(Vector3(0.60, 0.08, 0.05), Vector3(-0.82, 1.38, -1.09), Color(0.22, 0.23, 0.25))
		kit.box(Vector3(0.60, 1.12, 0.04), Vector3(-1.65, 1.62, -1.11), Color(0.80, 0.42, 0.10))
		kit.box(Vector3(0.50, 0.24, 0.05), Vector3(-1.65, 1.88, -1.12), Color(0.10, 0.08, 0.06))
	# door
	kit.box(Vector3(1.02, 2.22, 0.08), Vector3(1.55, 1.26, -1.02), frame)
	kit.box(Vector3(0.88, 2.10, 0.10), Vector3(1.55, 1.24, -1.03), door_col)
	kit.box(Vector3(0.56, 0.90, 0.04), Vector3(1.55, 1.70, -1.09), glass)
	kit.box(Vector3(0.05, 0.30, 0.05), Vector3(1.24, 1.12, -1.10), Color(0.78, 0.80, 0.82))
	# side awning
	kit.box(Vector3(4.7, 0.08, 0.85), Vector3(0.0, 2.72, -1.42), stripe)
	kit.commit(root, 0.74, 0.05, true, "ShopMesh")

	# lit fascia signs
	var sign_a: Label3D = Label3D.new()
	sign_a.text = "SUPERMARKET" if supermarket else "GUN SHOP"
	sign_a.font_size = 58
	sign_a.pixel_size = 0.006
	sign_a.outline_size = 12
	sign_a.modulate = Color(0.96, 0.98, 0.90) if supermarket else Color(1.0, 0.74, 0.30)
	sign_a.outline_modulate = Color(0.02, 0.06, 0.03) if supermarket else Color(0.06, 0.03, 0.01)
	sign_a.position = Vector3(0.0, 3.18, -1.16)
	root.add_child(sign_a)
	var sign_b: Label3D = Label3D.new()
	sign_b.text = "ZOMBIK" if supermarket else "AMMO · FIREARMS"
	sign_b.font_size = 54 if supermarket else 32
	sign_b.pixel_size = 0.0065 if supermarket else 0.0052
	sign_b.outline_size = 12
	sign_b.modulate = Color(0.55, 0.95, 0.30) if supermarket else Color(0.92, 0.92, 0.94)
	sign_b.outline_modulate = Color(0.02, 0.05, 0.02) if supermarket else Color(0.04, 0.04, 0.05)
	sign_b.position = Vector3(0.0, 3.92, -1.16)
	root.add_child(sign_b)
	var shop_label: Label3D = Label3D.new()
	shop_label.text = shop_name.to_upper()
	shop_label.font_size = 34
	shop_label.pixel_size = 0.0052
	shop_label.outline_size = 10
	shop_label.modulate = Color(0.94, 0.96, 0.98)
	shop_label.outline_modulate = Color(0.03, 0.04, 0.05)
	shop_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	shop_label.no_depth_test = true
	shop_label.position = Vector3(0.0, 4.65, -0.4)
	root.add_child(shop_label)

	# glowing pad on the footpath
	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: CylinderMesh = CylinderMesh.new()
	ring_mesh.top_radius = 1.25
	ring_mesh.bottom_radius = 1.25
	ring_mesh.height = 0.05
	ring_mesh.radial_segments = 24
	ring.mesh = ring_mesh
	ring.material_override = MeshKit.glow_material(Color(0.22, 0.75, 0.42, 0.55) if supermarket else Color(1.0, 0.55, 0.16, 0.55), 1.2)
	ring.position = Vector3(0.0, 0.04, -1.85)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(ring)

	# soft shop light
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(0.55, 0.95, 0.62) if supermarket else Color(1.0, 0.62, 0.30)
	light.light_energy = 1.2
	light.omni_range = 7.0
	light.position = Vector3(0.0, 2.4, -1.4)
	light.shadow_enabled = false
	root.add_child(light)

	# collider for the shop body
	var body: StaticBody3D = StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(4.5, 3.4, 2.1)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, 1.7, 0.05)
	body.add_child(cs)
	root.add_child(body)

	var prompt_pos: Vector3 = root.to_global(Vector3(0.0, 0.04, -1.85))
	var prompt_flat: Vector2 = Vector2(prompt_pos.x, prompt_pos.z)
	_spots.append({
		"index": index, "kind": kind, "name": shop_name, "pos": prompt_flat,
		"node": root, "ring": ring,
	})


# ---------------------------------------------------------------------------
# Interaction and shop stock
# ---------------------------------------------------------------------------

func hint_at(pos: Vector3) -> String:
	var idx: int = nearest_shop(pos)
	if idx < 0:
		return ""
	var spot: Dictionary = _spots[idx]
	if String(spot["kind"]) == "supermarket":
		return "Y  Shop at %s" % String(spot["name"])
	return "Y  Enter %s" % String(spot["name"])


func nearest_shop(pos: Vector3) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var best: int = -1
	var best_d: float = INTERACT_RANGE
	for i in range(_spots.size()):
		var spot: Dictionary = _spots[i]
		var d: float = (spot["pos"] as Vector2).distance_to(flat)
		if d <= best_d:
			best_d = d
			best = i
	return best


func try_interact(pos: Vector3) -> int:
	return nearest_shop(pos)


func spots() -> Array[Dictionary]:
	return _spots


func shop_count() -> int:
	return _spots.size()


func supermarket_count() -> int:
	var n: int = 0
	for s: Dictionary in _spots:
		if String(s["kind"]) == "supermarket":
			n += 1
	return n


func gun_shop_count() -> int:
	var n: int = 0
	for s: Dictionary in _spots:
		if String(s["kind"]) == "gun_shop":
			n += 1
	return n


func spot_position(index: int) -> Vector2:
	if index < 0 or index >= _spots.size():
		return Vector2.ZERO
	return _spots[index]["pos"] as Vector2


func spot_name(index: int) -> String:
	if index < 0 or index >= _spots.size():
		return ""
	return String(_spots[index]["name"])


func spot_kind(index: int) -> String:
	if index < 0 or index >= _spots.size():
		return ""
	return String(_spots[index]["kind"])


func items(index: int) -> Array[Dictionary]:
	if index < 0 or index >= _spots.size():
		return []
	if String(_spots[index]["kind"]) == "supermarket":
		return [
			{"id": "zombik", "name": "Zombik energy drink", "desc": "+35 HP · 14 s energy boost", "price": 6, "repeat": true},
			{"id": "zombik4", "name": "Zombik 4-pack", "desc": "Four cans to take home", "price": 20, "repeat": true},
			{"id": "pie", "name": "Meat pie", "desc": "Hot snack · +25 HP", "price": 5, "repeat": true},
		]
	return [
		{"id": "shotgun", "name": "Pump shotgun", "desc": "8 pellets · 6-round tube", "price": 1200, "repeat": false},
		{"id": "rifle", "name": "Sporting rifle", "desc": "Automatic · 30-round mag", "price": 2500, "repeat": false},
		{"id": "pistol_ammo", "name": "Pistol ammo ×24", "desc": "Spare rounds", "price": 60, "repeat": true},
		{"id": "smg_ammo", "name": "SMG ammo ×60", "desc": "Spare rounds", "price": 120, "repeat": true},
		{"id": "shotgun_ammo", "name": "Shotgun shells ×12", "desc": "Needs a shotgun", "price": 70, "repeat": true},
		{"id": "rifle_ammo", "name": "Rifle rounds ×30", "desc": "Needs a rifle", "price": 90, "repeat": true},
	]


func item_state(index: int, item_id: String, player: Player) -> String:
	match item_id:
		"zombik", "zombik4":
			return "own %d / %d" % [player.zombiks, ZOMBIK_MAX]
		"shotgun", "rifle":
			return "owned" if player.has_weapon(item_id) else ""
		"pistol_ammo":
			return "reserve %d" % player.reserve_for("pistol")
		"smg_ammo":
			return "reserve %d" % player.reserve_for("smg")
		"shotgun_ammo":
			return "reserve %d" % player.reserve_for("shotgun") if player.has_weapon("shotgun") else "locked"
		"rifle_ammo":
			return "reserve %d" % player.reserve_for("rifle") if player.has_weapon("rifle") else "locked"
	return ""


func buy(index: int, item_id: String, player: Player) -> Dictionary:
	if player == null or index < 0 or index >= _spots.size():
		return {"ok": false, "message": "Shop closed"}
	var stock: Array[Dictionary] = items(index)
	var item: Dictionary = {}
	for it: Dictionary in stock:
		if String(it["id"]) == item_id:
			item = it
			break
	if item.is_empty():
		return {"ok": false, "message": "Not for sale"}
	var price: int = int(item["price"])
	var fail: String = ""
	match item_id:
		"zombik":
			if player.zombiks >= ZOMBIK_MAX:
				fail = "You can only carry %d Zombiks" % ZOMBIK_MAX
		"zombik4":
			if player.zombiks > ZOMBIK_MAX - 4:
				fail = "Not enough room for four more Zombiks"
		"shotgun", "rifle":
			if player.has_weapon(item_id):
				fail = "You already own the %s" % item_id
		"pistol_ammo", "smg_ammo", "shotgun_ammo", "rifle_ammo":
			var weapon_id: String = item_id.replace("_ammo", "")
			if not player.has_weapon(weapon_id):
				fail = "Buy the %s first" % weapon_id
	if fail.is_empty() and player.cash < price:
		fail = "Not enough cash ($%d needed)" % price
	if not fail.is_empty():
		Sfx.play(self, "punch", -12.0, 0.6)
		return {"ok": false, "message": fail}

	player.cash -= price
	var message: String = ""
	match item_id:
		"zombik":
			player.zombiks += 1
			message = "Bought a Zombik ($%d)" % price
		"zombik4":
			player.zombiks += 4
			message = "Bought a Zombik 4-pack ($%d)" % price
		"pie":
			player.heal(25.0)
			message = "Ate a hot meat pie (+25 HP)"
		"shotgun":
			player.give_weapon("shotgun")
			message = "Bought a pump shotgun ($%d)" % price
		"rifle":
			player.give_weapon("rifle")
			message = "Bought a sporting rifle ($%d)" % price
		"pistol_ammo":
			player.add_ammo("pistol", 24)
			message = "Bought 24 pistol rounds"
		"smg_ammo":
			player.add_ammo("smg", 60)
			message = "Bought 60 SMG rounds"
		"shotgun_ammo":
			player.add_ammo("shotgun", 12)
			message = "Bought 12 shotgun shells"
		"rifle_ammo":
			player.add_ammo("rifle", 30)
			message = "Bought 30 rifle rounds"
	Sfx.play(self, "cash", -6.0)
	return {"ok": true, "message": message}
