class_name MissionManager
extends Node3D
## Story missions.
##
## "First Day":
## 1. Meet Finn and Oscar outside Guzman y Gomez (GYG) on Bay Street.
## 2. Hold up (or shoot) a cashier at a robbery shop and take the register cash.
## 3. Lose the police and bring the cash back to Finn and Oscar at GYG.
##
## "Meet Ishaan" (starts as soon as First Day passes):
## 4. Drive to Station Pier and talk to Ishaan.
##
## The GYG restaurant is a custom shopfront at its real address, 49 Bay Street
## (OSM node for Guzman y Gomez). Finn, Oscar and Ishaan are named
## PedestrianManager actors. GPS routing to the current objective is drawn by
## Minimap / MapScreen through MapScreen.set_objective().

signal objective_changed
signal dialogue_requested(speaker: String, text: String)
signal dialogue_ended
signal reward(amount: int)
signal notice(text: String)

const STEP_NONE: int = 0
const STEP_MEET: int = 1
const STEP_ROB: int = 2
const STEP_RETURN: int = 3
const STEP_ISHAAN_MEET: int = 5
const STEP_ISHAAN_DONE: int = 6
## Extended jobs after Meet Ishaan: a timed courier run, then a bigger
## score (rob, lose the cops, hand over the cut at GYG).
const STEP_PARCEL_PICKUP: int = 7
const STEP_PARCEL_DELIVER: int = 8
const STEP_BIG_ROB: int = 9
const STEP_BIG_RETURN: int = 10
const STEP_ALL_DONE: int = 11
## Repeatable endgame job alternating with Courier: deliver any car to Ishaan.
const STEP_WHEELMAN: int = 12
const WHEELMAN_REWARD: int = 900
const WHEELMAN_ARRIVE_RANGE: float = 18.0
const PARCEL_REWARD: int = 400
const BIG_REWARD: int = 1200
const PARCEL_TIME: float = 240.0
const PARCEL_ARRIVE_RANGE: float = 18.0

const REWARD_CASH: int = 600
const ISHAAN_REWARD: int = 350
const INTERACT_RANGE: float = 3.6
const ISHAAN_INTERACT_RANGE: float = 3.6
const ISHAAN_NAME: String = "Ishaan"
const ISHAAN_LABEL: String = "Ishaan · Station Pier"
## Real position of the Station Pier gatehouse, metres (OSM point of interest).
const STATION_PIER_GATE: Vector2 = Vector2(506.6, 125.6)
## Furthest Ishaan may stand from the gatehouse (the pier approach road).
const STATION_PIER_RANGE: float = 140.0
const GYG_MEET_FORWARD: float = 0.35
const GYG_MARKER_TEXT: String = "GYG · MEXICAN"
const GYG_FASCIA: Color = Color(0.06, 0.06, 0.07)
const GYG_YELLOW: Color = Color(0.98, 0.82, 0.16)
const GYG_RED: Color = Color(0.84, 0.20, 0.14)
## Real position of Guzman y Gomez, 49 Bay Street, Port Melbourne (metres).
const GYG_NODE: Vector2 = Vector2(1158.9, 20.2)
## Shopfront size: 16 m frontage, 10.5 m deep, two storeys.
const GYG_WIDTH: float = 16.0
const GYG_DEPTH: float = 10.5
const GYG_HEIGHT: float = 8.6
## Footpath meeting spot if the site cannot be measured (should not happen).
const GYG_FALLBACK: Vector2 = Vector2(1163.3, 32.1)

var step: int = STEP_NONE
## True once "First Day" has been handed in.
var completed: bool = false
## True once "Meet Ishaan" has been completed.
var completed_ishaan: bool = false
var completed_parcel: bool = false
var completed_big: bool = false
var completed_wheelman: bool = false
var _jobs_done: int = 0
var talking: bool = false
## Where Ishaan stands near Station Pier (flat XZ).
var ishaan_pos: Vector2 = Vector2.ZERO
var player: Player
var people: PedestrianManager
var robberies: RobberyManager

var _gyg_pos: Vector2 = Vector2.ZERO
var _gyg_meet: Vector3 = Vector3.ZERO
var _gyg_out: Vector2 = Vector2(0.0, 1.0)
var _gyg_root: Node3D
var _gyg_site: Dictionary = {}
var _actors_ok: bool = false
var _ishaan_spot: Vector3 = Vector3.ZERO
var _ishaan_yaw: float = 0.0
var _ishaan_ok: bool = false

var _rob_spot: int = -1
var _rob_target: Vector2 = Vector2.ZERO
var _rob_name: String = ""
var _rob_amount: int = 0
var _parcel_timer: float = 0.0
var _haul: int = 0
var _wanted: int = 0
var _on_foot: bool = false

var _dialogue_kind: String = ""
var _talk_anchor: Vector3 = Vector3.ZERO
var _lines: Array[Dictionary] = []
var _line_index: int = 0


## Restore mission progress from a save file (Game._load_game). Mid-robbery
## steps restart at the meet point; positional steps persist directly.
func apply_saved_state(saved_step: int, saved_completed: bool, saved_ishaan: bool, saved_parcel: bool = false, saved_big: bool = false) -> void:
	completed = saved_completed
	completed_ishaan = saved_ishaan
	completed_parcel = saved_parcel
	completed_big = saved_big
	match saved_step:
		STEP_ROB, STEP_RETURN:
			step = STEP_MEET
		STEP_MEET, STEP_ISHAAN_MEET, STEP_ISHAAN_DONE, STEP_NONE:
			step = saved_step
		STEP_PARCEL_PICKUP:
			step = saved_step
		STEP_PARCEL_DELIVER:
			step = STEP_PARCEL_PICKUP
		STEP_BIG_ROB:
			step = STEP_BIG_ROB
			_choose_rob_target()
			step = STEP_BIG_ROB
		STEP_BIG_RETURN:
			_haul = 0
			step = STEP_BIG_RETURN
		STEP_ALL_DONE:
			step = STEP_ALL_DONE
		STEP_WHEELMAN:
			step = STEP_ALL_DONE if completed_big else STEP_ISHAAN_DONE
		_:
			step = STEP_ISHAAN_DONE if completed_ishaan else STEP_MEET
	objective_changed.emit()


func setup(_used_points: Array[Vector2] = []) -> void:
	if step != STEP_NONE:
		return
	# The used shop and robbery doors are not needed here: the restaurant has its
	# own fixed site at 49 Bay Street, clear of every shop and robbery.
	_build_gyg(_gyg_site_bay_street())
	_spawn_cast()
	_place_ishaan()
	step = STEP_MEET
	objective_changed.emit()


## Build the GYG site on Bay Street at its real address. The baked map has no
## building on this corner block, so the restaurant gets its own freestanding
## shopfront: the front face sits on the back edge of the Bay Street footpath
## and the body stands behind it, so the OSM node for Guzman y Gomez is inside
## the footprint and the door opens onto the footpath.
func _gyg_site_bay_street() -> Dictionary:
	var node: Vector2 = GYG_NODE
	var hit: Dictionary = WorldData.nearest_road(node, 60.0)
	if hit.is_empty():
		return {}
	var road: RoadData = hit["road"] as RoadData
	if not road.is_drivable() or road.is_bridge:
		return {}
	var road_point: Vector2 = hit["point"] as Vector2
	var to_road: Vector2 = road_point - node
	if to_road.length_squared() < 4.0:
		return {}
	var outward: Vector2 = to_road.normalized()
	var half: float = road.width * 0.5
	var walk: float = 2.4 if road.road_class >= 4 else 3.2
	var width: float = GYG_WIDTH
	var depth: float = GYG_DEPTH
	var center: Vector2 = road_point - outward * (half + walk + depth * 0.5)
	var along: Vector2 = Vector2(-outward.y, outward.x)
	var door_x: float = width * 0.5 - 1.15
	var door: Vector2 = center + along * door_x + outward * (depth * 0.5 + 1.05)
	var outside: Vector2 = center + along * door_x + outward * (depth * 0.5 + 1.35)
	if not ShopSite.clear_of_road(door, 1.2) or not ShopSite.clear_of_road(outside, 1.0) or WorldData.is_water(outside):
		return {}
	var left_edge: float = -width * 0.5 + 0.45
	var right_edge: float = door_x - 0.85
	return {
		"building": -1,
		"center": center,
		"door": door,
		"outward": outward,
		"yaw": atan2(-outward.x, -outward.y),
		"width": width,
		"depth": depth,
		"height": GYG_HEIGHT,
		"kind": 3,
		"door_x": door_x,
		"win_cx": (left_edge + right_edge) * 0.5,
		"win_w": maxf(1.2, right_edge - left_edge),
		"score": 0.0,
		"anchor_dist": 0.0,
	}


# ---------------------------------------------------------------------------
# GYG restaurant front on Bay Street
# ---------------------------------------------------------------------------

func _build_gyg(site: Dictionary) -> void:
	if site.is_empty():
		# Fallback: stand the cast on the Bay Street footpath near the address.
		var anchor: Vector2 = GYG_FALLBACK
		_gyg_pos = anchor
		var sy: float = WorldData.driving_surface_height(anchor)
		_gyg_meet = Vector3(anchor.x, sy, anchor.y)
		return
	_gyg_site = site
	if int(site.get("building", -1)) >= 0:
		WorldData.excluded_buildings[int(site["building"])] = true
	var style: Dictionary = {
		"node_name": "GuzmanYGomez",
		"name": "GUZMAN Y GOMEZ",
		"marker": GYG_MARKER_TEXT,
		"marker_color": GYG_YELLOW,
		"wall_upper": Color(0.82, 0.80, 0.74),
		"ground_wall": Color(0.17, 0.17, 0.18),
		"fascia": GYG_FASCIA,
		"stripe": GYG_YELLOW,
		"glass": Color(0.06, 0.10, 0.12),
		"door": Color(0.10, 0.10, 0.11),
		"ring_color": Color(0.99, 0.82, 0.20, 0.55),
		"sign_color": Color(0.99, 0.95, 0.86),
		"goods": GYG_RED,
		"palette": 2,
	}
	var built: Dictionary = ShopSite.build_shopfront(site, style)
	var root: Node3D = built["root"] as Node3D
	add_child(root)
	_gyg_root = root
	var sign: Label3D = built["sign"] as Label3D
	if sign != null:
		sign.text = "GUZMAN Y GOMEZ"
	var marker: Label3D = built["billboard"] as Label3D
	if marker != null:
		marker.text = GYG_MARKER_TEXT
		marker.modulate = GYG_YELLOW
	_add_outdoor_dining(site, root)

	var outside: Vector3 = built["outside_pos"] as Vector3
	var outward: Vector2 = site["outward"] as Vector2
	_gyg_out = outward
	var meet_flat: Vector2 = Vector2(outside.x, outside.z) + outward * GYG_MEET_FORWARD
	_gyg_pos = meet_flat
	_gyg_meet = Vector3(meet_flat.x, WorldData.driving_surface_height(meet_flat), meet_flat.y)


## Small GYG-style outdoor tables: yellow chairs, red umbrellas, a planter.
func _add_outdoor_dining(site: Dictionary, root: Node3D) -> void:
	var width: float = float(site["width"])
	var depth: float = float(site["depth"])
	var door_x: float = float(site["door_x"])
	var zf: float = -depth * 0.5
	var kit: MeshKit = MeshKit.new()
	var table_top: Color = Color(0.86, 0.85, 0.80)
	var leg_col: Color = Color(0.10, 0.10, 0.11)
	var seat_col: Color = GYG_YELLOW
	var planter_col: Color = Color(0.20, 0.20, 0.21)
	var leaf: Color = Color(0.18, 0.40, 0.18)
	var limit: float = maxf(1.2, width * 0.5 - 0.7)
	var sides: Array[float] = [-1.0, 1.0]
	var root_basis: Basis = Basis(Vector3.UP, float(site["yaw"]))
	for side: float in sides:
		var tx: float = clampf(door_x + side * 2.5, -limit, limit)
		if absf(tx - door_x) < 1.2:
			tx = clampf(door_x + side * 1.5, -limit, limit)
		# Keep the table, stools and planter on the footpath, out of the traffic
		# lane: use the furthest spot in front of the shop that is still clear of
		# the road, or skip this table if the footpath is too narrow.
		var tz: float = zf
		var placed: bool = false
		for out_d: float in [2.05, 1.65, 1.30]:
			var clear: bool = true
			for ox: float in [-0.85, 0.0, 0.85]:
				var wp: Vector3 = root.position + root_basis * Vector3(tx + ox, 0.0, zf - out_d)
				if not ShopSite.clear_of_road(Vector2(wp.x, wp.z), 0.35):
					clear = false
					break
			if clear:
				tz = zf - out_d
				placed = true
				break
		if not placed:
			continue
		# pedestal table
		kit.cylinder(0.34, 0.05, Vector3(tx, 0.74, tz), table_top, 12)
		kit.cylinder(0.045, 0.70, Vector3(tx, 0.38, tz), leg_col, 8)
		kit.cylinder(0.24, 0.04, Vector3(tx, 0.04, tz), leg_col, 10)
		# GYG-red umbrella
		kit.cylinder(0.025, 2.15, Vector3(tx, 1.80, tz), leg_col, 6)
		kit.cylinder(0.06, 0.42, Vector3(tx, 2.92, tz), GYG_RED, 10, Vector3.ZERO, 0.30)
		kit.cylinder(0.045, 0.20, Vector3(tx, 2.74, tz), GYG_YELLOW, 10, Vector3.ZERO, 0.12)
		# two yellow stools
		for sx: float in [-0.62, 0.62]:
			kit.cylinder(0.17, 0.05, Vector3(tx + sx, 0.46, tz), seat_col, 10)
			kit.cylinder(0.035, 0.44, Vector3(tx + sx, 0.22, tz), leg_col, 6)
		# planter box by the facade
		kit.box(Vector3(0.80, 0.46, 0.40), Vector3(tx + side * 0.55, 0.24, zf - 0.72), planter_col)
		kit.box(Vector3(0.68, 0.22, 0.30), Vector3(tx + side * 0.55, 0.56, zf - 0.72), leaf)
	kit.commit(root, 0.78, 0.0, true, "GygOutdoor")


func _spawn_cast() -> void:
	if people == null:
		return
	var fwd3: Vector3 = Vector3(_gyg_out.x, 0.0, _gyg_out.y)
	var right3: Vector3 = Vector3(-_gyg_out.y, 0.0, _gyg_out.x)
	# Face back toward the restaurant front so they look at Liam as he walks up.
	var face_yaw: float = atan2(_gyg_out.x, _gyg_out.y)
	var finn_pos: Vector3 = _gyg_meet + right3 * 1.10
	var oscar_pos: Vector3 = _gyg_meet - right3 * 1.10
	var finn_look: Dictionary = {
		"jacket": Color(0.80, 0.20, 0.15), "pants": Color(0.14, 0.17, 0.22),
		"skin": Color(0.84, 0.64, 0.50), "hair": Color(0.20, 0.12, 0.07),
		"style": 0, "look_seed": 1107,
	}
	var oscar_look: Dictionary = {
		"jacket": Color(0.15, 0.40, 0.60), "pants": Color(0.22, 0.20, 0.17),
		"skin": Color(0.56, 0.39, 0.27), "hair": Color(0.05, 0.04, 0.04),
		"style": 1, "look_seed": 2311,
	}
	var a: bool = people.spawn_actor("finn", "Finn", finn_pos, face_yaw + 0.12, finn_look)
	var b: bool = people.spawn_actor("oscar", "Oscar", oscar_pos, face_yaw - 0.12, oscar_look)
	_actors_ok = a and b


# ---------------------------------------------------------------------------
# Ishaan at Station Pier (second mission: Meet Ishaan)
# ---------------------------------------------------------------------------

## Put Ishaan on the footpath at the Station Pier entrance, beside the street
## that comes closest to the real Station Pier gatehouse. Real streets (class
## 1-5) are tried nearest first; on each one the first footpath spot that is
## dry, raised like a pavement and clear of every carriageway wins, so he never
## stands in a lane or in the water. Class 6 and up are service roads, pier
## deck lanes and laneways: the narrow pier lanes are skipped so traffic and
## the GPS route reach him on a real street. When no spot passes he is not
## spawned at all; the self-test's `ishaan_ready` check then fails loudly.
func _place_ishaan() -> void:
	var spot: Vector2 = STATION_PIER_GATE
	var face_yaw: float = 0.0
	var found: bool = false
	for street: Dictionary in _nearest_streets(STATION_PIER_GATE, STATION_PIER_RANGE, 4):
		if found:
			break
		var road: RoadData = street["road"] as RoadData
		var off: float = float(street["offset"])
		var half: float = road.width * 0.5
		var walk: float = 2.4 if road.road_class >= 4 else 3.2
		for along: float in [0.0, 4.0, -4.0, 8.0, -8.0, 12.0, -12.0, 16.0, -16.0]:
			if found:
				break
			var o: float = clampf(off + along, 2.0, maxf(2.0, road.length - 2.0))
			var base: Vector2 = road.point_at_offset(o)
			var dir: Vector2 = road.direction_at_offset(o)
			var right: Vector2 = Vector2(-dir.y, dir.x)
			for side: float in [1.0, -1.0]:
				var cand: Vector2 = base + right * side * (half + walk * 0.55 + 0.35)
				if _ishaan_spot_ok(cand):
					spot = cand
					# Face the road so he watches traffic, then turns to Liam.
					face_yaw = atan2(-right.x * side, -right.y * side)
					found = true
					break
	if not found:
		push_error("Ishaan: no dry footpath spot near Station Pier")
	ishaan_pos = spot
	_ishaan_spot = Vector3(spot.x, WorldData.driving_surface_height(spot), spot.y)
	_ishaan_yaw = face_yaw
	if people != null and found:
		var look: Dictionary = {
			"jacket": Color(0.17, 0.40, 0.32), "pants": Color(0.16, 0.15, 0.14),
			"skin": Color(0.56, 0.38, 0.26), "hair": Color(0.03, 0.03, 0.03),
			"style": 2, "look_seed": 4093,
		}
		_ishaan_ok = people.spawn_actor("ishaan", ISHAAN_NAME, _ishaan_spot, _ishaan_yaw, look)


## Real streets (class 1-5, drivable, not a bridge) within `radius` metres of
## `hint`, nearest first, at most `limit` of them.
func _nearest_streets(hint: Vector2, radius: float, limit: int) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for road_index: int in WorldData.roads_in_radius(hint, radius, 240):
		var road: RoadData = WorldData.roads[road_index]
		if road.road_class > 5 or road.is_bridge or not road.is_drivable():
			continue
		var hit: Dictionary = road.closest_point(hint)
		var dist: float = float(hit["distance"])
		if dist <= radius:
			found.append({"road": road, "offset": float(hit["offset"]), "distance": dist})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["distance"]) < float(b["distance"])
	)
	if found.size() > limit:
		found.resize(limit)
	return found


## A footpath spot for Ishaan: on the pavement, off every carriageway, dry
## and away from bridges.
func _ishaan_spot_ok(p: Vector2) -> bool:
	if WorldData.is_water(p) or WorldData.ground_height(p) > 0.01:
		return false
	if not ShopSite.clear_of_road(p, 0.45):
		return false
	return absf(WorldData.driving_surface_height(p) - WorldData.SIDEWALK_Y) < 0.03


# ---------------------------------------------------------------------------
# Per-frame state (called from game.gd)
# ---------------------------------------------------------------------------

func update(_delta: float, on_foot: bool, wanted: int) -> void:
	_on_foot = on_foot
	_wanted = wanted
	if step == STEP_WHEELMAN and not on_foot and player != null and is_instance_valid(player) and player.car != null:
		var wp: Vector2 = Vector2(player.global_position.x, player.global_position.z)
		if wp.distance_to(ishaan_pos) <= WHEELMAN_ARRIVE_RANGE:
			completed_wheelman = true
			_jobs_done += 1
			step = STEP_ALL_DONE
			reward.emit(WHEELMAN_REWARD)
			objective_changed.emit()
			notice.emit("WHEELMAN DONE · +$%d · Ishaan has more work whenever you're ready" % WHEELMAN_REWARD)
	if step == STEP_PARCEL_DELIVER:
		_parcel_timer -= _delta
		if _parcel_timer <= 0.0:
			step = STEP_PARCEL_PICKUP
			objective_changed.emit()
			notice.emit("Courier failed · parcel too late, pick it up from Ishaan again")
		elif player != null and is_instance_valid(player):
			var pp: Vector2 = Vector2(player.global_position.x, player.global_position.z)
			if pp.distance_to(_gyg_pos) <= PARCEL_ARRIVE_RANGE:
				completed_parcel = true
				if completed_big:
					# Endless loop: after the Big Score, Ishaan keeps the
					# courier runs coming for the same fee.
					step = STEP_ALL_DONE
					_jobs_done += 1
					reward.emit(PARCEL_REWARD)
					objective_changed.emit()
					notice.emit("COURIER DONE · +$%d · Ishaan has another parcel whenever you are ready" % PARCEL_REWARD)
				else:
					step = STEP_BIG_ROB
					_choose_rob_target()
					reward.emit(PARCEL_REWARD)
					objective_changed.emit()
					notice.emit("COURIER DONE · +$%d · NEW JOB: BIG SCORE · rob a store" % PARCEL_REWARD)


func hint_at(pos: Vector3, on_foot: bool) -> String:
	if not on_foot or step == STEP_NONE:
		return ""
	if playing_dialogue():
		return ""
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var meet_flat: Vector2 = Vector2(_gyg_meet.x, _gyg_meet.z)
	if flat.distance_to(meet_flat) <= INTERACT_RANGE:
		match step:
			STEP_MEET:
				return "Y  Talk to Finn & Oscar"
			STEP_ROB:
				return "Y  Talk to Finn & Oscar"
			STEP_RETURN:
				if _wanted > 0:
					return "Y  Talk to Finn & Oscar  (lose the cops first)"
				return "Y  Talk to Finn & Oscar  ·  hand over the cash"
			STEP_BIG_ROB:
				return "Y  Talk to Finn & Oscar"
			STEP_BIG_RETURN:
				if _wanted > 0:
					return "Y  Talk to Finn & Oscar  (lose the cops first)"
				return "Y  Talk to Finn & Oscar  ·  hand over the cut"
			STEP_ISHAAN_MEET, STEP_ISHAAN_DONE, STEP_ALL_DONE:
				return "Y  Talk to Finn & Oscar"
	if step == STEP_ISHAAN_MEET or step == STEP_ISHAAN_DONE or step == STEP_PARCEL_PICKUP or step == STEP_ALL_DONE or step == STEP_WHEELMAN:
		if flat.distance_to(ishaan_pos) <= ISHAAN_INTERACT_RANGE:
			return "Y  Talk to Ishaan"
	return ""


## Y pressed while on foot near GYG: starts the right conversation for the step.
func try_interact(pos: Vector3, on_foot: bool) -> bool:
	if not on_foot or talking or step == STEP_NONE:
		return false
	if people == null or player == null:
		return false
	var flat: Vector2 = Vector2(pos.x, pos.z)
	# Finn & Oscar at GYG and Ishaan at Station Pier are separate meeting spots.
	if flat.distance_to(Vector2(_gyg_meet.x, _gyg_meet.z)) > INTERACT_RANGE:
		return _try_ishaan_interact(flat)
	match step:
		STEP_MEET:
			_start_dialogue("meet", [
				{"s": "Finn", "t": "Liam! Over here, mate. Took you long enough."},
				{"s": "Oscar", "t": "We saved you a seat. Well, we ate. But we saved you a job."},
				{"s": "Finn", "t": "Easy money. Corner store down the road. Walk in, pull your gun on the cashier and they will empty the till for you."},
				{"s": "Oscar", "t": "If they get brave, put one in them and open the register yourself."},
				{"s": "Finn", "t": "Then lose the cops and bring the cash back here. We split it three ways."},
				{"s": "Liam", "t": "Alright. I am in."},
			])
			return true
		STEP_ROB:
			_start_dialogue("remind", [
				{"s": "Finn", "t": "What are you waiting for? The store will not rob itself."},
				{"s": "Oscar", "t": "Cash. Register. Bring it back here. Go."},
			])
			return true
		STEP_RETURN:
			if _wanted > 0:
				_start_dialogue("return_wait", [
					{"s": "Finn", "t": "Whoa, you have got heat on you! Lose the cops first, then come back."},
					{"s": "Oscar", "t": "We will keep the tacos warm. Go, go!"},
				])
			else:
				_start_dialogue("return", [
					{"s": "Finn", "t": "Ha! Look at that. Cash and no cuffs."},
					{"s": "Oscar", "t": "Told you he was solid. Here is your cut, Liam. $%d." % REWARD_CASH},
					{"s": "Finn", "t": "Keep the phone handy. We will call you for the next job."},
				])
			return true
		STEP_BIG_ROB:
			_start_dialogue("remind_big", [
				{"s": "Finn", "t": "Big Score, remember? Till, cops gone, then our cut. In that order."},
				{"s": "Oscar", "t": "No pressure."},
			])
			return true
		STEP_BIG_RETURN:
			if _wanted > 0:
				_start_dialogue("big_wait", [
					{"s": "Finn", "t": "Heat on you, mate. Lose the cops, then we talk money."},
					{"s": "Oscar", "t": "Go go go."},
				])
			else:
				_start_dialogue("return_big", [
					{"s": "Finn", "t": "Clean getaway and a fat till. You are wasted on tacos, Liam."},
					{"s": "Oscar", "t": "That is the city, ours now. Big Score: done."},
				])
			return true
		STEP_ALL_DONE:
			_start_dialogue("all_done_flavor", [
				{"s": "Finn", "t": "Port Melbourne is ours, mate."},
				{"s": "Oscar", "t": "Tacos on you, hero."},
			])
			return true
		STEP_ISHAAN_MEET:
			_start_dialogue("flavor", [
				{"s": "Finn", "t": "Ishaan is down at Station Pier. Go say hello."},
				{"s": "Oscar", "t": "And do not keep him waiting. The man does not like waiting."},
			])
			return true
		STEP_ISHAAN_DONE:
			_start_dialogue("flavor_done", [
				{"s": "Finn", "t": "Ishaan called. He says you kept a cool head."},
				{"s": "Oscar", "t": "More work is coming. Keep that phone close."},
			])
			return true
	return _try_ishaan_interact(flat)


## Y near Ishaan at Station Pier (second mission: Meet Ishaan).
func _try_ishaan_interact(flat: Vector2) -> bool:
	if step != STEP_ISHAAN_MEET and step != STEP_ISHAAN_DONE and step != STEP_PARCEL_PICKUP and step != STEP_ALL_DONE and step != STEP_WHEELMAN:
		return false
	if flat.distance_to(ishaan_pos) > ISHAAN_INTERACT_RANGE:
		return false
	if step == STEP_ISHAAN_MEET:
		_start_dialogue("ishaan_meet", [
			{"s": "Ishaan", "t": "Liam, right? Finn said you would be the one in the red car."},
			{"s": "Liam", "t": "That is me. You must be Ishaan."},
			{"s": "Ishaan", "t": "Guilty. I find the jobs around here, and I have been watching this pier all morning."},
			{"s": "Ishaan", "t": "Cars come and go through these streets that nobody reports missing. I need a driver who keeps a cool head."},
			{"s": "Liam", "t": "So what is the job?"},
			{"s": "Ishaan", "t": "Not today. Learn the streets and keep your phone close. I will call you."},
			{"s": "Ishaan", "t": "Take this for your time. We will talk again soon."},
		])
	elif step == STEP_WHEELMAN:
		_start_dialogue("wheelman_wait", [
			{"s": "Ishaan", "t": "Still waiting on that car, Liam. Drive it right up to me."},
			{"s": "Liam", "t": "Working on it."},
		])
	elif step == STEP_ALL_DONE and _jobs_done % 2 == 1:
		_start_dialogue("ishaan_wheelman", [
			{"s": "Ishaan", "t": "New job, Liam. I need a car delivered. Any car. Drive it right up to me here."},
			{"s": "Liam", "t": "And if I am already driving it?"},
			{"s": "Ishaan", "t": "Then you are halfway done. Off you go."},
		])
	elif step == STEP_PARCEL_PICKUP:
		_start_dialogue("parcel_pickup", [
			{"s": "Ishaan", "t": "Parcel again. Four minutes to GYG, Liam. Do not dawdle."},
			{"s": "Liam", "t": "On it."},
		])
	else:
		_start_dialogue("ishaan_work", [
			{"s": "Ishaan", "t": "There you are. I have a parcel for Finn at GYG. Nothing explosive, before you ask."},
			{"s": "Liam", "t": "How fast does it need to be there?"},
			{"s": "Ishaan", "t": "Four minutes. Drive like you mean it. Take it."},
		])
	return true


# ---------------------------------------------------------------------------
# Dialogue
# ---------------------------------------------------------------------------

func _start_dialogue(kind: String, lines: Array) -> void:
	_dialogue_kind = kind
	# Stay close to the person Liam started this chat with, whatever the step
	# changes to while the lines play.
	_talk_anchor = _ishaan_spot if ishaan_kind(kind) else _gyg_meet
	_lines.clear()
	for entry_v: Variant in lines:
		var entry: Dictionary = entry_v as Dictionary
		_lines.append({"s": String(entry["s"]), "t": String(entry["t"])})
	_line_index = 0
	talking = true
	if ishaan_kind(kind):
		if _ishaan_ok and people != null and player != null:
			people.actor_face("ishaan", player.global_position)
	else:
		if kind == "meet" and _actors_ok:
			people.actor_set_hands_up("finn", false)
		if _actors_ok and people != null and player != null:
			people.actor_face("finn", player.global_position)
			people.actor_face("oscar", player.global_position)
	_emit_line()


static func ishaan_kind(kind: String) -> bool:
	return kind == "ishaan_meet" or kind == "ishaan_flavor" or kind == "ishaan_work" or kind == "parcel_pickup" or kind == "ishaan_wheelman" or kind == "wheelman_wait"


## Animate the actor whose line is showing, or every actor to idle when
## `speaker` is empty.
func _set_speaker_anim(speaker: String) -> void:
	if people == null:
		return
	if _actors_ok:
		people.actor_set_talking("finn", speaker == "Finn")
		people.actor_set_talking("oscar", speaker == "Oscar")
	if _ishaan_ok:
		people.actor_set_talking("ishaan", speaker == ISHAAN_NAME)


func _emit_line() -> void:
	if _line_index < 0 or _line_index >= _lines.size():
		return
	var line: Dictionary = _lines[_line_index]
	var speaker: String = String(line["s"])
	_set_speaker_anim(speaker)
	dialogue_requested.emit(speaker, String(line["t"]))


func playing_dialogue() -> bool:
	return talking


func dialogue_speaker() -> String:
	if not talking or _line_index < 0 or _line_index >= _lines.size():
		return ""
	return String((_lines[_line_index] as Dictionary)["s"])


func dialogue_text() -> String:
	if not talking or _line_index < 0 or _line_index >= _lines.size():
		return ""
	return String((_lines[_line_index] as Dictionary)["t"])


func dialogue_progress() -> Vector2i:
	return Vector2i(_line_index, _lines.size())


func advance_talk() -> void:
	if not talking:
		return
	_line_index += 1
	if _line_index >= _lines.size():
		_finish_dialogue()
		return
	_emit_line()


func end_talk() -> void:
	if not talking:
		return
	talking = false
	_lines.clear()
	_line_index = 0
	_dialogue_kind = ""
	_set_speaker_anim("")
	dialogue_ended.emit()


func _finish_dialogue() -> void:
	var kind: String = _dialogue_kind
	talking = false
	_lines.clear()
	_line_index = 0
	_dialogue_kind = ""
	_set_speaker_anim("")
	dialogue_ended.emit()
	match kind:
		"meet":
			step = STEP_ROB
			_choose_rob_target()
			objective_changed.emit()
			notice.emit("FIRST DAY  ·  Rob a store, then bring the cash back to GYG")
		"return":
			# First Day is done. Ishaan is already waiting at Station Pier, so
			# the next job starts at once.
			completed = true
			step = STEP_ISHAAN_MEET
			reward.emit(REWARD_CASH)
			objective_changed.emit()
			notice.emit("MISSION PASSED  ·  FIRST DAY  ·  +$%d  ·  NEW JOB: meet Ishaan at Station Pier" % REWARD_CASH)
		"ishaan_meet":
			completed_ishaan = true
			step = STEP_ISHAAN_DONE
			reward.emit(ISHAAN_REWARD)
			objective_changed.emit()
			notice.emit("MISSION PASSED  ·  MEET ISHAAN  ·  +$%d" % ISHAAN_REWARD)
		"ishaan_wheelman":
			step = STEP_WHEELMAN
			objective_changed.emit()
			notice.emit("WHEELMAN · deliver a car to Ishaan at Station Pier")
		"ishaan_work", "parcel_pickup":
			step = STEP_PARCEL_DELIVER
			_parcel_timer = PARCEL_TIME
			objective_changed.emit()
			notice.emit("COURIER  ·  deliver the parcel to GYG before time runs out")
		"return_big":
			completed_big = true
			step = STEP_ALL_DONE
			reward.emit(BIG_REWARD)
			objective_changed.emit()
			notice.emit("BIG SCORE PASSED · +$%d · Port Melbourne is yours" % BIG_REWARD)


# ---------------------------------------------------------------------------
# Robbery step
# ---------------------------------------------------------------------------

func _choose_rob_target() -> void:
	_rob_spot = -1
	_rob_target = _gyg_pos
	_rob_name = ""
	_rob_amount = 0
	if robberies == null:
		return
	var best: float = INF
	var spots: Array[Dictionary] = robberies.spots()
	for i in range(spots.size()):
		var spot: Dictionary = spots[i]
		if bool(spot.get("robbed", false)):
			continue
		var p: Vector2 = spot["pos"] as Vector2
		var d: float = p.distance_to(_gyg_pos)
		if d < best:
			best = d
			_rob_spot = i
			_rob_target = p
			_rob_name = String(spot.get("name", "store"))
			_rob_amount = int(spot.get("amount", 0))
	if _rob_spot < 0:
		# Every till is already empty: go straight to handing over the cash.
		_haul = 0
		step = STEP_BIG_RETURN if step == STEP_BIG_ROB else STEP_RETURN
		objective_changed.emit()


## Called by game.gd when RobberyManager reports a robbery.
func notify_robbed(amount: int, _spot_name: String, _pos: Vector3) -> void:
	if step == STEP_BIG_ROB:
		_haul = amount
		step = STEP_BIG_RETURN
		objective_changed.emit()
		notice.emit("Big Score till emptied! Lose the police, then bring Finn & Oscar their cut at GYG")
		return
	if step != STEP_ROB:
		return
	_haul = amount
	step = STEP_RETURN
	objective_changed.emit()
	if _wanted > 0:
		notice.emit("Got the cash! Lose the police, then bring it back to Finn & Oscar at GYG")
	else:
		notice.emit("Got the cash! Bring it back to Finn & Oscar at GYG")


# ---------------------------------------------------------------------------
# Objective text for the HUD and the map
# ---------------------------------------------------------------------------

func has_objective() -> bool:
	return step == STEP_MEET or step == STEP_ROB or step == STEP_RETURN or step == STEP_ISHAAN_MEET or step == STEP_PARCEL_PICKUP or step == STEP_PARCEL_DELIVER or step == STEP_BIG_ROB or step == STEP_BIG_RETURN or step == STEP_WHEELMAN


func objective_pos() -> Vector2:
	match step:
		STEP_MEET:
			return _gyg_pos
		STEP_ROB:
			return _rob_target
		STEP_RETURN:
			return _gyg_pos
		STEP_ISHAAN_MEET, STEP_PARCEL_PICKUP, STEP_WHEELMAN:
			return ishaan_pos
		STEP_PARCEL_DELIVER, STEP_BIG_RETURN:
			return _gyg_pos
		STEP_BIG_ROB:
			return _rob_target
	return _gyg_pos


func objective_label() -> String:
	match step:
		STEP_MEET:
			return "Guzman y Gomez (GYG)"
		STEP_ROB:
			return ("%s ($%d)" % [_rob_name, _rob_amount]) if not _rob_name.is_empty() else "Robbery shop"
		STEP_RETURN:
			return "Guzman y Gomez (GYG)"
		STEP_ISHAAN_MEET, STEP_PARCEL_PICKUP, STEP_WHEELMAN:
			return ISHAAN_LABEL
		STEP_PARCEL_DELIVER:
			return "GYG · Bay Street"
		STEP_BIG_ROB:
			return ("%s ($%d)" % [_rob_name, _rob_amount]) if not _rob_name.is_empty() else "Robbery shop"
		STEP_BIG_RETURN:
			return "Finn & Oscar at GYG"
	return ""


func mission_title() -> String:
	if step == STEP_WHEELMAN:
		return "WHEELMAN"
	if step >= STEP_BIG_ROB:
		return "BIG SCORE"
	if step >= STEP_PARCEL_PICKUP:
		return "COURIER"
	if step >= STEP_ISHAAN_MEET:
		return "MEET ISHAAN"
	return "FIRST DAY"


func mission_text() -> String:
	match step:
		STEP_MEET:
			return "Meet Finn and Oscar at Guzman y Gomez (GYG) on Bay Street"
		STEP_ROB:
			return "Hold up the cashier or shoot them, then open the register at %s ($%d)" % [_rob_name, _rob_amount]
		STEP_RETURN:
			if _wanted > 0:
				return "Lose the police, then bring the $%d back to Finn & Oscar at GYG" % _haul
			return "Bring the $%d back to Finn & Oscar at GYG" % _haul
		STEP_ISHAAN_MEET:
			return "Drive to Station Pier and talk to Ishaan"
		STEP_ISHAAN_DONE:
			return "Mission passed. Free roam, or talk to Ishaan at Station Pier"
		STEP_PARCEL_PICKUP:
			return "Pick the parcel up from Ishaan at Station Pier"
		STEP_PARCEL_DELIVER:
			return "Deliver Ishaan's parcel to GYG on Bay Street"
		STEP_BIG_ROB:
			return "Rob a store for the Big Score, then lose the police"
		STEP_BIG_RETURN:
			if _wanted > 0:
				return "Lose the police, then see Finn & Oscar at GYG"
			return "Bring Finn & Oscar their cut at GYG"
		STEP_ALL_DONE:
			return "All jobs done. Free roam Port Melbourne."
		STEP_WHEELMAN:
			return "Drive a car to Ishaan at Station Pier"
	return ""


func mission_state() -> String:
	match step:
		STEP_MEET:
			return "meet"
		STEP_ROB:
			return "rob"
		STEP_RETURN:
			return "return"
		STEP_ISHAAN_MEET:
			return "ishaan_meet"
		STEP_ISHAAN_DONE:
			return "ishaan_done"
	return "none"


# ---------------------------------------------------------------------------
# Positions and test helpers
# ---------------------------------------------------------------------------

func gyg_pos() -> Vector2:
	return _gyg_pos


## Centre of the restaurant footprint (the real address in the world).
func gyg_center() -> Vector2:
	if _gyg_site.has("center"):
		return _gyg_site["center"] as Vector2
	return _gyg_pos


## True when the GYG shopfront was really built into a Bay Street building.
func gyg_built() -> bool:
	return _gyg_root != null and is_instance_valid(_gyg_root) and not _gyg_site.is_empty()


## True when the Finn/Oscar meeting spot is on walkable ground (not the road).
func meet_clear_of_road() -> bool:
	return ShopSite.clear_of_road(Vector2(_gyg_meet.x, _gyg_meet.z), 0.3)


func gyg_meet_pos() -> Vector3:
	return _gyg_meet


func rob_target() -> Vector2:
	return _rob_target


func rob_target_spot() -> int:
	return _rob_spot


func actors_ready() -> bool:
	return _actors_ok


func reward_amount() -> int:
	return REWARD_CASH


## Point where the current mission conversation is happening: walking far
## away from it ends the chat by itself. It is fixed when the chat starts, so
## a talk with Finn & Oscar does not end early after First Day is passed.
func talk_anchor_pos() -> Vector3:
	if talking:
		return _talk_anchor
	return _ishaan_spot if step >= STEP_ISHAAN_MEET else _gyg_meet


## Distance from Ishaan to the real Station Pier gatehouse, metres.
func ishaan_pier_distance() -> float:
	return ishaan_pos.distance_to(STATION_PIER_GATE)


func ishaan_meet_pos() -> Vector3:
	return _ishaan_spot


func ishaan_ready() -> bool:
	return _ishaan_ok and people != null and people.actor_exists("ishaan")


## True when Ishaan stands on a walkable footpath, off the road and dry.
## Uses the same rule as placement, so the two can never drift apart.
func ishaan_spot_clear() -> bool:
	return _ishaan_spot_ok(ishaan_pos)


func ishaan_reward_amount() -> int:
	return ISHAAN_REWARD
