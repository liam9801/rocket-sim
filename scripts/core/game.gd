extends Node3D
## Port Melbourne: Drive - entry point. Builds the environment, the streamed
## city, the player car, Liam (on foot), traffic, people, police, boats,
## robberies, HUD, touch controls, the map, the pause menu and the look pass.
## Also owns driving/walking, wanted stars, focus mode, pause, map and selftest.

const SKY_SHADER_PATH: String = "res://shaders/sky.gdshader"
const POST_SHADER_PATH: String = "res://shaders/post_process.gdshader"

var car: Car
var camera_rig: CarCamera
var chunk_manager: ChunkManager
var traffic: TrafficManager
var hud: GameHud
var touch_controls: TouchControls
var player: Player
var people: PedestrianManager
var police: PoliceManager
var boats: BoatManager
var robberies: RobberyManager
var map_screen: MapScreen
var weapon_wheel: WeaponWheel
var phone_ui: PhoneUI
var pause_menu: PauseMenu
var sky_controller: SkyController
var sun: DirectionalLight3D
var world_environment: WorldEnvironment
var sky_material: ShaderMaterial
var post_material: ShaderMaterial
var surface: WorldSurface
var weather_effects: WeatherEffects

var in_vehicle: bool = true
var _paused: bool = false
var _map_open: bool = false
var wanted_stars: int = 0
var _evade_timer: float = 0.0
var _focus_now: bool = false

var _selftest: bool = false
var _soak: bool = false
var _selftest_time: float = 0.0
var _selftest_stage_time: float = 0.0
var _selftest_stage: int = 0
var _selftest_start: Vector3 = Vector3.ZERO
var _selftest_rain_wetness: float = 0.0
var _selftest_accel_speed: float = 0.0
var _selftest_brake_pos: Vector3 = Vector3.ZERO
var _selftest_abs_seen: bool = false
var _selftest_brake_ok: bool = false
var _selftest_foot_start: Vector3 = Vector3.ZERO
var _selftest_foot_moved: float = 0.0
var _selftest_foot_jump: float = 0.0
var _selftest_foot_ammo_before: int = 0
var _selftest_foot_ammo_after: int = 0
var _selftest_foot_reloaded: bool = false
var _selftest_foot_entered: bool = false
var _selftest_focus_on: bool = false
var _selftest_focus_off: bool = false
var _selftest_final_foot_ok: bool = false


func _ready() -> void:
	randomize()
	_soak = _has_arg("--soak")
	_selftest = _has_arg("--selftest") or _soak

	_build_environment()
	_build_surface()
	_build_player()
	_build_world_life()
	_build_traffic()
	_build_ui()
	_build_look_pass()
	_build_weather()
	var spawn_t: Transform3D = WorldData.spawn_transform()
	player.setup_pickups(spawn_t)
	people.prewarm(Vector2(spawn_t.origin.x, spawn_t.origin.z), 5)
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if not Input.get_connected_joypads().is_empty():
		hud.show_toast("Controller connected")

	set_process(true)
	set_physics_process(true)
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

	player = Player.new()
	player.name = "Player"
	player.car = car
	add_child(player)
	player.enter_vehicle_requested.connect(_try_enter_vehicle)
	player.phone_toggle_requested.connect(_toggle_phone)
	player.notice.connect(_on_player_notice)
	player.water_reset_requested.connect(_reset_player_on_foot)

	chunk_manager.target = car


func _build_world_life() -> void:
	people = PedestrianManager.new()
	people.name = "People"
	add_child(people)
	people.player = player
	people.car = car
	people.crime.connect(_on_crime)
	player.people = people
	player.knocked_out.connect(_on_player_knocked_out)

	police = PoliceManager.new()
	police.name = "Police"
	add_child(police)
	police.car = car
	police.player = player
	police.people = people
	police.busted.connect(_on_busted)

	boats = BoatManager.new()
	boats.name = "Boats"
	add_child(boats)

	robberies = RobberyManager.new()
	robberies.name = "Robberies"
	add_child(robberies)
	robberies.setup(WorldData.spawn_transform().origin)
	robberies.robbed.connect(_on_robbed)


func _build_traffic() -> void:
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.target = car
	traffic.player_car = car


func _build_ui() -> void:
	hud = GameHud.new()
	hud.name = "HUD"
	add_child(hud)
	hud.car = car
	hud.camera_rig = camera_rig
	hud.sky = sky_controller
	hud.player = player

	var touch_layer: CanvasLayer = CanvasLayer.new()
	touch_layer.name = "TouchLayer"
	touch_layer.layer = 2
	add_child(touch_layer)
	touch_controls = TouchControls.new()
	touch_controls.name = "TouchControls"
	touch_controls.car = car
	touch_controls.player = player
	touch_layer.add_child(touch_controls)
	touch_controls.camera_requested.connect(_cycle_camera)
	touch_controls.weather_requested.connect(_cycle_weather)
	touch_controls.reset_requested.connect(_reset_car)
	touch_controls.headlights_requested.connect(_toggle_headlights)
	touch_controls.help_requested.connect(_toggle_help)
	touch_controls.map_requested.connect(_open_map)
	touch_controls.pause_requested.connect(_open_pause)
	touch_controls.interact_requested.connect(_interact_pressed)

	var weapon_layer: CanvasLayer = CanvasLayer.new()
	weapon_layer.name = "WeaponLayer"
	weapon_layer.layer = 5
	add_child(weapon_layer)
	weapon_wheel = WeaponWheel.new()
	weapon_wheel.name = "WeaponWheel"
	weapon_wheel.player = player
	weapon_layer.add_child(weapon_wheel)

	var phone_layer: CanvasLayer = CanvasLayer.new()
	phone_layer.name = "PhoneLayer"
	phone_layer.layer = 4
	add_child(phone_layer)
	phone_ui = PhoneUI.new()
	phone_ui.name = "Phone"
	phone_ui.player = player
	phone_ui.sky = sky_controller
	phone_layer.add_child(phone_ui)

	pause_menu = PauseMenu.new()
	pause_menu.name = "PauseMenu"
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_resume_game)
	pause_menu.camera_requested.connect(_pause_camera)
	pause_menu.time_requested.connect(_pause_time)
	pause_menu.weather_requested.connect(_pause_weather)
	pause_menu.reset_car_requested.connect(_pause_reset)
	pause_menu.map_requested.connect(_pause_map)
	pause_menu.quit_requested.connect(_quit_game)

	var map_layer: CanvasLayer = CanvasLayer.new()
	map_layer.name = "MapLayer"
	map_layer.layer = 7
	add_child(map_layer)
	map_screen = MapScreen.new()
	map_screen.name = "MapScreen"
	map_screen.player = player
	map_screen.car = car
	map_screen.police = police
	map_screen.robberies = robberies
	map_layer.add_child(map_screen)
	map_screen.close_requested.connect(_close_map)
	hud.map_screen = map_screen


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
		var speed_value: float = clampf(car.speed_kmh / 235.0, 0.0, 1.0) if in_vehicle else 0.0
		post_material.set_shader_parameter("speed", speed_value)
	_update_wanted(delta)
	if hud != null:
		hud.wanted_stars = wanted_stars
	_update_robbery_hint()
	if _selftest:
		if car != null and car.abs_active:
			_selftest_abs_seen = true
		_selftest_tick(delta)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		_interact_pressed()
	_update_focus_state()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		_open_pause()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("open_map"):
		_open_map()
		get_viewport().set_input_as_handled()
		return
	if in_vehicle:
		if event.is_action_pressed("camera_mode"):
			_cycle_camera()
		elif event.is_action_pressed("reset_car"):
			_reset_car()
		elif event.is_action_pressed("cycle_time"):
			_cycle_time()
		elif event.is_action_pressed("cycle_weather"):
			_cycle_weather()
		elif event.is_action_pressed("toggle_headlights"):
			_toggle_headlights()
	if event.is_action_pressed("toggle_help"):
		_toggle_help()


# ---------------------------------------------------------------------------
# Driving <-> walking, pause, phone
# ---------------------------------------------------------------------------

func _interact_pressed() -> void:
	if _paused or _map_open or player == null:
		return
	if in_vehicle:
		if player.wheel_open:
			return
		_try_exit_vehicle()
	else:
		if player.wheel_open:
			return
		if robberies != null and not player.external_hint.is_empty():
			if robberies.try_interact(player.global_position):
				return
		player.try_interact()


func _try_exit_vehicle() -> void:
	if not in_vehicle:
		return
	if car.speed_kmh > 12.0:
		hud.show_toast("Slow down to get out")
		return
	var yaw: float = _car_forward_yaw()
	var exit_pos: Vector3 = _find_exit_position()
	in_vehicle = false
	car.set_driver_inside(false)
	player.enter_foot(car, exit_pos, yaw)
	camera_rig.set_active(false)
	player.set_foot_camera_current(true)
	_update_mode_targets()
	touch_controls.set_mode(false)
	phone_ui.visible = false
	_set_mouse_captured(true)


func _try_enter_vehicle() -> void:
	if in_vehicle or player == null:
		return
	if player.distance_to_car() > Player.INTERACT_RANGE:
		return
	in_vehicle = true
	player.leave_foot()
	car.set_driver_inside(true)
	camera_rig.set_active(true)
	if people != null:
		people.clear_cops()
	_update_mode_targets()
	touch_controls.set_mode(true)
	phone_ui.visible = false
	_set_mouse_captured(false)


func _car_forward_yaw() -> float:
	var forward: Vector3 = -car.global_transform.basis.z
	return atan2(-forward.x, -forward.z)


func _find_exit_position() -> Vector3:
	var ct: Transform3D = car.global_transform
	# driver side is on the right (Australian right-hand drive), then passenger side, rear, front
	var offsets: Array[Vector3] = [
		Vector3(1.45, 0.0, 0.15), Vector3(-1.45, 0.0, 0.15),
		Vector3(0.0, 0.0, 3.05), Vector3(0.0, 0.0, -3.05),
	]
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = 0.36
	shape.height = 1.8
	var first: Vector3 = Vector3.ZERO
	var have_first: bool = false
	for offset: Vector3 in offsets:
		var p: Vector3 = ct * offset
		p.y = WorldData.driving_surface_height(Vector2(p.x, p.z))
		if WorldData.is_water(Vector2(p.x, p.z)):
			continue
		if not have_first:
			first = p
			have_first = true
		var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		params.shape = shape
		params.transform = Transform3D(Basis.IDENTITY, p + Vector3(0.0, 0.95, 0.0))
		params.collision_mask = 1
		var exclude: Array[RID] = [car.get_rid()]
		params.exclude = exclude
		var hits: Array[Dictionary] = get_world_3d().direct_space_state.intersect_shape(params, 1)
		if hits.is_empty():
			return p
	if have_first:
		return first
	var fallback: Vector3 = ct.origin
	fallback.y = WorldData.driving_surface_height(Vector2(fallback.x, fallback.z))
	return fallback


func _update_mode_targets() -> void:
	var node: Node3D = car if in_vehicle else player
	chunk_manager.target = node
	traffic.target = node
	if police != null:
		police.in_vehicle = in_vehicle
	if weather_effects != null and player != null:
		weather_effects.camera = camera_rig.camera if in_vehicle else player.camera


func _reset_player_on_foot() -> void:
	if player == null:
		return
	var flat: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	var hit: Dictionary = WorldData.nearest_road(flat, 400.0)
	if hit.is_empty():
		return
	var road: RoadData = hit["road"] as RoadData
	var point: Vector2 = road.point_at_offset(float(hit["offset"]))
	player.teleport_on_foot(Vector3(point.x, 0.0, point.y))
	hud.show_toast("Back on dry land")


func _toggle_phone() -> void:
	if phone_ui == null or in_vehicle:
		return
	phone_ui.visible = not phone_ui.visible


func _on_player_notice(text: String) -> void:
	hud.show_toast(text)


func _open_pause() -> void:
	if _paused or _map_open:
		return
	_paused = true
	_focus_now = false
	Engine.time_scale = 1.0
	if player != null:
		player.focus_active = false
	touch_controls.reset_inputs()
	player.close_wheel(false)
	phone_ui.visible = false
	pause_menu.open(in_vehicle)
	_set_mouse_visible()
	get_tree().paused = true


func _resume_game() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	pause_menu.close()
	_set_mouse_captured(not in_vehicle)


func _pause_camera() -> void:
	_resume_game()
	_cycle_camera()


func _pause_time() -> void:
	_resume_game()
	_cycle_time()


func _pause_weather() -> void:
	_resume_game()
	_cycle_weather()


func _pause_reset() -> void:
	_resume_game()
	_reset_car()


func _pause_map() -> void:
	_resume_game()
	_open_map()


func _quit_game() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().quit()


# ---------------------------------------------------------------------------
# Liam's map, focus mode, wanted stars, robberies and police
# ---------------------------------------------------------------------------

func _open_map() -> void:
	if _paused or _map_open or map_screen == null:
		return
	_map_open = true
	_focus_now = false
	Engine.time_scale = 1.0
	player.focus_active = false
	player.external_hint = ""
	touch_controls.reset_inputs()
	player.close_wheel(false)
	phone_ui.visible = false
	map_screen.open()
	_set_mouse_visible()
	get_tree().paused = true


func _close_map() -> void:
	if not _map_open:
		return
	_map_open = false
	get_tree().paused = false
	map_screen.close()
	_set_mouse_captured(not in_vehicle)


func _update_focus_state() -> void:
	var want: bool = false
	if not _paused and not _map_open and player != null:
		var both: bool = Input.is_action_pressed("stick_left_click") and Input.is_action_pressed("stick_right_click")
		want = both or player.touch_focus
	_focus_now = want
	if player != null:
		player.focus_active = want
	var target_scale: float = Player.FOCUS_FACTOR if want else 1.0
	if not is_equal_approx(Engine.time_scale, target_scale):
		Engine.time_scale = target_scale


func _update_robbery_hint() -> void:
	if player == null or robberies == null:
		return
	if not in_vehicle and player.active_on_foot and not player.wheel_open and not _paused and not _map_open:
		player.external_hint = robberies.hint_at(player.global_position)
	else:
		player.external_hint = ""


func _on_crime(stars: int, reason: String) -> void:
	if stars <= 0:
		return
	var before: int = wanted_stars
	wanted_stars = clampi(wanted_stars + stars, 0, 5)
	_evade_timer = 0.0
	if wanted_stars != before:
		if police != null:
			police.set_wanted(wanted_stars)
		if hud != null:
			hud.wanted_stars = wanted_stars
			hud.show_toast("WANTED %d  ·  %s" % [wanted_stars, reason])


func _on_robbed(amount: int, spot_name: String, pos: Vector3) -> void:
	if player == null:
		return
	player.cash += amount
	if people != null:
		people.alert_robbery(pos, 30.0)
	_on_crime(2, "Robbery")
	if hud != null:
		hud.show_toast("Robbed $%d from %s - police alerted" % [amount, spot_name])


func _clear_wanted_state() -> void:
	wanted_stars = 0
	_evade_timer = 0.0
	if police != null:
		police.set_wanted(0)
	if people != null:
		people.clear_cops()
		people.calm_all()
	if hud != null:
		hud.wanted_stars = 0


func _update_wanted(delta: float) -> void:
	if wanted_stars <= 0 or police == null:
		return
	police.in_vehicle = in_vehicle
	var here: Vector3 = car.global_position if in_vehicle else player.global_position
	if police.active_count() > 0 and police.nearest_distance(here) > 85.0:
		_evade_timer += delta
		if _evade_timer >= 18.0:
			wanted_stars = maxi(0, wanted_stars - 1)
			if wanted_stars == 0:
				_clear_wanted_state()
				if hud != null:
					hud.show_toast("You lost the police")
			else:
				_evade_timer = 11.0
				police.set_wanted(wanted_stars)
				if hud != null:
					hud.show_toast("Wanted level down: %d" % wanted_stars)
	else:
		_evade_timer = 0.0


func _on_busted() -> void:
	if wanted_stars <= 0:
		return
	var fine: int = mini(player.cash, 150)
	player.cash = maxi(0, player.cash - fine)
	_clear_wanted_state()
	if in_vehicle:
		car.reset_to_road()
	if hud != null:
		hud.show_toast("BUSTED! Fine $%d" % fine)


func _on_player_knocked_out() -> void:
	var bill: int = mini(player.cash, 100)
	player.cash = maxi(0, player.cash - bill)
	_clear_wanted_state()
	player.restore_health()
	if in_vehicle:
		car.reset_to_road()
	else:
		_reset_player_on_foot()
	if hud != null:
		hud.show_toast("Liam was knocked out - medical bill $%d" % bill)


func _is_headless() -> bool:
	return DisplayServer.get_name() == "headless"


func _set_mouse_visible() -> void:
	if _is_headless():
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _set_mouse_captured(captured: bool) -> void:
	if _is_headless():
		return
	var touch_device: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if captured and not touch_device else Input.MOUSE_MODE_VISIBLE


func _cycle_camera() -> void:
	if not in_vehicle:
		return
	camera_rig.cycle_mode()


func _reset_car() -> void:
	if not in_vehicle:
		return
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
	if not in_vehicle:
		return
	car.toggle_headlights()
	hud.show_toast("Headlights " + ("on" if car.headlights_on else "off"))


func _on_joy_connection_changed(_device: int, connected: bool) -> void:
	if hud != null:
		hud.show_toast("Controller connected" if connected else "Controller disconnected")


func _on_car_sank() -> void:
	if in_vehicle:
		hud.show_toast("Salt water in the intake - back to the road")
	else:
		hud.show_toast("The car is in the water - back to the road")
	car.reset_to_road()


# ---------------------------------------------------------------------------
# Headless smoke test: godot --headless --path . -- --selftest
# ---------------------------------------------------------------------------

func _next_selftest_stage(stage: int) -> void:
	_selftest_stage = stage
	_selftest_stage_time = 0.0


func _selftest_tick(delta: float) -> void:
	_selftest_time += delta
	_selftest_stage_time += delta
	match _selftest_stage:
		0:
			if _selftest_time > 0.3:
				_next_selftest_stage(1)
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
		1:
			if _selftest_time > 2.3:
				_next_selftest_stage(2)
				print("SELFTEST settled pos=%s chunks=%d tris=%d colliders_ok=%s" % [
					car.global_position, chunk_manager.loaded_chunk_count(), chunk_manager.built_triangles,
					str(WorldData.nearest_road(Vector2(car.global_position.x, car.global_position.z), 60.0) != {})
				])
				_selftest_rain_wetness = sky_controller.wetness
				sky_controller.cycle_weather()
				print("SELFTEST weather_cycle -> %s" % sky_controller.weather_name())
				Input.action_press("accelerate")
		2:
			if _selftest_time > (20.0 if _soak else 6.0):
				_next_selftest_stage(3)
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
		3:
			if _selftest_time > 7.2:
				var brake_distance: float = car.global_position.distance_to(_selftest_brake_pos)
				var speed_after: float = car.speed_kmh
				# 1.2 s of full braking must scrub at least 15 km/h inside 30 m without reversing.
				var brake_ok: bool = _selftest_accel_speed > 25.0 and speed_after < _selftest_accel_speed - 15.0 \
					and brake_distance < 30.0 and car.speed_mps > -0.5
				print("SELFTEST braking from=%.1f to=%.1fkm/h distance=%.1fm abs=%s brake_ok=%s" % [
					_selftest_accel_speed, speed_after, brake_distance, str(_selftest_abs_seen), str(brake_ok)
				])
				Input.action_release("brake")
				_selftest_brake_ok = brake_ok
				Input.action_press("handbrake")
				_next_selftest_stage(4)
		4:
			if car.speed_kmh < 1.0 or _selftest_stage_time > 4.0:
				Input.action_release("handbrake")
				_next_selftest_stage(5)
				_interact_pressed()
				if not in_vehicle:
					_selftest_foot_start = player.global_position
		5:
			if _selftest_stage_time > 0.4:
				if player.active_on_foot:
					player.toggle_sprint()
				Input.action_press("move_forward")
				_next_selftest_stage(6)
		6:
			if _selftest_stage_time > 0.6:
				Input.action_release("move_forward")
				_selftest_foot_moved = player.global_position.distance_to(_selftest_foot_start)
				_selftest_foot_jump = player.global_position.y
				player.request_jump()
				_next_selftest_stage(7)
		7:
			if _selftest_stage_time > 0.2:
				_selftest_foot_jump = player.global_position.y - _selftest_foot_jump
				var w: WeaponDef = player.active_weapon()
				_selftest_foot_ammo_before = w.mag if w != null else 0
				Input.action_press("shoot_foot")
				_next_selftest_stage(8)
		8:
			if _selftest_stage_time > 0.2:
				Input.action_release("shoot_foot")
				var w: WeaponDef = player.active_weapon()
				_selftest_foot_ammo_after = w.mag if w != null else 0
				player.request_reload()
				_next_selftest_stage(9)
		9:
			if _selftest_stage_time > 1.6:
				var w: WeaponDef = player.active_weapon()
				_selftest_foot_reloaded = w != null and w.mag == w.mag_size
				# Walk back to the driver door, then get in.
				player.teleport_on_foot(car.global_transform * Vector3(1.45, 0.0, 0.15))
				_interact_pressed()
				_next_selftest_stage(10)
		10:
			if _selftest_stage_time > 0.3:
				_selftest_foot_entered = in_vehicle and player.active_on_foot == false
				var travelled: float = car.global_position.distance_to(_selftest_start)
				var foot_ok: bool = _selftest_foot_moved > 1.2 and _selftest_foot_jump > 0.2 \
					and _selftest_foot_ammo_after == _selftest_foot_ammo_before - 1 \
					and _selftest_foot_reloaded and _selftest_foot_entered
				print("SELFTEST foot moved=%.1fm jump=%.2fm ammo=%d->%d reloaded=%s back_in_car=%s foot_ok=%s" % [
					_selftest_foot_moved, _selftest_foot_jump, _selftest_foot_ammo_before, _selftest_foot_ammo_after,
					str(_selftest_foot_reloaded), str(_selftest_foot_entered), str(foot_ok)
				])
				if _soak:
					_selftest_finish(travelled, _selftest_brake_ok, foot_ok)
				else:
					_selftest_final_foot_ok = foot_ok
					Input.action_press("stick_left_click")
					Input.action_press("stick_right_click")
					_next_selftest_stage(11)
		11:
			if _selftest_stage_time > 0.18:
				_selftest_focus_on = Engine.time_scale < 0.9 and player.focus_active
				Input.action_release("stick_left_click")
				Input.action_release("stick_right_click")
				_next_selftest_stage(12)
		12:
			if _selftest_stage_time > 0.25:
				_selftest_focus_off = Engine.time_scale > 0.99 and not player.focus_active
				_open_map()
				var opened: bool = _map_open and get_tree().paused and map_screen.visible
				var wp: Vector2 = Vector2(car.global_position.x + 120.0, car.global_position.z + 80.0)
				map_screen.set_waypoint_at(wp)
				_close_map()
				var map_ok: bool = opened and not get_tree().paused and not _map_open \
					and not map_screen.visible and map_screen.has_waypoint() \
					and map_screen.waypoint_world().distance_to(wp) < 0.01
				_open_pause()
				pause_menu.show_help()
				var help_ok: bool = get_tree().paused and pause_menu.shows_help() and pause_menu.is_open()
				pause_menu.show_main()
				if pause_menu.shows_help():
					help_ok = false
				_resume_game()
				if get_tree().paused or pause_menu.is_open():
					help_ok = false
				var peds_ok: bool = people.ped_count() > 0 and people.all_walkers_on_footpath()
				var boats_ok: bool = boats.boat_count() > 0 and boats.all_in_water()
				var rob_ok: bool = robberies.spot_count() >= 3 and robberies.all_spots_clear_of_road_centre()
				var extra_ok: bool = _selftest_focus_on and _selftest_focus_off and map_ok and help_ok and peds_ok and boats_ok and rob_ok
				print("SELFTEST world focus_on=%s focus_off=%s map_ok=%s pause_help_ok=%s peds=%d footpath_ok=%s boats=%d water_ok=%s robberies=%d robberies_ok=%s extra_ok=%s" % [
					str(_selftest_focus_on), str(_selftest_focus_off), str(map_ok), str(help_ok),
					people.ped_count(), str(peds_ok), boats.boat_count(), str(boats_ok),
					robberies.spot_count(), str(rob_ok), str(extra_ok)
				])
				_selftest_finish(car.global_position.distance_to(_selftest_start), _selftest_brake_ok, _selftest_final_foot_ok and extra_ok)


func _selftest_finish(travelled: float, brake_ok: bool, foot_ok: bool = true) -> void:
	var weather_ok: bool = _selftest_rain_wetness > 0.8 and sky_controller.wetness < 0.6 and sky_controller.weather_name() == "CLEAR"
	var controller_ok: bool = _controller_ok()
	var ok: bool = travelled > 4.0 and chunk_manager.loaded_chunk_count() > 0 and weather_ok and controller_ok and brake_ok and foot_ok
	print("SELFTEST weather_ok=%s wetness=%.2f rain=%.2f controller_ok=%s" % [
		str(weather_ok), sky_controller.wetness, sky_controller.rain_amount, str(controller_ok)
	])
	print("SELFTEST %s" % ("PASS" if ok else "FAIL"))
	get_tree().quit(0 if ok else 1)


func _action_has_button(action: StringName, button_index: int) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		var joy_button: InputEventJoypadButton = event as InputEventJoypadButton
		if joy_button != null and joy_button.button_index == button_index:
			return true
	return false


func _action_has_axis(action: StringName, axis: int, axis_value: float) -> bool:
	for event: InputEvent in InputMap.action_get_events(action):
		var joy_motion: InputEventJoypadMotion = event as InputEventJoypadMotion
		if joy_motion != null and joy_motion.axis == axis and is_equal_approx(joy_motion.axis_value, axis_value):
			return true
	return false


func _controller_ok() -> bool:
	# Driving: LT brake, RT accelerator, A handbrake, LB weapon wheel,
	# RB shoot, X reload, Y exit, Menu pause, plus camera and D-pad extras.
	if not _action_has_axis(&"brake", 4, 1.0) or not _action_has_axis(&"accelerate", 5, 1.0):
		return false
	if not _action_has_axis(&"steer_left", 0, -1.0) or not _action_has_axis(&"steer_right", 0, 1.0):
		return false
	if not _action_has_button(&"handbrake", 0) or not _action_has_button(&"wheel_drive", 9):
		return false
	if not _action_has_button(&"shoot_drive", 10) or not _action_has_button(&"reload_drive", 2):
		return false
	if not _action_has_button(&"interact", 3) or not _action_has_button(&"pause_game", 6):
		return false
	if not _action_has_button(&"camera_mode", 1) or not _action_has_button(&"open_map", 4):
		return false
	if not _action_has_button(&"stick_left_click", 7) or not _action_has_button(&"stick_right_click", 8):
		return false
	if not _action_has_button(&"shift_down", 13) or not _action_has_button(&"shift_up", 14):
		return false
	if not _action_has_button(&"cycle_time", 11) or not _action_has_button(&"toggle_headlights", 12):
		return false
	# Walking: left stick move, L3 sprint, A jump, R3 cover, LT aim, RT shoot,
	# RB weapon wheel, X combat, Y interact, D-pad up phone, B reload, right stick look.
	if not _action_has_axis(&"move_left", 0, -1.0) or not _action_has_axis(&"move_right", 0, 1.0):
		return false
	if not _action_has_axis(&"move_forward", 1, -1.0) or not _action_has_axis(&"move_back", 1, 1.0):
		return false
	if not _action_has_axis(&"look_left", 2, -1.0) or not _action_has_axis(&"look_right", 2, 1.0):
		return false
	if not _action_has_axis(&"look_up", 3, -1.0) or not _action_has_axis(&"look_down", 3, 1.0):
		return false
	if not _action_has_button(&"jump", 0) or not _action_has_button(&"phone", 11):
		return false
	if not _action_has_axis(&"aim", 4, 1.0) or not _action_has_axis(&"shoot_foot", 5, 1.0):
		return false
	if not _action_has_button(&"wheel_foot", 10) or not _action_has_button(&"reload_foot", 1):
		return false
	if not _action_has_button(&"combat", 2) or not _action_has_button(&"weapon_prev", 13):
		return false
	if not _action_has_button(&"weapon_next", 14):
		return false
	return true
