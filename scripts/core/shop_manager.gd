class_name ShopManager
extends Node3D
## Supermarkets (selling Zombik energy drinks and snacks) and gun shops. Each
## shop sits in a real OSM building (the baked box is replaced by a custom
## shopfront on the same footprint) and can be entered: press Y at the door to
## walk into its interior, then press Y at the counter to open the shop menu.

const INTERACT_RANGE: float = 2.9
const COUNTER_RANGE: float = 2.1
const INSIDE_DOOR_RANGE: float = 1.0
const ZOMBIK_MAX: int = 8
const HOME_ANCHOR: Vector2 = Vector2(1918.2, -484.3)

var at_shop: int = -1

var _spots: Array[Dictionary] = []
var _avoid: Array[Vector2] = []
var _last_outside_pos: Vector3 = Vector3.ZERO
var _last_outside_yaw: float = 0.0
var _last_name: String = ""


func setup(origin: Vector3, avoid_points: Array[Vector2] = []) -> void:
	if not _spots.is_empty():
		return
	_avoid = avoid_points.duplicate()
	var origin2: Vector2 = Vector2(origin.x, origin.z)
	var used_points: Array[Vector2] = _avoid.duplicate()
	# index, kind, name, anchor, min_d, max_d, min_gap
	var defs: Array[Array] = [
		["supermarket", "Garden City Market", origin2, 40.0, 220.0, 45.0],
		["supermarket", "Cruikshank Corner Store", HOME_ANCHOR, 35.0, 200.0, 45.0],
		["gun_shop", "Cruikshank Firearms", HOME_ANCHOR, 35.0, 220.0, 40.0],
		["gun_shop", "Port Gun & Ammo", origin2, 120.0, 520.0, 45.0],
	]
	for i in range(defs.size()):
		var kind: String = String(defs[i][0])
		var shop_name: String = String(defs[i][1])
		var anchor: Vector2 = defs[i][2] as Vector2
		var min_d: float = float(defs[i][3])
		var max_d: float = float(defs[i][4])
		var min_gap: float = float(defs[i][5])
		var sites: Array[Dictionary] = ShopSite.pick_sites(anchor, min_d, max_d, 1, used_points, min_gap)
		if sites.is_empty():
			# Fall back to a wider search so a shop is never missing.
			sites = ShopSite.pick_sites(anchor, min_d * 0.4, max_d * 1.7, 1, used_points, min_gap * 0.6)
		if sites.is_empty():
			continue
		var site: Dictionary = sites[0]
		used_points.append(site["door"] as Vector2)
		used_points.append(site["center"] as Vector2)
		WorldData.excluded_buildings[int(site["building"])] = true
		_create_shop(_spots.size(), kind, shop_name, site)


func _create_shop(index: int, kind: String, shop_name: String, site: Dictionary) -> void:
	var supermarket: bool = kind == "supermarket"
	var style: Dictionary = {
		"node_name": "Shop_%d_%s" % [index, kind],
		"name": shop_name,
		"marker": shop_name.to_upper() + ("  ·  Z" if supermarket else "  ·  G"),
		"marker_color": Color(0.62, 0.95, 0.50) if supermarket else Color(1.0, 0.74, 0.30),
		"wall_upper": Color(0.80, 0.77, 0.70) if supermarket else Color(0.36, 0.35, 0.35),
		"ground_wall": Color(0.88, 0.86, 0.80) if supermarket else Color(0.24, 0.24, 0.25),
		"fascia": Color(0.04, 0.30, 0.18) if supermarket else Color(0.06, 0.06, 0.07),
		"stripe": Color(0.55, 0.82, 0.20) if supermarket else Color(0.95, 0.52, 0.12),
		"glass": Color(0.08, 0.16, 0.18) if supermarket else Color(0.05, 0.08, 0.10),
		"door": Color(0.10, 0.12, 0.14) if supermarket else Color(0.10, 0.10, 0.11),
		"ring_color": Color(0.22, 0.75, 0.42, 0.6) if supermarket else Color(1.0, 0.55, 0.16, 0.6),
		"sign_color": Color(0.97, 0.98, 0.92) if supermarket else Color(1.0, 0.86, 0.62),
		"goods": Color(0.95, 0.72, 0.16) if supermarket else Color(1.0, 0.55, 0.16),
		"palette": 0 if supermarket else 3,
	}
	var built: Dictionary = ShopSite.build_shopfront(site, style)
	var root: Node3D = built["root"] as Node3D
	add_child(root)

	var interior: ShopInterior = ShopInterior.new()
	add_child(interior)
	var accent: Color = Color(0.30, 0.72, 0.28) if supermarket else Color(0.95, 0.52, 0.12)
	interior.build(index, kind, shop_name, accent, "Zombik · Hot pies · Drinks" if supermarket else "Firearms · Ammunition")
	interior.visible = false

	var door_pos: Vector3 = built["door_pos"] as Vector3
	_spots.append({
		"index": index,
		"kind": kind,
		"name": shop_name,
		"pos": Vector2(door_pos.x, door_pos.z),
		"building": int(site["building"]),
		"center": site["center"] as Vector2,
		"node": root,
		"ring": built["ring"] as MeshInstance3D,
		"billboard": built["billboard"] as Label3D,
		"interior": interior,
		"door_pos": door_pos,
		"outside_pos": built["outside_pos"] as Vector3,
		"outside_yaw": float(built["outside_yaw"]),
		"inside_spawn": interior.spawn_pos,
		"counter_pos": interior.counter_point,
		"door_inside": interior.door_point,
		"stream": built["stream"] as Node3D,
	})


# ---------------------------------------------------------------------------
# Entering, leaving and interaction hints
# ---------------------------------------------------------------------------

func at_shop_index() -> int:
	return at_shop


func _enter_shop(index: int) -> void:
	if index < 0 or index >= _spots.size():
		return
	at_shop = index
	var interior: ShopInterior = _spots[index]["interior"] as ShopInterior
	interior.visible = true


func _leave_shop() -> void:
	if at_shop >= 0 and at_shop < _spots.size():
		var spot: Dictionary = _spots[at_shop]
		_last_outside_pos = spot["outside_pos"] as Vector3
		_last_outside_yaw = float(spot["outside_yaw"])
		_last_name = String(spot["name"])
		var interior: ShopInterior = spot["interior"] as ShopInterior
		interior.visible = false
	at_shop = -1


func last_outside_pos() -> Vector3:
	return _last_outside_pos


func last_outside_yaw() -> float:
	return _last_outside_yaw


func last_name() -> String:
	return _last_name


## Leave without moving Liam (used on respawn / getting into the car).
func force_leave() -> void:
	_leave_shop()


func interior_spawn_pos() -> Vector3:
	if at_shop < 0 or at_shop >= _spots.size():
		return Vector3.ZERO
	return _spots[at_shop]["inside_spawn"] as Vector3


func interior_yaw() -> float:
	return PI


func active_outside_pos() -> Vector3:
	if at_shop < 0 or at_shop >= _spots.size():
		return Vector3.ZERO
	return _spots[at_shop]["outside_pos"] as Vector3


func active_outside_yaw() -> float:
	if at_shop < 0 or at_shop >= _spots.size():
		return 0.0
	return float(_spots[at_shop]["outside_yaw"])


func active_door_pos() -> Vector2:
	if at_shop < 0 or at_shop >= _spots.size():
		return Vector2.ZERO
	return _spots[at_shop]["pos"] as Vector2


func active_name() -> String:
	if at_shop < 0 or at_shop >= _spots.size():
		return ""
	return String(_spots[at_shop]["name"])


func stream_anchor() -> Node3D:
	if at_shop < 0 or at_shop >= _spots.size():
		return null
	return _spots[at_shop]["stream"] as Node3D


func hint_at(pos: Vector3) -> String:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_shop >= 0 and at_shop < _spots.size():
		var spot: Dictionary = _spots[at_shop]
		if flat.distance_to(_flat(spot["counter_pos"] as Vector3)) < COUNTER_RANGE:
			return "Y  Buy at %s" % String(spot["name"])
		if flat.distance_to(_flat(spot["door_inside"] as Vector3)) < INSIDE_DOOR_RANGE:
			return "Y  Leave %s" % String(spot["name"])
		return ""
	var idx: int = nearest_shop(pos)
	if idx >= 0:
		return "Y  Enter %s" % String(_spots[idx]["name"])
	return ""


## 0 = nothing, 1 = Liam walked in or out (caller moves him), 2 = open the shop
## menu for the active shop.
func try_interact(pos: Vector3) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_shop >= 0 and at_shop < _spots.size():
		var spot: Dictionary = _spots[at_shop]
		if flat.distance_to(_flat(spot["counter_pos"] as Vector3)) < COUNTER_RANGE:
			return 2
		if flat.distance_to(_flat(spot["door_inside"] as Vector3)) < INSIDE_DOOR_RANGE:
			_leave_shop()
			return 1
		return 0
	var idx: int = nearest_shop(pos)
	if idx >= 0:
		_enter_shop(idx)
		return 1
	return 0


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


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

	player.change_cash(-price, "shop")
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
