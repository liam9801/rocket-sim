class_name TrafficManager
extends Node3D
## Ambient traffic: cars cruise the real street graph near the player, turning at
## junctions. Each car is one merged mesh (one draw call) with a visible driver
## (and often a passenger). Traffic brakes and swerves to dodge Liam's car, and
## gets knocked spinning when he actually hits it.

signal crashed(strength: float)

const MAX_CARS: int = 14
const CULL_DISTANCE: float = 900.0
const SPAWN_RADIUS: float = 420.0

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
]

var target: Node3D
var player_car: Car
var max_cars: int = MAX_CARS

var _cars: Array[Dictionary] = []
var _spawn_timer: float = 0.0


func _process(delta: float) -> void:
	if target == null or not WorldData.loaded:
		return
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var keep: Array[Dictionary] = []
	for entry: Dictionary in _cars:
		var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
		if not is_instance_valid(body):
			continue
		if Vector2(body.global_position.x, body.global_position.z).distance_to(origin) > CULL_DISTANCE:
			body.queue_free()
			continue
		_drive(entry, delta)
		keep.append(entry)
	_cars = keep
	# Spawn after the cull/drive pass: AnimatableBody3D with sync_to_physics only
	# applies its new transform on the next physics step, so a car checked in the
	# same frame would still sit at the origin and be culled at once.
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 0.4
		if _cars.size() < max_cars:
			_spawn_car()


func _spawn_car() -> void:
	if target == null:
		return
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var candidates: Array[int] = WorldData.roads_in_radius(origin, SPAWN_RADIUS, 220)
	if candidates.is_empty():
		return
	var road_index: int = -1
	var road: RoadData = null
	var base_offset: float = 0.0
	for _attempt in range(48):
		var pick: int = candidates[randi() % candidates.size()]
		var candidate: RoadData = WorldData.roads[pick]
		if not candidate.is_drivable() or candidate.is_bridge:
			continue
		if candidate.length < 24.0:
			continue
		# Use the part of the road nearest the player, not the road midpoint:
		# long roads (like Lakeside Drive around Albert Park Lake) are still
		# populated with traffic right beside Liam.
		var near: Dictionary = candidate.closest_point(origin)
		var near_dist: float = float(near["distance"])
		if near_dist < 30.0 or near_dist > SPAWN_RADIUS:
			continue
		road_index = pick
		road = candidate
		base_offset = float(near["offset"])
		break
	if road == null:
		return

	var direction: float = 1.0
	if road.oneway:
		direction = 1.0
	elif randf() < 0.5:
		direction = -1.0
	var offset: float = clampf(base_offset + randf_range(-110.0, 110.0), 4.0, maxf(5.0, road.length - 4.0))
	var speed: float = randf_range(8.5, 14.5) - minf(float(road.road_class), 4.0) * 0.4
	var paint: Color = PAINTS[randi() % PAINTS.size()]
	var body: AnimatableBody3D = _build_car(paint)
	body.sync_to_physics = true
	add_child(body)
	var entry: Dictionary = {
		"body": body,
		"road": road,
		"index": road_index,
		"offset": offset,
		"dir": direction,
		"speed": maxf(speed, 5.5),
		"yaw": 0.0,
		"lateral": 0.0,
		"lateral_target": 0.0,
		"evade_hold": 0.0,
		"knock": Vector2.ZERO,
		"spin": 0.0,
		"stun": 0.0,
		"hit_cd": 0.0,
		"paint": paint,
	}
	_cars.append(entry)
	_place(entry)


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


func _drive(entry: Dictionary, delta: float) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = float(entry["offset"])
	var direction: float = float(entry["dir"])
	var speed: float = float(entry["speed"])
	var lateral: float = float(entry["lateral"])
	var body_node: AnimatableBody3D = entry["body"] as AnimatableBody3D
	entry["hit_cd"] = maxf(0.0, float(entry["hit_cd"]) - delta)

	# knock-back and spin after Liam's car hits this car
	if float(entry["stun"]) > 0.0:
		entry["stun"] = float(entry["stun"]) - delta
		var knock: Vector2 = entry["knock"] as Vector2
		var cur: Vector2 = Vector2(body_node.global_position.x, body_node.global_position.z)
		var next_pos: Vector2 = cur + knock * delta
		if WorldData.is_water(next_pos):
			next_pos = cur
		var yaw_k: float = float(entry["yaw"]) + float(entry["spin"]) * delta
		entry["yaw"] = yaw_k
		entry["knock"] = knock * exp(-2.3 * delta)
		entry["spin"] = float(entry["spin"]) * exp(-2.0 * delta)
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
					entry["offset"] = clampf(float(hit["offset"]), 1.0, r.length - 1.0)
					entry["lateral"] = 0.0
					entry["lateral_target"] = 0.0
					entry["evade_hold"] = 0.0
					_place(entry)
		return

	# impact with Liam's car: realistic shove + yaw spin
	if player_car != null and is_instance_valid(player_car) and player_car.driver_inside:
		var tpos: Vector2 = Vector2(body_node.global_position.x, body_node.global_position.z)
		var ppos: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z)
		var pvel: Vector2 = Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
		var sep: Vector2 = tpos - ppos
		var sep_d: float = sep.length()
		var p_speed: float = pvel.length()
		if sep_d < 2.7 and sep_d > 0.05 and float(entry["hit_cd"]) <= 0.0 and p_speed > 3.2:
			var away: Vector2 = sep / sep_d
			var closing: float = pvel.dot(-away)
			if closing > 0.5 or p_speed > 6.0:
				var side_factor: float = clampf(absf(pvel.normalized().cross(away)), 0.0, 1.0)
				var spin_sign: float = 1.0 if pvel.normalized().cross(away) > 0.0 else -1.0
				entry["knock"] = away * (2.6 + p_speed * 0.38) + pvel * 0.30
				entry["spin"] = spin_sign * (0.35 + side_factor * 1.6) * clampf(p_speed / 12.0, 0.4, 1.8)
				entry["stun"] = clampf(0.55 + p_speed * 0.055, 0.65, 2.1)
				entry["hit_cd"] = 0.95
				entry["lateral_target"] = 0.0
				entry["evade_hold"] = 0.0
				crashed.emit(clampf(p_speed, 2.0, 22.0))
				return

	# brake and swerve to dodge Liam's car when he is about to hit this car
	var evade_active: bool = false
	if player_car != null and is_instance_valid(player_car) and player_car.driver_inside:
		var base_point: Vector2 = road.point_at_offset(clampf(offset, 0.0, road.length))
		var dir_now: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
		var right_now: Vector2 = Vector2(-dir_now.y, dir_now.x)
		var my_pos: Vector2 = base_point + right_now * lateral
		var pcar: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z)
		var pvel: Vector2 = Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
		var rel: Vector2 = my_pos - pcar
		var rel_dist: float = rel.length()
		var p_speed: float = pvel.length()
		if rel_dist < 42.0 and p_speed > 2.0:
			var speed_sq: float = maxf(pvel.length_squared(), 1.0)
			var t: float = clampf(rel.dot(pvel) / speed_sq, 0.0, 2.2)
			var miss: Vector2 = my_pos - (pcar + pvel * t)
			var closing: float = pvel.dot(rel)
			var lane_limit: float = maxf(road.width * 0.5 - 1.35, 0.6)
			if t > 0.05 and closing > 0.5 and miss.length() < 4.2:
				var player_lat: float = (pcar - base_point).dot(right_now)
				var away: float = -1.0 if player_lat > 0.0 else 1.0
				entry["lateral_target"] = away * lane_limit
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
				if absf(float(entry["lateral_target"])) < 0.1:
					var plat: float = (pcar - base_point).dot(right_now)
					entry["lateral_target"] = (-1.0 if plat > 0.0 else 1.0) * lane_limit
	if not evade_active:
		entry["evade_hold"] = maxf(0.0, float(entry["evade_hold"]) - delta)
		if float(entry["evade_hold"]) <= 0.0:
			entry["lateral_target"] = 0.0
	var target_lat: float = clampf(float(entry["lateral_target"]), -maxf(road.width * 0.5 - 1.35, 0.6), maxf(road.width * 0.5 - 1.35, 0.6))
	lateral = move_toward(lateral, target_lat, 5.5 * delta)
	entry["lateral"] = lateral
	offset += direction * speed * delta

	if offset > road.length + 0.5 or offset < -0.5:
		var junction: Vector2i = road.node_end if direction > 0.0 else road.node_start
		var links: Array = WorldData.road_links.get(junction, []) as Array
		var options: Array[int] = []
		for link: Variant in links:
			var idx: int = int(link)
			if idx != int(entry["index"]):
				options.append(idx)
		if options.is_empty():
			direction = -direction
			offset = clampf(offset, 0.0, road.length)
		else:
			var next_index: int = options[randi() % options.size()]
			var next_road: RoadData = WorldData.roads[next_index]
			var forward_through: bool = next_road.node_start == junction
			entry["road"] = next_road
			entry["index"] = next_index
			entry["dir"] = 1.0 if forward_through else -1.0
			if next_road.oneway:
				entry["dir"] = 1.0 if next_road.node_start == junction else -1.0
			offset = 0.0 if forward_through else next_road.length
			entry["offset"] = offset
			entry["lateral"] = 0.0
			entry["lateral_target"] = 0.0
			entry["evade_hold"] = 0.0
			_place(entry)
			return

	entry["offset"] = offset
	_place(entry)


func _place(entry: Dictionary) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = clampf(float(entry["offset"]), 0.0, road.length)
	var direction: float = float(entry["dir"])
	var dir: Vector2 = road.direction_at_offset(offset) * signf(direction)
	var lateral: float = float(entry["lateral"])
	var base: Vector2 = road.point_at_offset(offset)
	var point: Vector2 = base + Vector2(-dir.y, dir.x) * lateral
	var y: float = WorldData.driving_surface_height(point)
	var target_yaw: float = atan2(-dir.x, -dir.y)
	var body: AnimatableBody3D = entry["body"] as AnimatableBody3D
	var yaw: float = float(entry["yaw"])
	var delta_yaw: float = wrapf(target_yaw - yaw, -PI, PI)
	entry["yaw"] = yaw + delta_yaw * 0.25
	var basis: Basis = Basis(Vector3.UP, float(entry["yaw"]))
	body.global_transform = Transform3D(basis, Vector3(point.x, y, point.y))


func _build_car(paint: Color) -> AnimatableBody3D:
	var body: AnimatableBody3D = AnimatableBody3D.new()
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.78, 1.25, 4.2)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.78, 0.0)
	body.add_child(collision)

	# One vertex-coloured mesh for the whole car, occupants and wheels.
	var kit: MeshKit = MeshKit.new()
	var glass: Color = Color(0.10, 0.14, 0.19)
	var dark: Color = Color(0.05, 0.05, 0.055)
	kit.box(Vector3(1.78, 0.62, 4.2), Vector3(0.0, 0.72, 0.0), paint)
	kit.box(Vector3(1.55, 0.55, 2.05), Vector3(0.0, 1.28, 0.1), glass)
	kit.box(Vector3(1.56, 0.07, 1.90), Vector3(0.0, 1.56, 0.1), paint)
	# pillars
	kit.box(Vector3(0.06, 0.55, 0.08), Vector3(-0.77, 1.28, -0.55), paint)
	kit.box(Vector3(0.06, 0.55, 0.08), Vector3(0.77, 1.28, -0.55), paint)
	kit.box(Vector3(0.06, 0.55, 0.08), Vector3(-0.77, 1.28, 0.75), paint)
	kit.box(Vector3(0.06, 0.55, 0.08), Vector3(0.77, 1.28, 0.75), paint)
	# bumpers
	kit.box(Vector3(1.82, 0.16, 0.18), Vector3(0.0, 0.44, -2.12), dark)
	kit.box(Vector3(1.82, 0.16, 0.18), Vector3(0.0, 0.44, 2.12), dark)
	# driver (right-hand drive) and an occasional passenger
	_add_occupant_kit(kit, 0.36, true)
	if randf() < 0.55:
		_add_occupant_kit(kit, -0.36, false)
	# wheels
	for sx: float in [-0.82, 0.82]:
		for sz: float in [-1.35, 1.35]:
			kit.cylinder(0.33, 0.22, Vector3(sx, 0.33, sz), dark, 10, Vector3(0.0, 0.0, PI * 0.5))
	# headlights and tail lights
	for sx: float in [-0.62, 0.62]:
		kit.box(Vector3(0.34, 0.16, 0.06), Vector3(sx, 0.85, -2.1), Color(0.96, 0.94, 0.84))
		kit.box(Vector3(0.34, 0.14, 0.06), Vector3(sx, 0.88, 2.1), Color(0.90, 0.10, 0.07))
	kit.commit(body, 0.42, 0.18, true, "CarMesh")
	return body


func _add_occupant_kit(kit: MeshKit, x: float, is_driver: bool):
	var shirt: Color = SHIRTS[randi() % SHIRTS.size()]
	var skin: Color = SKIN_TONES[randi() % SKIN_TONES.size()]
	var hair: Color = Color(0.08, 0.07, 0.06) if randf() < 0.7 else Color(0.42, 0.30, 0.16)
	var z: float = 0.15 if is_driver else 0.25
	kit.box(Vector3(0.34, 0.36, 0.20), Vector3(x, 1.20, z), shirt)
	kit.sphere(0.105, Vector3(x, 1.46, z), skin, 8, 4)
	kit.box(Vector3(0.22, 0.08, 0.22), Vector3(x, 1.55, z), hair)
	if is_driver:
		kit.box(Vector3(0.28, 0.05, 0.05), Vector3(x, 1.18, -0.22), Color(0.04, 0.04, 0.045))
