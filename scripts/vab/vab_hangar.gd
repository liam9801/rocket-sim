class_name VABHangar
extends Node3D
## The assembly area. Deliberately open: a wide concrete apron under an open sky,
## with no walls, ceiling or door for the camera to fight with, the way a
## sandbox rocket builder usually presents the vehicle.
##
## Everything is built in code so the bay needs no imported art: the apron, the
## painted grid and centre line, the pad edge markings, a height post for
## measuring the stack and four flood lights.

const PAD_LENGTH := 80.0
const PAD_WIDTH := 60.0
const GROUND_SIZE := 1400.0
const GRID_STEP := 2.0
const MAJOR_EVERY := 5
const POST_HEIGHT := 140.0


func _ready() -> void:
	_build_ground()
	_build_grid()
	_build_markings()
	_build_height_post()
	_build_lights()


# --- Structure --------------------------------------------------------------

func _build_ground() -> void:
	_add_box(
		"Ground",
		Vector3(GROUND_SIZE, 0.4, GROUND_SIZE),
		Vector3(0.0, -0.35, 0.0),
		_material(Color(0.105, 0.115, 0.13), 0.05, 0.95)
	)
	# The apron the vehicle stands on, a touch lighter than the surrounding ground.
	_add_box(
		"Apron",
		Vector3(PAD_WIDTH, 0.3, PAD_LENGTH),
		Vector3(0.0, -0.15, 0.0),
		_material(Color(0.155, 0.17, 0.195), 0.08, 0.9)
	)


func _build_grid() -> void:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var minor := Color(0.19, 0.29, 0.36, 0.55)
	var major := Color(0.28, 0.56, 0.72, 0.85)
	var half_width: float = PAD_WIDTH * 0.5
	var half_length: float = PAD_LENGTH * 0.5
	var y: float = 0.03

	var steps_x: int = int(half_width / GRID_STEP)
	for i in range(-steps_x, steps_x + 1):
		var x: float = float(i) * GRID_STEP
		var color: Color = major if i % MAJOR_EVERY == 0 else minor
		vertices.append(Vector3(x, y, -half_length))
		vertices.append(Vector3(x, y, half_length))
		colors.append(color)
		colors.append(color)

	var steps_z: int = int(half_length / GRID_STEP)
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
	instance.name = "PadGrid"
	instance.mesh = mesh
	instance.material_override = material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _build_markings() -> void:
	var paint := _material(Color(0.74, 0.60, 0.16), 0.1, 0.6)
	var dark_paint := _material(Color(0.10, 0.11, 0.13), 0.1, 0.7)
	# Centre line running out of the pad.
	_add_box(
		"CentreLine",
		Vector3(0.4, 0.02, PAD_LENGTH * 0.92),
		Vector3(0.0, 0.02, 0.0),
		paint
	)
	# Painted pad edge and a launch mount square under the vehicle.
	var half_width: float = PAD_WIDTH * 0.5 - 1.0
	var half_length: float = PAD_LENGTH * 0.5 - 1.0
	_add_box("EdgeNorth", Vector3(PAD_WIDTH - 2.0, 0.02, 0.35), Vector3(0.0, 0.02, -half_length), paint)
	_add_box("EdgeSouth", Vector3(PAD_WIDTH - 2.0, 0.02, 0.35), Vector3(0.0, 0.02, half_length), paint)
	_add_box("EdgeWest", Vector3(0.35, 0.02, PAD_LENGTH - 2.0), Vector3(-half_width, 0.02, 0.0), paint)
	_add_box("EdgeEast", Vector3(0.35, 0.02, PAD_LENGTH - 2.0), Vector3(half_width, 0.02, 0.0), paint)
	# Hold-down mount ring around the base of the stack.
	for side: float in [-1.0, 1.0]:
		_add_box(
			"MountBar%s" % ("L" if side < 0.0 else "R"),
			Vector3(14.0, 0.06, 1.2),
			Vector3(0.0, 0.04, side * 7.0),
			dark_paint
		)


## Vertical measuring post, so the height of the stack is readable without a wall.
func _build_height_post() -> void:
	var post_x: float = -(PAD_WIDTH * 0.5 + 7.0)
	var post := _material(Color(0.22, 0.25, 0.29), 0.4, 0.6)
	var tick := _material(Color(0.62, 0.70, 0.78), 0.2, 0.6)
	_add_box(
		"HeightPost",
		Vector3(0.5, POST_HEIGHT, 0.5),
		Vector3(post_x, POST_HEIGHT * 0.5, 0.0),
		post
	)
	var metres: float = 0.0
	var index: int = 0
	while metres <= POST_HEIGHT:
		var length: float = 4.0 if index % 2 == 0 else 2.2
		_add_box(
			"HeightTick%d" % index,
			Vector3(length, 0.16, 0.18),
			Vector3(post_x + length * 0.5, metres, 0.0),
			tick
		)
		if index % 2 == 0 and index > 0:
			var label := Label3D.new()
			label.name = "HeightLabel%d" % index
			label.text = "%d m" % int(metres)
			label.font_size = 96
			label.pixel_size = 0.05
			label.modulate = Color(0.68, 0.78, 0.88, 0.9)
			label.outline_size = 12
			label.billboard = BaseMaterial3D.BILLBOARD_DISABLED
			label.position = Vector3(post_x + 5.0, metres, 0.0)
			label.rotation_degrees = Vector3(0.0, 90.0, 0.0)
			add_child(label)
		metres += 10.0
		index += 1


func _build_lights() -> void:
	# Two warm flood lights on the apron corners and a cool fill, so the open pad
	# still reads the shaded side of the vehicle.
	var positions: Array[Vector3] = [
		Vector3(-26.0, 24.0, 34.0),
		Vector3(26.0, 24.0, 34.0),
		Vector3(0.0, 40.0, -30.0),
	]
	for i in positions.size():
		var light := OmniLight3D.new()
		light.name = "PadFlood%d" % i
		light.position = positions[i]
		light.light_color = Color(1.0, 0.95, 0.86)
		light.light_energy = 2.6
		light.omni_range = 150.0
		light.omni_attenuation = 1.1
		light.shadow_enabled = false
		add_child(light)


# --- Helpers ----------------------------------------------------------------

func _add_box(node_name: String, box_size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	add_child(instance)
	return instance


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
