class_name SkyController
extends Node
## Drives the sun, sky shader and fog through a Melbourne day. Press T in game
## to jump between dawn, midday, golden hour and night.

const PRESETS: Array[float] = [7.1, 12.6, 18.4, 22.6]

var sun: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var time_of_day: float = 9.4
var day_length_minutes: float = 18.0
var running: bool = true

var _last_night: float = -1.0


func setup(p_sun: DirectionalLight3D, p_environment: Environment, p_sky: ShaderMaterial) -> void:
	sun = p_sun
	environment = p_environment
	sky_material = p_sky
	apply()


func _process(delta: float) -> void:
	if not running:
		return
	time_of_day = fposmod(time_of_day + delta * 24.0 / (day_length_minutes * 60.0), 24.0)
	apply()


func cycle_preset() -> void:
	var next: float = PRESETS[0]
	var best: float = INF
	for preset: float in PRESETS:
		if preset > time_of_day + 0.4 and preset - time_of_day < best:
			best = preset - time_of_day
			next = preset
	if best == INF:
		next = PRESETS[0]
	time_of_day = next
	apply()


func set_time(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	apply()


func is_night() -> bool:
	var angle: float = (time_of_day - 6.0) / 12.0 * PI
	return sin(angle) < 0.02


func apply() -> void:
	if sun == null or environment == null:
		return
	var angle: float = (time_of_day - 6.0) / 12.0 * PI
	var elevation: float = sin(angle) * 68.0
	var azimuth: float = -95.0 + (time_of_day - 6.0) * 16.5
	sun.rotation_degrees = Vector3(-clampf(elevation, -25.0, 89.0), azimuth, 0.0)

	var daylight: float = clampf(sin(angle) * 1.7, 0.0, 1.0)
	var horizon_glow: float = clampf(1.0 - absf(elevation) / 16.0, 0.0, 1.0)
	var night: float = clampf(1.0 - daylight * 1.35, 0.0, 1.0)

	var night_zenith: Color = Color(0.008, 0.014, 0.036)
	var day_zenith: Color = Color(0.09, 0.27, 0.58)
	var night_horizon: Color = Color(0.02, 0.03, 0.06)
	var day_horizon: Color = Color(0.66, 0.79, 0.94)
	var dusk_horizon: Color = Color(0.95, 0.52, 0.30)

	var zenith: Color = night_zenith.lerp(day_zenith, daylight)
	var horizon: Color = night_horizon.lerp(day_horizon, daylight)
	horizon = horizon.lerp(dusk_horizon, horizon_glow * 0.55)

	sun.light_energy = 1.45 * daylight
	sun.light_color = Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.97, 0.92), 1.0 - horizon_glow)
	sun.shadow_enabled = daylight > 0.06

	if sky_material != null:
		sky_material.set_shader_parameter("zenith_color", zenith)
		sky_material.set_shader_parameter("horizon_color", horizon)
		sky_material.set_shader_parameter("night", night)
		sky_material.set_shader_parameter("star_amount", clampf(night * 1.2, 0.0, 1.0))
		sky_material.set_shader_parameter("cloud_amount", 0.30 + 0.18 * (1.0 - daylight))

	environment.background_energy_multiplier = lerpf(1.0, 0.55, night)
	environment.ambient_light_energy = lerpf(0.95, 0.35, night)
	environment.ambient_light_color = horizon.lerp(Color(0.35, 0.42, 0.6), night * 0.6)
	environment.fog_light_color = horizon
	environment.fog_light_energy = lerpf(1.0, 0.45, night)
	environment.tonemap_exposure = lerpf(1.0, 1.12, night)

	if absf(night - _last_night) > 0.012:
		_last_night = night
		WorldMaterials.set_night(night)
