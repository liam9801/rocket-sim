class_name RobberyManager
extends Node3D
## Small shops on footpaths near the city that Liam can rob. Each gives cash
## once and marks a robbery location shown on the map.

signal robbed(amount: int, spot_name: String, pos: Vector3)

const COUNT: int = 4
const INTERACT_RANGE: float = 3.2
const SPOT_NAMES: Array[String] = ["Corner store", "Bottle shop", "Fish and chips", "Servo"]
const SPOT_AMOUNTS: Array[int] = [450, 650, 800, 1000]

var _spots: Array[Dictionary] = []


func _mat(color: Color, roughness: float = 0.8, emission: Color = Color.BLACK, energy: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	if emission != Color.BLACK:
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = energy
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


func setup(origin: Vector3) -> void:
	if not _spots.is_empty():
		return
	var origin2: Vector2 = Vector2(origin.x, origin.z)
	var candidates: Array[int] = WorldData.roads_in_radius(origin2, 360.0, 320)
	var side_sign: float = 1.0
	for i in range(COUNT):
		var chosen: Dictionary = {}
		for pass_index in range(2):
			var min_origin: float = 34.0 if pass_index == 0 else 24.0
			var max_origin: float = 330.0 if pass_index == 0 else 430.0
			var min_gap: float = 55.0 if pass_index == 0 else 35.0
			for _attempt in range(140):
				if candidates.is_empty():
					break
				var idx: int = candidates[randi() % candidates.size()]
				var road: RoadData = WorldData.roads[idx]
				if not road.is_drivable() or road.is_bridge:
					continue
				if road.road_class < 4 or road.road_class > 6 or road.length < 22.0:
					continue
				var offset: float = road.length * randf_range(0.22, 0.78)
				var point: Vector2 = road.point_at_offset(offset)
				var dir: Vector2 = road.direction_at_offset(offset)
				var right: Vector2 = Vector2(-dir.y, dir.x)
				if WorldData.is_water(point):
					continue
				var spot_pos: Vector2 = point + right * side_sign * (road.width * 0.5 + 2.0)
				if WorldData.is_water(spot_pos) or _on_carriageway(spot_pos):
					side_sign = -side_sign
					spot_pos = point + right * side_sign * (road.width * 0.5 + 2.0)
					if WorldData.is_water(spot_pos) or _on_carriageway(spot_pos):
						continue
				var dist_origin: float = spot_pos.distance_to(origin2)
				if dist_origin < min_origin or dist_origin > max_origin:
					continue
				var ok: bool = true
				for existing: Dictionary in _spots:
					if (existing["pos"] as Vector2).distance_to(spot_pos) < min_gap:
						ok = false
						break
				if not ok:
					continue
				chosen = {"pos": spot_pos, "dir": dir, "index": i}
				break
			if not chosen.is_empty():
				break
		side_sign = -side_sign
		if chosen.is_empty():
			continue
		_create_spot(i, chosen["pos"] as Vector2, chosen["dir"] as Vector2)


## True when a point lies on (or right beside) any drivable carriageway.
func _on_carriageway(p: Vector2) -> bool:
	var nearby: Array[int] = WorldData.roads_in_radius(p, 16.0, 40)
	for idx: int in nearby:
		var r: RoadData = WorldData.roads[idx]
		if not r.is_drivable():
			continue
		var hit: Dictionary = r.closest_point(p)
		if float(hit["distance"]) <= r.width * 0.5 + 0.8:
			return true
	return false


func _create_spot(index: int, pos: Vector2, face_dir: Vector2) -> void:
	var gy: float = WorldData.driving_surface_height(pos)
	var root: Node3D = Node3D.new()
	root.name = "RobberySpot_%d" % index
	add_child(root)
	root.position = Vector3(pos.x, gy, pos.y)
	# face the shopfront (window side) toward the footpath
	var yaw: float = atan2(-face_dir.x, -face_dir.y)
	root.rotation.y = yaw

	var wall: StandardMaterial3D = _mat(Color(0.62, 0.58, 0.50), 0.85)
	var roof: StandardMaterial3D = _mat(Color(0.30, 0.07, 0.06), 0.7)
	var glass: StandardMaterial3D = _mat(Color(0.07, 0.12, 0.16), 0.15, Color(0.15, 0.25, 0.3), 0.3)
	var stripe: StandardMaterial3D = _mat(Color(0.85, 0.22, 0.12), 0.6)
	var door: StandardMaterial3D = _mat(Color(0.12, 0.14, 0.16), 0.5)
	var sign_mat: StandardMaterial3D = _mat(Color(1.0, 0.80, 0.15), 0.4, Color(1.0, 0.75, 0.1), 2.2)

	_add_box(root, Vector3(2.3, 2.5, 1.8), Vector3(0.0, 1.25, 0.0), wall)
	_add_box(root, Vector3(2.6, 0.22, 2.1), Vector3(0.0, 2.60, 0.0), roof)
	_add_box(root, Vector3(2.62, 0.18, 2.12), Vector3(0.0, 2.28, 0.0), stripe)
	_add_box(root, Vector3(1.25, 0.95, 0.06), Vector3(-0.42, 1.42, -0.93), glass)
	_add_box(root, Vector3(0.62, 1.65, 0.07), Vector3(0.72, 0.86, -0.93), door)
	_add_box(root, Vector3(0.20, 0.20, 0.05), Vector3(0.50, 0.95, -0.98), stripe)
	_add_box(root, Vector3(1.7, 0.55, 0.12), Vector3(0.0, 3.03, -0.85), sign_mat)

	var label: Label3D = Label3D.new()
	label.text = "ROB  $%d" % SPOT_AMOUNTS[index]
	label.font_size = 44
	label.pixel_size = 0.006
	label.outline_size = 10
	label.modulate = Color(1.0, 0.86, 0.22)
	label.outline_modulate = Color(0.08, 0.05, 0.02)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(0.0, 3.75, 0.0)
	root.add_child(label)

	# glowing marker pad on the footpath in front of the shop
	var ring: MeshInstance3D = MeshInstance3D.new()
	var ring_mesh: CylinderMesh = CylinderMesh.new()
	ring_mesh.top_radius = 1.35
	ring_mesh.bottom_radius = 1.35
	ring_mesh.height = 0.05
	ring_mesh.radial_segments = 24
	ring.mesh = ring_mesh
	ring.material_override = _mat(Color(1.0, 0.82, 0.18, 0.55), 0.5, Color(1.0, 0.75, 0.12), 0.9)
	ring.position = Vector3(0.0, 0.04, -1.9)
	root.add_child(ring)

	_spots.append({
		"name": SPOT_NAMES[index], "amount": SPOT_AMOUNTS[index], "pos": pos,
		"node": root, "label": label, "sign": sign_mat, "ring": ring, "robbed": false,
	})


func hint_at(pos: Vector3) -> String:
	var spot: Dictionary = _nearest_unrobbed(pos)
	if spot.is_empty():
		return ""
	return "Y  Rob %s  ($%d)" % [String(spot["name"]), int(spot["amount"])]


func try_interact(pos: Vector3) -> bool:
	var spot: Dictionary = _nearest_unrobbed(pos)
	if spot.is_empty():
		return false
	spot["robbed"] = true
	var label: Label3D = spot["label"] as Label3D
	if is_instance_valid(label):
		label.text = "ROBBED"
		label.modulate = Color(0.55, 0.55, 0.55)
	var sign_mat: StandardMaterial3D = spot["sign"] as StandardMaterial3D
	if sign_mat != null:
		sign_mat.albedo_color = Color(0.3, 0.3, 0.32)
		sign_mat.emission_energy_multiplier = 0.05
	var ring: MeshInstance3D = spot["ring"] as MeshInstance3D
	if is_instance_valid(ring):
		ring.visible = false
	var p2: Vector2 = spot["pos"] as Vector2
	var pos3: Vector3 = Vector3(p2.x, WorldData.driving_surface_height(p2), p2.y)
	robbed.emit(int(spot["amount"]), String(spot["name"]), pos3)
	return true


func _nearest_unrobbed(pos: Vector3) -> Dictionary:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var best: Dictionary = {}
	var best_d: float = INTERACT_RANGE
	for spot: Dictionary in _spots:
		if bool(spot["robbed"]):
			continue
		var d: float = (spot["pos"] as Vector2).distance_to(flat)
		if d <= best_d:
			best_d = d
			best = spot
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
