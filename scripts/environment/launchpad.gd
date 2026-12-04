class_name LaunchPad
extends Node3D
## Procedural launch complex: concrete apron, flame trench, hold-down clamps,
## service tower and lightning mast. Placed on the planet surface by the scene.

@export var pad_radius_m: float = 34.0
@export var pad_height_m: float = 2.0
@export var tower_height_m: float = 64.0


func _ready() -> void:
	_build()


func _build() -> void:
	var concrete := _material(Color(0.40, 0.42, 0.44), 0.05, 0.92)
	var dark_concrete := _material(Color(0.20, 0.21, 0.22), 0.05, 0.95)
	var steel := _material(Color(0.34, 0.35, 0.38), 0.75, 0.35)
	var yellow := _material(Color(0.72, 0.55, 0.12), 0.25, 0.55)

	# Main apron: its top surface sits exactly at pad_height_m.
	_add_mesh(
		"Apron",
		_cylinder(pad_radius_m, pad_height_m),
		Vector3(0.0, pad_height_m * 0.5, 0.0),
		concrete
	)
	# Flame trench running out from under the vehicle.
	_add_mesh(
		"FlameTrench",
		_box(Vector3(pad_radius_m * 2.4, 0.25, 13.0)),
		Vector3(0.0, pad_height_m + 0.12, 0.0),
		dark_concrete
	)
	# Steel deflector wedge behind the trench.
	_add_mesh(
		"Deflector",
		_box(Vector3(18.0, 1.4, 2.0)),
		Vector3(0.0, pad_height_m + 0.6, 9.0),
		steel
	)
	# Hold-down clamps.
	for i in 4:
		var angle: float = TAU * float(i) / 4.0 + PI * 0.25
		var offset := Vector3(cos(angle), 0.0, sin(angle)) * 3.4
		_add_mesh(
			"Clamp%d" % i,
			_box(Vector3(1.4, 2.2, 1.4)),
			Vector3(offset.x, pad_height_m + 1.1, offset.z),
			yellow
		)

	# Service tower: four legs with cross bracing.
	var tower_base := Vector3(28.0, 0.0, 0.0)
	var half: float = 3.4
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_add_mesh(
				"TowerLeg_%s_%s" % [int(sx), int(sz)],
				_box(Vector3(1.1, tower_height_m, 1.1)),
				tower_base + Vector3(sx * half, tower_height_m * 0.5, sz * half),
				steel
			)
	var levels: int = int(tower_height_m / 8.0)
	for level in levels:
		var y: float = 4.0 + float(level) * 8.0
		if y > tower_height_m - 2.0:
			break
		_add_mesh(
			"BraceX%d" % level,
			_box(Vector3(half * 2.0, 0.35, 0.35)),
			tower_base + Vector3(0.0, y, -half),
			steel
		)
		_add_mesh(
			"BraceZ%d" % level,
			_box(Vector3(0.35, 0.35, half * 2.0)),
			tower_base + Vector3(half, y, 0.0),
			steel
		)
	# Crew access arm reaching toward the capsule.
	_add_mesh(
		"AccessArm",
		_box(Vector3(24.0, 2.2, 2.6)),
		tower_base + Vector3(-12.0, tower_height_m - 10.0, 0.0),
		steel
	)
	# Lightning mast on top of the tower.
	_add_mesh(
		"LightningMast",
		_cylinder(0.35, 26.0),
		tower_base + Vector3(0.0, tower_height_m + 13.0, 0.0),
		steel
	)
	_add_mesh(
		"MastTip",
		_cylinder(0.12, 6.0),
		tower_base + Vector3(0.0, tower_height_m + 29.0, 0.0),
		yellow
	)

	# Floodlights so the pad reads at night / from altitude.
	for side: float in [-1.0, 1.0]:
		var light := OmniLight3D.new()
		light.name = "PadLight%s" % ("L" if side < 0.0 else "R")
		light.position = Vector3(side * 30.0, 10.0, -24.0)
		light.light_color = Color(1.0, 0.92, 0.78)
		light.light_energy = 3.0
		light.omni_range = 90.0
		light.shadow_enabled = false
		add_child(light)


func _add_mesh(node_name: String, mesh: Mesh, position: Vector3, material: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = position
	instance.material_override = material
	add_child(instance)
	return instance


func _cylinder(radius: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 40
	return mesh


func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh


func _material(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	return material
