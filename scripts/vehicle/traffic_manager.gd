class_name TrafficManager
extends Node3D
## Ambient traffic: cars cruise the real street graph near the player, turning at
## junctions, keeping left (Australian rules) and following each other. Each car
## is one merged mesh (one draw call) with a visible driver (and often a
## passenger). Traffic brakes and swerves to dodge Liam's car, and gets knocked
## spinning when he actually hits it.

signal crashed(strength: float)

const LOW_CARS: int = 6
const HIGH_CARS: int = 10
const MAX_CARS: int = HIGH_CARS
const CULL_DISTANCE: float = 900.0
## Cars farther than this from the player are replaced by fresh ones ahead, so
## the same cars stay around Liam instead of drifting off across the map.
const RECYCLE_DISTANCE: float = 330.0
const SPAWN_RADIUS: float = 420.0
## Roads are collected in a radius around the player, then a weighted pick
## chooses where a car appears: mostly on the road ahead when Liam is driving.
const SPAWN_SCAN_RADIUS: float = 300.0
const SPAWN_MIN_DIST: float = 34.0
const SPAWN_MAX_DIST: float = 270.0
const SPAWN_AHEAD_MIN: float = 55.0
const SPAWN_AHEAD_MAX: float = 215.0
## Never spawn a car closer than this to another traffic car.
const SPAWN_CLEARANCE: float = 13.0
## Same-lane following: look this far ahead (metres) and keep this gap.
const FOLLOW_GAP: float = 8.5
const FOLLOW_LANE_WIDTH: float = 1.7

const SHIRTS: Array[Color] = [
	Color(0.16, 0.20, 0.28), Color(0.38, 0.12, 0.12), Color(0.14, 0.28, 0.20),
	Color(0.48, 0.44, 0.36), Color(0.20, 0.20, 0.22), Color(0.56, 0.34, 0.12),
]
const SKIN_TONES: Array[Color] = [
	Color(0.78, 0.58, 0.46), Color(0.66, 0.46, 0.34), Color(0.88, 0.69, 0.56),
	Color(0.52, 0.35, 0.25),
]

const PAINTS: Array[Color] = [
	Color(0.82, 0.82, 0.84),
	Color(0.10, 0.11, 0.13),
	Color(0.55, 0.57, 0.60),
	Color(0.42, 0.08, 0.10),
	Color(0.10, 0.22, 0.42),
	Color(0.72, 0.70, 0.64),
	Color(0.85, 0.72, 0.12),
	Color(0.92, 0.92, 0.90),
	Color(0.16, 0.30, 0.22),
	Color(0.60, 0.32, 0.12),
	Color(0.24, 0.25, 0.28),
	Color(0.48, 0.66, 0.78),
]

var target: Node3D
var player_car: Car
var max_cars: int = MAX_CARS

var _cars: Array[Dictionary] = []
var _spawn_timer: float = 0.0
var _debug: bool = false
var _debug_timer: float = 0.0
var _spawn_attempts: int = 0
var _spawn_fails: int = 0
var _recycled: int = 0
var _junction_turns: int = 0
var _u_turns: int = 0


func _ready() -> void:
	_debug = "--trafficdebug" in OS.get_cmdline_user_args() or "--trafficdebug" in OS.get_cmdline_args()


## Cheap snapshot of the ambient traffic, used by probes and tests.
func debug_stats() -> Dictionary:
	var origin_pos: Vector3 = target.global_position if target != null and is_instance_valid(target) else Vector3.ZERO
	var origin: Vector2 = Vector2(origin_pos.x, origin_pos.z)
	var moving: int = 0
	var near_30: int = 0
	var near_120: int = 0
	var on_road: int = 0
	var oneway_bad: int = 0
	var speed_sum: float = 0.0
	var max_stuck: float = 0.0
	var max_dist: float = 0.0
	for entry: Dictionary in _cars:
		var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
		if not is_instance_valid(body):
			continue
		var p: Vector2 = Vector2(body.global_position.x, body.global_position.z)
		var d: float = p.distance_to(origin)
		var sp: float = float(entry.get("cur_speed", 0.0))
		if sp > 1.0:
			moving += 1
		if d <= 30.0:
			near_30 += 1
		if d <= 120.0:
			near_120 += 1
		max_dist = maxf(max_dist, d)
		max_stuck = maxf(max_stuck, float(entry.get("stuck_time", 0.0)))
		speed_sum += sp
		var road: RoadData = entry["road"] as RoadData
		var cp: Dictionary = road.closest_point(p)
		if float(cp["distance"]) <= maxf(road.width * 0.5 + 2.5, 5.0):
			on_road += 1
		if road.oneway and float(entry["dir"]) < 0.0:
			oneway_bad += 1
	return {
		"cars": _cars.size(),
		"moving": moving,
		"near_30m": near_30,
		"near_120m": near_120,
		"avg_speed": speed_sum / float(maxi(_cars.size(), 1)),
		"max_stuck_time": max_stuck,
		"max_dist": max_dist,
		"valid_on_road": on_road,
		"oneway_bad": oneway_bad,
		"spawn_attempts": _spawn_attempts,
		"spawn_fails": _spawn_fails,
		"recycled": _recycled,
		"junction_turns": _junction_turns,
		"u_turns": _u_turns,
	}


## World position of a traffic car. AnimatableBody3D with sync_to_physics only
## moves on the next physics step, so body.global_position lags behind a
## transform set in _process. Keep the placed point ourselves for logic.
func _entry_pos(entry: Dictionary) -> Vector2:
	if entry.has("world_pos"):
		return entry["world_pos"] as Vector2
	var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
	if is_instance_valid(body):
		return Vector2(body.global_position.x, body.global_position.z)
	return Vector2.INF


func _process(delta: float) -> void:
	if target == null or not WorldData.loaded:
		return
	if _debug:
		_debug_timer -= delta
		if _debug_timer <= 0.0:
			_debug_timer = 3.0
			print("TRAFFICDBG %s" % str(debug_stats()))
			for entry: Dictionary in _cars:
				var body_dbg: AnimatableBody3D = entry["body"] as AnimatableBody3D
				if is_instance_valid(body_dbg):
					print("  car pos=%s cur=%.1f nom=%.1f road=%s off=%.1f len=%.1f dir=%.0f lat=%.1f stuck=%.1f" % [
						body_dbg.global_position, float(entry.get("cur_speed", 0.0)), float(entry["speed"]),
						(entry["road"] as RoadData).road_name, float(entry["offset"]), (entry["road"] as RoadData).length,
						float(entry["dir"]), float(entry.get("lateral", 0.0)), float(entry.get("stuck_time", 0.0))
					])
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var keep: Array[Dictionary] = []
	for entry: Dictionary in _cars:
		var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
		if not is_instance_valid(body):
			continue
		if _entry_pos(entry).distance_to(origin) > CULL_DISTANCE:
			body.queue_free()
			continue
		_drive(entry, delta)
		if bool(entry.get("dead", false)):
			# A one-way dead end: retire the car; the spawner replaces it ahead.
			body.queue_free()
			_recycled += 1
			continue
		if _entry_pos(entry).distance_to(origin) > RECYCLE_DISTANCE:
			# Too far to matter (usually it drove off behind Liam). Replace it.
			body.queue_free()
			_recycled += 1
			continue
		keep.append(entry)
	_cars = keep
	# The quality setting or the 30 FPS governor can lower max_cars at runtime.
	while _cars.size() > max_cars:
		var drop: Dictionary = _cars.pop_back() as Dictionary
		var drop_body: AnimatableBody3D = drop["body"] as AnimatableBody3D
		if is_instance_valid(drop_body):
			drop_body.queue_free()
	# Spawn after the cull/drive pass: AnimatableBody3D with sync_to_physics only
	# applies its new transform on the next physics step, so a car checked in the
	# same frame would still sit at the origin and be culled at once.
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 0.35
		if _cars.size() < max_cars:
			_spawn_car()


## Index of a road end with traffic leaving it, not counting road `except_index`.
func _has_other_link(node: Vector2i, except_index: int) -> bool:
	var links: Array = WorldData.road_links.get(node, []) as Array
	for link: Variant in links:
		if int(link) != except_index:
			return true
	return false


## A road cars can spawn on: drivable, not a bridge, long enough to drive along
## and connected to at least one other road (skips car parks and driveways).
func _spawnable(road: RoadData, road_index: int) -> bool:
	if not road.is_drivable() or road.is_bridge:
		return false
	if road.length < 28.0:
		return false
	if road.oneway:
		# One-way traffic always runs node_start -> node_end, so the far end
		# must continue or the car would be retired right away.
		return _has_other_link(road.node_end, road_index)
	return _has_other_link(road.node_start, road_index) or _has_other_link(road.node_end, road_index)


## Lateral offset for normal driving: keep left of the centre line
## (Australia drives on the left). Positive lateral is to the right of travel.
func _lane_for(road: RoadData) -> float:
	var amount: float = clampf(road.width * 0.22, 0.8, 2.5)
	amount = minf(amount, maxf(road.width * 0.5 - 1.05, 0.45))
	return -amount


## Pick a direction of travel that heads toward a connected end when only one
## end continues. One-way roads only ever run from node_start to node_end.
func _pick_spawn_direction(road: RoadData, offset: float) -> float:
	if road.oneway:
		return 1.0
	var start_linked: bool = _has_other_link(road.node_start, -1)
	var end_linked: bool = _has_other_link(road.node_end, -1)
	if start_linked and not end_linked:
		return -1.0
	if end_linked and not start_linked:
		return 1.0
	if start_linked and end_linked:
		return 1.0 if randf() < 0.5 else -1.0
	return 1.0 if offset <= road.length * 0.5 else -1.0


func _clear_of_cars(p: Vector2) -> bool:
	for other: Dictionary in _cars:
		if _entry_pos(other).distance_to(p) < SPAWN_CLEARANCE:
			return false
	return true


func _spawn_car() -> void:
	if target == null:
		return
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var driving: bool = player_car != null and is_instance_valid(player_car) and player_car.driver_inside
	var fwd: Vector2 = Vector2.ZERO
	if driving:
		var f3: Vector3 = -player_car.global_transform.basis.z
		fwd = Vector2(f3.x, f3.z)
		if fwd.length_squared() > 0.0001:
			fwd = fwd.normalized()
		else:
			driving = false
	var candidates: Array[int] = WorldData.roads_in_radius(origin, SPAWN_SCAN_RADIUS, 400)
	if candidates.is_empty():
		candidates = WorldData.roads_in_radius(origin, SPAWN_RADIUS + 150.0, 400)
	if candidates.is_empty():
		_spawn_fails += 1
		return
	# Mostly try to put the car ahead of Liam when he is driving, so traffic is
	# seen often; then fall back to anywhere near the player.
	var spawned: bool = false
	for attempt in range(9):
		var ahead: bool = driving and attempt < 6
		var want_point: Vector2 = origin
		if ahead:
			var ahead_dist: float = randf_range(SPAWN_AHEAD_MIN, SPAWN_AHEAD_MAX)
			var side: float = randf_range(-24.0, 24.0)
			want_point = origin + fwd * ahead_dist + Vector2(-fwd.y, fwd.x) * side
		else:
			var ang: float = randf() * TAU
			var any_dist: float = randf_range(SPAWN_MIN_DIST, 210.0)
			want_point = origin + Vector2(cos(ang), sin(ang)) * any_dist
		if _try_spawn_near(origin, want_point, candidates, fwd, ahead):
			spawned = true
			break
	if not spawned:
		_spawn_fails += 1


## Weighted pick of one valid spawn point on a road close to `want_point`.
func _try_spawn_near(origin: Vector2, want_point: Vector2, candidates: Array[int], fwd: Vector2, ahead_only: bool) -> bool:
	var best_index: int = -1
	var best_road: RoadData = null
	var best_offset: float = 0.0
	var total_weight: float = 0.0
	var max_road_gap: float = 34.0 if ahead_only else 48.0
	for _attempt in range(44):
		var pick: int = candidates[randi() % candidates.size()]
		var candidate: RoadData = WorldData.roads[pick]
		if not _spawnable(candidate, pick):
			continue
		var near: Dictionary = candidate.closest_point(want_point)
		var near_d: float = float(near["distance"])
		if near_d > max_road_gap:
			continue
		var offset: float = float(near["offset"]) + randf_range(-10.0, 10.0)
		offset = clampf(offset, 4.0, maxf(4.5, candidate.length - 4.0))
		var sp: Vector2 = candidate.point_at_offset(offset)
		var d_origin: float = sp.distance_to(origin)
		if d_origin < SPAWN_MIN_DIST or d_origin > SPAWN_MAX_DIST:
			continue
		if ahead_only and (sp - origin).dot(fwd) < 38.0:
			continue
		if not _clear_of_cars(sp):
			continue
		# Prefer proper streets over service lanes and laneways, and roads
		# close to where we wanted the car.
		var weight: float = 1.0
		if candidate.road_class <= 5:
			weight *= 1.6
		elif candidate.road_class == 6:
			weight *= 0.55
		elif candidate.road_class >= 7:
			weight *= 0.35
		weight *= 1.0 / (1.0 + near_d * 0.035)
		total_weight += weight
		# Weighted reservoir sampling.
		if randf() * total_weight <= weight:
			best_index = pick
			best_road = candidate
			best_offset = offset
	if best_road == null:
		return false

	var direction: float = _pick_spawn_direction(best_road, best_offset)
	var paint: Color = PAINTS[randi() % PAINTS.size()]
	var body: AnimatableBody3D = _build_car(paint, randi() % 4)
	body.sync_to_physics = true
	add_child(body)
	var speed: float = randf_range(8.5, 13.8) - minf(float(best_road.road_class), 4.0) * 0.35
	speed = clampf(speed, 6.5, 13.8)
	var lane: float = _lane_for(best_road)
	var entry: Dictionary = {
		"body": body,
		"road": best_road,
		"index": best_index,
		"offset": best_offset,
		"dir": direction,
		"speed": speed,
		"cur_speed": speed * 0.65,
		"yaw": 0.0,
		"lane": lane,
		"lateral": lane,
		"lateral_target": lane,
		"evade_hold": 0.0,
		"knock": Vector2.ZERO,
		"spin": 0.0,
		"stun": 0.0,
		"hit_cd": 0.0,
		"paint": paint,
		"stuck_time": 0.0,
		"world_pos": Vector2.ZERO,
	}
	_cars.append(entry)
	_spawn_attempts += 1
	_place(entry, 0.016, true)
	return true


## Index of the traffic car Liam is standing next to, or -1.
func steal_candidate(pos: Vector3) -> int:
	var best: int = -1
	var best_score: float = 999.0
	for i in range(_cars.size()):
		var entry: Dictionary = _cars[i]
		var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
		if not is_instance_valid(body):
			continue
		var local: Vector3 = body.global_transform.affine_inverse() * pos
		if absf(local.x) <= 1.85 and absf(local.z) <= 3.5:
			var score: float = Vector2(maxf(absf(local.x) - 0.95, 0.0), maxf(absf(local.z) - 2.1, 0.0)).length()
			if score < best_score:
				best_score = score
				best = i
	return best


func steal_hint_at(pos: Vector3) -> String:
	if steal_candidate(pos) >= 0:
		return "Y  Steal car"
	return ""


## Remove a traffic car from the road and hand Liam its pose and paint.
func steal_car(index: int) -> Dictionary:
	if index < 0 or index >= _cars.size():
		return {}
	var entry: Dictionary = _cars[index]
	var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
	if not is_instance_valid(body):
		_cars.remove_at(index)
		return {}
	var tf: Transform3D = body.global_transform
	tf.origin.y += 0.10
	var paint: Color = entry["paint"] as Color
	_cars.remove_at(index)
	body.queue_free()
	return {"transform": tf, "paint": paint}


## Choose the next road at a junction. One-way roads are only entered at their
## start; straight-through and proper streets are preferred over sharp turns
## into service lanes or dead-end stubs.
func _pick_next_road(junction: Vector2i, current_index: int, incoming_dir: Vector2) -> int:
	var links: Array = WorldData.road_links.get(junction, []) as Array
	var options: Array[int] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for link: Variant in links:
		var idx: int = int(link)
		if idx == current_index or idx < 0 or idx >= WorldData.roads.size():
			continue
		var r: RoadData = WorldData.roads[idx]
		if not r.is_drivable() or r.is_bridge:
			continue
		if r.length < 12.0:
			continue
		var forward_through: bool = r.node_start == junction
		if r.oneway and not forward_through:
			# One-way only travels node_start -> node_end, so it cannot be
			# entered from the node_end side.
			continue
		var dir_out: float = 1.0 if forward_through else -1.0
		var off: float = 2.0 if forward_through else maxf(2.0, r.length - 2.0)
		var out_vec: Vector2 = r.direction_at_offset(off) * dir_out
		var straight: float = incoming_dir.dot(out_vec)
		var w: float = 0.18
		if straight > 0.55:
			w = 3.2
		elif straight > 0.0:
			w = 1.5
		elif straight > -0.5:
			w = 0.6
		if r.road_class <= 5:
			w *= 1.25
		elif r.road_class == 6:
			w *= 0.55
		elif r.road_class >= 7:
			w *= 0.35
		var far_node: Vector2i = r.node_end if forward_through else r.node_start
		if not _has_other_link(far_node, idx):
			w *= 0.25
		options.append(idx)
		weights.append(w)
		total += w
	if options.is_empty():
		return -1
	var roll: float = randf() * total
	for i in range(options.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return options[i]
	return options[options.size() - 1]


func _drive(entry: Dictionary, delta: float) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = float(entry["offset"])
	var direction: float = float(entry["dir"])
	var speed: float = float(entry["speed"])
	var lateral: float = float(entry["lateral"])
	var body_node: AnimatableBody3D = entry["body"] as AnimatableBody3D
	var prev_pos: Vector2 = _entry_pos(entry)
	entry["hit_cd"] = maxf(0.0, float(entry["hit_cd"]) - delta)

	# knock-back and spin after Liam's car hits this car
	if float(entry["stun"]) > 0.0:
		entry["stun"] = float(entry["stun"]) - delta
		entry["cur_speed"] = 0.0
		entry["stuck_time"] = 0.0
		var knock: Vector2 = entry["knock"] as Vector2
		var cur: Vector2 = prev_pos
		var next_pos: Vector2 = cur + knock * delta
		if WorldData.is_water(next_pos):
			next_pos = cur
		var yaw_k: float = float(entry["yaw"]) + float(entry["spin"]) * delta
		entry["yaw"] = yaw_k
		entry["knock"] = knock * exp(-2.3 * delta)
		entry["spin"] = float(entry["spin"]) * exp(-2.0 * delta)
		entry["world_pos"] = next_pos
		body_node.global_transform = Transform3D(
			Basis(Vector3.UP, yaw_k),
			Vector3(next_pos.x, WorldData.driving_surface_height(next_pos), next_pos.y)
		)
		if float(entry["stun"]) <= 0.0:
			# settle back onto the nearest road lane
			var hit: Dictionary = WorldData.nearest_road(next_pos, 45.0)
			if not hit.is_empty():
				var r: RoadData = hit["road"] as RoadData
				var ri: int = WorldData.roads.find(r)
				if ri >= 0 and r.is_drivable() and not r.is_bridge:
					entry["road"] = r
					entry["index"] = ri
					entry["offset"] = clampf(float(hit["offset"]), 2.0, maxf(2.0, r.length - 2.0))
					var lane_r: float = _lane_for(r)
					entry["lane"] = lane_r
					entry["lateral"] = lane_r
					entry["lateral_target"] = lane_r
					entry["evade_hold"] = 0.0
					entry["cur_speed"] = 2.0
					_place(entry, delta)
		return

	# impact with Liam's car: realistic shove + yaw spin. Only a real approach
	# counts (closing speed), so passing an oncoming car never fakes a crash.
	if player_car != null and is_instance_valid(player_car) and player_car.driver_inside:
		var tpos: Vector2 = prev_pos
		var ppos: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z)
		var pvel: Vector2 = Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
		var sep: Vector2 = tpos - ppos
		var sep_d: float = sep.length()
		if sep_d < 2.6 and sep_d > 0.05 and float(entry["hit_cd"]) <= 0.0:
			var away: Vector2 = sep / sep_d
			var ahead_dir: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
			var rel_vel: Vector2 = pvel - ahead_dir * float(entry.get("cur_speed", 0.0))
			var closing: float = rel_vel.dot(away)
			if closing > 1.6:
				var impact: float = clampf(closing, 2.0, 22.0)
				var side_factor: float = clampf(absf(rel_vel.normalized().cross(away)), 0.0, 1.0)
				var spin_sign: float = 1.0 if rel_vel.normalized().cross(away) > 0.0 else -1.0
				entry["knock"] = away * (2.2 + impact * 0.34) + rel_vel * 0.26
				entry["spin"] = spin_sign * (0.35 + side_factor * 1.6) * clampf(impact / 12.0, 0.4, 1.8)
				entry["stun"] = clampf(0.5 + impact * 0.05, 0.6, 2.0)
				entry["hit_cd"] = 0.95
				entry["lateral_target"] = float(entry.get("lane", 0.0))
				entry["evade_hold"] = 0.0
				crashed.emit(impact)
				return

	# brake and swerve to dodge Liam's car when he is about to hit this car
	var evade_active: bool = false
	var lane_limit: float = maxf(road.width * 0.5 - 1.15, 0.5)
	if player_car != null and is_instance_valid(player_car) and player_car.driver_inside:
		var base_point: Vector2 = road.point_at_offset(clampf(offset, 0.0, road.length))
		var dir_now: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
		var right_now: Vector2 = Vector2(-dir_now.y, dir_now.x)
		var my_pos: Vector2 = base_point + right_now * lateral
		var pcar: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z)
		var pvel2: Vector2 = Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
		var rel: Vector2 = my_pos - pcar
		var rel_dist: float = rel.length()
		var p_speed: float = pvel2.length()
		if rel_dist < 42.0 and p_speed > 2.0:
			var p_speed_sq: float = maxf(pvel2.length_squared(), 1.0)
			var t: float = clampf(rel.dot(pvel2) / p_speed_sq, 0.0, 2.2)
			var miss: Vector2 = my_pos - (pcar + pvel2 * t)
			var closing_p: float = pvel2.dot(rel)
			if t > 0.05 and closing_p > 0.5 and miss.length() < 4.2:
				var player_lat: float = (pcar - base_point).dot(right_now)
				var away2: float = -1.0 if player_lat > 0.0 else 1.0
				entry["lateral_target"] = away2 * lane_limit
				entry["evade_hold"] = 1.15
				evade_active = true
				speed *= 0.55
			# stopped or crawling in front of Liam's car: brake and pull aside
			var ahead: float = (pcar - my_pos).dot(dir_now)
			var side: float = absf((pcar - my_pos).dot(right_now))
			if ahead > 2.0 and ahead < 16.0 and side < 2.1:
				speed = minf(speed, maxf(2.0, float(entry["speed"]) * 0.25))
				evade_active = true
				entry["evade_hold"] = maxf(float(entry["evade_hold"]), 0.7)
				if absf(float(entry["lateral_target"]) - float(entry.get("lane", 0.0))) < 0.1:
					var plat: float = (pcar - base_point).dot(right_now)
					entry["lateral_target"] = (-1.0 if plat > 0.0 else 1.0) * lane_limit
	if not evade_active:
		entry["evade_hold"] = maxf(0.0, float(entry["evade_hold"]) - delta)
		if float(entry["evade_hold"]) <= 0.0:
			entry["lateral_target"] = float(entry.get("lane", 0.0))

	# keep a gap behind the car in front in the same lane and direction
	var follow_cap: float = speed
	for other: Dictionary in _cars:
		if other.get("body") == entry.get("body"):
			continue
		if other["road"] != road or signf(float(other["dir"])) != signf(direction):
			continue
		if float(other.get("stun", 0.0)) > 0.0 or bool(other.get("dead", false)):
			continue
		var gap: float = (float(other["offset"]) - offset) * direction
		if gap > 0.0 and gap < FOLLOW_GAP and absf(float(other["lateral"]) - lateral) < FOLLOW_LANE_WIDTH:
			var lead_speed: float = float(other.get("cur_speed", 0.0))
			var cap: float = lead_speed + maxf(0.0, gap - 6.0) * 1.6
			follow_cap = minf(follow_cap, cap)
	speed = maxf(0.0, minf(speed, follow_cap))

	var target_lat: float = clampf(float(entry["lateral_target"]), -lane_limit, lane_limit)
	lateral = move_toward(lateral, target_lat, (5.5 if evade_active else 2.6) * delta)
	entry["lateral"] = lateral
	var cur_speed: float = float(entry.get("cur_speed", speed))
	cur_speed = move_toward(cur_speed, speed, (3.2 if speed > cur_speed else 9.0) * delta)
	offset += direction * cur_speed * delta

	if offset > road.length + 0.5 or offset < -0.5:
		var at_end: bool = direction > 0.0
		var junction: Vector2i = road.node_end if at_end else road.node_start
		var incoming: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
		var next_index: int = _pick_next_road(junction, int(entry["index"]), incoming)
		if next_index >= 0:
			var next_road: RoadData = WorldData.roads[next_index]
			var forward_through: bool = next_road.node_start == junction
			if next_road.oneway:
				forward_through = next_road.node_start == junction
			entry["road"] = next_road
			entry["index"] = next_index
			entry["dir"] = 1.0 if forward_through else -1.0
			offset = 2.0 if forward_through else maxf(2.0, next_road.length - 2.0)
			entry["offset"] = offset
			var next_lane: float = _lane_for(next_road)
			entry["lane"] = next_lane
			entry["lateral"] = next_lane
			entry["lateral_target"] = next_lane
			entry["evade_hold"] = 0.0
			entry["cur_speed"] = minf(cur_speed, float(entry["speed"]) * 0.72)
			entry["stuck_time"] = 0.0
			_junction_turns += 1
			_place(entry, delta)
			return
		if road.oneway:
			# Cannot legally U-turn on a one-way road: let the spawner replace it.
			entry["dead"] = true
			entry["cur_speed"] = 0.0
			return
		# Dead end: turn around, keep left for the new direction and drive back.
		direction = -direction
		entry["dir"] = direction
		offset = clampf(offset, 2.0, maxf(2.0, road.length - 2.0))
		entry["offset"] = offset
		var back_lane: float = _lane_for(road)
		entry["lane"] = back_lane
		entry["lateral"] = back_lane
		entry["lateral_target"] = back_lane
		entry["evade_hold"] = 0.0
		entry["cur_speed"] = minf(cur_speed, 3.5)
		entry["stuck_time"] = 0.0
		_u_turns += 1
		_place(entry, delta)
		return

	entry["offset"] = offset
	entry["cur_speed"] = cur_speed
	_place(entry, delta)
	var moved: float = _entry_pos(entry).distance_to(prev_pos)
	# "Stuck" means it should be moving at cur_speed but its position did not
	# change. Cars waiting behind another car are not counted as stuck.
	if cur_speed > 1.0 and moved < cur_speed * delta * 0.3:
		entry["stuck_time"] = float(entry.get("stuck_time", 0.0)) + delta
	else:
		entry["stuck_time"] = 0.0


func _place(entry: Dictionary, delta: float = 0.016, snap_yaw: bool = false) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = clampf(float(entry["offset"]), 0.0, road.length)
	var direction: float = float(entry["dir"])
	var dir: Vector2 = road.direction_at_offset(offset) * signf(direction)
	var lateral: float = float(entry["lateral"])
	var base: Vector2 = road.point_at_offset(offset)
	var point: Vector2 = base + Vector2(-dir.y, dir.x) * lateral
	# Traffic only drives on flat roads, so the deck height comes straight from
	# the road data instead of a full spatial query every frame.
	var y: float = WorldData.ROAD_SURFACE_Y + road.height_at_offset(offset)
	var target_yaw: float = atan2(-dir.x, -dir.y)
	var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
	var yaw: float = float(entry["yaw"])
	if snap_yaw:
		entry["yaw"] = target_yaw
	else:
		var delta_yaw: float = wrapf(target_yaw - yaw, -PI, PI)
		# Frame-rate independent smoothing so turns look the same at any FPS.
		var blend: float = clampf(1.0 - exp(-16.0 * delta), 0.0, 1.0)
		entry["yaw"] = wrapf(yaw + delta_yaw * blend, -PI, PI)
	entry["world_pos"] = point
	var basis: Basis = Basis(Vector3.UP, float(entry["yaw"]))
	body.global_transform = Transform3D(basis, Vector3(point.x, y, point.y))


func _build_car(paint: Color, style: int = 0) -> AnimatableBody3D:
	var body: AnimatableBody3D = AnimatableBody3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.78, 1.25, 4.2)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.78, 0.0)
	body.add_child(collision)

	# One vertex-coloured mesh for the whole car, occupants and wheels.
	var kit: MeshKit = MeshKit.new()
	var glass: Color = Color(0.09, 0.13, 0.18)
	var dark: Color = Color(0.05, 0.05, 0.055)
	var hub: Color = Color(0.58, 0.60, 0.64)
	var head_c: Color = Color(0.96, 0.95, 0.86)
	var tail_c: Color = Color(0.80, 0.08, 0.06)
	var plate_c: Color = Color(0.88, 0.89, 0.90)

	# Body styles: 0 sedan, 1 hatchback, 2 SUV / wagon, 3 ute.
	var length: float = 4.2
	var body_h: float = 0.58
	var body_y: float = 0.68
	var cabin_len: float = 2.05
	var cabin_h: float = 0.50
	var cabin_y: float = 1.20
	var cabin_z: float = 0.20
	var wheel_r: float = 0.33
	match style:
		1:
			length = 4.05
			body_h = 0.62
			body_y = 0.70
			cabin_len = 2.45
			cabin_h = 0.56
			cabin_y = 1.25
			cabin_z = 0.40
			wheel_r = 0.32
		2:
			length = 4.35
			body_h = 0.78
			body_y = 0.76
			cabin_len = 2.75
			cabin_h = 0.62
			cabin_y = 1.42
			cabin_z = 0.28
			wheel_r = 0.37
		3:
			length = 4.30
			body_h = 0.60
			body_y = 0.70
			cabin_len = 1.55
			cabin_h = 0.56
			cabin_y = 1.26
			cabin_z = -0.60
			wheel_r = 0.34
	var half_len: float = length * 0.5
	var top_y: float = body_y + body_h * 0.5
	var roof_top: float = cabin_y + cabin_h * 0.5

	# lower body and roof shell
	kit.box(Vector3(1.78, body_h, length), Vector3(0.0, body_y, 0.0), paint)
	kit.box(Vector3(1.58, cabin_h, cabin_len), Vector3(0.0, cabin_y, cabin_z), paint)
	# side glass band, windscreen and rear screen sit just proud of the shell
	kit.box(Vector3(1.615, cabin_h * 0.66, cabin_len - 0.62), Vector3(0.0, cabin_y + 0.01, cabin_z), glass)
	kit.box(Vector3(1.44, cabin_h * 0.64, 0.08), Vector3(0.0, cabin_y + 0.01, cabin_z - cabin_len * 0.5 + 0.02), glass)
	kit.box(Vector3(1.44, cabin_h * 0.64, 0.08), Vector3(0.0, cabin_y + 0.01, cabin_z + cabin_len * 0.5 - 0.02), glass)
	kit.box(Vector3(1.50, 0.07, cabin_len - 0.36), Vector3(0.0, roof_top + 0.02, cabin_z), paint)
	# B pillar
	kit.box(Vector3(1.63, cabin_h * 0.68, 0.07), Vector3(0.0, cabin_y + 0.01, cabin_z + 0.12), paint)
	if style == 2:
		kit.box(Vector3(1.63, cabin_h * 0.68, 0.07), Vector3(0.0, cabin_y + 0.01, cabin_z - 0.62), paint)
		# roof rails
		for sx: float in [-0.62, 0.62]:
			kit.box(Vector3(0.06, 0.05, cabin_len - 0.7), Vector3(sx, roof_top + 0.09, cabin_z), dark)
	elif style == 1:
		# small rear spoiler
		kit.box(Vector3(1.40, 0.05, 0.16), Vector3(0.0, roof_top + 0.06, cabin_z + cabin_len * 0.5 - 0.14), paint)
	elif style == 3:
		# tray walls, headboard, tailgate and bed mat
		for sx: float in [-0.86, 0.86]:
			kit.box(Vector3(0.06, 0.34, 1.68), Vector3(sx, top_y + 0.17, 1.10), paint)
		kit.box(Vector3(1.72, 0.34, 0.06), Vector3(0.0, top_y + 0.17, 0.30), paint)
		kit.box(Vector3(1.72, 0.34, 0.06), Vector3(0.0, top_y + 0.17, 1.92), paint)
		kit.box(Vector3(1.66, 0.03, 1.58), Vector3(0.0, top_y + 0.02, 1.11), dark)

	# bumpers, grille and plates
	for sz: float in [-1.0, 1.0]:
		kit.box(Vector3(1.82, 0.17, 0.16), Vector3(0.0, body_y - body_h * 0.5 + 0.05, sz * (half_len + 0.06)), dark)
		kit.box(Vector3(0.44, 0.07, 0.02), Vector3(0.0, body_y - body_h * 0.5 + 0.07, sz * (half_len + 0.15)), plate_c)
	kit.box(Vector3(0.62, 0.14, 0.06), Vector3(0.0, top_y - 0.20, -half_len - 0.02), dark)
	# headlights and tail lights
	for sx: float in [-0.58, 0.58]:
		kit.box(Vector3(0.36, 0.15, 0.05), Vector3(sx, top_y - 0.17, -half_len - 0.045), head_c)
		kit.box(Vector3(0.36, 0.14, 0.05), Vector3(sx, top_y - 0.17, half_len + 0.045), tail_c)
	# mirrors
	var mirror_z: float = cabin_z - cabin_len * 0.5 + 0.24
	for sx: float in [-0.94, 0.94]:
		kit.box(Vector3(0.15, 0.07, 0.10), Vector3(sx, cabin_y - cabin_h * 0.10, mirror_z), dark)
	# driver (right-hand drive) and an occasional passenger
	_add_occupant_kit(kit, 0.36, true, cabin_z, roof_top)
	if randf() < 0.55:
		_add_occupant_kit(kit, -0.36, false, cabin_z + 0.08, roof_top)
	# wheels with hub caps
	for sx: float in [-0.82, 0.82]:
		for sz: float in [-1.35, 1.35]:
			kit.cylinder(wheel_r, 0.22, Vector3(sx, wheel_r, sz), dark, 10, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(wheel_r * 0.52, 0.03, Vector3(sx + signf(sx) * 0.115, wheel_r, sz), hub, 8, Vector3(0.0, 0.0, PI * 0.5))
	kit.commit(body, 0.42, 0.18, true, "CarMesh")
	return body


func _add_occupant_kit(kit: MeshKit, x: float, is_driver: bool, cab_z: float, roof_top: float) -> void:
	var shirt: Color = SHIRTS[randi() % SHIRTS.size()]
	var skin: Color = SKIN_TONES[randi() % SKIN_TONES.size()]
	var hair: Color = Color(0.08, 0.07, 0.06) if randf() < 0.7 else Color(0.42, 0.30, 0.16)
	kit.box(Vector3(0.34, 0.36, 0.20), Vector3(x, roof_top - 0.44, cab_z), shirt)
	kit.sphere(0.105, Vector3(x, roof_top - 0.20, cab_z), skin, 8, 4)
	kit.box(Vector3(0.22, 0.08, 0.22), Vector3(x, roof_top - 0.115, cab_z), hair)
	if is_driver:
		kit.box(Vector3(0.30, 0.05, 0.05), Vector3(x, roof_top - 0.40, cab_z - 0.22), Color(0.04, 0.04, 0.045))
