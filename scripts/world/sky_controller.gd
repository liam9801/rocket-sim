class_name SkyController
extends Node
## Drives the sun, sky shader, fog and Melbourne weather through a day. Press T
## to jump between dawn, midday, golden hour and night; press Y to cycle weather.

const PRESETS: Array[float] = [7.1, 12.6, 18.4, 22.6]
const BASE_FOG_DENSITY: float = 0.00075

enum Weather { CLEAR, OVERCAST, DRIZZLE, RAIN }

var sun: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var time_of_day: float = 9.4
var day_length_minutes: float = 18.0
var running: bool = true

var weather: Weather = Weather.RAIN
var wetness: float = 1.0
var rain_amount: float = 1.0

var _target_wetness: float = 1.0
var _target_rain: float = 1.0
var _cloud_boost: float = 0.62
var _fog_multiplier: float = 3.0
var _sun_multiplier: float = 0.48
var _target_cloud_boost: float = 0.62
var _target_fog_multiplier: float = 3.0
var _target_sun_multiplier: float = 0.48
var _last_night: float = -1.0


func setup(p_sun: DirectionalLight3D, p_environment: Environment, p_sky: ShaderMaterial) -> void:
	sun = p_sun
	environment = p_environment
	sky_material = p_sky
	_set_weather_targets()
	wetness = _target_wetness
	rain_amount = _target_rain
	_cloud_boost = _target_cloud_boost
	_fog_multiplier = _target_fog_multiplier
	_sun_multiplier = _target_sun_multiplier
	apply()


func _process(delta: float) -> void:
	if not running:
		return
	time_of_day = fposmod(time_of_day + delta * 24.0 / (day_length_minutes * 60.0), 24.0)
	var blend: float = 1.0 - exp(-1.4 * delta)
	wetness = lerpf(wetness, _target_wetness, blend)
	rain_amount = lerpf(rain_amount, _target_rain, blend)
	_cloud_boost = lerpf(_cloud_boost, _target_cloud_boost, blend)
	_fog_multiplier = lerpf(_fog_multiplier, _target_fog_multiplier, blend)
	_sun_multiplier = lerpf(_sun_multiplier, _target_sun_multiplier, blend)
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


func cycle_weather() -> void:
	weather = ((weather as int) + 1) % 4 as Weather
	_set_weather_targets()
	apply()


func weather_name() -> String:
	match weather:
		Weather.CLEAR:
			return "CLEAR"
		Weather.OVERCAST:
			return "OVERCAST"
		Weather.DRIZZLE:
			return "DRIZZLE"
		_:
			return "RAIN"


func is_raining() -> bool:
	return rain_amount > 0.08


func set_time(hour: float) -> void:
	time_of_day = fposmod(hour, 24.0)
	apply()


func is_night() -> bool:
	var angle: float = (time_of_day - 6.0) / 12.0 * PI
	return sin(angle) < 0.02


func _set_weather_targets() -> void:
	match weather:
		Weather.CLEAR:
			_target_wetness = 0.06
			_target_rain = 0.0
			_target_cloud_boost = 0.0
			_target_fog_multiplier = 1.0
			_target_sun_multiplier = 1.0
		Weather.OVERCAST:
			_target_wetness = 0.22
			_target_rain = 0.0
			_target_cloud_boost = 0.35
			_target_fog_multiplier = 1.45
			_target_sun_multiplier = 0.72
		Weather.DRIZZLE:
			_target_wetness = 0.65
			_target_rain = 0.45
			_target_cloud_boost = 0.5
			_target_fog_multiplier = 2.1
			_target_sun_multiplier = 0.6
		Weather.RAIN:
			_target_wetness = 1.0
			_target_rain = 1.0
			_target_cloud_boost = 0.62
			_target_fog_multiplier = 3.0
			_target_sun_multiplier = 0.48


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

	sun.light_energy = 1.45 * daylight * _sun_multiplier
	sun.light_color = Color(1.0, 0.62, 0.36).lerp(Color(1.0, 0.97, 0.92), 1.0 - horizon_glow)
	sun.light_color = sun.light_color.lerp(Color(0.78, 0.84, 0.94), rain_amount * 0.45)
	sun.shadow_enabled = daylight > 0.06

	var cloud_amount: float = clampf(0.30 + 0.18 * (1.0 - daylight) + _cloud_boost, 0.0, 1.0)
	if sky_material != null:
		sky_material.set_shader_parameter("zenith_color", zenith)
		sky_material.set_shader_parameter("horizon_color", horizon)
		sky_material.set_shader_parameter("night", night)
		sky_material.set_shader_parameter("star_amount", clampf(night * 1.2 * (1.0 - rain_amount * 0.9), 0.0, 1.0))
		sky_material.set_shader_parameter("cloud_amount", cloud_amount)
		sky_material.set_shader_parameter("cloud_sharpness", lerpf(0.5, 0.28, rain_amount))

	var rain_fog: Color = Color(0.38, 0.42, 0.48)
	environment.background_energy_multiplier = lerpf(1.0, 0.55, night) * lerpf(1.0, 0.82, rain_amount)
	environment.ambient_light_energy = lerpf(0.95, 0.35, night) * lerpf(1.0, 0.86, rain_amount)
	environment.ambient_light_color = horizon.lerp(Color(0.35, 0.42, 0.6), night * 0.6).lerp(rain_fog, rain_amount * 0.35)
	environment.fog_light_color = horizon.lerp(rain_fog, rain_amount * 0.65)
	environment.fog_light_energy = lerpf(1.0, 0.45, night) * lerpf(1.0, 0.85, rain_amount)
	environment.fog_density = BASE_FOG_DENSITY * _fog_multiplier
	environment.tonemap_exposure = lerpf(1.0, 1.12, night) * lerpf(1.0, 0.94, rain_amount)

	WorldMaterials.set_wetness(wetness)
	if absf(night - _last_night) > 0.012:
		_last_night = night
		WorldMaterials.set_night(night)
