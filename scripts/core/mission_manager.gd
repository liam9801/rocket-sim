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
## Repeatable endgame job #3 in the rotation: a timed checkpoint race
## along the real street graph to a far named place.
const STEP_RACE: int = 13
const RACE_ARRIVE_RANGE: float = 16.0
const RACE_CHECKPOINT_SPACING: float = 130.0
const RACE_BASE_REWARD: int = 300
const RACE_PER_CHECKPOINT: int = 150
const RACE_TIME_BONUS_MAX: int = 300
const RACE_DEST_MIN: float = 850.0
const RACE_DEST_MAX: float = 1700.0
## Repeatable endgame job #4 in the rotation: taxi fares. Pick a passenger
## up kerbside, run the meter to their destination, get paid by the trip.
const STEP_TAXI_PICKUP: int = 14
const STEP_TAXI_RIDE: int = 15
const TAXI_BASE_FARE: int = 90
const TAXI_PER_METRE: float = 0.45
const TAXI_PICKUP_RANGE: float = 9.0
const TAXI_DROPOFF_RANGE: float = 12.0
const TAXI_LATE_FARE_FRACTION: float = 0.45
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
var completed_race: bool = false
var _jobs_done: int = 0
var _race_points: Array[Vector2] = []
var _race_index: int = 0
var _race_timer: float = 0.0
var _race_reward: int = 0
var _race_time_total: float = 0.0
var _race_bonus: int = 0
var _race_dest_name: String = ""
var _race_marker_root: Node3D = null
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
var _taxi_pickup: Vector2 = Vector2.ZERO
var _taxi_dropoff: Vector2 = Vector2.ZERO
var _taxi_dest_name: String = ""
var _taxi_fare_full: int = 0
var _taxi_last_fare: int = 0
var _taxi_par: float = 0.0
var _taxi_timer: float = 0.0
var _taxi_late_noted: bool = false
var _taxi_side_sign: float = 1.0
var _taxi_yaw: float = 0.0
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
		STEP_TAXI_PICKUP, STEP_TAXI_RIDE:
			_hide_race_marker()
			if people != null and people.actor_exists("taxi_pax"):
				people.actor_set_visible("taxi_pax", false)
			step = STEP_ALL_DONE if completed_big else STEP_ISHAAN_DONE
		STEP_RACE:
			_hide_race_marker()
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
	if step == STEP_RACE:
		_race_timer -= _delta
		if _race_timer <= 0.0:
			step = STEP_ALL_DONE
			_hide_race_marker()
			objective_changed.emit()
			notice.emit("Race failed · time ran out. Talk to Ishaan to run it again")
		elif player != null and is_instance_valid(player) and _race_index < _race_points.size():
			var rp: Vector2 = Vector2(player.global_position.x, player.global_position.z)
			if rp.distance_to(_race_points[_race_index]) <= RACE_ARRIVE_RANGE:
				_race_index += 1
				if _race_index >= _race_points.size():
					completed_race = true
					_jobs_done += 1
					step = STEP_ALL_DONE
					_hide_race_marker()
					_race_bonus = int(roundf(float(RACE_TIME_BONUS_MAX) * clampf(_race_timer / maxf(_race_time_total, 1.0), 0.0, 1.0)))
					reward.emit(_race_reward + _race_bonus)
					objective_changed.emit()
					notice.emit("RACE WON · +$%d%s · Ishaan has more work whenever you're ready" % [_race_reward + _race_bonus, " (time bonus +$%d)" % _race_bonus if _race_bonus > 0 else ""])
				else:
					_place_race_marker(_race_points[_race_index])
					objective_changed.emit()
	if step == STEP_TAXI_PICKUP and not on_foot and player != null and is_instance_valid(player):
		var tp2: Vector2 = Vector2(player.global_position.x, player.global_position.z)
		if tp2.distance_to(_taxi_pickup) <= TAXI_PICKUP_RANGE:
			step = STEP_TAXI_RIDE
			_taxi_timer = _taxi_par
			_taxi_late_noted = false
			if people != null:
				people.actor_set_visible("taxi_pax", false)
			_place_race_marker(_taxi_dropoff)
			objective_changed.emit()
			notice.emit("Fare aboard · drop them at %s" % _taxi_dest_name)
	if step == STEP_TAXI_RIDE:
		_taxi_timer -= _delta
		if _taxi_timer <= 0.0 and not _taxi_late_noted:
			_taxi_late_noted = true
			notice.emit("Your fare is getting impatient…")
		if not on_foot and player != null and is_instance_valid(player):
			var tp3: Vector2 = Vector2(player.global_position.x, player.global_position.z)
			if tp3.distance_to(_taxi_dropoff) <= TAXI_DROPOFF_RANGE:
				_taxi_last_fare = _taxi_fare_full if _taxi_timer >= 0.0 else int(roundf(float(_taxi_fare_full) * TAXI_LATE_FARE_FRACTION))
				_jobs_done += 1
				step = STEP_ALL_DONE
				_hide_race_marker()
				if people != null and people.actor_exists("taxi_pax"):
					var drop_side: Vector2 = _taxi_roadside(_taxi_dropoff)
					people.actor_teleport("taxi_pax", Vector3(drop_side.x, 0.0, drop_side.y), _taxi_yaw)
					people.actor_set_visible("taxi_pax", true)
				reward.emit(_taxi_last_fare)
				objective_changed.emit()
				notice.emit("TAXI DONE · +$%d · Ishaan has more work whenever you're ready" % _taxi_last_fare)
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
	if step == STEP_ISHAAN_MEET or step == STEP_ISHAAN_DONE or step == STEP_PARCEL_PICKUP or step == STEP_ALL_DONE or step == STEP_WHEELMAN or step == STEP_RACE or step == STEP_TAXI_PICKUP or step == STEP_TAXI_RIDE:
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
	if step != STEP_ISHAAN_MEET and step != STEP_ISHAAN_DONE and step != STEP_PARCEL_PICKUP and step != STEP_ALL_DONE and step != STEP_WHEELMAN and step != STEP_RACE and step != STEP_TAXI_PICKUP and step != STEP_TAXI_RIDE:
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
	elif step == STEP_TAXI_PICKUP:
		_start_dialogue("taxi_wait", [
			{"s": "Ishaan", "t": "Your fare's waiting kerbside, Liam. The meter doesn't run itself."},
			{"s": "Liam", "t": "On my way."},
		])
	elif step == STEP_TAXI_RIDE:
		_start_dialogue("taxi_ride_wait", [
			{"s": "Ishaan", "t": "Meter's running, Liam. Get them there in one piece."},
			{"s": "Liam", "t": "Working on it."},
		])
	elif step == STEP_WHEELMAN:
		_start_dialogue("wheelman_wait", [
			{"s": "Ishaan", "t": "Still waiting on that car, Liam. Drive it right up to me."},
			{"s": "Liam", "t": "Working on it."},
		])
	elif step == STEP_RACE:
		_start_dialogue("race_wait", [
			{"s": "Ishaan", "t": "Clock is ticking, Liam. Checkpoints, then bragging rights."},
			{"s": "Liam", "t": "On my way."},
		])
	elif step == STEP_ALL_DONE and _jobs_done % 4 == 3:
		_start_dialogue("ishaan_taxi", [
			{"s": "Ishaan", "t": "Meter's running on this one, Liam. A fare needs picking up kerbside, then a run across the port."},
			{"s": "Liam", "t": "Taxi work? Since when do I drive a cab?"},
			{"s": "Ishaan", "t": "Since the cab company lost its driver an hour ago. Wheels, Liam. Pick them up, drop them off, get paid."},
		])
	elif step == STEP_ALL_DONE and _jobs_done % 4 == 2:
		_start_dialogue("ishaan_race", [
			{"s": "Ishaan", "t": "New job, Liam. A street race. I lay out checkpoints through the port; you hit them all before the clock dies."},
			{"s": "Liam", "t": "Win it, and the pot is mine?"},
			{"s": "Ishaan", "t": "Win it and the pot is yours. Lose, and we pretend it never happened."},
		])
	elif step == STEP_ALL_DONE and _jobs_done % 4 == 1:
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



## Kerbside standing point beside a road point, for the fare to wait at
## (and to step out at). Also sets _taxi_yaw, facing along the road.
func _taxi_roadside(road_point: Vector2) -> Vector2:
	var hit: Dictionary = WorldData.nearest_road(road_point, 35.0)
	if hit.is_empty():
		return road_point
	var road: RoadData = hit["road"] as RoadData
	var pt: Vector2 = hit["point"] as Vector2
	var dirv: Vector2 = road.direction_at_offset(float(hit["offset"]))
	var perp: Vector2 = Vector2(-dirv.y, dirv.x)
	var side: float = _taxi_side_sign
	_taxi_yaw = atan2(-dirv.x * side, -dirv.y * side)
	var p: Vector2 = pt + perp * (road.width * 0.5 + 1.6) * side
	if WorldData.is_water(p):
		p = pt - perp * (road.width * 0.5 + 1.6) * side
		_taxi_yaw = atan2(dirv.x * side, dirv.y * side)
	return p


## A drivable road point roughly min_d..max_d from from_pos (named places
## first, then random roads), for taxi pickup/drop-off selection.
func _pick_far_road_point(from_pos: Vector2, min_d: float, max_d: float) -> Vector2:
	var candidates: Array = []
	for poi_v: Variant in WorldData.pois:
		var poi: Dictionary = poi_v as Dictionary
		var pp: Vector2 = poi.get("pos", Vector2.ZERO) as Vector2
		var d: float = pp.distance_to(from_pos)
		if d >= min_d and d <= max_d:
			candidates.append(pp)
	if not candidates.is_empty():
		var chosen: Vector2 = candidates[randi() % candidates.size()] as Vector2
		var hit: Dictionary = WorldData.nearest_road(chosen, 45.0)
		if not hit.is_empty():
			return hit["point"] as Vector2
		return chosen
	for attempt in range(48):
		var ridx: int = WorldData.random_drivable_road()
		if ridx < 0 or ridx >= WorldData.roads.size():
			continue
		var road: RoadData = WorldData.roads[ridx]
		var p: Vector2 = road.point_at_offset(randf() * road.length)
		var d2: float = p.distance_to(from_pos)
		if d2 >= min_d * 0.7 and d2 <= max_d * 1.4 and not WorldData.is_water(p):
			return p
	return from_pos + Vector2(min_d, min_d * 0.4)


## Taxi job setup: kerbside pickup a few streets away, drop-off across
## the port, and the meter set from the trip distance.
func _start_taxi() -> void:
	_taxi_side_sign = 1.0 if randf() < 0.5 else -1.0
	var pickup: Vector2 = _pick_far_road_point(ishaan_pos, 280.0, 650.0)
	var dropoff: Vector2 = _pick_far_road_point(pickup, 500.0, 1300.0)
	_taxi_pickup = pickup
	_taxi_dropoff = dropoff
	_taxi_dest_name = "across the port"
	var best_d: float = INF
	for poi_v: Variant in WorldData.pois:
		var poi: Dictionary = poi_v as Dictionary
		var pp: Vector2 = poi.get("pos", Vector2.ZERO) as Vector2
		var pd: float = pp.distance_to(dropoff)
		if pd < best_d:
			best_d = pd
			_taxi_dest_name = String(poi.get("name", _taxi_dest_name))
	var trip: float = pickup.distance_to(dropoff)
	_taxi_fare_full = TAXI_BASE_FARE + int(roundf(trip * TAXI_PER_METRE))
	_taxi_par = trip / 11.0 + 30.0
	_taxi_timer = _taxi_par
	_taxi_last_fare = 0
	_taxi_late_noted = false
	var stand: Vector2 = _taxi_roadside(pickup)
	if people != null:
		var look: Dictionary = {"jacket": Color(0.85, 0.30, 0.18), "pants": Color(0.12, 0.14, 0.20)}
		if people.actor_exists("taxi_pax"):
			people.actor_teleport("taxi_pax", Vector3(stand.x, 0.0, stand.y), _taxi_yaw)
		else:
			people.spawn_actor("taxi_pax", "Fare", Vector3(stand.x, 0.0, stand.y), _taxi_yaw, look)
		people.actor_set_visible("taxi_pax", true)
	step = STEP_TAXI_PICKUP
	_place_race_marker(_taxi_pickup)
	objective_changed.emit()
	notice.emit("TAXI · pick up your fare kerbside, then drive them to %s" % _taxi_dest_name)


func taxi_pickup_pos3() -> Vector3:
	return Vector3(_taxi_pickup.x, WorldData.driving_surface_height(_taxi_pickup), _taxi_pickup.y)


func taxi_dropoff_pos3() -> Vector3:
	return Vector3(_taxi_dropoff.x, WorldData.driving_surface_height(_taxi_dropoff), _taxi_dropoff.y)


func taxi_fare_value() -> int:
	return _taxi_last_fare


## Street Race setup: pick a far named place, route there on the street
## graph, and drop checkpoints along the way (plus a light pillar marker).
func _start_race() -> void:
	var dest: Vector2 = Vector2.ZERO
	var dest_name: String = "the far side of the port"
	var candidates: Array = []
	for poi_v: Variant in WorldData.pois:
		var poi: Dictionary = poi_v as Dictionary
		var pp: Vector2 = poi.get("pos", Vector2.ZERO) as Vector2
		var d: float = pp.distance_to(ishaan_pos)
		if d >= RACE_DEST_MIN and d <= RACE_DEST_MAX:
			candidates.append(poi)
	if candidates.is_empty():
		for poi_v: Variant in WorldData.pois:
			var poi2: Dictionary = poi_v as Dictionary
			var pp2: Vector2 = poi2.get("pos", Vector2.ZERO) as Vector2
			if pp2.distance_to(ishaan_pos) >= 450.0:
				candidates.append(poi2)
	if not candidates.is_empty():
		var chosen: Dictionary = candidates[randi() % candidates.size()] as Dictionary
		dest = chosen.get("pos", Vector2.ZERO) as Vector2
		dest_name = String(chosen.get("name", dest_name))
	if dest == Vector2.ZERO:
		dest = ishaan_pos + Vector2(700.0, 300.0)
	var planner: RoutePlanner = RoutePlanner.new()
	var route: PackedVector2Array = planner.plan(ishaan_pos, dest)
	if route.size() < 2:
		route = PackedVector2Array([ishaan_pos, dest])
	_race_points.clear()
	var total: float = 0.0
	var since: float = 0.0
	for i in range(route.size() - 1):
		var a: Vector2 = route[i]
		var b: Vector2 = route[i + 1]
		var seg_len: float = a.distance_to(b)
		total += seg_len
		# Emit a checkpoint every RACE_CHECKPOINT_SPACING metres of route,
		# carrying the remainder across segments of any length.
		var consumed: float = 0.0
		while since + (seg_len - consumed) >= RACE_CHECKPOINT_SPACING:
			var step_d: float = RACE_CHECKPOINT_SPACING - since
			consumed += step_d
			_race_points.append(a.lerp(b, clampf(consumed / maxf(seg_len, 0.001), 0.0, 1.0)))
			since = 0.0
		since += seg_len - consumed
	if _race_points.is_empty() or _race_points[_race_points.size() - 1].distance_to(dest) > 40.0:
		_race_points.append(dest)
	else:
		_race_points[_race_points.size() - 1] = dest
	# Snap checkpoints onto the nearest road surface so every marker is
	# reachable by car (and never in water or inside a building).
	for ci in range(_race_points.size()):
		var snap_hit: Dictionary = WorldData.nearest_road(_race_points[ci], 35.0)
		if not snap_hit.is_empty():
			_race_points[ci] = snap_hit["point"] as Vector2
	_race_index = 0
	_race_dest_name = dest_name
	_race_reward = RACE_BASE_REWARD + RACE_PER_CHECKPOINT * _race_points.size()
	_race_timer = maxf(60.0, total / 13.0 * 1.7)
	_race_time_total = _race_timer
	_race_bonus = 0
	step = STEP_RACE
	_place_race_marker(_race_points[0])
	objective_changed.emit()
	notice.emit("STREET RACE · hit every checkpoint to %s before time runs out" % _race_dest_name)


func _ensure_race_marker() -> Node3D:
	if _race_marker_root != null and is_instance_valid(_race_marker_root):
		return _race_marker_root
	_race_marker_root = Node3D.new()
	_race_marker_root.name = "RaceMarker"
	var ring: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = 5.2
	torus.outer_radius = 6.4
	torus.rings = 24
	torus.ring_segments = 8
	ring.mesh = torus
	var ring_mat: StandardMaterial3D = StandardMaterial3D.new()
	ring_mat.albedo_color = Color(1.0, 0.62, 0.10)
	ring_mat.emission_enabled = true
	ring_mat.emission = Color(1.0, 0.55, 0.08)
	ring_mat.emission_energy_multiplier = 2.2
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = ring_mat
	ring.position = Vector3(0.0, 0.35, 0.0)
	_race_marker_root.add_child(ring)
	var pillar: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = 0.8
	cyl.bottom_radius = 0.8
	cyl.height = 34.0
	cyl.radial_segments = 12
	pillar.mesh = cyl
	var pil_mat: StandardMaterial3D = StandardMaterial3D.new()
	pil_mat.albedo_color = Color(1.0, 0.62, 0.10, 0.30)
	pil_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pil_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pil_mat.no_depth_test = false
	pillar.material_override = pil_mat
	pillar.position = Vector3(0.0, 17.0, 0.0)
	_race_marker_root.add_child(pillar)
	add_child(_race_marker_root)
	_race_marker_root.visible = false
	return _race_marker_root


func _place_race_marker(p: Vector2) -> void:
	var root: Node3D = _ensure_race_marker()
	root.global_position = Vector3(p.x, WorldData.driving_surface_height(p), p.y)
	root.visible = true


func _hide_race_marker() -> void:
	if _race_marker_root != null and is_instance_valid(_race_marker_root):
		_race_marker_root.visible = false


func race_checkpoint_count() -> int:
	return _race_points.size()


func race_reward_value() -> int:
	return _race_reward


func race_bonus_value() -> int:
	return _race_bonus


func current_race_point() -> Vector3:
	if _race_points.is_empty():
		return Vector3(ishaan_pos.x, 0.0, ishaan_pos.y)
	var p: Vector2 = _race_points[mini(_race_index, _race_points.size() - 1)]
	return Vector3(p.x, WorldData.driving_surface_height(p) + 0.5, p.y)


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
	return kind == "ishaan_meet" or kind == "ishaan_flavor" or kind == "ishaan_work" or kind == "parcel_pickup" or kind == "ishaan_wheelman" or kind == "wheelman_wait" or kind == "ishaan_race" or kind == "race_wait" or kind == "ishaan_taxi" or kind == "taxi_wait" or kind == "taxi_ride_wait"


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
		"ishaan_taxi":
			_start_taxi()
		"ishaan_race":
			_start_race()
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
	return step == STEP_MEET or step == STEP_ROB or step == STEP_RETURN or step == STEP_ISHAAN_MEET or step == STEP_PARCEL_PICKUP or step == STEP_PARCEL_DELIVER or step == STEP_BIG_ROB or step == STEP_BIG_RETURN or step == STEP_WHEELMAN or step == STEP_RACE or step == STEP_TAXI_PICKUP or step == STEP_TAXI_RIDE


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
		STEP_TAXI_PICKUP:
			return _taxi_pickup
		STEP_TAXI_RIDE:
			return _taxi_dropoff
		STEP_RACE:
			if _race_points.is_empty():
				return ishaan_pos
			return _race_points[mini(_race_index, _race_points.size() - 1)]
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
		STEP_TAXI_PICKUP:
			return "Taxi fare · pick up"
		STEP_TAXI_RIDE:
			return "Drop-off · %s" % _taxi_dest_name
		STEP_RACE:
			return "%s · checkpoint %d/%d" % [_race_dest_name, mini(_race_index + 1, _race_points.size()), _race_points.size()]
		STEP_PARCEL_DELIVER:
			return "GYG · Bay Street"
		STEP_BIG_ROB:
			return ("%s ($%d)" % [_rob_name, _rob_amount]) if not _rob_name.is_empty() else "Robbery shop"
		STEP_BIG_RETURN:
			return "Finn & Oscar at GYG"
	return ""


func mission_title() -> String:
	if step == STEP_RACE:
		return "STREET RACE"
	if step == STEP_WHEELMAN:
		return "WHEELMAN"
	if step >= STEP_TAXI_PICKUP:
		return "TAXI FARE"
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
		STEP_TAXI_PICKUP:
			return "Pull up kerbside at the marker to pick up your fare"
		STEP_TAXI_RIDE:
			if _taxi_timer > 0.0:
				return "Drop your fare at %s · %ds on the meter" % [_taxi_dest_name, maxi(0, int(ceil(_taxi_timer)))]
			return "Drop your fare at %s · fare docked for the wait" % _taxi_dest_name
		STEP_RACE:
			return "Hit every checkpoint to %s · %ds left" % [_race_dest_name, maxi(0, int(ceil(_race_timer)))]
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
