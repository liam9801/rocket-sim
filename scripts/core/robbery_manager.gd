class_name RobberyManager
extends Node3D
## Small shops near the start that Liam can walk into and rob. Each one is a
## real OSM building refitted as a shopfront (Corner store, Bottle shop, Fish
## and chips, Servo) with a walk-in interior, a cashier behind the counter and
## a cash register that opens.
##
## Two ways to rob a shop:
##  - Hold-up: inside the shop, aim a gun at the cashier for about 1.1 s. The
##    cashier panics, raises their hands and hands over the cash.
##  - Shoot the cashier: the cashier goes down and the register unlocks. Press
##    Y in front of the register to open it and take the cash.
## Either way the spot is marked robbed, emits `robbed` once, and the till
## refills after REFILL_SECONDS so the shop can be robbed again later.

signal robbed(amount: int, spot_name: String, pos: Vector3)
signal notice(text: String)

const COUNT: int = 4
const INTERACT_RANGE: float = 2.9
const COUNTER_RANGE: float = 2.1
const REGISTER_RANGE: float = 2.4
const INSIDE_DOOR_RANGE: float = 1.0
const HOLDUP_TIME: float = 1.1
const HOLDUP_RANGE: float = 7.5
const HOLDUP_ANGLE: float = 0.30
## Seconds until an emptied till refills (and the cashier is back).
const REFILL_SECONDS: float = 600.0
const CASHIER_HIT_RADIUS: float = 0.38
const CASHIER_FEET_Y: float = 0.20
const CASHIER_HEAD_Y: float = 1.80
const PANIC_AFTER_TIME: float = 3.0
const SPOT_NAMES: Array[String] = ["Corner store", "Bottle shop", "Fish and chips", "Servo"]
const SPOT_AMOUNTS: Array[int] = [450, 650, 800, 1000]
const FASCIA: Array[Color] = [
	Color(0.08, 0.26, 0.36), Color(0.30, 0.06, 0.10),
	Color(0.06, 0.22, 0.34), Color(0.72, 0.12, 0.10),
]
const STRIPE: Array[Color] = [
	Color(0.95, 0.80, 0.20), Color(0.85, 0.22, 0.12),
	Color(0.95, 0.95, 0.92), Color(0.96, 0.78, 0.16),
]
const WALLS: Array[Color] = [
	Color(0.76, 0.72, 0.64), Color(0.68, 0.64, 0.56),
	Color(0.78, 0.76, 0.70), Color(0.84, 0.84, 0.82),
]
const CASHIER_JACKETS: Array[Color] = [
	Color(0.14, 0.40, 0.30), Color(0.40, 0.11, 0.15),
	Color(0.13, 0.30, 0.46), Color(0.74, 0.20, 0.12),
]
const CASHIER_PANTS: Array[Color] = [
	Color(0.16, 0.17, 0.20), Color(0.14, 0.14, 0.16),
	Color(0.15, 0.16, 0.19), Color(0.15, 0.16, 0.19),
]
const CASHIER_SKINS: Array[Color] = [
	Color(0.86, 0.67, 0.52), Color(0.72, 0.54, 0.40),
	Color(0.88, 0.70, 0.56), Color(0.78, 0.59, 0.44),
]
const CASHIER_HAIRS: Array[Color] = [
	Color(0.16, 0.10, 0.07), Color(0.42, 0.26, 0.12),
	Color(0.06, 0.05, 0.05), Color(0.58, 0.50, 0.38),
]
const CASHIER_STYLES: Array[int] = [3, 0, 3, 3]

var at_spot: int = -1
## Set by game.gd so the hold-up check can see where Liam aims.
var player: Player
var _spots: Array[Dictionary] = []
var _last_outside_pos: Vector3 = Vector3.ZERO
var _last_outside_yaw: float = 0.0
var _last_name: String = ""


func setup(origin: Vector3) -> void:
	if not _spots.is_empty():
		return
	var origin2: Vector2 = Vector2(origin.x, origin.z)
	var sites: Array[Dictionary] = []
	var passes: Array[Array] = [[45.0, 360.0, 58.0], [30.0, 560.0, 38.0]]
	for pass_def: Array in passes:
		if sites.size() >= COUNT:
			break
		var used: Array[Vector2] = []
		for s: Dictionary in sites:
			used.append(s["door"] as Vector2)
			used.append(s["center"] as Vector2)
		var more: Array[Dictionary] = ShopSite.pick_sites(origin2, float(pass_def[0]), float(pass_def[1]), COUNT - sites.size(), used, float(pass_def[2]))
		sites.append_array(more)
	for i in range(mini(sites.size(), COUNT)):
		var site: Dictionary = sites[i]
		WorldData.excluded_buildings[int(site["building"])] = true
		_create_spot(_spots.size(), site)


func _create_spot(index: int, site: Dictionary) -> void:
	var amount: int = SPOT_AMOUNTS[index % SPOT_AMOUNTS.size()]
	var spot_name: String = SPOT_NAMES[index % SPOT_NAMES.size()]
	var fascia: Color = FASCIA[index % FASCIA.size()]
	var stripe: Color = STRIPE[index % STRIPE.size()]
	var wall: Color = WALLS[index % WALLS.size()]
	var style: Dictionary = {
		"node_name": "RobberySpot_%d" % index,
		"name": spot_name,
		"marker": "ROB  $%d" % amount,
		"marker_color": Color(1.0, 0.86, 0.22),
		"wall_upper": wall.darkened(0.12),
		"ground_wall": wall,
		"fascia": fascia,
		"stripe": stripe,
		"glass": Color(0.07, 0.12, 0.16),
		"door": Color(0.12, 0.14, 0.16),
		"ring_color": Color(1.0, 0.82, 0.18, 0.6),
		"sign_color": Color(0.98, 0.96, 0.88),
		"goods": stripe,
		"palette": index * 2,
	}
	var built: Dictionary = ShopSite.build_shopfront(site, style)
	var root: Node3D = built["root"] as Node3D
	add_child(root)

	var interior: ShopInterior = ShopInterior.new()
	add_child(interior)
	interior.build(4 + index, "robbery", spot_name, stripe, "ROB  $%d  ·  COUNTER" % amount)
	interior.visible = false

	# Cashier behind the counter, facing the customer side. The cashier is a
	# child of the interior, so closed shops hide and skip it at no cost.
	var cashier: PedMesh = PedMesh.new()
	cashier.name = "Cashier"
	interior.add_child(cashier)
	cashier.position = interior.to_local(interior.cashier_stand)
	var look_index: int = index % CASHIER_JACKETS.size()
	cashier.setup(
		CASHIER_JACKETS[look_index], CASHIER_PANTS[look_index],
		CASHIER_SKINS[look_index], CASHIER_HAIRS[look_index], false, CASHIER_STYLES[look_index]
	)
	var base_yaw: float = _yaw_to(interior.cashier_stand, interior.counter_point)
	cashier.rotation.y = base_yaw

	var door_pos: Vector3 = built["door_pos"] as Vector3
	_spots.append({
		"name": spot_name,
		"amount": amount,
		"pos": Vector2(door_pos.x, door_pos.z),
		"building": int(site["building"]),
		"center": site["center"] as Vector2,
		"node": root,
		"label": built["billboard"] as Label3D,
		"sign": built["sign"] as Label3D,
		"ring": built["ring"] as MeshInstance3D,
		"interior": interior,
		"door_pos": door_pos,
		"outside_pos": built["outside_pos"] as Vector3,
		"outside_yaw": float(built["outside_yaw"]),
		"inside_spawn": interior.spawn_pos,
		"counter_pos": interior.counter_point,
		"door_inside": interior.door_point,
		"stream": built["stream"] as Node3D,
		"cashier": cashier,
		"cashier_stand": interior.cashier_stand,
		"cashier_yaw": base_yaw,
		"register": interior.register_root,
		"register_pos": interior.register_pos,
		"robbed": false,
		"robbed_at": 0.0,
		"register_open": false,
		"cashier_alive": true,
		"cashier_panic": false,
		"panic_timer": 0.0,
		"hold_up": 0.0,
	})


# ---------------------------------------------------------------------------
# Entering, leaving, hinting and robbing
# ---------------------------------------------------------------------------

func at_spot_index() -> int:
	return at_spot


func _enter_spot(index: int) -> void:
	if index < 0 or index >= _spots.size():
		return
	at_spot = index
	var spot: Dictionary = _spots[index]
	spot["hold_up"] = 0.0
	if bool(spot["cashier_alive"]) and not bool(spot["robbed"]):
		spot["cashier_panic"] = false
		spot["panic_timer"] = 0.0
	var interior: ShopInterior = spot["interior"] as ShopInterior
	interior.visible = true


func _leave_spot() -> void:
	if at_spot >= 0 and at_spot < _spots.size():
		var spot: Dictionary = _spots[at_spot]
		_last_outside_pos = spot["outside_pos"] as Vector3
		_last_outside_yaw = float(spot["outside_yaw"])
		_last_name = String(spot["name"])
		spot["hold_up"] = 0.0
		if bool(spot["cashier_alive"]) and not bool(spot["robbed"]):
			spot["cashier_panic"] = false
			spot["panic_timer"] = 0.0
		var interior: ShopInterior = spot["interior"] as ShopInterior
		interior.visible = false
	at_spot = -1


func last_outside_pos() -> Vector3:
	return _last_outside_pos


func last_outside_yaw() -> float:
	return _last_outside_yaw


func last_name() -> String:
	return _last_name


func force_leave() -> void:
	_leave_spot()


func interior_spawn_pos() -> Vector3:
	if at_spot < 0 or at_spot >= _spots.size():
		return Vector3.ZERO
	return _spots[at_spot]["inside_spawn"] as Vector3


func interior_yaw() -> float:
	return PI


func active_outside_pos() -> Vector3:
	if at_spot < 0 or at_spot >= _spots.size():
		return Vector3.ZERO
	return _spots[at_spot]["outside_pos"] as Vector3


func active_outside_yaw() -> float:
	if at_spot < 0 or at_spot >= _spots.size():
		return 0.0
	return float(_spots[at_spot]["outside_yaw"])


func active_door_pos() -> Vector2:
	if at_spot < 0 or at_spot >= _spots.size():
		return Vector2.ZERO
	return _spots[at_spot]["pos"] as Vector2


func active_name() -> String:
	if at_spot < 0 or at_spot >= _spots.size():
		return ""
	return String(_spots[at_spot]["name"])


func stream_anchor() -> Node3D:
	if at_spot < 0 or at_spot >= _spots.size():
		return null
	return _spots[at_spot]["stream"] as Node3D


func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)


func _yaw_to(from: Vector3, to: Vector3) -> float:
	return atan2(-(to.x - from.x), -(to.z - from.z))


func _player_armed() -> bool:
	if player == null or not is_instance_valid(player):
		return false
	if not player.active_on_foot or player.dying:
		return false
	return player.active_weapon() != null and player.equipped_id != "unarmed"


func _near_counter(spot: Dictionary, flat: Vector2) -> bool:
	if flat.distance_to(_flat(spot["counter_pos"] as Vector3)) < COUNTER_RANGE:
		return true
	return flat.distance_to(_flat(spot["register_pos"] as Vector3)) < REGISTER_RANGE


func _near_register(spot: Dictionary, flat: Vector2) -> bool:
	if flat.distance_to(_flat(spot["register_pos"] as Vector3)) < REGISTER_RANGE:
		return true
	return flat.distance_to(_flat(spot["counter_pos"] as Vector3)) < COUNTER_RANGE


func hint_at(pos: Vector3) -> String:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_spot >= 0 and at_spot < _spots.size():
		var spot: Dictionary = _spots[at_spot]
		if flat.distance_to(_flat(spot["door_inside"] as Vector3)) < INSIDE_DOOR_RANGE:
			return "Y  Leave %s" % String(spot["name"])
		var near_counter: bool = _near_counter(spot, flat)
		if bool(spot["robbed"]):
			return "The till is empty" if near_counter else ""
		if bool(spot["register_open"]):
			if near_counter:
				return "Y  Open the register  ($%d)" % int(spot["amount"])
			return "The register is waiting at the counter"
		if near_counter:
			if _player_armed():
				if float(spot["hold_up"]) > 0.0:
					return "Holding up the cashier... keep aiming"
				return "Aim your gun at the cashier to hold up the till"
			return "Cashier: \"Buy something or leave!\""
		return ""
	var idx: int = _nearest_spot(pos, false)
	if idx >= 0:
		return "Y  Enter %s" % String(_spots[idx]["name"])
	return ""


## Return codes:
##  0 = nothing happened
##  1 = Liam walked in or out (the caller moves him; `at_spot` changed)
##  2 = the register was opened and the cash taken (the `robbed` signal has
##      already been sent)
func try_interact(pos: Vector3) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_spot >= 0 and at_spot < _spots.size():
		var spot: Dictionary = _spots[at_spot]
		if flat.distance_to(_flat(spot["door_inside"] as Vector3)) < INSIDE_DOOR_RANGE:
			_leave_spot()
			return 1
		if bool(spot["robbed"]):
			return 0
		# The cashier is alive: Y does not rob the till any more. Liam must aim
		# a gun at the cashier (hold-up) or shoot them first.
		if bool(spot["register_open"]) and _near_register(spot, flat):
			_open_register(spot)
			return 2
		return 0
	var idx: int = _nearest_spot(pos, false)
	if idx >= 0:
		_enter_spot(idx)
		return 1
	return 0


# ---------------------------------------------------------------------------
# Cashier and register behaviour
# ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_refill_tills()
	if at_spot < 0 or at_spot >= _spots.size():
		return
	var spot: Dictionary = _spots[at_spot]
	var interior: ShopInterior = spot["interior"] as ShopInterior
	if interior == null or not interior.visible:
		return
	var cashier: PedMesh = spot["cashier"] as PedMesh
	if cashier == null or not is_instance_valid(cashier):
		return
	if not bool(spot["cashier_alive"]):
		cashier.animate(delta, 0.0, false, 0.0, true, false)
		return
	_face_cashier(spot, cashier, delta)
	if bool(spot["robbed"]):
		# After a hold-up the cashier keeps their hands up for a moment.
		var timer: float = maxf(0.0, float(spot["panic_timer"]) - delta)
		spot["panic_timer"] = timer
		var panic_after: bool = timer > 0.0 and bool(spot["cashier_panic"])
		cashier.animate(delta, 0.0, false, 0.0, false, panic_after)
		return
	if _is_holding_up(spot):
		var progress: float = float(spot["hold_up"]) + delta
		spot["hold_up"] = progress
		spot["cashier_panic"] = true
		if progress >= HOLDUP_TIME:
			_hand_over(spot)
	else:
		var p: float = float(spot["hold_up"])
		if p > 0.0:
			p = maxf(0.0, p - delta * 2.5)
			spot["hold_up"] = p
		if p <= 0.0:
			spot["cashier_panic"] = false
	cashier.animate(delta, 0.0, false, 0.0, false, bool(spot["cashier_panic"]))


func _face_cashier(spot: Dictionary, cashier: PedMesh, delta: float) -> void:
	var base_yaw: float = float(spot["cashier_yaw"])
	var target_yaw: float = base_yaw
	if player != null and is_instance_valid(player) and player.active_on_foot:
		var cpos: Vector3 = cashier.global_position
		var ppos: Vector3 = player.global_position
		var dx: float = ppos.x - cpos.x
		var dz: float = ppos.z - cpos.z
		if dx * dx + dz * dz > 0.04:
			var want: float = atan2(-dx, -dz)
			var diff: float = wrapf(want - base_yaw, -PI, PI)
			target_yaw = base_yaw + clampf(diff, -0.75, 0.75)
	cashier.rotation.y = lerp_angle(cashier.rotation.y, target_yaw, clampf(5.0 * delta, 0.0, 1.0))


## True when Liam is inside, has a gun, aims it at the cashier and has a clear
## line to the cashier's chest.
func _is_holding_up(spot: Dictionary) -> bool:
	if not _player_armed():
		return false
	if player.reloading or player.wheel_open:
		return false
	if not (player.aiming or player.touch_aim):
		return false
	var cashier: PedMesh = spot["cashier"] as PedMesh
	if cashier == null or not is_instance_valid(cashier):
		return false
	var ppos: Vector3 = player.global_position
	var cpos: Vector3 = cashier.global_position
	var dx: float = cpos.x - ppos.x
	var dz: float = cpos.z - ppos.z
	var dist: float = sqrt(dx * dx + dz * dz)
	if dist > HOLDUP_RANGE or dist < 0.2:
		return false
	var look_dir: Vector3 = Vector3(-sin(player.look_yaw), 0.0, -cos(player.look_yaw))
	if look_dir.x * (dx / dist) + look_dir.z * (dz / dist) < cos(HOLDUP_ANGLE):
		return false
	return _clear_line(Vector3(ppos.x, ppos.y + 1.40, ppos.z), Vector3(cpos.x, cpos.y + 1.25, cpos.z))


func _clear_line(from: Vector3, to: Vector3) -> bool:
	if not is_inside_tree():
		return true
	var world: World3D = get_world_3d()
	if world == null:
		return true
	var space: PhysicsDirectSpaceState3D = world.direct_space_state
	if space == null:
		return true
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if player != null and is_instance_valid(player):
		var exclude: Array[RID] = [player.get_rid()]
		query.exclude = exclude
	var hit: Dictionary = space.intersect_ray(query)
	if hit.is_empty():
		return true
	var hp: Vector3 = hit["position"] as Vector3
	return Vector2(hp.x - to.x, hp.z - to.z).length() < 0.6


func _hand_over(spot: Dictionary) -> void:
	spot["hold_up"] = 0.0
	spot["cashier_panic"] = true
	spot["panic_timer"] = PANIC_AFTER_TIME
	notice.emit("The cashier hands over the cash")
	_rob(spot)


## Called by game.gd (Player.shot_fired signal) once per pellet. Returns true
## when the shot hit the active shop's cashier.
func shot_at(from_pos: Vector3, dir: Vector3, max_dist: float, damage: float) -> bool:
	if damage <= 0.0 or max_dist <= 0.0:
		return false
	if at_spot < 0 or at_spot >= _spots.size():
		return false
	var spot: Dictionary = _spots[at_spot]
	if bool(spot["robbed"]) or not bool(spot["cashier_alive"]):
		return false
	var cashier: PedMesh = spot["cashier"] as PedMesh
	if cashier == null or not is_instance_valid(cashier):
		return false
	var dir_len: float = dir.length()
	if dir_len < 0.0001:
		return false
	var dir_n: Vector3 = dir / dir_len
	var base: Vector3 = cashier.global_position
	if base.distance_to(from_pos) > max_dist + CASHIER_HEAD_Y + 0.5:
		return false
	var feet: Vector3 = base + Vector3(0.0, CASHIER_FEET_Y, 0.0)
	var head: Vector3 = base + Vector3(0.0, CASHIER_HEAD_Y, 0.0)
	var far_point: Vector3 = from_pos + dir_n * max_dist
	if _segment_distance(from_pos, far_point, feet, head) > CASHIER_HIT_RADIUS:
		return false
	_cashier_shot(spot)
	return true


func _cashier_shot(spot: Dictionary) -> void:
	spot["cashier_alive"] = false
	spot["register_open"] = true
	spot["cashier_panic"] = false
	spot["panic_timer"] = 0.0
	spot["hold_up"] = 0.0
	var cashier: PedMesh = spot["cashier"] as PedMesh
	if cashier != null and is_instance_valid(cashier):
		cashier.knock_down()
		cashier.animate(0.016, 0.0, false, 0.0, true, false)
	var interior: ShopInterior = spot["interior"] as ShopInterior
	if interior != null:
		interior.set_title("Register unlocked")
	notice.emit("Cashier down! Open the register to take the cash")


func _open_register(spot: Dictionary) -> void:
	var interior: ShopInterior = spot["interior"] as ShopInterior
	if interior != null:
		interior.set_register_state("open")
	notice.emit("Register opened")
	_rob(spot)


## Shortest distance between segment p1-q1 (the bullet path) and segment p2-q2
## (the cashier's body line).
static func _segment_distance(p1: Vector3, q1: Vector3, p2: Vector3, q2: Vector3) -> float:
	var d1: Vector3 = q1 - p1
	var d2: Vector3 = q2 - p2
	var r: Vector3 = p1 - p2
	var a: float = d1.dot(d1)
	var e: float = d2.dot(d2)
	var f: float = d2.dot(r)
	var s: float = 0.0
	var t: float = 0.0
	if a <= 0.000001 and e <= 0.000001:
		return r.length()
	if a <= 0.000001:
		s = 0.0
		t = clampf(f / e, 0.0, 1.0)
	else:
		var c: float = d1.dot(r)
		if e <= 0.000001:
			t = 0.0
			s = clampf(-c / a, 0.0, 1.0)
		else:
			var b: float = d1.dot(d2)
			var denom: float = a * e - b * b
			if denom != 0.0:
				s = clampf((b * f - c * e) / denom, 0.0, 1.0)
			else:
				s = 0.0
			t = (b * s + f) / e
			if t < 0.0:
				t = 0.0
				s = clampf(-c / a, 0.0, 1.0)
			elif t > 1.0:
				t = 1.0
				s = clampf((b - c) / a, 0.0, 1.0)
	var c1: Vector3 = p1 + d1 * s
	var c2: Vector3 = p2 + d2 * t
	return c1.distance_to(c2)


## 0..1 progress of the current hold-up (1 = cash handed over). For tests/UI.
func hold_up_progress() -> float:
	if at_spot < 0 or at_spot >= _spots.size():
		return 0.0
	return clampf(float(_spots[at_spot]["hold_up"]) / HOLDUP_TIME, 0.0, 1.0)


## "alive", "panic", "down", "robbed" or "" when no shop is active.
func cashier_state() -> String:
	if at_spot < 0 or at_spot >= _spots.size():
		return ""
	var spot: Dictionary = _spots[at_spot]
	if not bool(spot["cashier_alive"]):
		return "down"
	if bool(spot["robbed"]):
		return "robbed"
	if bool(spot["cashier_panic"]):
		return "panic"
	return "alive"


## "closed", "open" or "empty" for the active shop's register.
func register_state() -> String:
	if at_spot < 0 or at_spot >= _spots.size():
		return "closed"
	var interior: ShopInterior = _spots[at_spot]["interior"] as ShopInterior
	return interior.get_register_state() if interior != null else "closed"


func active_cashier_pos() -> Vector3:
	if at_spot < 0 or at_spot >= _spots.size():
		return Vector3.ZERO
	var cashier: PedMesh = _spots[at_spot]["cashier"] as PedMesh
	if cashier != null and is_instance_valid(cashier):
		return cashier.global_position
	return Vector3.ZERO


func active_register_pos() -> Vector3:
	if at_spot < 0 or at_spot >= _spots.size():
		return Vector3.ZERO
	return _spots[at_spot]["register_pos"] as Vector3


## Tills refill over time: a robbed spot becomes robbable again after
## REFILL_SECONDS, with the cashier back behind the counter.
func _refill_tills() -> void:
	var now: float = Time.get_ticks_msec() / 1000.0
	for spot_v: Variant in _spots:
		var spot: Dictionary = spot_v
		if not bool(spot["robbed"]):
			continue
		if now - float(spot.get("robbed_at", 0.0)) < REFILL_SECONDS:
			continue
		spot["robbed"] = false
		spot["register_open"] = false
		spot["cashier_alive"] = true
		spot["cashier_panic"] = false
		spot["panic_timer"] = 0.0
		spot["hold_up"] = 0.0
		var label: Label3D = spot["label"] as Label3D
		if is_instance_valid(label):
			label.text = "ROB  $%d" % int(spot["amount"])
			label.modulate = Color(1.0, 1.0, 1.0)
		var sign: Label3D = spot["sign"] as Label3D
		if is_instance_valid(sign):
			sign.modulate = Color(1.0, 1.0, 1.0)
		var ring: MeshInstance3D = spot["ring"] as MeshInstance3D
		if is_instance_valid(ring):
			ring.visible = true
		var interior: ShopInterior = spot["interior"] as ShopInterior
		if interior != null:
			interior.set_title(String(spot["name"]))
			interior.set_register_state("closed")


func _rob(spot: Dictionary) -> void:
	if bool(spot["robbed"]):
		return
	spot["robbed"] = true
	spot["robbed_at"] = Time.get_ticks_msec() / 1000.0
	spot["register_open"] = false
	spot["hold_up"] = 0.0
	var label: Label3D = spot["label"] as Label3D
	if is_instance_valid(label):
		label.text = "ROBBED"
		label.modulate = Color(0.58, 0.58, 0.60)
	var sign: Label3D = spot["sign"] as Label3D
	if is_instance_valid(sign):
		sign.modulate = Color(0.45, 0.45, 0.47)
	var ring: MeshInstance3D = spot["ring"] as MeshInstance3D
	if is_instance_valid(ring):
		ring.visible = false
	var interior: ShopInterior = spot["interior"] as ShopInterior
	if interior != null:
		interior.set_title("Robbed · till empty")
		interior.set_register_state("empty")
	Sfx.play(self, "cash", -7.0, randf_range(0.95, 1.05))
	var p2: Vector2 = spot["pos"] as Vector2
	var pos3: Vector3 = Vector3(p2.x, WorldData.driving_surface_height(p2), p2.y)
	robbed.emit(int(spot["amount"]), String(spot["name"]), pos3)


func _nearest_spot(pos: Vector3, unrobbed_only: bool) -> int:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var best: int = -1
	var best_d: float = INTERACT_RANGE
	for i in range(_spots.size()):
		var spot: Dictionary = _spots[i]
		if unrobbed_only and bool(spot["robbed"]):
			continue
		var d: float = (spot["pos"] as Vector2).distance_to(flat)
		if d <= best_d:
			best_d = d
			best = i
	return best


func spots() -> Array[Dictionary]:
	return _spots


func spot_count() -> int:
	return _spots.size()


func remaining_count() -> int:
	var count: int = 0
	for spot: Dictionary in _spots:
		if not bool(spot["robbed"]):
			count += 1
	return count


func all_spots_clear_of_road_centre() -> bool:
	if _spots.is_empty():
		return false
	for spot: Dictionary in _spots:
		var p2: Vector2 = spot["pos"] as Vector2
		var hit: Dictionary = WorldData.nearest_road(p2, 40.0)
		if hit.is_empty():
			return false
		var road: RoadData = hit["road"] as RoadData
		if p2.distance_to(road.point_at_offset(float(hit["offset"]))) <= road.width * 0.5 + 0.5:
			return false
	return true
