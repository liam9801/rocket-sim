class_name BoatManager
extends Node3D
## Ambient boats cruise the bay south of Port Melbourne: speedboats, yachts,
## sailboats, a ferry, a cargo ship and a tug. They only move on water, turn
## away from shore and piers, bob on the swell and leave a wake.

const BOAT_COUNT: int = 9
const ANCHOR: Vector2 = Vector2(882.0, 64.0)
const KINDS: Array[String] = ["speedboat", "yacht", "sailboat", "ferry", "speedboat", "yacht", "sailboat", "cargo", "tug"]
const BEARINGS: Array[float] = [58.0, 72.0, 86.0, 98.0, 112.0, 126.0, 140.0, 155.0, 170.0]
const SPEEDS: Array[float] = [8.5, 5.6, 4.2, 5.0, 8.0, 5.2, 4.0, 2.6, 4.8]
const TURN_DIRS: Array[float] = [1.0, -1.0, 1.0, -1.0, 1.0, -1.0, 1.0, -1.0, 1.0]
const BAY_LIMIT: float = 1300.0

var _boats: Array[Dictionary] = []
var _time: float = 0.0
var _wake_material: StandardMaterial3D


func _ready() -> void:
	_wake_material = StandardMaterial3D.new()
	_wake_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_wake_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_wake_material.albedo_color = Color(0.86, 0.93, 0.97, 0.34)
	_wake_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_build_boats()
	set_process(true)


func _find_water(bearing_deg: float) -> Vector2:
	var distances: Array[float] = [640.0, 520.0, 800.0, 430.0, 960.0, 380.0, 1100.0, 300.0]
	for d: float in distances:
		for da: float in [0.0, 6.0, -6.0, 14.0, -14.0, 22.0, -22.0]:
			var ang: float = deg_to_rad(bearing_deg + da)
			var radial: Vector2 = Vector2(cos(ang), sin(ang))
			var p: Vector2 = ANCHOR + radial * d
			if not WorldData.is_water(p):
				continue
			var tangent: Vector2 = Vector2(-radial.y, radial.x)
			if WorldData.is_water(p + tangent * 22.0) and WorldData.is_water(p - tangent * 22.0) \
					and WorldData.is_water(p + radial * 20.0) and WorldData.is_water(p - radial * 20.0):
				return p
	# fallback: coarse search of the bay for any open water
	for ring: float in [350.0, 450.0, 550.0, 700.0, 850.0, 1000.0]:
		for step in range(36):
			var a2: float = deg_to_rad(bearing_deg + float(step) * 5.0)
			var p2: Vector2 = ANCHOR + Vector2(cos(a2), sin(a2)) * ring
			if WorldData.is_water(p2):
				return p2
	return ANCHOR + Vector2(600.0, 600.0)


func _build_boats() -> void:
	for i in range(BOAT_COUNT):
		var kind: String = KINDS[i]
		var built: Dictionary = _build_boat(kind, i)
		var root: Node3D = built["root"] as Node3D
		var half_len: float = float(built["half_len"])
		var beam: float = float(built["beam"])
		add_child(root)
		var wake_len: float = 6.0 + half_len * 0.9
		var wake_mesh: BoxMesh = BoxMesh.new()
		wake_mesh.size = Vector3(1.0, 0.03, 1.0)
		var wake: MeshInstance3D = MeshInstance3D.new()
		wake.mesh = wake_mesh
		wake.material_override = _wake_material
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake.position = Vector3(0.0, -0.03, half_len + wake_len * 0.5 - 0.4)
		wake.scale = Vector3(beam * 0.85, 1.0, wake_len)
		root.add_child(wake)

		var pos: Vector2 = _find_water(BEARINGS[i])
		var radial: Vector2 = pos - ANCHOR
		if radial.length_squared() < 1.0:
			radial = Vector2(0.0, 1.0)
		radial = radial.normalized()
		var tangent: Vector2 = Vector2(-radial.y, radial.x) * TURN_DIRS[i]
		if not WorldData.is_water(pos + tangent * 35.0):
			tangent = -tangent
		if not WorldData.is_water(pos + tangent * 35.0):
			tangent = radial
		var heading: float = atan2(-tangent.x, -tangent.y)
		_boats.append({
			"node": root, "wake": wake, "pos": pos, "heading": heading,
			"speed": SPEEDS[i], "base_speed": SPEEDS[i], "phase": float(i) * 1.37,
			"half_len": half_len, "beam": beam, "turn_dir": TURN_DIRS[i], "wake_len": wake_len,
		})
		root.position = Vector3(pos.x, 0.06, pos.y)
		root.rotation.y = heading


func _process(delta: float) -> void:
	_time += delta
	for entry: Dictionary in _boats:
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var pos: Vector2 = entry["pos"] as Vector2
		var heading: float = float(entry["heading"])
		var speed: float = float(entry["speed"])
		var base_speed: float = float(entry["base_speed"])
		var turn_dir: float = float(entry["turn_dir"])
		var phase: float = float(entry["phase"])
		var half_len: float = float(entry["half_len"])
		var beam: float = float(entry["beam"])
		var wake_len: float = float(entry["wake_len"])

		# bob gently on the swell
		var bob: float = sin(_time * 1.25 + phase) * 0.11
		var roll: float = sin(_time * 0.85 + phase * 1.6) * 0.028
		var pitch: float = sin(_time * 1.05 + phase * 0.7) * 0.016

		# steer toward the bay centre if drifting too far out
		var to_anchor: Vector2 = ANCHOR - pos
		if to_anchor.length() > BAY_LIMIT:
			var desired: float = atan2(-to_anchor.x, -to_anchor.y)
			heading = lerp_angle(heading, desired, clampf(0.6 * delta, 0.0, 1.0))

		var fwd: Vector2 = Vector2(-sin(heading), -cos(heading))
		var next: Vector2 = pos + fwd * speed * delta
		var ahead: Vector2 = pos + fwd * (speed * delta + 16.0)
		if not WorldData.is_water(next) or not WorldData.is_water(ahead):
			# find the nearest heading that still leads to open water
			var found: bool = false
			for k in range(1, 21):
				var cand: float = heading + turn_dir * float(k) * 0.30
				var cf: Vector2 = Vector2(-sin(cand), -cos(cand))
				if WorldData.is_water(pos + cf * 22.0) and WorldData.is_water(pos + cf * 70.0) and WorldData.is_water(pos + cf * 130.0):
					heading = cand
					found = true
					break
			if not found:
				heading += PI
			entry["heading"] = heading
		else:
			pos = next
			entry["pos"] = pos
			entry["heading"] = heading

		node.position = Vector3(pos.x, 0.06 + bob, pos.y)
		node.rotation = Vector3(pitch, heading, roll)

		# wake trails behind and shrinks when the boat is slow
		var wake: MeshInstance3D = entry["wake"] as MeshInstance3D
		if is_instance_valid(wake):
			var ripple: float = 0.85 + 0.15 * sin(_time * 2.6 + phase * 2.0)
			wake.scale = Vector3(beam * 0.85 * ripple, 1.0, wake_len * (speed / maxf(base_speed, 0.1)))
			wake.position.z = half_len + wake_len * 0.5 * (speed / maxf(base_speed, 0.1)) - 0.4


func _mat(color: Color, roughness: float = 0.5, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _add_box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = mat
	parent.add_child(instance)
	return instance


func _add_cyl(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO, top_radius: float = -1.0) -> MeshInstance3D:
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 2
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = mat
	parent.add_child(instance)
	return instance


func _add_prism(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh: PrismMesh = PrismMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.rotation = rot
	instance.material_override = mat
	parent.add_child(instance)
	return instance


func _build_boat(kind: String, index: int) -> Dictionary:
	var root: Node3D = Node3D.new()
	root.name = "Boat_%s_%d" % [kind, index]
	var white: StandardMaterial3D = _mat(Color(0.93, 0.94, 0.95), 0.42)
	var navy: StandardMaterial3D = _mat(Color(0.07, 0.13, 0.27), 0.5)
	var red: StandardMaterial3D = _mat(Color(0.62, 0.10, 0.08), 0.5)
	var dark: StandardMaterial3D = _mat(Color(0.05, 0.06, 0.07), 0.62)
	var deck: StandardMaterial3D = _mat(Color(0.72, 0.60, 0.42), 0.8)
	var glass: StandardMaterial3D = _mat(Color(0.08, 0.15, 0.23), 0.15, 0.25)
	var orange: StandardMaterial3D = _mat(Color(0.92, 0.42, 0.08), 0.5)
	var sail: StandardMaterial3D = _mat(Color(0.96, 0.95, 0.90), 0.85)
	var half_len: float = 4.0
	var beam: float = 2.2

	match kind:
		"speedboat":
			half_len = 3.8
			beam = 2.2
			_add_box(root, Vector3(beam, 0.56, half_len * 2.0), Vector3(0.0, 0.36, 0.0), white)
			_add_box(root, Vector3(beam * 0.98, 0.16, 0.6), Vector3(0.0, 0.5, -half_len + 0.2), navy)
			_add_box(root, Vector3(beam * 0.84, 0.16, half_len * 1.05), Vector3(0.0, 0.70, 0.45), deck)
			_add_box(root, Vector3(beam * 0.76, 0.44, 0.08), Vector3(0.0, 0.97, -0.55), glass)
			_add_box(root, Vector3(beam * 0.80, 0.10, 0.95), Vector3(0.0, 0.82, 0.15), navy)
			_add_box(root, Vector3(0.5, 0.72, 0.42), Vector3(0.0, 0.55, half_len + 0.14), dark)
		"yacht":
			half_len = 6.5
			beam = 3.8
			_add_box(root, Vector3(beam, 1.15, half_len * 2.0), Vector3(0.0, 0.56, 0.0), white)
			_add_box(root, Vector3(beam + 0.06, 0.2, half_len * 2.0), Vector3(0.0, 0.58, 0.0), navy)
			_add_box(root, Vector3(beam * 0.80, 1.0, 5.0), Vector3(0.0, 1.62, -0.4), white)
			_add_box(root, Vector3(beam * 0.82, 0.36, 3.6), Vector3(0.0, 1.78, -0.4), glass)
			_add_box(root, Vector3(beam * 0.62, 0.62, 2.2), Vector3(0.0, 2.42, -0.6), white)
			_add_box(root, Vector3(beam * 0.64, 0.28, 1.7), Vector3(0.0, 2.52, -0.6), glass)
			_add_cyl(root, 0.3, 0.5, Vector3(0.0, 2.98, 0.2), white)
			_add_cyl(root, 0.05, 1.0, Vector3(0.0, 3.6, 0.8), dark, Vector3(0.25, 0.0, 0.0))
			_add_prism(root, Vector3(beam * 0.55, 0.42, 2.4), Vector3(0.0, 1.28, -4.4), white)
		"sailboat":
			half_len = 5.0
			beam = 2.6
			_add_box(root, Vector3(beam, 1.0, half_len * 2.0), Vector3(0.0, 0.5, 0.0), white)
			_add_box(root, Vector3(beam + 0.04, 0.16, half_len * 2.0), Vector3(0.0, 0.58, 0.0), navy)
			_add_box(root, Vector3(beam * 0.66, 0.58, 2.8), Vector3(0.0, 1.25, 0.4), white)
			_add_box(root, Vector3(beam * 0.68, 0.22, 2.2), Vector3(0.0, 1.32, 0.4), glass)
			_add_cyl(root, 0.07, 11.0, Vector3(0.0, 6.2, -0.6), dark)
			_add_cyl(root, 0.05, 3.4, Vector3(0.0, 2.25, 0.95), dark, Vector3(PI * 0.5, 0.0, 0.0))
			_add_prism(root, Vector3(3.6, 8.4, 0.06), Vector3(1.75, 5.5, 0.75), sail)
			_add_prism(root, Vector3(2.2, 5.2, 0.05), Vector3(-1.1, 3.9, -1.35), sail)
		"ferry":
			half_len = 12.0
			beam = 5.6
			_add_box(root, Vector3(beam, 1.6, half_len * 2.0), Vector3(0.0, 0.8, 0.0), white)
			_add_box(root, Vector3(beam + 0.06, 0.34, half_len * 2.0), Vector3(0.0, 0.72, 0.0), orange)
			_add_box(root, Vector3(beam * 0.84, 0.16, half_len * 1.9), Vector3(0.0, 1.66, 0.0), deck)
			_add_box(root, Vector3(beam * 0.82, 1.55, 9.0), Vector3(0.0, 2.48, -1.0), white)
			_add_box(root, Vector3(beam * 0.84, 0.5, 7.5), Vector3(0.0, 2.75, -1.0), glass)
			_add_box(root, Vector3(beam * 0.72, 1.25, 6.2), Vector3(0.0, 3.88, -1.0), white)
			_add_box(root, Vector3(beam * 0.74, 0.44, 5.4), Vector3(0.0, 4.02, -1.0), glass)
			_add_cyl(root, 0.55, 2.2, Vector3(0.0, 5.4, 2.6), orange)
			_add_cyl(root, 0.58, 0.3, Vector3(0.0, 6.6, 2.6), dark)
			_add_cyl(root, 0.05, 2.2, Vector3(0.0, 6.3, -3.6), dark)
		"cargo":
			half_len = 23.0
			beam = 10.0
			_add_box(root, Vector3(beam, 3.2, half_len * 2.0), Vector3(0.0, 1.35, 0.0), navy)
			_add_box(root, Vector3(beam + 0.06, 0.8, half_len * 2.0), Vector3(0.0, 0.5, 0.0), red)
			_add_box(root, Vector3(beam * 0.96, 0.2, half_len * 1.95), Vector3(0.0, 3.0, 0.0), deck)
			_add_box(root, Vector3(8.0, 8.6, 8.0), Vector3(0.0, 7.2, 15.5), white)
			_add_box(root, Vector3(8.1, 0.55, 7.0), Vector3(0.0, 10.2, 15.4), glass)
			_add_cyl(root, 0.9, 3.4, Vector3(0.0, 12.8, 18.0), orange)
			_add_cyl(root, 0.94, 0.4, Vector3(0.0, 14.3, 18.0), dark)
			var box_colors: Array[StandardMaterial3D] = [
				_mat(Color(0.62, 0.16, 0.10), 0.6), _mat(Color(0.10, 0.28, 0.44), 0.6),
				_mat(Color(0.72, 0.52, 0.10), 0.6), _mat(Color(0.14, 0.36, 0.22), 0.6),
			]
			for row in range(3):
				for col in range(4):
					for layer in range(2):
						if (row + col + layer) % 5 == 4:
							continue
						var mat: Material = box_colors[(row * 3 + col + layer) % box_colors.size()]
						_add_box(root, Vector3(2.1, 2.5, 5.6),
							Vector3(-3.3 + float(col) * 2.2, 4.4 + float(layer) * 2.56, -15.0 + float(row) * 6.0), mat)
		"tug":
			half_len = 4.6
			beam = 3.0
			_add_box(root, Vector3(beam, 1.0, half_len * 2.0), Vector3(0.0, 0.48, 0.0), dark)
			_add_box(root, Vector3(beam + 0.04, 0.2, half_len * 2.0), Vector3(0.0, 0.52, 0.0), red)
			_add_box(root, Vector3(beam * 0.9, 0.14, half_len * 1.9), Vector3(0.0, 1.0, 0.0), deck)
			_add_box(root, Vector3(2.0, 1.25, 2.6), Vector3(0.0, 1.72, -0.3), white)
			_add_box(root, Vector3(2.04, 0.36, 2.0), Vector3(0.0, 1.88, -0.3), glass)
			_add_cyl(root, 0.32, 1.25, Vector3(0.0, 2.95, 0.6), orange)
			_add_cyl(root, 0.34, 0.18, Vector3(0.0, 3.62, 0.6), dark)
			for fz: float in [-1.9, 0.4, 2.2]:
				_add_cyl(root, 0.2, 0.85, Vector3(-beam * 0.5, 0.62, fz), dark, Vector3(PI * 0.5, 0.0, 0.0))
				_add_cyl(root, 0.2, 0.85, Vector3(beam * 0.5, 0.62, fz), dark, Vector3(PI * 0.5, 0.0, 0.0))
	return {"root": root, "half_len": half_len, "beam": beam}


func boat_count() -> int:
	return _boats.size()


func all_in_water() -> bool:
	if _boats.is_empty():
		return false
	for entry: Dictionary in _boats:
		if not WorldData.is_water(entry["pos"] as Vector2):
			return false
	return true


func boat_positions() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for entry: Dictionary in _boats:
		out.append(entry["pos"] as Vector2)
	return out
