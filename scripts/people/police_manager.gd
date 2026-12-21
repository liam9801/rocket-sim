class_name PoliceManager
extends Node3D
## Police response for wanted levels 1-5.
##
## Dispatch is delayed so police do not appear the instant a crime happens.
## Cars spawn far away on the nearest street and drive along it toward Liam.
## They only chase directly when they can actually see him (line of sight or
## very close); when they lose sight they drive to the last place they saw him
## and search there, which lets Liam shake them off.
## A child PoliceRadio voices dispatch and officer callouts for each beat.

signal busted

const PoliceRadioScript = preload("res://scripts/core/police_radio.gd")
const MAX_CARS: int = 5
## Roadblocks at 4+ stars: one cruiser parked across Liam's road ahead.
const BLOCK_WANTED_MIN: int = 4
const BLOCK_AHEAD: float = 42.0
const BLOCK_CONVERT_DIST: float = 13.0
const BLOCK_TIMEOUT: float = 50.0
const BLOCK_COOLDOWN: float = 40.0
const CAR_BASE_SPEED: float = 12.5
const SPAWN_INTERVAL: float = 1.6
const DIRECT_RANGE: float = 48.0
const SIGHT_RANGE: float = 88.0
const SIGHT_CLOSE: float = 13.0
## Line-of-sight raycasts run at ~5 Hz per car instead of every physics tick
## (60 Hz); the last result is reused in between. Close/far range shortcuts
## in _can_see stay instant.
const SIGHT_INTERVAL: float = 0.18
const STOP_DISTANCE: float = 5.8
const BUST_DISTANCE: float = 6.5
const BUST_TIME: float = 2.6
const COP_RANGE: float = 34.0
const HELI_WANTED_MIN: int = 4
const HELI_ORBIT_R: float = 75.0
const HELI_HEIGHT: float = 48.0

var car: Car
var player: Player
var people: PedestrianManager
var wanted: int = 0
var in_vehicle: bool = true
## When Liam is inside his house, Game points dispatch at the house front.
var use_fallback: bool = false
var fallback_target: Vector2 = Vector2.ZERO
## Police radio chatter (connect `radio.radio_line` to a HUD subtitle).
var radio: PoliceRadioScript

var _cars: Array[Dictionary] = []
var sky: SkyController
var _heli: Node3D = null
var _heli_rotor: Node3D = null
var _heli_tail_rotor: Node3D = null
var _heli_spot: SpotLight3D = null
var _heli_angle: float = 0.0
var _heli_pos: Vector3 = Vector3.ZERO
var _heli_ready: bool = false
var _spawn_cd: float = 0.0
var _block_cd: float = 0.0
var _cop_cd: float = 0.0
var _bust_timer: float = 0.0
var _flash_time: float = 0.0
var _dispatch_delay: float = 0.0
var _announced_units: bool = false
var _was_seen: bool = false
var _pursuit_announced: bool = false
var _lost_timer: float = 0.0
var _lost_announced: bool = false
var _custody_hold: float = 0.0
var _gunfire_cd: float = 0.0


func _ready() -> void:
	set_physics_process(true)
	radio = PoliceRadioScript.new()
	radio.name = "Radio"
	add_child(radio)


## Feed player gunfire to the radio: officers call "shots fired" and ask for
## backup. Safe to call at any time (ignored when nobody is looking for Liam).
func notify_gunfire(pos: Vector3) -> void:
	if wanted <= 0 or radio == null or _gunfire_cd > 0.0:
		return
	_gunfire_cd = 7.0
	var place: String = _street_near(Vector2(pos.x, pos.z))
	if _cars.is_empty():
		radio.callout("dispatch_shots", place)
	else:
		radio.callout("shots", place)


func _street_near(p: Vector2) -> String:
	var hit: Dictionary = WorldData.nearest_road(p, 120.0)
	if hit.is_empty():
		return "Port Melbourne"
	var road: RoadData = hit["road"] as RoadData
	if road != null and not road.road_name.is_empty():
		return road.road_name
	return "Port Melbourne"


func set_wanted(stars: int) -> void:
	var clamped: int = clampi(stars, 0, 5)
	var previous: int = wanted
	if clamped == 0 and wanted != 0:
		var custody: bool = _custody_hold > 0.0
		clear_all()
		if not custody and radio != null:
			radio.callout("stand_down")
	wanted = clamped
	if clamped > 0:
		for entry: Dictionary in _cars:
			entry["speed"] = chase_speed_for(clamped)
	if radio == null or clamped == previous:
		return
	var place: String = _street_near(_target_pos())
	if clamped > previous and clamped > 0:
		if previous == 0:
			radio.callout("wanted", place)
		elif clamped >= 3 and previous < 3:
			radio.callout("backup", place)
	elif clamped < previous and clamped > 0:
		radio.callout("star_down", place)


## Star-based escalation: more backup cars, faster arrivals, a longer
## direct-chase leash and quicker cars as the wanted level climbs.
func desired_cars() -> int:
	return clampi(wanted + (1 if wanted >= 4 else 0), 0, MAX_CARS + 1)


func spawn_interval_for(stars: int) -> float:
	return SPAWN_INTERVAL * lerpf(1.15, 0.55, clampf(float(maxi(stars - 1, 0)) / 4.0, 0.0, 1.0))


func direct_range_for(stars: int) -> float:
	return DIRECT_RANGE + float(maxi(stars - 1, 0)) * 6.0


func chase_speed_for(stars: int) -> float:
	return CAR_BASE_SPEED + float(maxi(stars, 0)) * 1.05 + float(maxi(stars - 1, 0)) * 0.8


func set_dispatch_delay(seconds: float) -> void:
	_dispatch_delay = maxf(_dispatch_delay, seconds)


func add_dispatch_delay(seconds: float) -> void:
	_dispatch_delay = maxf(_dispatch_delay, seconds)


func dispatch_delay_left() -> float:
	return maxf(0.0, _dispatch_delay)


func clear_all() -> void:
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_cars.clear()
	_bust_timer = 0.0
	_cop_cd = 0.0
	_dispatch_delay = 0.0
	_announced_units = false
	_was_seen = false
	_pursuit_announced = false
	_lost_timer = 0.0
	_lost_announced = false
	if people != null:
		people.clear_cops()


func _target_pos() -> Vector2:
	if car == null:
		return Vector2.ZERO
	if use_fallback:
		return fallback_target
	if not in_vehicle and player != null and player.active_on_foot:
		return Vector2(player.global_position.x, player.global_position.z)
	return Vector2(car.global_position.x, car.global_position.z)


func _physics_process(delta: float) -> void:
	if car == null or player == null:
		return
	_flash_time += delta
	_spawn_cd = maxf(0.0, _spawn_cd - delta)
	_block_cd = maxf(0.0, _block_cd - delta)
	_cop_cd = maxf(0.0, _cop_cd - delta)
	_custody_hold = maxf(0.0, _custody_hold - delta)
	_gunfire_cd = maxf(0.0, _gunfire_cd - delta)
	if wanted <= 0:
		if not _cars.is_empty():
			clear_all()
		return
	if _dispatch_delay > 0.0:
		_dispatch_delay = maxf(0.0, _dispatch_delay - delta)
	if _dispatch_delay <= 0.0 and _block_cd <= 0.0:
		_try_place_roadblock()
	if _dispatch_delay <= 0.0 and _cars.size() < desired_cars() and _spawn_cd <= 0.0:
		if _spawn_car():
			_spawn_cd = spawn_interval_for(wanted)
			if not _announced_units:
				_announced_units = true
				if radio != null:
					radio.callout("unit_arriving", _street_near(_target_pos()))

	var target_pos: Vector2 = _target_pos()
	var nearest_dist: float = 99999.0
	var nearest_node: Node3D = null
	var seen_count: int = 0
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var cop_pos2: Vector2 = Vector2(node.global_position.x, node.global_position.z)
		var cop_dist: float = cop_pos2.distance_to(target_pos)
		entry["see_t"] = maxf(0.0, float(entry.get("see_t", 0.0)) - delta)
		var sees: bool = false
		if cop_dist < SIGHT_CLOSE:
			sees = true
		elif cop_dist > SIGHT_RANGE:
			sees = false
		elif float(entry["see_t"]) > 0.0:
			sees = bool(entry.get("sees", false))
		else:
			sees = _can_see(node, target_pos)
			entry["see_t"] = SIGHT_INTERVAL
		entry["sees"] = sees
		if sees:
			entry["last_seen"] = target_pos
			entry["lost_time"] = 0.0
			seen_count += 1
		else:
			entry["lost_time"] = float(entry["lost_time"]) + delta
		_update_car(entry, delta, target_pos)
		_update_lights(entry)
		var d: float = Vector2(node.global_position.x, node.global_position.z).distance_to(target_pos)
		if d < nearest_dist:
			nearest_dist = d
			nearest_node = node

	# radio: sighting, pursuit, and lost-suspect search callouts
	if radio != null:
		if seen_count > 0:
			_lost_timer = 0.0
			_lost_announced = false
			if not _was_seen:
				_was_seen = true
				var place: String = _street_near(target_pos)
				if in_vehicle:
					radio.callout("sight_vehicle", place)
				else:
					radio.callout("sight_foot", place)
			if not _pursuit_announced and nearest_mode(Vector3(target_pos.x, 0.0, target_pos.y)) == "direct":
				_pursuit_announced = true
				radio.callout("pursuit" if in_vehicle else "pursuit_foot")
		else:
			_was_seen = false
			_lost_timer += delta
			if _lost_timer >= 3.0 and not _lost_announced and not _cars.is_empty():
				_lost_announced = true
				_pursuit_announced = false
				radio.callout("search", _street_near(target_pos))

	# officers on foot when Liam is on foot and a police car is close / sees him
	if player.active_on_foot and not in_vehicle and nearest_node != null and people != null:
		var can_dismount: bool = seen_count > 0 or nearest_dist < 26.0
		if can_dismount and _cop_cd <= 0.0 and nearest_dist < COP_RANGE and people.cop_count() < mini(2 + wanted, 6):
			var side: Vector3 = nearest_node.global_transform.basis.x
			var spawn_pos: Vector3 = nearest_node.global_position + side * 1.5 - nearest_node.global_transform.basis.z * 0.6
			spawn_pos.y = WorldData.driving_surface_height(Vector2(spawn_pos.x, spawn_pos.z))
			if people.spawn_cop(spawn_pos, wanted):
				_cop_cd = 2.4

	# busted: stationary in a car while police are right beside Liam
	if in_vehicle and wanted > 0:
		if car.speed_kmh < 3.0 and nearest_dist < BUST_DISTANCE and (seen_count > 0 or nearest_dist < 12.0):
			_bust_timer += delta
			if _bust_timer >= BUST_TIME:
				_bust_timer = 0.0
				_custody_hold = 3.5
				if radio != null:
					radio.callout("custody")
				busted.emit()
		else:
			_bust_timer = maxf(0.0, _bust_timer - delta * 2.0)


func _can_see(node: Node3D, target_pos: Vector2) -> bool:
	var cop_pos: Vector2 = Vector2(node.global_position.x, node.global_position.z)
	var flat_dist: float = cop_pos.distance_to(target_pos)
	if flat_dist > SIGHT_RANGE:
		return false
	if flat_dist < SIGHT_CLOSE:
		return true
	var from: Vector3 = Vector3(node.global_position.x, node.global_position.y + 1.6, node.global_position.z)
	var to: Vector3 = Vector3(target_pos.x, WorldData.driving_surface_height(target_pos) + 1.45, target_pos.y)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	if in_vehicle and car != null:
		var exclude: Array[RID] = [car.get_rid()]
		query.exclude = exclude
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var hit_pos: Vector3 = hit["position"] as Vector3
	var hit_dist: float = Vector2(hit_pos.x, hit_pos.z).distance_to(cop_pos)
	return hit_dist >= flat_dist - 1.8


## Park one cruiser across Liam's road ahead at 4+ stars. It stays put
## (flashing lights, collider and all) until he gets close, then pulls out
## into the chase — a block to swerve around, not a wall to get stuck on.
func _try_place_roadblock() -> bool:
	if wanted < BLOCK_WANTED_MIN or _block_cd > 0.0:
		return false
	if not in_vehicle or car == null or _cars.size() >= desired_cars():
		return false
	for existing: Dictionary in _cars:
		if String(existing.get("mode", "")) == "block":
			return false
	var origin: Vector2 = _target_pos()
	var hit: Dictionary = WorldData.nearest_road(origin, 30.0)
	if hit.is_empty():
		return false
	var road: RoadData = hit["road"] as RoadData
	if road == null or road.is_bridge or not road.is_drivable() or road.length < 90.0:
		return false
	var off0: float = float(hit["offset"])
	var road_dir: Vector2 = road.direction_at_offset(off0)
	# Liam's travel direction along this road (velocity, else car facing).
	var heading: Vector2 = Vector2(car.linear_velocity.x, car.linear_velocity.z)
	if heading.length() < 1.5:
		var fwd: Vector3 = -car.global_transform.basis.z
		heading = Vector2(fwd.x, fwd.z)
	if heading.length_squared() < 0.01:
		return false
	heading = heading.normalized()
	var travel: float = 1.0 if heading.dot(road_dir) >= 0.0 else -1.0
	var ahead_off: float = clampf(off0 + travel * BLOCK_AHEAD, 3.0, road.length - 3.0)
	if absf(ahead_off - off0) < 22.0:
		return false  # road ends too soon ahead: no room for a block
	var point: Vector2 = road.point_at_offset(ahead_off)
	if WorldData.is_water(point):
		return false
	var built: Dictionary = _build_police_car()
	var node: Node3D = built["root"] as Node3D
	add_child(node)
	var travel_dir: Vector2 = road.direction_at_offset(ahead_off) * travel
	var block_yaw: float = atan2(-travel_dir.x, -travel_dir.y) + PI * 0.5
	node.global_position = Vector3(point.x, WorldData.driving_surface_height(point), point.y)
	node.rotation.y = block_yaw
	var entry: Dictionary = {
		"node": node, "road": road, "index": int(WorldData.roads.find(road)), "offset": ahead_off,
		"dir": travel,
		"speed": chase_speed_for(wanted),
		"yaw": block_yaw, "mode": "block",
		"last_seen": origin, "lost_time": 0.0, "sees": true, "search_timer": 0.0,
		"see_t": randf() * SIGHT_INTERVAL, "block_t": 0.0,
		"red": built["red"], "blue": built["blue"],
		"phase": randf() * 0.2,
	}
	_cars.append(entry)
	_block_cd = BLOCK_COOLDOWN
	if radio != null:
		radio.callout("roadblock", _street_near(point))
	return true


func _spawn_car() -> bool:
	var origin: Vector2 = _target_pos()
	var candidates: Array[int] = WorldData.roads_in_radius(origin, 340.0, 1400)
	if candidates.is_empty():
		return false
	var shortlist: Array[Dictionary] = []
	for idx: int in candidates:
		var road: RoadData = WorldData.roads[idx]
		if not road.is_drivable() or road.is_bridge or road.road_class > 6 or road.length < 24.0:
			continue
		var hit: Dictionary = road.closest_point(origin)
		var off0: float = clampf(float(hit["offset"]), 4.0, road.length - 4.0)
		var p0: Vector2 = road.point_at_offset(off0)
		var pd: float = p0.distance_to(origin)
		# Arrive from 140-280 m away, never right next to the player.
		if pd < 105.0 or pd > 340.0 or WorldData.is_water(p0):
			continue
		var want: float = randf_range(140.0, 270.0)
		shortlist.append({"idx": idx, "road": road, "score": absf(pd - want), "offset": off0})
	if shortlist.is_empty():
		return false
	shortlist.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	var top: int = mini(shortlist.size(), 8)
	for _attempt in range(40):
		var info: Dictionary = shortlist[randi() % top]
		var road: RoadData = info["road"] as RoadData
		var off0: float = float(info["offset"])
		# Give the car a run-up along the road toward the side nearest Liam.
		var run_up: float = randf_range(15.0, 55.0)
		var lo_off: float = maxf(4.0, off0 - run_up)
		var hi_off: float = minf(road.length - 4.0, off0 + run_up)
		var p_lo: Vector2 = road.point_at_offset(lo_off)
		var p_hi: Vector2 = road.point_at_offset(hi_off)
		var spawn_off: float = lo_off
		var dir: float = 1.0
		if p_hi.distance_to(origin) > p_lo.distance_to(origin):
			spawn_off = hi_off
			dir = -1.0
		var point: Vector2 = road.point_at_offset(spawn_off)
		if WorldData.is_water(point):
			continue
		var spawn_dist: float = point.distance_to(origin)
		if spawn_dist < 100.0:
			continue
		var occupied: bool = false
		for entry: Dictionary in _cars:
			var other: Node3D = entry["node"] as Node3D
			if is_instance_valid(other) and Vector2(other.global_position.x, other.global_position.z).distance_to(point) < 16.0:
				occupied = true
				break
		if occupied:
			continue
		var built: Dictionary = _build_police_car()
		var node: Node3D = built["root"] as Node3D
		add_child(node)
		var entry: Dictionary = {
			"node": node, "road": road, "index": int(info["idx"]), "offset": spawn_off,
			"dir": dir,
			"speed": chase_speed_for(wanted),
			"yaw": 0.0, "mode": "road",
			"last_seen": origin, "lost_time": 0.0, "sees": false, "search_timer": 0.0,
			"see_t": randf() * SIGHT_INTERVAL,
			"red": built["red"], "blue": built["blue"],
			"phase": randf() * 0.2,
		}
		_cars.append(entry)
		_place_road(entry, true)
		return true
	return false


func _place_road(entry: Dictionary, snap: bool = false) -> void:
	var node: Node3D = entry["node"] as Node3D
	if not is_instance_valid(node):
		return
	var road: RoadData = entry["road"] as RoadData
	var offset: float = clampf(float(entry["offset"]), 0.0, road.length)
	var point: Vector2 = road.point_at_offset(offset)
	var dir: Vector2 = road.direction_at_offset(offset) * signf(float(entry["dir"]))
	var target_yaw: float = atan2(-dir.x, -dir.y)
	if snap:
		entry["yaw"] = target_yaw
	else:
		entry["yaw"] = lerp_angle(float(entry["yaw"]), target_yaw, 0.18)
	node.global_position = Vector3(point.x, WorldData.driving_surface_height(point), point.y)
	node.rotation.y = float(entry["yaw"])


func _drive_road(entry: Dictionary, delta: float, target_pos: Vector2) -> void:
	# keep driving along this road toward Liam; turn around at the road ends
	var road: RoadData = entry["road"] as RoadData
	var direction: float = float(entry["dir"])
	var hit: Dictionary = road.closest_point(target_pos)
	var desired_dir: float = 1.0 if float(hit["offset"]) >= float(entry["offset"]) else -1.0
	if absf(float(hit["offset"]) - float(entry["offset"])) > 8.0 and direction != desired_dir:
		# turn around toward the player's side of the road
		entry["dir"] = desired_dir
		direction = desired_dir
	var offset: float = float(entry["offset"]) + direction * float(entry["speed"]) * delta
	if offset > road.length - 1.0 or offset < 1.0:
		direction = -direction
		entry["dir"] = direction
		offset = clampf(offset, 1.0, road.length - 1.0)
	entry["offset"] = offset
	_place_road(entry)


func _attach_road(entry: Dictionary, anchor: Vector2) -> void:
	var pos: Vector2 = Vector2((entry["node"] as Node3D).global_position.x, (entry["node"] as Node3D).global_position.z)
	var hit: Dictionary = WorldData.nearest_road(pos, 60.0)
	if hit.is_empty():
		hit = WorldData.nearest_road(anchor, 120.0)
	if hit.is_empty():
		return
	var road: RoadData = hit["road"] as RoadData
	if not road.is_drivable() or road.is_bridge or road.road_class > 6:
		return
	var idx: int = WorldData.roads.find(road)
	if idx < 0:
		return
	var off: float = clampf(float(hit["offset"]), 2.0, road.length - 2.0)
	var t_hit: Dictionary = road.closest_point(anchor)
	entry["road"] = road
	entry["index"] = idx
	entry["offset"] = off
	entry["dir"] = 1.0 if float(t_hit["offset"]) >= off else -1.0
	entry["mode"] = "road"
	_place_road(entry, true)


## Roadblock cruiser: stay parked across the road until Liam closes in,
## then pull out and join the chase on the road graph.
func _update_block(entry: Dictionary, delta: float, target_pos: Vector2) -> void:
	var node: Node3D = entry["node"] as Node3D
	if not is_instance_valid(node):
		return
	entry["block_t"] = float(entry.get("block_t", 0.0)) + delta
	var pos2: Vector2 = Vector2(node.global_position.x, node.global_position.z)
	var dist: float = pos2.distance_to(target_pos)
	if dist < BLOCK_CONVERT_DIST or float(entry["block_t"]) > BLOCK_TIMEOUT or wanted < BLOCK_WANTED_MIN or dist > 170.0:
		entry["mode"] = "road"
		entry["speed"] = chase_speed_for(wanted)
		_attach_road(entry, target_pos)


func _update_car(entry: Dictionary, delta: float, target_pos: Vector2) -> void:
	var node: Node3D = entry["node"] as Node3D
	if not is_instance_valid(node):
		return
	var pos2: Vector2 = Vector2(node.global_position.x, node.global_position.z)
	var dist: float = pos2.distance_to(target_pos)
	var sees: bool = bool(entry["sees"])
	var lost_time: float = float(entry["lost_time"])
	var last_seen: Vector2 = entry["last_seen"] as Vector2
	var mode: String = String(entry["mode"])

	if mode == "block":
		_update_block(entry, delta, target_pos)
		return

	if mode == "search":
		# stop at the last known spot and scan around
		entry["search_timer"] = float(entry["search_timer"]) - delta
		if sees:
			entry["mode"] = "direct"
			return
		entry["yaw"] = float(entry["yaw"]) + 0.85 * delta
		node.rotation.y = float(entry["yaw"])
		if float(entry["search_timer"]) <= 0.0:
			_attach_road(entry, last_seen)
		return

	if mode == "road":
		if dist < direct_range_for(wanted) and (sees or lost_time < 1.2):
			entry["mode"] = "direct"
		elif not sees and dist < 14.0:
			entry["mode"] = "search"
			entry["search_timer"] = 5.0
		else:
			_drive_road(entry, delta, target_pos if sees else last_seen)
			return

	# direct pursuit only while Liam is in sight; otherwise head to last seen
	var goal: Vector2 = target_pos if sees else last_seen
	var to_goal: Vector2 = goal - pos2
	var goal_dist: float = to_goal.length()
	if not sees and goal_dist < 7.5:
		entry["mode"] = "search"
		entry["search_timer"] = 5.5
		return
	if not sees and lost_time > 5.0:
		_attach_road(entry, last_seen)
		return
	if dist > 96.0:
		_attach_road(entry, last_seen)
		return
	if goal_dist > STOP_DISTANCE:
		var dir2: Vector2 = to_goal / maxf(goal_dist, 0.001)
		var next: Vector2 = pos2 + dir2 * float(entry["speed"]) * 0.82 * delta
		if WorldData.is_water(next):
			return
		var target_yaw: float = atan2(-dir2.x, -dir2.y)
		entry["yaw"] = lerp_angle(float(entry["yaw"]), target_yaw, clampf(6.0 * delta, 0.0, 1.0))
		node.global_position = Vector3(next.x, WorldData.driving_surface_height(next), next.y)
		node.rotation.y = float(entry["yaw"])
	else:
		var face: Vector2 = goal - pos2
		if face.length_squared() > 0.05:
			var target_yaw2: float = atan2(-face.x, -face.y)
			entry["yaw"] = lerp_angle(float(entry["yaw"]), target_yaw2, clampf(3.0 * delta, 0.0, 1.0))
			node.rotation.y = float(entry["yaw"])


## Police car positions on the ground plane, for the minimap blips.
func car_positions_2d() -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for entry: Dictionary in _cars:
		var node: Node3D = entry.get("node", null) as Node3D
		if node != null and is_instance_valid(node):
			pts.append(Vector2(node.global_position.x, node.global_position.z))
	return pts


func _process(delta: float) -> void:
	_update_heli(delta)


## Police helicopter at four stars and over: lazy-built once, it orbits
## Liam with a night searchlight. Presence only — the ground cars chase.
func _update_heli(delta: float) -> void:
	if player == null or car == null:
		return
	if _heli == null:
		_heli = _build_heli()
		add_child(_heli)
		if _heli_spot == null:
			_heli_spot = SpotLight3D.new()
			_heli_spot.spot_range = 150.0
			_heli_spot.spot_angle = 17.0
			_heli_spot.light_energy = 0.0
			add_child(_heli_spot)
	_heli.visible = heli_active()
	if not _heli.visible:
		return
	_heli_angle += delta * 0.22
	if _heli_rotor != null:
		_heli_rotor.rotation.y += delta * 28.0
	if _heli_tail_rotor != null:
		_heli_tail_rotor.rotation.x += delta * 40.0
	var pp: Vector3 = car.global_position
	if not in_vehicle and player.active_on_foot:
		pp = player.global_position
	var target: Vector3 = pp + Vector3(cos(_heli_angle) * HELI_ORBIT_R, HELI_HEIGHT + sin(_heli_angle * 1.7) * 3.0, sin(_heli_angle) * HELI_ORBIT_R)
	if not _heli_ready:
		_heli_pos = target
		_heli_ready = true
	_heli_pos = _heli_pos.lerp(target, 1.0 - exp(-0.7 * delta))
	_heli.global_position = _heli_pos
	var dir2: Vector2 = Vector2(-sin(_heli_angle), cos(_heli_angle))
	_heli.rotation = Vector3(0.06, atan2(-dir2.x, -dir2.y), 0.16)
	if _heli_spot != null:
		var night: float = sky.night_factor if sky != null and is_instance_valid(sky) else 0.0
		_heli_spot.light_energy = 5.0 * night
		if night > 0.02:
			_heli_spot.global_position = _heli.global_transform * Vector3(0.0, -1.4, -2.0)
			_heli_spot.look_at(pp + Vector3(0.0, 1.0, 0.0), Vector3.UP)


func _build_heli() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "PoliceHeli"
	var white: Color = Color(0.90, 0.91, 0.93)
	var blue: Color = Color(0.07, 0.19, 0.62)
	var glass: Color = Color(0.08, 0.13, 0.18)
	var dark: Color = Color(0.05, 0.05, 0.055)
	var kit: MeshKit = MeshKit.new()
	# cabin and cockpit
	kit.box(Vector3(2.00, 1.70, 5.20), Vector3(0.0, 0.0, 0.0), white)
	kit.box(Vector3(1.82, 1.05, 1.70), Vector3(0.0, 0.18, -2.15), glass)
	kit.box(Vector3(2.04, 0.42, 5.24), Vector3(0.0, -0.45, 0.0), blue)
	# engine deck and mast
	kit.box(Vector3(1.60, 0.50, 2.60), Vector3(0.0, 1.05, 0.60), dark)
	kit.cylinder(0.12, 0.55, Vector3(0.0, 1.50, 0.40), dark, 8)
	# tail boom, fin and stabiliser
	kit.box(Vector3(0.55, 0.62, 4.60), Vector3(0.0, 0.38, 4.40), white)
	kit.box(Vector3(0.12, 1.35, 0.95), Vector3(0.0, 0.72, 6.55), blue)
	kit.box(Vector3(2.20, 0.08, 0.70), Vector3(0.0, 0.48, 5.60), white)
	kit.box(Vector3(0.16, 0.16, 0.16), Vector3(0.0, 1.48, 6.55), Color(0.95, 0.15, 0.10))
	# skids and struts
	for sx: float in [-0.95, 0.95]:
		kit.cylinder(0.07, 3.60, Vector3(sx, -1.38, 0.0), dark, 8, Vector3(PI * 0.5, 0.0, 0.0))
		for sz: float in [-1.30, 1.30]:
			kit.box(Vector3(0.08, 0.62, 0.08), Vector3(sx, -1.05, sz), dark)
	# searchlight housing under the nose
	kit.cylinder(0.22, 0.30, Vector3(0.0, -1.05, -1.90), dark, 10)
	kit.commit(root, 0.42, 0.18, true, "HeliMesh")
	# main rotor on its own pivot so it can spin
	_heli_rotor = Node3D.new()
	_heli_rotor.name = "Rotor"
	_heli_rotor.position = Vector3(0.0, 1.78, 0.40)
	root.add_child(_heli_rotor)
	var rkit: MeshKit = MeshKit.new()
	rkit.box(Vector3(7.80, 0.04, 0.30), Vector3.ZERO, dark)
	rkit.box(Vector3(0.30, 0.04, 7.80), Vector3.ZERO, dark)
	rkit.commit(_heli_rotor, 0.42, 0.18, false, "RotorMesh")
	# tail rotor pivot
	_heli_tail_rotor = Node3D.new()
	_heli_tail_rotor.name = "TailRotor"
	_heli_tail_rotor.position = Vector3(0.16, 0.72, 6.55)
	root.add_child(_heli_tail_rotor)
	var tkit: MeshKit = MeshKit.new()
	tkit.box(Vector3(0.04, 1.55, 0.14), Vector3.ZERO, dark)
	tkit.box(Vector3(0.04, 0.14, 1.55), Vector3.ZERO, dark)
	tkit.commit(_heli_tail_rotor, 0.42, 0.18, false, "TailRotorMesh")
	return root


func _update_lights(entry: Dictionary) -> void:
	var red: StandardMaterial3D = entry["red"] as StandardMaterial3D
	var blue: StandardMaterial3D = entry["blue"] as StandardMaterial3D
	if red == null or blue == null:
		return
	var phase: float = fmod(_flash_time + float(entry["phase"]), 0.46)
	var red_on: bool = phase < 0.20
	var blue_on: bool = phase >= 0.23 and phase < 0.43
	red.emission_energy_multiplier = 7.5 if red_on else 0.25
	blue.emission_energy_multiplier = 7.5 if blue_on else 0.25


func _build_police_car() -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "PoliceCar"
	var kit: MeshKit = MeshKit.new()
	var white: Color = Color(0.93, 0.94, 0.96)
	var blue: Color = Color(0.07, 0.19, 0.62)
	var glass: Color = Color(0.08, 0.13, 0.18)
	var dark: Color = Color(0.035, 0.035, 0.04)
	var head: Color = Color(1.0, 0.97, 0.85)
	var tail: Color = Color(0.75, 0.05, 0.05)

	# body, bonnet and boot
	kit.box(Vector3(1.84, 0.58, 4.36), Vector3(0.0, 0.70, 0.0), white)
	kit.box(Vector3(1.80, 0.16, 3.9), Vector3(0.0, 1.00, 0.0), white)
	# blue side stripes and boot stripe
	kit.box(Vector3(0.035, 0.24, 3.2), Vector3(-0.93, 0.70, 0.0), blue)
	kit.box(Vector3(0.035, 0.24, 3.2), Vector3(0.93, 0.70, 0.0), blue)
	kit.box(Vector3(1.2, 0.20, 0.04), Vector3(0.0, 0.76, 2.19), blue)
	# cabin and glass
	kit.box(Vector3(1.56, 0.56, 2.05), Vector3(0.0, 1.34, 0.08), white)
	kit.box(Vector3(1.60, 0.40, 1.35), Vector3(0.0, 1.38, 0.08), glass)
	kit.box(Vector3(1.42, 0.40, 0.06), Vector3(0.0, 1.38, -0.96), glass)
	kit.box(Vector3(1.42, 0.40, 0.06), Vector3(0.0, 1.38, 1.12), glass)
	# bumpers and bull bar
	kit.box(Vector3(1.88, 0.24, 0.22), Vector3(0.0, 0.46, -2.24), dark)
	kit.box(Vector3(1.88, 0.24, 0.22), Vector3(0.0, 0.46, 2.24), dark)
	kit.box(Vector3(1.10, 0.42, 0.08), Vector3(0.0, 0.62, -2.38), dark)
	# lights
	kit.box(Vector3(0.42, 0.14, 0.05), Vector3(-0.62, 0.78, -2.19), head)
	kit.box(Vector3(0.42, 0.14, 0.05), Vector3(0.62, 0.78, -2.19), head)
	kit.box(Vector3(0.42, 0.13, 0.05), Vector3(-0.62, 0.80, 2.19), tail)
	kit.box(Vector3(0.42, 0.13, 0.05), Vector3(0.62, 0.80, 2.19), tail)
	# wheels
	for wx: float in [-0.86, 0.86]:
		for wz: float in [-1.38, 1.42]:
			kit.cylinder(0.36, 0.24, Vector3(wx, 0.36, wz), dark, 12, Vector3(0.0, 0.0, PI * 0.5))
	# light bar base
	kit.box(Vector3(1.14, 0.06, 0.28), Vector3(0.0, 1.64, 0.05), dark)
	kit.commit(root, 0.48, 0.10, true, "PoliceBodyMesh")

	# Flashing red / blue lamps stay separate so their materials can pulse.
	var red: StandardMaterial3D = StandardMaterial3D.new()
	red.albedo_color = Color(0.75, 0.06, 0.06)
	red.emission_enabled = true
	red.emission = Color(1.0, 0.08, 0.08)
	red.emission_energy_multiplier = 0.25
	var blue_light: StandardMaterial3D = StandardMaterial3D.new()
	blue_light.albedo_color = Color(0.06, 0.16, 0.75)
	blue_light.emission_enabled = true
	blue_light.emission = Color(0.1, 0.3, 1.0)
	blue_light.emission_energy_multiplier = 0.25
	for side: float in [-1.0, 1.0]:
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var lamp_mesh: BoxMesh = BoxMesh.new()
		lamp_mesh.size = Vector3(0.48, 0.13, 0.25)
		lamp.mesh = lamp_mesh
		lamp.position = Vector3(0.29 * side, 1.73, 0.05)
		lamp.material_override = red if side < 0.0 else blue_light
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(lamp)

	# siren audio (looping wail, 3D positional)
	var siren: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	siren.name = "Siren"
	siren.stream = Sfx.stream("siren")
	siren.volume_db = -5.0
	siren.unit_size = 9.0
	siren.max_distance = 170.0
	siren.autoplay = true
	root.add_child(siren)

	# physical collider so Liam's car can hit police cars
	var body: AnimatableBody3D = AnimatableBody3D.new()
	body.name = "Collider"
	body.collision_layer = 1
	body.collision_mask = 0
	body.sync_to_physics = false
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.86, 1.5, 4.4)
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(0.0, 0.85, 0.0)
	body.add_child(cs)
	root.add_child(body)
	return {"root": root, "red": red, "blue": blue_light}


## Index of a police car Liam is standing next to, or -1.
func steal_candidate(pos: Vector3) -> int:
	var best: int = -1
	var best_score: float = 999.0
	for i in range(_cars.size()):
		var entry: Dictionary = _cars[i]
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var local: Vector3 = node.global_transform.affine_inverse() * pos
		if absf(local.x) <= 1.95 and absf(local.z) <= 3.6:
			var score: float = Vector2(maxf(absf(local.x) - 0.95, 0.0), maxf(absf(local.z) - 2.1, 0.0)).length()
			if score < best_score:
				best_score = score
				best = i
	return best


func steal_car(index: int) -> Dictionary:
	if index < 0 or index >= _cars.size():
		return {}
	var entry: Dictionary = _cars[index]
	var node: Node3D = entry["node"] as Node3D
	if not is_instance_valid(node):
		_cars.remove_at(index)
		return {}
	var tf: Transform3D = node.global_transform
	tf.origin.y += 0.10
	_cars.remove_at(index)
	node.queue_free()
	return {"transform": tf, "paint": Color(0.93, 0.94, 0.96), "handling_profile": 4}


func active_count() -> int:
	return _cars.size()


func any_sees() -> bool:
	if _ground_sees():
		return true
	return heli_sees()


func _ground_sees() -> bool:
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node) and bool(entry["sees"]):
			return true
	return false


## The helicopter is up at four stars and over.
func heli_active() -> bool:
	return wanted >= HELI_WANTED_MIN


## From the air only a moving target reads clearly: driving fast keeps
## the search hot, parking up in a side street breaks it.
func heli_sees() -> bool:
	if not heli_active():
		return false
	return _player_speed() > 12.0


func _player_speed() -> float:
	if in_vehicle and car != null and is_instance_valid(car):
		return car.linear_velocity.length()
	if player != null and is_instance_valid(player):
		return player.velocity.length()
	return 0.0


func nearest_distance(pos: Vector3) -> float:
	var best: float = 99999.0
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		best = minf(best, node.global_position.distance_to(pos))
	return best


func nearest_mode(pos: Vector3) -> String:
	var best: float = 99999.0
	var mode: String = ""
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var d: float = node.global_position.distance_to(pos)
		if d < best:
			best = d
			mode = String(entry["mode"])
	return mode


func car_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node):
			out.append(Vector2(node.global_position.x, node.global_position.z))
	return out
