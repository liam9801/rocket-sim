class_name LocalTerrain
extends MeshInstance3D
## Curved ground patch around the launch site.
##
## The patch follows the planet's curvature (y = -(x^2 + z^2) / 2R) and fades out
## in its shader into the planet sphere, giving a correct horizon on the pad and a
## seamless hand-off to the globe once the rocket is high up. It is built
## explicitly from the flight scene so the planet radius has one source of truth.

@export var extent_m: float = 400000.0
@export_range(16, 320, 1) var segments: int = 160

var _planet_radius_m: float = 6371000.0


## Builds the patch mesh and material. Call once, before positioning the node.
func build(planet_radius_m: float) -> void:
	_planet_radius_m = maxf(planet_radius_m, 1000.0)
	mesh = _build_mesh()
	material_override = _build_material()
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-extent_m, -extent_m, -extent_m), Vector3(extent_m * 2.0, extent_m, extent_m * 2.0))


func _build_mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	var count: int = segments + 1

	for j in count:
		for i in count:
			var tx: float = float(i) / float(segments) * 2.0 - 1.0
			var tz: float = float(j) / float(segments) * 2.0 - 1.0
			# Denser vertices near the pad, coarser towards the horizon.
			var x: float = signf(tx) * pow(absf(tx), 1.55) * extent_m
			var z: float = signf(tz) * pow(absf(tz), 1.55) * extent_m
			var drop: float = (x * x + z * z) / (2.0 * _planet_radius_m)
			vertices.append(Vector3(x, -drop, z))
			normals.append(Vector3(x / _planet_radius_m, 1.0, z / _planet_radius_m).normalized())
			uvs.append(Vector2(x, z) / 1000.0)

	for j in segments:
		for i in segments:
			var a: int = j * count + i
			var b: int = a + 1
			var c: int = a + count
			var d: int = c + 1
			indices.append_array([a, c, b, b, c, d])

	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices

	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return surface


func _build_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader") as Shader
	material.set_shader_parameter("fade_start_m", extent_m * 0.38)
	material.set_shader_parameter("fade_end_m", extent_m * 0.82)
	return material
