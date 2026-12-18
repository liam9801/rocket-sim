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
var _post_rect: ColorRect
var _quality_low: bool = false
var surface: WorldSurface
var weather_effects: WeatherEffects
var home: HomeManager
var shops: ShopManager
var shop_ui: ShopUI
var death_overlay: DeathOverlay

## Heat needed for 1-5 wanted stars (crimes add heat points slowly).
const HEAT_THRESHOLDS: Array[float] = [12.0, 32.0, 56.0, 80.0, 104.0]

var in_vehicle: bool = true
var _paused: bool = false
var _map_open: bool = false
var _shop_open: bool = false
var wanted_stars: int = 0
var _heat: float = 0.0
var _evade_timer: float = 0.0
var _evade_tick: float = 0.0
var _focus_now: bool = false
var _dying_active: bool = false
var _dying_timer: float = 0.0
var _death_bill: int = 0
var _crash_sfx_cd: float = 0.0
var _talk_ped: int = -1
var _talk_lines: Array[String] = []
var _talk_line_index: int = 0
var _talk_speaker: String = ""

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
	if not _selftest:
		_quality_low = _load_quality()
	_apply_quality(_quality_low)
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

	# Liam's house at 139 Cruikshank St (replaces its baked OSM building) and
	# the supermarkets / gun shops.
	home = HomeManager.new()
	home.name = "Home"
	add_child(home)

	shops = ShopManager.new()
	shops.name = "Shops"
	add_child(shops)
	var avoid: Array[Vector2] = [home.house_center(), Vector2(home.door_pos().x, home.door_pos().z)]
	for rspot: Dictionary in robberies.spots():
		avoid.append(rspot["pos"] as Vector2)
	shops.setup(WorldData.spawn_transform().origin, avoid)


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
	touch_controls.quality_requested.connect(_toggle_quality)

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
	pause_menu.quality_requested.connect(_pause_quality)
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
	map_screen.home = home
	map_screen.shops = shops
	hud.map_screen = map_screen
	hud.set_world_markers(home, shops)

	# Shop / supermarket interface (layer 8, works while the game is paused)
	shop_ui = ShopUI.new()
	shop_ui.name = "ShopUI"
	shop_ui.shop = shops
	shop_ui.player = player
	add_child(shop_ui)
	shop_ui.close_requested.connect(_close_shop)
	shop_ui.purchased.connect(_on_shop_purchased)

	# WASTED overlay (above the weapon wheel)
	var death_layer: CanvasLayer = CanvasLayer.new()
	death_layer.name = "DeathLayer"
	death_layer.layer = 6
	add_child(death_layer)
	death_overlay = DeathOverlay.new()
	death_overlay.name = "DeathOverlay"
	death_layer.add_child(death_overlay)

	if car != null:
		car.crashed.connect(_on_car_crashed)
	if traffic != null:
		traffic.crashed.connect(_on_traffic_crashed)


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
	_post_rect = rect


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
	_crash_sfx_cd = maxf(0.0, _crash_sfx_cd - delta)
	_update_talk_state()
	_update_wanted(delta)
	if _dying_active:
		_dying_timer -= delta
		if _dying_timer <= 0.0:
			_finish_death_respawn()
	if hud != null:
		hud.wanted_stars = wanted_stars
	_update_external_hints()
	if _selftest:
		if car != null and car.abs_active:
			_selftest_abs_seen = true
		_selftest_tick(delta)


func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("interact"):
		_interact_pressed()
	if Input.is_action_just_pressed("drink_zombik") and not in_vehicle and player != null:
		if not _paused and not _map_open and not _shop_open and not _dying_active:
			player.drink_zombik()
	_update_focus_state()


func _unhandled_input(event: InputEvent) -> void:
	if _paused or _map_open or _shop_open or _dying_active:
		return
	if event.is_action_pressed("map_close") and _talk_ped >= 0:
		_end_talk()
		get_viewport().set_input_as_handled()
		return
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
	elif car != null and car.needs_tow() and event.is_action_pressed("reset_car"):
		_reset_car()
	if event.is_action_pressed("toggle_help"):
		_toggle_help()


# ---------------------------------------------------------------------------
# Driving <-> walking, pause, phone
# ---------------------------------------------------------------------------

func _interact_pressed() -> void:
	if _paused or _map_open or _shop_open or _dying_active or player == null:
		return
	if in_vehicle:
		if player.wheel_open:
			return
		_try_exit_vehicle()
		return
	if player.wheel_open or player.dying:
		return
	# active conversation: Y advances the line
	if _talk_ped >= 0:
		_advance_talk()
		return
	# shops (supermarkets / gun shops)
	if shops != null:
		var shop_idx: int = shops.try_interact(player.global_position)
		if shop_idx >= 0:
			_open_shop(shop_idx)
			return
	# Liam's house at 139 Cruikshank St
	if home != null and home.try_interact(player.global_position):
		_on_home_changed()
		return
	# robbery shops
	if robberies != null and robberies.try_interact(player.global_position):
		return
	# hold LT near a pedestrian, then Y to talk
	if people != null and (Input.is_action_pressed("aim") or player.touch_aim or player.aiming):
		var cand: int = people.talk_candidate(player.global_position, player.look_yaw, true)
		if cand >= 0:
			_start_talk(cand)
			return
	# steal any traffic car (or a police car) you are standing next to
	if traffic != null:
		var t_idx: int = traffic.steal_candidate(player.global_position)
		if t_idx >= 0:
			_steal_traffic_car(t_idx)
			return
	if police != null:
		var p_idx: int = police.steal_candidate(player.global_position)
		if p_idx >= 0 and _steal_police_car(p_idx):
			return
	player.try_interact()


func _try_exit_vehicle() -> void:
	if not in_vehicle:
		return
	if car.speed_kmh > 12.0 and not car.flooded:
		hud.show_toast("Slow down to get out")
		return
	var yaw: float = _car_forward_yaw()
	var exit_pos: Vector3 = _find_exit_position()
	var was_flooded: bool = car.flooded or car.needs_tow()
	car.open_door(1.5)
	in_vehicle = false
	car.set_driver_inside(false)
	player.enter_foot(car, exit_pos, yaw)
	player.play_exit_anim()
	camera_rig.set_active(false)
	player.set_foot_camera_current(true)
	_update_mode_targets()
	touch_controls.set_mode(false)
	phone_ui.visible = false
	_set_mouse_captured(true)
	if was_flooded:
		hud.show_toast("Car flooded - get clear, then press R (Pause > RESET TO ROAD) to tow it back", 4.2)


func _try_enter_vehicle() -> void:
	if in_vehicle or player == null or _dying_active:
		return
	if player.distance_to_car() > Player.INTERACT_RANGE:
		return
	_end_talk()
	car.close_door()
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
	if not in_vehicle and home != null and home.at_home and home.stream_anchor() != null:
		# keep streaming the city around the house while Liam is indoors
		node = home.stream_anchor()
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
	if _paused or _map_open or _shop_open or _dying_active:
		return
	_end_talk()
	_paused = true
	_focus_now = false
	Engine.time_scale = 1.0
	if player != null:
		player.focus_active = false
	touch_controls.reset_inputs()
	player.close_wheel(false)
	phone_ui.visible = false
	pause_menu.open(in_vehicle, in_vehicle or (car != null and car.needs_tow()))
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


func _pause_quality() -> void:
	_toggle_quality()


# ---------------------------------------------------------------------------
# Graphics quality (Low / High) and FPS counter
# ---------------------------------------------------------------------------

func _quality_path() -> String:
	return "user://port_melbourne.cfg"


func _load_quality() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return false
	return bool(cfg.get_value("video", "low_quality", false))


func _save_quality() -> void:
	if _selftest:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("video", "low_quality", _quality_low)
	cfg.save(_quality_path())


func _toggle_quality() -> void:
	_quality_low = not _quality_low
	_apply_quality(_quality_low)
	_save_quality()
	if hud != null:
		hud.show_toast("GRAPHICS: %s" % ("LOW · shadows and glow off, shorter view, 8 cars" if _quality_low else "HIGH · full shadows, glow, view, 14 cars"))


func _apply_quality(low: bool) -> void:
	_quality_low = low
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.glow_enabled = not low
	if sun != null:
		sun.shadow_enabled = not low
		sun.directional_shadow_max_distance = 300.0 if low else 420.0
	if get_viewport() != null:
		get_viewport().scaling_3d_scale = 0.82 if low else 1.0
	if _post_rect != null:
		_post_rect.visible = not low
	if chunk_manager != null:
		chunk_manager.set_quality_low(low)
	if traffic != null:
		traffic.max_cars = 8 if low else TrafficManager.MAX_CARS
	if weather_effects != null:
		weather_effects.set_quality_low(low)
	if hud != null:
		hud.quality_label = "LOW" if low else "HIGH"
	if pause_menu != null:
		pause_menu.set_quality_text(low)
	if touch_controls != null:
		touch_controls.set_quality_text(low)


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
	if _paused or _map_open or _shop_open or _dying_active or map_screen == null:
		return
	_end_talk()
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
	var want_focus: bool = false
	var want_wheel: bool = false
	if not _paused and not _map_open and not _shop_open and player != null and not _dying_active and not player.dying:
		var both: bool = Input.is_action_pressed("stick_left_click") and Input.is_action_pressed("stick_right_click")
		want_focus = both or player.touch_focus
		want_wheel = player.wheel_open
	_focus_now = want_focus
	if player != null:
		player.focus_active = want_focus
	var target_scale: float = 1.0
	if _dying_active:
		target_scale = 0.65
	elif want_wheel:
		target_scale = 0.28
	elif want_focus:
		target_scale = Player.FOCUS_FACTOR
	if not is_equal_approx(Engine.time_scale, target_scale):
		Engine.time_scale = target_scale


# ---------------------------------------------------------------------------
# Shops, Liam's house, and LT + Y conversations
# ---------------------------------------------------------------------------

func _update_external_hints() -> void:
	if player == null:
		return
	if not in_vehicle and player.active_on_foot and not player.wheel_open and not _paused and not _map_open and not _shop_open and not _dying_active and not player.dying:
		if _talk_ped >= 0:
			player.external_hint = "Y  Continue talking   ·   B  End chat" if _talk_line_index < _talk_lines.size() - 1 else "Y  Finish chat"
			return
		var hint: String = ""
		if shops != null:
			hint = shops.hint_at(player.global_position)
		if hint.is_empty() and home != null:
			hint = home.hint_at(player.global_position)
		if hint.is_empty():
			if traffic != null:
				hint = traffic.steal_hint_at(player.global_position)
			if hint.is_empty() and police != null and police.steal_candidate(player.global_position) >= 0:
				hint = "Y  Steal police car"
		if hint.is_empty() and robberies != null:
			hint = robberies.hint_at(player.global_position)
		if hint.is_empty() and people != null and (Input.is_action_pressed("aim") or player.touch_aim):
			var cand: int = people.talk_candidate(player.global_position, player.look_yaw, true)
			if cand >= 0:
				hint = "Y  Talk to %s" % people.ped_display_name(cand)
		player.external_hint = hint
	else:
		player.external_hint = ""


func _open_shop(index: int) -> void:
	if _paused or _map_open or _shop_open or _dying_active or player == null or shop_ui == null:
		return
	if index < 0 or shops == null or index >= shops.shop_count():
		return
	_end_talk()
	_shop_open = true
	Engine.time_scale = 1.0
	player.focus_active = false
	player.external_hint = ""
	touch_controls.reset_inputs()
	player.close_wheel(false)
	phone_ui.visible = false
	shop_ui.open_shop(index, shops, player)
	_set_mouse_visible()
	get_tree().paused = true


func _close_shop() -> void:
	if not _shop_open:
		return
	_shop_open = false
	get_tree().paused = false
	if shop_ui != null:
		shop_ui.close()
	if player != null:
		player.external_hint = ""
	_set_mouse_captured(not in_vehicle)


func _on_shop_purchased(message: String, ok: bool) -> void:
	if hud != null and ok:
		hud.show_toast(message)


func _on_home_changed() -> void:
	if home == null or player == null:
		return
	Sfx.play(self, "door", -5.0, randf_range(0.94, 1.06))
	if home.at_home:
		_end_talk()
		player.teleport_on_foot(home.interior_spawn_pos())
		player.look_yaw = home.interior_spawn_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.14
		player.heal(Player.MAX_HEALTH)
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Home sweet home · 139 Cruikshank St")
	else:
		player.teleport_on_foot(home.foot_spawn_pos())
		player.look_yaw = home.foot_spawn_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.14
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Back on Cruikshank St")


func _update_talk_state() -> void:
	if _talk_ped < 0:
		return
	var still_talking: bool = not in_vehicle and not _paused and not _map_open and not _shop_open and not _dying_active and people != null and people.talk_state(_talk_ped) == "talk"
	if not still_talking:
		_end_talk()


func _start_talk(ped_index: int) -> void:
	if people == null or player == null:
		return
	var info: Dictionary = people.start_talk(ped_index, player.global_position)
	if info.is_empty():
		return
	_talk_ped = int(info["index"])
	_talk_speaker = String(info["name"])
	_talk_lines.clear()
	for line_v: Variant in info["lines"] as Array:
		_talk_lines.append(String(line_v))
	_talk_line_index = 0
	if _talk_lines.is_empty():
		_end_talk()
		return
	player.external_hint = ""
	if hud != null:
		hud.set_dialogue(_talk_speaker, _talk_lines[0])
	player.facing_yaw = player.look_yaw


func _advance_talk() -> void:
	if _talk_ped < 0:
		return
	_talk_line_index += 1
	if _talk_line_index >= _talk_lines.size():
		_end_talk()
		if hud != null:
			hud.show_toast("Chat finished")
		return
	if hud != null:
		hud.set_dialogue(_talk_speaker, _talk_lines[_talk_line_index])


func _end_talk() -> void:
	if _talk_ped >= 0 and people != null:
		people.end_talk(_talk_ped)
	_talk_ped = -1
	_talk_lines.clear()
	_talk_line_index = 0
	_talk_speaker = ""
	if hud != null:
		hud.clear_dialogue()


# ---------------------------------------------------------------------------
# Wanted heat, evasion, robberies and crashes
# ---------------------------------------------------------------------------

func _stars_for_heat(value: float) -> int:
	var stars: int = 0
	for threshold: float in HEAT_THRESHOLDS:
		if value >= threshold:
			stars += 1
	return stars


func _add_heat(points: float, reason: String) -> void:
	if points <= 0.0:
		return
	var before: int = wanted_stars
	_heat = clampf(_heat + points, 0.0, 140.0)
	var now: int = _stars_for_heat(_heat)
	if now != wanted_stars:
		wanted_stars = now
		if police != null:
			police.set_wanted(wanted_stars)
			if wanted_stars > before:
				var delay: float = 0.0
				if before == 0 and police.active_count() == 0:
					delay = 4.5 + float(wanted_stars) * 1.0
				else:
					delay = 1.8 + float(wanted_stars - before) * 1.0
				if police.active_count() == 0:
					police.set_dispatch_delay(delay)
				else:
					police.add_dispatch_delay(delay)
		_evade_timer = 0.0
		_evade_tick = 0.0
		if wanted_stars > before and hud != null:
			var suffix: String = " · Police responding" if police != null and police.active_count() == 0 else ""
			hud.show_toast("WANTED %d  ·  %s%s" % [wanted_stars, reason, suffix])
	elif wanted_stars > 0:
		_evade_timer = 0.0
		_evade_tick = 0.0


func _on_crime(stars: int, reason: String) -> void:
	if stars <= 0:
		return
	# PedestrianManager reports in old star units; 1 unit = 10 heat points.
	_add_heat(float(stars) * 10.0, reason)


func _on_robbed(amount: int, spot_name: String, pos: Vector3) -> void:
	if player == null:
		return
	player.cash += amount
	if people != null:
		people.alert_robbery(pos, 38.0)
	_add_heat(22.0, "Robbery")
	if hud != null:
		hud.show_toast("Robbed $%d from %s - witnesses called police" % [amount, spot_name])


func _clear_wanted_state() -> void:
	wanted_stars = 0
	_heat = 0.0
	_evade_timer = 0.0
	_evade_tick = 0.0
	if police != null:
		police.set_wanted(0)
		police.use_fallback = false
	if people != null:
		people.clear_cops()
		people.calm_all()
	if hud != null:
		hud.wanted_stars = 0


func _drop_star() -> void:
	if wanted_stars <= 1:
		_clear_wanted_state()
		if hud != null:
			hud.show_toast("You lost the police")
		return
	wanted_stars -= 1
	_heat = clampf(HEAT_THRESHOLDS[wanted_stars - 1] - 1.0, 0.0, 140.0)
	if police != null:
		police.set_wanted(wanted_stars)
	if hud != null:
		hud.show_toast("WANTED %d  ·  You lost a star" % wanted_stars)


func _update_wanted(delta: float) -> void:
	if police == null:
		return
	police.in_vehicle = in_vehicle
	police.use_fallback = not in_vehicle and home != null and home.at_home
	if home != null:
		police.fallback_target = home.house_center() + HomeManager.OUT_NORMAL * 10.0
	if wanted_stars <= 0:
		_heat = maxf(0.0, _heat - 1.5 * delta)
		return
	if _dying_active:
		return
	# Police only spawn after a dispatch delay. Once they are out, avoiding
	# their line of sight for 4 s starts dropping stars, one every 3.5 s.
	if police.active_count() > 0 and not police.any_sees():
		_evade_timer += delta
		if _evade_timer >= 4.0:
			_evade_tick += delta
			if _evade_tick >= 3.5:
				_evade_tick = 0.0
				_drop_star()
		else:
			_evade_tick = 0.0
	else:
		_evade_timer = 0.0
		_evade_tick = 0.0


func _on_busted() -> void:
	if wanted_stars <= 0 or _dying_active:
		return
	var fine: int = mini(player.cash, 150)
	player.cash = maxi(0, player.cash - fine)
	_clear_wanted_state()
	if in_vehicle:
		car.reset_to_road()
	if hud != null:
		hud.show_toast("BUSTED! Fine $%d" % fine)


func _on_player_knocked_out() -> void:
	if _dying_active or player == null:
		return
	_dying_active = true
	_dying_timer = 3.0
	_end_talk()
	if _map_open:
		_close_map()
	if _shop_open:
		_close_shop()
	_death_bill = mini(player.cash, 100)
	player.cash = maxi(0, player.cash - _death_bill)
	_clear_wanted_state()
	touch_controls.reset_inputs()
	phone_ui.visible = false
	player.close_wheel(false)
	if death_overlay != null:
		death_overlay.show_death(_death_bill)
	Engine.time_scale = 0.65


func _finish_death_respawn() -> void:
	_dying_active = false
	Engine.time_scale = 1.0
	if death_overlay != null:
		death_overlay.hide_death()
	if home != null:
		home.at_home = false
	if in_vehicle:
		if home != null:
			car.set_spawn(home.drive_spawn_transform())
		else:
			car.respawn()
		player.revive()
	else:
		if home != null:
			player.teleport_on_foot(home.foot_spawn_pos())
			player.look_yaw = home.foot_spawn_yaw()
			player.facing_yaw = player.look_yaw
		else:
			_reset_player_on_foot()
		player.revive()
	_update_mode_targets()
	if hud != null:
		hud.show_toast("Liam woke up at 139 Cruikshank St · medical bill $%d" % _death_bill)


func _on_car_crashed(strength: float) -> void:
	if camera_rig != null:
		camera_rig.add_shake(clampf(strength / 22.0, 0.15, 0.85))


func _on_traffic_crashed(strength: float) -> void:
	if camera_rig != null:
		camera_rig.add_shake(clampf(strength / 24.0, 0.12, 0.7))
	if _crash_sfx_cd <= 0.0:
		_crash_sfx_cd = 0.25
		Sfx.play(self, "crash", -5.0, randf_range(0.9, 1.1))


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
	if in_vehicle:
		car.reset_to_road()
		hud.show_toast("Reset to the nearest road")
	elif car != null and car.needs_tow():
		car.reset_to_road()
		hud.show_toast("Car towed back to the nearest road")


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


## Steal a traffic car: the driveable car takes its place, paint and heading.
func _steal_traffic_car(index: int) -> void:
	if in_vehicle or _dying_active or traffic == null or player == null or car == null:
		return
	var info: Dictionary = traffic.steal_car(index)
	if info.is_empty():
		return
	_end_talk()
	car.adopt_stolen(info["transform"] as Transform3D, info["paint"] as Color)
	_add_heat(10.0, "Stolen car")
	_try_enter_vehicle()
	if hud != null and in_vehicle:
		hud.show_toast("Car stolen · it is yours now")


## Steal a police car (when one is stopped beside Liam on foot).
func _steal_police_car(index: int) -> bool:
	if in_vehicle or _dying_active or police == null or player == null or car == null:
		return false
	var info: Dictionary = police.steal_car(index)
	if info.is_empty():
		return false
	_end_talk()
	car.adopt_stolen(info["transform"] as Transform3D, info["paint"] as Color)
	_add_heat(12.0, "Stolen police car")
	_try_enter_vehicle()
	if hud != null and in_vehicle:
		hud.show_toast("Police car stolen!")
	return true


func _on_car_sank() -> void:
	if hud == null:
		return
	if in_vehicle:
		hud.show_toast("ENGINE FLOODED! Press Y to get out", 3.8)
		if touch_controls != null:
			touch_controls.reset_inputs()
	else:
		hud.show_toast("The car is flooded in the water - press R or Pause > RESET TO ROAD to tow it back", 3.8)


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
				# Controller on the map: left stick pans, right stick moves the
				# cursor, A sets the waypoint at the cursor.
				var c_start: Vector2 = map_screen.center_world()
				Input.action_press("move_right")
				map_screen._process(0.25)
				Input.action_release("move_right")
				var panned_ok: bool = map_screen.center_world().x > c_start.x + 20.0
				Input.action_press("look_right")
				map_screen._process(0.35)
				var cursor_before: Vector2 = map_screen.cursor_world()
				var center_mid: Vector2 = map_screen.center_world()
				map_screen._process(2.5)
				Input.action_release("look_right")
				var cursor_ok: bool = map_screen.has_cursor() and cursor_before.x > c_start.x + 0.5
				var edge_ok: bool = map_screen.center_world().x > center_mid.x + 100.0
				Input.action_press("ui_accept")
				map_screen._process(0.016)
				Input.action_release("ui_accept")
				var map_ctrl_ok: bool = panned_ok and cursor_ok and edge_ok and map_screen.has_waypoint() \
					and map_screen.waypoint_world().distance_to(map_screen.cursor_world()) < 0.5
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
				# GTA-style weapon wheel, unarmed slot, hidden start help, map close on B
				var wheel_ok: bool = Player.WHEEL_SLOTS.size() == 8 and player.slot_available(0)
				var saved_slot: int = player.slot_for_equipped()
				player.open_wheel()
				player.wheel_index = 0
				player.close_wheel(true)
				var unarmed_ok: bool = player.equipped_id == "unarmed" and player.active_weapon() == null
				player.open_wheel()
				player.wheel_index = saved_slot
				player.close_wheel(true)
				var rearm_ok: bool = player.active_weapon() != null and player.slot_for_equipped() == saved_slot
				var help_hidden_ok: bool = not hud.is_help_visible()
				var map_close_ok: bool = _action_has_button(&"map_close", 1) and _action_has_button(&"drink_zombik", 12)
				var home_ok: bool = home != null and home.excluded_index() >= 0 and not home.at_home and home.foot_spawn_pos() != Vector3.ZERO
				var shops_n: int = shops.shop_count() if shops != null else 0
				var shops_ok: bool = shops != null and shops.supermarket_count() >= 1 and shops.gun_shop_count() >= 1
				var heat_ok: bool = _stars_for_heat(10.0) == 0 and _stars_for_heat(22.0) == 1 and _stars_for_heat(104.0) == 5
				_apply_quality(true)
				var low_ok: bool = not sun.shadow_enabled and not world_environment.environment.glow_enabled and not _post_rect.visible and chunk_manager.build_radius < 1000.0 and traffic.max_cars == 8 and get_viewport().scaling_3d_scale < 0.9 and hud.quality_label == "LOW" and weather_effects.quality_low()
				_apply_quality(false)
				var high_ok: bool = sun.shadow_enabled and world_environment.environment.glow_enabled and _post_rect.visible and traffic.max_cars == TrafficManager.MAX_CARS and hud.quality_label == "HIGH" and not weather_effects.quality_low() and not hud.fps_text().is_empty()
				var quality_ok: bool = low_ok and high_ok
				var door_ok: bool = car.has_method("open_door") and is_equal_approx(car.door_open_amount(), 0.0)
				var steal_ok: bool = traffic.has_method("steal_candidate") and police.has_method("steal_candidate") and traffic.max_cars > 0
				var new_ok: bool = wheel_ok and unarmed_ok and rearm_ok and help_hidden_ok and map_close_ok and map_ctrl_ok and home_ok and shops_ok and heat_ok and quality_ok and door_ok and steal_ok
				var extra_ok: bool = _selftest_focus_on and _selftest_focus_off and map_ok and help_ok and peds_ok and boats_ok and rob_ok and new_ok
				print("SELFTEST world focus_on=%s focus_off=%s map_ok=%s pause_help_ok=%s peds=%d footpath_ok=%s boats=%d water_ok=%s robberies=%d robberies_ok=%s" % [
					str(_selftest_focus_on), str(_selftest_focus_off), str(map_ok), str(help_ok),
					people.ped_count(), str(peds_ok), boats.boat_count(), str(boats_ok),
					robberies.spot_count(), str(rob_ok)
				])
				print("SELFTEST upgrade shops=%d home_ok=%s wheel_ok=%s unarmed_ok=%s help_hidden_ok=%s map_close_ok=%s map_ctrl_ok=%s heat_ok=%s quality_ok=%s fps_label=%s new_ok=%s extra_ok=%s" % [
					shops_n, str(home_ok), str(wheel_ok and rearm_ok), str(unarmed_ok),
					str(help_hidden_ok), str(map_close_ok), str(map_ctrl_ok), str(heat_ok), str(quality_ok), hud.fps_text(), str(new_ok), str(extra_ok)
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
	if not _action_has_button(&"map_close", 1) or not _action_has_button(&"drink_zombik", 12):
		return false
	return true
