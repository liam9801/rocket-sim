class_name SkyController
extends Node
## Drives the sun, sky shader, fog and Melbourne weather through a day. Press T
## to jump between dawn, midday, golden hour and night; press Y to cycle weather.

const PRESETS: Array[float] = [7.1, 12.6, 18.4, 22.6]
const BASE_FOG_DENSITY: float = 0.00075

enum Weather { CLEAR, OVERCAST, DRIZZLE, RAIN }

var sun: DirectionalLight3D
## Cool fill light for the night, opposite the sun. It casts no shadows.
var moon: DirectionalLight3D
var environment: Environment
var sky_material: ShaderMaterial
var time_of_day: float = 9.4
var day_length_minutes: float = 18.0
var running: bool = true
## Low quality turns the sun shadow off, and the view distance sets the fog.
var shadows_allowed: bool = true
var view_fog_density: float = 0.00080

## The session starts on a clear, sunny Melbourne morning: blue sky, crisp
## shadows and dry roads with full grip. Press Y or use RAIN to cycle to
## overcast, drizzle or rain.
var weather: Weather = Weather.CLEAR
var wetness: float = 0.06
var rain_amount: float = 0.0

var _target_wetness: float = 0.06
var _target_rain: float = 0.0
var _cloud_boost: float = 0.0
var _fog_multiplier: float = 1.0
var _sun_multiplier: float = 1.0
var _target_cloud_boost: float = 0.0
var _target_fog_multiplier: float = 1.0
var _target_sun_multiplier: float = 1.0
var _last_night: float = -1.0
## 0 = full day, 1 = full night. Read by TrafficManager for lamp glows.
var night_factor: float = 0.0
var _last_wetness: float = -1.0
var _last_rain_rings: float = -1.0
var _last_cloud_shadow: float = -1.0
var _flash_level: float = 0.0
var _flash_timer: float = 3.0
var _rainbow: float = 0.0
var _aurora: float = 0.0
var _aurora_target: float = 0.0
var _last_aurora: float = -1.0
var _rainbow_target: float = 0.0
var _last_rainbow: float = -1.0


func setup(p_sun: DirectionalLight3D, p_environment: Environment, p_sky: ShaderMaterial) -> void:
	sun = p_sun
	environment = p_environment
	sky_material = p_sky
	if moon == null and sun != null and sun.get_parent() != null:
		moon = DirectionalLight3D.new()
		moon.name = "Moon"
		moon.light_color = Color(0.62, 0.72, 0.95)
		moon.light_energy = 0.0
		moon.light_specular = 0.35
		moon.shadow_enabled = false
		moon.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		moon.visible = false
		sun.get_parent().add_child(moon)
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
	_rainbow = lerpf(_rainbow, _rainbow_target, 1.0 - exp(-0.45 * delta))
	_aurora = lerpf(_aurora, _aurora_target, 1.0 - exp(-0.30 * delta))
	_update_lightning(delta)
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


## Jump straight to one weather state (used by the self-test).
func set_weather(next: Weather) -> void:
	weather = next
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


## Lightning during rain: random strikes flash the exposure and ambient
## for a few frames, with a soft thunder rumble.
func _update_lightning(delta: float) -> void:
	_flash_level = maxf(0.0, _flash_level - delta * 5.0)
	if rain_amount < 0.35:
		return
	_flash_timer -= delta
	if _flash_timer <= 0.0:
		trigger_lightning()
		_flash_timer = randf_range(4.0, 11.0)


## Fire one lightning flash now (also exercised by the self-test).
func trigger_lightning() -> void:
	_flash_level = randf_range(0.55, 1.0)
	Sfx.play(self, "thunder", -14.0, randf_range(0.9, 1.1))


func rainbow_strength() -> float:
	return _rainbow


func flash_level() -> float:
	return _flash_level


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
	night_factor = night
	var golden: float = horizon_glow * daylight

	# Sky dome colours: deep blue night, rich blue day, violet zenith and a
	# warm orange horizon at dawn and dusk. Rain washes everything to grey.
	var night_zenith: Color = Color(0.012, 0.024, 0.060)
	var day_zenith: Color = Color(0.065, 0.26, 0.62)
	var dusk_zenith: Color = Color(0.16, 0.20, 0.44)
	var night_horizon: Color = Color(0.035, 0.055, 0.10)
	var day_horizon: Color = Color(0.62, 0.78, 0.95)
	var dusk_horizon: Color = Color(1.0, 0.52, 0.25)
	var rain_sky: Color = Color(0.46, 0.50, 0.56)

	var zenith: Color = night_zenith.lerp(day_zenith, daylight)
	zenith = zenith.lerp(dusk_zenith, golden * 0.45)
	var horizon: Color = night_horizon.lerp(day_horizon, daylight)
	horizon = horizon.lerp(dusk_horizon, horizon_glow * 0.62)
	zenith = zenith.lerp(rain_sky * 0.72, rain_amount * 0.42)
	horizon = horizon.lerp(rain_sky, rain_amount * 0.55)

	var sun_warm: Color = Color(1.0, 0.56, 0.30)
	var sun_white: Color = Color(1.0, 0.96, 0.90)
	sun.light_energy = 1.55 * daylight * _sun_multiplier
	sun.light_color = sun_warm.lerp(sun_white, 1.0 - horizon_glow)
	sun.light_color = sun.light_color.lerp(Color(0.80, 0.85, 0.94), rain_amount * 0.45)
	sun.shadow_enabled = shadows_allowed and daylight > 0.06
	if moon != null:
		# Moonlight from the far side of the sky keeps night streets readable
		# once the sun is down. No shadows, so it costs almost nothing.
		moon.rotation_degrees = Vector3(-48.0, azimuth + 150.0, 0.0)
		moon.light_energy = 0.42 * clampf((night - 0.25) * 1.8, 0.0, 1.0) * lerpf(1.0, 0.55, rain_amount)
		moon.visible = moon.light_energy > 0.005

	var cloud_amount: float = clampf(0.30 + 0.18 * (1.0 - daylight) + _cloud_boost, 0.0, 1.0)
	var star_amount: float = clampf(night * 1.2 * (1.0 - rain_amount * 0.92), 0.0, 1.0)
	var moon_amount: float = clampf((night - 0.12) * 1.6, 0.0, 1.0) * (1.0 - rain_amount * 0.85) * (1.0 - cloud_amount * 0.45)
	if sky_material != null:
		sky_material.set_shader_parameter("zenith_color", zenith)
		sky_material.set_shader_parameter("horizon_color", horizon)
		sky_material.set_shader_parameter("night", night)
		sky_material.set_shader_parameter("star_amount", star_amount)
		sky_material.set_shader_parameter("moon_amount", moon_amount)
		sky_material.set_shader_parameter("cloud_amount", cloud_amount)
		sky_material.set_shader_parameter("cloud_sharpness", lerpf(0.5, 0.28, rain_amount))
	sky_material.set_shader_parameter("shooting", clampf(night * (1.0 - cloud_amount * 0.8) * (1.0 - rain_amount), 0.0, 1.0))
	_rainbow_target = clampf(daylight - 0.15, 0.0, 1.0) * clampf(wetness * 2.2, 0.0, 1.0) * clampf(1.0 - rain_amount * 6.0, 0.0, 1.0)
	if absf(_rainbow - _last_rainbow) > 0.01:
		_last_rainbow = _rainbow
		sky_material.set_shader_parameter("rainbow", _rainbow)
	_aurora_target = clampf(night * (1.0 - cloud_amount * 0.85) * (1.0 - rain_amount * 1.5), 0.0, 1.0)
	if absf(_aurora - _last_aurora) > 0.01:
		_last_aurora = _aurora
		sky_material.set_shader_parameter("aurora", _aurora)
	WorldMaterials.set_sun_glitter(clampf(daylight, 0.0, 1.0) * clampf(1.0 - rain_amount * 0.7, 0.0, 1.0))

	# Atmosphere: the night stays readable (dim blue ambient, lifted exposure),
	# fog takes the horizon colour so distant city blocks melt into the sky.
	var rain_fog: Color = Color(0.40, 0.45, 0.52)
	environment.background_energy_multiplier = lerpf(1.0, 0.62, night) * lerpf(1.0, 0.84, rain_amount)
	environment.ambient_light_energy = lerpf(1.0, 0.62, night) * lerpf(1.0, 0.92, rain_amount)
	environment.ambient_light_color = horizon.lerp(Color(0.36, 0.44, 0.64), night * 0.55).lerp(rain_fog, rain_amount * 0.30)
	environment.fog_light_color = horizon.lerp(rain_fog, rain_amount * 0.60)
	environment.fog_light_energy = lerpf(1.0, 0.58, night) * lerpf(1.0, 0.88, rain_amount)
	environment.fog_density = view_fog_density * _fog_multiplier
	environment.fog_sky_affect = lerpf(0.35, 0.55, rain_amount)
	environment.fog_aerial_perspective = lerpf(0.25, 0.40, 1.0 - night)
	environment.tonemap_exposure = lerpf(1.04, 1.18, night) * lerpf(1.0, 0.95, rain_amount)
	if _flash_level > 0.001:
		environment.tonemap_exposure += _flash_level * 0.6
		environment.ambient_light_energy *= 1.0 + _flash_level * 0.7
		environment.background_energy_multiplier *= 1.0 + _flash_level * 0.8
	if environment.adjustment_enabled:
		environment.adjustment_brightness = 1.0
		environment.adjustment_contrast = 1.06
		environment.adjustment_saturation = lerpf(1.14, 0.96, rain_amount)
	if environment.glow_enabled:
		environment.glow_intensity = lerpf(0.58, 0.72, night)
		environment.glow_bloom = lerpf(0.07, 0.11, night)
		environment.glow_hdr_threshold = lerpf(1.05, 0.95, night)

	if absf(wetness - _last_wetness) > 0.004:
		_last_wetness = wetness
		WorldMaterials.set_wetness(wetness)
	if absf(night - _last_night) > 0.012:
		_last_night = night
		WorldMaterials.set_night(night)
	if absf(rain_amount - _last_rain_rings) > 0.02:
		_last_rain_rings = rain_amount
		WorldMaterials.set_rain_rings(rain_amount)
	var cloud_shadow: float = clampf(cloud_amount, 0.0, 1.0) * clampf(daylight, 0.0, 1.0) * (1.0 - rain_amount * 0.55)
	if absf(cloud_shadow - _last_cloud_shadow) > 0.02:
		_last_cloud_shadow = cloud_shadow
		WorldMaterials.set_cloud_shadow(cloud_shadow)
