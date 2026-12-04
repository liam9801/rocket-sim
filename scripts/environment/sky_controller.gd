class_name SkyController
extends Node
## Drives the atmospheric sky gradient from the vessel's altitude and keeps the
## sun direction in sync with the scene's DirectionalLight3D.

var vessel: FlightController
var world_environment: WorldEnvironment
var sun: DirectionalLight3D

var _material: ShaderMaterial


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
	if vessel == null:
		return
	var altitude: float = maxf(vessel.get_altitude_m(), 0.0)
	# Sky thickness falls off over roughly two scale heights.
	var density: float = clampf(exp(-altitude / 9000.0), 0.0, 1.0)
	if _material == null:
		return
	_material.set_shader_parameter("atmosphere_amount", density)
	_material.set_shader_parameter("star_brightness", clampf(1.0 - smoothstep(0.015, 0.22, density), 0.0, 1.0))
	if sun != null:
		# Direction pointing from the scene towards the sun.
		var toward_sun: Vector3 = sun.global_transform.basis.z.normalized()
		_material.set_shader_parameter("sun_direction", toward_sun)
