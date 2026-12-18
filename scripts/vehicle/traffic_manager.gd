class_name TrafficManager
extends Node3D
## Ambient traffic: cars cruise the real street graph near the player, turning at
## junctions. Each car has a visible driver (and often a passenger), and traffic
## brakes and swerves to dodge Liam's car when he drives at it.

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

var _cars: Array[Dictionary] = []
var _spawn_timer: float = 0.0


func _process(delta: float) -> void:
	if target == null or not WorldData.loaded:
		return
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 0.4
		if _cars.size() < MAX_CARS:
			_spawn_car()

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


func _spawn_car() -> void:
	if target == null:
		return
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var candidates: Array[int] = WorldData.roads_in_radius(origin, SPAWN_RADIUS, 220)
	if candidates.is_empty():
		return
	var road_index: int = -1
	var road: RoadData = null
	for _attempt in range(24):
		var pick: int = candidates[randi() % candidates.size()]
		var candidate: RoadData = WorldData.roads[pick]
		if not candidate.is_drivable() or candidate.is_bridge:
			continue
		if candidate.length < 24.0:
			continue
		var point: Vector2 = candidate.point_at_offset(candidate.length * 0.5)
		if point.distance_to(origin) < 40.0:
			continue
		road_index = pick
		road = candidate
		break
	if road == null:
		return

	var direction: float = 1.0
	if road.oneway:
		direction = 1.0
	elif randf() < 0.5:
		direction = -1.0
	var offset: float = randf_range(4.0, maxf(5.0, road.length - 4.0))
	var speed: float = randf_range(8.5, 14.5) - minf(float(road.road_class), 4.0) * 0.4
	var body: AnimatableBody3D = _build_car(PAINTS[randi() % PAINTS.size()])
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
	}
	_cars.append(entry)
	_place(entry)


func _drive(entry: Dictionary, delta: float) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = float(entry["offset"])
	var direction: float = float(entry["dir"])
	var speed: float = float(entry["speed"])
	var lateral: float = float(entry["lateral"])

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

	var paint_material: StandardMaterial3D = StandardMaterial3D.new()
	paint_material.albedo_color = paint
	paint_material.metallic = 0.45
	paint_material.roughness = 0.35

	var lower: MeshInstance3D = MeshInstance3D.new()
	var lower_mesh: BoxMesh = BoxMesh.new()
	lower_mesh.size = Vector3(1.78, 0.62, 4.2)
	lower.mesh = lower_mesh
	lower.position = Vector3(0.0, 0.72, 0.0)
	lower.material_override = paint_material
	body.add_child(lower)

	var cabin: MeshInstance3D = MeshInstance3D.new()
	var cabin_mesh: BoxMesh = BoxMesh.new()
	cabin_mesh.size = Vector3(1.55, 0.55, 2.05)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.28, 0.1)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.10, 0.14, 0.19, 0.62)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.35
	glass.roughness = 0.10
	cabin.material_override = glass
	body.add_child(cabin)

	# driver (right-hand drive) and an occasional passenger
	_add_occupant(body, 0.36, true)
	if randf() < 0.55:
		_add_occupant(body, -0.36, false)

	var wheel_material: StandardMaterial3D = StandardMaterial3D.new()
	wheel_material.albedo_color = Color(0.05, 0.05, 0.055)
	wheel_material.roughness = 0.9
	for sx: float in [-0.82, 0.82]:
		for sz: float in [-1.35, 1.35]:
			var wheel: MeshInstance3D = MeshInstance3D.new()
			var wheel_mesh: CylinderMesh = CylinderMesh.new()
			wheel_mesh.top_radius = 0.33
			wheel_mesh.bottom_radius = 0.33
			wheel_mesh.height = 0.22
			wheel_mesh.radial_segments = 10
			wheel.mesh = wheel_mesh
			wheel.rotation = Vector3(0.0, 0.0, PI * 0.5)
			wheel.position = Vector3(sx, 0.33, sz)
			wheel.material_override = wheel_material
			body.add_child(wheel)

	var light_material: StandardMaterial3D = StandardMaterial3D.new()
	light_material.albedo_color = Color(0.9, 0.9, 0.95)
	light_material.emission_enabled = true
	light_material.emission = Color(0.95, 0.92, 0.8)
	light_material.emission_energy_multiplier = 1.4
	var tail_material: StandardMaterial3D = StandardMaterial3D.new()
	tail_material.albedo_color = Color(0.4, 0.03, 0.03)
	tail_material.emission_enabled = true
	tail_material.emission = Color(0.9, 0.05, 0.03)
	tail_material.emission_energy_multiplier = 1.2
	for sx: float in [-0.62, 0.62]:
		var head: MeshInstance3D = MeshInstance3D.new()
		var head_mesh: BoxMesh = BoxMesh.new()
		head_mesh.size = Vector3(0.34, 0.16, 0.06)
		head.mesh = head_mesh
		head.position = Vector3(sx, 0.85, -2.1)
		head.material_override = light_material
		body.add_child(head)
		var tail: MeshInstance3D = MeshInstance3D.new()
		var tail_mesh: BoxMesh = BoxMesh.new()
		tail_mesh.size = Vector3(0.34, 0.14, 0.06)
		tail.mesh = tail_mesh
		tail.position = Vector3(sx, 0.88, 2.1)
		tail.material_override = tail_material
		body.add_child(tail)

	return body


func _add_occupant(body: AnimatableBody3D, x: float, is_driver: bool) -> void:
	var shirt_mat: StandardMaterial3D = StandardMaterial3D.new()
	shirt_mat.albedo_color = SHIRTS[randi() % SHIRTS.size()]
	shirt_mat.roughness = 0.85
	var skin_mat: StandardMaterial3D = StandardMaterial3D.new()
	skin_mat.albedo_color = SKIN_TONES[randi() % SKIN_TONES.size()]
	skin_mat.roughness = 0.75
	var hair_mat: StandardMaterial3D = StandardMaterial3D.new()
	hair_mat.albedo_color = Color(0.08, 0.07, 0.06) if randf() < 0.7 else Color(0.42, 0.30, 0.16)
	hair_mat.roughness = 0.92
	# torso
	var torso: MeshInstance3D = MeshInstance3D.new()
	var torso_mesh: BoxMesh = BoxMesh.new()
	torso_mesh.size = Vector3(0.34, 0.36, 0.20)
	torso.mesh = torso_mesh
	torso.position = Vector3(x, 1.20, 0.15 if is_driver else 0.25)
	torso.material_override = shirt_mat
	body.add_child(torso)
	# head
	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.105
	head_mesh.height = 0.21
	head_mesh.radial_segments = 10
	head_mesh.rings = 5
	head.mesh = head_mesh
	head.position = Vector3(x, 1.46, 0.15 if is_driver else 0.25)
	head.material_override = skin_mat
	body.add_child(head)
	# hair cap
	var hair: MeshInstance3D = MeshInstance3D.new()
	var hair_mesh: BoxMesh = BoxMesh.new()
	hair_mesh.size = Vector3(0.22, 0.08, 0.22)
	hair.mesh = hair_mesh
	hair.position = Vector3(x, 1.55, 0.15 if is_driver else 0.25)
	hair.material_override = hair_mat
	body.add_child(hair)
	if is_driver:
		# steering wheel
		var wheel: MeshInstance3D = MeshInstance3D.new()
		var wheel_mesh: TorusMesh = TorusMesh.new()
		wheel_mesh.inner_radius = 0.12
		wheel_mesh.outer_radius = 0.17
		wheel_mesh.rings = 12
		wheel_mesh.ring_segments = 8
		wheel.mesh = wheel_mesh
		wheel.position = Vector3(x, 1.17, -0.22)
		wheel.rotation = Vector3(0.35, 0.0, 0.0)
		wheel.material_override = wheel_material_placeholder()
		body.add_child(wheel)


func wheel_material_placeholder() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.04, 0.04, 0.045)
	mat.roughness = 0.8
	return mat
