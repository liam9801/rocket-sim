class_name PoliceManager
extends Node3D
## Police response for wanted levels 1-5. Cars spawn on the streets nearest to
## Liam and drive down that road toward him, then close in directly, pull up
## beside him and let officers dismount when he is on foot. Holding still next
## to a police car gets Liam busted.

signal busted

const MAX_CARS: int = 5
const CAR_BASE_SPEED: float = 15.0
const SPAWN_INTERVAL: float = 1.2
const DIRECT_RANGE: float = 60.0
const STOP_DISTANCE: float = 5.6
const BUST_DISTANCE: float = 6.5
const BUST_TIME: float = 2.6
const COP_RANGE: float = 28.0

var car: Car
var player: Player
var people: PedestrianManager
var wanted: int = 0
var in_vehicle: bool = true

var _cars: Array[Dictionary] = []
var _spawn_cd: float = 0.0
var _cop_cd: float = 0.0
var _bust_timer: float = 0.0
var _flash_time: float = 0.0


func _ready() -> void:
	set_physics_process(true)


func set_wanted(stars: int) -> void:
	var clamped: int = clampi(stars, 0, 5)
	if clamped == 0 and wanted != 0:
		clear_all()
	wanted = clamped


func clear_all() -> void:
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if is_instance_valid(node):
			node.queue_free()
	_cars.clear()
	_bust_timer = 0.0
	_cop_cd = 0.0
	if people != null:
		people.clear_cops()


func _target_pos() -> Vector2:
	if car == null:
		return Vector2.ZERO
	if not in_vehicle and player != null and player.active_on_foot:
		return Vector2(player.global_position.x, player.global_position.z)
	return Vector2(car.global_position.x, car.global_position.z)


func _physics_process(delta: float) -> void:
	if car == null or player == null:
		return
	_flash_time += delta
	_spawn_cd = maxf(0.0, _spawn_cd - delta)
	_cop_cd = maxf(0.0, _cop_cd - delta)
	if wanted <= 0:
		if not _cars.is_empty():
			clear_all()
		return
	if _cars.size() < wanted and _spawn_cd <= 0.0:
		if _spawn_car():
			_spawn_cd = SPAWN_INTERVAL

	var target_pos: Vector2 = _target_pos()
	var nearest_dist: float = 99999.0
	var nearest_node: Node3D = null
	for entry: Dictionary in _cars:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		_update_car(entry, delta, target_pos)
		_update_lights(entry)
		var d: float = Vector2(node.global_position.x, node.global_position.z).distance_to(target_pos)
		if d < nearest_dist:
			nearest_dist = d
			nearest_node = node

	# officers on foot when Liam is on foot and a police car is close
	if player.active_on_foot and not in_vehicle and nearest_node != null and people != null:
		if _cop_cd <= 0.0 and nearest_dist < COP_RANGE and people.cop_count() < mini(2 + wanted, 6):
			var side: Vector3 = nearest_node.global_transform.basis.x
			var spawn_pos: Vector3 = nearest_node.global_position + side * 1.5 - nearest_node.global_transform.basis.z * 0.6
			spawn_pos.y = WorldData.driving_surface_height(Vector2(spawn_pos.x, spawn_pos.z))
			if people.spawn_cop(spawn_pos, wanted):
				_cop_cd = 1.7

	# busted: stationary in a car while police are right beside Liam
	if in_vehicle and wanted > 0:
		if car.speed_kmh < 3.0 and nearest_dist < BUST_DISTANCE:
			_bust_timer += delta
			if _bust_timer >= BUST_TIME:
				_bust_timer = 0.0
				busted.emit()
		else:
			_bust_timer = maxf(0.0, _bust_timer - delta * 2.0)


func _spawn_car() -> bool:
	var origin: Vector2 = _target_pos()
	var candidates: Array[int] = WorldData.roads_in_radius(origin, 95.0, 160)
	if candidates.is_empty():
		return false
	# nearest drivable roads to Liam, with the offset along each closest to him
	var shortlist: Array[Dictionary] = []
	for idx: int in candidates:
		var road: RoadData = WorldData.roads[idx]
		if not road.is_drivable() or road.is_bridge or road.road_class > 6 or road.length < 28.0:
			continue
		var hit: Dictionary = road.closest_point(origin)
		var d: float = float(hit["distance"])
		if d > 55.0:
			continue
		shortlist.append({
			"idx": idx, "road": road, "dist": d,
			"offset": clampf(float(hit["offset"]), 6.0, road.length - 6.0),
		})
	if shortlist.is_empty():
		return false
	shortlist.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	var max_roads: int = mini(shortlist.size(), 4)
	for _attempt in range(48):
		var info: Dictionary = shortlist[randi() % max_roads]
		var road: RoadData = info["road"] as RoadData
		var target_off: float = float(info["offset"])
		var side: float = 1.0 if randf() < 0.5 else -1.0
		var want: float = randf_range(70.0, 140.0)
		var spawn_off: float = target_off - side * want
		if spawn_off < 4.0 or spawn_off > road.length - 4.0:
			spawn_off = target_off + side * want
		if spawn_off < 4.0 or spawn_off > road.length - 4.0:
			# short road: spawn at whichever end has more room
			var lo_room: float = target_off - 4.0
			var hi_room: float = road.length - 4.0 - target_off
			if maxf(lo_room, hi_room) < 30.0:
				continue
			spawn_off = 4.0 if lo_room >= hi_room else road.length - 4.0
		var point: Vector2 = road.point_at_offset(spawn_off)
		if WorldData.is_water(point):
			continue
		if point.distance_to(origin) < 35.0:
			continue
		var occupied: bool = false
		for entry: Dictionary in _cars:
			var other: Node3D = entry["node"] as Node3D
			if is_instance_valid(other) and Vector2(other.global_position.x, other.global_position.z).distance_to(point) < 14.0:
				occupied = true
				break
		if occupied:
			continue
		var built: Dictionary = _build_police_car()
		var node: Node3D = built["root"] as Node3D
		add_child(node)
		var entry: Dictionary = {
			"node": node, "road": road, "index": int(info["idx"]), "offset": spawn_off,
			"dir": 1.0 if target_off > spawn_off else -1.0,
			"speed": CAR_BASE_SPEED + float(wanted) * 1.3,
			"yaw": 0.0, "mode": "road",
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


func _drive_road(entry: Dictionary, delta: float) -> void:
	# keep driving along this road toward Liam; turn around at the road ends
	var road: RoadData = entry["road"] as RoadData
	var direction: float = float(entry["dir"])
	var offset: float = float(entry["offset"]) + direction * float(entry["speed"]) * delta
	if offset > road.length - 1.0 or offset < 1.0:
		direction = -direction
		entry["dir"] = direction
		offset = clampf(offset, 1.0, road.length - 1.0)
	entry["offset"] = offset
	_place_road(entry)


func _update_car(entry: Dictionary, delta: float, target_pos: Vector2) -> void:
	var node: Node3D = entry["node"] as Node3D
	if not is_instance_valid(node):
		return
	var pos2: Vector2 = Vector2(node.global_position.x, node.global_position.z)
	var dist: float = pos2.distance_to(target_pos)
	var mode: String = String(entry["mode"])
	if mode == "road":
		if dist < DIRECT_RANGE:
			entry["mode"] = "direct"
		else:
			_drive_road(entry, delta)
			return
	# direct pursuit
	if dist > 85.0:
		# Liam has pulled far ahead: find the nearest street and drive down it
		var hit: Dictionary = WorldData.nearest_road(pos2, 45.0)
		if not hit.is_empty():
			var road: RoadData = hit["road"] as RoadData
			var idx: int = WorldData.roads.find(road)
			if idx >= 0 and road.is_drivable() and not road.is_bridge and road.road_class <= 6:
				var off: float = float(hit["offset"])
				var t_hit: Dictionary = road.closest_point(target_pos)
				entry["road"] = road
				entry["index"] = idx
				entry["offset"] = off
				entry["dir"] = 1.0 if float(t_hit["offset"]) >= off else -1.0
				entry["mode"] = "road"
				_place_road(entry, true)
				return
	if dist > STOP_DISTANCE:
		var to_target: Vector2 = target_pos - pos2
		var dir2: Vector2 = to_target / maxf(dist, 0.001)
		var next: Vector2 = pos2 + dir2 * float(entry["speed"]) * 0.72 * delta
		if WorldData.is_water(next):
			return
		var target_yaw: float = atan2(-dir2.x, -dir2.y)
		entry["yaw"] = lerp_angle(float(entry["yaw"]), target_yaw, clampf(6.0 * delta, 0.0, 1.0))
		node.global_position = Vector3(next.x, WorldData.driving_surface_height(next), next.y)
		node.rotation.y = float(entry["yaw"])
	else:
		# pull up facing Liam
		var face: Vector2 = target_pos - pos2
		if face.length_squared() > 0.05:
			var target_yaw2: float = atan2(-face.x, -face.y)
			entry["yaw"] = lerp_angle(float(entry["yaw"]), target_yaw2, clampf(3.0 * delta, 0.0, 1.0))
			node.rotation.y = float(entry["yaw"])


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


func _mat(color: Color, roughness: float, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = mat
	parent.add_child(instance)
	return instance


func _add_wheel(parent: Node3D, pos: Vector3, radius: float, width: float, mat: Material) -> void:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 14
	mesh.rings = 2
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation.z = PI * 0.5
	instance.material_override = mat
	parent.add_child(instance)


func _build_police_car() -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "PoliceCar"
	var white: StandardMaterial3D = _mat(Color(0.93, 0.94, 0.96), 0.34, 0.15)
	var blue: StandardMaterial3D = _mat(Color(0.07, 0.19, 0.62), 0.4, 0.2)
	var glass: StandardMaterial3D = StandardMaterial3D.new()
	glass.albedo_color = Color(0.08, 0.13, 0.18, 0.86)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.12
	glass.metallic = 0.25
	var dark: StandardMaterial3D = _mat(Color(0.035, 0.035, 0.04), 0.7)
	var head_mat: StandardMaterial3D = _mat(Color(1.0, 0.97, 0.85), 0.2)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.95, 0.8)
	head_mat.emission_energy_multiplier = 2.2
	var tail_mat: StandardMaterial3D = _mat(Color(0.75, 0.05, 0.05), 0.3)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.08, 0.05)
	tail_mat.emission_energy_multiplier = 1.4

	# body, bonnet and boot
	_add_box(root, Vector3(1.84, 0.58, 4.36), Vector3(0.0, 0.70, 0.0), white)
	_add_box(root, Vector3(1.80, 0.16, 3.9), Vector3(0.0, 1.00, 0.0), white)
	# blue side stripes
	_add_box(root, Vector3(0.03, 0.24, 3.2), Vector3(-0.93, 0.70, 0.0), blue)
	_add_box(root, Vector3(0.03, 0.24, 3.2), Vector3(0.93, 0.70, 0.0), blue)
	# cabin and glass
	_add_box(root, Vector3(1.56, 0.56, 2.05), Vector3(0.0, 1.34, 0.08), white)
	_add_box(root, Vector3(1.60, 0.40, 1.35), Vector3(0.0, 1.38, 0.08), glass)
	_add_box(root, Vector3(1.42, 0.40, 0.06), Vector3(0.0, 1.38, -0.96), glass)
	_add_box(root, Vector3(1.42, 0.40, 0.06), Vector3(0.0, 1.38, 1.12), glass)
	# bumpers and bull bar
	_add_box(root, Vector3(1.88, 0.24, 0.22), Vector3(0.0, 0.46, -2.24), dark)
	_add_box(root, Vector3(1.88, 0.24, 0.22), Vector3(0.0, 0.46, 2.24), dark)
	_add_box(root, Vector3(1.10, 0.42, 0.08), Vector3(0.0, 0.62, -2.38), dark)
	# lights
	_add_box(root, Vector3(0.42, 0.14, 0.05), Vector3(-0.62, 0.78, -2.19), head_mat)
	_add_box(root, Vector3(0.42, 0.14, 0.05), Vector3(0.62, 0.78, -2.19), head_mat)
	_add_box(root, Vector3(0.42, 0.13, 0.05), Vector3(-0.62, 0.80, 2.19), tail_mat)
	_add_box(root, Vector3(0.42, 0.13, 0.05), Vector3(0.62, 0.80, 2.19), tail_mat)
	# wheels
	for wx: float in [-0.86, 0.86]:
		for wz: float in [-1.38, 1.42]:
			_add_wheel(root, Vector3(wx, 0.36, wz), 0.36, 0.24, dark)
	# light bar
	_add_box(root, Vector3(1.14, 0.06, 0.28), Vector3(0.0, 1.64, 0.05), dark)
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
	_add_box(root, Vector3(0.48, 0.13, 0.25), Vector3(-0.29, 1.73, 0.05), red)
	_add_box(root, Vector3(0.48, 0.13, 0.25), Vector3(0.29, 1.73, 0.05), blue_light)
	return {"root": root, "red": red, "blue": blue_light}


func active_count() -> int:
	return _cars.size()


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
