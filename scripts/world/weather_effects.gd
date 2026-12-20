class_name WeatherEffects
extends Node3D
## Rain streaks that follow the active camera and pass the sky's wetness to the
## car so wet roads reduce tyre grip. All geometry and materials are procedural.

const RAIN_AMOUNT: int = 900
const LOW_RAIN_AMOUNT: int = 320
## Low trim steps from the 30 FPS governor (0 = Low default).
const TRIM_RAIN: Array[int] = [LOW_RAIN_AMOUNT, 220, 150, 90]
const RAIN_LIFETIME: float = 0.55
const RAIN_HEIGHT_OFFSET: float = 9.0

var sky: SkyController
var camera: Camera3D
var car: Car

var _rain: GPUParticles3D
var _quality_low: bool = false


func _ready() -> void:
	process_priority = 20
	_build_rain()


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.name = "Rain"
	_rain.amount = RAIN_AMOUNT
	_rain.lifetime = RAIN_LIFETIME
	_rain.preprocess = 0.35
	_rain.explosiveness = 0.0
	_rain.randomness = 0.35
	_rain.fixed_fps = 30
	_rain.interpolate = true
	_rain.fract_delta = true
	_rain.local_coords = false
	_rain.visibility_aabb = AABB(Vector3(-36.0, -30.0, -36.0), Vector3(72.0, 60.0, 72.0))
	_rain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rain.emitting = true
	_rain.amount_ratio = 1.0

	var process: ParticleProcessMaterial = ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process.emission_box_extents = Vector3(24.0, 0.5, 24.0)
	process.direction = Vector3(0.12, -1.0, 0.04)
	process.spread = 3.0
	process.initial_velocity_min = 20.0
	process.initial_velocity_max = 28.0
	process.gravity = Vector3(0.0, -9.8, 0.0)
	process.scale_min = 0.65
	process.scale_max = 1.25
	process.color = Color(0.72, 0.80, 0.92, 0.36)
	_rain.process_material = process

	var streak: QuadMesh = QuadMesh.new()
	streak.size = Vector2(0.016, 0.74)
	var streak_material: StandardMaterial3D = StandardMaterial3D.new()
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak_material.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	streak_material.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	streak_material.billboard_keep_scale = true
	streak_material.albedo_color = Color(0.82, 0.89, 0.97, 0.40)
	streak_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak_material.disable_receive_shadows = true
	streak.material = streak_material
	_rain.draw_pass_1 = streak
	add_child(_rain)


func quality_low() -> bool:
	return _quality_low


func set_quality_low(low: bool) -> void:
	_quality_low = low
	_apply_rain_amount()


func set_trim(level: int) -> void:
	if _rain == null:
		return
	if not _quality_low:
		_rain.amount = RAIN_AMOUNT
		return
	_rain.amount = TRIM_RAIN[clampi(level, 0, TRIM_RAIN.size() - 1)]


func _apply_rain_amount() -> void:
	if _rain != null:
		_rain.amount = LOW_RAIN_AMOUNT if _quality_low else RAIN_AMOUNT


func _process(_delta: float) -> void:
	if sky == null:
		return
	if car != null:
		car.road_wetness = sky.wetness
	if _rain == null:
		return
	var amount: float = clampf(sky.rain_amount, 0.0, 1.0)
	_rain.visible = amount > 0.02
	_rain.emitting = amount > 0.02
	_rain.amount_ratio = clampf(amount, 0.05, 1.0)
	if camera != null:
		global_position = camera.global_position + Vector3(0.0, RAIN_HEIGHT_OFFSET, 0.0)
