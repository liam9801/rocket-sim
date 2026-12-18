class_name MeshKit
extends RefCounted
## Batches coloured primitives (boxes, cylinders, spheres) into one mesh with
## vertex colours, so a whole car, boat, house or sign is one draw call instead
## of dozens of separate MeshInstance3D nodes.

var _verts: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _colors: PackedColorArray = PackedColorArray()

static var _materials: Dictionary = {}


static func vertex_material(roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var key: String = "%d_%d" % [int(roughness * 100.0), int(metallic * 100.0)]
	if _materials.has(key):
		return _materials[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = roughness
	mat.metallic = metallic
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_materials[key] = mat
	return mat


static func glow_material(color: Color, energy: float = 2.5) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func is_empty() -> bool:
	return _verts.is_empty()


func _add_tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	var n: Vector3 = (b - a).cross(c - a)
	if n.length_squared() > 0.0000000001:
		n = n.normalized()
	else:
		n = Vector3.UP
	_verts.append(a)
	_verts.append(b)
	_verts.append(c)
	_normals.append(n)
	_normals.append(n)
	_normals.append(n)
	_colors.append(color)
	_colors.append(color)
	_colors.append(color)


func _add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_add_tri(a, b, c, color)
	_add_tri(a, c, d, color)


func box(size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshKit:
	var basis: Basis = Basis.from_euler(rot)
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var corners: Array[Vector3] = [
		Vector3(-hx, -hy, -hz), Vector3(hx, -hy, -hz), Vector3(hx, hy, -hz), Vector3(-hx, hy, -hz),
		Vector3(-hx, -hy, hz), Vector3(hx, -hy, hz), Vector3(hx, hy, hz), Vector3(-hx, hy, hz),
	]
	for i in range(8):
		corners[i] = pos + basis * corners[i]
	# -z, +z, -x, +x, -y, +y
	_add_quad(corners[0], corners[1], corners[2], corners[3], color)
	_add_quad(corners[5], corners[4], corners[7], corners[6], color)
	_add_quad(corners[4], corners[0], corners[3], corners[7], color)
	_add_quad(corners[1], corners[5], corners[6], corners[2], color)
	_add_quad(corners[4], corners[5], corners[1], corners[0], color)
	_add_quad(corners[3], corners[2], corners[6], corners[7], color)
	return self


func cylinder(
	radius: float, height: float, pos: Vector3, color: Color,
	sides: int = 10, rot: Vector3 = Vector3.ZERO, top_radius: float = -1.0
) -> MeshKit:
	var basis: Basis = Basis.from_euler(rot)
	var rt: float = radius if top_radius < 0.0 else top_radius
	var hy: float = height * 0.5
	var top_c: Vector3 = pos + basis * Vector3(0.0, hy, 0.0)
	var bot_c: Vector3 = pos + basis * Vector3(0.0, -hy, 0.0)
	var ring_top: Array[Vector3] = []
	var ring_bot: Array[Vector3] = []
	for i in range(sides):
		var a: float = TAU * float(i) / float(sides)
		var d: Vector3 = Vector3(cos(a), 0.0, sin(a))
		ring_top.append(top_c + basis * Vector3(d.x * rt, 0.0, d.z * rt))
		ring_bot.append(bot_c + basis * Vector3(d.x * radius, 0.0, d.z * radius))
	for i in range(sides):
		var j: int = (i + 1) % sides
		_add_quad(ring_bot[i], ring_bot[j], ring_top[j], ring_top[i], color)
		_add_tri(top_c, ring_top[i], ring_top[j], color)
		_add_tri(bot_c, ring_bot[j], ring_bot[i], color)
	return self


func sphere(radius: float, pos: Vector3, color: Color, segs: int = 8, rings: int = 4) -> MeshKit:
	for r in range(rings):
		var phi0: float = PI * float(r) / float(rings)
		var phi1: float = PI * float(r + 1) / float(rings)
		for s in range(segs):
			var th0: float = TAU * float(s) / float(segs)
			var th1: float = TAU * float(s + 1) / float(segs)
			var p00: Vector3 = pos + Vector3(sin(phi0) * cos(th0), cos(phi0), sin(phi0) * sin(th0)) * radius
			var p01: Vector3 = pos + Vector3(sin(phi0) * cos(th1), cos(phi0), sin(phi0) * sin(th1)) * radius
			var p10: Vector3 = pos + Vector3(sin(phi1) * cos(th0), cos(phi1), sin(phi1) * sin(th0)) * radius
			var p11: Vector3 = pos + Vector3(sin(phi1) * cos(th1), cos(phi1), sin(phi1) * sin(th1)) * radius
			if r == 0:
				_add_tri(p00, p10, p11, color)
			elif r == rings - 1:
				_add_tri(p00, p10, p01, color)
			else:
				_add_quad(p00, p10, p11, p01, color)
	return self


## Triangular prism: rectangular base (size.x by size.z) with a ridge along Z
## at the top of size.y (used for boat bows and sails).
func prism(size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO) -> MeshKit:
	var basis: Basis = Basis.from_euler(rot)
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var bl0: Vector3 = pos + basis * Vector3(-hx, -hy, -hz)
	var br0: Vector3 = pos + basis * Vector3(hx, -hy, -hz)
	var top0: Vector3 = pos + basis * Vector3(0.0, hy, -hz)
	var bl1: Vector3 = pos + basis * Vector3(-hx, -hy, hz)
	var br1: Vector3 = pos + basis * Vector3(hx, -hy, hz)
	var top1: Vector3 = pos + basis * Vector3(0.0, hy, hz)
	_add_tri(bl0, top0, br0, color)
	_add_tri(bl1, br1, top1, color)
	_add_quad(bl0, bl1, top1, top0, color)
	_add_quad(top0, top1, br1, br0, color)
	_add_quad(bl0, br0, br1, bl1, color)
	return self


func build_mesh() -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	if _verts.is_empty():
		return mesh
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colors
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func commit(
	parent: Node, roughness: float = 0.72, metallic: float = 0.0, shadows: bool = true, node_name: String = "KitMesh"
) -> MeshInstance3D:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = build_mesh()
	instance.material_override = vertex_material(roughness, metallic)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(instance)
	return instance
