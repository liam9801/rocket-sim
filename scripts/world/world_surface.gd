class_name WorldSurface
extends Node3D
## Ground plane and the bay. The water plane uses the baked shoreline signed
## distance texture to carve the coast, so the harbour edge is smooth and foamy.

var ground_mesh_instance: MeshInstance3D
var water_mesh_instance: MeshInstance3D


func build() -> void:
	var centre: Vector2 = WorldData.bounds.get_center()
	# Very large planes so the sea and land reach the horizon (the water
	# shader only draws water where the shoreline mask says so).
	var size: Vector2 = WorldData.bounds.size + Vector2(48000.0, 48000.0)

	var ground_plane: PlaneMesh = PlaneMesh.new()
	ground_plane.size = size
	ground_plane.subdivide_width = 0
	ground_plane.subdivide_depth = 0
	ground_mesh_instance = MeshInstance3D.new()
	ground_mesh_instance.name = "Ground"
	ground_mesh_instance.mesh = ground_plane
	ground_mesh_instance.position = Vector3(centre.x, 0.0, centre.y)
	ground_mesh_instance.material_override = WorldMaterials.ground()
	ground_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mesh_instance)

	var sdf: Dictionary = WorldData.water_sdf
	if sdf.is_empty():
		return
	var water_material: ShaderMaterial = WorldMaterials.water()
	var texture_path: String = String(sdf.get("file", ""))
	if ResourceLoader.exists(texture_path):
		water_material.set_shader_parameter("shoreline_sdf", load(texture_path) as Texture2D)
	var origin: Array = sdf.get("origin", [0.0, 0.0]) as Array
	var mask_size: Array = sdf.get("size", [1.0, 1.0]) as Array
	var cell: float = float(sdf.get("cell", 80.0)) * 0.1
	water_material.set_shader_parameter("sdf_origin", Vector2(float(origin[0]) * 0.1, float(origin[1]) * 0.1))
	water_material.set_shader_parameter("sdf_size", Vector2(float(mask_size[0]) * cell, float(mask_size[1]) * cell))
	water_material.set_shader_parameter("sdf_range", float(sdf.get("range", 2000.0)) * 0.1)
	# Same shoreline data on the ground: it paints the sand beach band.
	var ground_material: ShaderMaterial = WorldMaterials.ground()
	if ResourceLoader.exists(texture_path):
		ground_material.set_shader_parameter("shoreline_sdf", load(texture_path) as Texture2D)
	ground_material.set_shader_parameter("sdf_origin", Vector2(float(origin[0]) * 0.1, float(origin[1]) * 0.1))
	ground_material.set_shader_parameter("sdf_size", Vector2(float(mask_size[0]) * cell, float(mask_size[1]) * cell))
	ground_material.set_shader_parameter("sdf_range", float(sdf.get("range", 2000.0)) * 0.1)

	var water_plane: PlaneMesh = PlaneMesh.new()
	water_plane.size = size
	water_mesh_instance = MeshInstance3D.new()
	water_mesh_instance.name = "Bay"
	water_mesh_instance.mesh = water_plane
	water_mesh_instance.position = Vector3(centre.x, 0.06, centre.y)
	water_mesh_instance.material_override = water_material
	water_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water_mesh_instance.extra_cull_margin = 40.0
	add_child(water_mesh_instance)
