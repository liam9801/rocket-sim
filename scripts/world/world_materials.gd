class_name WorldMaterials
extends RefCounted
## Shared, cached materials for the whole city.

static var _cache: Dictionary = {}
static var _low_detail: bool = false

const ASPHALT: String = "res://shaders/asphalt.gdshader"
const BUILDING: String = "res://shaders/building.gdshader"
const GROUND: String = "res://shaders/ground.gdshader"
const WATER: String = "res://shaders/water.gdshader"
const GLOW: String = "res://shaders/glow.gdshader"


static func _shader_material(key: String, path: String, with_noise: bool = false) -> ShaderMaterial:
	if _cache.has(key):
		return _cache[key] as ShaderMaterial
	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = load(path) as Shader
	if with_noise:
		# One shared texture made at startup; see WorldTextures.
		mat.set_shader_parameter("noise_tex", WorldTextures.noise_atlas())
	_cache[key] = mat
	return mat


static func road() -> ShaderMaterial:
	return _shader_material("road", ASPHALT, true)


static func building() -> ShaderMaterial:
	return _shader_material("building", BUILDING, true)


static func ground() -> ShaderMaterial:
	return _shader_material("ground", GROUND, true)


static func water() -> ShaderMaterial:
	return _shader_material("water", WATER)


## Additive lamp light pools and lamp heads, merged into each chunk mesh.
## `night` fades the layer out in daylight; it is set by `set_night()`.
static func glow() -> ShaderMaterial:
	return _shader_material("glow", GLOW)


## Cheapest vertex-coloured material, used for pavements, parks, piers and
## rails so a whole chunk needs only one surface for all of them.
static func flat() -> StandardMaterial3D:
	if _cache.has("flat"):
		return _cache["flat"] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.90
	mat.metallic = 0.0
	mat.metallic_specular = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["flat"] = mat
	return mat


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
	mat.roughness = 0.50
	mat.metallic = 0.60
	mat.metallic_specular = 0.55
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
	mat.metallic_specular = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_cache["green"] = mat
	return mat


static func set_night(amount: float) -> void:
	building().set_shader_parameter("night", amount)
	ground().set_shader_parameter("night", amount)
	water().set_shader_parameter("night", amount)
	glow().set_shader_parameter("night", amount)


static func set_wetness(amount: float) -> void:
	road().set_shader_parameter("wetness", amount)
	building().set_shader_parameter("wetness", amount)
	ground().set_shader_parameter("wetness", amount)
	# Wet asphalt mirrors street lights: lamp pools and lenses brighten.
	glow().set_shader_parameter("wet_boost", lerpf(1.0, 1.55, amount))


## Rain rings on the water surface while rain is falling (0 = calm day).
static func set_sun_glitter(amount: float) -> void:
	water().set_shader_parameter("sun_glitter", amount)


static func set_rain_rings(amount: float) -> void:
	water().set_shader_parameter("rain_rings", amount)
	ground().set_shader_parameter("rain_rings", amount)
	building().set_shader_parameter("rain_drips", amount)
	road().set_shader_parameter("rain_amount", amount)


## Drifting cloud shadows over roads and ground (strength 0..1). The
## shaders gate the tap behind their low_detail path themselves.
static func set_cloud_shadow(amount: float) -> void:
	road().set_shader_parameter("cloud_shadow", amount)
	ground().set_shader_parameter("cloud_shadow", amount)


## Faulty-lamp flicker in the glow layer (1 = a few lamps buzz and sputter).
static func set_lamp_flicker(amount: float) -> void:
	glow().set_shader_parameter("flicker_amount", amount)


## Low quality switches the world shaders to their cheaper paths (fewer noise
## lookups, no water ripples).
static func set_low_detail(low: bool) -> void:
	_low_detail = low
	var value: float = 1.0 if low else 0.0
	road().set_shader_parameter("low_detail", value)
	building().set_shader_parameter("low_detail", value)
	ground().set_shader_parameter("low_detail", value)
	water().set_shader_parameter("low_detail", value)


static func low_detail() -> bool:
	return _low_detail
