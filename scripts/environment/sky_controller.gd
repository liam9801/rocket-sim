class_name SkyController
extends Node
## Drives the atmospheric sky gradient from the vessel's altitude above its
## current body and keeps the sun direction in sync with the scene's
## DirectionalLight3D.
##
## The Moon has no atmosphere, so its sky is black with stars the moment the
## vessel crosses into its sphere of influence; Mars keeps its thin haze.

var vessel: FlightController
var world_environment: WorldEnvironment
var sun: DirectionalLight3D

var _material: ShaderMaterial
## Body whose colours are currently in the shader, so they are only re-uploaded
## when the vehicle changes sphere of influence.
var _shader_body: String = ""


func setup(flight_controller: FlightController, environment: WorldEnvironment, sun_light: DirectionalLight3D) -> void:
	vessel = flight_controller
	world_environment = environment
	sun = sun_light
	if world_environment != null and world_environment.environment != null:
		var sky: Sky = world_environment.environment.sky
		if sky != null:
			sky.process_mode = Sky.PROCESS_MODE_REALTIME
			_material = sky.sky_material as ShaderMaterial
	_update_sky()


func _process(_delta: float) -> void:
	_update_sky()


func _update_sky() -> void:
	if vessel == null or vessel.planet == null:
		return
	var planet: PlanetData = vessel.planet
	var altitude: float = maxf(vessel.get_altitude_m(), 0.0)
	var density: float = 0.0
	if planet.has_atmosphere():
		var scale_height: float = maxf(planet.scale_height_m, 500.0)
		density = clampf(exp(-altitude / (scale_height * 1.1)), 0.0, 1.0)
		if altitude > planet.atmosphere_height_m:
			density = 0.0
	if _material == null:
		return
	# Every body has its own sky: blue on Earth, butterscotch on Mars, yellow
	# under the Venusian cloud deck and black on the airless bodies.
	if planet.body_name != _shader_body:
		_shader_body = planet.body_name
		_material.set_shader_parameter("zenith_color", planet.sky_color)
		_material.set_shader_parameter("horizon_color", planet.sky_horizon_color)
		_material.set_shader_parameter("ground_color", planet.surface_color.darkened(0.55))
	_material.set_shader_parameter("atmosphere_amount", density)
	_material.set_shader_parameter("star_brightness", clampf(1.0 - smoothstep(0.015, 0.22, density), 0.0, 1.0))
	if sun != null:
		# Direction pointing from the scene towards the sun.
		var toward_sun: Vector3 = sun.global_transform.basis.z.normalized()
		_material.set_shader_parameter("sun_direction", toward_sun)
