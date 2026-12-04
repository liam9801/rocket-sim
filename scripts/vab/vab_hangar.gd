class_name VABHangar
extends Node3D
## Procedural Vehicle Assembly Building bay.
##
## Everything is built in code so the hangar needs no imported art: a steel
## floor with a 2 m grid, side walls with columns, an open door wall, ceiling
## trusses, warm bay lights and a height gauge on the back wall that the rocket
## is measured against.

const BAY_WIDTH := 46.0
const BAY_DEPTH := 64.0
const BAY_HEIGHT := 52.0
const GRID_STEP := 2.0
const MAJOR_EVERY := 5


func _ready() -> void:
	_build_floor()
	_build_walls()
	_build_ceiling()
	_build_lights()
	_build_height_gauge()


# --- Structure --------------------------------------------------------------

func _build_floor() -> void:
	var slab := _box_mesh(Vector3(BAY_WIDTH, 0.5, BAY_DEPTH))
	_add_mesh("FloorSlab", slab, Vector3(0.0, -0.25, 0.0), _material(Color(0.15, 0.17, 0.2), 0.1, 0.9))
	# Painted centre line down the bay.
	_add_box(
		"CentreLine",
		Vector3(0.35, 0.02, BAY_DEPTH * 0.92),
		Vector3(0.0, 0.02, 0.0),
		_material(Color(0.72, 0.58, 0.16), 0.1, 0.6)
	)
	_build_grid()


func _build_grid() -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var minor := Color(0.17, 0.26, 0.32, 0.65)
	var major := Color(0.26, 0.52, 0.68, 0.95)
	var half_width: float = BAY_WIDTH * 0.5
	var half_depth: float = BAY_DEPTH * 0.5
	var y: float = 0.03

	var steps_x: int = int(half_width / GRID_STEP)
	for i in range(-steps_x, steps_x + 1):
		var x: float = float(i) * GRID_STEP
		var color: Color = major if i % MAJOR_EVERY == 0 else minor
		vertices.append(Vector3(x, y, -half_depth))
		vertices.append(Vector3(x, y, half_depth))
		colors.append(color)
		colors.append(color)

	var steps_z: int = int(half_depth / GRID_STEP)
	for i in range(-steps_z, steps_z + 1):
		var z: float = float(i) * GRID_STEP
		var color: Color = major if i % MAJOR_EVERY == 0 else minor
		vertices.append(Vector3(-half_width, y, z))
		vertices.append(Vector3(half_width, y, z))
		colors.append(color)
		colors.append(color)

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	var instance := MeshInstance3D.new()
	instance.name = "FloorGrid"
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _build_walls() -> void:
	var wall := _material(Color(0.19, 0.21, 0.25), 0.05, 0.95)
	var trim := _material(Color(0.30, 0.34, 0.39), 0.3, 0.7)
	var half_width: float = BAY_WIDTH * 0.5
	var half_depth: float = BAY_DEPTH * 0.5

	for side: float in [-1.0, 1.0]:
		_add_box(
			"WallSide%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.6, BAY_HEIGHT, BAY_DEPTH),
			Vector3(side * half_width, BAY_HEIGHT * 0.5, 0.0),
			wall
		)
		# Columns every 8 m along the wall.
		var index: int = 0
		var z: float = -half_depth + 8.0
		while z < half_depth:
			_add_box(
				"Column%s_%d" % ["L" if side < 0.0 else "R", index],
				Vector3(0.9, BAY_HEIGHT, 0.9),
				Vector3(side * (half_width - 0.7), BAY_HEIGHT * 0.5, z),
				trim
			)
			z += 8.0
			index += 1

	# Back wall.
	_add_box(
		"WallBack",
		Vector3(BAY_WIDTH, BAY_HEIGHT, 0.6),
		Vector3(0.0, BAY_HEIGHT * 0.5, -half_depth),
		wall
	)
	# Front wall split into two piers plus a lintel, leaving the bay door open.
	var pier_width: float = (BAY_WIDTH - 22.0) * 0.5
	for side: float in [-1.0, 1.0]:
		_add_box(
			"DoorPier%s" % ("L" if side < 0.0 else "R"),
			Vector3(pier_width, BAY_HEIGHT, 0.6),
			Vector3(side * (BAY_WIDTH - pier_width) * 0.5, BAY_HEIGHT * 0.5, half_depth),
			wall
		)
	_add_box(
		"DoorLintel",
		Vector3(BAY_WIDTH, BAY_HEIGHT - 34.0, 0.9),
		Vector3(0.0, 34.0 + (BAY_HEIGHT - 34.0) * 0.5, half_depth),
		trim
	)
	# Yellow hazard stripe around the door frame.
	for side: float in [-1.0, 1.0]:
		_add_box(
			"DoorStripe%s" % ("L" if side < 0.0 else "R"),
			Vector3(0.5, 33.0, 0.2),
			Vector3(side * 11.0, 16.5, half_depth - 0.4),
			_material(Color(0.72, 0.58, 0.16), 0.2, 0.55)
		)


func _build_ceiling() -> void:
	var steel := _material(Color(0.26, 0.29, 0.33), 0.6, 0.45)
	# Crane rails running the length of the bay.
	for side: float in [-1.0, 1.0]:
		_add_box(
			"CraneRail%s" % ("L" if side < 0.0 else "R"),
			Vector3(1.1, 1.4, BAY_DEPTH - 4.0),
			Vector3(side * 14.0, BAY_HEIGHT - 6.0, 0.0),
			steel
		)
	# Cross trusses.
	var z: float = -BAY_DEPTH * 0.5 + 8.0
	var index: int = 0
	while z < BAY_DEPTH * 0.5:
		_add_box(
			"Truss%d" % index,
			Vector3(BAY_WIDTH - 2.0, 0.7, 0.7),
			Vector3(0.0, BAY_HEIGHT - 3.0, z),
			steel
		)
		_add_box(
			"TrussBrace%d" % index,
			Vector3(0.4, 4.0, 0.4),
			Vector3(0.0, BAY_HEIGHT - 5.0, z),
			steel
		)
		z += 8.0
		index += 1
	# Crane trolley parked above the pad.
	_add_box("CraneTrolley", Vector3(4.0, 2.0, 5.0), Vector3(0.0, BAY_HEIGHT - 8.5, 6.0), steel)
	_add_box("CraneHook", Vector3(0.35, 6.0, 0.35), Vector3(0.0, BAY_HEIGHT - 12.5, 6.0), steel)


func _build_lights() -> void:
	var index: int = 0
	var z: float = -BAY_DEPTH * 0.5 + 12.0
	while z < BAY_DEPTH * 0.5:
		var light := OmniLight3D.new()
		light.name = "BayLight%d" % index
		light.position = Vector3(0.0, BAY_HEIGHT - 9.0, z)
		light.light_color = Color(1.0, 0.94, 0.84)
		light.light_energy = 3.2
		light.omni_range = 62.0
		light.omni_attenuation = 1.2
		light.shadow_enabled = false
		add_child(light)
		z += 16.0
		index += 1
	# Cooler fill light so the shaded side of the vehicle still reads.
	var fill := OmniLight3D.new()
	fill.name = "BayFill"
	fill.position = Vector3(-12.0, 20.0, 22.0)
	fill.light_color = Color(0.66, 0.80, 1.0)
	fill.light_energy = 1.4
	fill.omni_range = 70.0
	fill.shadow_enabled = false
	add_child(fill)


func _build_height_gauge() -> void:
	var gauge_x: float = -BAY_WIDTH * 0.5 + 1.2
	var z: float = -BAY_DEPTH * 0.5 + 0.8
	var tick_material := _material(Color(0.62, 0.70, 0.78), 0.2, 0.6)
	for i in 11:
		var metres: float = float(i) * 5.0
		var length: float = 1.8 if i % 2 == 0 else 1.1
		_add_box(
			"GaugeTick%d" % i,
			Vector3(0.18, 0.16, length),
			Vector3(gauge_x, metres, z + length * 0.5),
			tick_material
		)
		if i % 2 == 0 and i > 0:
			var label := Label3D.new()
			label.name = "GaugeLabel%d" % i
			label.text = "%d m" % int(metres)
			label.font_size = 96
			label.pixel_size = 0.012
			label.modulate = Color(0.68, 0.78, 0.88, 0.9)
			label.outline_size = 12
			label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			label.no_depth_test = false
			label.position = Vector3(gauge_x + 1.4, metres, z + 0.6)
			label.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			add_child(label)


# --- Helpers ----------------------------------------------------------------

func _add_mesh(node_name: String, mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	add_child(instance)
	return instance


func _add_box(node_name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	return _add_mesh(node_name, _box_mesh(size), position, material)


func _box_mesh(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
