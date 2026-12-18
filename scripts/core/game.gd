extends Node3D
## Port Melbourne: Drive - entry point. Builds the environment, the streamed
## city, the player car, traffic, HUD and the look pass, then hands over.

const SKY_SHADER_PATH: String = "res://shaders/sky.gdshader"
const POST_SHADER_PATH: String = "res://shaders/post_process.gdshader"

var car: Car
var camera_rig: CarCamera
var chunk_manager: ChunkManager
var traffic: TrafficManager
var hud: GameHud
var touch_controls: TouchControls
var sky_controller: SkyController
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var sky_material: ShaderMaterial
var post_material: ShaderMaterial
var surface: WorldSurface
var weather_effects: WeatherEffects

var _selftest: bool = false
var _soak: bool = false
var _selftest_time: float = 0.0
var _selftest_stage: int = 0
var _selftest_start: Vector3 = Vector3.ZERO
var _selftest_rain_wetness: float = 0.0
var _selftest_accel_speed: float = 0.0
var _selftest_brake_pos: Vector3 = Vector3.ZERO
var _selftest_abs_seen: bool = false


func _ready() -> void:
	randomize()
	_soak = _has_arg("--soak")
	_selftest = _has_arg("--selftest") or _soak

	_build_environment()
	_build_surface()
	_build_player()
	_build_traffic()
	_build_ui()
	_build_look_pass()
	_build_weather()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if not Input.get_connected_joypads().is_empty():
		hud.show_toast("Controller connected")

	set_process(true)
	print("Port Melbourne: Drive ready - %d roads, %d buildings, loaded in %d ms" % [
		WorldData.roads.size(), WorldData.buildings.size(), WorldData.load_ms
	])


func _has_arg(flag: String) -> bool:
	for arg: String in OS.get_cmdline_args():
		if arg == flag:
			return true
	for arg: String in OS.get_cmdline_user_args():
		if arg == flag:
			return true
	return false


func _build_environment() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-52.0, -35.0, 0.0)
	sun.light_energy = 1.4
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 420.0
	sun.directional_shadow_split_1 = 0.12
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.light_angular_distance = 0.6
	add_child(sun)

	var sky: Sky = Sky.new()
	sky_material = ShaderMaterial.new()
	sky_material.shader = load(SKY_SHADER_PATH) as Shader
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_128

	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_sky_contribution = 1.0
	environment.ambient_light_energy = 0.85
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.0
	environment.tonemap_white = 6.0
	environment.glow_enabled = true
	environment.glow_intensity = 0.55
	environment.glow_strength = 1.0
	environment.glow_bloom = 0.08
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 1.05
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.66, 0.76, 0.88)
	environment.fog_light_energy = 0.9
	environment.fog_density = 0.00075
	environment.fog_sky_affect = 0.35
	environment.fog_aerial_perspective = 0.25
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.04
	environment.adjustment_saturation = 1.07

	world_environment = WorldEnvironment.new()
	world_environment.name = "WorldEnvironment"
	world_environment.environment = environment
	add_child(world_environment)

	sky_controller = SkyController.new()
	sky_controller.name = "SkyController"
	add_child(sky_controller)
	sky_controller.setup(sun, environment, sky_material)


func _build_surface() -> void:
	surface = WorldSurface.new()
	surface.name = "Surface"
	add_child(surface)
	surface.build()


func _build_player() -> void:
	chunk_manager = ChunkManager.new()
	chunk_manager.name = "City"
	add_child(chunk_manager)

	car = Car.new()
	car.name = "Car"
	add_child(car)
	car.set_spawn(WorldData.spawn_transform())
	car.sank.connect(_on_car_sank)

	camera_rig = CarCamera.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.target = car

	chunk_manager.target = car


func _build_traffic() -> void:
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.target = car


func _build_ui() -> void:
	hud = GameHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.car = car
	hud.camera_rig = camera_rig
	hud.sky = sky_controller

	var touch_layer: CanvasLayer = CanvasLayer.new()
	touch_layer.name = "TouchLayer"
	touch_layer.layer = 2
	add_child(touch_layer)
	touch_controls = TouchControls.new()
	touch_controls.name = "TouchControls"
	touch_layer.add_child(touch_controls)
	touch_controls.car = car
	touch_controls.camera_requested.connect(_cycle_camera)
	touch_controls.weather_requested.connect(_cycle_weather)
	touch_controls.reset_requested.connect(_reset_car)
	touch_controls.headlights_requested.connect(_toggle_headlights)
	touch_controls.help_requested.connect(_toggle_help)


func _build_look_pass() -> void:
	var canvas: CanvasLayer = CanvasLayer.new()
	canvas.name = "LookPass"
	canvas.layer = 1
	add_child(canvas)
	var rect: ColorRect = ColorRect.new()
	rect.name = "PostProcess"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post_material = ShaderMaterial.new()
	post_material.shader = load(POST_SHADER_PATH) as Shader
	rect.material = post_material
	canvas.add_child(rect)


func _build_weather() -> void:
	weather_effects = WeatherEffects.new()
	weather_effects.name = "WeatherEffects"
	add_child(weather_effects)
	weather_effects.sky = sky_controller
	weather_effects.camera = camera_rig.camera
	weather_effects.car = car
	car.road_wetness = sky_controller.wetness


func _process(delta: float) -> void:
	if post_material != null and car != null:
		post_material.set_shader_parameter("speed", clampf(car.speed_kmh / 235.0, 0.0, 1.0))
	if _selftest:
		if car != null and car.abs_active:
			_selftest_abs_seen = true
		_selftest_tick(delta)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("camera_mode"):
		_cycle_camera()
	elif event.is_action_pressed("reset_car"):
		_reset_car()
	elif event.is_action_pressed("cycle_time"):
		_cycle_time()
	elif event.is_action_pressed("cycle_weather"):
		_cycle_weather()
	elif event.is_action_pressed("toggle_help"):
		_toggle_help()
	elif event.is_action_pressed("toggle_headlights"):
		_toggle_headlights()
	elif event.is_action_pressed("ui_cancel"):
		get_tree().quit()


func _cycle_camera() -> void:
	camera_rig.cycle_mode()


func _reset_car() -> void:
	car.reset_to_road()
	hud.show_toast("Reset to the nearest road")


func _cycle_time() -> void:
	sky_controller.cycle_preset()
	hud.show_toast("Time: %02d:%02d" % [int(sky_controller.time_of_day), int(fmod(sky_controller.time_of_day, 1.0) * 60.0)])


func _cycle_weather() -> void:
	sky_controller.cycle_weather()
	hud.show_toast("Weather: " + sky_controller.weather_name())


func _toggle_help() -> void:
	hud.toggle_help()


func _toggle_headlights() -> void:
	car.toggle_headlights()
	hud.show_toast("Headlights " + ("on" if car.headlights_on else "off"))


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if hud != null:
		hud.show_toast("Controller connected" if connected else "Controller disconnected")


func _on_car_sank() -> void:
	hud.show_toast("Salt water in the intake - back to the road")
	car.reset_to_road()


# ---------------------------------------------------------------------------
# Headless smoke test: godot --headless --path . -- --selftest
# ---------------------------------------------------------------------------

func _selftest_tick(delta: float) -> void:
	_selftest_time += delta
	if _selftest_stage == 0 and _selftest_time > 0.3:
		_selftest_stage = 1
		_selftest_start = car.global_position
		print("SELFTEST roads=%d buildings=%d chunks=%d load_ms=%d" % [
			WorldData.roads.size(), WorldData.buildings.size(),
			chunk_manager.loaded_chunk_count(), WorldData.load_ms
		])
		print("SELFTEST spawn=%s ground=%.2f water=%s" % [
			car.global_position, WorldData.driving_surface_height(Vector2(car.global_position.x, car.global_position.z)),
			WorldData.is_water(Vector2(car.global_position.x, car.global_position.z))
		])
		print("SELFTEST weather=%s wetness=%.2f rain=%.2f controller_ok=%s" % [
			sky_controller.weather_name(), sky_controller.wetness, sky_controller.rain_amount,
			str(_controller_ok())
		])
	elif _selftest_stage == 1 and _selftest_time > 2.3:
		_selftest_stage = 2
		print("SELFTEST settled pos=%s chunks=%d tris=%d colliders_ok=%s" % [
			car.global_position, chunk_manager.loaded_chunk_count(), chunk_manager.built_triangles,
			str(WorldData.nearest_road(Vector2(car.global_position.x, car.global_position.z), 60.0) != {})
		])
		_selftest_rain_wetness = sky_controller.wetness
		sky_controller.cycle_weather()
		print("SELFTEST weather_cycle -> %s" % sky_controller.weather_name())
		Input.action_press("accelerate")
	elif _selftest_stage == 2 and _selftest_time > (20.0 if _soak else 6.0):
		_selftest_stage = 3
		Input.action_release("accelerate")
		var travelled: float = car.global_position.distance_to(_selftest_start)
		print("SELFTEST drove=%.1fm speed=%.1fkm/h gear=%d rpm=%.0f travelled_ok=%s" % [
			travelled, car.speed_kmh, car.gear, car.rpm, str(travelled > 4.0 and chunk_manager.loaded_chunk_count() > 0)
		])
		_selftest_accel_speed = car.speed_kmh
		_selftest_brake_pos = car.global_position
		if _soak:
			_selftest_finish(travelled, true)
		else:
			Input.action_press("brake")
	elif _selftest_stage == 3 and _selftest_time > 7.2:
		_selftest_stage = 4
		Input.action_release("brake")
		var travelled: float = car.global_position.distance_to(_selftest_start)
		var brake_distance: float = car.global_position.distance_to(_selftest_brake_pos)
		var speed_after: float = car.speed_kmh
		# 1.2 s of full braking must scrub at least 15 km/h inside 30 m without reversing.
		var brake_ok: bool = _selftest_accel_speed > 25.0 and speed_after < _selftest_accel_speed - 15.0 \
			and brake_distance < 30.0 and car.speed_mps > -0.5
		print("SELFTEST braking from=%.1f to=%.1fkm/h distance=%.1fm abs=%s brake_ok=%s" % [
			_selftest_accel_speed, speed_after, brake_distance, str(_selftest_abs_seen), str(brake_ok)
		])
		_selftest_finish(travelled, brake_ok)


func _selftest_finish(travelled: float, brake_ok: bool) -> void:
	var weather_ok: bool = _selftest_rain_wetness > 0.8 and sky_controller.wetness < 0.6 and sky_controller.weather_name() == "CLEAR"
	var controller_ok: bool = _controller_ok()
	var ok: bool = travelled > 4.0 and chunk_manager.loaded_chunk_count() > 0 and weather_ok and controller_ok and brake_ok
	print("SELFTEST weather_ok=%s wetness=%.2f rain=%.2f controller_ok=%s" % [
		str(weather_ok), sky_controller.wetness, sky_controller.rain_amount, str(controller_ok)
	])
	print("SELFTEST %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _has_joypad_event(action: StringName) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			return true
	return false


func _controller_ok() -> bool:
	for action: StringName in [&"accelerate", &"brake", &"steer_left", &"steer_right", &"handbrake", &"camera_mode", &"reset_car", &"cycle_time", &"cycle_weather", &"toggle_headlights", &"toggle_help"]:
		if not _has_joypad_event(action):
			return false
	return true
