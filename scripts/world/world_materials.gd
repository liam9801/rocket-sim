class_name WorldMaterials
extends RefCounted
## Shared, cached materials for the whole city.

static var _cache: Dictionary = {}

const ASPHALT: String = "res://shaders/asphalt.gdshader"
const BUILDING: String = "res://shaders/building.gdshader"
const GROUND: String = "res://shaders/ground.gdshader"
const WATER: String = "res://shaders/water.gdshader"


static func _shader_material(key: String, path: String) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(path) as Shader
	_cache[key] = mat
	return mat


static func road() -> ShaderMaterial:
	return _shader_material("road", ASPHALT)


static func building() -> ShaderMaterial:
	return _shader_material("building", BUILDING)


static func ground() -> ShaderMaterial:
	return _shader_material("ground", GROUND)


static func water() -> ShaderMaterial:
	return _shader_material("water", WATER)


static func concrete() -> StandardMaterial3D:
	if _cache.has("concrete"):
		return _cache["concrete"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.61, 0.58)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.9
	mat.metallic = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["concrete"] = mat
	return mat


static func kerb() -> StandardMaterial3D:
	if _cache.has("kerb"):
		return _cache["kerb"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.52, 0.51, 0.48)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["kerb"] = mat
	return mat


static func rail() -> StandardMaterial3D:
	if _cache.has("rail"):
		return _cache["rail"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.20, 0.19, 0.18)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.55
	mat.metallic = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["rail"] = mat
	return mat


static func pier() -> StandardMaterial3D:
	if _cache.has("pier"):
		return _cache["pier"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.56, 0.55, 0.53)
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["pier"] = mat
	return mat


static func green() -> StandardMaterial3D:
	if _cache.has("green"):
		return _cache["green"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.95
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["green"] = mat
	return mat


static func set_night(amount: float) -> void:
	building().set_shader_parameter("night", amount)
	ground().set_shader_parameter("night", amount)


static func set_wetness(amount: float) -> void:
	road().set_shader_parameter("wetness", amount)
