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
var trams: TramManager
var gulls: GullManager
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
## Graphics quality tiers, lowest to highest. Balanced is the first-launch
## default on touch devices (iPad Air class): locked 30 FPS with a 66 % 3D
## render scale, shadows and a mid-length view. The governor below trims
## resolution, view, cars, people and rain further if a device still lags.
const QUALITY_LOW: int = 0
const QUALITY_BALANCED: int = 1
const QUALITY_HIGH: int = 2
const QUALITY_NAMES: Array[String] = ["LOW", "BALANCED", "HIGH"]
## Cars kept per tier before governor trims (must match TrafficManager).
const BALANCED_CARS: int = 13
var _quality_tier: int = QUALITY_HIGH
var _quality_low: bool = false
## True on touch devices, where Engine.max_fps is locked to a steady 30.
var _fps_locked_30: bool = false
var _base_render_scale: float = 1.0
var _render_scale: float = 1.0
var _perf_clock: int = 0
var _perf_frames: int = 0
var _perf_trim: int = 0
var _perf_grace_until: int = 0
var _perf_grace_hard_until: int = 0
var _perf_last_pos: Vector2 = Vector2.ZERO
var _perf_pos_init: bool = false
var _low_fps_time: float = 0.0
var _high_fps_time: float = 0.0
var surface: WorldSurface
var weather_effects: WeatherEffects
## Respray bay centre (world), set by _build_respray.
var respray_pos: Vector3 = Vector3.ZERO
var _respray_root: Node3D = null
var _respray_hint_shown: bool = false
## Near-miss style bonus: squeezing past moving traffic at speed pays
## a small cash reward, GTA-style. Cooldown per traffic body.
const NEAR_MISS_REWARD: int = 20
const NEAR_MISS_MIN_SPEED_KMH: float = 48.0
const DRIFT_MIN_SPEED_KMH: float = 35.0
const DRIFT_MIN_SLIP: float = 0.42
const DRIFT_MIN_TIME: float = 0.8
const DRIFT_REWARD_MAX: int = 120
const AIR_MIN_TIME: float = 0.5
const AIR_MIN_SPEED_KMH: float = 40.0
const AIR_REWARD_BASE: int = 25
const AIR_REWARD_MAX: int = 100
var _near_miss_cooldowns: Dictionary = {}
var _near_chain: int = 0
var _near_chain_until: int = 0
var _foghorn_timer: float = 9.0
var _drift_time: float = 0.0
var _drift_cooldown_until: int = 0
var _drift_chain: int = 0
var _drift_chain_until: int = 0
var _air_time: float = 0.0
var _air_max_speed: float = 0.0
var _air_was_airborne: bool = false
var _umbrellas_on: bool = false
var _balloon: Node3D = null
var _balloon_burner: MeshInstance3D = null
var _balloon_center: Vector3 = Vector3.ZERO
var _balloon_angle: float = 0.4
var _balloon_t: float = 0.0
var _gull_cry_timer: float = 4.0
var _foghorns_played: int = 0
var _beach_sets: int = 0
var _beach_land: Vector2 = Vector2.ZERO
var _beach_dir: Vector2 = Vector2.ZERO
var _beach_tried: int = 0
var _cat: Node3D = null
var _cat_tail: Node3D = null
var _cat_t: float = 0.0
var _bell_last_hour: int = -1
var _bell_strikes_left: int = 0
var _bell_timer: float = 0.0
var _bells_played: int = 0
var _hotdog_cart: Node3D = null
var _cart_vendor: PedMesh = null
var _ferry: Node3D = null
var _ferry_a: Vector3 = Vector3.ZERO
var _ferry_b: Vector3 = Vector3.ZERO
var _ferry_t: float = 0.0
var _ferry_leg: int = 0
var _perched_gulls: Array[Dictionary] = []
var _gull_t: float = 0.0
var _fisherman: PedMesh = null
var _bobber: MeshInstance3D = null
var _fish_t: float = 0.0
var _buoys: Array[Dictionary] = []
var _buoy_t: float = 0.0
var _yacht: Node3D = null
var _yacht_t: float = 0.0
var _kiter: Node3D = null
var _kiter_kite: Node3D = null
var _kiter_t: float = 0.0
var _pedalos: Array[Dictionary] = []
var _pedalo_t: float = 0.0
var _volley_ball: MeshInstance3D = null
var _volley_a: Vector3 = Vector3.ZERO
var _volley_b: Vector3 = Vector3.ZERO
var _volley_t: float = 0.0
var _jets: Array[Dictionary] = []
var _fountain_t: float = 0.0
var _wheel_rim: Node3D = null
var _wheel_cabins: Array[Node3D] = []
var _wheel_t: float = 0.0
var _blimp: Node3D = null
var _blimp_t: float = 0.0
var _carousel_top: Node3D = null
var _carousel_horses: Array[Dictionary] = []
var _carousel_t: float = 0.0
var _palm_crowns: Array[Dictionary] = []
var _palm_t: float = 0.0
var _fw_root: Node3D = null
var _fw_frags: Array[Dictionary] = []
var _fw_mat: StandardMaterial3D = null
var _fw_active: float = -1.0
var _fw_next: float = 18.0
var _fw_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _ice_sign: Node3D = null
var _ice_t: float = 0.0
var _lg_flag: Node3D = null
var _lg_t: float = 0.0
var _ducks: Array[Dictionary] = []
var _duck_t: float = 0.0
var _duck_centre: Vector3 = Vector3.ZERO
var _leaves: Array[Dictionary] = []
var _leaf_t: float = 0.0
var _flock_birds: Array[Dictionary] = []
var _flock_t: float = 0.0
var _mists: Array[Dictionary] = []
var _mist_mat: StandardMaterial3D = null
var _mist_override: float = -1.0
var _devil: Node3D = null
var _devil_spin: Node3D = null
var _devil_pos: Vector2 = Vector2.ZERO
var _devil_heading: float = 0.0
var _devil_t: float = 0.0
var _motes: Array[Dictionary] = []
var _mote_t: float = 0.0
var _seaplane: Node3D = null
var _plane_prop: Node3D = null
var _plane_t: float = 0.0
var _glider: Node3D = null
var _glider_pilot: Node3D = null
var _glider_t: float = 0.0
var _statue_head: Node3D = null
var _statue_t: float = 0.0
var _swings: Array[Dictionary] = []
var _roundabout: Node3D = null
var _play_t: float = 0.0
var _kite: Node3D = null
var _kite_string: Node3D = null
var _kite_tip: Vector3 = Vector3.ZERO
var _kite_t: float = 0.0
var _castle_flags: Array[Node3D] = []
var _castle_t: float = 0.0
var _kayak: Node3D = null
var _kayak_paddle: Node3D = null
var _kayak_centre: Vector3 = Vector3.ZERO
var _kayak_t: float = 0.0
var _cargo: Node3D = null
var _cargo_a: Vector3 = Vector3.ZERO
var _cargo_b: Vector3 = Vector3.ZERO
var _cargo_t: float = 0.0
var _whale: Node3D = null
var _whale_spout: MeshInstance3D = null
var _whale_back: Node3D = null
var _whale_t: float = 0.0
var _dolphins: Array[Dictionary] = []
var _dolphin_t: float = 0.0
var _stall_flags: Array[Node3D] = []
var _stall_t: float = 0.0
var _bus_waiter: PedMesh = null
var _bus_t: float = 0.0
var _postboxes: int = 0
var _bikes: int = 0
var _balloon2: Node3D = null
var _balloon2_t: float = 0.0
var _festkites: Array[Dictionary] = []
var _fest_t: float = 0.0
var _gust_canopy: Node3D = null
var _gust_t: float = 0.0
var _crabs: Array[Dictionary] = []
var _crab_t: float = 0.0
var _walker: PedMesh = null
var _walker_dog: Node3D = null
var _dog_tail: Node3D = null
var _leash_pivot: Node3D = null
var _leash_strand: MeshInstance3D = null
var _walker_t: float = 0.0
var _walker_rx: float = 16.0
var _walker_rz: float = 11.0
var _taichi_arms: Array[Dictionary] = []
var _taichi_t: float = 0.0
var _turbine_hubs: Array[Node3D] = []
var _turbine_angle: float = 0.0
var _lighthouse_beam: Node3D = null
var _lighthouse_mat: StandardMaterial3D = null
var _lamp_glow_mat: StandardMaterial3D = null
var _lamp_glow: MeshInstance3D = null
var _lh_t: float = 0.0
var _ferry_light_mats: Array[StandardMaterial3D] = []
var _fountain_bow: Node3D = null
var _bow_mats: Array[StandardMaterial3D] = []
var _regatta: Array[Dictionary] = []
var _regatta_centre: Vector3 = Vector3.ZERO
var _regatta_t: float = 0.0
var _sock_pivot: Node3D = null
var _sock_cone: Node3D = null
var _sock_t: float = 0.0
var _rowboat: Node3D = null
var _rowboat_t: float = 0.0
var _lighthouse_pos: Vector2 = Vector2.ZERO
var _cottage: Node3D = null
var _pelican_heads: Array[Dictionary] = []
var _pelican_t: float = 0.0
var _cormorants: Array[Dictionary] = []
var _corm_t: float = 0.0
var _bonfire_smoke: Array[Dictionary] = []
var _ember: MeshInstance3D = null
var _bonfire_t: float = 0.0
var _clock_hour: Node3D = null
var _clock_min: Node3D = null
var _boardwalk_lamp_mat: StandardMaterial3D = null
var _boardwalk_planks: int = 0
var _shack_flag: Node3D = null
var _shack_t: float = 0.0
var _shower_cone: MeshInstance3D = null
var _shower_t: float = 0.0
var _trawler: Node3D = null
var _trawler_gulls: Array[Dictionary] = []
var _trawler_t: float = 0.0
var _intro_cam: Camera3D = null
var _intro_layer: CanvasLayer = null
var _intro_bar: ProgressBar = null
var _intro_prompt: Label = null
var _intro_hint: Label = null
var _intro_hint_mode: int = -1
var _last_input_joypad: bool = false
var _intro_fade: ColorRect = null
var _intro_active: bool = false
var _intro_ready: bool = false
var _intro_swooping: bool = false
var _intro_t: float = 0.0
var _intro_swoop_t: float = 0.0
var _intro_centre: Vector3 = Vector3.ZERO
var _intro_start_xf: Transform3D = Transform3D.IDENTITY
var _intro_end_xf: Transform3D = Transform3D.IDENTITY
var _roof_t: float = 0.0
var _beacon_nodes: Array[MeshInstance3D] = []
var _beacon_mesh: SphereMesh = null
var _chimney_puffs: Array[Dictionary] = []
var _sign_mats: Array[StandardMaterial3D] = []
var _helipad_mat: StandardMaterial3D = null
var _crane_pivot: Node3D = null
var _crane_spot: Vector2 = Vector2.ZERO
var _crane_beacon_mat: StandardMaterial3D = null
var _ac_count: int = 0
var _tower_count: int = 0
var _chimney_count: int = 0
var _garden_count: int = 0
var _sign_count: int = 0
var _billboard_count: int = 0
var _escape_count: int = 0
var _skyline_boxes: int = 0
var _mountain_count: int = 0
var _crowd_t: float = 0.0
var _swayers: Array[Dictionary] = []
var _bus_peds: Array[Node3D] = []
var _cross_peds: Array[Node3D] = []
var _food_peds: Array[Node3D] = []
var _shelter_figs: Array[Node3D] = []
var _photo_flash: MeshInstance3D = null
var _zombie: Dictionary = {}
var _beach_pair: Dictionary = {}
var _furniture_count: int = 0
var _crossing_count: int = 0
var _sun_glare: MeshInstance3D = null
var _sun_glare_mat: StandardMaterial3D = null
var _bundles: Array[Dictionary] = []
var _bundles_total: int = 0
var _bundles_banked: int = 0
var _bundle_clock: float = 0.0
var _bundle_check: float = 0.0
var _ramps: Array[Node3D] = []
var _shopfront_count: int = 0
var _cafe_figs: Array[Node3D] = []
var _festoon_count: int = 0
var _ripples: Array[Dictionary] = []
var _ripple_t: float = 0.0
var _works_beacon_mat: StandardMaterial3D = null
var _works_t: float = 0.0
var _cyclists: Array[Dictionary] = []
var _wrong_way_t: float = 0.0
var _wrong_way_shown: bool = false
var _photo_filter: int = 0
var _photo_filter_names: Array[String] = ["Normal", "Vivid", "Mono", "Noir"]
var _jetty_figs: Array[Node3D] = []
var _swimmers: Array[Dictionary] = []
var _lifeguard_tower: Node3D = null
var _dog_walkers: Array[Dictionary] = []
var _skaters: Array[Dictionary] = []
var _pothole_count: int = 0
var _picnic_root: Node3D = null
var _joggers: Array[Dictionary] = []
var _surfer_walker: Dictionary = {}
var _pram_walker: Dictionary = {}
var _wheelchair: Dictionary = {}
var _banners: Array[Dictionary] = []
var _rollerblader: Dictionary = {}
var _scooter_rider: Dictionary = {}
var _tradie: Dictionary = {}
var _tourists: Array[Dictionary] = []
var _feeder_birds: Array[Dictionary] = []
var _feeder_root: Node3D = null
var _offleash_dog: Node3D = null
var _offleash_tail: MeshInstance3D = null
var _offleash_centre: Vector3 = Vector3.ZERO
var _offleash_phase: float = 0.0
var _sun_root: Node3D = null
var _detector_root: Node3D = null
var _drone: Node3D = null
var _drone_phase: float = 0.0
var _beachx_root: Node3D = null
var _dig_root: Node3D = null
var _shoulder_root: Node3D = null
var _frisbee_root: Node3D = null
var _easel_root: Node3D = null
var _surf_flags_root: Node3D = null
var _sup_root: Node3D = null
var _sup_base: Vector3 = Vector3.ZERO
var _sup_dir: Vector3 = Vector3.RIGHT
var _sup_t: float = 0.0
var _gym_root: Node3D = null
var _chess_root: Node3D = null
var _bfly_root: Node3D = null
var _uni_root: Node3D = null
var _bubble_root: Node3D = null
var _vault_root: Node3D = null
var _balance_root: Node3D = null
var _hose_root: Node3D = null
var _reader_root: Node3D = null
var _chalk_root: Node3D = null
var _hula_root: Node3D = null
var _badm_root: Node3D = null
var _pogo_root: Node3D = null
var _cart_root: Node3D = null
var _bride_root: Node3D = null
var _koala_root: Node3D = null
var _cycldog_root: Node3D = null
var _bubbler_root: Node3D = null
var _sundial_root: Node3D = null
var _rotunda_root: Node3D = null
var _maypole_root: Node3D = null
var _prom_walkers: Array[Dictionary] = []
var _glasshouse_t: float = 0.0
var _glasshouse_dials: Array[Node3D] = []
var _steam_vents: Array[Dictionary] = []
var _pigeons: Array[Dictionary] = []
var _pigeon_home: Vector3 = Vector3.ZERO
var _pigeon_t: float = 0.0
var _busker: PedMesh = null
var _busker_note_timer: float = 0.0
var _busker_note_idx: int = 0
var _busker_notes_played: int = 0
var _save_timer: float = 24.0
var _music_player: AudioStreamPlayer = null
var _music_on: bool = true
## Photo mode: free orbit camera around Liam/car with HUD hidden.
var _photo_mode: bool = false
var _photo_cam: Camera3D = null
var _photo_ui: CanvasLayer = null
var _photo_yaw: float = 0.0
var _photo_pitch: float = 0.35
var _photo_dist: float = 14.0
var home: HomeManager
var shops: ShopManager
var shop_ui: ShopUI
var mod_shop_ui: ModShopUI
var death_overlay: DeathOverlay
var mission: MissionManager
var _touch_on: bool = false

## Heat needed for 1-5 wanted stars (crimes add heat points slowly).
const HEAT_THRESHOLDS: Array[float] = [12.0, 32.0, 56.0, 80.0, 104.0]
const RESPRAY_PRICE: int = 250
## Respray shop anchor (near Bay Street / GYG); the bay snaps to the road.
const RESPRAY_ANCHOR: Vector2 = Vector2(1163.3, 32.1)

## Frame-rate governor. The game aims for a steady 30 FPS. Low renders at 55 %
## 3D resolution (retina iPads have millions of pixels), High at 78 % on touch
## and 100 % on desktop. When a frame-rate window comes in under 30 FPS the
## governor lowers the 3D resolution, then shortens the view and cuts traffic,
## people and rain. It only raises settings again with plenty of headroom.
const LOW_RENDER_SCALE: float = 0.55
const MOBILE_HIGH_RENDER_SCALE: float = 0.78
const DESKTOP_HIGH_RENDER_SCALE: float = 1.0
## Per-tier 3D render scales: [LOW, BALANCED, HIGH].
const TIER_TOUCH_SCALES: Array[float] = [0.55, 0.60, 0.72]
const TIER_DESKTOP_SCALES: Array[float] = [0.55, 0.80, 1.0]
const MIN_RENDER_SCALE: float = 0.35
const LOW_FOG_DENSITY: float = 0.00135
const BALANCED_FOG_DENSITY: float = 0.00105
const HIGH_FOG_DENSITY: float = 0.00080
const TIER_FOG_DENSITY: Array[float] = [LOW_FOG_DENSITY, BALANCED_FOG_DENSITY, HIGH_FOG_DENSITY]
## Sun shadow reach per tier in metres: [off, Balanced, High].
const TIER_SHADOW_DISTANCE: Array[float] = [0.0, 180.0, 230.0]
const PERF_TARGET_FPS: float = 30.0
const PERF_WINDOW: float = 0.5
const PERF_LOW_FPS: float = 29.0
const PERF_RELAX_FPS: float = 42.0
## Locked-30 thresholds: frame counts over a 0.5 s window jitter around 30,
## so drops start lower and relaxes trigger on holding the cap, not on
## exceeding it (which a capped engine never does).
const PERF_LOW_FPS_LOCKED: float = 26.5
const PERF_RELAX_FPS_LOCKED: float = 29.2
## Seconds the governor stays hands-off after a quality change / first
## load while chunks stream in (on-device testing showed the old 1 s let
## transient build hitches slash the render scale, then take ~a minute
## of slow relax steps to climb back). Stationary streaming may extend
## the grace up to PERF_GRACE_MAX while the build queue drains.
const PERF_GRACE_APPLY: float = 8.0
const PERF_GRACE_MAX: float = 25.0
const PERF_TRIM_LEVELS: int = 3
## Trim steps per tier: [0] is that tier's default; [3] is the lightest city.
## Low keeps TRIM_CARS / TRIM_PEDS names for the self-test. Ped caps now rise
## Low < Balanced < High (Low was 18, above High's 16, which was backwards).
const TRIM_CARS: Array[int] = [10, 7, 5, 3]
const TRIM_CARS_BALANCED: Array[int] = [BALANCED_CARS, 11, 9, 7]
const TRIM_PEDS: Array[int] = [12, 10, 7, 5]
const TRIM_PEDS_BALANCED: Array[int] = [14, 11, 9, 6]
const BALANCED_PEDS: int = 14
const LOW_PEDS: int = 12

var in_vehicle: bool = true
var _paused: bool = false
var _map_open: bool = false
var _shop_open: bool = false
var _mod_shop_open: bool = false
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
## Index of the family member Liam is talking to inside his house (-1 none).
var _talk_family: int = -1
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
var _selftest_weather_cycle_ok: bool = false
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
var _selftest_spawn_home_ok: bool = false
var _selftest_extra_ok: bool = false
var _selftest_home_enter_ok: bool = false
var _selftest_home_inside_ok: bool = false
var _selftest_home_leave_ok: bool = false
var _selftest_home_life_ok: bool = false
var _selftest_phone_ok: bool = false
var _selftest_touch_ok: bool = false
var _selftest_mission_setup_ok: bool = false
var _selftest_mission_flow_ok: bool = false
var _selftest_traffic_ok: bool = false
var _selftest_mission_cash_before: int = 0
var _selftest_final_extra: bool = false
var _selftest_crash_setup_ok: bool = false
var _selftest_crash_ok: bool = false
var _crash_body: RigidBody3D = null
var _crash_hit_pos: Vector3 = Vector3.ZERO
var _crash_launch_speed: float = 0.0
var _crash_target_speed0: float = 0.0
var _crash_pass: int = -1
var _crash_hero_max_pre: float = 0.0
var _crash_gap_at_free: float = -1.0
var _crash_frames_pre: int = 0
var _crash_hit_speed: float = 0.0
var _crash_free_seen: bool = false
var _crash_car_min_up: float = 1.0
var _crash_car_max_air: float = 0.0
var _crash_car_min_clear: float = 1.0
var _crash_car_after_speed: float = 0.0
var _selftest_side_setup_ok: bool = false
var _selftest_side_ok: bool = false
var _side_body: RigidBody3D = null
var _side_hit_speed: float = 0.0
var _side_hit_seen: bool = false
var _side_car_min_up: float = 1.0
var _side_car_max_air: float = 0.0
var _side_car_min_clear: float = 1.0
var _bridge_rects: Array[Rect2] = []
var _bridge_rects_ready: bool = false




func _ready() -> void:
	randomize()
	_soak = _has_arg("--soak")
	_selftest = _has_arg("--selftest") or _soak
	if _selftest:
		# Fixed seed: traffic and pedestrians land in the same places on every
		# test run, so a pass or fail is about the game and not about RNG luck.
		seed(20261220)

	_build_environment()
	_build_surface()
	_build_player()
	_build_world_life()
	_build_traffic()
	_build_respray()
	_build_ui()
	_build_intro()
	_build_look_pass()
	_build_weather()
	if not _selftest:
		_quality_tier = _load_quality_tier()
	_touch_on = false if _selftest else _load_touch_setting()
	_apply_quality_tier(_quality_tier)
	_apply_touch_setting()
	# Liam starts at his house, in his car outside 139 Cruikshank St.
	var spawn_t: Transform3D = WorldData.spawn_transform()
	if home != null:
		spawn_t = home.drive_spawn_transform()
	player.setup_pickups(spawn_t)
	if _selftest and chunk_manager != null:
		chunk_manager.stream_ramp_enabled = false
	people.prewarm(Vector2(spawn_t.origin.x, spawn_t.origin.z), 5)
	if car != null:
		car.warmup_fx()
	# Synthesise the common one-shot sounds now, at load, so the first
	# crash / honk / door does not hitch while its WAV is built.
	for kind: String in ["crash", "horn", "door", "thump", "cash", "punch", "whoosh", "alarm"]:
		Sfx.stream(kind)
	# Restore the autosave (cash/health/weapons/position/mission/time).
	_load_game()
	# Looping procedural music, audible while driving. Generated once at
	# load (a 16 s loop) and paused on foot / in menus by _process.
	_music_on = _load_music_pref()
	_load_look_prefs()
	_music_player = AudioStreamPlayer.new()
	_music_player.stream = Sfx.stream("music")
	_music_player.volume_db = -15.0
	_music_player.stream_paused = true
	add_child(_music_player)
	_music_player.play()
	_sync_mission_ui()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	if not Input.get_connected_joypads().is_empty():
		hud.show_toast("Controller connected")

	if not _selftest:
		_start_intro()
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
	# One shadow split over a short range keeps the shadow pass cheap on iPad.
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 230.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.4
	sun.light_angular_distance = 0.6
	add_child(sun)
	# Shadow atlas for the single sun split: 2048 is plenty for 230 m and costs
	# a quarter of the shadow memory and bandwidth of 4096 on touch devices.
	RenderingServer.directional_shadow_atlas_set_size(2048 if _is_touch_platform() else 4096, false)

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
	environment.glow_bloom = 0.10
	environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	environment.glow_hdr_threshold = 0.98
	# Two glow blur levels (3 and 4) instead of three. Level 2 was the widest
	# and most expensive pass; its soft halo is already given by fog and the
	# sky shader. The higher weights on 3 and 4 keep the same total brightness.
	environment.set("glow_levels/1", 0.0)
	environment.set("glow_levels/2", 0.0)
	environment.set("glow_levels/3", 0.9)
	environment.set("glow_levels/4", 0.25)
	environment.set("glow_levels/5", 0.0)
	environment.set("glow_levels/6", 0.0)
	environment.set("glow_levels/7", 0.0)
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.66, 0.76, 0.88)
	environment.fog_light_energy = 0.9
	environment.fog_density = 0.00065
	environment.fog_sky_affect = 0.35
	environment.fog_aerial_perspective = 0.30
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.0
	environment.adjustment_contrast = 1.05
	environment.adjustment_saturation = 1.10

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
	if _selftest:
		chunk_manager.stream_ramp_enabled = false
		chunk_manager.build_budget_usec = 250000

	car = Car.new()
	car.name = "Car"
	add_child(car)
	car.set_spawn(WorldData.spawn_transform())
	car.sank.connect(_on_car_sank)
	car.stuck_recovery_requested.connect(_on_car_stuck_recovery)

	camera_rig = CarCamera.new()
	camera_rig.name = "CameraRig"
	add_child(camera_rig)
	camera_rig.target = car
	camera_rig.fov_offset = player.fov_offset if player != null else 0.0

	player = Player.new()
	player.name = "Player"
	player.car = car
	add_child(player)
	player.enter_vehicle_requested.connect(_try_enter_vehicle)
	player.phone_toggle_requested.connect(_toggle_phone)
	player.notice.connect(_on_player_notice)
	player.water_reset_requested.connect(_reset_player_on_foot)
	player.cash_changed.connect(_on_player_cash_changed)

	chunk_manager.target = car


func _build_world_life() -> void:
	people = PedestrianManager.new()
	people.name = "People"
	add_child(people)
	people.player = player
	people.car = car
	people.sky = sky_controller
	people.crime.connect(_on_crime)
	player.people = people
	player.knocked_out.connect(_on_player_knocked_out)

	police = PoliceManager.new()
	police.name = "Police"
	add_child(police)
	police.car = car
	police.player = player
	police.people = people
	police.sky = sky_controller
	police.busted.connect(_on_busted)

	boats = BoatManager.new()
	boats.name = "Boats"
	add_child(boats)
	gulls = GullManager.new()
	gulls.name = "Gulls"
	add_child(gulls)
	gulls.player = player
	_build_balloon()
	_build_turbines()
	_build_lighthouse()
	_build_steam_vents()
	_build_pigeons()
	_build_busker()
	_build_beach_props()
	_build_cat()
	_build_hotdog_cart()
	_build_ferry()
	_build_perched_gulls()
	_build_fisherman()
	_build_buoys()
	_build_yacht()
	_build_kitesurfer()
	_build_pedalos()
	_build_volleyball()
	_build_fountain()
	_build_ferris_wheel()
	_build_blimp()
	_build_carousel()
	_build_palms()
	_build_fireworks()
	_build_icecream_cart()
	_build_lifeguard_tower()
	_build_ducks()
	_build_leaves()
	_build_flock()
	_build_mist()
	_build_dust_devil()
	_build_motes()
	_build_seaplane()
	_build_paraglider()
	_build_statue()
	_build_playground()
	_build_kite_flyer()
	_build_sandcastles()
	_build_kayaker()
	_build_cargo_ship()
	_build_whale()
	_build_dolphins()
	_build_market_stalls()
	_build_bus_stop()
	_build_postboxes()
	_build_bicycles()
	_build_balloon2()
	_build_festival_kites()
	_build_gusty_umbrella()
	_build_crabs()
	_build_dog_walker()
	_build_taichi()
	_build_regatta()
	_build_windsock()
	_build_rowboat()
	_build_pelicans()
	_build_keeper_cottage()
	_build_breakwater()
	_build_bonfire()
	_build_clock_post()
	_build_boardwalk()
	_build_surf_shack()
	_build_beach_shower()
	_build_trawler()
	_build_glasshouse()
	_build_rooftop_clutter()
	_build_crane()
	_build_construction_site()
	_build_skyline()
	_build_crowd()
	_build_street_furniture()
	_build_sun_glare()
	_build_bundles()
	_build_ramps()
	_build_shopfronts()
	_build_cafes()
	_build_festoon_lights()
	_build_rain_ripples()
	_build_roadworks()
	_build_cyclists()
	_build_jetty()
	_build_swimmers()
	_build_lifeguard()
	_build_dog_walkers()
	_build_skaters()
	_build_picnic()
	_build_potholes()
	_build_joggers()
	_build_surfer_walker()
	_build_pram_walker()
	_build_wheelchair_user()
	_build_banners()
	_build_rollerblader()
	_build_scooter_rider()
	_build_tradie()
	_build_tourists()
	_build_feeder()
	_build_offleash_dog()
	_build_sunbathers()
	_build_detectorist()
	_build_drone_pilot()
	_build_beach_extras()
	_build_sandcastle_kid()
	_build_shoulder_kid()
	_build_frisbee_pair()
	_build_beach_artist()
	_build_surf_flags()
	_build_sup_paddler()
	_build_park_gym()
	_build_chess_table()
	_build_butterfly_kid()
	_build_unicyclist()
	_build_bubble_artist()
	_build_parkour_vaulter()
	_build_balance_bike_kid()
	_build_gardener()
	_build_park_reader()
	_build_chalk_artist()
	_build_hula_hooper()
	_build_badminton_pair()
	_build_pogo_kid()
	_build_cartwheel_kid()
	_build_beach_wedding()
	_build_koala_tree()
	_build_cyclist_dog()
	_build_bubbler()
	_build_sundial()
	_build_rotunda()
	_build_maypole()
	_build_prom_walkers()

	# Liam's house at 139 Cruikshank St (replaces its baked OSM building) goes in
	# first so no shop can be placed on it.
	home = HomeManager.new()
	home.name = "Home"
	add_child(home)

	# Everything for the start of the game is picked around home (139
	# Cruikshank St) and Bay Street, not out at Beach Street 1.2 km away.
	var home_origin: Vector3 = Vector3(home.house_center().x, 0.0, home.house_center().y)
	robberies = RobberyManager.new()
	robberies.name = "Robberies"
	add_child(robberies)
	robberies.setup(home_origin)
	robberies.robbed.connect(_on_robbed)
	robberies.notice.connect(_on_player_notice)
	robberies.player = player

	# The supermarkets and gun shops sit in real buildings too, and are enterable.
	shops = ShopManager.new()
	shops.name = "Shops"
	add_child(shops)
	var avoid: Array[Vector2] = [home.house_center(), Vector2(home.door_pos().x, home.door_pos().z)]
	for rspot: Dictionary in robberies.spots():
		avoid.append(rspot["pos"] as Vector2)
		avoid.append(rspot["center"] as Vector2)
	shops.setup(home_origin, avoid)

	# First mission: Finn and Oscar at Guzman y Gomez (GYG) on Bay Street.
	var used: Array[Vector2] = avoid.duplicate()
	for sspot: Dictionary in shops.spots():
		used.append(sspot["pos"] as Vector2)
		used.append(sspot["center"] as Vector2)
	mission = MissionManager.new()
	mission.name = "Mission"
	add_child(mission)
	mission.player = player
	mission.people = people
	mission.robberies = robberies
	mission.setup(used)
	mission.objective_changed.connect(_on_mission_objective_changed)
	mission.dialogue_requested.connect(_on_mission_dialogue)
	mission.dialogue_ended.connect(_on_mission_dialogue_ended)
	mission.reward.connect(_on_mission_reward)
	mission.notice.connect(_on_player_notice)
	player.shot_fired.connect(_on_player_shot_fired)

	# Spawn the car outside Liam's house instead of Beach Street.
	car.set_spawn(home.drive_spawn_transform())


func _build_traffic() -> void:
	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	add_child(traffic)
	traffic.target = car
	traffic.player_car = car
	traffic.sky = sky_controller
	trams = TramManager.new()
	trams.name = "Trams"
	add_child(trams)
	trams.player = player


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
	# The HUD lifts the speedometer above the on-screen steering pad.
	hud.touch_controls = touch_controls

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
	pause_menu.touch_controls_requested.connect(_toggle_touch_controls)
	pause_menu.music_requested.connect(_toggle_music)
	pause_menu.fov_requested.connect(_cycle_fov)
	pause_menu.looksens_requested.connect(_cycle_look_sens)
	pause_menu.invertlook_requested.connect(_toggle_invert_look)
	pause_menu.speedo_requested.connect(_toggle_speedo)
	pause_menu.photo_requested.connect(_toggle_photo_mode)
	pause_menu.set_music_text(_music_on)
	_apply_look_prefs()
	if hud != null:
		hud.set_speedo_mph(_load_speedo_pref())
		pause_menu.set_speedo_text(hud.speedo_mph())
	pause_menu.reset_car_requested.connect(_pause_reset)
	pause_menu.mod_shop_requested.connect(_pause_mod_shop)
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
	if respray_pos != Vector3.ZERO:
		hud.set_respray_marker(Vector2(respray_pos.x, respray_pos.z))
	if police != null and police.radio != null:
		police.radio.radio_line.connect(_on_radio_line)
	if phone_ui != null:
		phone_ui.mission = mission

	# Shop / supermarket interface (layer 8, works while the game is paused)
	shop_ui = ShopUI.new()
	shop_ui.name = "ShopUI"
	shop_ui.shop = shops
	shop_ui.player = player
	add_child(shop_ui)
	shop_ui.close_requested.connect(_close_shop)
	shop_ui.purchased.connect(_on_shop_purchased)

	# Bay St Spray mod shop (layer 8, works while the game is paused)
	mod_shop_ui = ModShopUI.new()
	mod_shop_ui.name = "ModShopUI"
	add_child(mod_shop_ui)
	mod_shop_ui.close_requested.connect(_close_mod_shop)
	mod_shop_ui.purchased.connect(_on_shop_purchased)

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
	_update_intro(delta)
	if post_material != null and car != null:
		var speed_value: float = clampf(car.speed_kmh / 235.0, 0.0, 1.0) if in_vehicle else 0.0
		post_material.set_shader_parameter("speed", speed_value)
	_crash_sfx_cd = maxf(0.0, _crash_sfx_cd - delta)
	_save_timer -= delta
	if _save_timer <= 0.0:
		_save_timer = 30.0
		_save_game()
	if _music_player != null:
		_music_player.stream_paused = not in_vehicle or _paused or _map_open or not _music_on
	if _photo_mode and _photo_cam != null:
		_update_photo_camera()
	_update_talk_state()
	_update_mission(delta)
	_update_wanted(delta)
	if _dying_active:
		_dying_timer -= delta
		if _dying_timer <= 0.0:
			_finish_death_respawn()
	if hud != null:
		hud.wanted_stars = wanted_stars
		hud.set_cop_markers(police.car_positions_2d() if police != null else PackedVector2Array())
		hud.wanted_spotted = police.any_sees() if police != null else true
	_update_external_hints()
	_update_performance(delta)
	if _selftest:
		if car != null and car.abs_active:
			_selftest_abs_seen = true
		_selftest_tick(delta)


func _physics_process(_delta: float) -> void:
	if _selftest and _selftest_stage == 14 and _selftest_crash_setup_ok and traffic != null and _crash_body != null and is_instance_valid(_crash_body):
		var pce: int = traffic._entry_index_for_body(_crash_body)
		if pce >= 0:
			var pentry: Dictionary = traffic._cars[pce]
			if bool(pentry.get("free", false)) or bool(pentry.get("wreck", false)):
				_crash_hit_speed = maxf(_crash_hit_speed, Vector2(_crash_body.linear_velocity.x, _crash_body.linear_velocity.z).length())
				if car != null:
					_crash_car_after_speed = maxf(_crash_car_after_speed, Vector2(car.linear_velocity.x, car.linear_velocity.z).length())
	if Input.is_action_just_pressed("interact"):
		_interact_pressed()
	if Input.is_action_just_pressed("drink_zombik") and not in_vehicle and player != null:
		if not _paused and not _map_open and not _shop_open and not _dying_active:
			player.drink_zombik()
	_update_focus_state()
	_update_near_miss()
	_update_drift(_delta)
	_update_air(_delta)
	var raining_now: bool = sky_controller != null and sky_controller.rain_amount > 0.25
	if raining_now != _umbrellas_on:
		_umbrellas_on = raining_now
		if people != null:
			people.set_rain_umbrellas(raining_now)
	_gull_cry_timer -= _delta
	_foghorn_timer -= _delta
	if _foghorn_timer <= 0.0 and sky_controller != null and sky_controller.night_factor > 0.5 and _near_shore():
		_foghorn_timer = randf_range(25.0, 45.0)
		Sfx.play(self, "foghorn", -16.0, randf_range(0.95, 1.05))
		_foghorns_played += 1
	if _gull_cry_timer <= 0.0:
		_gull_cry_timer = randf_range(6.0, 14.0)
		if _near_shore():
			Sfx.play(self, "gull_cry", -20.0, randf_range(0.92, 1.08))
	_update_balloon(_delta)
	_update_turbines(_delta)
	_update_lighthouse(_delta)
	_update_steam(_delta)
	_update_pigeons(_delta)
	_update_busker(_delta)
	_update_cat(_delta)
	_update_bells(_delta)
	_update_ferry(_delta)
	_update_perched_gulls(_delta)
	_update_fisherman(_delta)
	_update_buoys(_delta)
	_update_yacht(_delta)
	_update_kitesurfer(_delta)
	_update_pedalos(_delta)
	_update_volleyball(_delta)
	_update_fountain(_delta)
	_update_ferris_wheel(_delta)
	_update_blimp(_delta)
	_update_carousel(_delta)
	_update_palms(_delta)
	_update_fireworks(_delta)
	_update_icecream_cart(_delta)
	_update_lifeguard_tower(_delta)
	_update_ducks(_delta)
	_update_leaves(_delta)
	_update_flock(_delta)
	_update_mist(_delta)
	_update_dust_devil(_delta)
	_update_motes(_delta)
	_update_seaplane(_delta)
	_update_paraglider(_delta)
	_update_statue(_delta)
	_update_playground(_delta)
	_update_kite_flyer(_delta)
	_update_sandcastles(_delta)
	_update_kayaker(_delta)
	_update_cargo_ship(_delta)
	_update_whale(_delta)
	_update_dolphins(_delta)
	_update_market_stalls(_delta)
	_update_bus_stop(_delta)
	_update_balloon2(_delta)
	_update_festival_kites(_delta)
	_update_gusty_umbrella(_delta)
	_update_crabs(_delta)
	_update_dog_walker(_delta)
	_update_taichi(_delta)
	_update_regatta(_delta)
	_update_windsock(_delta)
	_update_rowboat(_delta)
	_update_pelicans(_delta)
	_update_cormorants(_delta)
	_update_bonfire(_delta)
	_update_clock_post(_delta)
	_update_boardwalk(_delta)
	_update_surf_shack(_delta)
	_update_beach_shower(_delta)
	_update_trawler(_delta)
	_update_glasshouse(_delta)
	_update_rooftops(_delta)
	_update_crowd(_delta)
	_update_sun_glare()
	_update_bundles(_delta)
	_update_rain_ripples(_delta)
	_update_roadworks(_delta)
	_update_cyclists(_delta)
	_update_swimmers(_delta)
	_update_sup(_delta)
	_update_dog_walkers(_delta)
	_update_skaters(_delta)
	_update_joggers(_delta)
	_update_surfer_walker(_delta)
	_update_pram_walker(_delta)
	_update_wheelchair(_delta)
	_update_banners(_delta)
	_update_rollerblader(_delta)
	_update_scooter_rider(_delta)
	_update_tradie(_delta)
	_update_tourists(_delta)
	_update_feeder(_delta)
	_update_offleash(_delta)
	_update_prom_walkers(_delta)
	_update_drone(_delta)
	_update_wrong_way(_delta)


## B (map_close / ui_cancel) puts the phone away. Runs in _input so the phone
## closes at once, before any other handler sees the button.
func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		_last_input_joypad = true
	elif event is InputEventKey or event is InputEventMouseButton or event is InputEventScreenTouch:
		_last_input_joypad = false
	if _intro_active and _intro_ready and _intro_press(event):
		_begin_intro_swoop()
		get_viewport().set_input_as_handled()
		return
	if phone_ui != null and phone_ui.visible and not _paused and not _map_open and not _shop_open and not _dying_active:
		if event.is_action_pressed("map_close") or event.is_action_pressed("ui_cancel"):
			_close_phone()
			get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if _intro_active:
		if _intro_ready and _intro_press(event):
			_begin_intro_swoop()
		get_viewport().set_input_as_handled()
		return
	if _photo_mode:
		_handle_photo_input(event)
		return
	if _paused or _map_open or _shop_open or _dying_active:
		return
	if event.is_action_pressed("map_close") and (_talk_ped >= 0 or _talk_family >= 0):
		_end_talk()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("map_close") and mission != null and mission.talking:
		mission.end_talk()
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
	elif event.is_action_pressed("reset_car"):
		_reset_car()
	if event.is_action_pressed("toggle_help"):
		_toggle_help()


# ---------------------------------------------------------------------------
# Driving <-> walking, pause, phone
# ---------------------------------------------------------------------------

func _interact_pressed() -> void:
	if _paused or _map_open or _shop_open or _mod_shop_open or _dying_active or player == null:
		return
	# Y while the phone is out just puts it away.
	if phone_ui != null and phone_ui.visible:
		_close_phone()
		return
	if in_vehicle:
		if player.wheel_open:
			return
		if _in_respray_bay() and _try_respray():
			return
		_try_exit_vehicle()
		return
	if player.wheel_open or player.dying:
		return
	# mission conversation: Y advances the line
	if mission != null and mission.talking:
		mission.advance_talk()
		return
	# active conversation: Y advances the line
	if _talk_family >= 0:
		_advance_family_talk()
		return
	if _talk_ped >= 0:
		_advance_talk()
		return
	# first mission: Finn and Oscar at GYG
	if mission != null and mission.try_interact(player.global_position, true):
		return
	# shops (supermarkets / gun shops): enter at the door, buy at the counter
	if shops != null:
		var shop_res: int = shops.try_interact(player.global_position)
		if shop_res == 1:
			_on_shop_changed()
			return
		if shop_res == 2:
			_open_shop(shops.at_shop_index())
			return
	# Liam's house at 139 Cruikshank St: door, stairs and family chat
	if home != null:
		if home.at_home:
			if home.try_stair(player.global_position):
				_on_home_stairs()
				return
			var fam_idx: int = home.family_talk_at(player.global_position)
			if fam_idx >= 0:
				_start_family_talk(fam_idx)
				return
		if home.try_interact(player.global_position):
			_on_home_changed()
			return
	# robbery shops: enter at the door, rob at the counter
	if robberies != null:
		var rob_res: int = robberies.try_interact(player.global_position)
		if rob_res == 1:
			_on_robbery_changed()
			return
		if rob_res == 2:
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
	_close_phone()
	_set_mouse_captured(true)
	if was_flooded:
		hud.show_toast("Car flooded - get clear, then " + ("Guide or Pause > RESET TO ROAD" if _joypad_mode() else "press R (Pause > RESET TO ROAD)") + " to tow it back", 4.2)


func _try_enter_vehicle() -> void:
	if in_vehicle or player == null or _dying_active:
		return
	if player.distance_to_car() > Player.INTERACT_RANGE:
		return
	_end_talk()
	if mission != null:
		mission.end_talk()
	if home != null:
		home.at_home = false
		home.home_level = 0
	if shops != null:
		shops.force_leave()
	if robberies != null:
		robberies.force_leave()
	car.close_door()
	in_vehicle = true
	player.leave_foot()
	car.set_driver_inside(true)
	camera_rig.set_active(true)
	if people != null:
		people.clear_cops()
	_update_mode_targets()
	touch_controls.set_mode(true)
	_close_phone()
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
	if not in_vehicle:
		if home != null and home.at_home and home.stream_anchor() != null:
			# keep streaming the city around the house while Liam is indoors
			node = home.stream_anchor()
		elif shops != null and shops.at_shop_index() >= 0 and shops.stream_anchor() != null:
			node = shops.stream_anchor()
		elif robberies != null and robberies.at_spot_index() >= 0 and robberies.stream_anchor() != null:
			node = robberies.stream_anchor()
	chunk_manager.target = node
	traffic.target = node
	_sync_map_override()
	if police != null:
		police.in_vehicle = in_vehicle
	if weather_effects != null and player != null:
		weather_effects.camera = camera_rig.camera if in_vehicle else player.camera


## Indoors: show Liam on the map, minimap and HUD at the building he is in,
## not at the hidden interior room far outside the city.
func _sync_map_override() -> void:
	if map_screen == null:
		return
	if home != null and home.at_home:
		map_screen.set_player_override(home.house_center())
	elif shops != null and shops.at_shop_index() >= 0:
		map_screen.set_player_override(shops.active_door_pos())
	elif robberies != null and robberies.at_spot_index() >= 0:
		map_screen.set_player_override(robberies.active_door_pos())
	else:
		map_screen.clear_player_override()


func _reset_player_on_foot() -> void:
	if player == null:
		return
	var flat: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	var hit: Dictionary = WorldData.nearest_road(flat, 400.0)
	if hit.is_empty():
		player.teleport_on_foot(WorldData.spawn_transform().origin)
		hud.show_toast("Back on dry land")
		return
	var road: RoadData = hit["road"] as RoadData
	var point: Vector2 = road.point_at_offset(float(hit["offset"]))
	player.teleport_on_foot(Vector3(point.x, 0.0, point.y))
	hud.show_toast("Back on dry land")


func _toggle_phone() -> void:
	if phone_ui == null or in_vehicle or _paused or _map_open or _shop_open or _dying_active:
		return
	if phone_ui.visible:
		_close_phone()
	else:
		phone_ui.visible = true
		if player != null:
			player.phone_open = true
		if touch_controls != null:
			touch_controls.reset_inputs()


func _close_phone() -> void:
	if phone_ui != null:
		if phone_ui.visible and player != null:
			# B closes the phone (map_close) and B is also reload on foot.
			player.action_lock = 0.2
		phone_ui.visible = false
	if player != null:
		player.phone_open = false


func _on_player_notice(text: String) -> void:
	hud.show_toast(text)


func _open_pause() -> void:
	if _paused or _map_open or _shop_open or _mod_shop_open or _dying_active:
		return
	_end_talk()
	if mission != null:
		mission.end_talk()
	_paused = true
	_focus_now = false
	Engine.time_scale = 1.0
	if player != null:
		player.focus_active = false
	touch_controls.reset_inputs()
	player.close_wheel(false)
	_close_phone()
	pause_menu.open(in_vehicle, in_vehicle or (car != null and car.needs_tow()))
	pause_menu.set_mod_shop_enabled(mod_shop_available())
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
# On-screen touch controls setting (see Pause > TOUCH CONTROLS). First launch
# on a touch device with no gamepad connected turns them ON, so an iPad player
# is never stuck without driving/walking buttons; the choice is then saved.
# ---------------------------------------------------------------------------

func _touch_controls_default() -> bool:
	return _is_touch_platform() and Input.get_connected_joypads().is_empty()


func _load_touch_setting() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return _touch_controls_default()
	if not cfg.has_section_key("controls", "touch_controls"):
		return _touch_controls_default()
	return bool(cfg.get_value("controls", "touch_controls", false))


func _save_touch_setting() -> void:
	if _selftest:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("controls", "touch_controls", _touch_on)
	cfg.save(_quality_path())


func _apply_touch_setting() -> void:
	if touch_controls != null:
		touch_controls.set_enabled(_touch_on)
	if pause_menu != null:
		pause_menu.set_touch_text(_touch_on)
	if phone_ui != null:
		phone_ui.touch_hint = _touch_on and _is_touch_platform()


## Pause-menu look settings: FOV presets (added to each camera's base FOV),
## sensitivity presets (multiplier on mouse/touch/stick look) and Y invert.
## Persisted in the quality cfg under "controls" (like the music pref).
const FOV_PRESETS = [-5.0, 0.0, 5.0, 10.0]
const LOOK_SENS_PRESETS = [0.7, 1.0, 1.3, 1.6]


func _load_look_prefs() -> void:
	if player == null:
		return
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return
	player.fov_offset = float(cfg.get_value("controls", "fov_offset", 0.0))
	player.look_sensitivity = float(cfg.get_value("controls", "look_sens", 1.0))
	player.invert_look = bool(cfg.get_value("controls", "invert_look", false))
	_apply_look_prefs()


func _save_look_prefs() -> void:
	if player == null:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("controls", "fov_offset", player.fov_offset)
	cfg.set_value("controls", "look_sens", player.look_sensitivity)
	cfg.set_value("controls", "invert_look", player.invert_look)
	cfg.save(_quality_path())


func _apply_look_prefs() -> void:
	if player == null:
		return
	if camera_rig != null:
		camera_rig.fov_offset = player.fov_offset
	if pause_menu != null:
		pause_menu.set_fov_text(player.fov_offset)
		pause_menu.set_looksens_text(player.look_sensitivity)
		pause_menu.set_invertlook_text(player.invert_look)


func _load_speedo_pref() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return false
	return bool(cfg.get_value("controls", "speedo_mph", false))


func _save_speedo_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("controls", "speedo_mph", hud != null and hud.speedo_mph())
	cfg.save(_quality_path())


func _load_music_pref() -> bool:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return true
	return bool(cfg.get_value("audio", "music_on", true))


func _save_music_pref() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("audio", "music_on", _music_on)
	cfg.save(_quality_path())



## Photo mode: hide the HUD/touch controls and orbit a free camera around
## Liam (or the car, drone-style). Drag rotates, scroll/pinch zooms, the
## on-screen buttons exit or save a PNG to the app's photo folder.
func _toggle_photo_mode() -> void:
	if _dying_active or _shop_open or _map_open:
		return
	if _photo_mode:
		_exit_photo_mode()
		return
	_resume_game()
	_photo_mode = true
	if _photo_cam == null:
		_photo_cam = Camera3D.new()
		_photo_cam.name = "PhotoCamera"
		_photo_cam.fov = 55.0
		_photo_cam.far = 4000.0
		add_child(_photo_cam)
	var target_pos: Vector3 = _photo_target_pos()
	var cam_now: Camera3D = camera_rig.camera if in_vehicle and camera_rig != null else player.camera
	if cam_now != null:
		var off: Vector3 = cam_now.global_position - (target_pos + Vector3(0.0, 1.0, 0.0))
		if off.length() > 0.5:
			_photo_yaw = atan2(off.x, off.z)
			_photo_pitch = clampf(asin(clampf(off.normalized().y, -1.0, 1.0)), 0.03, 1.35)
			_photo_dist = clampf(off.length(), _photo_min_dist(), 60.0)
	if camera_rig != null:
		camera_rig.set_active(false)
	_photo_cam.current = true
	if hud != null:
		hud.visible = false
	if touch_controls != null:
		touch_controls.visible = false
	_build_photo_ui()
	_photo_ui.visible = true
	_update_photo_camera()


func _exit_photo_mode() -> void:
	_photo_mode = false
	_apply_photo_filter(0)
	if _photo_cam != null:
		_photo_cam.current = false
	if in_vehicle and camera_rig != null:
		camera_rig.set_active(true)
	elif player != null:
		player.set_foot_camera_current(true)
	if hud != null:
		hud.visible = true
	if touch_controls != null:
		touch_controls.visible = true
	if _photo_ui != null:
		_photo_ui.visible = false


func _photo_min_dist() -> float:
	return 2.5


func _photo_target_pos() -> Vector3:
	if in_vehicle and car != null:
		return car.global_position
	if player != null:
		return player.global_position
	return Vector3.ZERO


func _update_photo_camera() -> void:
	var center: Vector3 = _photo_target_pos() + Vector3(0.0, 1.2, 0.0)
	var cp: float = cos(_photo_pitch)
	var off: Vector3 = Vector3(sin(_photo_yaw) * cp, sin(_photo_pitch), cos(_photo_yaw) * cp) * _photo_dist
	_photo_cam.global_position = center + off
	_photo_cam.look_at(center, Vector3.UP)


func _handle_photo_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event as InputEventMouseMotion
		_photo_yaw -= mm.relative.x * 0.005
		_photo_pitch = clampf(_photo_pitch + mm.relative.y * 0.005, 0.03, 1.45)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var sd: InputEventScreenDrag = event as InputEventScreenDrag
		_photo_yaw -= sd.relative.x * 0.008
		_photo_pitch = clampf(_photo_pitch + sd.relative.y * 0.008, 0.03, 1.45)
		get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture:
		var mg: InputEventMagnifyGesture = event as InputEventMagnifyGesture
		if mg.factor > 0.01:
			_photo_dist = clampf(_photo_dist / mg.factor, _photo_min_dist(), 60.0)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_MIDDLE:
			_cycle_photo_filter()
			get_viewport().set_input_as_handled()
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_photo_dist = clampf(_photo_dist * 0.9, _photo_min_dist(), 60.0)
			get_viewport().set_input_as_handled()
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_photo_dist = clampf(_photo_dist * 1.1, _photo_min_dist(), 60.0)
			get_viewport().set_input_as_handled()


func _take_photo() -> bool:
	var dir: String = "user://photos"
	if not DirAccess.dir_exists_absolute(dir):
		DirAccess.make_dir_recursive_absolute(dir)
	var img: Image = get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return false
	var path: String = "%s/photo_%d.png" % [dir, Time.get_ticks_msec() / 1000]
	var err: Error = img.save_png(path)
	if err == OK and hud != null:
		hud.show_toast("PHOTO SAVED")
	return err == OK


func _build_photo_ui() -> void:
	if _photo_ui != null:
		return
	_photo_ui = CanvasLayer.new()
	_photo_ui.name = "PhotoUI"
	_photo_ui.layer = 9
	add_child(_photo_ui)
	var hint: Label = Label.new()
	hint.text = "PHOTO MODE · drag to orbit · scroll / pinch to zoom"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.anchor_right = 1.0
	hint.offset_top = 10.0
	hint.add_theme_font_size_override("font_size", 20)
	hint.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	hint.add_theme_constant_override("shadow_offset_x", 2)
	hint.add_theme_constant_override("shadow_offset_y", 2)
	_photo_ui.add_child(hint)
	var exit_btn: Button = Button.new()
	exit_btn.text = "EXIT"
	exit_btn.anchor_left = 1.0
	exit_btn.anchor_right = 1.0
	exit_btn.offset_left = -110.0
	exit_btn.offset_right = -16.0
	exit_btn.offset_top = 12.0
	exit_btn.offset_bottom = 56.0
	exit_btn.pressed.connect(_toggle_photo_mode)
	_photo_ui.add_child(exit_btn)
	var shot_btn: Button = Button.new()
	shot_btn.text = "SAVE PHOTO"
	shot_btn.anchor_left = 1.0
	shot_btn.anchor_top = 1.0
	shot_btn.anchor_right = 1.0
	shot_btn.anchor_bottom = 1.0
	shot_btn.offset_left = -190.0
	shot_btn.offset_right = -24.0
	shot_btn.offset_top = -84.0
	shot_btn.offset_bottom = -24.0
	shot_btn.pressed.connect(_take_photo)
	_photo_ui.add_child(shot_btn)
	_photo_ui.visible = false


func _toggle_music() -> void:
	_music_on = not _music_on
	_save_music_pref()
	if pause_menu != null:
		pause_menu.set_music_text(_music_on)
	if hud != null:
		hud.show_toast("MUSIC: %s" % ("ON" if _music_on else "OFF"))


func _cycle_fov() -> void:
	var idx: int = 1
	for i in range(FOV_PRESETS.size()):
		if absf(player.fov_offset - float(FOV_PRESETS[i])) < 0.01:
			idx = i
			break
	player.fov_offset = float(FOV_PRESETS[(idx + 1) % FOV_PRESETS.size()])
	_save_look_prefs()
	_apply_look_prefs()
	if hud != null:
		hud.show_toast("FOV: %d" % int(roundf(70.0 + player.fov_offset)))


func _cycle_look_sens() -> void:
	var idx: int = 1
	for i in range(LOOK_SENS_PRESETS.size()):
		if absf(player.look_sensitivity - float(LOOK_SENS_PRESETS[i])) < 0.01:
			idx = i
			break
	player.look_sensitivity = float(LOOK_SENS_PRESETS[(idx + 1) % LOOK_SENS_PRESETS.size()])
	_save_look_prefs()
	_apply_look_prefs()
	if hud != null:
		hud.show_toast("LOOK SENS: %.1fx" % player.look_sensitivity)


func _toggle_invert_look() -> void:
	player.invert_look = not player.invert_look
	_save_look_prefs()
	_apply_look_prefs()
	if hud != null:
		hud.show_toast("INVERT LOOK: %s" % ("ON" if player.invert_look else "OFF"))


func _toggle_speedo() -> void:
	var on_now: bool = not (hud != null and hud.speedo_mph())
	if hud != null:
		hud.set_speedo_mph(on_now)
	_save_speedo_pref()
	if pause_menu != null:
		pause_menu.set_speedo_text(on_now)
	if hud != null:
		hud.show_toast("SPEEDO: %s" % ("MPH" if on_now else "KM/H"))


func _toggle_touch_controls() -> void:
	_touch_on = not _touch_on
	_apply_touch_setting()
	_save_touch_setting()
	if hud != null:
		hud.show_toast("TOUCH CONTROLS: %s" % ("ON" if _touch_on else "OFF"))


# ---------------------------------------------------------------------------
# Graphics quality (Low / Balanced / High) and FPS counter
# ---------------------------------------------------------------------------

## Autosave (cash, health, weapons/ammo, position, time/weather, mission
## progress) to user://port_melbourne_save.cfg. Saved on a 30 s timer,
## on mission/robbery rewards, and when the iPad app loses focus.
## The self-test writes to a separate test file so it never clobbers
## a real save; _save_game/_load_game take force=true there.
func _save_path() -> String:
	return "user://port_melbourne_save_test.cfg" if _selftest else "user://port_melbourne_save.cfg"


func _save_game(force: bool = false) -> void:
	if (_selftest and not force) or player == null or car == null:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.set_value("save", "version", 1)
	cfg.set_value("save", "cash", player.cash)
	cfg.set_value("save", "health", player.health)
	cfg.set_value("save", "zombiks", player.zombiks)
	var ids: Array[String] = []
	var mags: Array[int] = []
	var reserves: Array[int] = []
	for w: WeaponDef in player.weapons:
		ids.append(w.id)
		mags.append(w.mag)
		reserves.append(w.reserve)
	cfg.set_value("save", "weapon_ids", ids)
	cfg.set_value("save", "weapon_mags", mags)
	cfg.set_value("save", "weapon_reserves", reserves)
	cfg.set_value("save", "equipped_id", player.equipped_id)
	cfg.set_value("save", "has_bat", player.has_bat)
	cfg.set_value("save", "player_pos", player.global_position)
	cfg.set_value("save", "player_yaw", player.look_yaw)
	cfg.set_value("save", "in_vehicle", in_vehicle)
	cfg.set_value("save", "car_transform", car.global_transform)
	cfg.set_value("save", "car_mods", [car.mod_engine, car.mod_grip, car.mod_armor, car.mod_neon])
	if sky_controller != null:
		cfg.set_value("save", "time_of_day", sky_controller.time_of_day)
		cfg.set_value("save", "weather", int(sky_controller.weather))
	if mission != null:
		cfg.set_value("save", "mission_step", mission.step)
		cfg.set_value("save", "mission_completed", mission.completed)
		cfg.set_value("save", "mission_ishaan", mission.completed_ishaan)
		cfg.set_value("save", "mission_parcel", mission.completed_parcel)
		cfg.set_value("save", "mission_big", mission.completed_big)
	cfg.save(_save_path())


func _load_game(force: bool = false) -> bool:
	if (_selftest and not force) or player == null or car == null:
		return false
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_save_path()) != OK or not cfg.has_section("save"):
		return false
	player.cash = int(cfg.get_value("save", "cash", player.cash))
	player.zombiks = int(cfg.get_value("save", "zombiks", player.zombiks))
	player.health = clampf(float(cfg.get_value("save", "health", player.health)), 1.0, Player.MAX_HEALTH)
	var ids: Array = cfg.get_value("save", "weapon_ids", []) as Array
	var mags: Array = cfg.get_value("save", "weapon_mags", []) as Array
	var reserves: Array = cfg.get_value("save", "weapon_reserves", []) as Array
	if not ids.is_empty():
		player.weapons.clear()
		for i: int in range(ids.size()):
			var wid: String = String(ids[i])
			if player.give_weapon(wid):
				for w: WeaponDef in player.weapons:
					if w.id == wid:
						if i < mags.size():
							w.mag = clampi(int(mags[i]), 0, w.mag_size)
						if i < reserves.size():
							w.reserve = maxi(int(reserves[i]), 0)
		player.has_bat = bool(cfg.get_value("save", "has_bat", false))
		var equipped: String = String(cfg.get_value("save", "equipped_id", ""))
		if equipped == "melee":
			if player.has_bat:
				player.equip_slot(player.slot_for_id("melee"))
		elif player.has_weapon(equipped):
			player.equip_slot(player.slot_for_id(equipped))
	var was_in_vehicle: bool = bool(cfg.get_value("save", "in_vehicle", true))
	var car_tf: Transform3D = cfg.get_value("save", "car_transform", car.global_transform) as Transform3D
	car.global_transform = car_tf
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	car.speed_kmh = 0.0
	var car_mods: Array = cfg.get_value("save", "car_mods", [0, 0, 0]) as Array
	if car_mods.size() >= 3:
		car.set_mods(int(car_mods[0]), int(car_mods[1]), int(car_mods[2]), int(car_mods[3]) if car_mods.size() >= 4 else 0)
	var player_pos: Vector3 = cfg.get_value("save", "player_pos", player.global_position) as Vector3
	var player_yaw: float = float(cfg.get_value("save", "player_yaw", 0.0))
	if was_in_vehicle:
		in_vehicle = true
		car.set_driver_inside(true)
	else:
		in_vehicle = false
		car.set_driver_inside(false)
		player.enter_foot(car, player_pos, player_yaw)
		if camera_rig != null:
			camera_rig.set_active(false)
		player.set_foot_camera_current(true)
		_update_mode_targets()
		if touch_controls != null:
			touch_controls.set_mode(false)
	player.look_yaw = player_yaw
	if sky_controller != null:
		sky_controller.set_time(float(cfg.get_value("save", "time_of_day", sky_controller.time_of_day)))
		var weather_v: SkyController.Weather = SkyController.Weather.CLEAR
		match int(cfg.get_value("save", "weather", int(sky_controller.weather))):
			SkyController.Weather.OVERCAST:
				weather_v = SkyController.Weather.OVERCAST
			SkyController.Weather.DRIZZLE:
				weather_v = SkyController.Weather.DRIZZLE
			SkyController.Weather.RAIN:
				weather_v = SkyController.Weather.RAIN
		sky_controller.set_weather(weather_v)
	if mission != null:
		mission.apply_saved_state(int(cfg.get_value("save", "mission_step", mission.step)), bool(cfg.get_value("save", "mission_completed", mission.completed)), bool(cfg.get_value("save", "mission_ishaan", mission.completed_ishaan)), bool(cfg.get_value("save", "mission_parcel", mission.completed_parcel)), bool(cfg.get_value("save", "mission_big", mission.completed_big)))
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_save_game()


func _quality_path() -> String:
	return "user://port_melbourne.cfg"


func _is_touch_platform() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


## First-launch default: Balanced on touch devices (the iPad Air target,
## locked to 30 FPS), High on desktop. Migrates the old Low/High boolean:
## an explicit old choice is preserved (Low stays Low, High stays High).
func _load_quality_tier() -> int:
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(_quality_path()) != OK:
		return QUALITY_BALANCED if _is_touch_platform() else QUALITY_HIGH
	if cfg.has_section_key("video", "quality_tier"):
		return clampi(int(cfg.get_value("video", "quality_tier", QUALITY_HIGH)), QUALITY_LOW, QUALITY_HIGH)
	if cfg.has_section_key("video", "low_quality"):
		return QUALITY_LOW if bool(cfg.get_value("video", "low_quality", false)) else QUALITY_HIGH
	return QUALITY_BALANCED if _is_touch_platform() else QUALITY_HIGH


func _save_quality() -> void:
	if _selftest:
		return
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(_quality_path())
	cfg.set_value("video", "quality_tier", _quality_tier)
	# Legacy key kept so an older build still reads the Low choice correctly.
	cfg.set_value("video", "low_quality", _quality_tier == QUALITY_LOW)
	cfg.save(_quality_path())


func _toggle_quality() -> void:
	_apply_quality_tier((_quality_tier + 1) % 3)
	_save_quality()
	if hud != null:
		var text: String = ""
		match _quality_tier:
			QUALITY_LOW:
				text = "LOW · shadows/glow off, lighter shaders, shorter view, %d cars" % TrafficManager.LOW_CARS
			QUALITY_BALANCED:
				var how: String = "locked 30 FPS, 60%% render" if _is_touch_platform() else "80%% render"
				text = "BALANCED · %s, shadows, %d cars" % [how, BALANCED_CARS]
			_:
				text = "HIGH · shadows, glow + MSAA, longer view, %d cars" % TrafficManager.MAX_CARS
		hud.show_toast("GRAPHICS: %s" % text)


## Legacy two-level entry point (self-test and older call sites): true is
## Low, false is High. New code uses _apply_quality_tier().
func _apply_quality(low: bool) -> void:
	_apply_quality_tier(QUALITY_LOW if low else QUALITY_HIGH)


func _apply_quality_tier(tier: int) -> void:
	_quality_tier = clampi(tier, QUALITY_LOW, QUALITY_HIGH)
	_quality_low = _quality_tier == QUALITY_LOW
	var touch: bool = _is_touch_platform()
	# Touch devices (iPad) lock at 30 FPS for a steady frame pace; running at
	# 60 only heats the chip until it throttles. Desktop keeps the 60 cap.
	_fps_locked_30 = touch
	Engine.max_fps = 30 if _fps_locked_30 else 60
	# Cap physics catch-up steps: without this, a slow frame demands a
	# burst of physics ticks that eats the CPU the render needs, and
	# the frame rate spirals instead of recovering. The game simply
	# dilates time slightly under heavy load. (CI keeps the default.)
	Engine.max_physics_steps_per_frame = 8 if _selftest else 3
	if world_environment != null and world_environment.environment != null:
		world_environment.environment.glow_enabled = not _quality_low and not touch
	_base_render_scale = (TIER_TOUCH_SCALES if touch else TIER_DESKTOP_SCALES)[_quality_tier]
	_render_scale = _base_render_scale
	if get_viewport() != null:
		get_viewport().scaling_3d_scale = _render_scale
		# MSAA is tier-gated: chunky edges are the first thing low render
		# scales betray, but MSAA on an iPad costs the fill rate the
		# streaming world needs. Low stays off; desktop Balanced gets 2x;
		# High gets 2x on touch or 4x on desktop.
		var msaa := Viewport.MSAA_DISABLED
		if _quality_tier == QUALITY_HIGH:
			msaa = Viewport.MSAA_2X if touch else Viewport.MSAA_4X
		elif _quality_tier == QUALITY_BALANCED and not touch:
			msaa = Viewport.MSAA_2X
		get_viewport().msaa_3d = msaa
		# Shadow atlas resolution follows the tier too: wide soft texels at
		# Low, crisp shadows at High (matches the build-time size in
		# _build_environment for the default tier).
		var atlas_px: int = 1024 if _quality_low else (2048 if _quality_tier == QUALITY_BALANCED else 4096)
		RenderingServer.directional_shadow_atlas_set_size(atlas_px, false)
	if _post_rect != null:
		# The full-screen speed blur pass is desktop-High only.
		_post_rect.visible = _quality_tier == QUALITY_HIGH and not touch
	if sky_controller != null:
		sky_controller.shadows_allowed = not _quality_low
		sky_controller.view_fog_density = TIER_FOG_DENSITY[_quality_tier]
		sky_controller.apply()
	if sun != null:
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
		sun.directional_shadow_max_distance = maxf(TIER_SHADOW_DISTANCE[_quality_tier], 1.0)
	if chunk_manager != null:
		chunk_manager.set_quality_tier(_quality_tier)
	if weather_effects != null:
		weather_effects.set_quality_tier(_quality_tier)
	# Balanced keeps the detailed world shaders but uses the cheap sky.
	WorldMaterials.set_low_detail(_quality_low)
	if sky_material != null:
		sky_material.set_shader_parameter("low_detail", 1.0 if _quality_tier < QUALITY_HIGH else 0.0)
	if hud != null:
		hud.quality_label = QUALITY_NAMES[_quality_tier]
	if pause_menu != null:
		pause_menu.set_quality_text(_quality_tier)
	if touch_controls != null:
		touch_controls.set_quality_text(_quality_tier)
	_perf_trim = 0
	_perf_reset_clock()
	_low_fps_time = 0.0
	_high_fps_time = 0.0
	# Stay hands-off while chunks stream in after a quality change/load.
	var grace_now: int = Time.get_ticks_usec()
	_perf_grace_until = grace_now + int(PERF_GRACE_APPLY * 1000000.0)
	_perf_grace_hard_until = grace_now + int(PERF_GRACE_MAX * 1000000.0)
	_apply_trim()


## Governor trim steps: shorter view distance, fewer colliders, cars, people
## and rain drops. High always runs at trim 0 and steps down a tier instead;
## Low and Balanced trim in place before dropping a tier.
func _apply_trim() -> void:
	var t: int = _perf_trim if _quality_tier < QUALITY_HIGH else 0
	if chunk_manager != null:
		chunk_manager.set_trim(t)
		# A device deep in trim is main-thread bound: spend less of each
		# frame building chunks (pop-in slows, frames stay smooth).
		if not _selftest and not _intro_active:
			chunk_manager.build_budget_usec = 4500 if (t >= 2 and _fps_locked_30) else ChunkManager.BUILD_BUDGET_USEC
	if weather_effects != null:
		weather_effects.set_trim(t)
	if traffic != null:
		match _quality_tier:
			QUALITY_LOW:
				traffic.max_cars = TRIM_CARS[t]
			QUALITY_BALANCED:
				traffic.max_cars = TRIM_CARS_BALANCED[t]
			_:
				traffic.max_cars = TrafficManager.MAX_CARS
	if people != null:
		match _quality_tier:
			QUALITY_LOW:
				people.max_civilians = TRIM_PEDS[t]
			QUALITY_BALANCED:
				people.max_civilians = TRIM_PEDS_BALANCED[t]
			_:
				people.max_civilians = PedestrianManager.MAX_CIVILIANS


func _perf_reset_clock() -> void:
	_perf_clock = 0
	_perf_frames = 0


## Keep the governor hands-off for a few more seconds (teleports,
## respawns, interior jumps) while the world streams in around Liam.
func _perf_extend_grace(seconds: float) -> void:
	var until: int = Time.get_ticks_usec() + int(seconds * 1000000.0)
	_perf_grace_until = maxi(_perf_grace_until, until)
	_perf_grace_hard_until = maxi(_perf_grace_hard_until, until)


func _perf_player_slow() -> bool:
	if in_vehicle and car != null and is_instance_valid(car):
		return car.linear_velocity.length() < 3.0
	return true


## 30 FPS governor. It counts real frames over half-second windows (wall clock,
## so slow-motion moments do not fool it). Below the low threshold it lowers the
## 3D render scale at once; at the floor it steps the trim down (Low/Balanced)
## and finally steps down a whole tier (High -> Balanced -> Low) if 30 FPS
## still cannot hold. Between the low and relax thresholds it holds settings,
## so the frame rate stays steady instead of swinging. On locked-30 touch
## devices the relax threshold is "holding the cap" (29.2 FPS measured), since
## a capped engine can never exceed 30; settings then creep back up after
## 4-5 s of stable capped frames and step down again if that overshoots.
## It also stays hands-off for several seconds after loading, a quality
## change, or a teleport while chunks stream in, so transient build
## hitches do not trigger minutes of recovery steps.
func _update_performance(_delta: float) -> void:
	if _selftest or _paused or _map_open or _shop_open or _dying_active or _intro_active:
		_perf_reset_clock()
		return
	var now: int = Time.get_ticks_usec()
	# Teleports (respawn, interiors, tow-to-road) jump the player across
	# the map: forgive the streaming hitch that follows.
	if player != null and is_instance_valid(player):
		var pp: Vector2 = Vector2(player.global_position.x, player.global_position.z)
		if _perf_pos_init and pp.distance_to(_perf_last_pos) > 80.0:
			_perf_extend_grace(6.0)
		_perf_last_pos = pp
		_perf_pos_init = true
	if _perf_grace_until > now:
		# Parked/paused streaming (first load, quality switch while stopped)
		# can drag on; keep forgiving while the queue drains, capped.
		if now < _perf_grace_hard_until and chunk_manager != null and chunk_manager.pending_chunk_count() > 20 and _perf_player_slow():
			_perf_grace_until = now + 1000000
		_perf_clock = 0
		_perf_frames = 0
		return
	if _perf_clock == 0:
		_perf_clock = now
		_perf_frames = 0
		return
	_perf_frames += 1
	var span: float = float(now - _perf_clock) / 1000000.0
	if span < PERF_WINDOW:
		return
	var frames: int = _perf_frames
	_perf_clock = now
	_perf_frames = 0
	# Long windows (a hitch, a chunk build) still count as low-FPS evidence
	# below, with the credited time capped, so a device that is genuinely
	# struggling trims promptly instead of the governor looking away.
	var fps: float = float(frames) / span
	var low_fps: float = PERF_LOW_FPS_LOCKED if _fps_locked_30 else PERF_LOW_FPS
	var relax_fps: float = PERF_RELAX_FPS_LOCKED if _fps_locked_30 else PERF_RELAX_FPS
	var scale_changed: bool = false
	var trim_changed: bool = false
	if fps < low_fps:
		_high_fps_time = 0.0
		_low_fps_time += minf(span, 2.0)
		if _render_scale > MIN_RENDER_SCALE + 0.0005:
			# Drop fast when far below 30, gently when just under it.
			var drop: float = clampf((PERF_TARGET_FPS - fps) * 0.012, 0.05, 0.16)
			_render_scale = maxf(MIN_RENDER_SCALE, _render_scale - drop)
			scale_changed = true
		elif _quality_tier < QUALITY_HIGH:
			if _perf_trim < PERF_TRIM_LEVELS and _low_fps_time >= 1.5:
				_perf_trim += 1
				_low_fps_time = 0.0
				trim_changed = true
			elif _perf_trim >= PERF_TRIM_LEVELS and _quality_tier > QUALITY_LOW and _low_fps_time >= 3.5:
				# Lightest trim still cannot hold 30: step down a tier.
				# (Low itself has nowhere lower to go and simply stays lightest.)
				_apply_quality_tier(_quality_tier - 1)
				_save_quality()
				if hud != null:
					hud.show_toast("Graphics set to %s for a steady 30 FPS" % QUALITY_NAMES[_quality_tier], 3.2)
				trim_changed = true
		elif _low_fps_time >= 3.5:
			# High cannot hold 30 FPS even at the lowest render scale.
			_apply_quality_tier(_quality_tier - 1)
			_save_quality()
			if hud != null:
				hud.show_toast("Graphics set to %s for a steady 30 FPS" % QUALITY_NAMES[_quality_tier], 3.2)
			trim_changed = true
	elif fps > relax_fps:
		_low_fps_time = 0.0
		_high_fps_time += span
		if _perf_trim > 0:
			# Locked devices can never go far above the cap, so holding the
			# cap steadily for 8 s is their signal to give trim back.
			var trim_ready: bool = _high_fps_time >= (5.0 if _fps_locked_30 else 8.0) and (_fps_locked_30 or fps > PERF_RELAX_FPS + 8.0)
			if trim_ready:
				_perf_trim -= 1
				_high_fps_time = 0.0
				trim_changed = true
		elif _render_scale < _base_render_scale - 0.0005 and _high_fps_time >= (4.0 if _fps_locked_30 else 3.0):
			_render_scale = minf(_base_render_scale, _render_scale + 0.04)
			_high_fps_time = 0.0
			scale_changed = true
	else:
		# Dead band: hold what works so the frame rate does not swing.
		_low_fps_time = 0.0
		_high_fps_time = 0.0
	if trim_changed:
		_apply_trim()
	if scale_changed and get_viewport() != null:
		get_viewport().scaling_3d_scale = _render_scale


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
	if mission != null:
		mission.end_talk()
	_map_open = true
	_focus_now = false
	Engine.time_scale = 1.0
	player.focus_active = false
	player.external_hint = ""
	touch_controls.reset_inputs()
	player.close_wheel(false)
	_close_phone()
	# Indoors: show Liam on the map at the building he is in, not at the
	# hidden interior anchor.
	_sync_map_override()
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
		if phone_ui != null and phone_ui.visible:
			player.external_hint = "B  Put the phone away"
			return
		if _talk_ped >= 0 or _talk_family >= 0:
			player.external_hint = "Y  Continue talking   ·   B  End chat" if _talk_line_index < _talk_lines.size() - 1 else "Y  Finish chat"
			return
		if mission != null and mission.playing_dialogue():
			var prog: Vector2i = mission.dialogue_progress()
			player.external_hint = "Y  Continue talking   ·   B  End chat" if prog.x < prog.y - 1 else "Y  Finish talking"
			return
		var hint: String = ""
		if mission != null:
			hint = mission.hint_at(player.global_position, true)
		if hint.is_empty() and shops != null:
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
		if in_vehicle and _in_respray_bay():
			if not _respray_hint_shown:
				_respray_hint_shown = true
				if hud != null:
					hud.show_toast("Respray bay · stop, Y/F sprays $%d · pause menu: MOD SHOP for upgrades" % RESPRAY_PRICE, 3.4)
		else:
			_respray_hint_shown = false


## Pay'n'Spray-style respray bay snapped to the road near Bay Street:
## pink canopy, drive in, stop, press interact. Repaints, repairs and
## clears the wanted level for RESPRAY_PRICE.
## Resting at home (inside the house) heals faster than the slow natural
## regen: the safehouse breather between jobs.
const REST_HEAL_RATE: float = 8.0


func _rest_heal_tick(delta: float) -> void:
	if home == null or player == null or not home.at_home:
		return
	if player.health > 0.0 and not player.dying and player.health < Player.MAX_HEALTH:
		player.health = minf(Player.MAX_HEALTH, player.health + REST_HEAL_RATE * delta)


func _build_respray() -> void:
	var hit: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR, 80.0)
	if hit.is_empty():
		return
	var road: RoadData = hit["road"] as RoadData
	var off: float = float(hit["offset"])
	var point: Vector2 = hit["point"] as Vector2
	var dir: Vector2 = road.direction_at_offset(off)
	var perp: Vector2 = Vector2(-dir.y, dir.x)
	var center2: Vector2 = point + perp * (road.width * 0.5 + 3.0)
	var gy: float = WorldData.driving_surface_height(center2)
	respray_pos = Vector3(center2.x, gy, center2.y)
	_respray_root = Node3D.new()
	_respray_root.name = "ResprayBay"
	_respray_root.global_position = respray_pos
	_respray_root.rotation.y = atan2(-dir.x, -dir.y)
	add_child(_respray_root)
	var kit: MeshKit = MeshKit.new()
	var pink: Color = Color(0.85, 0.20, 0.55)
	for sx: float in [-1.8, 1.8]:
		for sz: float in [-2.7, 2.7]:
			kit.box(Vector3(0.22, 3.1, 0.22), Vector3(sx, 1.55, sz), pink)
	kit.box(Vector3(4.4, 0.22, 6.4), Vector3(0.0, 3.2, 0.0), Color(0.92, 0.92, 0.94))
	kit.box(Vector3(4.4, 0.55, 0.18), Vector3(0.0, 2.82, -3.2), pink)
	kit.commit(_respray_root, 0.3, 0.5, true, "ResprayMesh")
	var pad: MeshInstance3D = MeshInstance3D.new()
	var pad_mesh: BoxMesh = BoxMesh.new()
	pad_mesh.size = Vector3(4.0, 0.08, 5.8)
	pad.mesh = pad_mesh
	pad.position = Vector3(0.0, 0.04, 0.0)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.13, 0.13, 0.15)
	pad_mat.roughness = 0.9
	pad.material_override = pad_mat
	_respray_root.add_child(pad)
	var sign: Label3D = Label3D.new()
	sign.text = "SPRAY $%d" % RESPRAY_PRICE
	sign.pixel_size = 0.012
	sign.modulate = Color(1.0, 0.45, 0.78)
	sign.outline_size = 8
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0.0, 2.82, -3.35)
	_respray_root.add_child(sign)


func _in_respray_bay() -> bool:
	if respray_pos == Vector3.ZERO or car == null or not is_instance_valid(car) or not in_vehicle:
		return false
	var cp: Vector3 = car.global_position
	return Vector2(cp.x, cp.z).distance_to(Vector2(respray_pos.x, respray_pos.z)) < 3.4


## True when `rel` (target minus car, XZ) is a close alongside pass:
## alongside the car (not ahead/behind) within the squeeze band.
func _near_miss_geometry(rel: Vector2, fwd: Vector2, right: Vector2) -> bool:
	var along: float = rel.dot(fwd)
	var lat: float = absf(rel.dot(right))
	return absf(along) <= 2.2 and lat >= 1.9 and lat <= 2.9


## Pay the near-miss bonus for one traffic body, respecting its cooldown.
func _award_near_miss(key_id: int) -> bool:
	var now: int = Time.get_ticks_msec()
	if now < int(_near_miss_cooldowns.get(key_id, 0)):
		return false
	_near_miss_cooldowns[key_id] = now + 8000
	if now > _near_chain_until:
		_near_chain = 0
	_near_chain = mini(_near_chain + 1, 5)
	_near_chain_until = now + 5000
	var payout: int = mini(NEAR_MISS_REWARD * _near_chain, 100)
	if player != null:
		player.change_cash(payout, "Near miss")
	if hud != null:
		if _near_chain > 1:
			hud.show_toast("NEAR MISS x%d · +$%d" % [_near_chain, payout], 1.6)
		else:
			hud.show_toast("NEAR MISS · +$%d" % NEAR_MISS_REWARD, 1.6)
	Sfx.play(self, "whoosh", -10.0, randf_range(0.95, 1.1))
	return true


func _update_near_miss() -> void:
	if not in_vehicle or car == null or not is_instance_valid(car) or traffic == null or player == null:
		return
	if car.speed_kmh < NEAR_MISS_MIN_SPEED_KMH:
		return
	var car2: Vector2 = Vector2(car.global_position.x, car.global_position.z)
	var fwd3: Vector3 = -car.global_transform.basis.z
	var fwd2: Vector2 = Vector2(fwd3.x, fwd3.z).normalized()
	if fwd2.length_squared() < 0.01:
		return
	var right2: Vector2 = Vector2(-fwd2.y, fwd2.x)
	for entry_v: Variant in traffic._cars:
		var entry: Dictionary = entry_v as Dictionary
		if bool(entry.get("parked", false)) or bool(entry.get("wreck", false)):
			continue
		var body: RigidBody3D = entry.get("body", null) as RigidBody3D
		if body == null or not is_instance_valid(body):
			continue
		var rel: Vector2 = Vector2(body.global_position.x, body.global_position.z) - car2
		if rel.length() > 4.5:
			continue
		if _near_miss_geometry(rel, fwd2, right2):
			_award_near_miss(body.get_instance_id())


## Cash for a held drift: a small base plus $14 per second held, capped.
func _drift_reward_for(held: float) -> int:
	if held < DRIFT_MIN_TIME:
		return 0
	return mini(DRIFT_REWARD_MAX, int(12.0 + 14.0 * held))


## Bank an accumulated drift, if it lasted long enough and the cooldown
## from the last payout has passed. Always resets the accumulator.
func _bank_drift() -> bool:
	var reward: int = _drift_reward_for(_drift_time)
	_drift_time = 0.0
	if reward <= 0:
		return false
	var now: int = Time.get_ticks_msec()
	if now < _drift_cooldown_until:
		return false
	_drift_cooldown_until = now + 3000
	if now > _drift_chain_until:
		_drift_chain = 0
	_drift_chain = mini(_drift_chain + 1, 5)
	_drift_chain_until = now + 5000
	reward = mini(reward * _drift_chain, 360)
	if player != null:
		player.change_cash(reward, "Drift")
	if hud != null:
		if _drift_chain > 1:
			hud.show_toast("DRIFT x%d · +$%d" % [_drift_chain, reward], 1.6)
		else:
			hud.show_toast("DRIFT · +$%d" % reward, 1.6)
	Sfx.play(self, "whoosh", -12.0, randf_range(1.25, 1.45))
	return true


## Accumulate drift while the car slides fast and sideways; bank it when
## the slide ends (grip returns or the speed drops).
func _update_drift(delta: float) -> void:
	if not in_vehicle or car == null or not is_instance_valid(car):
		_drift_time = 0.0
		return
	var sliding: bool = car.speed_kmh >= DRIFT_MIN_SPEED_KMH and car.slip_amount >= DRIFT_MIN_SLIP
	if sliding:
		_drift_time = minf(_drift_time + delta, 10.0)
	else:
		_bank_drift()


## Cash for big air: base payout plus $15 per extra 0.4 s airborne.
func _air_reward_for(air_time: float, speed_kmh: float) -> int:
	if air_time < AIR_MIN_TIME or speed_kmh < AIR_MIN_SPEED_KMH:
		return 0
	return mini(AIR_REWARD_MAX, AIR_REWARD_BASE + int((air_time - AIR_MIN_TIME) / 0.4) * 15)


## Bank the current jump on landing. Always resets the accumulators.
func _bank_air() -> bool:
	var reward: int = _air_reward_for(_air_time, _air_max_speed)
	_air_time = 0.0
	_air_max_speed = 0.0
	if reward <= 0:
		return false
	if player != null:
		player.change_cash(reward, "Big air")
	if hud != null:
		hud.show_toast("BIG AIR · +$%d" % reward, 1.6)
	return true


## Track time off the ground while driving; bank the jump on landing.
func _update_air(delta: float) -> void:
	if not in_vehicle or car == null or not is_instance_valid(car):
		_air_time = 0.0
		_air_max_speed = 0.0
		_air_was_airborne = false
		return
	var airborne: bool = car.is_airborne()
	if airborne:
		_air_time = minf(_air_time + delta, 4.0)
		_air_max_speed = maxf(_air_max_speed, car.speed_kmh)
	elif _air_was_airborne:
		_bank_air()
	_air_was_airborne = airborne


## True when the player is within ~45 m of the water (shore, pier, boat).
func _near_shore() -> bool:
	if player == null:
		return false
	var pp: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	for off: Vector2 in [Vector2(45.0, 0.0), Vector2(-45.0, 0.0), Vector2(0.0, 45.0), Vector2(0.0, -45.0)]:
		if WorldData.is_water(pp + off):
			return true
	return false


## Hot-air balloon over the bay: banded envelope, basket and a pulsing
## burner glow, circling slowly high above the water. Built once here and
## steered by _update_balloon; far from the action so it stays cheap.
func _build_balloon() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var to_water: Vector2 = Vector2(-0.85, -0.35).normalized()
	var p: Vector2 = anchor
	for i in range(48):
		p = anchor + to_water * float(i) * 25.0
		if WorldData.is_water(p):
			break
	_balloon_center = Vector3(p.x, 0.0, p.y)
	_balloon = Node3D.new()
	_balloon.name = "Balloon"
	add_child(_balloon)
	var kit: MeshKit = MeshKit.new()
	var orange: Color = Color(0.85, 0.34, 0.10)
	var cream: Color = Color(0.94, 0.88, 0.72)
	var teal: Color = Color(0.10, 0.45, 0.48)
	kit.sphere(6.0, Vector3(0.0, 7.2, 0.0), orange, 18, 10)
	kit.sphere(6.07, Vector3(0.0, 6.9, 0.0), cream, 18, 10)
	kit.sphere(6.05, Vector3(0.0, 8.7, 0.0), teal, 18, 10)
	kit.cylinder(1.7, 2.0, Vector3(0.0, 2.2, 0.0), orange.darkened(0.25), 12, Vector3.ZERO, 3.4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			kit.box(Vector3(0.05, 2.9, 0.05), Vector3(sx * 1.0, 2.1, sz * 1.0), Color(0.16, 0.13, 0.10), Vector3(sz * -0.20, 0.0, sx * 0.20))
	kit.box(Vector3(1.45, 0.14, 1.45), Vector3(0.0, 1.02, 0.0), Color(0.30, 0.20, 0.12))
	kit.box(Vector3(1.3, 1.0, 1.3), Vector3(0.0, 0.5, 0.0), Color(0.42, 0.28, 0.16))
	kit.commit(_balloon, 0.6, 0.0, false, "Envelope")
	_balloon_burner = MeshInstance3D.new()
	var burner_mesh := SphereMesh.new()
	burner_mesh.radius = 0.5
	burner_mesh.height = 1.0
	burner_mesh.radial_segments = 10
	burner_mesh.rings = 6
	_balloon_burner.mesh = burner_mesh
	_balloon_burner.material_override = MeshKit.glow_material(Color(1.0, 0.62, 0.25), 2.5)
	_balloon_burner.position = Vector3(0.0, 1.6, 0.0)
	_balloon_burner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_balloon.add_child(_balloon_burner)
	_update_balloon(0.0)


## Drift the balloon around its slow circle over the bay, bobbing gently;
## the burner flame pulses as the pilot blasts it now and then.
func _update_balloon(delta: float) -> void:
	if _balloon == null:
		return
	_balloon_t += delta
	_balloon_angle += delta * 0.018
	var r: float = 620.0
	_balloon.position = Vector3(
		_balloon_center.x + cos(_balloon_angle) * r,
		96.0 + sin(_balloon_t * 0.11) * 8.0,
		_balloon_center.z + sin(_balloon_angle) * r)
	_balloon.rotation.y = _balloon_angle
	if _balloon_burner != null:
		var pulse: float = 0.85 + 0.3 * sin(_balloon_t * 7.0) * sin(_balloon_t * 3.1)
		_balloon_burner.scale = Vector3.ONE * pulse


## Wind turbines on the open ground west of Bay Street: three white towers
## whose rotors spin with the weather. Towers are merged kits; each hub is
## its own node so the blades can turn.
func _build_turbines() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var offsets: Array[Vector2] = [Vector2(-650.0, -350.0), Vector2(-820.0, 120.0), Vector2(-560.0, 430.0), Vector2(-980.0, -140.0), Vector2(-420.0, -620.0)]
	var blade_mat: StandardMaterial3D = StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.88, 0.89, 0.91)
	blade_mat.roughness = 0.5
	for off: Vector2 in offsets:
		if _turbine_hubs.size() >= 3:
			break
		var p: Vector2 = anchor + off
		if WorldData.is_water(p) or WorldData.is_water(p + Vector2(80.0, 0.0)) or WorldData.is_water(p + Vector2(-80.0, 0.0)) \
				or WorldData.is_water(p + Vector2(0.0, 80.0)) or WorldData.is_water(p + Vector2(0.0, -80.0)):
			continue
		var base: Node3D = Node3D.new()
		base.name = "Turbine"
		base.position = Vector3(p.x, WorldData.driving_surface_height(p), p.y)
		add_child(base)
		var kit: MeshKit = MeshKit.new()
		kit.box(Vector3(4.4, 1.2, 4.4), Vector3(0.0, 0.6, 0.0), Color(0.55, 0.56, 0.58))
		kit.cylinder(1.5, 34.0, Vector3(0.0, 17.0, 0.0), Color(0.85, 0.86, 0.88), 12, Vector3.ZERO, 0.9)
		kit.box(Vector3(3.6, 1.7, 1.9), Vector3(0.0, 34.2, 0.0), Color(0.82, 0.83, 0.85))
		kit.commit(base, 0.5, 0.05, true, "Tower")
		var hub: Node3D = Node3D.new()
		hub.name = "Hub"
		hub.position = Vector3(-2.3, 34.2, 0.0)
		hub.rotation.y = PI * 0.5
		base.add_child(hub)
		for k in range(3):
			var pivot: Node3D = Node3D.new()
			pivot.rotation.z = TAU * float(k) / 3.0
			hub.add_child(pivot)
			var blade: MeshInstance3D = MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.55, 9.5, 0.14)
			blade.mesh = bm
			blade.material_override = blade_mat
			blade.position = Vector3(0.0, 5.2, 0.0)
			pivot.add_child(blade)
		_turbine_hubs.append(hub)


## Spin the turbine rotors; wind picks up with the rain.
func _update_turbines(delta: float) -> void:
	if _turbine_hubs.is_empty():
		return
	var wind: float = 1.1 + 0.5 * sin(Time.get_ticks_msec() * 0.0003)
	if sky_controller != null:
		wind += sky_controller.rain_amount * 1.2
	var step: float = wind * delta
	_turbine_angle += step
	for hub: Node3D in _turbine_hubs:
		hub.rotate_z(step)


## Lighthouse on the shoreline west of Bay Street: banded tower and a
## rotating double beam that brightens after dark.
func _build_lighthouse() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var shore: Vector2 = anchor
	var found: bool = false
	for dir_v: Vector2 in [Vector2(-1.0, 0.35), Vector2(-0.55, -0.85), Vector2(0.15, -1.0), Vector2(-1.0, -0.6)]:
		var d: Vector2 = dir_v.normalized()
		var prev: Vector2 = anchor
		for i in range(46):
			var p: Vector2 = anchor + d * float(i) * 20.0
			if WorldData.is_water(p):
				shore = prev
				found = true
				break
			prev = p
		if found:
			break
	if not found:
		return
	var base: Node3D = Node3D.new()
	base.name = "Lighthouse"
	base.position = Vector3(shore.x, WorldData.driving_surface_height(shore), shore.y)
	_lighthouse_pos = shore
	add_child(base)
	var kit: MeshKit = MeshKit.new()
	var white: Color = Color(0.92, 0.92, 0.90)
	var red: Color = Color(0.72, 0.16, 0.12)
	var y: float = 0.0
	for band in range(5):
		var r_bot: float = lerpf(2.3, 1.55, float(band) / 5.0)
		var r_top: float = lerpf(2.3, 1.55, float(band + 1) / 5.0)
		kit.cylinder(r_bot, 3.0, Vector3(0.0, y + 1.5, 0.0), white if band % 2 == 0 else red, 14, Vector3.ZERO, r_top)
		y += 3.0
	kit.cylinder(2.0, 0.5, Vector3(0.0, y + 0.25, 0.0), Color(0.25, 0.25, 0.27), 14)
	kit.cylinder(1.05, 1.9, Vector3(0.0, y + 1.45, 0.0), Color(0.10, 0.14, 0.18), 10)
	kit.cylinder(1.35, 1.1, Vector3(0.0, y + 2.6, 0.0), Color(0.16, 0.16, 0.18), 10, Vector3.ZERO, 0.08)
	kit.box(Vector3(1.1, 2.2, 0.3), Vector3(0.0, 1.1, -2.28), Color(0.12, 0.12, 0.13))
	kit.commit(base, 0.6, 0.0, true, "Tower")
	_lighthouse_beam = Node3D.new()
	_lighthouse_beam.name = "Beam"
	_lighthouse_beam.position = Vector3(0.0, y + 1.45, 0.0)
	base.add_child(_lighthouse_beam)
	_lighthouse_mat = StandardMaterial3D.new()
	_lighthouse_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lighthouse_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lighthouse_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lighthouse_mat.albedo_color = Color(1.0, 0.9, 0.7, 0.03)
	_lighthouse_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lighthouse_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for sgn: float in [-1.0, 1.0]:
		var cone: MeshInstance3D = MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12
		cm.bottom_radius = 3.4
		cm.height = 60.0
		cm.radial_segments = 12
		cone.mesh = cm
		cone.material_override = _lighthouse_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position = Vector3(sgn * 30.0, 0.0, 0.0)
		cone.rotation.z = PI * 0.5 * sgn
		_lighthouse_beam.add_child(cone)
	_lamp_glow_mat = StandardMaterial3D.new()
	_lamp_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lamp_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_lamp_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_lamp_glow_mat.albedo_color = Color(1.0, 0.88, 0.66, 0.05)
	_lamp_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_lamp_glow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_lamp_glow = MeshInstance3D.new()
	var gm := SphereMesh.new()
	gm.radius = 1.6
	gm.height = 3.2
	gm.radial_segments = 12
	gm.rings = 8
	_lamp_glow.mesh = gm
	_lamp_glow.material_override = _lamp_glow_mat
	_lamp_glow.position = Vector3(0.0, y + 1.45, 0.0)
	_lamp_glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base.add_child(_lamp_glow)


## Sweep the beam around; it brightens as night falls.
func _update_lighthouse(delta: float) -> void:
	if _lighthouse_beam == null:
		return
	_lighthouse_beam.rotation.y += delta * 0.35
	if _lighthouse_mat != null and sky_controller != null:
		var a: float = lerpf(0.015, 0.13, clampf(sky_controller.night_factor, 0.0, 1.0))
		var c: Color = _lighthouse_mat.albedo_color
		_lighthouse_mat.albedo_color = Color(c.r, c.g, c.b, a)
	_lh_t += delta
	if _lamp_glow != null and _lamp_glow_mat != null and sky_controller != null:
		var nf: float = clampf(sky_controller.night_factor, 0.0, 1.0)
		_lamp_glow_mat.albedo_color.a = lerpf(0.05, 0.42, nf)
		var gs: float = 1.0 + sin(_lh_t * 2.2) * 0.13
		_lamp_glow.scale = Vector3(gs, gs, gs)


## Steam vents in the back streets: a dark grate with a slow billboard
## puff breathing out of it. Three street-corner vents near Bay Street,
## animated by _update_steam.
func _build_steam_vents() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var offsets: Array[Vector2] = [Vector2(140.0, -90.0), Vector2(-260.0, 180.0), Vector2(420.0, 260.0), Vector2(-80.0, -420.0)]
	for off: Vector2 in offsets:
		if _steam_vents.size() >= 3:
			break
		var p: Vector2 = anchor + off
		if WorldData.is_water(p):
			continue
		var root: Node3D = Node3D.new()
		root.name = "SteamVent"
		root.position = Vector3(p.x, WorldData.driving_surface_height(p), p.y)
		add_child(root)
		var grate: MeshInstance3D = MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(1.3, 0.14, 1.3)
		grate.mesh = gm
		var gmat: StandardMaterial3D = StandardMaterial3D.new()
		gmat.albedo_color = Color(0.13, 0.13, 0.14)
		gmat.roughness = 0.7
		gmat.metallic = 0.4
		grate.material_override = gmat
		grate.position = Vector3(0.0, 0.07, 0.0)
		root.add_child(grate)
		var puff: MeshInstance3D = MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(1.0, 1.0)
		puff.mesh = qm
		var pmat: StandardMaterial3D = StandardMaterial3D.new()
		pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pmat.billboard_keep_scale = true
		pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		pmat.albedo_texture = CarMesh.soft_puff_texture()
		pmat.albedo_color = Color(0.86, 0.88, 0.91, 0.0)
		puff.material_override = pmat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		puff.position = Vector3(0.0, 0.4, 0.0)
		root.add_child(puff)
		_steam_vents.append({"root": root, "puff": puff, "mat": pmat, "t": randf() * 4.0})


## Breathe each vent's puff: rises, grows and fades on a slow cycle.
func _update_steam(delta: float) -> void:
	for vent_v: Variant in _steam_vents:
		var vent: Dictionary = vent_v as Dictionary
		var t: float = float(vent["t"]) + delta
		vent["t"] = t
		var puff: MeshInstance3D = vent["puff"] as MeshInstance3D
		var mat: StandardMaterial3D = vent["mat"] as StandardMaterial3D
		if puff == null or mat == null:
			continue
		var cyc: float = fmod(t * float(vent.get("rate", 0.22)), 1.0)
		var sc: float = lerpf(0.9, float(vent.get("max_scale", 3.2)), cyc)
		puff.scale = Vector3(sc, sc, sc)
		puff.position.y = float(vent.get("base_y", 0.4)) + cyc * float(vent.get("rise", 2.4))
		var c: Color = mat.albedo_color
		mat.albedo_color = Color(c.r, c.g, c.b, sin(cyc * PI) * float(vent.get("alpha", 0.30)))


## A flock of pigeons pecking around a plaza corner. They scatter into a
## fluttering orbit when the player or the car blunders through, then
## drift back to their spots.
func _build_pigeons() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var found: bool = false
	var spot: Vector2 = anchor
	for off: Vector2 in [Vector2(180.0, 120.0), Vector2(-320.0, -140.0), Vector2(90.0, -260.0), Vector2(-180.0, 320.0), Vector2(300.0, -60.0)]:
		var cand: Vector2 = anchor + off
		if WorldData.is_water(cand) or WorldData.is_water(cand + Vector2(8.0, 0.0)) or WorldData.is_water(cand + Vector2(-8.0, 8.0)):
			continue
		spot = cand
		found = true
		break
	if not found:
		return
	_pigeon_home = Vector3(spot.x, WorldData.driving_surface_height(spot), spot.y)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(0.11, Vector3(0.0, 0.11, 0.0), Color(0.52, 0.54, 0.58), 8, 5)
	kit.sphere(0.065, Vector3(0.0, 0.21, -0.10), Color(0.30, 0.34, 0.42), 8, 4)
	kit.box(Vector3(0.032, 0.022, 0.055), Vector3(0.0, 0.20, -0.175), Color(0.85, 0.55, 0.15))
	kit.box(Vector3(0.11, 0.02, 0.15), Vector3(0.0, 0.13, 0.17), Color(0.36, 0.38, 0.44), Vector3(-0.4, 0.0, 0.0))
	var mesh: ArrayMesh = kit.build_mesh()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 90210
	var flock: Node3D = Node3D.new()
	flock.name = "Pigeons"
	flock.position = _pigeon_home
	add_child(flock)
	for i in range(9):
		var bird: Node3D = Node3D.new()
		bird.name = "Pigeon%d" % i
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(0.4, 2.3)
		bird.position = Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		bird.rotation.y = rng.randf_range(0.0, TAU)
		bird.scale = Vector3(1.25, 1.0, 1.5) * rng.randf_range(0.9, 1.12)
		flock.add_child(bird)
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = mesh
		inst.material_override = MeshKit.vertex_material(0.8, 0.0)
		bird.add_child(inst)
		_pigeons.append({
			"node": bird, "home": bird.position, "yaw0": bird.rotation.y,
			"phase": rng.randf_range(0.0, TAU), "mode": 0, "mode_t": 0.0,
			"orbit": Vector3.ZERO,
		})


## Send every pecking pigeon fluttering into its orbit.
func _scatter_pigeons() -> void:
	for bird_v: Variant in _pigeons:
		var bird: Dictionary = bird_v as Dictionary
		if int(bird["mode"]) != 0:
			continue
		bird["mode"] = 1
		bird["mode_t"] = 0.0
		var ang: float = randf_range(0.0, TAU)
		var rad: float = randf_range(3.5, 6.0)
		bird["orbit"] = Vector3(cos(ang) * rad, randf_range(3.0, 5.0), sin(ang) * rad)


## Pigeon behaviour: peck and shuffle on the ground, flutter when startled
## by the player or the car passing through the flock, then settle back.
func _update_pigeons(delta: float) -> void:
	if _pigeons.is_empty():
		return
	_pigeon_t += delta
	if player != null:
		var near_flock: bool = player.global_position.distance_squared_to(_pigeon_home) < 16.0
		if not near_flock and in_vehicle and car != null and is_instance_valid(car):
			near_flock = car.global_position.distance_squared_to(_pigeon_home) < 20.0
		if near_flock:
			_scatter_pigeons()
	for bird_v: Variant in _pigeons:
		var bird: Dictionary = bird_v as Dictionary
		var node: Node3D = bird["node"] as Node3D
		if node == null:
			continue
		var mode: int = int(bird["mode"])
		var mt: float = float(bird["mode_t"]) + delta
		bird["mode_t"] = mt
		var home: Vector3 = bird["home"]
		var phase: float = float(bird["phase"])
		if mode == 0:
			node.rotation.x = 0.5 * pow(maxf(sin(_pigeon_t * 2.3 + phase), 0.0), 2.0)
			node.rotation.y = float(bird["yaw0"]) + sin(_pigeon_t * 0.4 + phase) * 0.5
			node.rotation.z = 0.0
		elif mode == 1:
			var target: Vector3 = bird["orbit"]
			node.position = node.position.lerp(target, clampf(2.2 * delta, 0.0, 1.0))
			node.position.y += sin(_pigeon_t * 26.0 + phase) * 0.008
			node.rotation.x = lerpf(node.rotation.x, -0.25, clampf(6.0 * delta, 0.0, 1.0))
			node.rotation.z = sin(_pigeon_t * 22.0 + phase) * 0.18
			if mt > 2.4:
				bird["mode"] = 2
				bird["mode_t"] = 0.0
		else:
			node.position = node.position.lerp(home, clampf(1.8 * delta, 0.0, 1.0))
			node.rotation.x = lerpf(node.rotation.x, 0.0, clampf(6.0 * delta, 0.0, 1.0))
			node.rotation.z = lerpf(node.rotation.z, 0.0, clampf(6.0 * delta, 0.0, 1.0))
			if mt > 1.4 or node.position.distance_squared_to(home) < 0.004:
				bird["mode"] = 0
				bird["mode_t"] = 0.0
				node.position = home
				node.rotation.z = 0.0


## Street busker by the pigeons: guitar out, strumming arm going, a quiet
## pentatonic riff drifting over the plaza when Liam is close enough to hear.
func _build_busker() -> void:
	if _pigeons.is_empty():
		return
	_busker = PedMesh.new()
	_busker.setup(Color(0.55, 0.30, 0.18), Color(0.25, 0.22, 0.30), Color(0.72, 0.52, 0.38), Color(0.15, 0.10, 0.08), false, 4, 42)
	_busker.set_busking(true)
	var bp: Vector2 = Vector2(_pigeon_home.x + 3.4, _pigeon_home.z + 1.6)
	_busker.position = Vector3(bp.x, WorldData.driving_surface_height(bp), bp.y)
	_busker.rotation.y = -0.7
	add_child(_busker)


## Strum animation plus notes when the player is within earshot (or forced
## by the self-test). Volume falls off with distance.
func _update_busker(delta: float, force_audible: bool = false) -> void:
	if _busker == null:
		return
	_busker.animate(delta, 0.0, false, 0.0, false, false)
	_busker_note_timer -= delta
	if _busker_note_timer > 0.0:
		return
	_busker_note_timer = 0.32
	var dist: float = 999.0
	if player != null:
		dist = player.global_position.distance_to(_busker.global_position)
	if not force_audible and dist > 22.0:
		return
	var melody: Array[int] = [0, 4, 7, 4, 9, 7, 4, 2, 0, 4, 7, 11, 9, 7, 4, 2]
	var semi: int = melody[_busker_note_idx % melody.size()]
	_busker_note_idx += 1
	var vol: float = -9.0 if force_audible else lerpf(-26.0, -9.0, clampf(1.0 - dist / 22.0, 0.0, 1.0))
	Sfx.play(self, "pluck", vol, pow(2.0, float(semi) / 12.0))
	_busker_notes_played += 1


## Beach life on the sand west of Bay Street: striped towels under bright
## umbrellas along the waterline, a couple of them with a sunbather lying
## out. Static sets built once at load.
func _build_beach_props() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	# Ring search for dry land with water just beyond it: a spot on the
	# shoreline wherever the bay happens to lie from Bay Street.
	var shore_land: Vector2 = Vector2.ZERO
	var to_water: Vector2 = Vector2(-0.85, -0.35).normalized()
	var found: bool = false
	for ring in range(10):
		var radius: float = 250.0 + float(ring) * 200.0
		for ai in range(24):
			var ang: float = TAU * float(ai) / 24.0
			var d: Vector2 = Vector2(cos(ang), sin(ang))
			var cand: Vector2 = anchor + d * radius
			if WorldData.is_water(cand):
				continue
			if WorldData.is_water(cand + d * 26.0) and not WorldData.is_water(cand - d * 10.0):
				shore_land = cand
				to_water = d
				found = true
				break
		if found:
			break
	if not found:
		return
	_beach_land = shore_land
	_beach_dir = to_water
	var base_pt: Vector2 = shore_land - to_water * 4.0
	var along: Vector2 = Vector2(-to_water.y, to_water.x)
	var umb_cols: Array[Color] = [Color(0.90, 0.30, 0.25), Color(0.95, 0.75, 0.20), Color(0.20, 0.60, 0.85), Color(0.30, 0.80, 0.50)]
	var towel_cols: Array[Color] = [Color(0.85, 0.45, 0.30), Color(0.30, 0.55, 0.80), Color(0.90, 0.85, 0.70)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4711
	var root: Node3D = Node3D.new()
	root.name = "Beach"
	add_child(root)
	for k in range(5):
		_beach_tried += 1
		var lat: float = float(k - 2) * 13.0 + rng.randf_range(-2.0, 2.0)
		var wp: Vector2 = base_pt + along * lat
		if WorldData.is_water(wp):
			wp = wp - to_water * 8.0
		if WorldData.is_water(wp):
			continue
		var gy: float = WorldData.driving_surface_height(wp)
		var yaw: float = rng.randf_range(0.0, TAU)
		var kit: MeshKit = MeshKit.new()
		var umb_col: Color = umb_cols[k % umb_cols.size()]
		var towel_col: Color = towel_cols[k % towel_cols.size()]
		kit.cylinder(0.035, 2.1, Vector3(0.0, 1.05, 0.0), Color(0.75, 0.75, 0.78), 6)
		kit.cylinder(1.15, 0.55, Vector3(0.0, 2.1, 0.0), umb_col, 8, Vector3.ZERO, 0.06)
		kit.box(Vector3(1.8, 0.05, 0.85), Vector3(0.3, 0.03, 0.0), towel_col, Vector3(0.0, 0.12, 0.0))
		kit.box(Vector3(1.8, 0.055, 0.22), Vector3(0.3, 0.032, 0.0), towel_col.lightened(0.35), Vector3(0.0, 0.12, 0.0))
		var inst: MeshInstance3D = kit.commit(root, 0.8, 0.0, true, "BeachSet%d" % k)
		inst.position = Vector3(wp.x, gy, wp.y)
		inst.rotation.y = yaw
		_beach_sets += 1
		if k % 2 == 0:
			# a sunbather lying out on the towel
			var sun: PedMesh = PedMesh.new()
			sun.setup(Color(0.85, 0.55, 0.40), Color(0.30, 0.45, 0.65), Color(0.72, 0.52, 0.38), Color(0.20, 0.14, 0.10), false, 0, 100 + k)
			sun.knock_down()
			sun.animate(10.0, 0.0, false, 0.0, true, false)
			var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
			var sp: Vector2 = wp + Vector2(fwd.x, fwd.z) * 0.3
			sun.position = Vector3(sp.x, WorldData.driving_surface_height(sp) + 0.06, sp.y)
			sun.rotation.y = yaw + PI
			root.add_child(sun)


## The plaza cat: a ginger cat sitting on the low wall by the pigeons,
## tail flicking, watching Liam when he comes close.
func _build_cat() -> void:
	if _pigeons.is_empty():
		return
	var spot: Vector2 = Vector2(_pigeon_home.x + 2.4, _pigeon_home.z - 2.0)
	var gy: float = WorldData.driving_surface_height(spot)
	var root: Node3D = Node3D.new()
	root.name = "PlazaCat"
	root.position = Vector3(spot.x, gy, spot.y)
	root.rotation.y = 0.8
	add_child(root)
	var wall_kit: MeshKit = MeshKit.new()
	wall_kit.box(Vector3(1.7, 0.45, 0.42), Vector3(0.0, 0.225, 0.0), Color(0.62, 0.58, 0.52))
	wall_kit.box(Vector3(1.8, 0.07, 0.52), Vector3(0.0, 0.48, 0.0), Color(0.70, 0.66, 0.60))
	wall_kit.commit(root, 0.9, 0.0, true, "Wall")
	_cat = Node3D.new()
	_cat.name = "Cat"
	_cat.position = Vector3(0.15, 0.52, 0.0)
	_cat.scale = Vector3.ONE * 1.15
	root.add_child(_cat)
	var ginger: Color = Color(0.80, 0.52, 0.25)
	var cream: Color = Color(0.92, 0.82, 0.66)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(0.16, Vector3(0.0, 0.16, 0.04), ginger, 10, 7)
	kit.sphere(0.125, Vector3(0.0, 0.31, -0.03), ginger, 10, 7)
	kit.sphere(0.11, Vector3(0.0, 0.52, -0.05), ginger, 10, 7)
	kit.sphere(0.072, Vector3(0.0, 0.48, -0.13), cream, 8, 5)
	kit.cylinder(0.045, 0.10, Vector3(-0.065, 0.64, -0.05), ginger, 4, Vector3(0.0, 0.0, 0.25), 0.006)
	kit.cylinder(0.045, 0.10, Vector3(0.065, 0.64, -0.05), ginger, 4, Vector3(0.0, 0.0, -0.25), 0.006)
	kit.box(Vector3(0.045, 0.26, 0.05), Vector3(-0.055, 0.13, -0.11), ginger)
	kit.box(Vector3(0.045, 0.26, 0.05), Vector3(0.055, 0.13, -0.11), ginger)
	kit.box(Vector3(0.05, 0.03, 0.09), Vector3(-0.055, 0.015, -0.14), cream)
	kit.box(Vector3(0.05, 0.03, 0.09), Vector3(0.055, 0.015, -0.14), cream)
	kit.commit(_cat, 0.85, 0.0, true, "Body")
	_cat_tail = Node3D.new()
	_cat_tail.name = "Tail"
	_cat_tail.position = Vector3(0.0, 0.12, 0.17)
	_cat.add_child(_cat_tail)
	var tail_kit: MeshKit = MeshKit.new()
	tail_kit.cylinder(0.028, 0.44, Vector3(0.0, 0.14, 0.07), ginger.darkened(0.15), 6, Vector3(0.65, 0.0, 0.0), 0.02)
	tail_kit.commit(_cat_tail, 0.85, 0.0, false, "TailMesh")


## Tail flicks and, when Liam wanders close, the cat turns to watch him.
func _update_cat(delta: float) -> void:
	if _cat_tail == null:
		return
	_cat_t += delta
	_cat_tail.rotation.y = sin(_cat_t * 1.9) * 0.55
	if _cat == null or player == null:
		return
	var to_player: Vector3 = player.global_position - _cat.global_position
	if to_player.length_squared() < 49.0:
		var wanted: float = atan2(-to_player.x, -to_player.z)
		_cat.rotation.y = lerp_angle(_cat.rotation.y, wanted, clampf(3.0 * delta, 0.0, 1.0))


## Church bell: strikes roll out at noon and six in the evening (and when
## the self-test rings them), a couple of seconds apart.
func _ring_bell(strikes: int) -> void:
	_bell_strikes_left = maxi(_bell_strikes_left, strikes)
	_bell_timer = 0.0


func _update_bells(delta: float) -> void:
	if sky_controller != null:
		var h: int = int(sky_controller.time_of_day)
		if h != _bell_last_hour:
			_bell_last_hour = h
			if h == 12:
				_ring_bell(3)
			elif h == 18:
				_ring_bell(4)
	if _bell_strikes_left <= 0:
		return
	_bell_timer -= delta
	if _bell_timer <= 0.0:
		_bell_timer = 1.7
		_bell_strikes_left -= 1
		Sfx.play(self, "church_bell", -22.0, randf_range(0.98, 1.02))
		_bells_played += 1


## Hotdog cart in the plaza by the pigeons: stainless cart, striped
## canopy, little wheels, a vendor behind it and steam curling off the
## grill (one of the shared steam puffs, tuned small and quick).
func _build_hotdog_cart() -> void:
	if _pigeons.is_empty():
		return
	var spot: Vector2 = Vector2(_pigeon_home.x - 3.6, _pigeon_home.z + 2.6)
	var gy: float = WorldData.driving_surface_height(spot)
	_hotdog_cart = Node3D.new()
	_hotdog_cart.name = "HotdogCart"
	_hotdog_cart.position = Vector3(spot.x, gy, spot.y)
	_hotdog_cart.rotation.y = 0.9
	add_child(_hotdog_cart)
	var kit: MeshKit = MeshKit.new()
	var steel: Color = Color(0.72, 0.74, 0.77)
	var red: Color = Color(0.75, 0.16, 0.12)
	kit.box(Vector3(1.9, 0.95, 0.95), Vector3(0.0, 0.62, 0.0), steel)
	kit.box(Vector3(1.7, 0.30, 0.06), Vector3(0.0, 0.78, -0.50), Color(0.95, 0.75, 0.20))
	kit.box(Vector3(2.05, 0.08, 1.05), Vector3(0.0, 1.12, 0.0), steel.lightened(0.15))
	kit.box(Vector3(0.85, 0.10, 0.55), Vector3(-0.35, 1.20, 0.0), Color(0.16, 0.16, 0.17))
	for sx: float in [-0.92, 0.92]:
		for sz: float in [-0.52, 0.52]:
			kit.cylinder(0.028, 1.15, Vector3(sx, 1.70, sz), steel.darkened(0.25), 6)
	kit.box(Vector3(2.2, 0.07, 1.35), Vector3(0.0, 2.30, 0.0), red, Vector3(0.06, 0.0, 0.0))
	kit.box(Vector3(2.2, 0.05, 0.30), Vector3(0.0, 2.26, -0.52), Color(0.94, 0.92, 0.88), Vector3(0.06, 0.0, 0.0))
	for sx: float in [-0.70, 0.70]:
		kit.cylinder(0.27, 0.10, Vector3(sx, 0.27, 0.42), Color(0.10, 0.10, 0.11), 12, Vector3(PI * 0.5, 0.0, 0.0))
	kit.commit(_hotdog_cart, 0.45, 0.35, true, "Cart")
	# Vendor standing behind the cart, facing the plaza.
	_cart_vendor = PedMesh.new()
	_cart_vendor.setup(Color(0.92, 0.90, 0.86), Color(0.30, 0.28, 0.26), Color(0.72, 0.52, 0.38), Color(0.12, 0.10, 0.09), false, 2, 99)
	_cart_vendor.position = Vector3(spot.x + 0.95, gy, spot.y + 0.75)
	_cart_vendor.rotation.y = 0.9 + PI
	add_child(_cart_vendor)
	_cart_vendor.animate(0.1, 0.0, false, 0.0, false, false)
	# Grill steam: a small fast puff riding the shared vent animation.
	var puff: MeshInstance3D = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.0, 1.0)
	puff.mesh = qm
	var pmat: StandardMaterial3D = StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pmat.billboard_keep_scale = true
	pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pmat.albedo_texture = CarMesh.soft_puff_texture()
	pmat.albedo_color = Color(0.92, 0.93, 0.95, 0.0)
	puff.material_override = pmat
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.position = Vector3(-0.35, 1.25, 0.0)
	_hotdog_cart.add_child(puff)
	_steam_vents.append({"root": _hotdog_cart, "puff": puff, "mat": pmat, "t": 0.0,
		"rate": 0.55, "max_scale": 1.15, "base_y": 1.25, "rise": 0.85, "alpha": 0.40})


## The bay ferry: a white-and-teal passenger boat running a slow route
## along the shore off Bay Street, wake trailing, foghorn at each turn.
func _build_ferry() -> void:
	var anchor: Vector2 = RESPRAY_ANCHOR
	var water_pt: Vector2 = anchor
	var found: bool = false
	for ring in range(12):
		var radius: float = 400.0 + float(ring) * 150.0
		for ai in range(24):
			var ang: float = TAU * float(ai) / 24.0
			var cand: Vector2 = anchor + Vector2(cos(ang), sin(ang)) * radius
			if WorldData.is_water(cand):
				water_pt = cand
				found = true
				break
		if found:
			break
	if not found:
		return
	var out_dir: Vector2 = (water_pt - anchor).normalized()
	var a2: Vector2 = water_pt + out_dir * 120.0
	var along: Vector2 = Vector2(-out_dir.y, out_dir.x)
	var b2: Vector2 = a2 + along * 1100.0
	var guard: int = 0
	while not WorldData.is_water(b2) and guard < 6:
		b2 = a2 + (b2 - a2) * 0.7
		guard += 1
	if not WorldData.is_water(b2):
		return
	_ferry_a = Vector3(a2.x, 0.12, a2.y)
	_ferry_b = Vector3(b2.x, 0.12, b2.y)
	_ferry = Node3D.new()
	_ferry.name = "Ferry"
	add_child(_ferry)
	var kit: MeshKit = MeshKit.new()
	var white: Color = Color(0.92, 0.93, 0.95)
	var teal: Color = Color(0.10, 0.45, 0.52)
	var navy: Color = Color(0.10, 0.22, 0.42)
	kit.box(Vector3(4.4, 1.1, 15.5), Vector3(0.0, 0.15, 0.0), navy)
	kit.box(Vector3(5.2, 2.0, 17.0), Vector3(0.0, 0.95, 0.0), white)
	kit.box(Vector3(5.3, 0.5, 17.05), Vector3(0.0, 1.55, 0.0), teal)
	kit.box(Vector3(4.4, 2.3, 10.0), Vector3(0.0, 3.05, -0.5), white)
	kit.box(Vector3(4.5, 0.9, 10.05), Vector3(0.0, 3.50, -0.5), Color(0.08, 0.12, 0.16))
	kit.box(Vector3(4.7, 0.25, 10.6), Vector3(0.0, 4.30, -0.5), Color(0.80, 0.81, 0.83))
	kit.cylinder(0.5, 2.2, Vector3(0.0, 5.3, 3.6), Color(0.75, 0.18, 0.12), 10)
	kit.cylinder(0.53, 0.5, Vector3(0.0, 6.55, 3.6), Color(0.12, 0.12, 0.13), 10)
	kit.cylinder(0.09, 3.0, Vector3(0.0, 4.6, -6.6), Color(0.35, 0.36, 0.38), 8)
	kit.commit(_ferry, 0.5, 0.1, true, "Hull")
	var light_specs: Array = [[Color(1.0, 0.97, 0.90), Vector3(0.0, 5.1, -1.6)], [Color(1.0, 0.22, 0.18), Vector3(-1.85, 2.7, -3.4)], [Color(0.25, 1.0, 0.45), Vector3(1.85, 2.7, -3.4)]]
	for lspec_v: Variant in light_specs:
		var lspec: Array = lspec_v as Array
		var lmat: StandardMaterial3D = MeshKit.glow_material(lspec[0] as Color, 0.4)
		_ferry_light_mats.append(lmat)
		var lamp := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.17
		lm.height = 0.34
		lm.radial_segments = 8
		lm.rings = 5
		lamp.mesh = lm
		lamp.material_override = lmat
		lamp.position = lspec[1] as Vector3
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ferry.add_child(lamp)
	var wake_mat: StandardMaterial3D = StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	wake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	wake_mat.albedo_color = Color(0.90, 0.95, 0.98, 0.16)
	var wake: MeshInstance3D = MeshInstance3D.new()
	var wq := QuadMesh.new()
	wq.size = Vector2(5.5, 20.0)
	wake.mesh = wq
	wake.material_override = wake_mat
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	wake.position = Vector3(0.0, 0.05, 17.0)
	wake.rotation.x = -PI * 0.5
	_ferry.add_child(wake)
	var bow: MeshInstance3D = MeshInstance3D.new()
	var bq := QuadMesh.new()
	bq.size = Vector2(4.5, 5.0)
	bow.mesh = bq
	bow.material_override = wake_mat
	bow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bow.position = Vector3(0.0, 0.04, -9.8)
	bow.rotation.x = -PI * 0.5
	_ferry.add_child(bow)
	_ferry.position = _ferry_a
	var dirv: Vector3 = (_ferry_b - _ferry_a).normalized()
	_ferry.rotation.y = atan2(-dirv.x, -dirv.z)


## Sail the route: out along B, back along A, a foghorn at each turn,
## bobbing and rolling gently the whole way.
func _update_ferry(delta: float) -> void:
	if _ferry == null:
		return
	_ferry_t += delta
	var period: float = 360.0
	var ph: float = fmod(_ferry_t, period) / period
	var u: float = ph * 2.0
	var leg: int = 0
	if u > 1.0:
		leg = 1
		u = 2.0 - u
	var pos: Vector3 = _ferry_a.lerp(_ferry_b, u)
	pos.y = 0.12 + sin(_ferry_t * 0.9) * 0.10
	_ferry.position = pos
	var dirv: Vector3 = (_ferry_b - _ferry_a).normalized()
	if leg == 1:
		dirv = -dirv
	var target_yaw: float = atan2(-dirv.x, -dirv.z)
	_ferry.rotation.y = lerp_angle(_ferry.rotation.y, target_yaw, clampf(1.5 * delta, 0.0, 1.0))
	_ferry.rotation.z = sin(_ferry_t * 0.7) * 0.015
	if leg != _ferry_leg:
		_ferry_leg = leg
		Sfx.play(self, "foghorn", -14.0, 0.8)


	if sky_controller != null:
		var fnf: float = clampf(sky_controller.night_factor, 0.0, 1.0)
		for lmat2: StandardMaterial3D in _ferry_light_mats:
			lmat2.emission_energy_multiplier = lerpf(0.25, 2.8, fnf)


## Longest pier polyline + a point/direction partway along it.
func _longest_pier() -> PackedVector2Array:
	var best: PackedVector2Array = PackedVector2Array()
	var best_len: float = -1.0
	for pier: PackedVector2Array in WorldData.piers:
		var len: float = 0.0
		for i in range(1, pier.size()):
			len += pier[i - 1].distance_to(pier[i])
		if len > best_len:
			best_len = len
			best = pier
	return best


func _pier_at(pier: PackedVector2Array, frac: float) -> Array:
	var total: float = 0.0
	for i in range(1, pier.size()):
		total += pier[i - 1].distance_to(pier[i])
	var target: float = total * clampf(frac, 0.0, 1.0)
	var walked: float = 0.0
	for i in range(1, pier.size()):
		var seg: float = pier[i - 1].distance_to(pier[i])
		if seg > 0.001 and walked + seg >= target:
			var d: Vector2 = (pier[i] - pier[i - 1]) / seg
			return [pier[i - 1] + d * (target - walked), d]
		walked += seg
	return [pier[pier.size() - 1], (pier[pier.size() - 1] - pier[pier.size() - 2]).normalized()]


## Perched gulls on posts along the longest pier: white bodies with grey
## wings and orange beaks, turning their heads and bobbing idly.
func _build_perched_gulls() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2:
		return
	var kit: MeshKit = MeshKit.new()
	kit.sphere(0.14, Vector3(0.0, 0.14, 0.02), Color(0.93, 0.93, 0.94), 8, 5)
	kit.sphere(0.085, Vector3(0.0, 0.30, -0.10), Color(0.95, 0.95, 0.96), 8, 5)
	kit.cylinder(0.030, 0.13, Vector3(0.0, 0.29, -0.21), Color(0.92, 0.55, 0.12), 6, Vector3(-1.35, 0.0, 0.0), 0.004)
	kit.box(Vector3(0.12, 0.025, 0.16), Vector3(0.0, 0.16, 0.20), Color(0.62, 0.64, 0.68), Vector3(0.35, 0.0, 0.0))
	kit.box(Vector3(0.03, 0.09, 0.24), Vector3(-0.13, 0.18, 0.03), Color(0.70, 0.72, 0.76), Vector3(0.0, 0.0, 0.3))
	kit.box(Vector3(0.03, 0.09, 0.24), Vector3(0.13, 0.18, 0.03), Color(0.70, 0.72, 0.76), Vector3(0.0, 0.0, -0.3))
	var gull_mesh: ArrayMesh = kit.build_mesh()
	var post_kit: MeshKit = MeshKit.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777
	var specs: Array = [[0.35, -1.3], [0.65, 1.3], [0.90, -1.3]]
	for spec_v: Variant in specs:
		var spec: Array = spec_v as Array
		var pd: Array = _pier_at(pier, float(spec[0]))
		var centre: Vector2 = pd[0] as Vector2
		var dir: Vector2 = pd[1] as Vector2
		var nrm: Vector2 = Vector2(-dir.y, dir.x)
		var pos2: Vector2 = centre + nrm * float(spec[1])
		var gy: float = WorldData.driving_surface_height(pos2)
		post_kit.cylinder(0.09, 0.95, Vector3(pos2.x, gy + 0.47, pos2.y), Color(0.32, 0.24, 0.16), 8)
		var gull: Node3D = Node3D.new()
		gull.name = "PerchedGull"
		gull.position = Vector3(pos2.x, gy + 0.95, pos2.y)
		gull.rotation.y = rng.randf_range(0.0, TAU)
		gull.scale = Vector3(1.0, 0.95, 1.45) * rng.randf_range(0.9, 1.1)
		add_child(gull)
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = gull_mesh
		inst.material_override = MeshKit.vertex_material(0.8, 0.0)
		gull.add_child(inst)
		_perched_gulls.append({"node": gull, "phase": rng.randf_range(0.0, TAU), "yaw0": gull.rotation.y})
	post_kit.commit(self, 0.85, 0.0, true, "GullPosts")


## Idle perched gulls: bobbing bodies and slow looks around.
func _update_perched_gulls(delta: float) -> void:
	if _perched_gulls.is_empty():
		return
	_gull_t += delta
	for gull_v: Variant in _perched_gulls:
		var gull: Dictionary = gull_v as Dictionary
		var node: Node3D = gull["node"] as Node3D
		if node == null:
			continue
		var phase: float = float(gull["phase"])
		node.rotation.x = 0.08 * sin(_gull_t * 1.3 + phase)
		node.rotation.y = float(gull["yaw0"]) + sin(_gull_t * 0.23 + phase) * 0.6


## A fisherman at the end of the longest pier: rod out over the water,
## bobber dancing on the swell. Patient, unbothered, hat optional.
func _build_fisherman() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2:
		return
	var end_pt: Vector2 = pier[pier.size() - 1]
	var prev_pt: Vector2 = pier[pier.size() - 2]
	var outward: Vector2 = (end_pt - prev_pt).normalized()
	var stand2: Vector2 = end_pt - outward * 1.2
	var gy: float = WorldData.driving_surface_height(stand2)
	_fisherman = PedMesh.new()
	_fisherman.setup(Color(0.20, 0.42, 0.45), Color(0.45, 0.38, 0.28), Color(0.70, 0.50, 0.36), Color(0.25, 0.20, 0.15), false, 0, 5150)
	_fisherman.position = Vector3(stand2.x, gy, stand2.y)
	_fisherman.rotation.y = atan2(-outward.x, -outward.y)
	add_child(_fisherman)
	var arm_r: Node3D = _fisherman.get_node_or_null("Rig/ArmRight") as Node3D
	if arm_r != null:
		var rod: MeshInstance3D = MeshInstance3D.new()
		var rm := CylinderMesh.new()
		rm.top_radius = 0.008
		rm.bottom_radius = 0.018
		rm.height = 2.8
		rm.radial_segments = 6
		rod.mesh = rm
		var rod_mat: StandardMaterial3D = StandardMaterial3D.new()
		rod_mat.albedo_color = Color(0.30, 0.20, 0.12)
		rod_mat.roughness = 0.6
		rod.material_override = rod_mat
		rod.position = Vector3(0.0, -1.55, 0.0)
		rod.rotation.x = 1.15
		arm_r.add_child(rod)
	_bobber = MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.09
	bm.height = 0.18
	bm.radial_segments = 10
	bm.rings = 6
	_bobber.mesh = bm
	var bob_mat: StandardMaterial3D = StandardMaterial3D.new()
	bob_mat.albedo_color = Color(0.85, 0.20, 0.15)
	bob_mat.roughness = 0.4
	_bobber.material_override = bob_mat
	var bob2: Vector2 = end_pt + outward * 2.6
	_bobber.position = Vector3(bob2.x, 0.12, bob2.y)
	_bobber.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_bobber)


## Hold the fishing pose and ride the bobber on the swell.
func _update_fisherman(delta: float) -> void:
	if _fisherman == null:
		return
	_fish_t += delta
	_fisherman.animate(delta, 0.0, true, 0.0, false, false)
	if _bobber != null:
		_bobber.position.y = 0.12 + sin(_fish_t * 2.2) * 0.05


## Channel buoys marking the ferry route: red and green cans bobbing on
## the swell, their top lights blinking in turn after dark and by day.
func _build_buoys() -> void:
	if _ferry == null or _ferry_a == Vector3.ZERO:
		return
	var route: Vector3 = _ferry_b - _ferry_a
	var along: Vector3 = route.normalized()
	var side: Vector3 = Vector3(-along.z, 0.0, along.x)
	var specs: Array = [[0.18, -1.0], [0.38, 1.0], [0.58, -1.0], [0.78, 1.0]]
	var idx: int = 0
	for spec_v: Variant in specs:
		var spec: Array = spec_v as Array
		var u: float = float(spec[0])
		var sgn: float = float(spec[1])
		var pos: Vector3 = _ferry_a.lerp(_ferry_b, u) + side * sgn * 20.0
		var body_col: Color = Color(0.78, 0.16, 0.12) if idx % 2 == 0 else Color(0.12, 0.55, 0.28)
		var buoy: Node3D = Node3D.new()
		buoy.name = "Buoy"
		buoy.position = pos
		add_child(buoy)
		var kit: MeshKit = MeshKit.new()
		kit.cylinder(0.62, 1.15, Vector3(0.0, 0.45, 0.0), body_col, 10)
		kit.cylinder(0.30, 0.55, Vector3(0.0, 0.72, 0.0), body_col.darkened(0.2), 8, Vector3.ZERO, 0.52)
		kit.cylinder(0.07, 0.5, Vector3(0.0, 1.15, 0.0), Color(0.20, 0.20, 0.22), 6)
		kit.commit(buoy, 0.6, 0.1, false, "Body")
		var lamp: MeshInstance3D = MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.16
		sm.height = 0.32
		sm.radial_segments = 10
		sm.rings = 6
		lamp.mesh = sm
		var lamp_mat: StandardMaterial3D = MeshKit.glow_material(body_col.lightened(0.35), 2.5)
		lamp.material_override = lamp_mat
		lamp.position = Vector3(0.0, 1.48, 0.0)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		buoy.add_child(lamp)
		_buoys.append({"node": buoy, "mat": lamp_mat, "phase": float(idx) * 1.7, "base_y": pos.y})
		idx += 1


## Buoys ride the swell and blink their lamps in turn.
func _update_buoys(delta: float) -> void:
	if _buoys.is_empty():
		return
	_buoy_t += delta
	for buoy_v: Variant in _buoys:
		var buoy: Dictionary = buoy_v as Dictionary
		var node: Node3D = buoy["node"] as Node3D
		var mat: StandardMaterial3D = buoy["mat"] as StandardMaterial3D
		if node == null:
			continue
		var phase: float = float(buoy["phase"])
		node.position.y = float(buoy["base_y"]) + sin(_buoy_t * 1.1 + phase) * 0.12
		node.rotation.x = sin(_buoy_t * 0.9 + phase) * 0.07
		node.rotation.z = cos(_buoy_t * 0.8 + phase) * 0.07
		if mat != null:
			mat.emission_energy_multiplier = 0.15 + 2.8 * pow(maxf(sin(_buoy_t * 2.2 + phase), 0.0), 4.0)


## A white sailing yacht beating back and forth across the ferry
## route: heel, spray bow-wave and twin jib triangles.
func _build_yacht() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	var centre: Vector3 = _ferry_a.lerp(_ferry_b, 0.45)
	centre.y = 0.15
	_yacht = Node3D.new()
	_yacht.name = "Yacht"
	_yacht.position = centre
	add_child(_yacht)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(1.9, 0.75, 6.2), Vector3(0.0, 0.55, 0.0), Color(0.92, 0.92, 0.90))
	kit.box(Vector3(1.6, 0.30, 2.4), Vector3(0.0, 1.05, 0.5), Color(0.16, 0.34, 0.48))
	kit.cylinder(0.05, 6.4, Vector3(0.0, 4.0, 0.2), Color(0.35, 0.35, 0.37), 8)
	kit.commit(_yacht, 0.5, 0.1, true, "Hull")
	for sgn: float in [1.0, -1.0]:
		var verts: PackedVector3Array = PackedVector3Array()
		verts.append(Vector3(0.0, 1.2, 0.2))
		verts.append(Vector3(0.05, 6.9, 0.2))
		verts.append(Vector3(0.05, 1.3, 0.2 + sgn * 2.2))
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 0)])
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var sail_mat: StandardMaterial3D = StandardMaterial3D.new()
		sail_mat.albedo_color = Color(0.95, 0.94, 0.90)
		sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sail_mat.roughness = 0.7
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.mesh = am
		sail.material_override = sail_mat
		sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_yacht.add_child(sail)


## Beat the yacht across the bay: long legs, banking at each turn.
func _update_yacht(delta: float) -> void:
	if _yacht == null:
		return
	_yacht_t += delta
	var route: Vector3 = _ferry_b - _ferry_a
	var len: float = route.length()
	if len < 10.0:
		return
	var period: float = len * 2.0 / 3.2
	var u: float = fmod(_yacht_t, period) / period
	var tri: float = u * 2.0
	var f: float = tri if tri < 1.0 else 2.0 - tri
	var dir_sign: float = 1.0 if u < 0.5 else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var cross: Vector3 = Vector3(-travel.z, 0.0, travel.x)
	var pos: Vector3 = _ferry_a + route * f + cross * 35.0
	pos.y = 0.15 + sin(_yacht_t * 1.15) * 0.08
	_yacht.position = pos
	_yacht.rotation.y = atan2(-travel.x, -travel.z)
	_yacht.rotation.z = 0.16 * dir_sign + sin(_yacht_t * 0.9) * 0.02
	_yacht.rotation.x = sin(_yacht_t * 1.3) * 0.015


## A kite surfer carving off the shore: board, rider leaning back, bright
## kite arcing overhead on the wind.
func _build_kitesurfer() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_kiter = Node3D.new()
	_kiter.name = "Kitesurfer"
	var start: Vector3 = _ferry_a.lerp(_ferry_b, 0.62) + Vector3(0, 0, 0)
	start.y = 0.15
	_kiter.position = start
	add_child(_kiter)
	var rider: PedMesh = PedMesh.new()
	rider.setup(Color(0.85, 0.35, 0.12), Color(0.15, 0.15, 0.18), Color(0.72, 0.52, 0.38), Color(0.12, 0.10, 0.08), false, 2, 5151)
	rider.scale = Vector3(0.85, 0.85, 0.85)
	_kiter.add_child(rider)
	var board: MeshInstance3D = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.45, 0.05, 1.35)
	board.mesh = bm
	var board_mat: StandardMaterial3D = StandardMaterial3D.new()
	board_mat.albedo_color = Color(0.12, 0.30, 0.55)
	board_mat.roughness = 0.4
	board.material_override = board_mat
	board.position = Vector3(0.0, 0.06, 0.0)
	_kiter.add_child(board)
	_kiter_kite = Node3D.new()
	_kiter_kite.name = "Kite"
	_kiter_kite.position = Vector3(1.5, 9.0, 4.0)
	add_child(_kiter_kite)
	var kkit: MeshKit = MeshKit.new()
	kkit.box(Vector3(3.4, 0.04, 1.05), Vector3.ZERO, Color(0.90, 0.55, 0.12), Vector3(0.55, 0.2, 0.0))
	kkit.commit(_kiter_kite, 0.6, 0.0, false, "KiteMesh")
	var spray_kit: MeshKit = MeshKit.new()
	spray_kit.box(Vector3(0.5, 0.12, 2.2), Vector3(0.0, 0.16, 1.0), Color(0.92, 0.95, 0.97, 0.8), Vector3(0.18, 0.0, 0.0))
	spray_kit.commit(_kiter, 0.5, 0.0, false, "Spray")


## Carve the kite surfer along the shore beside the ferry route.
func _update_kitesurfer(delta: float) -> void:
	if _kiter == null:
		return
	_kiter_t += delta
	var route: Vector3 = _ferry_b - _ferry_a
	var len: float = route.length()
	if len < 10.0:
		return
	var period: float = len * 2.0 / 7.5
	var u: float = fmod(_kiter_t, period) / period
	var tri: float = u * 2.0
	var f: float = tri if tri < 1.0 else 2.0 - tri
	var dir_sign: float = 1.0 if u < 0.5 else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var cross: Vector3 = Vector3(-travel.z, 0.0, travel.x)
	var pos: Vector3 = _ferry_a + route * f + cross * (-55.0)
	pos.y = 0.15 + sin(_kiter_t * 2.6) * 0.05
	_kiter.position = pos
	_kiter.rotation.y = atan2(-travel.x, -travel.z)
	_kiter.rotation.z = 0.35 * dir_sign
	if _kiter_kite != null:
		_kiter_kite.position = pos + Vector3(travel.x * 1.5 + cross.x * 1.5 * dir_sign, 9.0 + sin(_kiter_t * 1.4) * 0.5, travel.z * 1.5 + cross.z * 1.5 * dir_sign)
		_kiter_kite.rotation.y = atan2(-travel.x, -travel.z)
		_kiter_kite.rotation.z = 0.3 * dir_sign


## Two paddle boats moored just off the beach: striped hulls, bench
## seats and little paddle wheels turning lazily in the shallows.
func _build_pedalos() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var cols: Array[Color] = [Color(0.90, 0.45, 0.15), Color(0.20, 0.60, 0.80)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 888
	for k in range(2):
		var wp2: Vector2 = _beach_land + _beach_dir * 16.0 + along * (float(k) * 9.0 - 4.0)
		var boat: Node3D = Node3D.new()
		boat.name = "Pedalo"
		boat.position = Vector3(wp2.x, 0.14, wp2.y)
		boat.rotation.y = rng.randf_range(0.0, TAU)
		add_child(boat)
		var kit: MeshKit = MeshKit.new()
		kit.box(Vector3(1.5, 0.55, 2.3), Vector3(0.0, 0.30, 0.0), cols[k])
		kit.box(Vector3(1.3, 0.12, 0.5), Vector3(0.0, 0.62, 0.55), Color(0.95, 0.93, 0.88))
		kit.box(Vector3(0.09, 0.75, 0.09), Vector3(-0.55, 0.95, -0.85), Color(0.80, 0.80, 0.82))
		kit.box(Vector3(0.09, 0.75, 0.09), Vector3(0.55, 0.95, -0.85), Color(0.80, 0.80, 0.82))
		kit.box(Vector3(1.35, 0.08, 1.0), Vector3(0.0, 1.32, -0.65), cols[k].lightened(0.25), Vector3(0.12, 0.0, 0.0))
		kit.commit(boat, 0.55, 0.05, true, "Hull")
		var wheel: Node3D = Node3D.new()
		wheel.name = "PaddleWheel"
		wheel.position = Vector3(0.0, 0.28, 1.25)
		boat.add_child(wheel)
		var wkit: MeshKit = MeshKit.new()
		for i in range(6):
			var a: float = TAU * float(i) / 6.0
			wkit.box(Vector3(1.15, 0.05, 0.22), Vector3(0.0, sin(a) * 0.30, cos(a) * 0.30), Color(0.92, 0.92, 0.90), Vector3(a, 0.0, 0.0))
		wkit.commit(wheel, 0.6, 0.0, false, "WheelMesh")
		_pedalos.append({"node": boat, "wheel": wheel, "phase": rng.randf_range(0.0, TAU), "yaw0": boat.rotation.y, "y0": boat.position.y})


## Paddle boats bob, slew gently at their moorings and churn their wheels.
func _update_pedalos(delta: float) -> void:
	if _pedalos.is_empty():
		return
	_pedalo_t += delta
	for boat_v: Variant in _pedalos:
		var boat: Dictionary = boat_v as Dictionary
		var node: Node3D = boat["node"] as Node3D
		var wheel: Node3D = boat["wheel"] as Node3D
		if node == null:
			continue
		var phase: float = float(boat["phase"])
		node.position.y = float(boat["y0"]) + sin(_pedalo_t * 1.25 + phase) * 0.05
		node.rotation.y = float(boat["yaw0"]) + sin(_pedalo_t * 0.11 + phase) * 0.20
		node.rotation.x = sin(_pedalo_t * 0.9 + phase) * 0.03
		if wheel != null:
			wheel.rotation.x += delta * 1.6


## A beach volleyball net strung on the sand behind the umbrellas, ball
## arcing back and forth over it as if an invisible rally never ends.
func _build_volleyball() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var centre2: Vector2 = _beach_land - _beach_dir * 12.0 + along * 16.0
	var gy: float = WorldData.driving_surface_height(centre2)
	var root: Node3D = Node3D.new()
	root.name = "Volleyball"
	root.position = Vector3(centre2.x, gy, centre2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.05, 2.3, Vector3(-4.5, 1.15, 0.0), Color(0.85, 0.85, 0.87), 8)
	kit.cylinder(0.05, 2.3, Vector3(4.5, 1.15, 0.0), Color(0.85, 0.85, 0.87), 8)
	kit.box(Vector3(9.2, 0.10, 0.06), Vector3(0.0, 2.05, 0.0), Color(0.95, 0.95, 0.95))
	kit.box(Vector3(0.35, 0.06, 0.35), Vector3(-4.5, 0.03, 0.0), Color(0.30, 0.28, 0.26))
	kit.box(Vector3(0.35, 0.06, 0.35), Vector3(4.5, 0.03, 0.0), Color(0.30, 0.28, 0.26))
	kit.commit(root, 0.6, 0.0, true, "Posts")
	var net_mat: StandardMaterial3D = StandardMaterial3D.new()
	net_mat.albedo_color = Color(0.92, 0.94, 0.96, 0.35)
	net_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	net_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	net_mat.roughness = 0.8
	var net := MeshInstance3D.new()
	var nm := BoxMesh.new()
	nm.size = Vector3(9.0, 0.95, 0.03)
	net.mesh = nm
	net.material_override = net_mat
	net.position = Vector3(0.0, 1.52, 0.0)
	net.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(net)
	_volley_ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.17
	sm.height = 0.34
	sm.radial_segments = 12
	sm.rings = 8
	_volley_ball.mesh = sm
	var ball_mat: StandardMaterial3D = StandardMaterial3D.new()
	ball_mat.albedo_color = Color(0.94, 0.93, 0.90)
	ball_mat.roughness = 0.55
	_volley_ball.material_override = ball_mat
	_volley_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_volley_ball)
	var side: Vector3 = Vector3(along.x, 0.0, along.y)
	_volley_a = Vector3(centre2.x, gy, centre2.y) + side * (-5.5) + Vector3(0.0, 1.0, 0.0)
	_volley_b = Vector3(centre2.x, gy, centre2.y) + side * 5.5 + Vector3(0.0, 1.0, 0.0)


## The endless rally: the ball arcs over the net, touches down, comes back.
func _update_volleyball(delta: float) -> void:
	if _volley_ball == null:
		return
	_volley_t += delta
	var half_period: float = 1.9
	var ph: float = fmod(_volley_t, half_period * 2.0) / half_period
	var f: float = ph if ph < 1.0 else 2.0 - ph
	var from_p: Vector3 = _volley_a if ph < 1.0 else _volley_b
	var to_p: Vector3 = _volley_b if ph < 1.0 else _volley_a
	var pos: Vector3 = from_p.lerp(to_p, f)
	pos.y += sin(f * PI) * 2.6
	_volley_ball.position = pos
	_volley_ball.rotation.x += delta * 3.0


## The plaza fountain: a stone basin across from the pigeons with a
## central jet and a ring of arcing sprays, all breathing in time.
func _build_fountain() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var spot2: Vector2 = Vector2(_pigeon_home.x - 5.5, _pigeon_home.z - 4.5)
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "Fountain"
	root.position = Vector3(spot2.x, gy, spot2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(2.3, 0.62, Vector3(0.0, 0.31, 0.0), Color(0.62, 0.60, 0.56), 14)
	kit.cylinder(2.02, 0.10, Vector3(0.0, 0.60, 0.0), Color(0.20, 0.45, 0.55), 14)
	kit.cylinder(0.30, 1.15, Vector3(0.0, 1.05, 0.0), Color(0.58, 0.56, 0.52), 10)
	kit.sphere(0.34, Vector3(0.0, 1.72, 0.0), Color(0.66, 0.64, 0.60), 10, 6)
	kit.commit(root, 0.7, 0.0, true, "Basin")
	var spray_mat: StandardMaterial3D = StandardMaterial3D.new()
	spray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spray_mat.albedo_color = Color(0.75, 0.90, 0.98, 0.5)
	spray_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	spray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Central jet.
	var jet := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = 0.05
	jm.bottom_radius = 0.30
	jm.height = 1.7
	jm.radial_segments = 10
	jm.cap_top = false
	jm.cap_bottom = false
	jet.mesh = jm
	jet.material_override = spray_mat
	jet.position = Vector3(0.0, 2.75, 0.0)
	jet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(jet)
	_jets.append({"node": jet, "phase": 0.0, "amp": 0.22, "y0": 2.75})
	# Ring of angled overflow jets.
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var j := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16
		cm.bottom_radius = 0.035
		cm.height = 1.35
		cm.radial_segments = 8
		cm.cap_top = false
		cm.cap_bottom = false
		j.mesh = cm
		j.material_override = spray_mat
		var pivot: Node3D = Node3D.new()
		pivot.name = "JetPivot"
		pivot.position = Vector3(cos(a) * 0.28, 1.78, sin(a) * 0.28)
		pivot.rotation.y = -a + PI * 0.5
		pivot.rotation.x = 0.62
		j.position = Vector3(0.0, 0.62, 0.0)
		j.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(j)
		root.add_child(pivot)
		_jets.append({"node": j, "phase": float(i) * 1.05, "amp": 0.16, "y0": 0.62})
	# A small spray rainbow hanging over the basin on sunny days.
	_fountain_bow = Node3D.new()
	_fountain_bow.name = "SprayRainbow"
	_fountain_bow.position = Vector3(0.0, 0.55, 0.0)
	_fountain_bow.rotation.y = 0.7
	root.add_child(_fountain_bow)
	var bow_cols: Array[Color] = [Color(1.0, 0.42, 0.30), Color(1.0, 0.80, 0.30), Color(0.45, 0.80, 1.0)]
	for b in range(3):
		var bmat: StandardMaterial3D = StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		bmat.albedo_color = Color(bow_cols[b].r, bow_cols[b].g, bow_cols[b].b, 0.0)
		bmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_bow_mats.append(bmat)
		var brad: float = 2.45 + float(b) * 0.24
		for si in range(13):
			var sa: float = lerpf(0.22, PI - 0.22, float(si) / 12.0)
			var seg: MeshInstance3D = MeshInstance3D.new()
			var sbm := BoxMesh.new()
			sbm.size = Vector3(0.30, 0.15, 0.03)
			seg.mesh = sbm
			seg.material_override = bmat
			seg.position = Vector3(cos(sa) * brad, sin(sa) * brad * 0.72, 0.0)
			seg.rotation.z = sa + PI * 0.5
			seg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_fountain_bow.add_child(seg)


## Fountain jets surge and settle out of phase with each other.
func _update_fountain(delta: float) -> void:
	if _jets.is_empty():
		return
	_fountain_t += delta
	for jet_v: Variant in _jets:
		var jetd: Dictionary = jet_v as Dictionary
		var node: MeshInstance3D = jetd["node"] as MeshInstance3D
		if node == null:
			continue
		var phase: float = float(jetd["phase"])
		var amp: float = float(jetd["amp"])
		var sy: float = 1.0 + sin(_fountain_t * 2.7 + phase) * amp
		node.scale = Vector3(2.0 - sy, sy, 2.0 - sy)
	if sky_controller != null:
		var bamt: float = clampf(1.0 - sky_controller.night_factor, 0.0, 1.0) * clampf(1.0 - sky_controller.rain_amount * 1.4, 0.0, 1.0)
		for bmat2: StandardMaterial3D in _bow_mats:
			var bc: Color = bmat2.albedo_color
			bmat2.albedo_color = Color(bc.r, bc.g, bc.b, 0.30 * bamt)


## A little ferris wheel turning on a platform at the end of the longest
## pier: bright rim, spokes and hanging cabins that stay upright.
func _build_ferris_wheel() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2:
		return
	var end_pt: Vector2 = pier[pier.size() - 1]
	var prev_pt: Vector2 = pier[pier.size() - 2]
	var outward: Vector2 = (end_pt - prev_pt).normalized()
	var deck2: Vector2 = end_pt + outward * 3.0
	var gy: float = WorldData.driving_surface_height(deck2)
	if WorldData.is_water(deck2):
		gy = 0.4
	var root: Node3D = Node3D.new()
	root.name = "FerrisWheel"
	root.position = Vector3(deck2.x, gy, deck2.y)
	root.rotation.y = atan2(outward.x, outward.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(13.0, 0.5, 9.0), Vector3(0.0, 0.25, 0.0), Color(0.45, 0.36, 0.26))
	kit.box(Vector3(0.7, 9.0, 0.7), Vector3(-3.4, 4.5, 0.0), Color(0.75, 0.22, 0.20), Vector3(0.0, 0.0, 0.30))
	kit.box(Vector3(0.7, 9.0, 0.7), Vector3(3.4, 4.5, 0.0), Color(0.75, 0.22, 0.20), Vector3(0.0, 0.0, -0.30))
	kit.commit(root, 0.7, 0.1, true, "Platform")
	_wheel_rim = Node3D.new()
	_wheel_rim.name = "Rim"
	_wheel_rim.position = Vector3(0.0, 8.6, 0.0)
	root.add_child(_wheel_rim)
	var radius: float = 6.8
	var rkit: MeshKit = MeshKit.new()
	var spokes: int = 12
	for i in range(spokes):
		var a0: float = TAU * float(i) / float(spokes)
		var amid: float = a0 + PI / float(spokes)
		var seg_len: float = 2.0 * radius * sin(PI / float(spokes))
		rkit.box(Vector3(seg_len + 0.15, 0.28, 0.28), Vector3(cos(amid) * radius, sin(amid) * radius, 0.0), Color(0.92, 0.45, 0.15), Vector3(0.0, 0.0, amid))
		rkit.box(Vector3(radius, 0.12, 0.12), Vector3(cos(a0) * radius * 0.5, sin(a0) * radius * 0.5, 0.0), Color(0.85, 0.86, 0.88), Vector3(0.0, 0.0, a0))
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		rkit.cylinder(0.32, 0.9, Vector3(cos(a) * radius, sin(a) * radius, 0.0), Color(0.20, 0.55, 0.75), 10, Vector3(PI * 0.5, 0.0, 0.0))
	rkit.commit(_wheel_rim, 0.5, 0.2, true, "RimMesh")
	var cab_cols: Array[Color] = [Color(0.90, 0.30, 0.25), Color(0.95, 0.80, 0.20), Color(0.25, 0.65, 0.85), Color(0.30, 0.80, 0.45)]
	for i in range(8):
		var a: float = TAU * float(i) / 8.0
		var cab: Node3D = Node3D.new()
		cab.name = "Cabin"
		cab.position = Vector3(cos(a) * radius, sin(a) * radius, 0.0)
		_wheel_rim.add_child(cab)
		var ckit: MeshKit = MeshKit.new()
		ckit.box(Vector3(1.3, 0.15, 1.3), Vector3(0.0, -1.5, 0.0), cab_cols[i % cab_cols.size()])
		ckit.box(Vector3(1.15, 0.85, 1.15), Vector3(0.0, -1.05, 0.0), cab_cols[i % cab_cols.size()].lightened(0.15))
		ckit.box(Vector3(1.25, 0.12, 1.25), Vector3(0.0, -0.55, 0.0), Color(0.95, 0.95, 0.96))
		ckit.commit(cab, 0.55, 0.05, true, "CabinMesh")
		_wheel_cabins.append(cab)


## Turn the wheel a notch at a time; cabins hang level as they ride.
func _update_ferris_wheel(delta: float) -> void:
	if _wheel_rim == null:
		return
	_wheel_t += delta
	_wheel_rim.rotation.z = _wheel_t * 0.14
	for cab: Node3D in _wheel_cabins:
		if cab != null:
			cab.rotation.z = -_wheel_rim.rotation.z


## A silver blimp drifting the length of the bay high overhead:
## fat envelope, gondola, tail fins, slow and unbothered.
func _build_blimp() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_blimp = Node3D.new()
	_blimp.name = "Blimp"
	_blimp.position = _ferry_a + Vector3(0.0, 118.0, 0.0)
	add_child(_blimp)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(4.2, Vector3.ZERO, Color(0.82, 0.83, 0.86), 14, 9)
	var env: MeshInstance3D = kit.commit(_blimp, 0.45, 0.15, false, "Envelope")
	env.scale = Vector3(1.0, 1.0, 2.6)
	var parts: MeshKit = MeshKit.new()
	parts.box(Vector3(2.2, 1.4, 4.6), Vector3(0.0, -4.6, 1.2), Color(0.30, 0.32, 0.38))
	parts.box(Vector3(0.25, 3.4, 2.4), Vector3(0.0, 1.2, -9.8), Color(0.78, 0.30, 0.22), Vector3(-0.25, 0.0, 0.0))
	parts.box(Vector3(5.0, 0.25, 2.4), Vector3(0.0, 0.0, -9.8), Color(0.78, 0.30, 0.22), Vector3(-0.25, 0.0, 0.0))
	parts.commit(_blimp, 0.5, 0.1, false, "Parts")


## Cross the bay along the blimp lane, turning at each end.
func _update_blimp(delta: float) -> void:
	if _blimp == null:
		return
	_blimp_t += delta
	var route: Vector3 = _ferry_b - _ferry_a
	var len: float = route.length()
	if len < 10.0:
		return
	var period: float = len * 2.0 / 5.0
	var u: float = fmod(_blimp_t, period) / period
	var tri: float = u * 2.0
	var f: float = tri if tri < 1.0 else 2.0 - tri
	var dir_sign: float = 1.0 if u < 0.5 else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var pos: Vector3 = _ferry_a + route * f
	pos.y = 118.0 + sin(_blimp_t * 0.35) * 2.5
	_blimp.position = pos
	_blimp.rotation.y = atan2(-travel.x, -travel.z)
	_blimp.rotation.z = sin(_blimp_t * 0.5) * 0.02


## A merry-go-round on the sand behind the beach: striped canopy,
## bobbing horses, turning at a gentle pace.
func _build_carousel() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var centre2: Vector2 = _beach_land - _beach_dir * 20.0 - along * 15.0
	if WorldData.is_water(centre2):
		centre2 = _beach_land - _beach_dir * 26.0 - along * 15.0
	if WorldData.is_water(centre2):
		return
	var gy: float = WorldData.driving_surface_height(centre2)
	var root: Node3D = Node3D.new()
	root.name = "Carousel"
	root.position = Vector3(centre2.x, gy, centre2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(4.6, 0.45, Vector3(0.0, 0.22, 0.0), Color(0.85, 0.80, 0.70), 16)
	kit.commit(root, 0.7, 0.0, true, "Deck")
	_carousel_top = Node3D.new()
	_carousel_top.name = "Top"
	root.add_child(_carousel_top)
	var tkit: MeshKit = MeshKit.new()
	tkit.cylinder(0.55, 3.4, Vector3(0.0, 1.9, 0.0), Color(0.80, 0.28, 0.25), 10)
	tkit.cylinder(5.3, 1.1, Vector3(0.0, 3.9, 0.0), Color(0.88, 0.32, 0.26), 16, Vector3.ZERO, 0.35)
	tkit.sphere(0.42, Vector3(0.0, 4.75, 0.0), Color(0.95, 0.80, 0.25), 10, 6)
	tkit.commit(_carousel_top, 0.6, 0.05, true, "Canopy")
	var horse_cols: Array[Color] = [Color(0.92, 0.90, 0.86), Color(0.80, 0.60, 0.40), Color(0.55, 0.40, 0.30), Color(0.90, 0.85, 0.80)]
	for i in range(6):
		var a: float = TAU * float(i) / 6.0
		var hp: Vector3 = Vector3(cos(a) * 3.4, 0.0, sin(a) * 3.4)
		var pole: MeshInstance3D = MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.045
		pm.bottom_radius = 0.045
		pm.height = 3.4
		pm.radial_segments = 6
		pole.mesh = pm
		var pole_mat: StandardMaterial3D = StandardMaterial3D.new()
		pole_mat.albedo_color = Color(0.75, 0.75, 0.78)
		pole_mat.metallic = 0.6
		pole_mat.roughness = 0.35
		pole.material_override = pole_mat
		pole.position = hp + Vector3(0.0, 1.9, 0.0)
		_carousel_top.add_child(pole)
		var horse: Node3D = Node3D.new()
		horse.name = "Horse"
		horse.position = hp + Vector3(0.0, 1.15, 0.0)
		horse.rotation.y = -a + PI * 0.5
		_carousel_top.add_child(horse)
		var hkit: MeshKit = MeshKit.new()
		hkit.box(Vector3(0.42, 0.5, 1.15), Vector3.ZERO, horse_cols[i % horse_cols.size()], Vector3(-0.15, 0.0, 0.0))
		hkit.box(Vector3(0.30, 0.55, 0.38), Vector3(0.0, 0.42, -0.68), horse_cols[i % horse_cols.size()], Vector3(0.5, 0.0, 0.0))
		hkit.box(Vector3(0.12, 0.30, 0.12), Vector3(-0.13, -0.38, 0.42), horse_cols[i % horse_cols.size()])
		hkit.box(Vector3(0.12, 0.30, 0.12), Vector3(0.13, -0.38, 0.42), horse_cols[i % horse_cols.size()])
		hkit.box(Vector3(0.12, 0.30, 0.12), Vector3(-0.13, -0.38, -0.42), horse_cols[i % horse_cols.size()])
		hkit.box(Vector3(0.12, 0.30, 0.12), Vector3(0.13, -0.38, -0.42), horse_cols[i % horse_cols.size()])
		hkit.commit(horse, 0.6, 0.0, true, "HorseMesh")
		_carousel_horses.append({"node": horse, "phase": float(i) * 1.05, "y0": horse.position.y})


## Spin the carousel; horses gallop up and down past each other.
func _update_carousel(delta: float) -> void:
	if _carousel_top == null:
		return
	_carousel_t += delta
	_carousel_top.rotation.y = _carousel_t * 0.55
	for horse_v: Variant in _carousel_horses:
		var horsed: Dictionary = horse_v as Dictionary
		var node: Node3D = horsed["node"] as Node3D
		if node == null:
			continue
		node.position.y = float(horsed["y0"]) + sin(_carousel_t * 3.2 + float(horsed["phase"])) * 0.28


## Palm trees along the back of the beach: leaning segmented trunks
## with drooping frond crowns that sway in the sea breeze.
func _build_palms() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 60606
	for off: float in [-24.0, -8.0, 10.0, 26.0]:
		var wp2: Vector2 = _beach_land - _beach_dir * 7.0 + along * off
		if WorldData.is_water(wp2):
			continue
		var gy: float = WorldData.driving_surface_height(wp2)
		var yaw: float = rng.randf_range(0.0, TAU)
		var lean: float = rng.randf_range(0.10, 0.24)
		var root: Node3D = Node3D.new()
		root.name = "Palm"
		root.position = Vector3(wp2.x, gy, wp2.y)
		root.rotation.y = yaw
		add_child(root)
		var kit: MeshKit = MeshKit.new()
		var top: Vector3 = Vector3.ZERO
		var seg_h: float = 1.15
		for i in range(5):
			var f: float = float(i) / 5.0
			var cpos: Vector3 = Vector3(lean * f * f * 5.0, seg_h * (float(i) + 0.5), 0.0)
			var rad: float = lerpf(0.20, 0.11, f)
			kit.cylinder(rad, seg_h + 0.08, cpos, Color(0.45, 0.36, 0.24), 7, Vector3(0.0, 0.0, -lean * f * 1.4))
			top = Vector3(lean * (f + 0.2) * (f + 0.2) * 5.0, seg_h * (float(i) + 1.0), 0.0)
		kit.commit(root, 0.85, 0.0, true, "Trunk")
		var crown: Node3D = Node3D.new()
		crown.name = "Crown"
		crown.position = top
		root.add_child(crown)
		var ckit: MeshKit = MeshKit.new()
		ckit.sphere(0.20, Vector3(0.12, -0.12, 0.08), Color(0.40, 0.30, 0.18), 7, 5)
		ckit.sphere(0.17, Vector3(-0.14, -0.16, -0.06), Color(0.36, 0.27, 0.16), 7, 5)
		for i in range(7):
			var a: float = TAU * float(i) / 7.0 + rng.randf_range(-0.15, 0.15)
			var dirv: Vector3 = Vector3(cos(a), 0.0, sin(a))
			var fpos: Vector3 = dirv * 1.25 + Vector3(0.0, 0.35, 0.0)
			ckit.box(Vector3(0.16, 0.045, 2.6), fpos, Color(0.22, 0.48, 0.22), Vector3(0.55, -a + PI * 0.5, 0.0))
		ckit.commit(crown, 0.8, 0.0, true, "Fronds")
		_palm_crowns.append({"node": crown, "phase": rng.randf_range(0.0, TAU)})


## Palms sway with the breeze coming off the water.
func _update_palms(delta: float) -> void:
	if _palm_crowns.is_empty():
		return
	_palm_t += delta
	for crown_v: Variant in _palm_crowns:
		var crownd: Dictionary = crown_v as Dictionary
		var node: Node3D = crownd["node"] as Node3D
		if node == null:
			continue
		var phase: float = float(crownd["phase"])
		node.rotation.x = sin(_palm_t * 0.9 + phase) * 0.045
		node.rotation.z = cos(_palm_t * 0.7 + phase) * 0.05


## Fireworks over the bay on clear nights: a shell bursts into a ring
## of falling sparks that fade as they droop.
func _build_fireworks() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_fw_rng.seed = 2026
	_fw_root = Node3D.new()
	_fw_root.name = "Fireworks"
	_fw_root.position = _ferry_a.lerp(_ferry_b, 0.5) + Vector3(0.0, 135.0, 0.0)
	_fw_root.visible = false
	add_child(_fw_root)
	_fw_mat = StandardMaterial3D.new()
	_fw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fw_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fw_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_fw_mat.albedo_color = Color(1.0, 0.6, 0.3, 1.0)
	_fw_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var frag_mesh := SphereMesh.new()
	frag_mesh.radius = 0.85
	frag_mesh.height = 1.7
	frag_mesh.radial_segments = 6
	frag_mesh.rings = 4
	for i in range(26):
		var frag: MeshInstance3D = MeshInstance3D.new()
		frag.mesh = frag_mesh
		frag.material_override = _fw_mat
		frag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_fw_root.add_child(frag)
		_fw_frags.append({"node": frag, "vel": Vector3.ZERO})


## Launch one shell: new colour, fresh radial velocities.
func _launch_firework() -> void:
	if _fw_root == null or _ferry_a == Vector3.ZERO:
		return
	var cols: Array[Color] = [Color(1.0, 0.55, 0.25), Color(0.45, 0.75, 1.0), Color(0.55, 1.0, 0.65), Color(1.0, 0.45, 0.75), Color(1.0, 0.9, 0.45)]
	var col: Color = cols[_fw_rng.randi_range(0, cols.size() - 1)]
	_fw_mat.albedo_color = Color(col.r, col.g, col.b, 1.0)
	var centre: Vector3 = _ferry_a.lerp(_ferry_b, _fw_rng.randf_range(0.25, 0.75))
	centre.y = _fw_rng.randf_range(115.0, 155.0)
	_fw_root.position = centre
	for frag_v: Variant in _fw_frags:
		var fragd: Dictionary = frag_v as Dictionary
		var node: MeshInstance3D = fragd["node"] as MeshInstance3D
		var dirv: Vector3 = Vector3(_fw_rng.randf_range(-1.0, 1.0), _fw_rng.randf_range(-1.0, 1.0), _fw_rng.randf_range(-1.0, 1.0))
		if dirv.length_squared() < 0.01:
			dirv = Vector3.UP
		dirv = dirv.normalized()
		var speed: float = _fw_rng.randf_range(13.0, 21.0)
		fragd["vel"] = dirv * speed
		node.position = Vector3.ZERO
	_fw_active = 0.0
	_fw_root.visible = true


## Firework clock: launch on dark nights, sparks fly, droop and fade.
func _update_fireworks(delta: float) -> void:
	if _fw_root == null:
		return
	_fw_next -= delta
	if _fw_next <= 0.0:
		_fw_next = _fw_rng.randf_range(22.0, 48.0)
		if sky_controller != null and sky_controller.night_factor > 0.45:
			_launch_firework()
	if _fw_active < 0.0:
		return
	_fw_active += delta
	var life: float = 1.9
	for frag_v: Variant in _fw_frags:
		var fragd: Dictionary = frag_v as Dictionary
		var node: MeshInstance3D = fragd["node"] as MeshInstance3D
		var vel: Vector3 = fragd["vel"] as Vector3
		vel.y -= 3.2 * delta
		fragd["vel"] = vel
		if node != null:
			node.position += vel * delta
	var a: float = clampf(1.0 - _fw_active / life, 0.0, 1.0)
	_fw_mat.albedo_color.a = a
	if _fw_active >= life:
		_fw_active = -1.0
		_fw_root.visible = false


## A pastel ice-cream cart on the sand behind the umbrellas: striped
## canopy, vendor, and a slowly spinning cone sign.
func _build_icecream_cart() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 9.0 + along * 6.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 14.0 + along * 6.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var yaw: float = atan2(_beach_dir.x, _beach_dir.y)
	var cart: Node3D = Node3D.new()
	cart.name = "IceCreamCart"
	cart.position = Vector3(spot2.x, gy, spot2.y)
	cart.rotation.y = yaw
	add_child(cart)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(1.7, 0.95, 1.05), Vector3(0.0, 0.75, 0.0), Color(0.94, 0.82, 0.85))
	kit.box(Vector3(1.85, 0.10, 1.20), Vector3(0.0, 1.26, 0.0), Color(0.97, 0.95, 0.92))
	kit.box(Vector3(2.0, 0.09, 1.5), Vector3(0.0, 2.18, 0.0), Color(0.55, 0.80, 0.85))
	kit.box(Vector3(2.0, 0.28, 0.06), Vector3(0.0, 2.02, 0.72), Color(0.95, 0.60, 0.70))
	for sx: float in [-0.72, 0.72]:
		kit.box(Vector3(0.08, 0.95, 0.08), Vector3(sx, 1.70, 0.62), Color(0.85, 0.85, 0.87))
		kit.box(Vector3(0.08, 0.95, 0.08), Vector3(sx, 1.70, -0.62), Color(0.85, 0.85, 0.87))
		kit.cylinder(0.26, 0.10, Vector3(sx, 0.26, 0.30), Color(0.18, 0.18, 0.20), 10, Vector3(0.0, 0.0, PI * 0.5))
	kit.commit(cart, 0.5, 0.15, true, "Cart")
	var vendor: PedMesh = PedMesh.new()
	vendor.setup(Color(0.95, 0.85, 0.55), Color(0.55, 0.35, 0.30), Color(0.78, 0.58, 0.42), Color(0.30, 0.22, 0.16), false, 1, 5152)
	vendor.position = Vector3(0.0, 0.0, -0.95)
	cart.add_child(vendor)
	vendor.animate(0.2, 0.0, true, 0.0, false, false)
	_ice_sign = Node3D.new()
	_ice_sign.name = "ConeSign"
	_ice_sign.position = Vector3(0.95, 1.95, 0.0)
	cart.add_child(_ice_sign)
	var skit: MeshKit = MeshKit.new()
	skit.cylinder(0.02, 0.75, Vector3(0.85, 1.60, 0.0), Color(0.85, 0.85, 0.87), 6)
	skit.commit(cart, 0.5, 0.2, false, "SignPost")
	var ckit: MeshKit = MeshKit.new()
	ckit.cylinder(0.30, 0.62, Vector3(0.0, -0.18, 0.0), Color(0.85, 0.62, 0.35), 9, Vector3(PI, 0.0, 0.0), 0.03)
	ckit.sphere(0.30, Vector3(0.0, 0.22, 0.0), Color(0.97, 0.55, 0.60), 9, 6)
	ckit.sphere(0.11, Vector3(0.0, 0.52, 0.0), Color(0.95, 0.12, 0.18), 7, 5)
	ckit.commit(_ice_sign, 0.55, 0.0, true, "ConeMesh")


## The cone sign turns lazily above the cart.
func _update_icecream_cart(delta: float) -> void:
	if _ice_sign == null:
		return
	_ice_t += delta
	_ice_sign.rotation.y = _ice_t * 0.9


## A lifeguard tower at the water's edge: tall chair, canopy and a
## red flag snapping in the breeze.
func _build_lifeguard_tower() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var spot2: Vector2 = _beach_land + _beach_dir * 1.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 3.0
	var gy: float = WorldData.driving_surface_height(spot2)
	var yaw: float = atan2(_beach_dir.x, _beach_dir.y)
	var root: Node3D = Node3D.new()
	root.name = "LifeguardTower"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = yaw
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var leg_col: Color = Color(0.92, 0.92, 0.94)
	for sx: float in [-0.85, 0.85]:
		for sz: float in [-0.65, 0.65]:
			kit.box(Vector3(0.14, 2.9, 0.14), Vector3(sx, 1.45, sz), leg_col, Vector3(sz * 0.10, 0.0, -sx * 0.10))
	kit.box(Vector3(2.1, 0.14, 1.7), Vector3(0.0, 2.85, 0.0), Color(0.85, 0.25, 0.20))
	kit.box(Vector3(2.1, 0.55, 0.10), Vector3(0.0, 3.15, -0.80), Color(0.92, 0.92, 0.94))
	kit.box(Vector3(2.3, 0.10, 1.9), Vector3(0.0, 4.35, 0.0), Color(0.90, 0.30, 0.24), Vector3(0.10, 0.0, 0.0))
	for sx: float in [-1.0, 1.0]:
		kit.box(Vector3(0.10, 1.45, 0.10), Vector3(sx, 3.55, 0.80), leg_col)
	kit.box(Vector3(0.55, 0.10, 0.55), Vector3(0.0, 3.05, -0.25), Color(0.30, 0.30, 0.34))
	kit.box(Vector3(0.55, 0.85, 0.10), Vector3(0.0, 3.45, -0.52), Color(0.30, 0.30, 0.34))
	kit.box(Vector3(1.4, 0.08, 0.35), Vector3(0.0, 1.45, 1.05), leg_col, Vector3(0.55, 0.0, 0.0))
	kit.box(Vector3(1.4, 0.08, 0.35), Vector3(0.0, 0.75, 1.25), leg_col, Vector3(0.55, 0.0, 0.0))
	kit.commit(root, 0.6, 0.05, true, "Tower")
	var pole: MeshInstance3D = MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.03
	pm.bottom_radius = 0.03
	pm.height = 1.7
	pm.radial_segments = 6
	pole.mesh = pm
	var pole_mat: StandardMaterial3D = StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.85, 0.85, 0.87)
	pole_mat.metallic = 0.5
	pole_mat.roughness = 0.4
	pole.material_override = pole_mat
	pole.position = Vector3(1.0, 4.25, 0.80)
	root.add_child(pole)
	_lg_flag = Node3D.new()
	_lg_flag.name = "Flag"
	_lg_flag.position = Vector3(1.0, 4.95, 0.80)
	root.add_child(_lg_flag)
	var fkit: MeshKit = MeshKit.new()
	fkit.box(Vector3(0.85, 0.42, 0.03), Vector3(0.45, 0.0, 0.0), Color(0.88, 0.18, 0.14))
	fkit.commit(_lg_flag, 0.7, 0.0, false, "FlagMesh")


## The warning flag flutters and swings with the wind.
func _update_lifeguard_tower(delta: float) -> void:
	if _lg_flag == null:
		return
	_lg_t += delta
	_lg_flag.rotation.y = 0.45 + sin(_lg_t * 2.3) * 0.38
	_lg_flag.scale.x = 1.0 + sin(_lg_t * 5.1) * 0.10


## A duck and three ducklings paddling a slow circle in the shallows
## off the beach, trail of tiny wakes behind each brown body.
func _build_ducks() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var centre2: Vector2 = _beach_land + _beach_dir * 24.0
	if not WorldData.is_water(centre2):
		return
	_duck_centre = Vector3(centre2.x, 0.10, centre2.y)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(0.30, Vector3.ZERO, Color(0.62, 0.48, 0.30), 9, 6)
	kit.sphere(0.17, Vector3(0.0, 0.26, -0.28), Color(0.55, 0.42, 0.26), 8, 5)
	kit.cylinder(0.015, 0.16, Vector3(0.0, 0.24, -0.46), Color(0.95, 0.65, 0.15), 6, Vector3(-1.45, 0.0, 0.0), 0.05)
	kit.box(Vector3(0.26, 0.10, 0.30), Vector3(0.0, 0.10, 0.30), Color(0.50, 0.38, 0.24), Vector3(-0.45, 0.0, 0.0))
	var duck_mesh: ArrayMesh = kit.build_mesh()
	for i in range(4):
		var duck: Node3D = Node3D.new()
		duck.name = "Duck"
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = duck_mesh
		inst.material_override = MeshKit.vertex_material(0.85, 0.0)
		duck.add_child(inst)
		var scl: float = 1.0 if i == 0 else 0.55
		duck.scale = Vector3(scl, scl * 0.8, scl * 1.25)
		add_child(duck)
		_ducks.append({"node": duck, "lag": float(i) * 0.55, "phase": float(i) * 1.7})


## Paddle the family round their circle, ducklings trailing behind.
func _update_ducks(delta: float) -> void:
	if _ducks.is_empty() or _duck_centre == Vector3.ZERO:
		return
	_duck_t += delta
	var radius: float = 13.0
	var speed: float = 0.14
	for duck_v: Variant in _ducks:
		var duckd: Dictionary = duck_v as Dictionary
		var node: Node3D = duckd["node"] as Node3D
		if node == null:
			continue
		var ang: float = _duck_t * speed - float(duckd["lag"])
		var pos: Vector3 = _duck_centre + Vector3(cos(ang) * radius, sin(_duck_t * 2.1 + float(duckd["phase"])) * 0.03, sin(ang) * radius)
		node.position = pos
		var tangent: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
		node.rotation.y = atan2(-tangent.x, -tangent.z)
		node.rotation.x = sin(_duck_t * 1.6 + float(duckd["phase"])) * 0.04


## Leaves letting go over the plaza: a few dozen thin quads fluttering
## down through the air around the fountain, always reseeding above.
func _build_leaves() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 31415
	var leaf_mesh := BoxMesh.new()
	leaf_mesh.size = Vector3(0.10, 0.012, 0.14)
	var cols: Array[Color] = [Color(0.55, 0.62, 0.25), Color(0.80, 0.62, 0.20), Color(0.75, 0.45, 0.18), Color(0.40, 0.55, 0.22)]
	var mats: Array[StandardMaterial3D] = []
	for c: Color in cols:
		var m: StandardMaterial3D = StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = 0.9
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		mats.append(m)
	for i in range(22):
		var leaf: MeshInstance3D = MeshInstance3D.new()
		leaf.mesh = leaf_mesh
		leaf.material_override = mats[i % mats.size()]
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(2.0, 13.0)
		leaf.position = _pigeon_home + Vector3(cos(ang) * rad, rng.randf_range(0.2, 6.5), sin(ang) * rad)
		add_child(leaf)
		_leaves.append({"node": leaf, "phase": rng.randf_range(0.0, TAU), "fall": rng.randf_range(0.55, 0.95), "spin": rng.randf_range(1.5, 4.0)})


## Leaves ride the breeze down, tumbling, and seed again from above.
func _update_leaves(delta: float) -> void:
	if _leaves.is_empty():
		return
	_leaf_t += delta
	var ground_y: float = _pigeon_home.y
	for leaf_v: Variant in _leaves:
		var leafd: Dictionary = leaf_v as Dictionary
		var node: MeshInstance3D = leafd["node"] as MeshInstance3D
		if node == null:
			continue
		var phase: float = float(leafd["phase"])
		node.position.y -= float(leafd["fall"]) * delta * (0.8 + 0.3 * sin(_leaf_t * 1.7 + phase))
		node.position.x += sin(_leaf_t * 1.3 + phase) * delta * 0.7 + delta * 0.35
		node.position.z += cos(_leaf_t * 1.1 + phase) * delta * 0.5
		node.rotation.x += delta * float(leafd["spin"])
		node.rotation.z += delta * float(leafd["spin"]) * 0.7
		if node.position.y < ground_y + 0.06:
			node.position.y = ground_y + 6.0 + fmod(phase, 1.0) * 1.5
			node.position.x = _pigeon_home.x + sin(phase * 7.0) * 9.0
			node.position.z = _pigeon_home.z + cos(phase * 5.0) * 9.0


## A skein of geese crosses the whole sky in a loose V every minute or
## so, wings beating, then is gone until the next pass.
func _build_flock() -> void:
	var offs: Array[Vector3] = [Vector3.ZERO, Vector3(-2.4, -0.3, 2.8), Vector3(2.4, -0.3, 2.8), Vector3(-4.8, -0.6, 5.6), Vector3(4.8, -0.6, 5.6), Vector3(-7.2, -0.9, 8.4), Vector3(7.2, -0.9, 8.4)]
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(0.24, 0.20, 0.95)
	var wing_mesh := BoxMesh.new()
	wing_mesh.size = Vector3(1.05, 0.035, 0.34)
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.30, 0.32, 0.36)
	body_mat.roughness = 0.9
	var wing_mat: StandardMaterial3D = StandardMaterial3D.new()
	wing_mat.albedo_color = Color(0.38, 0.40, 0.45)
	wing_mat.roughness = 0.9
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var idx: int = 0
	for off: Vector3 in offs:
		var bird: Node3D = Node3D.new()
		bird.name = "Goose"
		add_child(bird)
		var body: MeshInstance3D = MeshInstance3D.new()
		body.mesh = body_mesh
		body.material_override = body_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(body)
		var wl: Node3D = Node3D.new()
		wl.position = Vector3(-0.10, 0.08, 0.0)
		bird.add_child(wl)
		var wlinst: MeshInstance3D = MeshInstance3D.new()
		wlinst.mesh = wing_mesh
		wlinst.material_override = wing_mat
		wlinst.position = Vector3(-0.55, 0.0, 0.05)
		wlinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wl.add_child(wlinst)
		var wr: Node3D = Node3D.new()
		wr.position = Vector3(0.10, 0.08, 0.0)
		bird.add_child(wr)
		var wrinst: MeshInstance3D = MeshInstance3D.new()
		wrinst.mesh = wing_mesh
		wrinst.material_override = wing_mat
		wrinst.position = Vector3(0.55, 0.0, 0.05)
		wrinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wr.add_child(wrinst)
		_flock_birds.append({"node": bird, "wl": wl, "wr": wr, "off": off, "phase": float(idx) * 0.35})
		idx += 1
	_update_flock(0.0)


## Fly the skein across the map and loop it back for the next pass.
func _update_flock(delta: float) -> void:
	if _flock_birds.is_empty():
		return
	_flock_t += delta
	var anchor: Vector3 = Vector3(RESPRAY_ANCHOR.x, 0.0, RESPRAY_ANCHOR.y)
	var a: Vector3 = anchor + Vector3(-2400.0, 102.0, -1500.0)
	var b: Vector3 = anchor + Vector3(2400.0, 116.0, 1300.0)
	var period: float = 58.0
	var u: float = fmod(_flock_t, period) / period
	var pos: Vector3 = a.lerp(b, u)
	var dirv: Vector3 = (b - a).normalized()
	var yaw: float = atan2(-dirv.x, -dirv.z)
	for bird_v: Variant in _flock_birds:
		var birdd: Dictionary = bird_v as Dictionary
		var node: Node3D = birdd["node"] as Node3D
		var wl: Node3D = birdd["wl"] as Node3D
		var wr: Node3D = birdd["wr"] as Node3D
		if node == null:
			continue
		var off: Vector3 = birdd["off"] as Vector3
		node.position = pos + off.rotated(Vector3.UP, yaw)
		node.rotation.y = yaw
		var flap: float = sin(_flock_t * 5.4 + float(birdd["phase"])) * 0.55
		if wl != null:
			wl.rotation.z = -flap
		if wr != null:
			wr.rotation.z = flap


## Dawn mist lying on the harbour: soft squashed wisps drifting along
## the ferry route, thickest in the half-light either side of night.
func _build_mist() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_mist_mat = StandardMaterial3D.new()
	_mist_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mist_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mist_mat.albedo_color = Color(0.92, 0.95, 0.98, 0.0)
	_mist_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mist_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wisp_mesh := SphereMesh.new()
	wisp_mesh.radius = 1.0
	wisp_mesh.height = 2.0
	wisp_mesh.radial_segments = 12
	wisp_mesh.rings = 6
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 777777
	for i in range(7):
		var wisp: MeshInstance3D = MeshInstance3D.new()
		wisp.mesh = wisp_mesh
		wisp.material_override = _mist_mat
		wisp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wisp.scale = Vector3(rng.randf_range(45.0, 70.0), rng.randf_range(2.2, 3.4), rng.randf_range(11.0, 16.0))
		add_child(wisp)
		_mists.append({"node": wisp, "f": float(i) / 7.0 + rng.randf_range(-0.03, 0.03), "side": rng.randf_range(-28.0, 28.0), "speed": rng.randf_range(0.0025, 0.005), "phase": rng.randf_range(0.0, TAU)})


## Drift the mist along the route; alpha follows the half-light.
func _update_mist(delta: float) -> void:
	if _mists.is_empty() or _ferry_a == Vector3.ZERO:
		return
	var route: Vector3 = _ferry_b - _ferry_a
	var sidev: Vector3 = Vector3(-route.z, 0.0, route.x).normalized()
	var amt: float = _mist_override
	if amt < 0.0:
		amt = 0.0
		if sky_controller != null:
			amt = clampf(1.0 - absf(sky_controller.night_factor - 0.55) * 2.6, 0.0, 1.0) * clampf(1.0 - sky_controller.rain_amount * 0.5, 0.0, 1.0)
	if _mist_mat != null:
		_mist_mat.albedo_color.a = 0.15 * amt
	for wisp_v: Variant in _mists:
		var wispd: Dictionary = wisp_v as Dictionary
		var node: MeshInstance3D = wispd["node"] as MeshInstance3D
		if node == null:
			continue
		var f: float = float(wispd["f"]) + float(wispd["speed"]) * delta
		if f > 1.05:
			f -= 1.1
		wispd["f"] = f
		var pos: Vector3 = _ferry_a.lerp(_ferry_b, f) + sidev * float(wispd["side"])
		pos.y = 1.4 + sin(float(wispd["phase"])) * 0.4
		node.position = pos
		node.rotation.y = float(wispd["phase"]) + f * 2.0


## A dust devil wandering the open ground west of Bay Street: a
## leaning funnel of spinning dusty cones that roams and reforms.
func _build_dust_devil() -> void:
	_devil_pos = RESPRAY_ANCHOR + Vector2(-260.0, 180.0)
	for cand_off: Vector2 in [Vector2(-260.0, 180.0), Vector2(-180.0, -220.0), Vector2(300.0, -160.0), Vector2(-420.0, -80.0), Vector2(220.0, 300.0)]:
		var cand2: Vector2 = RESPRAY_ANCHOR + cand_off
		if not WorldData.is_water(cand2):
			_devil_pos = cand2
			break
	_devil = Node3D.new()
	_devil.name = "DustDevil"
	add_child(_devil)
	_devil_spin = Node3D.new()
	_devil_spin.name = "Spin"
	_devil.add_child(_devil_spin)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.78, 0.68, 0.52, 0.20)
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(3):
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.1 + float(i) * 1.5
		cm.bottom_radius = 0.55 + float(i) * 1.1
		cm.height = 4.2
		cm.radial_segments = 12
		cm.cap_top = false
		cm.cap_bottom = false
		cone.mesh = cm
		cone.material_override = mat
		cone.position = Vector3(0.0, 2.1 + float(i) * 3.6, 0.0)
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_devil_spin.add_child(cone)
	_update_dust_devil(0.0)


## Roam, lean into the wander, and keep off the water.
func _update_dust_devil(delta: float) -> void:
	if _devil == null:
		return
	_devil_t += delta
	_devil_heading += sin(_devil_t * 0.23) * delta * 0.6
	var stepv: Vector2 = Vector2(cos(_devil_heading), sin(_devil_heading)) * 6.5 * delta
	var nxt: Vector2 = _devil_pos + stepv
	if not WorldData.is_water(nxt) and nxt.distance_to(RESPRAY_ANCHOR) < 520.0:
		_devil_pos = nxt
	else:
		_devil_heading += PI * 0.6
	var gy: float = WorldData.driving_surface_height(_devil_pos)
	_devil.position = Vector3(_devil_pos.x, gy, _devil_pos.y)
	_devil.rotation.z = 0.10 + sin(_devil_t * 0.8) * 0.05
	_devil.rotation.x = cos(_devil_t * 0.6) * 0.06
	if _devil_spin != null:
		_devil_spin.rotation.y += delta * 7.0
		var pulse: float = 1.0 + sin(_devil_t * 1.7) * 0.18
		_devil_spin.scale = Vector3(pulse, 1.0, pulse)


## Pollen and dust motes drifting in the sun over the plaza: tiny
## bright specks that catch the light as they float past.
func _build_motes() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var mote_mesh := SphereMesh.new()
	mote_mesh.radius = 0.035
	mote_mesh.height = 0.07
	mote_mesh.radial_segments = 6
	mote_mesh.rings = 3
	var mat: StandardMaterial3D = MeshKit.glow_material(Color(1.0, 0.95, 0.78), 1.6)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1123
	for i in range(36):
		var mote: MeshInstance3D = MeshInstance3D.new()
		mote.mesh = mote_mesh
		mote.material_override = mat
		mote.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = rng.randf_range(0.0, TAU)
		var rad: float = rng.randf_range(1.0, 15.0)
		mote.position = _pigeon_home + Vector3(cos(ang) * rad, rng.randf_range(0.3, 3.2), sin(ang) * rad)
		add_child(mote)
		_motes.append({"node": mote, "phase": rng.randf_range(0.0, TAU), "home": mote.position})


## Motes wander on tiny loops; they only shine while the sun is up.
func _update_motes(delta: float) -> void:
	if _motes.is_empty():
		return
	_mote_t += delta
	for mote_v: Variant in _motes:
		var moted: Dictionary = mote_v as Dictionary
		var node: MeshInstance3D = moted["node"] as MeshInstance3D
		if node == null:
			continue
		var phase: float = float(moted["phase"])
		var home: Vector3 = moted["home"] as Vector3
		node.position = home + Vector3(sin(_mote_t * 0.7 + phase) * 0.9 + _mote_t * 0.0, sin(_mote_t * 0.9 + phase * 2.0) * 0.5, cos(_mote_t * 0.6 + phase) * 0.9)


## A yellow seaplane working the bay: high circuits, a descent to the
## water, a long skim along the ferry route, then away again.
func _build_seaplane() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_seaplane = Node3D.new()
	_seaplane.name = "Seaplane"
	add_child(_seaplane)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(1.5, 1.3, 7.6), Vector3(0.0, 0.0, 0.4), Color(0.95, 0.75, 0.20))
	kit.box(Vector3(1.3, 1.05, 1.4), Vector3(0.0, 0.55, 2.6), Color(0.25, 0.40, 0.60))
	kit.box(Vector3(9.5, 0.16, 1.5), Vector3(0.0, 0.95, 0.9), Color(0.92, 0.92, 0.94))
	kit.box(Vector3(0.14, 1.5, 1.1), Vector3(0.0, 0.65, 4.15), Color(0.95, 0.75, 0.20))
	kit.box(Vector3(3.0, 0.12, 0.9), Vector3(0.0, 0.25, 4.0), Color(0.92, 0.92, 0.94))
	kit.cylinder(0.16, 5.2, Vector3(-0.85, -1.05, 0.6), Color(0.30, 0.30, 0.33), 8, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(0.16, 5.2, Vector3(0.85, -1.05, 0.6), Color(0.30, 0.30, 0.33), 8, Vector3(PI * 0.5, 0.0, 0.0))
	kit.commit(_seaplane, 0.5, 0.15, false, "Fuselage")
	_plane_prop = Node3D.new()
	_plane_prop.name = "Prop"
	_plane_prop.position = Vector3(0.0, 0.0, -3.55)
	_seaplane.add_child(_plane_prop)
	var pkit: MeshKit = MeshKit.new()
	pkit.box(Vector3(0.18, 2.3, 0.06), Vector3.ZERO, Color(0.20, 0.20, 0.22))
	pkit.commit(_plane_prop, 0.5, 0.0, false, "Blades")
	_update_seaplane(0.0)


## Fly the circuit: circle high, descend, skim the route, climb away.
func _update_seaplane(delta: float) -> void:
	if _seaplane == null or _ferry_a == Vector3.ZERO:
		return
	_plane_t += delta
	if _plane_prop != null:
		_plane_prop.rotation.z += delta * 42.0
	var centre: Vector3 = _ferry_a.lerp(_ferry_b, 0.5)
	var period: float = 105.0
	var u: float = fmod(_plane_t, period) / period
	var pos: Vector3 = centre
	if u < 0.55:
		var ang: float = u / 0.55 * TAU
		pos = centre + Vector3(cos(ang) * 900.0, 175.0 + sin(ang * 2.0) * 12.0, sin(ang) * 900.0)
	elif u < 0.72:
		var v: float = (u - 0.55) / 0.17
		var sm: float = v * v * (3.0 - 2.0 * v)
		var from_p: Vector3 = centre + Vector3(900.0, 175.0, 0.0)
		var to_p: Vector3 = _ferry_a + Vector3(0.0, 1.6, 0.0)
		pos = from_p.lerp(to_p, sm)
	elif u < 0.88:
		var v2: float = (u - 0.72) / 0.16
		pos = _ferry_a.lerp(_ferry_b, v2) + Vector3(0.0, 1.6, 0.0)
	else:
		var v3: float = (u - 0.88) / 0.12
		var sm3: float = v3 * v3 * (3.0 - 2.0 * v3)
		var from_p3: Vector3 = _ferry_b + Vector3(0.0, 1.6, 0.0)
		var to_p3: Vector3 = centre + Vector3(900.0, 175.0, 0.0)
		pos = from_p3.lerp(to_p3, sm3)
	var ahead: Vector3 = pos
	var saved_t: float = _plane_t
	_plane_t = saved_t + 0.35
	var u2: float = fmod(_plane_t, period) / period
	if u2 < 0.55:
		var ang2: float = u2 / 0.55 * TAU
		ahead = centre + Vector3(cos(ang2) * 900.0, 175.0 + sin(ang2 * 2.0) * 12.0, sin(ang2) * 900.0)
	elif u2 < 0.72:
		var w: float = (u2 - 0.55) / 0.17
		var smw: float = w * w * (3.0 - 2.0 * w)
		ahead = (centre + Vector3(900.0, 175.0, 0.0)).lerp(_ferry_a + Vector3(0.0, 1.6, 0.0), smw)
	elif u2 < 0.88:
		ahead = _ferry_a.lerp(_ferry_b, (u2 - 0.72) / 0.16) + Vector3(0.0, 1.6, 0.0)
	else:
		var w3: float = (u2 - 0.88) / 0.12
		var smw3: float = w3 * w3 * (3.0 - 2.0 * w3)
		ahead = (_ferry_b + Vector3(0.0, 1.6, 0.0)).lerp(centre + Vector3(900.0, 175.0, 0.0), smw3)
	_plane_t = saved_t
	var dirv: Vector3 = ahead - pos
	if dirv.length() > 0.01:
		_seaplane.rotation.y = atan2(-dirv.x, -dirv.z)
		_seaplane.rotation.x = clampf(-dirv.y / maxf(dirv.length(), 0.01), -0.35, 0.35)
	_seaplane.position = pos


## A paraglider drifting lazy circles off the beach: rainbow canopy,
## pilot swinging gently beneath on the lines.
func _build_paraglider() -> void:
	if _beach_land == Vector2.ZERO:
		return
	_glider = Node3D.new()
	_glider.name = "Paraglider"
	add_child(_glider)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(4.6, 0.10, 1.35), Vector3.ZERO, Color(0.90, 0.45, 0.20))
	kit.box(Vector3(1.5, 0.09, 1.25), Vector3(-2.2, 0.28, 0.0), Color(0.95, 0.75, 0.25), Vector3(0.0, 0.0, 0.35))
	kit.box(Vector3(1.5, 0.09, 1.25), Vector3(2.2, 0.28, 0.0), Color(0.25, 0.55, 0.85), Vector3(0.0, 0.0, -0.35))
	kit.commit(_glider, 0.6, 0.0, false, "Canopy")
	_glider_pilot = Node3D.new()
	_glider_pilot.name = "Pilot"
	_glider_pilot.position = Vector3(0.0, -3.1, 0.0)
	_glider.add_child(_glider_pilot)
	var pilot: PedMesh = PedMesh.new()
	pilot.setup(Color(0.75, 0.25, 0.20), Color(0.20, 0.22, 0.30), Color(0.72, 0.52, 0.38), Color(0.15, 0.12, 0.10), true, 0, 5153)
	pilot.scale = Vector3(0.9, 0.9, 0.9)
	_glider_pilot.add_child(pilot)
	pilot.animate(0.2, 0.0, true, 0.0, false, false)
	var lkit: MeshKit = MeshKit.new()
	for sx: float in [-1.5, 1.5]:
		lkit.cylinder(0.015, 3.3, Vector3(sx * 0.45, -1.6, 0.0), Color(0.15, 0.15, 0.17), 4, Vector3(0.0, 0.0, sx * 0.28))
	lkit.commit(_glider, 0.6, 0.0, false, "Lines")
	_update_paraglider(0.0)


## Circle the beach headland, banking in, pilot swaying under the wing.
func _update_paraglider(delta: float) -> void:
	if _glider == null or _beach_land == Vector2.ZERO:
		return
	_glider_t += delta
	var centre: Vector3 = Vector3(_beach_land.x, 0.0, _beach_land.y) + Vector3(_beach_dir.x, 0.0, _beach_dir.y) * 70.0
	var ang: float = _glider_t * 0.11
	var pos: Vector3 = centre + Vector3(cos(ang) * 65.0, 52.0 + sin(_glider_t * 0.5) * 3.0, sin(ang) * 65.0)
	_glider.position = pos
	var tangent: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))
	_glider.rotation.y = atan2(-tangent.x, -tangent.z)
	_glider.rotation.z = 0.28
	if _glider_pilot != null:
		_glider_pilot.rotation.z = sin(_glider_t * 0.9) * 0.14
		_glider_pilot.rotation.x = sin(_glider_t * 0.7 + 1.3) * 0.10


## A "living statue" street performer in the plaza: grey paint
## head to toe, one arm raised in greeting, frozen solid — except
## the head, which very slowly turns to watch the square go by.
func _build_statue() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var spot2: Vector2 = Vector2(_pigeon_home.x + 5.5, _pigeon_home.z + 4.5)
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "LivingStatue"
	root.position = Vector3(spot2.x, gy, spot2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.85, 0.55, Vector3(0.0, 0.27, 0.0), Color(0.52, 0.52, 0.54), 10)
	kit.box(Vector3(1.5, 0.14, 1.5), Vector3(0.0, 0.07, 0.0), Color(0.45, 0.45, 0.47))
	kit.commit(root, 0.6, 0.25, true, "Plinth")
	var grey: Color = Color(0.58, 0.58, 0.60)
	var statue: PedMesh = PedMesh.new()
	statue.setup(grey, grey.darkened(0.12), grey.lightened(0.05), grey.darkened(0.2), false, 0, 5154)
	statue.position = Vector3(0.0, 0.55, 0.0)
	statue.rotation.y = 2.4
	root.add_child(statue)
	statue.animate(0.2, 0.0, true, 0.0, false, false)
	var arm_r: Node3D = statue.get_node_or_null("Rig/ArmRight") as Node3D
	if arm_r != null:
		arm_r.rotation.x = -2.35
		arm_r.rotation.z = -0.25
	_statue_head = statue


## He turns in a slow patient sweep on his plinth, back and forth,
## like a music-box figurine watching the square go by.
func _update_statue(delta: float) -> void:
	if _statue_head == null:
		return
	_statue_t += delta
	var ph: float = fmod(_statue_t, 18.0)
	var tri: float = ph / 9.0 if ph < 9.0 else 2.0 - ph / 9.0
	_statue_head.rotation.y = 2.4 + lerpf(-0.6, 0.6, tri)


## A small playground on the sand behind the beach: swing frame with
## two swinging seats, a slide, and a slowly turning roundabout.
func _build_playground() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var centre2: Vector2 = _beach_land - _beach_dir * 32.0
	if WorldData.is_water(centre2):
		centre2 = _beach_land - _beach_dir * 40.0
	if WorldData.is_water(centre2):
		return
	var gy: float = WorldData.driving_surface_height(centre2)
	var root: Node3D = Node3D.new()
	root.name = "Playground"
	root.position = Vector3(centre2.x, gy, centre2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	for sx: float in [-2.6, 2.6]:
		kit.cylinder(0.06, 3.1, Vector3(sx, 1.45, -0.75), Color(0.25, 0.50, 0.75), 8, Vector3(0.28, 0.0, sx * 0.06))
		kit.cylinder(0.06, 3.1, Vector3(sx, 1.45, 0.75), Color(0.25, 0.50, 0.75), 8, Vector3(-0.28, 0.0, sx * 0.06))
	kit.cylinder(0.055, 5.6, Vector3(0.0, 2.95, 0.0), Color(0.85, 0.30, 0.25), 8, Vector3(0.0, 0.0, PI * 0.5))
	kit.commit(root, 0.5, 0.3, true, "Frame")
	for i in range(2):
		var pivot: Node3D = Node3D.new()
		pivot.name = "Swing"
		pivot.position = Vector3(-1.3 + float(i) * 2.6, 2.92, 0.0)
		root.add_child(pivot)
		var skit: MeshKit = MeshKit.new()
		for sx: float in [-0.24, 0.24]:
			skit.cylinder(0.015, 2.05, Vector3(sx, -1.02, 0.0), Color(0.30, 0.30, 0.33), 5)
		skit.box(Vector3(0.62, 0.07, 0.30), Vector3(0.0, -2.08, 0.0), Color(0.15, 0.15, 0.18))
		skit.commit(pivot, 0.5, 0.4, true, "Seat")
		_swings.append({"node": pivot, "phase": float(i) * 2.1, "amp": 0.52 if i == 0 else 0.34})
	var sk2: MeshKit = MeshKit.new()
	sk2.box(Vector3(1.5, 0.15, 1.5), Vector3(5.2, 1.85, 0.0), Color(0.95, 0.65, 0.20))
	sk2.box(Vector3(0.12, 1.8, 0.12), Vector3(4.6, 0.9, -0.6), Color(0.60, 0.60, 0.63))
	sk2.box(Vector3(0.12, 1.8, 0.12), Vector3(4.6, 0.9, 0.6), Color(0.60, 0.60, 0.63))
	sk2.box(Vector3(0.12, 1.8, 0.12), Vector3(5.8, 0.9, -0.6), Color(0.60, 0.60, 0.63))
	sk2.box(Vector3(0.12, 1.8, 0.12), Vector3(5.8, 0.9, 0.6), Color(0.60, 0.60, 0.63))
	sk2.box(Vector3(1.1, 0.10, 3.1), Vector3(5.2, 0.95, 2.15), Color(0.25, 0.55, 0.85), Vector3(-0.50, 0.0, 0.0))
	sk2.commit(root, 0.5, 0.2, true, "Slide")
	_roundabout = Node3D.new()
	_roundabout.name = "Roundabout"
	_roundabout.position = Vector3(-5.4, 0.0, 1.6)
	root.add_child(_roundabout)
	var rkit: MeshKit = MeshKit.new()
	rkit.cylinder(1.35, 0.14, Vector3(0.0, 0.42, 0.0), Color(0.85, 0.30, 0.25), 12)
	rkit.cylinder(0.09, 0.5, Vector3(0.0, 0.2, 0.0), Color(0.40, 0.40, 0.44), 8)
	for i in range(3):
		var a: float = TAU * float(i) / 3.0
		rkit.cylinder(0.035, 0.85, Vector3(cos(a) * 1.05, 0.85, sin(a) * 1.05), Color(0.70, 0.70, 0.73), 6)
	rkit.commit(_roundabout, 0.5, 0.3, true, "Disc")


## Swings arc on their chains; the roundabout turns, unhurried.
func _update_playground(delta: float) -> void:
	if _swings.is_empty():
		return
	_play_t += delta
	for swing_v: Variant in _swings:
		var swingd: Dictionary = swing_v as Dictionary
		var node: Node3D = swingd["node"] as Node3D
		if node == null:
			continue
		node.rotation.x = sin(_play_t * 1.55 + float(swingd["phase"])) * float(swingd["amp"])
	if _roundabout != null:
		_roundabout.rotation.y += delta * 0.45


## A kid flying a diamond kite off the beach: arm up, kite dancing
## on its string over the water's edge breeze.
func _build_kite_flyer() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 3.0 + along * 22.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 6.0 + along * 22.0
	var gy: float = WorldData.driving_surface_height(spot2)
	var flyer: PedMesh = PedMesh.new()
	flyer.setup(Color(0.90, 0.75, 0.20), Color(0.25, 0.45, 0.70), Color(0.78, 0.58, 0.42), Color(0.25, 0.18, 0.12), false, 1, 5155)
	flyer.scale = Vector3(0.72, 0.72, 0.72)
	flyer.position = Vector3(spot2.x, gy, spot2.y)
	flyer.rotation.y = atan2(_beach_dir.x, _beach_dir.y)
	add_child(flyer)
	flyer.animate(0.2, 0.0, true, 0.0, false, false)
	var arm_r: Node3D = flyer.get_node_or_null("Rig/ArmRight") as Node3D
	if arm_r != null:
		arm_r.rotation.x = -1.85
	_kite_tip = flyer.global_position + Vector3(0.35, 1.15, 0.0) + Vector3(_beach_dir.x, 0.0, _beach_dir.y) * 0.4
	_kite = Node3D.new()
	_kite.name = "DiamondKite"
	add_child(_kite)
	var kkit: MeshKit = MeshKit.new()
	kkit.box(Vector3(0.95, 0.72, 0.03), Vector3(0.0, 0.18, 0.0), Color(0.90, 0.30, 0.35), Vector3(0.0, 0.0, PI * 0.25))
	kkit.box(Vector3(0.95, 0.72, 0.03), Vector3(0.0, -0.18, 0.0), Color(0.95, 0.80, 0.25), Vector3(0.0, 0.0, -PI * 0.25))
	for i in range(3):
		kkit.box(Vector3(0.16, 0.05, 0.02), Vector3(0.05 * float(i), -0.62 - float(i) * 0.24, 0.0), Color(0.90, 0.30, 0.35) if i % 2 == 0 else Color(0.25, 0.55, 0.85))
	kkit.commit(_kite, 0.7, 0.0, false, "KiteMesh")
	_kite_string = Node3D.new()
	_kite_string.name = "KiteString"
	add_child(_kite_string)
	var sm := CylinderMesh.new()
	sm.top_radius = 0.008
	sm.bottom_radius = 0.008
	sm.height = 1.0
	sm.radial_segments = 4
	var sinst: MeshInstance3D = MeshInstance3D.new()
	sinst.name = "Strand"
	sinst.mesh = sm
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.85, 0.85, 0.85)
	sinst.material_override = smat
	sinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sinst.rotation.x = PI * 0.5
	_kite_string.add_child(sinst)
	_update_kite_flyer(0.0)


## The kite loops and dips on the breeze; the string follows it home.
func _update_kite_flyer(delta: float) -> void:
	if _kite == null:
		return
	_kite_t += delta
	var base: Vector3 = _kite_tip
	var outv: Vector3 = Vector3(_beach_dir.x, 0.0, _beach_dir.y)
	var pos: Vector3 = base + outv * (15.0 + sin(_kite_t * 0.7) * 2.5)
	pos.y = 13.5 + sin(_kite_t * 1.15) * 1.8 + sin(_kite_t * 2.3) * 0.5
	pos += Vector3(-outv.z, 0.0, outv.x) * sin(_kite_t * 0.9 + 1.2) * 3.0
	_kite.position = pos
	_kite.rotation.y = atan2(outv.x, outv.z) + PI
	_kite.rotation.z = sin(_kite_t * 1.4) * 0.22
	_kite.rotation.x = -0.35 + sin(_kite_t * 1.9) * 0.10
	if _kite_string != null:
		_kite_string.global_position = _kite_tip
		var strand: MeshInstance3D = _kite_string.get_node("Strand") as MeshInstance3D
		if strand != null:
			var len: float = _kite_tip.distance_to(pos)
			_kite_string.look_at(pos, Vector3.UP)
			strand.scale = Vector3(1.0, len, 1.0)
			strand.position = Vector3(0.0, 0.0, -len * 0.5)


## Three sandcastles at the waterline with turrets, moats and tiny
## flags that flicker in the breeze.
func _build_sandcastles() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4242
	for off: float in [-13.0, 0.0, 13.0]:
		var wp2: Vector2 = _beach_land - _beach_dir * 4.0 + along * off + _beach_dir * rng.randf_range(-1.0, 2.0)
		var guard: int = 0
		while WorldData.is_water(wp2) and guard < 3:
			wp2 = wp2 - _beach_dir * 5.0
			guard += 1
		if WorldData.is_water(wp2):
			continue
		var gy: float = WorldData.driving_surface_height(wp2)
		var root: Node3D = Node3D.new()
		root.name = "Sandcastle"
		root.position = Vector3(wp2.x, gy, wp2.y)
		root.rotation.y = rng.randf_range(0.0, TAU)
		add_child(root)
		var sand: Color = Color(0.76, 0.66, 0.47)
		var kit: MeshKit = MeshKit.new()
		kit.cylinder(1.55, 0.16, Vector3(0.0, 0.08, 0.0), Color(0.55, 0.47, 0.34), 12)
		kit.cylinder(0.95, 0.85, Vector3(0.0, 0.55, 0.0), sand, 10)
		kit.cylinder(0.62, 0.55, Vector3(0.0, 1.22, 0.0), sand.darkened(0.05), 10)
		kit.cylinder(0.30, 0.62, Vector3(-0.72, 0.85, 0.35), sand, 8, Vector3.ZERO, 0.02)
		kit.cylinder(0.30, 0.62, Vector3(0.68, 0.78, -0.40), sand, 8, Vector3.ZERO, 0.02)
		kit.commit(root, 0.95, 0.0, true, "Castle")
		var flag: Node3D = Node3D.new()
		flag.name = "Flag"
		flag.position = Vector3(0.0, 1.78, 0.0)
		root.add_child(flag)
		var fkit: MeshKit = MeshKit.new()
		fkit.box(Vector3(0.03, 0.55, 0.03), Vector3(0.0, 0.10, 0.0), Color(0.40, 0.32, 0.20))
		fkit.box(Vector3(0.42, 0.22, 0.02), Vector3(0.22, 0.30, 0.0), Color(0.90, 0.25, 0.20))
		fkit.commit(flag, 0.8, 0.0, false, "FlagMesh")
		_castle_flags.append(flag)


## Castle flags flutter; the castles themselves wait for the tide.
func _update_sandcastles(delta: float) -> void:
	if _castle_flags.is_empty():
		return
	_castle_t += delta
	for flag: Node3D in _castle_flags:
		if flag != null:
			flag.rotation.y = sin(_castle_t * 3.1 + flag.get_index() * 1.7) * 0.5


## A kayaker paddling a lazy ellipse off the longest pier: red hull,
## paddler buried to the waist in the cockpit, double paddle rocking.
func _build_kayaker() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2 or _ferry_a == Vector3.ZERO:
		return
	var pd: Array = _pier_at(pier, 0.92)
	var ppos: Vector2 = pd[0] as Vector2
	var pdir: Vector2 = pd[1] as Vector2
	var c2: Vector2 = ppos + pdir * 30.0
	if not WorldData.is_water(c2):
		var to_shore: Vector2 = (RESPRAY_ANCHOR - Vector2(_ferry_a.x, _ferry_a.z)).normalized()
		c2 = Vector2(_ferry_a.x, _ferry_a.z) + to_shore * -60.0
		if not WorldData.is_water(c2):
			return
	_kayak_centre = Vector3(c2.x, 0.12, c2.y)
	_kayak = Node3D.new()
	_kayak.name = "Kayaker"
	_kayak.position = _kayak_centre
	add_child(_kayak)
	var hull := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.5
	hm.height = 1.0
	hm.radial_segments = 12
	hm.rings = 6
	hull.mesh = hm
	var hull_mat: StandardMaterial3D = StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.82, 0.22, 0.16)
	hull_mat.roughness = 0.35
	hull.material_override = hull_mat
	hull.scale = Vector3(1.15, 0.55, 5.2)
	hull.position = Vector3(0.0, 0.05, 0.0)
	_kayak.add_child(hull)
	var paddler: PedMesh = PedMesh.new()
	paddler.setup(Color(0.20, 0.45, 0.65), Color(0.85, 0.60, 0.20), Color(0.72, 0.52, 0.38), Color(0.20, 0.15, 0.12), false, 2, 5156)
	paddler.position = Vector3(0.0, -0.62, 0.25)
	_kayak.add_child(paddler)
	paddler.animate(0.2, 0.0, true, 0.0, false, false)
	_kayak_paddle = Node3D.new()
	_kayak_paddle.name = "Paddle"
	_kayak_paddle.position = Vector3(0.0, 0.62, -0.15)
	_kayak.add_child(_kayak_paddle)
	var pkit: MeshKit = MeshKit.new()
	pkit.cylinder(0.025, 2.1, Vector3(0.0, 0.0, 0.0), Color(0.30, 0.24, 0.18), 6, Vector3(0.0, 0.0, PI * 0.5))
	pkit.box(Vector3(0.16, 0.42, 0.04), Vector3(-1.12, 0.0, 0.0), Color(0.95, 0.75, 0.20))
	pkit.box(Vector3(0.16, 0.42, 0.04), Vector3(1.12, 0.0, 0.0), Color(0.95, 0.75, 0.20))
	pkit.commit(_kayak_paddle, 0.6, 0.0, false, "PaddleMesh")
	_update_kayaker(0.0)


## Paddle the ellipse; the blade rocks side to side with each stroke.
func _update_kayaker(delta: float) -> void:
	if _kayak == null:
		return
	_kayak_t += delta
	var ang: float = _kayak_t * 0.16
	var pos: Vector3 = _kayak_centre + Vector3(cos(ang) * 38.0, sin(_kayak_t * 1.8) * 0.04, sin(ang) * 26.0)
	_kayak.position = pos
	var tangent: Vector3 = Vector3(-sin(ang) * 38.0, 0.0, cos(ang) * 26.0).normalized()
	_kayak.rotation.y = atan2(-tangent.x, -tangent.z)
	_kayak.rotation.z = sin(_kayak_t * 2.2) * 0.05
	if _kayak_paddle != null:
		_kayak_paddle.rotation.z = sin(_kayak_t * 2.2) * 0.48
		_kayak_paddle.rotation.y = sin(_kayak_t * 2.2 + 0.6) * 0.30


## A container ship crossing far offshore: a long dark hull stacked
## with bright boxes of freight, crawling the horizon line.
func _build_cargo_ship() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	var out_dir: Vector2 = (Vector2(_ferry_a.x, _ferry_a.z) - RESPRAY_ANCHOR).normalized()
	var along: Vector2 = Vector2(-out_dir.y, out_dir.x)
	var mid2: Vector2 = Vector2(_ferry_a.x, _ferry_a.z).lerp(Vector2(_ferry_b.x, _ferry_b.z), 0.5)
	var centre2: Vector2 = mid2 + out_dir * 1700.0
	var half_len: float = 2600.0
	var guard: int = 0
	while guard < 4 and not (WorldData.is_water(centre2 - along * half_len) and WorldData.is_water(centre2 + along * half_len)):
		half_len *= 0.6
		guard += 1
	_cargo_a = Vector3(centre2.x - along.x * half_len, 0.0, centre2.y - along.y * half_len)
	_cargo_b = Vector3(centre2.x + along.x * half_len, 0.0, centre2.y + along.y * half_len)
	_cargo = Node3D.new()
	_cargo.name = "CargoShip"
	add_child(_cargo)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(26.0, 11.0, 185.0), Vector3(0.0, 4.5, 0.0), Color(0.16, 0.14, 0.15))
	kit.box(Vector3(27.0, 3.0, 187.0), Vector3(0.0, 11.0, 0.0), Color(0.45, 0.20, 0.14))
	var box_cols: Array[Color] = [Color(0.70, 0.30, 0.22), Color(0.25, 0.45, 0.70), Color(0.30, 0.60, 0.40), Color(0.80, 0.65, 0.30), Color(0.55, 0.55, 0.58)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 606
	for i in range(22):
		var bz: float = -70.0 + float(i) * 6.4
		var bx: float = rng.randf_range(-8.0, 8.0)
		kit.box(Vector3(12.0, 5.0, 5.6), Vector3(bx, 14.8, bz), box_cols[i % box_cols.size()])
	kit.box(Vector3(20.0, 16.0, 18.0), Vector3(0.0, 18.0, 82.0), Color(0.88, 0.88, 0.90))
	kit.box(Vector3(14.0, 7.0, 10.0), Vector3(0.0, 28.0, 82.0), Color(0.30, 0.32, 0.36))
	kit.cylinder(4.0, 12.0, Vector3(0.0, 26.0, 92.0), Color(0.20, 0.22, 0.26), 10)
	kit.commit(_cargo, 0.7, 0.2, false, "Hull")
	_update_cargo_ship(0.0)


## Crawl the horizon; turn at each end (ships do that, slowly).
func _update_cargo_ship(delta: float) -> void:
	if _cargo == null:
		return
	_cargo_t += delta
	var route: Vector3 = _cargo_b - _cargo_a
	var len: float = route.length()
	if len < 50.0:
		return
	var period: float = len * 2.0 / 11.0
	var u: float = fmod(_cargo_t, period) / period
	var tri: float = u * 2.0
	var f: float = tri if tri < 1.0 else 2.0 - tri
	var dir_sign: float = 1.0 if u < 0.5 else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var pos: Vector3 = _cargo_a + route * f
	pos.y = sin(_cargo_t * 0.5) * 0.6 - 1.0
	_cargo.position = pos
	_cargo.rotation.y = atan2(-travel.x, -travel.z)
	_cargo.rotation.z = sin(_cargo_t * 0.4) * 0.004


## A whale working the bay: mostly a dark back awash in the swell,
## surfacing to breathe in a tall spout, fluke up as it sounds.
func _build_whale() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_whale = Node3D.new()
	_whale.name = "Whale"
	add_child(_whale)
	var body := MeshInstance3D.new()
	var bm := SphereMesh.new()
	bm.radius = 0.5
	bm.height = 1.0
	bm.radial_segments = 14
	bm.rings = 8
	body.mesh = bm
	var body_mat: StandardMaterial3D = StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.22, 0.28, 0.33)
	body_mat.roughness = 0.35
	body.material_override = body_mat
	body.scale = Vector3(4.4, 3.4, 13.0)
	_whale.add_child(body)
	var fin: MeshInstance3D = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.18, 1.1, 1.3)
	fin.mesh = fm
	fin.material_override = body_mat
	fin.position = Vector3(0.0, 1.55, 2.6)
	fin.rotation.x = 0.5
	_whale.add_child(fin)
	_whale_back = Node3D.new()
	_whale_back.name = "Fluke"
	_whale_back.position = Vector3(0.0, 0.4, 6.8)
	_whale.add_child(_whale_back)
	var fluke: MeshInstance3D = MeshInstance3D.new()
	var flm := BoxMesh.new()
	flm.size = Vector3(4.6, 0.16, 1.5)
	fluke.mesh = flm
	fluke.material_override = body_mat
	_whale_back.add_child(fluke)
	var spout_mat: StandardMaterial3D = StandardMaterial3D.new()
	spout_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spout_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spout_mat.albedo_color = Color(0.90, 0.95, 0.98, 0.45)
	spout_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	spout_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_whale_spout = MeshInstance3D.new()
	var sm2 := CylinderMesh.new()
	sm2.top_radius = 1.5
	sm2.bottom_radius = 0.35
	sm2.height = 4.5
	sm2.radial_segments = 10
	sm2.cap_top = false
	_whale_spout.mesh = sm2
	_whale_spout.material_override = spout_mat
	_whale_spout.position = Vector3(0.0, 3.6, -4.6)
	_whale_spout.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_whale_spout.visible = false
	_whale.add_child(_whale_spout)
	_update_whale(0.0)


## Swim the route; breathe and sound on a long cycle.
func _update_whale(delta: float) -> void:
	if _whale == null or _ferry_a == Vector3.ZERO:
		return
	_whale_t += delta
	var route: Vector3 = _ferry_b - _ferry_a
	var len: float = route.length()
	if len < 50.0:
		return
	var period: float = 150.0
	var u: float = fmod(_whale_t, period) / period
	var swim_f: float = fmod(_whale_t * 2.2, len * 2.0) / len
	if swim_f > 1.0:
		swim_f = 2.0 - swim_f
	var dir_sign: float = 1.0 if fmod(_whale_t * 2.2, len * 2.0) < len else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var sidev: Vector3 = Vector3(-travel.z, 0.0, travel.x)
	var pos: Vector3 = _ferry_a + route * swim_f + sidev * -120.0
	var surf_y: float = -1.05
	var pitch: float = 0.0
	var spout_on: bool = false
	var fluke_up: float = 0.0
	if u > 0.68 and u < 0.78:
		var p: float = (u - 0.68) / 0.10
		surf_y += sin(p * PI) * 1.5
		pitch = sin(p * PI * 2.0) * 0.18
		spout_on = p < 0.45
	elif u >= 0.78 and u < 0.88:
		var p2: float = (u - 0.78) / 0.10
		surf_y += sin(p2 * PI) * 0.7
		fluke_up = sin(p2 * PI)
		pitch = -0.22 * sin(p2 * PI)
	pos.y = surf_y + sin(_whale_t * 0.9) * 0.08
	_whale.position = pos
	_whale.rotation.y = atan2(-travel.x, -travel.z)
	_whale.rotation.x = pitch
	if _whale_spout != null:
		_whale_spout.visible = spout_on
		if spout_on:
			var p3: float = (u - 0.68) / 0.10
			var ss: float = 0.6 + p3 * 1.6
			_whale_spout.scale = Vector3(ss, 0.7 + p3 * 0.8, ss)
	if _whale_back != null:
		_whale_back.rotation.x = -fluke_up * 0.9


## Two dolphins porpoising off the ferry route, arcing clear of the
## water in turn like they're racing the boat.
func _build_dolphins() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	var dol_mat: StandardMaterial3D = StandardMaterial3D.new()
	dol_mat.albedo_color = Color(0.45, 0.52, 0.58)
	dol_mat.roughness = 0.4
	for i in range(2):
		var dol: Node3D = Node3D.new()
		dol.name = "Dolphin"
		add_child(dol)
		var body := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.5
		bm.height = 1.0
		bm.radial_segments = 12
		bm.rings = 7
		body.mesh = bm
		body.material_override = dol_mat
		body.scale = Vector3(0.85, 0.8, 3.4)
		dol.add_child(body)
		var dorsal: MeshInstance3D = MeshInstance3D.new()
		var dm := BoxMesh.new()
		dm.size = Vector3(0.08, 0.55, 0.7)
		dorsal.mesh = dm
		dorsal.material_override = dol_mat
		dorsal.position = Vector3(0.0, 0.55, 0.35)
		dorsal.rotation.x = -0.35
		dol.add_child(dorsal)
		var tail: Node3D = Node3D.new()
		tail.name = "Tail"
		tail.position = Vector3(0.0, 0.05, 1.55)
		dol.add_child(tail)
		var fluke: MeshInstance3D = MeshInstance3D.new()
		var flm := BoxMesh.new()
		flm.size = Vector3(1.25, 0.07, 0.5)
		fluke.mesh = flm
		fluke.material_override = dol_mat
		fluke.position = Vector3(0.0, 0.0, 0.28)
		tail.add_child(fluke)
		_dolphins.append({"node": dol, "tail": tail, "phase": float(i) * 1.9})
	_update_dolphins(0.0)


## Porpoise the ellipse off the route: out of the water, arc, back in.
func _update_dolphins(delta: float) -> void:
	if _dolphins.is_empty() or _ferry_a == Vector3.ZERO:
		return
	_dolphin_t += delta
	var centre: Vector3 = _ferry_a.lerp(_ferry_b, 0.45)
	var route: Vector3 = _ferry_b - _ferry_a
	var travel: Vector3 = route.normalized()
	var sidev: Vector3 = Vector3(-travel.z, 0.0, travel.x)
	centre += sidev * -55.0
	for dol_v: Variant in _dolphins:
		var dold: Dictionary = dol_v as Dictionary
		var node: Node3D = dold["node"] as Node3D
		var tail: Node3D = dold["tail"] as Node3D
		if node == null:
			continue
		var phase: float = float(dold["phase"])
		var ang: float = _dolphin_t * 0.35 + phase
		var pos: Vector3 = centre + travel * (cos(ang) * 130.0) + sidev * (sin(ang) * 48.0)
		var hop: float = absf(sin(_dolphin_t * 1.7 + phase * 2.0))
		pos.y = -0.55 + pow(hop, 1.4) * 2.5
		node.position = pos
		var tangent: Vector3 = (-travel * sin(ang) * 130.0 + sidev * cos(ang) * 48.0).normalized()
		node.rotation.y = atan2(-tangent.x, -tangent.z)
		node.rotation.x = cos(_dolphin_t * 1.7 + phase * 2.0) * 0.55 * (1.0 if hop > 0.25 else 0.0)
		if tail != null:
			tail.rotation.x = sin(_dolphin_t * 6.0 + phase) * 0.4


## Three market stalls along the east side of the plaza: striped
## canopies, piles of produce, a vendor each, pennants snapping.
func _build_market_stalls() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var can_cols: Array[Color] = [Color(0.85, 0.30, 0.25), Color(0.25, 0.55, 0.80), Color(0.35, 0.70, 0.40)]
	var goods_cols: Array[Color] = [Color(0.90, 0.55, 0.15), Color(0.80, 0.25, 0.20), Color(0.45, 0.70, 0.30)]
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2468
	for k in range(3):
		var spot2: Vector2 = Vector2(_pigeon_home.x + 11.0, _pigeon_home.z + float(k - 1) * 4.6)
		if WorldData.is_water(spot2):
			continue
		var gy: float = WorldData.driving_surface_height(spot2)
		var root: Node3D = Node3D.new()
		root.name = "MarketStall"
		root.position = Vector3(spot2.x, gy, spot2.y)
		root.rotation.y = -PI * 0.5 + rng.randf_range(-0.15, 0.15)
		add_child(root)
		var kit: MeshKit = MeshKit.new()
		kit.box(Vector3(3.0, 0.95, 1.15), Vector3(0.0, 0.52, 0.35), Color(0.55, 0.42, 0.28))
		kit.box(Vector3(3.1, 0.08, 1.25), Vector3(0.0, 1.03, 0.35), Color(0.72, 0.60, 0.44))
		for sx: float in [-1.42, 1.42]:
			kit.box(Vector3(0.09, 2.35, 0.09), Vector3(sx, 1.17, 0.85), Color(0.40, 0.32, 0.22))
			kit.box(Vector3(0.09, 2.05, 0.09), Vector3(sx, 1.02, -0.45), Color(0.40, 0.32, 0.22))
		kit.box(Vector3(3.3, 0.07, 1.85), Vector3(0.0, 2.28, 0.18), can_cols[k], Vector3(0.16, 0.0, 0.0))
		kit.box(Vector3(3.3, 0.07, 0.34), Vector3(0.0, 2.42, -0.62), Color(0.95, 0.93, 0.88), Vector3(0.16, 0.0, 0.0))
		for i in range(5):
			var gx: float = -1.15 + float(i) * 0.58
			kit.sphere(0.17, Vector3(gx, 1.20, 0.55), goods_cols[k].lightened(rng.randf_range(-0.08, 0.12)), 7, 5)
			kit.sphere(0.15, Vector3(gx + 0.18, 1.20, 0.18), goods_cols[k].darkened(0.15), 7, 5)
		kit.commit(root, 0.7, 0.0, true, "Stall")
		var vendor: PedMesh = PedMesh.new()
		vendor.setup(Color(0.80, 0.45, 0.25) if k == 0 else (Color(0.30, 0.55, 0.70) if k == 1 else Color(0.45, 0.65, 0.35)), Color(0.35, 0.30, 0.28), Color(0.72, 0.52, 0.38), Color(0.25, 0.20, 0.15), k == 1, k, 6000 + k)
		vendor.position = Vector3(0.0, 0.0, -0.55)
		root.add_child(vendor)
		vendor.animate(0.2, 0.0, true, 0.0, false, false)
		var flag: Node3D = Node3D.new()
		flag.name = "Pennant"
		flag.position = Vector3(1.55, 2.42, 0.85)
		root.add_child(flag)
		var fkit: MeshKit = MeshKit.new()
		fkit.box(Vector3(0.55, 0.20, 0.02), Vector3(0.28, 0.0, 0.0), can_cols[k].lightened(0.15))
		fkit.commit(flag, 0.75, 0.0, false, "PennantMesh")
		_stall_flags.append(flag)


## Stall pennants snap in the plaza breeze.
func _update_market_stalls(delta: float) -> void:
	if _stall_flags.is_empty():
		return
	_stall_t += delta
	for flag: Node3D in _stall_flags:
		if flag != null:
			flag.rotation.y = sin(_stall_t * 4.2 + flag.get_index() * 2.1) * 0.45


## A bus stop by Bay Street: shelter, bench, timetable sign — and a
## passenger who's been waiting with the patience of the tide.
func _build_bus_stop() -> void:
	var candidates: Array[Vector2] = [RESPRAY_ANCHOR + Vector2(16.0, -9.0), RESPRAY_ANCHOR + Vector2(-20.0, 14.0), RESPRAY_ANCHOR + Vector2(60.0, 40.0), RESPRAY_ANCHOR + Vector2(-70.0, -50.0)]
	var spot2: Vector2 = Vector2.ZERO
	var found: bool = false
	for cand: Vector2 in candidates:
		if not WorldData.is_water(cand):
			spot2 = cand
			found = true
			break
	if not found:
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "BusStop"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = atan2(RESPRAY_ANCHOR.x - spot2.x, RESPRAY_ANCHOR.y - spot2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	for sx: float in [-1.15, 1.15]:
		kit.cylinder(0.05, 2.3, Vector3(sx, 1.15, -0.55), Color(0.25, 0.45, 0.65), 8)
		kit.cylinder(0.05, 2.3, Vector3(sx, 1.15, 0.55), Color(0.25, 0.45, 0.65), 8)
	kit.box(Vector3(2.7, 0.08, 1.5), Vector3(0.0, 2.32, 0.0), Color(0.25, 0.45, 0.65), Vector3(0.06, 0.0, 0.0))
	kit.box(Vector3(2.5, 0.06, 0.42), Vector3(0.0, 0.52, -0.30), Color(0.65, 0.50, 0.32))
	kit.box(Vector3(2.5, 0.45, 0.05), Vector3(0.0, 0.80, -0.52), Color(0.55, 0.72, 0.85))
	kit.cylinder(0.04, 2.6, Vector3(1.7, 1.3, 0.3), Color(0.30, 0.30, 0.33), 7)
	kit.box(Vector3(0.42, 0.55, 0.05), Vector3(1.7, 2.45, 0.3), Color(0.95, 0.80, 0.20))
	kit.commit(root, 0.5, 0.3, true, "Shelter")
	_bus_waiter = PedMesh.new()
	_bus_waiter.setup(Color(0.35, 0.35, 0.55), Color(0.30, 0.28, 0.25), Color(0.66, 0.48, 0.36), Color(0.15, 0.12, 0.10), false, 3, 5160)
	_bus_waiter.position = Vector3(-0.5, 0.0, -0.1)
	root.add_child(_bus_waiter)
	_bus_waiter.animate(0.2, 0.0, true, 0.0, false, false)


## The passenger shifts weight and watches both ways for the bus.
func _update_bus_stop(delta: float) -> void:
	if _bus_waiter == null:
		return
	_bus_t += delta
	_bus_waiter.rotation.y = sin(_bus_t * 0.4) * 0.5
	_bus_waiter.position.x = -0.5 + sin(_bus_t * 0.9) * 0.04


## Kerbside furniture around Bay Street: red post boxes and a green
## parcel locker, planted wherever the pavement is dry.
func _build_postboxes() -> void:
	var spots: Array[Vector2] = [Vector2(30.0, 18.0), Vector2(-38.0, 22.0), Vector2(55.0, -30.0), Vector2(-15.0, -45.0), Vector2(80.0, 60.0)]
	var made: int = 0
	for off: Vector2 in spots:
		if made >= 4:
			break
		var spot2: Vector2 = RESPRAY_ANCHOR + off
		if WorldData.is_water(spot2):
			continue
		var gy: float = WorldData.driving_surface_height(spot2)
		var root: Node3D = Node3D.new()
		root.name = "PostBox"
		root.position = Vector3(spot2.x, gy, spot2.y)
		root.rotation.y = atan2(off.x, off.y)
		add_child(root)
		var kit: MeshKit = MeshKit.new()
		if made % 2 == 0:
			kit.cylinder(0.26, 1.05, Vector3(0.0, 0.55, 0.0), Color(0.78, 0.14, 0.12), 10)
			kit.sphere(0.27, Vector3(0.0, 1.06, 0.0), Color(0.78, 0.14, 0.12), 10, 5)
			kit.box(Vector3(0.30, 0.05, 0.04), Vector3(0.0, 0.92, -0.26), Color(0.12, 0.12, 0.13))
			kit.box(Vector3(0.20, 0.26, 0.03), Vector3(0.0, 0.62, -0.26), Color(0.92, 0.90, 0.84))
		else:
			kit.box(Vector3(0.62, 1.25, 0.55), Vector3(0.0, 0.64, 0.0), Color(0.18, 0.42, 0.30))
			kit.box(Vector3(0.50, 0.34, 0.04), Vector3(0.0, 0.95, -0.29), Color(0.12, 0.14, 0.15))
			kit.box(Vector3(0.50, 0.34, 0.04), Vector3(0.0, 0.52, -0.29), Color(0.12, 0.14, 0.15))
		kit.commit(root, 0.5, 0.2, true, "Box")
		_postboxes += 1
		made += 1


## Parked bicycles at a rack behind the beach: three bikes leaning
## together, wheels thin discs, frames bright, nobody's watching.
func _build_bicycles() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 16.0 - along * 22.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 22.0 - along * 22.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "BikeRack"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	var frame_cols: Array[Color] = [Color(0.80, 0.25, 0.20), Color(0.20, 0.45, 0.75), Color(0.25, 0.65, 0.40)]
	var rkit: MeshKit = MeshKit.new()
	rkit.cylinder(0.045, 2.6, Vector3(0.0, 0.45, 0.0), Color(0.45, 0.46, 0.49), 8, Vector3(0.0, 0.0, PI * 0.5))
	rkit.commit(root, 0.4, 0.6, true, "Rack")
	for k in range(3):
		var bike: Node3D = Node3D.new()
		bike.name = "Bicycle"
		bike.position = Vector3(-0.8 + float(k) * 0.85, 0.0, 0.12)
		bike.rotation.z = 0.16 - float(k) * 0.05
		bike.rotation.y = PI * 0.5
		root.add_child(bike)
		var kit: MeshKit = MeshKit.new()
		var fc: Color = frame_cols[k]
		for wz: float in [-0.52, 0.52]:
			kit.cylinder(0.34, 0.035, Vector3(0.0, 0.34, wz), Color(0.13, 0.13, 0.14), 12, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(0.07, 0.05, Vector3(0.0, 0.34, wz), Color(0.60, 0.61, 0.64), 8, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.028, 0.95, Vector3(0.0, 0.72, -0.05), fc, 6, Vector3(1.35, 0.0, 0.0))
		kit.cylinder(0.028, 0.80, Vector3(0.0, 0.62, 0.22), fc, 6, Vector3(0.85, 0.0, 0.0))
		kit.cylinder(0.028, 0.62, Vector3(0.0, 0.55, 0.38), fc, 6, Vector3(0.35, 0.0, 0.0))
		kit.cylinder(0.024, 0.46, Vector3(0.0, 0.98, -0.42), Color(0.30, 0.30, 0.33), 6, Vector3(0.0, 0.0, PI * 0.5))
		kit.box(Vector3(0.09, 0.05, 0.30), Vector3(0.0, 0.88, 0.44), Color(0.15, 0.15, 0.17))
		kit.commit(bike, 0.45, 0.4, true, "Bike")
		_bikes += 1


## A second balloon, teal and gold, working the opposite side of the
## bay on a slower orbit — two's company up there.
func _build_balloon2() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_balloon2 = Node3D.new()
	_balloon2.name = "Balloon2"
	add_child(_balloon2)
	var kit: MeshKit = MeshKit.new()
	kit.sphere(6.0, Vector3.ZERO, Color(0.15, 0.55, 0.60), 14, 9)
	kit.sphere(6.06, Vector3(0.0, -0.4, 0.0), Color(0.95, 0.75, 0.25), 14, 9)
	kit.commit(_balloon2, 0.55, 0.0, false, "Envelope")
	var parts: MeshKit = MeshKit.new()
	parts.box(Vector3(2.0, 1.5, 2.0), Vector3(0.0, -8.6, 0.0), Color(0.45, 0.32, 0.20))
	parts.cylinder(0.05, 4.6, Vector3(-0.8, -6.4, 0.0), Color(0.20, 0.20, 0.22), 5, Vector3(0.0, 0.0, 0.18))
	parts.cylinder(0.05, 4.6, Vector3(0.8, -6.4, 0.0), Color(0.20, 0.20, 0.22), 5, Vector3(0.0, 0.0, -0.18))
	parts.commit(_balloon2, 0.7, 0.0, false, "Basket")
	_update_balloon2(0.0)


## The slow way round the far side of the bay.
func _update_balloon2(delta: float) -> void:
	if _balloon2 == null or _ferry_a == Vector3.ZERO:
		return
	_balloon2_t += delta
	var centre: Vector3 = _ferry_a.lerp(_ferry_b, 0.5)
	var ang: float = _balloon2_t * 0.021 + 2.6
	var pos: Vector3 = centre + Vector3(cos(ang) * 730.0, 128.0 + sin(_balloon2_t * 0.3) * 5.0, sin(ang) * 730.0)
	_balloon2.position = pos
	_balloon2.rotation.y = -ang
	_balloon2.rotation.z = sin(_balloon2_t * 0.4) * 0.015


## Three festival kites dancing off the beach on strings from pegs
## in the sand, tails trailing, never quite settling.
func _build_festival_kites() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9090
	var kite_cols: Array[Color] = [Color(0.90, 0.30, 0.35), Color(0.25, 0.60, 0.90), Color(0.95, 0.75, 0.20)]
	for k in range(3):
		var spot2: Vector2 = _beach_land - _beach_dir * 8.0 + along * (-34.0 + float(k) * 21.0)
		if WorldData.is_water(spot2):
			continue
		var gy: float = WorldData.driving_surface_height(spot2)
		var peg := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.035
		pm.bottom_radius = 0.05
		pm.height = 0.55
		pm.radial_segments = 6
		peg.mesh = pm
		var peg_mat: StandardMaterial3D = StandardMaterial3D.new()
		peg_mat.albedo_color = Color(0.55, 0.42, 0.28)
		peg.material_override = peg_mat
		peg.position = Vector3(spot2.x, gy + 0.22, spot2.y)
		peg.rotation.z = 0.25
		add_child(peg)
		var kite: Node3D = Node3D.new()
		kite.name = "FestivalKite"
		add_child(kite)
		var kkit: MeshKit = MeshKit.new()
		kkit.box(Vector3(1.15, 0.85, 0.03), Vector3(0.0, 0.22, 0.0), kite_cols[k], Vector3(0.0, 0.0, PI * 0.25))
		kkit.box(Vector3(1.15, 0.85, 0.03), Vector3(0.0, -0.22, 0.0), kite_cols[k].lightened(0.2), Vector3(0.0, 0.0, -PI * 0.25))
		for i in range(4):
			kkit.box(Vector3(0.20, 0.06, 0.02), Vector3(0.06 * float(i), -0.75 - float(i) * 0.30, 0.0), kite_cols[(k + 1) % 3] if i % 2 == 0 else kite_cols[k])
		kkit.commit(kite, 0.7, 0.0, false, "KiteMesh")
		var pivot: Node3D = Node3D.new()
		pivot.name = "FestString"
		pivot.position = Vector3(spot2.x, gy + 0.45, spot2.y)
		add_child(pivot)
		var sm := CylinderMesh.new()
		sm.top_radius = 0.009
		sm.bottom_radius = 0.009
		sm.height = 1.0
		sm.radial_segments = 4
		var sinst: MeshInstance3D = MeshInstance3D.new()
		sinst.name = "Strand"
		sinst.mesh = sm
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.albedo_color = Color(0.88, 0.88, 0.88)
		sinst.material_override = smat
		sinst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sinst.rotation.x = PI * 0.5
		pivot.add_child(sinst)
		_festkites.append({"kite": kite, "pivot": pivot, "strand": sinst, "anchor": pivot.position, "phase": rng.randf_range(0.0, TAU), "h": 17.0 + float(k) * 4.0})
	_update_festival_kites(0.0)


## Kites loop and sway on their strings; strings follow every move.
func _update_festival_kites(delta: float) -> void:
	if _festkites.is_empty() or _beach_land == Vector2.ZERO:
		return
	_fest_t += delta
	var outv: Vector3 = Vector3(_beach_dir.x, 0.0, _beach_dir.y)
	var sidev: Vector3 = Vector3(-outv.z, 0.0, outv.x)
	for kite_v: Variant in _festkites:
		var kited: Dictionary = kite_v as Dictionary
		var kite: Node3D = kited["kite"] as Node3D
		var pivot: Node3D = kited["pivot"] as Node3D
		var strand: MeshInstance3D = kited["strand"] as MeshInstance3D
		if kite == null or pivot == null:
			continue
		var phase: float = float(kited["phase"])
		var anchor: Vector3 = kited["anchor"] as Vector3
		var pos: Vector3 = anchor + outv * (17.0 + sin(_fest_t * 0.8 + phase) * 3.0) + sidev * sin(_fest_t * 1.05 + phase * 2.0) * 4.0
		pos.y = anchor.y + float(kited["h"]) + sin(_fest_t * 1.4 + phase) * 2.0
		kite.position = pos
		kite.rotation.y = atan2(outv.x, outv.z) + PI
		kite.rotation.z = sin(_fest_t * 1.7 + phase) * 0.3
		kite.rotation.x = -0.3 + sin(_fest_t * 2.1 + phase) * 0.12
		pivot.look_at(pos, Vector3.UP)
		if strand != null:
			var len: float = anchor.distance_to(pos)
			strand.scale = Vector3(1.0, len, 1.0)
			strand.position = Vector3(0.0, 0.0, -len * 0.5)


## One beach umbrella with a mind of its own: every half minute a
## gust catches it and flips the canopy inside-out before it settles.
func _build_gusty_umbrella() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 5.0 - along * 11.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 9.0 - along * 11.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "GustyUmbrella"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.035, 2.2, Vector3(0.0, 1.1, 0.0), Color(0.80, 0.80, 0.83), 7, Vector3(0.10, 0.0, 0.06))
	kit.commit(root, 0.5, 0.3, true, "Pole")
	_gust_canopy = Node3D.new()
	_gust_canopy.name = "Canopy"
	_gust_canopy.position = Vector3(0.10, 2.18, 0.0)
	root.add_child(_gust_canopy)
	var ckit: MeshKit = MeshKit.new()
	ckit.cylinder(1.25, 0.5, Vector3(0.0, 0.16, 0.0), Color(0.92, 0.30, 0.28), 9, Vector3.ZERO, 0.05)
	ckit.cylinder(0.06, 0.30, Vector3(0.0, 0.48, 0.0), Color(0.85, 0.85, 0.88), 6)
	ckit.commit(_gust_canopy, 0.7, 0.0, true, "CanopyMesh")


## The gust cycle: calm, then *whump* — canopy inverted, then shakes back.
func _update_gusty_umbrella(delta: float) -> void:
	if _gust_canopy == null:
		return
	_gust_t += delta
	var cyc: float = fmod(_gust_t, 35.0)
	var flip: float = 0.0
	if cyc < 1.5:
		var pr: float = cyc / 1.5
		flip = sin(pr * PI) * 2.5 * (1.0 - pr * 0.25)
	_gust_canopy.rotation.x = flip
	_gust_canopy.rotation.z = sin(_gust_t * 0.8) * 0.015


## Sand crabs working the waterline: freeze, sideways dart, freeze —
## the busy little rhythm of the tideline, three abreast.
func _build_crabs() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1357
	for i in range(3):
		var crab: Node3D = Node3D.new()
		crab.name = "SandCrab"
		add_child(crab)
		var kit: MeshKit = MeshKit.new()
		kit.sphere(0.16, Vector3.ZERO, Color(0.78, 0.38, 0.20), 8, 5)
		kit.sphere(0.09, Vector3(-0.20, 0.02, -0.10), Color(0.85, 0.45, 0.25), 7, 4)
		kit.sphere(0.09, Vector3(0.20, 0.02, -0.10), Color(0.85, 0.45, 0.25), 7, 4)
		for sx: float in [-1.0, 1.0]:
			for li in range(3):
				kit.box(Vector3(0.16, 0.025, 0.03), Vector3(sx * 0.22, -0.05, -0.08 + float(li) * 0.09), Color(0.65, 0.30, 0.16), Vector3(0.0, 0.0, sx * 0.5))
		kit.commit(crab, 0.7, 0.0, false, "CrabMesh")
		crab.scale = Vector3(1.3, 0.55, 1.0)
		var start2: Vector2 = _beach_land + _beach_dir * 3.0 + along * (-18.0 + float(i) * 15.0)
		_crabs.append({"node": crab, "pos2": start2, "along_off": -18.0 + float(i) * 15.0, "timer": rng.randf_range(0.5, 2.0), "darting": false, "from": Vector2.ZERO, "to": Vector2.ZERO, "dart_t": 0.0, "phase": rng.randf_range(0.0, TAU)})


## Crabs freeze, then scuttle sideways along the shore, then freeze.
func _update_crabs(delta: float) -> void:
	if _crabs.is_empty() or _beach_land == Vector2.ZERO:
		return
	_crab_t += delta
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	for crab_v: Variant in _crabs:
		var crabd: Dictionary = crab_v as Dictionary
		var node: Node3D = crabd["node"] as Node3D
		if node == null:
			continue
		var timer: float = float(crabd["timer"]) - delta
		var off: float = float(crabd["along_off"])
		var p2: Vector2 = crabd["pos2"] as Vector2
		if bool(crabd["darting"]):
			var dt: float = float(crabd["dart_t"]) + delta / 0.38
			var from_p: Vector2 = crabd["from"] as Vector2
			var to_p: Vector2 = crabd["to"] as Vector2
			p2 = from_p.lerp(to_p, clampf(dt, 0.0, 1.0))
			off = clampf(off + (to_p - from_p).dot(along), -34.0, 34.0)
			crabd["dart_t"] = dt
			if dt >= 1.0:
				crabd["darting"] = false
				crabd["timer"] = 0.8 + fmod(float(crabd["phase"]) * 7.0 + _crab_t, 2.2)
		else:
			if timer <= 0.0:
				var dirn: float = 1.0 if sin(_crab_t * 0.7 + float(crabd["phase"])) > 0.0 else -1.0
				var dist: float = 1.2 + fmod(absf(float(crabd["phase"])) * 3.1, 1.6)
				crabd["from"] = p2
				crabd["to"] = p2 + along * dirn * dist
				crabd["darting"] = true
				crabd["dart_t"] = 0.0
			else:
				crabd["timer"] = timer
		crabd["pos2"] = p2
		crabd["along_off"] = off
		var gy: float = WorldData.driving_surface_height(p2)
		node.position = Vector3(p2.x, gy + 0.09, p2.y)
		node.rotation.y = atan2(_beach_dir.x, _beach_dir.y)
		node.rotation.z = sin(_crab_t * 22.0 + float(crabd["phase"])) * (0.06 if bool(crabd["darting"]) else 0.0)


## A dog walker doing the plaza loop with her small dog trotting on
## the leash behind — same circuit, every morning, rain or shine.
func _build_dog_walker() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	for sc: float in [1.0, 0.7, 0.45]:
		var ok_all: bool = true
		for ai in range(8):
			var ang: float = TAU * float(ai) / 8.0
			var tp: Vector2 = Vector2(_pigeon_home.x + cos(ang) * 16.0 * sc, _pigeon_home.z + sin(ang) * 11.0 * sc)
			if WorldData.is_water(tp):
				ok_all = false
				break
		if ok_all:
			_walker_rx = 16.0 * sc
			_walker_rz = 11.0 * sc
			break
	_walker = PedMesh.new()
	_walker.setup(Color(0.65, 0.30, 0.55), Color(0.25, 0.25, 0.30), Color(0.74, 0.54, 0.40), Color(0.40, 0.22, 0.12), true, 2, 5162)
	add_child(_walker)
	_walker_dog = Node3D.new()
	_walker_dog.name = "Dog"
	add_child(_walker_dog)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(0.24, 0.26, 0.55), Vector3(0.0, 0.34, 0.0), Color(0.78, 0.62, 0.40))
	kit.box(Vector3(0.22, 0.22, 0.26), Vector3(0.0, 0.46, -0.38), Color(0.78, 0.62, 0.40))
	kit.box(Vector3(0.07, 0.14, 0.05), Vector3(-0.10, 0.62, -0.34), Color(0.55, 0.42, 0.26))
	kit.box(Vector3(0.07, 0.14, 0.05), Vector3(0.10, 0.62, -0.34), Color(0.55, 0.42, 0.26))
	kit.box(Vector3(0.26, 0.07, 0.10), Vector3(0.0, 0.48, -0.30), Color(0.80, 0.20, 0.18))
	for lx: float in [-0.08, 0.08]:
		for lz: float in [-0.18, 0.18]:
			kit.cylinder(0.028, 0.30, Vector3(lx, 0.15, lz), Color(0.70, 0.55, 0.36), 5)
	kit.commit(_walker_dog, 0.85, 0.0, true, "DogMesh")
	_dog_tail = Node3D.new()
	_dog_tail.name = "Tail"
	_dog_tail.position = Vector3(0.0, 0.42, 0.28)
	_walker_dog.add_child(_dog_tail)
	var tkit: MeshKit = MeshKit.new()
	tkit.cylinder(0.022, 0.26, Vector3(0.0, 0.10, 0.08), Color(0.70, 0.55, 0.36), 5, Vector3(0.7, 0.0, 0.0))
	tkit.commit(_dog_tail, 0.85, 0.0, false, "TailMesh")
	_leash_pivot = Node3D.new()
	_leash_pivot.name = "Leash"
	add_child(_leash_pivot)
	var sm := CylinderMesh.new()
	sm.top_radius = 0.010
	sm.bottom_radius = 0.010
	sm.height = 1.0
	sm.radial_segments = 4
	_leash_strand = MeshInstance3D.new()
	_leash_strand.name = "Strand"
	_leash_strand.mesh = sm
	var smat: StandardMaterial3D = StandardMaterial3D.new()
	smat.albedo_color = Color(0.75, 0.20, 0.18)
	_leash_strand.material_override = smat
	_leash_strand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_leash_strand.rotation.x = PI * 0.5
	_leash_pivot.add_child(_leash_strand)
	_update_dog_walker(0.0)


## Walk the loop; the dog trots a lag behind, tail wagging, leash taut.
func _update_dog_walker(delta: float) -> void:
	if _walker == null or _pigeon_home == Vector3.ZERO:
		return
	_walker_t += delta
	_walker.animate(delta, 1.6, false, 0.0, false, false)
	var ang: float = _walker_t * 0.14
	var pos2: Vector2 = Vector2(_pigeon_home.x + cos(ang) * _walker_rx, _pigeon_home.z + sin(ang) * _walker_rz)
	var gy: float = WorldData.driving_surface_height(pos2)
	_walker.position = Vector3(pos2.x, gy, pos2.y)
	var tangent: Vector3 = Vector3(-sin(ang) * _walker_rx, 0.0, cos(ang) * _walker_rz).normalized()
	_walker.rotation.y = atan2(-tangent.x, -tangent.z)
	if _walker_dog != null:
		var dang: float = ang - 0.30
		var dpos2: Vector2 = Vector2(_pigeon_home.x + cos(dang) * (_walker_rx + 0.4), _pigeon_home.z + sin(dang) * (_walker_rz + 0.4))
		var dgy: float = WorldData.driving_surface_height(dpos2)
		var dtan: Vector3 = Vector3(-sin(dang) * _walker_rx, 0.0, cos(dang) * _walker_rz).normalized()
		_walker_dog.position = Vector3(dpos2.x, dgy + absf(sin(_walker_t * 9.0)) * 0.03, dpos2.y)
		_walker_dog.rotation.y = atan2(-dtan.x, -dtan.z)
	if _dog_tail != null:
		_dog_tail.rotation.y = sin(_walker_t * 10.0) * 0.55
	if _leash_pivot != null and _leash_strand != null and _walker_dog != null:
		var hand: Vector3 = _walker.position + Vector3(0.32, 0.95, 0.0)
		var neck: Vector3 = _walker_dog.position + Vector3(0.0, 0.48, 0.0)
		_leash_pivot.global_position = hand
		_leash_pivot.look_at(neck, Vector3.UP)
		var llen: float = hand.distance_to(neck)
		_leash_strand.scale = Vector3(1.0, llen, 1.0)
		_leash_strand.position = Vector3(0.0, 0.0, -llen * 0.5)


## Dawn tai chi in the plaza corner: four neighbours in a circle,
## arms rising and falling together in the slow form.
func _build_taichi() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var centre2: Vector2 = Vector2(_pigeon_home.x - 10.0, _pigeon_home.z + 6.0)
	if WorldData.is_water(centre2):
		return
	var cols: Array[Color] = [Color(0.88, 0.86, 0.80), Color(0.70, 0.75, 0.65), Color(0.85, 0.75, 0.60), Color(0.75, 0.70, 0.72)]
	for i in range(4):
		var ang: float = TAU * float(i) / 4.0 + 0.4
		var p2: Vector2 = centre2 + Vector2(cos(ang) * 2.3, sin(ang) * 2.3)
		var gy: float = WorldData.driving_surface_height(p2)
		var ped: PedMesh = PedMesh.new()
		ped.setup(cols[i], Color(0.40, 0.38, 0.35), Color(0.72, 0.52, 0.38), Color(0.30, 0.25, 0.20), i % 2 == 0, i, 5170 + i)
		ped.position = Vector3(p2.x, gy, p2.y)
		ped.rotation.y = atan2(-(centre2.x - p2.x), -(centre2.y - p2.y))
		add_child(ped)
		ped.animate(0.2, 0.0, true, 0.0, false, false)
		var arml: Node3D = ped.get_node_or_null("Rig/ArmLeft") as Node3D
		var armr: Node3D = ped.get_node_or_null("Rig/ArmRight") as Node3D
		_taichi_arms.append({"l": arml, "r": armr, "phase": float(i) * 0.35})


## Breathe in, arms rise; breathe out, arms sink — together.
func _update_taichi(delta: float) -> void:
	if _taichi_arms.is_empty():
		return
	_taichi_t += delta
	for arm_v: Variant in _taichi_arms:
		var armd: Dictionary = arm_v as Dictionary
		var phase: float = float(armd["phase"])
		var lift: float = 0.55 + sin(_taichi_t * 0.55 + phase) * 0.45
		var arml: Node3D = armd["l"] as Node3D
		var armr: Node3D = armd["r"] as Node3D
		if arml != null:
			arml.rotation.x = -lift
		if armr != null:
			armr.rotation.x = -lift * 0.85 - 0.15


## A distant yacht regatta far off the bay: three little white sails
## tacking back and forth together, foam-white on the horizon.
func _build_regatta() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	var out_dir: Vector2 = (Vector2(_ferry_a.x, _ferry_a.z) - RESPRAY_ANCHOR).normalized()
	var mid2: Vector2 = Vector2(_ferry_a.x, _ferry_a.z).lerp(Vector2(_ferry_b.x, _ferry_b.z), 0.5)
	_regatta_centre = Vector3(mid2.x, 0.15, mid2.y) + Vector3(out_dir.x, 0.0, out_dir.y) * 950.0
	var sail_cols: Array[Color] = [Color(0.95, 0.95, 0.93), Color(0.92, 0.88, 0.80), Color(0.96, 0.96, 0.94)]
	for i in range(3):
		var boat: Node3D = Node3D.new()
		boat.name = "RegattaBoat"
		add_child(boat)
		var kit: MeshKit = MeshKit.new()
		kit.box(Vector3(1.7, 0.85, 6.0), Vector3(0.0, 0.5, 0.0), sail_cols[i].darkened(0.25))
		kit.cylinder(0.06, 6.2, Vector3(0.0, 3.6, 0.3), Color(0.35, 0.35, 0.38), 6)
		kit.commit(boat, 0.6, 0.05, false, "Hull")
		var verts: PackedVector3Array = PackedVector3Array([Vector3(0.0, 1.0, 0.3), Vector3(0.05, 6.4, 0.3), Vector3(0.05, 1.1, 3.1)])
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3(1, 0, 0), Vector3(1, 0, 0), Vector3(1, 0, 0)])
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var sail_mat: StandardMaterial3D = StandardMaterial3D.new()
		sail_mat.albedo_color = sail_cols[i]
		sail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		sail_mat.roughness = 0.7
		var sail: MeshInstance3D = MeshInstance3D.new()
		sail.mesh = am
		sail.material_override = sail_mat
		sail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		boat.add_child(sail)
		_regatta.append({"node": boat, "phase": float(i) * 2.1, "off": float(i - 1) * 150.0})
	_update_regatta(0.0)


## Tack the little fleet up and down the line, heels heeling.
func _update_regatta(delta: float) -> void:
	if _regatta.is_empty() or _ferry_a == Vector3.ZERO:
		return
	_regatta_t += delta
	var out_dir: Vector2 = (Vector2(_ferry_a.x, _ferry_a.z) - RESPRAY_ANCHOR).normalized()
	var along: Vector2 = Vector2(-out_dir.y, out_dir.x)
	var along3: Vector3 = Vector3(along.x, 0.0, along.y)
	var out3: Vector3 = Vector3(out_dir.x, 0.0, out_dir.y)
	for boat_v: Variant in _regatta:
		var boatd: Dictionary = boat_v as Dictionary
		var node: Node3D = boatd["node"] as Node3D
		if node == null:
			continue
		var phase: float = float(boatd["phase"])
		var f: float = sin(_regatta_t * 0.045 + phase)
		var pos: Vector3 = _regatta_centre + along3 * (f * 320.0 + float(boatd["off"])) + out3 * (sin(_regatta_t * 0.2 + phase) * 55.0)
		pos.y = 0.15 + sin(_regatta_t * 1.2 + phase) * 0.08
		node.position = pos
		var d_sign: float = 1.0 if cos(_regatta_t * 0.045 + phase) >= 0.0 else -1.0
		var tangent: Vector3 = along3 * d_sign
		node.rotation.y = atan2(-tangent.x, -tangent.z)
		node.rotation.z = 0.14 * d_sign


## A windsock on the open ground west of town: orange bands swinging
## with the breeze, lifting when the gusts come through.
func _build_windsock() -> void:
	var spot2: Vector2 = Vector2.ZERO
	var found: bool = false
	for off: Vector2 in [Vector2(-210.0, 150.0), Vector2(-160.0, -190.0), Vector2(240.0, -140.0), Vector2(-330.0, -60.0)]:
		var cand: Vector2 = RESPRAY_ANCHOR + off
		if not WorldData.is_water(cand):
			spot2 = cand
			found = true
			break
	if not found:
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "Windsock"
	root.position = Vector3(spot2.x, gy, spot2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.055, 5.4, Vector3(0.0, 2.7, 0.0), Color(0.62, 0.63, 0.66), 8)
	kit.cylinder(0.5, 0.18, Vector3(0.0, 0.09, 0.0), Color(0.45, 0.46, 0.49), 10)
	kit.commit(root, 0.45, 0.5, true, "Pole")
	_sock_pivot = Node3D.new()
	_sock_pivot.name = "SockPivot"
	_sock_pivot.position = Vector3(0.0, 5.25, 0.0)
	root.add_child(_sock_pivot)
	_sock_cone = Node3D.new()
	_sock_cone.name = "Sock"
	_sock_pivot.add_child(_sock_cone)
	var skit: MeshKit = MeshKit.new()
	skit.cylinder(0.28, 0.95, Vector3(0.62, 0.0, 0.0), Color(0.95, 0.45, 0.12), 9, Vector3(0.0, 0.0, -PI * 0.5))
	skit.cylinder(0.17, 0.95, Vector3(1.55, 0.0, 0.0), Color(0.95, 0.93, 0.88), 9, Vector3(0.0, 0.0, -PI * 0.5))
	skit.commit(_sock_cone, 0.7, 0.0, false, "SockMesh")


## Swing the sock around the compass on the wandering breeze.
func _update_windsock(delta: float) -> void:
	if _sock_pivot == null:
		return
	_sock_t += delta
	_sock_pivot.rotation.y = 0.9 + sin(_sock_t * 0.07) * 0.55 + sin(_sock_t * 0.23) * 0.22
	if _sock_cone != null:
		var gust: float = 0.5 + 0.5 * sin(_sock_t * 0.85) * sin(_sock_t * 0.31 + 1.0)
		_sock_cone.rotation.z = lerpf(-0.42, -0.04, gust)


## A little wooden rowboat tied up by the longest pier, bobbing at
## its mooring with oars shipped inside.
func _build_rowboat() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2:
		return
	var end_pt: Vector2 = pier[pier.size() - 1]
	var prev_pt: Vector2 = pier[pier.size() - 2]
	var outward: Vector2 = (end_pt - prev_pt).normalized()
	var sidev: Vector2 = Vector2(-outward.y, outward.x)
	var spot2: Vector2 = end_pt + sidev * 5.0 + outward * 2.0
	if not WorldData.is_water(spot2):
		spot2 = end_pt - sidev * 5.0 + outward * 2.0
	if not WorldData.is_water(spot2):
		return
	_rowboat = Node3D.new()
	_rowboat.name = "Rowboat"
	_rowboat.position = Vector3(spot2.x, 0.08, spot2.y)
	_rowboat.rotation.y = atan2(-outward.x, -outward.y)
	add_child(_rowboat)
	var hull := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.5
	hm.height = 1.0
	hm.radial_segments = 12
	hm.rings = 6
	hull.mesh = hm
	var hull_mat: StandardMaterial3D = StandardMaterial3D.new()
	hull_mat.albedo_color = Color(0.45, 0.30, 0.17)
	hull_mat.roughness = 0.8
	hull.material_override = hull_mat
	hull.scale = Vector3(1.7, 0.75, 5.4)
	hull.position = Vector3(0.0, 0.12, 0.0)
	_rowboat.add_child(hull)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(1.25, 0.09, 0.38), Vector3(0.0, 0.42, -0.7), Color(0.60, 0.44, 0.26))
	kit.box(Vector3(1.05, 0.09, 0.34), Vector3(0.0, 0.40, 0.85), Color(0.60, 0.44, 0.26))
	kit.cylinder(0.03, 2.6, Vector3(0.30, 0.38, 0.1), Color(0.55, 0.40, 0.24), 6, Vector3(PI * 0.42, 0.0, 0.35))
	kit.cylinder(0.03, 2.6, Vector3(-0.30, 0.38, 0.1), Color(0.55, 0.40, 0.24), 6, Vector3(PI * 0.42, 0.0, -0.35))
	kit.commit(_rowboat, 0.8, 0.0, true, "Fittings")
	_update_rowboat(0.0)


## Bob and slew gently at the mooring rope's end.
func _update_rowboat(delta: float) -> void:
	if _rowboat == null:
		return
	_rowboat_t += delta
	_rowboat.position.y = 0.08 + sin(_rowboat_t * 1.6) * 0.09
	_rowboat.rotation.x = sin(_rowboat_t * 1.25) * 0.025
	_rowboat.rotation.z = cos(_rowboat_t * 1.05) * 0.03


## Two pelicans holding court on pier posts: huge white bodies,
## long orange bills, heads turning slow as harbour masters.
func _build_pelicans() -> void:
	var pier: PackedVector2Array = _longest_pier()
	if pier.size() < 2:
		return
	var post_kit: MeshKit = MeshKit.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5757
	for frac: float in [0.50, 0.78]:
		var pd: Array = _pier_at(pier, frac)
		var centre: Vector2 = pd[0] as Vector2
		var dirv: Vector2 = pd[1] as Vector2
		var nrm: Vector2 = Vector2(-dirv.y, dirv.x)
		var pos2: Vector2 = centre - nrm * 1.3
		var gy: float = WorldData.driving_surface_height(pos2)
		post_kit.cylinder(0.10, 1.05, Vector3(pos2.x, gy + 0.52, pos2.y), Color(0.32, 0.24, 0.16), 8)
		var root: Node3D = Node3D.new()
		root.name = "Pelican"
		root.position = Vector3(pos2.x, gy + 1.05, pos2.y)
		root.rotation.y = rng.randf_range(0.0, TAU)
		root.scale = Vector3(1.15, 1.0, 1.35)
		add_child(root)
		var legs: MeshKit = MeshKit.new()
		legs.cylinder(0.022, 0.30, Vector3(-0.09, 0.15, 0.0), Color(0.80, 0.55, 0.30), 5)
		legs.cylinder(0.022, 0.30, Vector3(0.09, 0.15, 0.0), Color(0.80, 0.55, 0.30), 5)
		legs.commit(root, 0.7, 0.0, false, "Legs")
		var kit: MeshKit = MeshKit.new()
		kit.sphere(0.34, Vector3(0.0, 0.48, 0.05), Color(0.94, 0.93, 0.90), 10, 7)
		kit.box(Vector3(0.30, 0.10, 0.34), Vector3(0.0, 0.52, 0.42), Color(0.70, 0.70, 0.73), Vector3(0.4, 0.0, 0.0))
		kit.box(Vector3(0.08, 0.30, 0.42), Vector3(-0.30, 0.52, 0.10), Color(0.80, 0.80, 0.82), Vector3(0.15, 0.0, 0.25))
		kit.box(Vector3(0.08, 0.30, 0.42), Vector3(0.30, 0.52, 0.10), Color(0.80, 0.80, 0.82), Vector3(0.15, 0.0, -0.25))
		kit.commit(root, 0.8, 0.0, true, "Body")
		var head: Node3D = Node3D.new()
		head.name = "Head"
		head.position = Vector3(0.0, 0.72, -0.22)
		root.add_child(head)
		var hkit: MeshKit = MeshKit.new()
		hkit.sphere(0.17, Vector3(0.0, 0.10, -0.05), Color(0.96, 0.95, 0.92), 9, 6)
		hkit.cylinder(0.050, 0.62, Vector3(0.0, -0.02, -0.42), Color(0.92, 0.55, 0.14), 7, Vector3(-1.42, 0.0, 0.0), 0.012)
		hkit.box(Vector3(0.10, 0.15, 0.42), Vector3(0.0, -0.16, -0.30), Color(0.95, 0.65, 0.35), Vector3(0.25, 0.0, 0.0))
		hkit.commit(head, 0.75, 0.0, true, "HeadMesh")
		_pelican_heads.append({"node": head, "phase": rng.randf_range(0.0, TAU)})
	post_kit.commit(self, 0.85, 0.0, true, "PelicanPosts")


## Pelican heads swivel, then dip the great bill now and then.
func _update_pelicans(delta: float) -> void:
	if _pelican_heads.is_empty():
		return
	_pelican_t += delta
	for head_v: Variant in _pelican_heads:
		var headd: Dictionary = head_v as Dictionary
		var node: Node3D = headd["node"] as Node3D
		if node == null:
			continue
		var phase: float = float(headd["phase"])
		node.rotation.y = sin(_pelican_t * 0.30 + phase) * 0.55
		var dip: float = pow(maxf(sin(_pelican_t * 0.45 + phase * 2.0), 0.0), 3.0)
		node.rotation.x = dip * 0.45


## The lighthouse keeper's cottage: whitewash, slate roof, one warm
## window left burning through the night watches.
func _build_keeper_cottage() -> void:
	if _lighthouse_pos == Vector2.ZERO:
		return
	var spot2: Vector2 = Vector2.ZERO
	var found: bool = false
	for off: Vector2 in [Vector2(11.0, 5.0), Vector2(-9.0, 7.0), Vector2(6.0, -11.0), Vector2(-12.0, -6.0)]:
		var cand: Vector2 = _lighthouse_pos + off
		if not WorldData.is_water(cand):
			spot2 = cand
			found = true
			break
	if not found:
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	_cottage = Node3D.new()
	_cottage.name = "KeepersCottage"
	_cottage.position = Vector3(spot2.x, gy, spot2.y)
	_cottage.rotation.y = atan2(_lighthouse_pos.x - spot2.x, _lighthouse_pos.y - spot2.y)
	add_child(_cottage)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(5.2, 2.7, 3.8), Vector3(0.0, 1.35, 0.0), Color(0.90, 0.88, 0.82))
	kit.prism(Vector3(5.8, 1.7, 4.4), Vector3(0.0, 3.5, 0.0), Color(0.30, 0.32, 0.38))
	kit.box(Vector3(0.55, 1.3, 0.55), Vector3(1.6, 4.1, 0.0), Color(0.62, 0.58, 0.54))
	kit.box(Vector3(0.95, 1.9, 0.08), Vector3(-1.2, 0.95, 1.92), Color(0.16, 0.30, 0.24))
	kit.box(Vector3(0.95, 0.28, 0.55), Vector3(-1.2, 0.10, 2.25), Color(0.55, 0.52, 0.48))
	kit.commit(_cottage, 0.8, 0.0, true, "Cottage")
	var win_mat: StandardMaterial3D = MeshKit.glow_material(Color(1.0, 0.78, 0.42), 1.8)
	for wx: float in [1.35, -2.0]:
		var win := MeshInstance3D.new()
		var wm := BoxMesh.new()
		wm.size = Vector3(0.80, 0.95, 0.06)
		win.mesh = wm
		win.material_override = win_mat
		win.position = Vector3(wx, 1.55, 1.93)
		win.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cottage.add_child(win)


## A rocky breakwater reaching into the bay off the south beach,
## cormorants drying their wings on the stones.
func _build_breakwater() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var origin2: Vector2 = _beach_land + _beach_dir * 9.0 + along * 38.0
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1717
	var rock_mat: StandardMaterial3D = MeshKit.vertex_material(0.9, 0.0)
	for i in range(9):
		var rp: Vector2 = origin2 + _beach_dir * float(i) * 3.4 + along * rng.randf_range(-0.8, 0.8)
		var rock := MeshInstance3D.new()
		var rm := SphereMesh.new()
		rm.radius = 0.5
		rm.height = 1.0
		rm.radial_segments = 8
		rm.rings = 5
		rock.mesh = rm
		var rcol: Color = Color(0.38, 0.37, 0.36).lerp(Color(0.28, 0.28, 0.27), rng.randf())
		var rmat: StandardMaterial3D = rock_mat.duplicate() as StandardMaterial3D
		rmat.albedo_color = rcol
		rock.material_override = rmat
		var rs: float = rng.randf_range(2.2, 3.6)
		rock.scale = Vector3(rs, rs * rng.randf_range(0.55, 0.8), rs * rng.randf_range(0.8, 1.1))
		rock.position = Vector3(rp.x, rng.randf_range(-0.15, 0.35), rp.y)
		rock.rotation.y = rng.randf_range(0.0, TAU)
		add_child(rock)
		if i == 3 or i == 6:
			var bird: Node3D = Node3D.new()
			bird.name = "Cormorant"
			bird.position = Vector3(rp.x, rock.position.y + rs * 0.62, rp.y)
			bird.rotation.y = rng.randf_range(0.0, TAU)
			add_child(bird)
			var dark: Color = Color(0.10, 0.10, 0.11)
			var kit: MeshKit = MeshKit.new()
			kit.sphere(0.20, Vector3(0.0, 0.22, 0.05), dark, 8, 6)
			kit.sphere(0.09, Vector3(0.0, 0.48, -0.14), dark, 7, 5)
			kit.cylinder(0.016, 0.22, Vector3(0.0, 0.46, -0.26), Color(0.15, 0.13, 0.10), 5, Vector3(-1.3, 0.0, 0.0), 0.004)
			kit.commit(bird, 0.6, 0.05, true, "Body")
			var wl: Node3D = Node3D.new()
			wl.position = Vector3(-0.16, 0.30, 0.08)
			bird.add_child(wl)
			var wkit: MeshKit = MeshKit.new()
			wkit.box(Vector3(0.62, 0.03, 0.26), Vector3(-0.32, 0.0, 0.02), dark)
			wkit.commit(wl, 0.7, 0.0, false, "WingL")
			var wr: Node3D = Node3D.new()
			wr.position = Vector3(0.16, 0.30, 0.08)
			bird.add_child(wr)
			var wkit2: MeshKit = MeshKit.new()
			wkit2.box(Vector3(0.62, 0.03, 0.26), Vector3(0.32, 0.0, 0.02), dark)
			wkit2.commit(wr, 0.7, 0.0, false, "WingR")
			_cormorants.append({"wl": wl, "wr": wr, "phase": rng.randf_range(0.0, TAU)})


## Cormorants hold their wings out to dry, giving them an
## experimental flap every so often.
func _update_cormorants(delta: float) -> void:
	if _cormorants.is_empty():
		return
	_corm_t += delta
	for corm_v: Variant in _cormorants:
		var cormd: Dictionary = corm_v as Dictionary
		var wl: Node3D = cormd["wl"] as Node3D
		var wr: Node3D = cormd["wr"] as Node3D
		var phase: float = float(cormd["phase"])
		var burst: float = pow(maxf(sin(_corm_t * 0.4 + phase), 0.0), 3.0)
		var flap: float = sin(_corm_t * 9.0 + phase) * 0.5 * burst
		if wl != null:
			wl.rotation.z = 0.12 + flap
		if wr != null:
			wr.rotation.z = -0.12 - flap


## A beach bonfire: stone ring, driftwood logs, pulsing embers and
## a ribbon of smoke unspooling into the evening.
func _build_bonfire() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 9.0 + along * 30.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 14.0 + along * 30.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "Bonfire"
	root.position = Vector3(spot2.x, gy, spot2.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	for i in range(9):
		var a: float = TAU * float(i) / 9.0
		kit.sphere(0.22, Vector3(cos(a) * 0.95, 0.14, sin(a) * 0.95), Color(0.40, 0.38, 0.36), 7, 5)
	for i in range(4):
		var a2: float = float(i) * 0.9
		kit.cylinder(0.07, 1.3, Vector3(cos(a2) * 0.25, 0.22, sin(a2) * 0.25), Color(0.30, 0.20, 0.12), 6, Vector3(PI * 0.5, a2, 0.3))
	kit.commit(root, 0.9, 0.0, true, "FirePit")
	_ember = MeshInstance3D.new()
	var em := SphereMesh.new()
	em.radius = 0.42
	em.height = 0.84
	em.radial_segments = 10
	em.rings = 6
	_ember.mesh = em
	_ember.material_override = MeshKit.glow_material(Color(1.0, 0.45, 0.15), 2.2)
	_ember.position = Vector3(0.0, 0.18, 0.0)
	_ember.scale = Vector3(1.0, 0.45, 1.0)
	_ember.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_ember)
	var smoke_mesh := SphereMesh.new()
	smoke_mesh.radius = 0.5
	smoke_mesh.height = 1.0
	smoke_mesh.radial_segments = 9
	smoke_mesh.rings = 5
	for i in range(5):
		var smat: StandardMaterial3D = StandardMaterial3D.new()
		smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_color = Color(0.72, 0.70, 0.68, 0.2)
		smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		smat.cull_mode = BaseMaterial3D.CULL_DISABLED
		var puff: MeshInstance3D = MeshInstance3D.new()
		puff.mesh = smoke_mesh
		puff.material_override = smat
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(puff)
		_bonfire_smoke.append({"node": puff, "mat": smat, "phase": float(i) / 5.0})


## Embers breathe; smoke unspools upward, widening and fading.
func _update_bonfire(delta: float) -> void:
	if _bonfire_smoke.is_empty():
		return
	_bonfire_t += delta
	if _ember != null:
		var ep: float = 1.0 + sin(_bonfire_t * 2.6) * 0.10 + sin(_bonfire_t * 7.3) * 0.04
		_ember.scale = Vector3(ep, 0.45 * ep, ep)
	for puff_v: Variant in _bonfire_smoke:
		var puffd: Dictionary = puff_v as Dictionary
		var node: MeshInstance3D = puffd["node"] as MeshInstance3D
		var mat: StandardMaterial3D = puffd["mat"] as StandardMaterial3D
		if node == null:
			continue
		var p: float = fmod(_bonfire_t * 0.09 + float(puffd["phase"]), 1.0)
		node.position = Vector3(sin(_bonfire_t * 0.8 + float(puffd["phase"]) * 9.0) * (0.2 + p * 0.8), 0.6 + p * 6.5, cos(_bonfire_t * 0.6 + float(puffd["phase"]) * 7.0) * (0.2 + p * 0.8))
		var sc: float = lerpf(0.7, 2.8, p)
		node.scale = Vector3(sc, sc * 0.7, sc)
		if mat != null:
			mat.albedo_color.a = (1.0 - p) * 0.26


## The plaza clock post: cast-iron column, twin faces, and hands
## that faithfully track the game's time of day.
func _build_clock_post() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var spot2: Vector2 = Vector2(_pigeon_home.x + 7.5, _pigeon_home.z - 3.5)
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "ClockPost"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = 0.6
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.09, 3.3, Vector3(0.0, 1.65, 0.0), Color(0.16, 0.20, 0.20), 10)
	kit.cylinder(0.30, 0.25, Vector3(0.0, 0.12, 0.0), Color(0.16, 0.20, 0.20), 10)
	kit.box(Vector3(1.15, 1.15, 0.42), Vector3(0.0, 3.75, 0.0), Color(0.16, 0.20, 0.20))
	kit.sphere(0.16, Vector3(0.0, 4.48, 0.0), Color(0.75, 0.60, 0.25), 9, 6)
	kit.commit(root, 0.45, 0.55, true, "Post")
	var face_mat: StandardMaterial3D = StandardMaterial3D.new()
	face_mat.albedo_color = Color(0.94, 0.92, 0.85)
	face_mat.roughness = 0.5
	var hand_mat: StandardMaterial3D = StandardMaterial3D.new()
	hand_mat.albedo_color = Color(0.10, 0.10, 0.12)
	hand_mat.roughness = 0.5
	for fz: float in [0.23, -0.23]:
		var face := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.47
		fm.bottom_radius = 0.47
		fm.height = 0.05
		fm.radial_segments = 18
		face.mesh = fm
		face.material_override = face_mat
		face.rotation.x = PI * 0.5
		face.position = Vector3(0.0, 3.75, fz)
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(face)
	var hour_p: Node3D = Node3D.new()
	hour_p.name = "HourHand"
	hour_p.position = Vector3(0.0, 3.75, 0.27)
	root.add_child(hour_p)
	var hh := MeshInstance3D.new()
	var hhm := BoxMesh.new()
	hhm.size = Vector3(0.07, 0.30, 0.02)
	hh.mesh = hhm
	hh.material_override = hand_mat
	hh.position = Vector3(0.0, 0.13, 0.0)
	hh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hour_p.add_child(hh)
	var min_p: Node3D = Node3D.new()
	min_p.name = "MinuteHand"
	min_p.position = Vector3(0.0, 3.75, 0.29)
	root.add_child(min_p)
	var mh := MeshInstance3D.new()
	var mhm := BoxMesh.new()
	mhm.size = Vector3(0.045, 0.44, 0.02)
	mh.mesh = mhm
	mh.material_override = hand_mat
	mh.position = Vector3(0.0, 0.19, 0.0)
	mh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	min_p.add_child(mh)
	_clock_hour = hour_p
	_clock_min = min_p
	_update_clock_post(0.0)


## Point the hands at the actual game time.
func _update_clock_post(_delta: float) -> void:
	if _clock_hour == null or _clock_min == null or sky_controller == null:
		return
	var t: float = sky_controller.time_of_day
	_clock_hour.rotation.z = -(t / 12.0) * TAU
	_clock_min.rotation.z = -fmod(t, 1.0) * TAU


## A boardwalk along the back of the beach: weathered planks on
## stubby posts, lamps warming up as dusk comes down.
func _build_boardwalk() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var centre2: Vector2 = _beach_land - _beach_dir * 7.0
	var gy: float = WorldData.driving_surface_height(centre2)
	var root: Node3D = Node3D.new()
	root.name = "Boardwalk"
	root.position = Vector3(centre2.x, gy + 0.28, centre2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	_boardwalk_lamp_mat = MeshKit.glow_material(Color(1.0, 0.80, 0.50), 0.6)
	var kit: MeshKit = MeshKit.new()
	var tones: Array[Color] = [Color(0.62, 0.48, 0.32), Color(0.56, 0.43, 0.29), Color(0.66, 0.52, 0.35)]
	for i in range(40):
		var lz: float = -30.0 + float(i) * 1.55
		kit.box(Vector3(2.4, 0.09, 1.42), Vector3(0.0, 0.0, lz), tones[i % 3])
		_boardwalk_planks += 1
		if i % 4 == 0:
			kit.box(Vector3(0.18, 0.55, 0.18), Vector3(-1.0, -0.30, lz), Color(0.45, 0.35, 0.24))
			kit.box(Vector3(0.18, 0.55, 0.18), Vector3(1.0, -0.30, lz), Color(0.45, 0.35, 0.24))
	for sx: float in [-1.16, 1.16]:
		kit.box(Vector3(0.10, 0.07, 60.0), Vector3(sx, 0.10, 0.0), tones[1])
	kit.commit(root, 0.85, 0.0, true, "Deck")
	var pkit: MeshKit = MeshKit.new()
	for lz2: float in [-24.0, -8.0, 8.0, 24.0]:
		pkit.cylinder(0.045, 2.5, Vector3(-1.35, 1.45, lz2), Color(0.22, 0.24, 0.26), 7)
	pkit.commit(root, 0.5, 0.4, true, "LampPosts")
	for lz3: float in [-24.0, -8.0, 8.0, 24.0]:
		var bulb := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.13
		bm.height = 0.26
		bm.radial_segments = 9
		bm.rings = 6
		bulb.mesh = bm
		bulb.material_override = _boardwalk_lamp_mat
		bulb.position = Vector3(-1.35, 2.78, lz3)
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bulb)


## Boardwalk lamps glow up as night falls.
func _update_boardwalk(_delta: float) -> void:
	if _boardwalk_lamp_mat == null or sky_controller == null:
		return
	_boardwalk_lamp_mat.emission_energy_multiplier = lerpf(0.35, 2.4, clampf(sky_controller.night_factor, 0.0, 1.0))


## The surf shack behind the beach: corrugated hut, boards leaning
## out front, little flag snapping on the roof.
func _build_surf_shack() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 20.0 + along * 34.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 27.0 + along * 34.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "SurfShack"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = atan2(_beach_dir.x, _beach_dir.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(3.6, 2.3, 2.7), Vector3(0.0, 1.15, 0.0), Color(0.30, 0.62, 0.60))
	kit.box(Vector3(4.1, 0.12, 3.3), Vector3(0.0, 2.62, 0.1), Color(0.85, 0.82, 0.75), Vector3(0.14, 0.0, 0.0))
	kit.box(Vector3(2.2, 1.25, 0.08), Vector3(-0.5, 1.25, 1.37), Color(0.10, 0.12, 0.13))
	kit.box(Vector3(2.6, 0.09, 0.55), Vector3(-0.5, 0.72, 1.62), Color(0.70, 0.55, 0.35))
	kit.box(Vector3(2.8, 0.5, 0.07), Vector3(0.0, 2.05, 1.40), Color(0.95, 0.80, 0.30))
	kit.commit(root, 0.7, 0.1, true, "Hut")
	var board_cols: Array[Color] = [Color(0.90, 0.30, 0.28), Color(0.95, 0.75, 0.25), Color(0.25, 0.60, 0.90), Color(0.95, 0.93, 0.88)]
	for i in range(4):
		var board := MeshInstance3D.new()
		var bm := SphereMesh.new()
		bm.radius = 0.5
		bm.height = 1.0
		bm.radial_segments = 10
		bm.rings = 6
		board.mesh = bm
		var bmat: StandardMaterial3D = StandardMaterial3D.new()
		bmat.albedo_color = board_cols[i]
		bmat.roughness = 0.35
		board.material_override = bmat
		board.scale = Vector3(0.62, 2.5, 0.13)
		board.position = Vector3(1.15 + float(i) * 0.42, 1.05, 1.62)
		board.rotation.x = 0.22
		root.add_child(board)
	_shack_flag = Node3D.new()
	_shack_flag.name = "ShackFlag"
	_shack_flag.position = Vector3(-1.6, 3.35, 0.4)
	root.add_child(_shack_flag)
	var fkit: MeshKit = MeshKit.new()
	fkit.cylinder(0.02, 0.9, Vector3(-1.6, 2.95, 0.4), Color(0.35, 0.35, 0.38), 5)
	fkit.commit(root, 0.5, 0.3, false, "FlagPole")
	var fgkit: MeshKit = MeshKit.new()
	fgkit.box(Vector3(0.62, 0.26, 0.02), Vector3(0.32, 0.05, 0.0), Color(0.90, 0.30, 0.28))
	fgkit.commit(_shack_flag, 0.75, 0.0, false, "FlagMesh")


## The shack flag flutters over the boards.
func _update_surf_shack(delta: float) -> void:
	if _shack_flag == null:
		return
	_shack_t += delta
	_shack_flag.rotation.y = sin(_shack_t * 3.4) * 0.55


## A beach shower by the lifeguard tower: coin-fed pole with a
## gently pulsing arc of rinse water and a dark wet patch below.
func _build_beach_shower() -> void:
	if _beach_land == Vector2.ZERO:
		return
	var along: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var spot2: Vector2 = _beach_land - _beach_dir * 4.0 + along * 10.0
	if WorldData.is_water(spot2):
		spot2 = _beach_land - _beach_dir * 8.0 + along * 10.0
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "BeachShower"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = atan2(along.x, along.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	kit.cylinder(0.05, 2.35, Vector3(0.0, 1.17, 0.0), Color(0.62, 0.63, 0.66), 8)
	kit.cylinder(0.04, 0.75, Vector3(0.0, 2.28, 0.34), Color(0.62, 0.63, 0.66), 7, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(0.11, 0.16, Vector3(0.0, 2.28, 0.68), Color(0.40, 0.41, 0.45), 8)
	kit.box(Vector3(0.30, 0.42, 0.12), Vector3(0.0, 1.15, 0.08), Color(0.85, 0.25, 0.20))
	kit.cylinder(0.85, 0.04, Vector3(0.0, 0.02, 0.68), Color(0.42, 0.38, 0.30), 14)
	kit.commit(root, 0.4, 0.6, true, "Shower")
	_shower_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.05
	cm.bottom_radius = 0.30
	cm.height = 2.15
	cm.radial_segments = 10
	cm.cap_top = false
	cm.cap_bottom = false
	_shower_cone.mesh = cm
	var wmat: StandardMaterial3D = StandardMaterial3D.new()
	wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.albedo_color = Color(0.72, 0.88, 0.98, 0.32)
	wmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	wmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_shower_cone.material_override = wmat
	_shower_cone.position = Vector3(0.0, 1.12, 0.68)
	_shower_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(_shower_cone)


## The shower pulses softly, coin not included.
func _update_beach_shower(delta: float) -> void:
	if _shower_cone == null:
		return
	_shower_t += delta
	var p: float = 1.0 + sin(_shower_t * 3.1) * 0.13
	_shower_cone.scale = Vector3(p, 1.0, p)


## A fishing trawler working the bay on a slow haul: rusty hull,
## wheelhouse, mast and boom trailing a wake — and the gulls who
## know exactly what a working stern means.
func _build_trawler() -> void:
	if _ferry_a == Vector3.ZERO:
		return
	_trawler = Node3D.new()
	_trawler.name = "Trawler"
	add_child(_trawler)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(3.4, 1.5, 11.5), Vector3(0.0, 0.95, 0.4), Color(0.62, 0.28, 0.16))
	kit.box(Vector3(3.0, 0.5, 10.5), Vector3(0.0, 1.75, 0.4), Color(0.30, 0.28, 0.27))
	kit.box(Vector3(2.5, 2.1, 2.6), Vector3(0.0, 2.9, -2.9), Color(0.90, 0.89, 0.86))
	kit.box(Vector3(2.3, 0.8, 0.10), Vector3(0.0, 3.35, -4.22), Color(0.16, 0.24, 0.32))
	kit.cylinder(0.07, 5.2, Vector3(0.0, 4.4, -3.2), Color(0.35, 0.33, 0.30), 7)
	kit.cylinder(0.06, 4.6, Vector3(0.0, 3.6, 2.8), Color(0.35, 0.33, 0.30), 7, Vector3(0.5, 0.0, 0.0))
	kit.box(Vector3(2.8, 0.5, 1.6), Vector3(0.0, 2.2, 3.6), Color(0.75, 0.62, 0.40))
	kit.commit(_trawler, 0.65, 0.15, true, "TrawlerMesh")
	var wake := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(3.0, 0.06, 16.0)
	wake.mesh = wm
	var wake_mat: StandardMaterial3D = StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.albedo_color = Color(0.90, 0.94, 0.96, 0.30)
	wake_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	wake.material_override = wake_mat
	wake.position = Vector3(0.0, 0.10, 13.5)
	wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trawler.add_child(wake)
	var gull_mesh := BoxMesh.new()
	gull_mesh.size = Vector3(0.16, 0.13, 0.55)
	var wing_mesh2 := BoxMesh.new()
	wing_mesh2.size = Vector3(0.85, 0.03, 0.24)
	var gull_mat: StandardMaterial3D = StandardMaterial3D.new()
	gull_mat.albedo_color = Color(0.93, 0.93, 0.94)
	gull_mat.roughness = 0.9
	var wing_mat2: StandardMaterial3D = StandardMaterial3D.new()
	wing_mat2.albedo_color = Color(0.62, 0.64, 0.68)
	wing_mat2.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(3):
		var gull: Node3D = Node3D.new()
		gull.name = "TrawlerGull"
		add_child(gull)
		var body := MeshInstance3D.new()
		body.mesh = gull_mesh
		body.material_override = gull_mat
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gull.add_child(body)
		var wl: Node3D = Node3D.new()
		wl.position = Vector3(-0.07, 0.05, 0.0)
		gull.add_child(wl)
		var wli := MeshInstance3D.new()
		wli.mesh = wing_mesh2
		wli.material_override = wing_mat2
		wli.position = Vector3(-0.44, 0.0, 0.02)
		wli.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wl.add_child(wli)
		var wr: Node3D = Node3D.new()
		wr.position = Vector3(0.07, 0.05, 0.0)
		gull.add_child(wr)
		var wri := MeshInstance3D.new()
		wri.mesh = wing_mesh2
		wri.material_override = wing_mat2
		wri.position = Vector3(0.44, 0.0, 0.02)
		wri.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wr.add_child(wri)
		_trawler_gulls.append({"node": gull, "wl": wl, "wr": wr, "phase": float(i) * 2.2, "rad": 7.0 + float(i) * 2.5, "h": 4.5 + float(i) * 1.6})
	_update_trawler(0.0)


## Haul slowly along the bay; gulls wheel and flap at the stern.
func _update_trawler(delta: float) -> void:
	if _trawler == null or _ferry_a == Vector3.ZERO:
		return
	_trawler_t += delta
	var route: Vector3 = _ferry_b - _ferry_a
	var len: float = route.length()
	if len < 50.0:
		return
	var out_dir: Vector2 = (Vector2(_ferry_a.x, _ferry_a.z) - RESPRAY_ANCHOR).normalized()
	var out3: Vector3 = Vector3(out_dir.x, 0.0, out_dir.y)
	var period: float = len * 2.0 / 4.2
	var u: float = fmod(_trawler_t, period) / period
	var tri: float = u * 2.0
	var f: float = tri if tri < 1.0 else 2.0 - tri
	var dir_sign: float = 1.0 if u < 0.5 else -1.0
	var travel: Vector3 = route.normalized() * dir_sign
	var pos: Vector3 = _ferry_a + route * f + out3 * 320.0
	pos.y = 0.12 + sin(_trawler_t * 0.85) * 0.09
	_trawler.position = pos
	_trawler.rotation.y = atan2(-travel.x, -travel.z)
	_trawler.rotation.z = sin(_trawler_t * 0.6) * 0.012
	var stern: Vector3 = pos - travel * 6.0 + Vector3(0.0, 3.0, 0.0)
	for gull_v: Variant in _trawler_gulls:
		var gulld: Dictionary = gull_v as Dictionary
		var node: Node3D = gulld["node"] as Node3D
		var wl: Node3D = gulld["wl"] as Node3D
		var wr: Node3D = gulld["wr"] as Node3D
		if node == null:
			continue
		var phase: float = float(gulld["phase"])
		var ang: float = _trawler_t * 0.55 + phase
		var sidev: Vector3 = Vector3(-travel.z, 0.0, travel.x)
		var gp: Vector3 = stern + travel * (cos(ang) * float(gulld["rad"])) + sidev * (sin(ang) * float(gulld["rad"]) * 0.7) + Vector3(0.0, float(gulld["h"]) + sin(_trawler_t * 0.9 + phase) * 1.2, 0.0)
		node.position = gp
		var gt: Vector3 = (-travel * sin(ang) + sidev * cos(ang) * 0.7).normalized()
		node.rotation.y = atan2(-gt.x, -gt.z)
		var flap: float = sin(_trawler_t * 7.0 + phase * 3.0) * 0.5
		if wl != null:
			wl.rotation.z = -flap
		if wr != null:
			wr.rotation.z = flap


## The glasshouse: cast-iron ribs over a botanical hall at the
## park's edge — great glass dome glowing faintly at night, inside
## which tropical fronds sway in the warm still air.
func _build_glasshouse() -> void:
	if _pigeon_home == Vector3.ZERO:
		return
	var spot2: Vector2 = Vector2(_pigeon_home.x - 9.0, _pigeon_home.z + 16.0)
	if WorldData.is_water(spot2):
		return
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "Glasshouse"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = 0.5
	add_child(root)
	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.62, 0.82, 0.86, 0.30)
	glass_mat.roughness = 0.08
	glass_mat.metallic = 0.25
	glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass_mat.metallic_specular = 0.9
	var ribs: Array[Color] = [Color(0.24, 0.30, 0.27)]
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(8.6, 0.45, 6.6), Vector3(0.0, 0.22, 0.0), Color(0.55, 0.53, 0.49))
	kit.box(Vector3(8.0, 0.18, 6.0), Vector3(0.0, 2.75, 0.0), Color(0.24, 0.30, 0.27))
	kit.commit(root, 0.6, 0.3, true, "Base")
	var hall := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 2.9
	hm.height = 5.8
	hm.radial_segments = 18
	hm.rings = 10
	hall.mesh = hm
	hall.material_override = glass_mat
	hall.scale = Vector3(1.35, 1.0, 1.02)
	hall.position = Vector3(0.0, 2.85, 0.0)
	hall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hall)
	var rkit: MeshKit = MeshKit.new()
	for k in range(3):
		var a: float = float(k) * PI / 3.0
		for r2: float in [0.0, 1.4]:
			var off: Vector3 = Vector3(sin(a) * r2, 0.0, cos(a) * r2)
			var rib := MeshInstance3D.new()
			var rm := TorusMesh.new()
			rm.inner_radius = 2.83
			rm.outer_radius = 2.92
			rm.rings = 24
			rm.ring_segments = 6
			rib.mesh = rm
			var rmat: StandardMaterial3D = StandardMaterial3D.new()
			rmat.albedo_color = ribs[0]
			rmat.roughness = 0.45
			rmat.metallic = 0.5
			rib.material_override = rmat
			rib.rotation = Vector3(0.0, a, PI * 0.5)
			rib.scale = Vector3(1.35, 1.02, 1.0)
			rib.position = Vector3(0.0, 2.85, 0.0) + Vector3(off.x, 0.0, off.z * 0.99)
			rib.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(rib)
	var plant_positions: Array[Vector3] = [Vector3(-2.2, 0.45, -1.4), Vector3(2.4, 0.45, 1.2), Vector3(0.4, 0.45, -2.0), Vector3(1.8, 0.45, -1.6)]
	for pp: Vector3 in plant_positions:
		var dial: Node3D = Node3D.new()
		dial.name = "TropicalSway"
		dial.position = pp
		root.add_child(dial)
		_glasshouse_dials.append(dial)
		var pkit: MeshKit = MeshKit.new()
		pkit.cylinder(0.32, 0.5, Vector3(0.0, 0.25, 0.0), Color(0.62, 0.38, 0.24), 9)
		pkit.commit(dial, 0.8, 0.0, true, "Pot")
		var lkit: MeshKit = MeshKit.new()
		for fr in range(6):
			var fa: float = float(fr) * TAU / 6.0
			lkit.box(Vector3(0.10, 1.7, 0.30), Vector3(sin(fa) * 0.55, 1.15, cos(fa) * 0.55), Color(0.20, 0.52, 0.24), Vector3(cos(fa) * 0.55, fa, sin(fa) * 0.55))
		lkit.commit(dial, 0.85, 0.0, false, "Fronds")


## The fronds sway in the still glasshouse air.
func _update_glasshouse(delta: float) -> void:
	if _glasshouse_dials.is_empty():
		return
	_glasshouse_t += delta
	for i in range(_glasshouse_dials.size()):
		var dial: Node3D = _glasshouse_dials[i]
		if dial != null:
			dial.rotation.z = sin(_glasshouse_t * 0.9 + float(i) * 1.3) * 0.045


## GTA-style opening: while the city streams in around Liam's start,
## a cinematic camera orbits high over Port Melbourne behind a title
## card and loading bar. Press anything once ready and the camera
## swoops down into the player's own view.
func _build_intro() -> void:
	_intro_cam = Camera3D.new()
	_intro_cam.name = "IntroCamera"
	_intro_cam.far = 6000.0
	_intro_cam.fov = 55.0
	_intro_cam.current = false
	add_child(_intro_cam)
	_intro_layer = CanvasLayer.new()
	_intro_layer.name = "IntroLayer"
	_intro_layer.layer = 90
	add_child(_intro_layer)
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.0, 0.0, 0.0, 0.32)
	_intro_layer.add_child(bg)
	var bar_top := ColorRect.new()
	bar_top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	bar_top.offset_bottom = 64.0
	bar_top.color = Color(0, 0, 0, 0.85)
	_intro_layer.add_child(bar_top)
	var bar_bot := ColorRect.new()
	bar_bot.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bar_bot.offset_top = -64.0
	bar_bot.color = Color(0, 0, 0, 0.85)
	_intro_layer.add_child(bar_bot)
	var title := Label.new()
	title.text = "PORT MELBOURNE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 76)
	title.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88))
	title.set_anchors_preset(Control.PRESET_TOP_WIDE)
	title.offset_top = 96.0
	title.offset_bottom = 196.0
	_intro_layer.add_child(title)
	var sub := Label.new()
	sub.text = "Drive reckless. Live legendary."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 27)
	sub.add_theme_color_override("font_color", Color(0.92, 0.80, 0.55))
	sub.set_anchors_preset(Control.PRESET_TOP_WIDE)
	sub.offset_top = 192.0
	sub.offset_bottom = 228.0
	_intro_layer.add_child(sub)
	_intro_bar = ProgressBar.new()
	_intro_bar.min_value = 0.0
	_intro_bar.max_value = 1000.0
	_intro_bar.value = 0.0
	_intro_bar.show_percentage = false
	_intro_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_intro_bar.offset_left = -240.0
	_intro_bar.offset_right = 240.0
	_intro_bar.offset_top = -150.0
	_intro_bar.offset_bottom = -130.0
	_intro_layer.add_child(_intro_bar)
	_intro_prompt = Label.new()
	_intro_prompt.text = "Press ENTER or tap to play"
	_intro_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_prompt.add_theme_font_size_override("font_size", 30)
	_intro_prompt.add_theme_color_override("font_color", Color(0.97, 0.94, 0.88))
	_intro_prompt.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_intro_prompt.offset_top = -212.0
	_intro_prompt.offset_bottom = -172.0
	_intro_prompt.visible = false
	_intro_layer.add_child(_intro_prompt)
	_intro_hint = Label.new()
	_intro_hint.text = "R resets you if wedged - Esc opens pause"
	_intro_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_intro_hint.add_theme_font_size_override("font_size", 19)
	_intro_hint.add_theme_color_override("font_color", Color(0.75, 0.75, 0.78))
	_intro_hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_intro_hint.offset_top = -104.0
	_intro_hint.offset_bottom = -76.0
	_intro_layer.add_child(_intro_hint)
	_intro_fade = ColorRect.new()
	_intro_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_fade.color = Color(0, 0, 0, 1)
	_intro_layer.add_child(_intro_fade)
	# Taps must reach the game (the full-screen panels would otherwise eat
	# them before _unhandled_input): the intro chrome ignores input.
	for intro_child: Node in _intro_layer.get_children():
		if intro_child is Control:
			(intro_child as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_layer.visible = false


func _start_intro() -> void:
	if _intro_cam == null or player == null:
		return
	_last_input_joypad = not Input.get_connected_joypads().is_empty()
	_intro_hint_mode = -1
	_intro_active = true
	_intro_ready = false
	_intro_swooping = false
	_intro_t = 0.0
	var pp: Vector3 = player.global_position
	_intro_centre = Vector3(pp.x, 0.0, pp.z)
	_intro_layer.visible = true
	_intro_fade.color = Color(0, 0, 0, 1)
	_intro_prompt.visible = false
	_intro_bar.value = 0.0
	_intro_cam.current = true
	player.input_locked = true
	if car != null:
		car.set_driver_inside(false)
	if touch_controls != null:
		touch_controls.visible = false
	if chunk_manager != null:
		chunk_manager.build_budget_usec = 10000
	_update_intro_orbit(0.0)


func _intro_press(event: InputEvent) -> bool:
	if event is InputEventKey:
		var k: InputEventKey = event as InputEventKey
		return k.pressed
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		return mb.pressed
	if event is InputEventScreenTouch:
		var st: InputEventScreenTouch = event as InputEventScreenTouch
		return st.pressed
	if event is InputEventJoypadButton:
		var jb: InputEventJoypadButton = event as InputEventJoypadButton
		return jb.pressed
	return false


func _update_intro_orbit(t: float) -> void:
	if _intro_cam == null:
		return
	var blend: float = clampf(t / 26.0, 0.0, 1.0)
	var radius: float = lerpf(235.0, 95.0, blend)
	var height: float = lerpf(135.0, 40.0, blend)
	var ang: float = t * 0.045 + 0.7
	_intro_cam.global_position = _intro_centre + Vector3(sin(ang) * radius, height, cos(ang) * radius)
	_intro_cam.look_at(_intro_centre + Vector3(0.0, 2.0, 0.0), Vector3.UP)


func _begin_intro_swoop() -> void:
	if _intro_swooping or _intro_cam == null:
		return
	_intro_swooping = true
	_intro_swoop_t = 0.0
	_intro_start_xf = _intro_cam.global_transform
	var target_cam: Camera3D = null
	if in_vehicle and camera_rig != null:
		target_cam = camera_rig.camera
	elif player != null:
		target_cam = player.camera
	_intro_end_xf = target_cam.global_transform if target_cam != null else _intro_start_xf


func _finish_intro() -> void:
	_intro_active = false
	_intro_swooping = false
	if _intro_layer != null:
		_intro_layer.visible = false
	if _intro_cam != null:
		_intro_cam.current = false
	if chunk_manager != null and not _selftest:
		chunk_manager.build_budget_usec = ChunkManager.BUILD_BUDGET_USEC
	if not _selftest:
		_perf_extend_grace(6.0)
	if player != null:
		player.input_locked = false
	if car != null:
		car.set_driver_inside(in_vehicle)
	if in_vehicle and camera_rig != null:
		camera_rig.set_active(true)
	elif player != null:
		player.set_foot_camera_current(true)
	_apply_touch_setting()


## True when the player is (currently) playing on a joypad: the last
## input came from one and at least one is connected.
func _joypad_mode() -> bool:
	return _last_input_joypad


## Intro prompt/hint in the current device's language (controller,
## touch, or keyboard) -- refreshed whenever the active device changes.
func _refresh_intro_texts() -> void:
	if _intro_prompt == null:
		return
	var mode: int = 1 if _joypad_mode() else (2 if _is_touch_platform() else 0)
	if mode == _intro_hint_mode:
		return
	_intro_hint_mode = mode
	if mode == 1:
		_intro_prompt.text = "Press A or tap to play"
		if _intro_hint != null:
			_intro_hint.text = "Guide resets you if wedged - Menu opens pause"
	elif mode == 2:
		_intro_prompt.text = "Tap to play"
		if _intro_hint != null:
			_intro_hint.text = "Pause menu has RESET TO ROAD if wedged"
	else:
		_intro_prompt.text = "Press ENTER or tap to play"
		if _intro_hint != null:
			_intro_hint.text = "R resets you if wedged - Esc opens pause"


## Drive the intro: orbit while the city streams in, then swoop down
## into the player's camera when they press to play (or after 30 s).
func _update_intro(delta: float) -> void:
	if not _intro_active:
		return
	if _intro_swooping:
		_intro_swoop_t += delta / 2.4
		var t: float = clampf(_intro_swoop_t, 0.0, 1.0)
		var e: float = t * t * (3.0 - 2.0 * t)
		_intro_cam.global_transform = _intro_start_xf.interpolate_with(_intro_end_xf, e)
		if _intro_swoop_t >= 1.0:
			_finish_intro()
		return
	_intro_t += delta
	_refresh_intro_texts()
	_update_intro_orbit(_intro_t)
	if _intro_t < 1.4:
		_intro_fade.color = Color(0, 0, 0, clampf(1.0 - _intro_t / 1.4, 0.0, 1.0))
	var loaded_n: int = 0
	var queued_n: int = 999
	if chunk_manager != null:
		loaded_n = chunk_manager._chunks.size()
		queued_n = chunk_manager._queue.size()
	var total: int = maxi(loaded_n + queued_n, 1)
	_intro_bar.value = 1000.0 * float(loaded_n) / float(total)
	if loaded_n >= 8 and queued_n <= 10:
		_intro_ready = true
	elif _intro_t > 10.0 and loaded_n >= 4:
		_intro_ready = true
	elif _intro_t > 18.0:
		_intro_ready = true
	if _intro_ready:
		_intro_prompt.visible = true
		_intro_prompt.modulate.a = 0.65 + sin(_intro_t * 3.0) * 0.35
	if _intro_t > 30.0:
		_begin_intro_swoop()


## Rooftop clutter across the city: AC units humming, water towers,
## smoking chimneys, roof gardens, fire escapes, neon blade signs,
## billboards, a scaffolding-clad renovation, antenna beacons that
## chase each other in a pulse wave, and a helipad on the tallest
## tower. Almost everything merges into a handful of draw calls.
func _roof_hash(i: int, salt: float) -> float:
	return fposmod(sin(float(i) * 12.9898 + salt * 78.233) * 43758.5453, 1.0)


func _poster_texture(variant: int) -> ImageTexture:
	var img: Image = Image.create(256, 128, false, Image.FORMAT_RGB8)
	var bgs: Array[Color] = [Color(0.92, 0.45, 0.25), Color(0.20, 0.55, 0.75), Color(0.87, 0.76, 0.32)]
	var bands: Array[Color] = [Color(0.28, 0.13, 0.10), Color(0.08, 0.20, 0.32), Color(0.32, 0.25, 0.09)]
	img.fill(bgs[variant])
	img.fill_rect(Rect2i(0, 94, 256, 34), bands[variant])
	img.fill_rect(Rect2i(18, 16, 124, 27), Color(0.98, 0.97, 0.94))
	img.fill_rect(Rect2i(18, 52, 172, 10), Color(0.98, 0.97, 0.94, 0.8))
	img.fill_rect(Rect2i(18, 68, 138, 10), Color(0.98, 0.97, 0.94, 0.65))
	img.fill_rect(Rect2i(198, 26, 40, 40), Color(0.98, 0.97, 0.94, 0.9))
	img.fill_rect(Rect2i(210, 38, 16, 16), bands[variant])
	return ImageTexture.create_from_image(img)


func _build_rooftop_clutter() -> void:
	if WorldData.buildings.is_empty():
		return
	_beacon_mesh = SphereMesh.new()
	_beacon_mesh.radius = 0.16
	_beacon_mesh.height = 0.32
	_beacon_mesh.radial_segments = 8
	_beacon_mesh.rings = 5
	var beacon_mat: StandardMaterial3D = MeshKit.glow_material(Color(1.0, 0.22, 0.18), 2.2)
	var sign_cols: Array[Color] = [Color(0.30, 0.90, 0.95), Color(0.98, 0.45, 0.75), Color(1.0, 0.78, 0.32), Color(0.45, 0.95, 0.55)]
	for sc: Color in sign_cols:
		_sign_mats.append(MeshKit.glow_material(sc, 1.7))
	_helipad_mat = MeshKit.glow_material(Color(1.0, 0.72, 0.30), 1.8)
	var poster_mats: Array[StandardMaterial3D] = []
	for v in range(3):
		var pm: StandardMaterial3D = StandardMaterial3D.new()
		pm.albedo_texture = _poster_texture(v)
		pm.roughness = 0.55
		poster_mats.append(pm)
	var tallest: int = -1
	var tallest_h: float = 0.0
	for bi in range(WorldData.buildings.size()):
		var bb: BuildingData = WorldData.buildings[bi]
		if bb.height > tallest_h:
			tallest_h = bb.height
			tallest = bi
	var kit: MeshKit = MeshKit.new()
	var puff_mesh: SphereMesh = SphereMesh.new()
	puff_mesh.radius = 0.34
	puff_mesh.height = 0.68
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 5
	for i in range(WorldData.buildings.size()):
		var b: BuildingData = WorldData.buildings[i]
		var roof_y: float = b.height
		var cx: float = b.center.x
		var cz: float = b.center.y
		var sx: float = maxf(b.bounds.size.x - 3.0, 1.0)
		var sz: float = maxf(b.bounds.size.y - 3.0, 1.0)
		var ox: float = (_roof_hash(i, 1.0) - 0.5) * sx
		var oz: float = (_roof_hash(i, 2.0) - 0.5) * sz
		if i % 7 == 2 and roof_y > 7.0:
			var ac_pos: Vector3 = Vector3(cx + ox, roof_y + 0.45, cz + oz)
			kit.box(Vector3(1.7, 0.9, 1.25), ac_pos, Color(0.62, 0.64, 0.66))
			kit.cylinder(0.44, 0.16, ac_pos + Vector3(0.0, 0.52, 0.0), Color(0.28, 0.29, 0.31), 10)
			kit.box(Vector3(1.3, 0.5, 0.06), ac_pos + Vector3(0.0, 0.0, 0.66), Color(0.40, 0.42, 0.45))
			_ac_count += 1
			if i % 21 == 2:
				var vent_pos: Vector3 = Vector3(cx - ox * 0.6, roof_y + 0.7, cz - oz * 0.6)
				kit.cylinder(0.30, 1.4, vent_pos, Color(0.55, 0.56, 0.58), 9)
				kit.cylinder(0.42, 0.12, vent_pos + Vector3(0.0, 0.75, 0.0), Color(0.38, 0.39, 0.41), 9)
		if i % 23 == 5 and roof_y >= 9.0 and _tower_count < 8:
			var tw: Vector3 = Vector3(cx + ox * 0.5, roof_y, cz + oz * 0.5)
			for lx: float in [-0.8, 0.8]:
				for lz: float in [-0.8, 0.8]:
					kit.box(Vector3(0.12, 1.5, 0.12), tw + Vector3(lx, 0.75, lz), Color(0.35, 0.26, 0.18))
			kit.cylinder(1.06, 2.0, tw + Vector3(0.0, 2.5, 0.0), Color(0.55, 0.42, 0.30), 12)
			kit.cylinder(1.12, 0.18, tw + Vector3(0.0, 1.62, 0.0), Color(0.42, 0.34, 0.26), 12)
			var cone := MeshInstance3D.new()
			var cm2 := CylinderMesh.new()
			cm2.top_radius = 0.06
			cm2.bottom_radius = 1.34
			cm2.height = 0.85
			cm2.radial_segments = 12
			cone.mesh = cm2
			var cmat: StandardMaterial3D = StandardMaterial3D.new()
			cmat.albedo_color = Color(0.30, 0.32, 0.36)
			cmat.roughness = 0.8
			cone.material_override = cmat
			cone.position = tw + Vector3(0.0, 3.92, 0.0)
			add_child(cone)
			_tower_count += 1
		if i % 19 == 7 and roof_y > 8.0:
			var ch_pos: Vector3 = Vector3(cx + ox, roof_y + 0.8, cz + oz)
			kit.box(Vector3(0.72, 1.6, 0.72), ch_pos, Color(0.55, 0.34, 0.28))
			kit.box(Vector3(0.88, 0.16, 0.88), ch_pos + Vector3(0.0, 0.86, 0.0), Color(0.45, 0.38, 0.34))
			_chimney_count += 1
			if _chimney_count <= 3:
				for pk in range(4):
					var puff := MeshInstance3D.new()
					puff.name = "ChimneySmoke"
					puff.mesh = puff_mesh
					var pmat: StandardMaterial3D = StandardMaterial3D.new()
					pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
					pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
					pmat.albedo_color = Color(0.82, 0.82, 0.84, 0.3)
					pmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
					puff.material_override = pmat
					puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					add_child(puff)
					_chimney_puffs.append({"node": puff, "mat": pmat, "base": ch_pos + Vector3(0.0, 0.95, 0.0), "phase": float(pk) * 0.25 + float(_chimney_count) * 0.13})
		if i % 17 == 4 and roof_y > 8.0 and _garden_count < 7:
			var gp: Vector3 = Vector3(cx + ox * 0.4, roof_y, cz + oz * 0.4)
			for bk in range(3):
				var by: float = -1.5 + float(bk) * 1.5
				kit.box(Vector3(2.0, 0.42, 0.8), gp + Vector3(by * 0.4, 0.21, by), Color(0.45, 0.36, 0.28))
				kit.box(Vector3(1.8, 0.5, 0.62), gp + Vector3(by * 0.4, 0.62, by), Color(0.30, 0.52, 0.26))
			_garden_count += 1
		if i % 11 == 3 and roof_y > 10.0 and _beacon_nodes.size() < 12:
			var mast_base: Vector3 = Vector3(cx + ox * 0.7, roof_y, cz + oz * 0.7)
			kit.cylinder(0.05, 3.4, mast_base + Vector3(0.0, 1.7, 0.0), Color(0.30, 0.31, 0.34), 6)
			kit.box(Vector3(1.3, 0.05, 0.05), mast_base + Vector3(0.0, 2.7, 0.0), Color(0.30, 0.31, 0.34))
			kit.box(Vector3(0.05, 0.05, 1.1), mast_base + Vector3(0.0, 3.05, 0.0), Color(0.30, 0.31, 0.34))
			var beacon := MeshInstance3D.new()
			beacon.name = "RoofBeacon"
			beacon.mesh = _beacon_mesh
			beacon.material_override = beacon_mat
			beacon.position = mast_base + Vector3(0.0, 3.52, 0.0)
			beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(beacon)
			_beacon_nodes.append(beacon)
		if roof_y > 9.0 and i % 13 == 6 and _escape_count < 6:
			var ehit: Dictionary = WorldData.nearest_road(b.center, 60.0)
			if not ehit.is_empty():
				var erp: Vector2 = ehit["point"] as Vector2
				var away: Vector2 = (b.center - erp).normalized()
				var edge2: Vector2 = Vector2(clampf(b.center.x + away.x * 40.0, b.bounds.position.x + 0.4, b.bounds.end.x - 0.4), clampf(b.center.y + away.y * 40.0, b.bounds.position.y + 0.4, b.bounds.end.y - 0.4))
				var eyaw: float = atan2(away.x, away.y)
				var lvl: float = 3.2
				var prev_top: Vector3 = Vector3(edge2.x, lvl, edge2.y) + Vector3(away.x, 0.0, away.y) * 0.55
				kit.box(Vector3(2.3, 0.08, 0.95), prev_top, Color(0.24, 0.25, 0.27), Vector3(0.0, eyaw, 0.0))
				while lvl + 3.4 < roof_y - 1.0:
					var top2: Vector3 = prev_top + Vector3(away.x, 3.4, away.y) * 0.0 + Vector3(0.0, 3.4, 0.0)
					top2.x += -away.y * 1.15
					top2.z += away.x * 1.15
					kit.box(Vector3(2.3, 0.08, 0.95), top2, Color(0.24, 0.25, 0.27), Vector3(0.0, eyaw, 0.0))
					var stair_mid: Vector3 = (prev_top + top2) * 0.5
					kit.box(Vector3(2.0, 0.06, 0.6), stair_mid, Color(0.24, 0.25, 0.27), Vector3(0.0, eyaw, 0.62))
					prev_top = top2
					lvl += 3.4
				_escape_count += 1
		if i % 9 == 4 and _sign_count < 14:
			var shit: Dictionary = WorldData.nearest_road(b.center, 40.0)
			if not shit.is_empty() and float(shit["distance"]) < 26.0:
				var srp: Vector2 = shit["point"] as Vector2
				var to_r: Vector2 = (srp - b.center).normalized()
				var sedge: Vector2 = Vector2(clampf(b.center.x + to_r.x * 40.0, b.bounds.position.x + 0.3, b.bounds.end.x - 0.3), clampf(b.center.y + to_r.y * 40.0, b.bounds.position.y + 0.3, b.bounds.end.y - 0.3))
				var sign_mi: MeshInstance3D = MeshInstance3D.new()
				var sm := BoxMesh.new()
				sm.size = Vector3(1.3, 0.78, 0.09)
				sign_mi.mesh = sm
				sign_mi.material_override = _sign_mats[_sign_count % _sign_mats.size()]
				sign_mi.position = Vector3(sedge.x + to_r.x * 0.55, 3.45, sedge.y + to_r.y * 0.55)
				sign_mi.rotation.y = atan2(-to_r.x, -to_r.y)
				sign_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(sign_mi)
				kit.box(Vector3(0.07, 0.07, 0.8), Vector3(sedge.x + to_r.x * 0.3, 3.85, sedge.y + to_r.y * 0.3), Color(0.25, 0.26, 0.28), Vector3(0.0, atan2(-to_r.x, -to_r.y), 0.0))
				_sign_count += 1
		if roof_y > 15.0 and i % 29 == 8 and _billboard_count < 6:
			var bhit: Dictionary = WorldData.nearest_road(b.center, 50.0)
			if not bhit.is_empty() and float(bhit["distance"]) < 42.0:
				var brp: Vector2 = bhit["point"] as Vector2
				var bdir: Vector2 = (brp - b.center).normalized()
				var bedge: Vector2 = Vector2(clampf(b.center.x + bdir.x * 40.0, b.bounds.position.x + 0.3, b.bounds.end.x - 0.3), clampf(b.center.y + bdir.y * 40.0, b.bounds.position.y + 0.3, b.bounds.end.y - 0.3))
				var bbmi: MeshInstance3D = MeshInstance3D.new()
				var bbm := BoxMesh.new()
				bbm.size = Vector3(6.4, 2.8, 0.18)
				bbmi.mesh = bbm
				bbmi.material_override = poster_mats[_billboard_count % 3]
				bbmi.position = Vector3(bedge.x + bdir.x * 0.35, roof_y * 0.66, bedge.y + bdir.y * 0.35)
				bbmi.rotation.y = atan2(-bdir.x, -bdir.y)
				add_child(bbmi)
				_billboard_count += 1
	kit.commit(_roof_root(), 0.7, 0.25, true, "RooftopClutter")
	if tallest >= 0 and tallest_h > 14.0:
		_build_helipad(WorldData.buildings[tallest])
	_build_scaffolding()


func _roof_root() -> Node3D:
	# Clutter above is committed into one merged node hanging off the game.
	if has_node("RooftopClutterRoot"):
		return get_node("RooftopClutterRoot") as Node3D
	var root: Node3D = Node3D.new()
	root.name = "RooftopClutterRoot"
	add_child(root)
	return root


## Helipad disc, painted H and pulsing edge lights on the tallest tower.
func _build_helipad(b: BuildingData) -> void:
	var pad := MeshInstance3D.new()
	var pm2 := CylinderMesh.new()
	pm2.top_radius = 4.6
	pm2.bottom_radius = 4.6
	pm2.height = 0.07
	pm2.radial_segments = 24
	pad.mesh = pm2
	var pad_mat: StandardMaterial3D = StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.23, 0.24, 0.27)
	pad_mat.roughness = 0.9
	pad.material_override = pad_mat
	pad.position = Vector3(b.center.x, b.height + 0.04, b.center.y)
	add_child(pad)
	var hkit: MeshKit = MeshKit.new()
	var hy: float = b.height + 0.10
	hkit.box(Vector3(0.55, 0.03, 2.6), Vector3(b.center.x - 1.15, hy, b.center.y), Color(0.92, 0.92, 0.90))
	hkit.box(Vector3(0.55, 0.03, 2.6), Vector3(b.center.x + 1.15, hy, b.center.y), Color(0.92, 0.92, 0.90))
	hkit.box(Vector3(2.85, 0.03, 0.55), Vector3(b.center.x, hy, b.center.y), Color(0.92, 0.92, 0.90))
	hkit.commit(_roof_root(), 0.8, 0.0, false, "HelipadMarking")
	for ei in range(8):
		var ea: float = float(ei) * TAU / 8.0
		var lamp := MeshInstance3D.new()
		lamp.name = "HelipadLight"
		lamp.mesh = _beacon_mesh
		lamp.material_override = _helipad_mat
		lamp.position = Vector3(b.center.x + sin(ea) * 4.3, b.height + 0.18, b.center.y + cos(ea) * 4.3)
		lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(lamp)


## One building under renovation wears scaffolding, a tarp and cones.
func _build_scaffolding() -> void:
	var target_b: BuildingData = null
	var face_pt: Vector2 = Vector2.ZERO
	var face_dir: Vector2 = Vector2.ZERO
	for i in range(WorldData.buildings.size()):
		var b: BuildingData = WorldData.buildings[i]
		if b.height < 8.0 or b.height > 17.0:
			continue
		var hit: Dictionary = WorldData.nearest_road(b.center, 30.0)
		if hit.is_empty() or float(hit["distance"]) > 22.0:
			continue
		target_b = b
		face_pt = hit["point"] as Vector2
		face_dir = (face_pt - b.center).normalized()
		break
	if target_b == null:
		return
	var b2: BuildingData = target_b
	var edge2: Vector2 = Vector2(clampf(b2.center.x + face_dir.x * 40.0, b2.bounds.position.x + 0.4, b2.bounds.end.x - 0.4), clampf(b2.center.y + face_dir.y * 40.0, b2.bounds.position.y + 0.4, b2.bounds.end.y - 0.4))
	var yaw: float = atan2(face_dir.x, face_dir.y)
	var tang: Vector2 = Vector2(-face_dir.y, face_dir.x)
	var kit: MeshKit = MeshKit.new()
	var steel: Color = Color(0.62, 0.55, 0.38)
	var plank: Color = Color(0.72, 0.60, 0.42)
	for side: float in [-2.0, 0.0, 2.0]:
		var base: Vector3 = Vector3(edge2.x + face_dir.x * 1.1 + tang.x * side, 0.0, edge2.y + face_dir.y * 1.1 + tang.y * side)
		kit.cylinder(0.05, b2.height * 0.72, base + Vector3(0.0, b2.height * 0.36, 0.0), steel, 6)
	for lvl in range(3):
		var ly: float = 2.6 + float(lvl) * 3.1
		if ly > b2.height - 0.6:
			break
		var mid: Vector3 = Vector3(edge2.x + face_dir.x * 1.1, ly, edge2.y + face_dir.y * 1.1)
		kit.box(Vector3(4.6, 0.09, 0.9), mid, plank, Vector3(0.0, yaw + PI * 0.5, 0.0))
		kit.box(Vector3(4.6, 0.07, 0.07), mid + Vector3(0.0, 0.95, 0.0), steel, Vector3(0.0, yaw + PI * 0.5, 0.0))
	kit.box(Vector3(4.4, 2.4, 0.06), Vector3(edge2.x + face_dir.x * 1.35, 4.3, edge2.y + face_dir.y * 1.35), Color(0.20, 0.45, 0.80), Vector3(0.12, yaw, 0.0))
	kit.box(Vector3(0.5, b2.height * 0.7, 0.08), Vector3(edge2.x + face_dir.x * 1.25 - tang.x * 2.4, b2.height * 0.35, edge2.y + face_dir.y * 1.25 - tang.y * 2.4), steel, Vector3(0.0, yaw, 0.0))
	for ci in range(5):
		var cp: Vector3 = Vector3(edge2.x + face_dir.x * (2.2 + float(ci % 2) * 0.8) + tang.x * (-2.4 + float(ci) * 1.2), 0.26, edge2.y + face_dir.y * (2.2 + float(ci % 2) * 0.8) + tang.y * (-2.4 + float(ci) * 1.2))
		kit.cylinder(0.16, 0.52, cp, Color(0.92, 0.42, 0.16), 8)
		kit.cylinder(0.17, 0.10, cp + Vector3(0.0, 0.10, 0.0), Color(0.94, 0.94, 0.92), 8)
	kit.commit(_roof_root(), 0.75, 0.3, true, "Scaffolding")


## Tower crane on a clear lot: lattice mast, jib, and a swinging load.
func _build_crane() -> void:
	var spot2: Vector2 = Vector2.ZERO
	var found: bool = false
	for ring_i in range(6):
		if found:
			break
		var ring_r: float = 80.0 + float(ring_i) * 75.0
		for ang_i in range(8):
			var ang: float = float(ang_i) * TAU / 8.0 + float(ring_i) * 0.39
			var cand: Vector2 = RESPRAY_ANCHOR + Vector2(sin(ang) * ring_r, cos(ang) * ring_r)
			if WorldData.is_water(cand):
				continue
			var blocked: bool = false
			for bi in range(WorldData.buildings.size()):
				if WorldData.buildings[bi].bounds.grow(9.0).has_point(cand):
					blocked = true
					break
			if blocked:
				continue
			var rhit: Dictionary = WorldData.nearest_road(cand, 26.0)
			if not rhit.is_empty() and float(rhit["distance"]) < 13.0:
				continue
			spot2 = cand
			found = true
			break
	if not found:
		return
	_crane_spot = spot2
	var gy: float = WorldData.driving_surface_height(spot2)
	var root: Node3D = Node3D.new()
	root.name = "TowerCrane"
	root.position = Vector3(spot2.x, gy, spot2.y)
	root.rotation.y = 0.7
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var yel: Color = Color(0.92, 0.68, 0.18)
	kit.box(Vector3(3.6, 0.8, 3.6), Vector3(0.0, 0.4, 0.0), Color(0.55, 0.55, 0.53))
	for px: float in [-0.55, 0.55]:
		for pz: float in [-0.55, 0.55]:
			kit.box(Vector3(0.18, 26.0, 0.18), Vector3(px, 13.8, pz), yel)
	for lvl in range(9):
		var ly2: float = 2.5 + float(lvl) * 3.0
		kit.box(Vector3(1.3, 0.14, 0.14), Vector3(0.0, ly2, -0.55), yel)
		kit.box(Vector3(1.3, 0.14, 0.14), Vector3(0.0, ly2, 0.55), yel)
		kit.box(Vector3(0.14, 0.14, 1.3), Vector3(-0.55, ly2, 0.0), yel)
		kit.box(Vector3(0.14, 0.14, 1.3), Vector3(0.55, ly2, 0.0), yel)
	kit.box(Vector3(0.34, 3.2, 0.34), Vector3(0.0, 28.2, 0.0), yel)
	kit.box(Vector3(21.0, 0.24, 0.24), Vector3(9.5, 27.0, 0.0), yel)
	kit.box(Vector3(21.0, 0.24, 0.24), Vector3(9.5, 27.0, 0.55), yel)
	for seg in range(7):
		var sx2: float = 2.5 + float(seg) * 3.0
		kit.box(Vector3(0.12, 0.9, 0.12), Vector3(sx2, 26.6, 0.28), yel, Vector3(0.0, 0.0, 0.5))
	kit.box(Vector3(7.5, 0.24, 0.24), Vector3(-4.2, 27.0, 0.0), yel)
	kit.box(Vector3(1.4, 2.2, 1.2), Vector3(-7.6, 26.2, 0.0), Color(0.45, 0.45, 0.47))
	kit.box(Vector3(1.5, 1.3, 1.3), Vector3(0.9, 26.1, 0.4), Color(0.20, 0.30, 0.38))
	kit.box(Vector3(19.5, 0.07, 0.07), Vector3(9.6, 28.5, 0.14), Color(0.30, 0.30, 0.33), Vector3(0.0, 0.0, 0.105))
	kit.box(Vector3(7.0, 0.07, 0.07), Vector3(-3.8, 28.3, 0.14), Color(0.30, 0.33, 0.36), Vector3(0.0, 0.0, -0.16))
	kit.commit(root, 0.55, 0.4, true, "Crane")
	_crane_pivot = Node3D.new()
	_crane_pivot.name = "CraneLoadPivot"
	_crane_pivot.position = Vector3(14.0, 26.9, 0.28)
	root.add_child(_crane_pivot)
	var ckit: MeshKit = MeshKit.new()
	ckit.cylinder(0.035, 12.0, Vector3(0.0, -6.0, 0.0), Color(0.25, 0.25, 0.28), 5)
	ckit.box(Vector3(6.0, 0.32, 0.32), Vector3(0.0, -12.4, -0.5), Color(0.45, 0.48, 0.52))
	ckit.box(Vector3(6.0, 0.32, 0.32), Vector3(0.0, -12.4, 0.5), Color(0.45, 0.48, 0.52))
	ckit.box(Vector3(6.0, 0.28, 0.28), Vector3(0.0, -12.05, 0.0), Color(0.50, 0.53, 0.57))
	ckit.box(Vector3(0.14, 0.8, 1.3), Vector3(-1.8, -11.9, 0.0), Color(0.30, 0.30, 0.33))
	ckit.box(Vector3(0.14, 0.8, 1.3), Vector3(1.8, -11.9, 0.0), Color(0.30, 0.30, 0.33))
	ckit.commit(_crane_pivot, 0.5, 0.5, true, "SwingingLoad")
	_crane_beacon_mat = MeshKit.glow_material(Color(1.0, 0.22, 0.18), 2.0)
	var cb := MeshInstance3D.new()
	cb.name = "CraneBeacon"
	var cbm := SphereMesh.new()
	cbm.radius = 0.22
	cbm.height = 0.44
	cbm.radial_segments = 8
	cbm.rings = 5
	cb.mesh = cbm
	cb.material_override = _crane_beacon_mat
	cb.position = Vector3(0.0, 29.95, 0.0)
	cb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(cb)


## Distant skyline silhouette ring and a mountain arc beyond the bay —
## one merged draw call and a few shared-mesh cones, fog-softened.
func _build_skyline() -> void:
	var kit: MeshKit = MeshKit.new()
	var tones: Array[Color] = [Color(0.17, 0.20, 0.26), Color(0.20, 0.23, 0.29), Color(0.14, 0.17, 0.22)]
	for k in range(76):
		var h1: float = _roof_hash(k, 5.0)
		if h1 < 0.22:
			continue
		var ang: float = float(k) * TAU / 76.0 + (h1 - 0.5) * 0.05
		var radius: float = 2320.0 + _roof_hash(k, 6.0) * 260.0
		var hh: float = 14.0 + _roof_hash(k, 7.0) * _roof_hash(k, 7.0) * 46.0
		var ww: float = 30.0 + _roof_hash(k, 8.0) * 36.0
		var pos: Vector3 = Vector3(RESPRAY_ANCHOR.x + sin(ang) * radius, hh * 0.5 - 2.0, RESPRAY_ANCHOR.y + cos(ang) * radius)
		kit.box(Vector3(ww, hh, ww * 0.8), pos, tones[k % 3], Vector3(0.0, ang, 0.0))
		_skyline_boxes += 1
	kit.commit(_roof_root(), 1.0, 0.0, false, "SkylineRing")
	var mm: CylinderMesh = CylinderMesh.new()
	mm.top_radius = 0.5
	mm.bottom_radius = 300.0
	mm.height = 210.0
	mm.radial_segments = 7
	var mmat: StandardMaterial3D = StandardMaterial3D.new()
	mmat.albedo_color = Color(0.33, 0.39, 0.48)
	mmat.roughness = 1.0
	for k2 in range(7):
		var ang2: float = deg_to_rad(115.0 + float(k2) * 17.0)
		var mnt := MeshInstance3D.new()
		mnt.name = "FarMountain"
		mnt.mesh = mm
		mnt.material_override = mmat
		var rr: float = 2850.0 + _roof_hash(k2, 9.0) * 300.0
		mnt.position = Vector3(RESPRAY_ANCHOR.x + sin(ang2) * rr, 60.0, RESPRAY_ANCHOR.y + cos(ang2) * rr)
		mnt.scale = Vector3(1.0 + _roof_hash(k2, 10.0) * 0.7, 0.8 + _roof_hash(k2, 11.0) * 0.65, 1.0)
		mnt.rotation.y = _roof_hash(k2, 12.0) * TAU
		mnt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mnt)
		_mountain_count += 1


## Animate the rooftop pack: beacon wave, chimney smoke, sign pulse,
## helipad lights and the crane's swinging load.
func _update_rooftops(delta: float) -> void:
	_roof_t += delta
	for bi in range(_beacon_nodes.size()):
		var bn: MeshInstance3D = _beacon_nodes[bi]
		if bn != null:
			var bs: float = 0.85 + 0.45 * (0.5 + 0.5 * sin(_roof_t * 2.2 - float(bi) * 0.65))
			bn.scale = Vector3.ONE * bs
	for pv: Variant in _chimney_puffs:
		var pd: Dictionary = pv as Dictionary
		var node: MeshInstance3D = pd["node"] as MeshInstance3D
		var pmat2: StandardMaterial3D = pd["mat"] as StandardMaterial3D
		var base: Vector3 = pd["base"] as Vector3
		if node == null:
			continue
		var ph: float = float(pd["phase"])
		var p: float = fmod(_roof_t * 0.14 + ph, 1.0)
		node.position = base + Vector3(sin((ph + p) * 9.0) * 0.25 * p + p * 1.3, p * 2.7, cos((ph + p) * 7.0) * 0.18 * p)
		var ps: float = 0.5 + p * 1.9
		node.scale = Vector3.ONE * ps
		if pmat2 != null:
			pmat2.albedo_color = Color(0.82, 0.82, 0.84, (1.0 - p) * 0.34)
	for mi in range(_sign_mats.size()):
		_sign_mats[mi].emission_energy_multiplier = 1.7 + sin(_roof_t * 1.6 + float(mi) * 1.7) * 0.35
	if _helipad_mat != null:
		_helipad_mat.emission_energy_multiplier = 1.7 + sin(_roof_t * 2.6) * 0.8
	if _crane_pivot != null:
		_crane_pivot.rotation.z = sin(_roof_t * 0.5) * 0.05
		_crane_pivot.rotation.x = sin(_roof_t * 0.37 + 1.0) * 0.03
	if _crane_beacon_mat != null:
		_crane_beacon_mat.emission_energy_multiplier = 1.2 + (0.5 + 0.5 * sin(_roof_t * 3.1)) * 1.6


## Ambient people set-pieces: a bus-stop queue, two travellers
## scanning both ways at a crossing, a tourist flashing photos at
## the lighthouse, a phone-zombie pacing the pavement, a kid with
## a balloon on the beach, the hot-dog queue, and three figures
## who materialise under the awning when it rains.
func _make_figure(jacket: Color, pants: Color, skin: Color, hair: Color, style: int) -> PedMesh:
	var ped: PedMesh = PedMesh.new()
	ped.setup(jacket, pants, skin, hair, false, style, randi())
	return ped


func _add_swayer(ped: PedMesh, phase: float, amp: float, freq: float) -> void:
	_swayers.append({"node": ped, "yaw0": ped.rotation.y, "phase": phase, "amp": amp, "freq": freq})


func _build_crowd() -> void:
	var skins: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.78, 0.58, 0.42), Color(0.55, 0.38, 0.26), Color(0.35, 0.24, 0.17)]
	var hairs: Array[Color] = [Color(0.16, 0.11, 0.08), Color(0.35, 0.22, 0.12), Color(0.55, 0.42, 0.28), Color(0.12, 0.12, 0.13)]
	# Bus-stop queue.
	var bus_root: Node3D = get_node_or_null("BusStop") as Node3D
	if bus_root != null:
		var bus_jackets: Array[Color] = [Color(0.70, 0.25, 0.22), Color(0.25, 0.40, 0.70), Color(0.30, 0.55, 0.35)]
		for qi in range(3):
			var qped: PedMesh = _make_figure(bus_jackets[qi], Color(0.16, 0.16, 0.20), skins[qi % skins.size()], hairs[(qi + 1) % hairs.size()], qi % 4)
			add_child(qped)
			var qpos: Vector3 = bus_root.global_transform * Vector3(-0.85 + float(qi) * 0.85, 0.0, 0.35)
			qpos.y = WorldData.driving_surface_height(Vector2(qpos.x, qpos.z))
			qped.global_position = qpos
			var qfront: Vector3 = bus_root.global_transform.basis.z
			qped.look_at(qpos + Vector3(qfront.x, 0.0, qfront.z), Vector3.UP)
			_bus_peds.append(qped)
			_add_swayer(qped, float(qi) * 2.1, 0.09, 0.4)
	# Crossing waiters scanning both ways.
	var chit: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR, 60.0)
	if not chit.is_empty():
		var croad: RoadData = chit["road"] as RoadData
		var coff: float = float(chit["offset"])
		var cpt: Vector2 = croad.point_at_offset(coff)
		var cdir: Vector2 = croad.direction_at_offset(coff)
		var cperp: Vector2 = Vector2(-cdir.y, cdir.x)
		for wi in range(2):
			var wsign: float = 1.0 if wi == 0 else -1.0
			var wpos2: Vector2 = cpt + cperp * 5.4 * wsign + cdir * float(wi) * 1.6
			var wped: PedMesh = _make_figure(Color(0.55, 0.45, 0.25) if wi == 0 else Color(0.30, 0.30, 0.55), Color(0.20, 0.18, 0.16), skins[(wi + 2) % skins.size()], hairs[wi % hairs.size()], wi + 1)
			add_child(wped)
			wped.global_position = Vector3(wpos2.x, WorldData.driving_surface_height(wpos2), wpos2.y)
			var to_road: Vector2 = (cpt - wpos2).normalized()
			wped.rotation.y = atan2(-to_road.x, -to_road.y)
			_cross_peds.append(wped)
			_add_swayer(wped, float(wi) * 1.3, 0.55, 0.5)
		# Phone zombie pacing the same footpath.
		var za: Vector2 = croad.point_at_offset(coff) + cperp * 4.6
		var zb: Vector2 = croad.point_at_offset(clampf(coff + 20.0, 0.0, croad.length)) + cperp * 4.6
		var zped: PedMesh = _make_figure(Color(0.45, 0.30, 0.55), Color(0.14, 0.14, 0.18), skins[1], hairs[3], 2)
		add_child(zped)
		var zphone := MeshInstance3D.new()
		var zpm := BoxMesh.new()
		zpm.size = Vector3(0.09, 0.16, 0.02)
		zphone.mesh = zpm
		zphone.material_override = MeshKit.glow_material(Color(0.65, 0.80, 1.0), 1.3)
		zphone.position = Vector3(0.08, 1.12, -0.34)
		zphone.rotation.x = -0.7
		zped.add_child(zphone)
		_zombie = {"node": zped, "a": Vector3(za.x, 0.0, za.y), "b": Vector3(zb.x, 0.0, zb.y), "t": 0.15, "len": maxf(za.distance_to(zb), 0.1)}
	# Tourist photographer at the lighthouse.
	if _lighthouse_pos != Vector2.ZERO:
		var dir_out: Vector2 = (_lighthouse_pos - RESPRAY_ANCHOR).normalized()
		var theo2: Vector2 = _lighthouse_pos + dir_out * 5.0
		if WorldData.is_water(theo2):
			theo2 = _lighthouse_pos + dir_out * 2.0
		var tped: PedMesh = _make_figure(Color(0.85, 0.60, 0.25), Color(0.80, 0.75, 0.65), skins[0], hairs[2], 0)
		add_child(tped)
		tped.global_position = Vector3(theo2.x, WorldData.driving_surface_height(theo2), theo2.y)
		tped.look_at(tped.global_position + Vector3(dir_out.x, 0.0, dir_out.y), Vector3.UP)
		var cam_box := MeshInstance3D.new()
		var cbm2 := BoxMesh.new()
		cbm2.size = Vector3(0.24, 0.15, 0.13)
		cam_box.mesh = cbm2
		var cam_mat: StandardMaterial3D = StandardMaterial3D.new()
		cam_mat.albedo_color = Color(0.10, 0.10, 0.12)
		cam_mat.roughness = 0.4
		cam_box.material_override = cam_mat
		cam_box.position = Vector3(0.0, 1.42, -0.32)
		tped.add_child(cam_box)
		_photo_flash = MeshInstance3D.new()
		var fsm := SphereMesh.new()
		fsm.radius = 0.09
		fsm.height = 0.18
		fsm.radial_segments = 8
		fsm.rings = 5
		_photo_flash.mesh = fsm
		_photo_flash.material_override = MeshKit.glow_material(Color(1.0, 0.98, 0.92), 3.0)
		_photo_flash.position = Vector3(0.0, 1.44, -0.44)
		_photo_flash.scale = Vector3.ONE * 0.001
		_photo_flash.visible = false
		tped.add_child(_photo_flash)
		_add_swayer(tped, 0.7, 0.08, 0.3)
	# Kid with a balloon, walking the back of the beach with an adult.
	if _beach_land != Vector2.ZERO and _beach_dir != Vector2.ZERO:
		var along2: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
		var centre2: Vector2 = _beach_land - _beach_dir * 6.0
		var a2: Vector3 = Vector3(centre2.x - along2.x * 7.0, 0.0, centre2.y - along2.y * 7.0)
		var b2: Vector3 = Vector3(centre2.x + along2.x * 7.0, 0.0, centre2.y + along2.y * 7.0)
		var aped: PedMesh = _make_figure(Color(0.75, 0.35, 0.30), Color(0.85, 0.78, 0.60), skins[2], hairs[0], 1)
		add_child(aped)
		var kped: PedMesh = _make_figure(Color(0.30, 0.65, 0.85), Color(0.90, 0.55, 0.25), skins[0], hairs[1], 3)
		kped.scale = Vector3.ONE * 0.62
		add_child(kped)
		var balloon := MeshInstance3D.new()
		balloon.name = "KidBalloon"
		var blm := SphereMesh.new()
		blm.radius = 0.27
		blm.height = 0.54
		blm.radial_segments = 12
		blm.rings = 8
		balloon.mesh = blm
		var blmat: StandardMaterial3D = StandardMaterial3D.new()
		blmat.albedo_color = Color(0.92, 0.22, 0.30)
		blmat.roughness = 0.25
		blmat.metallic = 0.15
		balloon.material_override = blmat
		balloon.scale = Vector3(1.0, 1.12, 1.0)
		add_child(balloon)
		var bstring := MeshInstance3D.new()
		bstring.name = "BalloonString"
		var stm := CylinderMesh.new()
		stm.top_radius = 0.008
		stm.bottom_radius = 0.008
		stm.height = 1.0
		stm.radial_segments = 4
		bstring.mesh = stm
		var smat2: StandardMaterial3D = StandardMaterial3D.new()
		smat2.albedo_color = Color(0.9, 0.9, 0.9)
		bstring.material_override = smat2
		bstring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bstring)
		_beach_pair = {"adult": aped, "kid": kped, "balloon": balloon, "string": bstring, "a": a2, "b": b2, "t": 0.3, "len": 14.0}
	# Hot-dog queue at the cart.
	if _hotdog_cart != null:
		var cart_jackets: Array[Color] = [Color(0.35, 0.55, 0.65), Color(0.65, 0.45, 0.30), Color(0.45, 0.35, 0.55)]
		for fi in range(3):
			var fped: PedMesh = _make_figure(cart_jackets[fi], Color(0.18, 0.16, 0.20), skins[(fi + 1) % skins.size()], hairs[(fi + 2) % hairs.size()], fi % 4)
			add_child(fped)
			var fpos: Vector3 = _hotdog_cart.global_transform * Vector3(float(fi) * 0.12, 0.0, 1.6 + float(fi) * 0.85)
			fpos.y = WorldData.driving_surface_height(Vector2(fpos.x, fpos.z))
			fped.global_position = fpos
			fped.look_at(_hotdog_cart.global_position + Vector3(0.0, 0.0, 0.0), Vector3.UP)
			_food_peds.append(fped)
			_add_swayer(fped, float(fi) * 1.7, 0.05, 0.35)
	# Rain-shelter awning and the figures who appear under it when wet.
	var sh_cands: Array[Vector2] = [RESPRAY_ANCHOR + Vector2(8.0, -7.0), RESPRAY_ANCHOR + Vector2(-12.0, 9.0), RESPRAY_ANCHOR + Vector2(24.0, 16.0), RESPRAY_ANCHOR + Vector2(-30.0, -18.0)]
	var sh_spot: Vector2 = Vector2.ZERO
	for cand2: Vector2 in sh_cands:
		if WorldData.is_water(cand2):
			continue
		var inside_b: bool = false
		for sbi in range(WorldData.buildings.size()):
			if WorldData.buildings[sbi].bounds.grow(1.5).has_point(cand2):
				inside_b = true
				break
		if not inside_b:
			sh_spot = cand2
			break
	if sh_spot != Vector2.ZERO:
		var sroot: Node3D = Node3D.new()
		sroot.name = "RainShelter"
		sroot.position = Vector3(sh_spot.x, WorldData.driving_surface_height(sh_spot), sh_spot.y)
		sroot.rotation.y = atan2(RESPRAY_ANCHOR.x - sh_spot.x, RESPRAY_ANCHOR.y - sh_spot.y)
		add_child(sroot)
		var skit: MeshKit = MeshKit.new()
		for sx2: float in [-1.35, 1.35]:
			skit.cylinder(0.045, 2.35, Vector3(sx2, 1.17, 0.85), Color(0.28, 0.30, 0.34), 7)
			skit.cylinder(0.045, 2.15, Vector3(sx2, 1.07, -0.85), Color(0.28, 0.30, 0.34), 7)
		skit.box(Vector3(3.2, 0.07, 2.1), Vector3(0.0, 2.32, 0.0), Color(0.72, 0.30, 0.28), Vector3(0.14, 0.0, 0.0))
		skit.box(Vector3(3.2, 0.05, 0.5), Vector3(0.0, 2.18, 0.95), Color(0.92, 0.90, 0.86), Vector3(0.14, 0.0, 0.0))
		skit.box(Vector3(2.5, 0.08, 0.45), Vector3(0.0, 0.48, -0.55), Color(0.55, 0.42, 0.28))
		skit.commit(sroot, 0.7, 0.2, true, "Awning")
		var sh_jackets: Array[Color] = [Color(0.25, 0.35, 0.60), Color(0.60, 0.30, 0.30), Color(0.35, 0.45, 0.30)]
		for hi in range(3):
			var hped: PedMesh = _make_figure(sh_jackets[hi], Color(0.15, 0.15, 0.18), skins[hi % skins.size()], hairs[(hi + 3) % hairs.size()], hi % 4)
			sroot.add_child(hped)
			hped.position = Vector3(-0.85 + float(hi) * 0.85, 0.0, 0.15 - float(hi % 2) * 0.3)
			hped.rotation.y = PI
			_shelter_figs.append(hped)
			_add_swayer(hped, float(hi) * 2.6, 0.05, 0.3)


## True when the rain is heavy enough for folk to shelter.
func _shelter_up(amount: float) -> bool:
	return amount > 0.35


## Animate the ambient crowd: swayers idle, the photographer flashes,
## the phone zombie walks, the beach pair strolls, shelter fills.
func _update_crowd(delta: float) -> void:
	_crowd_t += delta
	for sv: Variant in _swayers:
		var sd: Dictionary = sv as Dictionary
		var sn: PedMesh = sd["node"] as PedMesh
		if sn == null or not is_instance_valid(sn):
			continue
		if sn.get_parent() == null or not sn.visible:
			continue
		if _beach_pair.get("adult", null) == sn or _beach_pair.get("kid", null) == sn:
			continue
		if not _zombie.is_empty() and _zombie.get("node", null) == sn:
			continue
		sn.rotation.y = float(sd["yaw0"]) + sin(_crowd_t * float(sd["freq"]) + float(sd["phase"])) * float(sd["amp"])
		sn.animate(delta, 0.0, false, 0.0, false, false)
	if _photo_flash != null:
		var pp: float = fmod(_crowd_t * 0.14 + 0.3, 1.0)
		if pp < 0.06:
			_photo_flash.visible = true
			_photo_flash.scale = Vector3.ONE * (2.4 * pp / 0.06)
		else:
			_photo_flash.visible = false
			_photo_flash.scale = Vector3.ONE * 0.001
	if not _zombie.is_empty():
		var zn: PedMesh = _zombie["node"] as PedMesh
		var za: Vector3 = _zombie["a"] as Vector3
		var zb: Vector3 = _zombie["b"] as Vector3
		var zt: float = float(_zombie["t"]) + delta * 1.25 / maxf(float(_zombie["len"]), 0.1)
		_zombie["t"] = zt
		var zph: float = zt - floor(zt)
		var ztri: float = zph * 2.0
		var zf: float = ztri if ztri < 1.0 else 2.0 - ztri
		var zsign: float = 1.0 if zph < 0.5 else -1.0
		var zp: Vector3 = za.lerp(zb, zf)
		zp.y = WorldData.driving_surface_height(Vector2(zp.x, zp.z)) + absf(sin(zt * 22.0)) * 0.03
		zn.global_position = zp
		var ztrav: Vector3 = (zb - za) * zsign
		zn.rotation = Vector3(0.16, atan2(-ztrav.x, -ztrav.z), 0.0)
		zn.animate(delta, 1.25, false, 0.0, false, false)
	if not _beach_pair.is_empty():
		var aped2: PedMesh = _beach_pair["adult"] as PedMesh
		var kped2: PedMesh = _beach_pair["kid"] as PedMesh
		var bln: MeshInstance3D = _beach_pair["balloon"] as MeshInstance3D
		var bst: MeshInstance3D = _beach_pair["string"] as MeshInstance3D
		var pa: Vector3 = _beach_pair["a"] as Vector3
		var pb: Vector3 = _beach_pair["b"] as Vector3
		var bt: float = float(_beach_pair["t"]) + delta * 1.1 / maxf(float(_beach_pair["len"]), 0.1)
		_beach_pair["t"] = bt
		var bph: float = bt - floor(bt)
		var btri: float = bph * 2.0
		var bf: float = btri if btri < 1.0 else 2.0 - btri
		var bsign: float = 1.0 if bph < 0.5 else -1.0
		var centre: Vector3 = pa.lerp(pb, bf)
		var trav: Vector3 = (pb - pa) * bsign
		var sea3: Vector3 = Vector3(_beach_dir.x, 0.0, _beach_dir.y)
		var apos: Vector3 = centre
		apos.y = WorldData.driving_surface_height(Vector2(apos.x, apos.z))
		aped2.global_position = apos
		aped2.rotation.y = atan2(-trav.x, -trav.z)
		aped2.animate(delta, 1.1, false, 0.0, false, false)
		var kpos: Vector3 = apos + sea3 * 0.85 + trav.normalized() * 0.55
		kpos.y = WorldData.driving_surface_height(Vector2(kpos.x, kpos.z))
		kped2.global_position = kpos
		kped2.rotation.y = atan2(-trav.x, -trav.z)
		kped2.animate(delta, 1.5, false, 0.0, false, false)
		var hand: Vector3 = kpos + Vector3(0.0, 0.55, 0.0) + trav.normalized() * 0.12
		var bpos: Vector3 = hand + Vector3(sin(_crowd_t * 0.9 + 1.0) * 0.32, 1.18 + sin(_crowd_t * 1.35) * 0.07, cos(_crowd_t * 0.77) * 0.28)
		bln.global_position = bpos
		var dirv: Vector3 = bpos - hand
		var ln2: float = maxf(dirv.length(), 0.01)
		bst.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, dirv.normalized())).scaled(Vector3(1.0, ln2, 1.0)), hand + dirv * 0.5)
	var shelter_up: bool = _shelter_up(sky_controller.rain_amount if sky_controller != null else 0.0)
	for fig: Node3D in _shelter_figs:
		if fig != null and is_instance_valid(fig):
			fig.visible = shelter_up


## Street furniture pass: hydrants, bins, benches, bollards,
## planters and manholes scattered along the footpaths near the
## respray, merged into one static mesh, plus zebra crossings
## where folk actually cross.
func _build_street_furniture() -> void:
	var root: Node3D = Node3D.new()
	root.name = "StreetFurniture"
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var placed: Dictionary = {"hydrant": 0, "bin": 0, "bench": 0, "bollard": 0, "planter": 0, "manhole": 0}
	var caps: Dictionary = {"hydrant": 16, "bin": 22, "bench": 12, "bollard": 24, "planter": 10, "manhole": 14}
	var road_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 340.0, 48)
	var serial: int = 0
	for ri: int in road_ids:
		var road: RoadData = WorldData.roads[ri]
		var off: float = 8.0
		while off < road.length - 8.0:
			off += randf_range(26.0, 44.0)
			var kind: String = "bin"
			var pick: int = serial % 10
			if pick <= 1:
				kind = "hydrant"
			elif pick <= 4:
				kind = "bin"
			elif pick == 5:
				kind = "bench"
			elif pick <= 7:
				kind = "bollard"
			elif pick == 8:
				kind = "planter"
			else:
				kind = "manhole"
			serial += 1
			if int(placed[kind]) >= int(caps[kind]):
				continue
			var dir2: Vector2 = road.direction_at_offset(off)
			var perp2: Vector2 = Vector2(-dir2.y, dir2.x)
			var side2: float = 1.0 if serial % 2 == 0 else -1.0
			var pt2: Vector2 = road.point_at_offset(off)
			if kind == "manhole":
				var mp2: Vector2 = pt2 + perp2 * side2 * road.width * 0.25
				if WorldData.is_water(mp2):
					continue
				var my2: float = WorldData.driving_surface_height(mp2)
				kit.cylinder(0.36, 0.03, Vector3(mp2.x, my2 + 0.02, mp2.y), Color(0.16, 0.16, 0.17), 10)
				placed[kind] = int(placed[kind]) + 1
				continue
			var fp2: Vector2 = pt2 + perp2 * side2 * (road.width * 0.5 + 2.1)
			if WorldData.is_water(fp2):
				continue
			var inside_f: bool = false
			for fbi in range(WorldData.buildings.size()):
				if WorldData.buildings[fbi].bounds.grow(1.3).has_point(fp2):
					inside_f = true
					break
			if inside_f:
				continue
			var gy2: float = WorldData.driving_surface_height(fp2)
			var base2: Vector3 = Vector3(fp2.x, gy2, fp2.y)
			var yaw2: float = atan2(dir2.x, dir2.y) + (0.0 if side2 > 0.0 else PI)
			var bas2: Basis = Basis(Vector3.UP, yaw2)
			if kind == "hydrant":
				kit.cylinder(0.09, 0.42, base2 + Vector3(0.0, 0.21, 0.0), Color(0.75, 0.16, 0.14), 8)
				kit.cylinder(0.11, 0.10, base2 + Vector3(0.0, 0.47, 0.0), Color(0.75, 0.16, 0.14), 8)
				kit.sphere(0.07, base2 + Vector3(0.0, 0.55, 0.0), Color(0.85, 0.80, 0.35), 7, 4)
			elif kind == "bin":
				kit.cylinder(0.27, 0.68, base2 + Vector3(0.0, 0.34, 0.0), Color(0.22, 0.28, 0.24), 9)
				kit.cylinder(0.30, 0.07, base2 + Vector3(0.0, 0.71, 0.0), Color(0.16, 0.20, 0.18), 9)
			elif kind == "bench":
				kit.box(Vector3(1.8, 0.07, 0.45), base2 + bas2 * Vector3(0.0, 0.46, 0.0), Color(0.45, 0.32, 0.20), Vector3(0.0, yaw2, 0.0))
				kit.box(Vector3(1.8, 0.38, 0.06), base2 + bas2 * Vector3(0.0, 0.72, 0.24), Color(0.45, 0.32, 0.20), Vector3(-0.15, yaw2, 0.0))
				for lx2: float in [-0.75, 0.75]:
					kit.box(Vector3(0.08, 0.46, 0.40), base2 + bas2 * Vector3(lx2, 0.23, 0.0), Color(0.20, 0.20, 0.22), Vector3(0.0, yaw2, 0.0))
			elif kind == "bollard":
				kit.cylinder(0.07, 0.78, base2 + Vector3(0.0, 0.39, 0.0), Color(0.45, 0.47, 0.50), 7)
				kit.cylinder(0.078, 0.09, base2 + Vector3(0.0, 0.62, 0.0), Color(0.90, 0.85, 0.40), 7)
			elif kind == "planter":
				kit.box(Vector3(1.5, 0.5, 0.65), base2 + bas2 * Vector3(0.0, 0.25, 0.0), Color(0.60, 0.58, 0.55), Vector3(0.0, yaw2, 0.0))
				for shx2: float in [-0.45, 0.0, 0.45]:
					kit.sphere(0.32, base2 + bas2 * Vector3(shx2, 0.60, 0.0), Color(0.22, 0.42, 0.20), 7, 4)
			placed[kind] = int(placed[kind]) + 1
	for cs2: Vector2 in [RESPRAY_ANCHOR + Vector2(18.0, 0.0), RESPRAY_ANCHOR + Vector2(-24.0, 12.0), RESPRAY_ANCHOR + Vector2(6.0, -20.0)]:
		var hit2: Dictionary = WorldData.nearest_road(cs2, 40.0)
		if hit2.is_empty():
			continue
		var crd2: RoadData = hit2["road"] as RoadData
		var cof2: float = float(hit2["offset"])
		if cof2 < 5.0 or cof2 > crd2.length - 5.0:
			continue
		var cdir2: Vector2 = crd2.direction_at_offset(cof2)
		var cperp2: Vector2 = Vector2(-cdir2.y, cdir2.x)
		var cyaw2: float = atan2(cdir2.x, cdir2.y)
		var cbase2: Vector2 = crd2.point_at_offset(cof2)
		for si2 in range(-3, 4):
			var sp2: Vector2 = cbase2 + cperp2 * float(si2) * 1.15
			var sy2: float = WorldData.driving_surface_height(sp2)
			kit.box(Vector3(0.55, 0.03, 2.4), Vector3(sp2.x, sy2 + 0.02, sp2.y), Color(0.88, 0.88, 0.86), Vector3(0.0, cyaw2, 0.0))
			_crossing_count += 1
	kit.commit(root, 0.72, 0.15, true, "Furniture")
	for fk: String in placed.keys():
		_furniture_count += int(placed[fk])


## Additive sun-glare billboard that blooms when you look toward
## the sun and fades as you look away.
func _build_sun_glare() -> void:
	_sun_glare_mat = StandardMaterial3D.new()
	_sun_glare_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_sun_glare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_sun_glare_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_sun_glare_mat.albedo_texture = CarMesh.glow_texture()
	_sun_glare_mat.albedo_color = Color(1.0, 0.92, 0.75, 0.0)
	_sun_glare_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_sun_glare_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_sun_glare_mat.disable_fog = true
	_sun_glare = MeshInstance3D.new()
	_sun_glare.name = "SunGlare"
	var gqm := QuadMesh.new()
	gqm.size = Vector2(260.0, 260.0)
	_sun_glare.mesh = gqm
	_sun_glare.material_override = _sun_glare_mat
	_sun_glare.top_level = true
	_sun_glare.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sun_glare.visible = false
	add_child(_sun_glare)


## Glare strength from view alignment with the sun and its height.
func _sun_glare_strength(align: float, elev: float) -> float:
	return clampf((align - 0.86) / 0.14, 0.0, 1.0) * clampf(elev * 3.0, 0.0, 1.0) * 0.32


func _update_sun_glare() -> void:
	if _sun_glare == null or sky_controller == null or not is_instance_valid(sky_controller) or sky_controller.sun == null:
		return
	var cam_now: Camera3D = camera_rig.camera if in_vehicle and camera_rig != null and camera_rig.camera != null else (player.camera if player != null else null)
	if cam_now == null:
		return
	var to_sun: Vector3 = sky_controller.sun.global_transform.basis.z.normalized()
	var fwd3: Vector3 = -cam_now.global_transform.basis.z.normalized()
	var alpha2: float = _sun_glare_strength(fwd3.dot(to_sun), to_sun.y)
	_sun_glare.visible = alpha2 > 0.004
	if _sun_glare.visible:
		var cam_pos: Vector3 = cam_now.global_position
		_sun_glare.global_position = cam_pos + to_sun * 700.0
		_sun_glare.look_at(cam_pos, Vector3.UP)
		var mc: Color = _sun_glare_mat.albedo_color
		mc.a = alpha2
		_sun_glare_mat.albedo_color = mc


## Cash bundles hidden around the city: twenty-four glowing
## wads on footpaths and landmarks. Drive or walk over one to
## bank it ($150 each, $1,000 for the lot).
func _build_bundles() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Bundles"
	add_child(root)
	var spots: Array[Vector2] = []
	if _beach_land != Vector2.ZERO:
		spots.append(_beach_land - _beach_dir * 3.0)
	if _lighthouse_pos != Vector2.ZERO:
		var ldir2: Vector2 = (_lighthouse_pos - RESPRAY_ANCHOR).normalized()
		spots.append(_lighthouse_pos + ldir2 * 3.0)
	var road_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 650.0, 80)
	var serial: int = 0
	for ri: int in road_ids:
		if spots.size() >= 24:
			break
		var road: RoadData = WorldData.roads[ri]
		var off: float = randf_range(10.0, 30.0)
		while off < road.length - 10.0 and spots.size() < 24:
			off += randf_range(70.0, 120.0)
			serial += 1
			if serial % 3 != 0:
				continue
			var dirb: Vector2 = road.direction_at_offset(off)
			var perpb: Vector2 = Vector2(-dirb.y, dirb.x)
			var sideb: float = 1.0 if serial % 2 == 0 else -1.0
			var pb: Vector2 = road.point_at_offset(off) + perpb * sideb * (road.width * 0.5 + 1.6)
			if WorldData.is_water(pb):
				continue
			var inside_bb: bool = false
			for bbi in range(WorldData.buildings.size()):
				if WorldData.buildings[bbi].bounds.grow(1.5).has_point(pb):
					inside_bb = true
					break
			if not inside_bb:
				spots.append(pb)
	var bmat: StandardMaterial3D = StandardMaterial3D.new()
	bmat.albedo_color = Color(0.30, 0.78, 0.42)
	bmat.emission_enabled = true
	bmat.emission = Color(0.30, 0.78, 0.42)
	bmat.emission_energy_multiplier = 0.55
	bmat.roughness = 0.45
	var band_mat: StandardMaterial3D = StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.92, 0.88, 0.72)
	band_mat.roughness = 0.6
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(0.44, 0.20, 0.30)
	var band_mesh := BoxMesh.new()
	band_mesh.size = Vector3(0.46, 0.21, 0.10)
	for bi in range(spots.size()):
		var spb: Vector2 = spots[bi]
		var gy3: float = WorldData.driving_surface_height(spb)
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(spb.x, gy3 + 0.55, spb.y)
		root.add_child(holder)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = bmesh
		mi2.material_override = bmat
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi2)
		var bd2 := MeshInstance3D.new()
		bd2.mesh = band_mesh
		bd2.material_override = band_mat
		bd2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(bd2)
		_bundles.append({"node": holder, "pos": holder.position, "base_y": gy3 + 0.55, "phase": float(bi) * 1.37, "taken": false})
	_bundles_total = _bundles.size()


## Bank the first untaken bundle within reach of `pos`; returns the payout.
func _collect_bundle_at(pos2: Vector3) -> int:
	for b: Dictionary in _bundles:
		if bool(b["taken"]):
			continue
		var bp: Vector3 = b["pos"] as Vector3
		if Vector2(bp.x, bp.z).distance_to(Vector2(pos2.x, pos2.z)) < 2.3 and absf(pos2.y - bp.y) < 3.0:
			b["taken"] = true
			var node: Node3D = b["node"] as Node3D
			if node != null:
				node.visible = false
			_bundles_banked += 1
			if player != null:
				player.change_cash(150, "bundle")
			_on_player_notice("Cash bundle! +$150 (%d/%d)" % [_bundles_banked, _bundles_total])
			if _bundles_total > 0 and _bundles_banked >= _bundles_total:
				if player != null:
					player.change_cash(1000, "bundle_bonus")
				_on_player_notice("Every bundle found! +$1,000 bonus")
			return 150
	return 0


func _update_bundles(delta: float) -> void:
	_bundle_clock += delta
	_bundle_check += delta
	for b: Dictionary in _bundles:
		if bool(b["taken"]):
			continue
		var node2: Node3D = b["node"] as Node3D
		if node2 == null or not is_instance_valid(node2):
			continue
		var ph2: float = float(b["phase"])
		node2.rotation.y = _bundle_clock * 1.6 + ph2
		node2.position.y = float(b["base_y"]) + sin(_bundle_clock * 2.0 + ph2) * 0.12
	if _bundle_check < 0.15:
		return
	_bundle_check = 0.0
	if player != null and is_instance_valid(player):
		_collect_bundle_at(player.global_position)
	if car != null and is_instance_valid(car):
		_collect_bundle_at(car.global_position)


## Stunt ramps: three wedge slopes with real colliders for
## getting air around the respray and on the beach.
func _build_ramps() -> void:
	var spots: Array[Dictionary] = [
		{"p": RESPRAY_ANCHOR + Vector2(34.0, -16.0), "yaw": 0.6},
		{"p": RESPRAY_ANCHOR + Vector2(-42.0, 26.0), "yaw": -2.2},
	]
	if _beach_land != Vector2.ZERO:
		spots.append({"p": _beach_land - _beach_dir * 2.0, "yaw": atan2(_beach_dir.x, _beach_dir.y) + PI})
	spots.append({"p": RESPRAY_ANCHOR + Vector2(-18.0, -34.0), "yaw": 2.4})
	var placed_r: int = 0
	for spec: Dictionary in spots:
		if placed_r >= 3:
			break
		var sp3: Vector2 = spec["p"] as Vector2
		if WorldData.is_water(sp3):
			continue
		var inside_r: bool = false
		for rbi in range(WorldData.buildings.size()):
			if WorldData.buildings[rbi].bounds.grow(2.5).has_point(sp3):
				inside_r = true
				break
		if inside_r:
			continue
		var gy4: float = WorldData.driving_surface_height(sp3)
		var root: Node3D = Node3D.new()
		root.name = "StuntRamp"
		root.position = Vector3(sp3.x, gy4 - 0.04, sp3.y)
		root.rotation.y = float(spec["yaw"])
		add_child(root)
		var kit: MeshKit = MeshKit.new()
		kit.box(Vector3(2.4, 0.18, 4.6), Vector3(0.0, 0.45, 0.0), Color(0.90, 0.45, 0.15), Vector3(0.42, 0.0, 0.0))
		kit.box(Vector3(2.4, 0.18, 0.5), Vector3(0.0, 0.09, 2.1), Color(0.92, 0.92, 0.90))
		for sr3: float in [-1.12, 1.12]:
			kit.box(Vector3(0.14, 0.95, 4.3), Vector3(sr3, 0.42, 0.1), Color(0.25, 0.26, 0.28), Vector3(0.30, 0.0, 0.0))
		kit.commit(root, 0.6, 0.2, true, "Ramp")
		var body3 := StaticBody3D.new()
		body3.name = "RampCollider"
		var shape3 := CollisionShape3D.new()
		var bshape := BoxShape3D.new()
		bshape.size = Vector3(2.4, 0.2, 4.6)
		shape3.shape = bshape
		shape3.position = Vector3(0.0, 0.45, 0.0)
		shape3.rotation.x = 0.42
		body3.add_child(shape3)
		root.add_child(body3)
		_ramps.append(root)
		placed_r += 1


## Shopfronts for the retail buildings near the respray: a lit
## window band, striped awning, door and coloured sign board
## facing the street, merged into a handful of static meshes.
func _build_shopfronts() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Shopfronts"
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var win_kits: Array[MeshKit] = [MeshKit.new(), MeshKit.new(), MeshKit.new()]
	var sign_colors: Array[Color] = [Color(0.85, 0.25, 0.20), Color(0.20, 0.45, 0.80), Color(0.95, 0.65, 0.15), Color(0.30, 0.70, 0.40), Color(0.70, 0.30, 0.70)]
	var placed_s: int = 0
	for b: BuildingData in WorldData.buildings:
		if placed_s >= 16:
			break
		if b.kind != 3 or b.center.distance_to(RESPRAY_ANCHOR) > 360.0:
			continue
		var hit: Dictionary = WorldData.nearest_road(b.center, 36.0)
		if hit.is_empty():
			continue
		var sroad: RoadData = hit["road"] as RoadData
		var rpt: Vector2 = sroad.point_at_offset(float(hit["offset"]))
		var dirf: Vector2 = rpt - b.center
		if dirf.length() < 0.5:
			continue
		dirf = dirf.normalized()
		var perpf: Vector2 = Vector2(-dirf.y, dirf.x)
		var ext_f: float = 0.0
		var perp_min: float = INF
		var perp_max: float = -INF
		for pnt: Vector2 in b.polygon:
			var rel: Vector2 = pnt - b.center
			ext_f = maxf(ext_f, rel.dot(dirf))
			var pv: float = rel.dot(perpf)
			perp_min = minf(perp_min, pv)
			perp_max = maxf(perp_max, pv)
		var width_f: float = clampf(perp_max - perp_min, 3.0, 16.0)
		var mid_f: float = (perp_max + perp_min) * 0.5
		var front2: Vector2 = b.center + dirf * (ext_f + 0.10) + perpf * mid_f
		if WorldData.is_water(front2):
			continue
		var gy5: float = WorldData.driving_surface_height(front2)
		var base5: Vector3 = Vector3(front2.x, gy5, front2.y)
		var yaw_f: float = atan2(dirf.x, dirf.y)
		var basf: Basis = Basis(Vector3.UP, yaw_f)
		kit.box(Vector3(width_f, 2.7, 0.16), base5 + basf * Vector3(0.0, 1.35, 0.0), Color(0.18, 0.16, 0.15), Vector3(0.0, yaw_f, 0.0))
		kit.box(Vector3(1.15, 2.25, 0.10), base5 + basf * Vector3(width_f * 0.28, 1.12, 0.10), Color(0.35, 0.22, 0.14), Vector3(0.0, yaw_f, 0.0))
		var tint_i: int = placed_s % 3
		var wkit: MeshKit = win_kits[tint_i]
		var nwin: int = clampi(int(width_f / 2.4), 2, 5)
		for wi2 in range(nwin):
			var wx: float = -width_f * 0.5 + width_f * (float(wi2) + 0.5) / float(nwin)
			if absf(wx - width_f * 0.28) < 1.0:
				continue
			wkit.box(Vector3(1.5, 1.6, 0.08), base5 + basf * Vector3(wx, 1.45, 0.10), Color(1.0, 1.0, 1.0), Vector3(0.0, yaw_f, 0.0))
		for si3 in range(4):
			var ax: float = -width_f * 0.5 + width_f * (float(si3) + 0.5) / 4.0
			var acol: Color = Color(0.78, 0.22, 0.18) if si3 % 2 == 0 else Color(0.92, 0.90, 0.84)
			kit.box(Vector3(width_f / 4.0, 0.07, 1.15), base5 + basf * Vector3(ax, 2.85, 0.55), acol, Vector3(0.38, yaw_f, 0.0))
		kit.box(Vector3(width_f * 0.8, 0.55, 0.14), base5 + basf * Vector3(0.0, 3.15, 0.06), sign_colors[placed_s % sign_colors.size()], Vector3(0.0, yaw_f, 0.0))
		placed_s += 1
	_shopfront_count = placed_s
	kit.commit(root, 0.6, 0.1, true, "Frames")
	var win_tints: Array[Color] = [Color(1.0, 0.82, 0.52), Color(0.72, 0.86, 1.0), Color(1.0, 0.94, 0.78)]
	for ti3 in range(3):
		var wm3: StandardMaterial3D = StandardMaterial3D.new()
		wm3.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm3.albedo_color = win_tints[ti3]
		var wnode: MeshInstance3D = win_kits[ti3].commit(root, 0.4, 0.0, false, "LitWindows")
		wnode.material_override = wm3


## Two cafe terraces by the shops: tables, parasols and folk
## standing about with takeaway cups, idly swaying.
func _build_cafes() -> void:
	var root: Node3D = Node3D.new()
	root.name = "CafeTerraces"
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var sites: Array[Vector2] = [RESPRAY_ANCHOR + Vector2(11.0, 9.0), RESPRAY_ANCHOR + Vector2(-16.0, -11.0), RESPRAY_ANCHOR + Vector2(20.0, -18.0), RESPRAY_ANCHOR + Vector2(-8.0, 18.0), RESPRAY_ANCHOR + Vector2(26.0, 14.0)]
	var skins2: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.78, 0.58, 0.42), Color(0.55, 0.38, 0.26)]
	var site_i: int = 0
	for sp: Vector2 in sites:
		if site_i >= 2:
			break
		if WorldData.is_water(sp):
			continue
		var inside_c: bool = false
		for cbi in range(WorldData.buildings.size()):
			if WorldData.buildings[cbi].bounds.grow(2.0).has_point(sp):
				inside_c = true
				break
		if inside_c:
			continue
		var gy6: float = WorldData.driving_surface_height(sp)
		var yaw_c: float = atan2(RESPRAY_ANCHOR.x - sp.x, RESPRAY_ANCHOR.y - sp.y)
		var basc: Basis = Basis(Vector3.UP, yaw_c)
		var basec: Vector3 = Vector3(sp.x, gy6, sp.y)
		for ti4 in range(2):
			var toff: Vector3 = basc * Vector3(float(ti4) * 2.6 - 1.3, 0.0, float(ti4 % 2) * 1.4)
			var tpos: Vector3 = basec + toff
			kit.cylinder(0.45, 0.05, tpos + Vector3(0.0, 0.72, 0.0), Color(0.92, 0.90, 0.86), 12)
			kit.cylinder(0.035, 0.72, tpos + Vector3(0.0, 0.36, 0.0), Color(0.30, 0.30, 0.32), 7)
			kit.cylinder(0.22, 0.04, tpos + Vector3(0.0, 0.02, 0.0), Color(0.30, 0.30, 0.32), 10)
			var pole := MeshInstance3D.new()
			var pm9 := CylinderMesh.new()
			pm9.top_radius = 0.03
			pm9.bottom_radius = 0.03
			pm9.height = 2.1
			pm9.radial_segments = 6
			pole.mesh = pm9
			var pmat9: StandardMaterial3D = StandardMaterial3D.new()
			pmat9.albedo_color = Color(0.25, 0.25, 0.27)
			pole.material_override = pmat9
			pole.position = tpos + Vector3(0.0, 1.45, 0.0)
			root.add_child(pole)
			var can := MeshInstance3D.new()
			var cm9 := CylinderMesh.new()
			cm9.top_radius = 0.06
			cm9.bottom_radius = 1.05
			cm9.height = 0.38
			cm9.radial_segments = 10
			can.mesh = cm9
			var cmat9: StandardMaterial3D = StandardMaterial3D.new()
			cmat9.albedo_color = Color(0.85, 0.55, 0.25) if (site_i + ti4) % 2 == 0 else Color(0.35, 0.55, 0.70)
			cmat9.roughness = 0.8
			can.material_override = cmat9
			can.position = tpos + Vector3(0.0, 2.35, 0.0)
			root.add_child(can)
			for fi4 in range(2):
				var fpos: Vector3 = tpos + basc * Vector3(-0.8 + float(fi4) * 1.6, 0.0, 0.75)
				var fgy: float = WorldData.driving_surface_height(Vector2(fpos.x, fpos.z))
				var fig: PedMesh = _make_figure(Color(0.55, 0.40, 0.30) if fi4 == 0 else Color(0.30, 0.45, 0.60), Color(0.18, 0.18, 0.22), skins2[(fi4 + site_i) % skins2.size()], Color(0.16, 0.11, 0.08), (fi4 + site_i) % 4)
				add_child(fig)
				fig.global_position = Vector3(fpos.x, fgy, fpos.z)
				fig.look_at(tpos + Vector3(0.0, fgy, 0.0), Vector3.UP)
				var cup := MeshInstance3D.new()
				var cum := CylinderMesh.new()
				cum.top_radius = 0.035
				cum.bottom_radius = 0.028
				cum.height = 0.09
				cum.radial_segments = 8
				cup.mesh = cum
				var cupmat: StandardMaterial3D = StandardMaterial3D.new()
				cupmat.albedo_color = Color(0.95, 0.93, 0.88)
				cup.material_override = cupmat
				cup.position = Vector3(0.24, 0.98, -0.30)
				cup.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fig.add_child(cup)
				_cafe_figs.append(fig)
				_add_swayer(fig, float(_cafe_figs.size()) * 1.9, 0.07, 0.35)
		site_i += 1
	kit.commit(root, 0.7, 0.1, true, "CafeTables")


## Festoon string lights: sagging spans of coloured bulbs over
## the street by the respray. One merged mesh with unshaded
## vertex colours, so they glow cheaply at night.
func _build_festoon_lights() -> void:
	var root: Node3D = Node3D.new()
	root.name = "FestoonLights"
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var spans: Array = []
	var road_hit: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR, 60.0)
	if not road_hit.is_empty():
		var rd: RoadData = road_hit["road"] as RoadData
		var off_h: float = float(road_hit["offset"])
		var dir_h: Vector2 = rd.direction_at_offset(off_h)
		var perp_h: Vector2 = Vector2(-dir_h.y, dir_h.x)
		var ctr: Vector2 = rd.point_at_offset(off_h)
		var half_w: float = rd.width * 0.5 + 2.5
		for li in range(3):
			var along: float = -9.0 + float(li) * 9.0
			var base_h: Vector2 = ctr + dir_h * along
			spans.append([base_h - perp_h * half_w, base_h + perp_h * half_w])
	var bulb_cols: Array[Color] = [Color(1.0, 0.80, 0.45), Color(1.0, 0.55, 0.55), Color(0.60, 0.85, 1.0), Color(0.65, 1.0, 0.70), Color(1.0, 0.95, 0.75)]
	var bulb_i: int = 0
	for span: Array in spans:
		var a2: Vector2 = span[0] as Vector2
		var b2: Vector2 = span[1] as Vector2
		var ay: float = WorldData.driving_surface_height(a2) + 5.4
		var by: float = WorldData.driving_surface_height(b2) + 5.4
		var pa: Vector3 = Vector3(a2.x, ay, a2.y)
		var pb: Vector3 = Vector3(b2.x, by, b2.y)
		kit.cylinder(0.06, 5.4, Vector3(a2.x, ay - 2.7, a2.y), Color(0.22, 0.22, 0.24), 7)
		kit.cylinder(0.06, 5.4, Vector3(b2.x, by - 2.7, b2.y), Color(0.22, 0.22, 0.24), 7)
		var span_len: float = a2.distance_to(b2)
		var n_bulbs: int = maxi(6, int(span_len / 0.9))
		for bi in range(n_bulbs + 1):
			var t: float = float(bi) / float(n_bulbs)
			var bp: Vector3 = pa.lerp(pb, t)
			bp.y -= sin(t * PI) * 0.85
			kit.sphere(0.07, bp, bulb_cols[bulb_i % bulb_cols.size()], 6, 3)
			bulb_i += 1
			_festoon_count += 1
	var inst: MeshInstance3D = kit.commit(root, 0.5, 0.0, false, "Festoons")
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(1.0, 1.0, 1.0)
	inst.material_override = mat


## Pooled rain rings: expanding ripples on the ground around
## the player or car while it rains.
func _build_rain_ripples() -> void:
	var root: Node3D = Node3D.new()
	root.name = "RainRipples"
	add_child(root)
	var rmesh := TorusMesh.new()
	rmesh.inner_radius = 0.42
	rmesh.outer_radius = 0.5
	rmesh.rings = 14
	rmesh.ring_segments = 5
	var rmat: StandardMaterial3D = StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(0.85, 0.92, 1.0, 0.4)
	rmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	rmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in range(18):
		var ring := MeshInstance3D.new()
		ring.mesh = rmesh
		ring.material_override = rmat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.top_level = true
		ring.visible = false
		add_child(ring)
		_ripples.append({"node": ring, "life": randf(), "max_life": randf_range(0.5, 0.9), "pos": Vector3.ZERO})


func _update_rain_ripples(delta: float) -> void:
	var rain_now: float = sky_controller.rain_amount if sky_controller != null else 0.0
	if rain_now < 0.25 or player == null:
		return
	_ripple_t += delta
	var center: Vector3 = player.global_position
	if in_vehicle and car != null:
		center = car.global_position
	for rp: Dictionary in _ripples:
		var node: Node3D = rp["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var life: float = float(rp["life"]) + delta
		if life >= float(rp["max_life"]):
			life = 0.0
			rp["max_life"] = randf_range(0.5, 0.9)
			var ang: float = randf() * TAU
			var dist_r: float = randf_range(2.0, 16.0)
			var px: float = center.x + cos(ang) * dist_r
			var pz: float = center.z + sin(ang) * dist_r
			var gy7: float = WorldData.driving_surface_height(Vector2(px, pz)) + 0.04
			rp["pos"] = Vector3(px, gy7, pz)
			node.global_position = rp["pos"] as Vector3
		rp["life"] = life
		var frac: float = life / maxf(float(rp["max_life"]), 0.01)
		var sc: float = lerpf(0.25, 1.5, frac)
		node.scale = Vector3(sc, sc, sc)
		node.visible = true


## The construction site under the tower crane: a concrete
## frame two floors up with rebar sprouting, a half-poured
## slab, hoarding, a site cabin and stacked materials.
func _build_construction_site() -> void:
	if _crane_spot == Vector2.ZERO:
		return
	var bas_rot: Basis = Basis(Vector3.UP, 0.7)
	var centre3: Vector3 = Vector3(_crane_spot.x, 0.0, _crane_spot.y) + bas_rot * Vector3(13.0, 0.0, 2.0)
	var gy8: float = WorldData.driving_surface_height(Vector2(centre3.x, centre3.z))
	var root: Node3D = Node3D.new()
	root.name = "ConstructionSite"
	root.position = Vector3(centre3.x, gy8, centre3.z)
	root.rotation.y = 0.7
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var conc: Color = Color(0.62, 0.62, 0.60)
	var conc_d: Color = Color(0.50, 0.50, 0.48)
	kit.box(Vector3(20.0, 0.3, 14.0), Vector3(0.0, 0.15, 0.0), conc_d)
	for cx8: float in [-9.0, -3.0, 3.0, 9.0]:
		for cz8: float in [-6.0, 0.0, 6.0]:
			kit.box(Vector3(0.55, 9.3, 0.55), Vector3(cx8, 4.95, cz8), conc)
			for rbx: float in [-0.15, 0.15]:
				kit.cylinder(0.03, 1.7, Vector3(cx8 + rbx, 10.45, cz8 + rbx), Color(0.45, 0.28, 0.18), 5)
	kit.box(Vector3(19.5, 0.35, 13.5), Vector3(0.0, 3.25, 0.0), conc)
	kit.box(Vector3(10.0, 0.35, 13.5), Vector3(-4.75, 6.4, 0.0), conc)
	for px8 in range(10):
		kit.box(Vector3(1.8, 0.08, 0.3), Vector3(-9.0 + float(px8) * 2.0, 6.75, 6.9), Color(0.55, 0.40, 0.25))
	var ply: Color = Color(0.72, 0.60, 0.42)
	for hx8 in range(-2, 3):
		if hx8 == 0:
			continue
		kit.box(Vector3(4.4, 2.2, 0.08), Vector3(float(hx8) * 4.5, 1.1, -7.6), ply)
		kit.box(Vector3(4.4, 2.2, 0.08), Vector3(float(hx8) * 4.5, 1.1, 7.6), ply)
	for hz8 in range(-1, 2):
		kit.box(Vector3(0.08, 2.2, 4.4), Vector3(-10.2, 1.1, float(hz8) * 4.5), ply)
		kit.box(Vector3(0.08, 2.2, 4.4), Vector3(10.2, 1.1, float(hz8) * 4.5), ply)
	kit.box(Vector3(5.0, 2.4, 2.2), Vector3(-12.5, 1.5, -4.0), Color(0.88, 0.87, 0.84))
	kit.box(Vector3(1.2, 0.8, 0.06), Vector3(-12.5, 1.7, -2.88), Color(0.15, 0.20, 0.26))
	kit.box(Vector3(3.2, 1.1, 1.2), Vector3(8.0, 0.85, 5.2), Color(0.70, 0.55, 0.38))
	kit.box(Vector3(2.6, 0.9, 1.1), Vector3(8.4, 0.75, -5.4), conc_d)
	kit.commit(root, 0.8, 0.05, true, "SiteFrame")


## Roadworks by the respray: a taper of cones funnelling
## traffic past a striped barrier with a flashing amber beacon.
func _build_roadworks() -> void:
	var hit: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR + Vector2(36.0, 6.0), 50.0)
	if hit.is_empty():
		return
	var wroad: RoadData = hit["road"] as RoadData
	var woff: float = float(hit["offset"])
	if woff < 10.0 or woff > wroad.length - 10.0:
		return
	var wdir: Vector2 = wroad.direction_at_offset(woff)
	var wperp: Vector2 = Vector2(-wdir.y, wdir.x)
	var wbase: Vector2 = wroad.point_at_offset(woff)
	var root: Node3D = Node3D.new()
	root.name = "Roadworks"
	root.position = Vector3(wbase.x, WorldData.driving_surface_height(wbase), wbase.y)
	root.rotation.y = atan2(wdir.x, wdir.y)
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var orange: Color = Color(0.92, 0.45, 0.12)
	# Cone taper: from the lane centre out to the kerb.
	for ci5 in range(6):
		var frac_t: float = float(ci5) / 5.0
		var lat_c: float = lerpf(-wroad.width * 0.22, wroad.width * 0.5 - 0.7, frac_t)
		var off_c: float = woff - 7.5 + frac_t * 7.5
		var cp: Vector2 = wroad.point_at_offset(off_c) + wperp * lat_c
		var cy: float = WorldData.driving_surface_height(cp)
		var local_c: Vector3 = root.global_transform.inverse() * Vector3(cp.x, cy, cp.y)
		kit.cylinder(0.16, 0.55, local_c + Vector3(0.0, 0.28, 0.0), orange, 9, Vector3.ZERO, 0.03)
		kit.cylinder(0.10, 0.12, local_c + Vector3(0.0, 0.30, 0.0), Color(0.93, 0.93, 0.90), 9, Vector3.ZERO, 0.07)
	# Striped barrier across half the road.
	for bi5 in range(4):
		var bx5: float = -1.8 + float(bi5) * 1.2
		var bcol: Color = Color(0.85, 0.16, 0.12) if bi5 % 2 == 0 else Color(0.93, 0.93, 0.90)
		kit.box(Vector3(1.2, 0.32, 0.06), Vector3(bx5, 1.0, 0.0), bcol)
	for lx5: float in [-2.2, 2.2]:
		kit.box(Vector3(0.09, 1.0, 0.09), Vector3(lx5, 0.5, -0.18), Color(0.30, 0.30, 0.32), Vector3(0.25, 0.0, 0.0))
		kit.box(Vector3(0.09, 1.0, 0.09), Vector3(lx5, 0.5, 0.18), Color(0.30, 0.30, 0.32), Vector3(-0.25, 0.0, 0.0))
	kit.commit(root, 0.65, 0.1, true, "RoadworksKit")
	# Flashing amber beacon on the barrier.
	_works_beacon_mat = StandardMaterial3D.new()
	_works_beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_works_beacon_mat.albedo_color = Color(1.0, 0.62, 0.12)
	var beacon := MeshInstance3D.new()
	beacon.name = "WorksBeacon"
	var bmesh2 := SphereMesh.new()
	bmesh2.radius = 0.11
	bmesh2.height = 0.22
	bmesh2.radial_segments = 10
	bmesh2.rings = 6
	beacon.mesh = bmesh2
	beacon.material_override = _works_beacon_mat
	beacon.position = Vector3(0.0, 1.38, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(beacon)


## Pulse the roadworks beacon.
func _update_roadworks(delta: float) -> void:
	_works_t += delta
	if _works_beacon_mat != null:
		var c: Color = _works_beacon_mat.albedo_color
		var pulse: float = 0.55 + 0.45 * sin(_works_t * 7.0)
		c = Color(1.0 * (0.6 + pulse * 1.4), 0.62 * (0.6 + pulse * 1.4), 0.12 * (0.6 + pulse * 1.4))
		_works_beacon_mat.albedo_color = c


## Cyclists commuting along the streets near the respray:
## a static bike-and-rider figure pedalling back and forth
## along a road lane, bobbing as they go.
func _build_cyclists() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Cyclists"
	add_child(root)
	var road_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	var skins3: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.62, 0.45, 0.32), Color(0.40, 0.28, 0.20)]
	var frame_cols: Array[Color] = [Color(0.80, 0.20, 0.16), Color(0.16, 0.35, 0.75), Color(0.15, 0.60, 0.35), Color(0.85, 0.65, 0.15)]
	var made_c: int = 0
	for ri: int in road_ids:
		if made_c >= 4:
			break
		var rd: RoadData = WorldData.roads[ri]
		if not rd.is_drivable() or rd.oneway or rd.length < 90.0:
			continue
		var holder: Node3D = Node3D.new()
		root.add_child(holder)
		var kit: MeshKit = MeshKit.new()
		var frame_c: Color = frame_cols[made_c % 4]
		var tyre_c: Color = Color(0.08, 0.08, 0.09)
		kit.cylinder(0.34, 0.05, Vector3(0.0, 0.34, -0.52), tyre_c, 12, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.34, 0.05, Vector3(0.0, 0.34, 0.52), tyre_c, 12, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.09, 0.06, Vector3(0.0, 0.34, -0.52), Color(0.65, 0.66, 0.68), 8, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.09, 0.06, Vector3(0.0, 0.34, 0.52), Color(0.65, 0.66, 0.68), 8, Vector3(0.0, 0.0, PI * 0.5))
		kit.box(Vector3(0.05, 0.05, 1.0), Vector3(0.0, 0.48, 0.0), frame_c, Vector3(0.35, 0.0, 0.0))
		kit.box(Vector3(0.05, 0.55, 0.05), Vector3(0.0, 0.62, 0.30), frame_c, Vector3(-0.3, 0.0, 0.0))
		kit.box(Vector3(0.05, 0.5, 0.05), Vector3(0.0, 0.70, -0.48), frame_c, Vector3(0.25, 0.0, 0.0))
		kit.box(Vector3(0.42, 0.04, 0.04), Vector3(0.0, 0.95, -0.55), tyre_c)
		kit.box(Vector3(0.26, 0.05, 0.18), Vector3(0.0, 0.92, 0.34), tyre_c)
		if made_c == 1:
			kit.box(Vector3(0.44, 0.42, 0.44), Vector3(0.0, 0.80, 0.64), Color(0.20, 0.72, 0.30))
			kit.box(Vector3(0.48, 0.08, 0.48), Vector3(0.0, 1.04, 0.64), Color(0.92, 0.85, 0.20))
			holder.set_meta("delivery", true)
		if made_c == 2:
			# Child seat over the rear rack with a toddler aboard:
			# bright shell, backrest and a little helmeted head.
			kit.box(Vector3(0.36, 0.40, 0.34), Vector3(0.0, 1.06, 0.44), Color(0.20, 0.55, 0.75))
			kit.box(Vector3(0.36, 0.42, 0.06), Vector3(0.0, 1.28, 0.62), Color(0.20, 0.55, 0.75), Vector3(0.15, 0.0, 0.0))
			kit.sphere(0.115, Vector3(0.0, 1.34, 0.47), Color(0.92, 0.76, 0.62))
			kit.sphere(0.125, Vector3(0.0, 1.40, 0.47), Color(0.85, 0.65, 0.15))
			holder.set_meta("childseat", true)
		kit.commit(holder, 0.5, 0.4, false, "Bike")
		var rider: PedMesh = _make_figure(frame_c.darkened(0.25), Color(0.16, 0.16, 0.20), skins3[made_c % skins3.size()], Color(0.16, 0.11, 0.08), made_c % 4)
		holder.add_child(rider)
		rider.position = Vector3(0.0, 0.30, 0.16)
		rider.rotation.x = -0.18
		if rider._leg_l != null:
			rider._leg_l.rotation.x = -1.05
		if rider._leg_r != null:
			rider._leg_r.rotation.x = -1.05
		if rider._arm_l != null:
			rider._arm_l.rotation.x = -0.75
		if rider._arm_r != null:
			rider._arm_r.rotation.x = -0.75
		var dir_c: float = 1.0 if made_c % 2 == 0 else -1.0
		_cyclists.append({"node": holder, "rider": rider, "road": rd, "offset": rd.length * (0.25 + 0.12 * float(made_c)), "dir": dir_c, "speed": randf_range(4.2, 5.8), "phase": float(made_c) * 1.7})
		made_c += 1
	for cyc: Dictionary in _cyclists:
		_place_cyclist(cyc, 0.0)


func _place_cyclist(cyc: Dictionary, t: float) -> void:
	var node: Node3D = cyc["node"] as Node3D
	var rd: RoadData = cyc["road"] as RoadData
	if node == null or rd == null:
		return
	var off_c: float = clampf(float(cyc["offset"]), 4.0, rd.length - 4.0)
	var dirv: Vector2 = rd.direction_at_offset(off_c) * signf(float(cyc["dir"]))
	var perp_c: Vector2 = Vector2(-dirv.y, dirv.x)
	var lat_c: float = rd.width * 0.5 - 1.7
	var p_c: Vector2 = rd.point_at_offset(off_c) + perp_c * lat_c
	var gy_c: float = WorldData.driving_surface_height(p_c)
	var ph_c: float = float(cyc["phase"])
	node.global_position = Vector3(p_c.x, gy_c + absf(sin(t * 6.5 + ph_c)) * 0.045, p_c.y)
	node.rotation = Vector3(0.0, atan2(-dirv.x, -dirv.y), sin(t * 0.9 + ph_c) * 0.05)


func _update_cyclists(delta: float) -> void:
	for cyc: Dictionary in _cyclists:
		var rd2: RoadData = cyc["road"] as RoadData
		if rd2 == null:
			continue
		var off2: float = float(cyc["offset"]) + float(cyc["dir"]) * float(cyc["speed"]) * delta
		if off2 > rd2.length - 4.0:
			off2 = rd2.length - 4.0
			cyc["dir"] = -1.0
		elif off2 < 4.0:
			off2 = 4.0
			cyc["dir"] = 1.0
		cyc["offset"] = off2
		_place_cyclist(cyc, _crowd_t)


## True when driving on the wrong side of the road (or against
## a one-way). `lat` is the signed offset from the road centre
## in the road's own frame; traffic keeps to the negative side.
func _wrong_way_check(lat: float, vel_along: float, oneway: bool) -> bool:
	if oneway:
		return vel_along < -3.0
	if absf(vel_along) < 4.0:
		return false
	var expected: float = -signf(vel_along)
	return lat * expected < -1.2


func _update_wrong_way(delta: float) -> void:
	if car == null or not in_vehicle:
		_wrong_way_t = 0.0
		_wrong_way_shown = false
		return
	var wrong_now: bool = false
	var hit: Dictionary = WorldData.nearest_road(Vector2(car.global_position.x, car.global_position.z), 14.0)
	if not hit.is_empty():
		var rd3: RoadData = hit["road"] as RoadData
		var off3: float = float(hit["offset"])
		var dir3: Vector2 = rd3.direction_at_offset(off3)
		var perp3: Vector2 = Vector2(-dir3.y, dir3.x)
		var lat3: float = (Vector2(car.global_position.x, car.global_position.z) - (hit["point"] as Vector2)).dot(perp3)
		var vel_along: float = Vector2(car.linear_velocity.x, car.linear_velocity.z).dot(dir3)
		wrong_now = _wrong_way_check(lat3, vel_along, rd3.oneway)
	if wrong_now:
		_wrong_way_t += delta
		if _wrong_way_t > 1.2 and not _wrong_way_shown:
			_wrong_way_shown = true
			if hud != null:
				hud.show_toast("Wrong way!", 1.6)
	else:
		_wrong_way_t = 0.0
		_wrong_way_shown = false


## Photo-mode colour filters: Normal / Vivid / Mono / Noir,
## applied through the environment adjustments while the
## photo camera is up (middle-click cycles, exit clears).
func _apply_photo_filter(idx: int) -> void:
	_photo_filter = clampi(idx, 0, 3)
	if sky_controller == null or sky_controller.environment == null:
		return
	var env: Environment = sky_controller.environment
	match _photo_filter:
		1:
			env.adjustment_enabled = true
			env.adjustment_brightness = 1.02
			env.adjustment_contrast = 1.12
			env.adjustment_saturation = 1.35
		2:
			env.adjustment_enabled = true
			env.adjustment_brightness = 1.0
			env.adjustment_contrast = 1.15
			env.adjustment_saturation = 0.0
		3:
			env.adjustment_enabled = true
			env.adjustment_brightness = 0.92
			env.adjustment_contrast = 1.30
			env.adjustment_saturation = 0.25
		_:
			env.adjustment_enabled = false


func _cycle_photo_filter() -> void:
	_apply_photo_filter((_photo_filter + 1) % 4)
	if hud != null:
		hud.show_toast("Filter: %s" % _photo_filter_names[_photo_filter])


## Fishing jetty off the beach: plank deck on piles reaching
## into the bay, two figures dangling their legs off the end
## with rods out, bucket beside them.
func _build_jetty() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var start2: Vector2 = _beach_land - _beach_dir * 2.0
	var yaw_j: float = atan2(_beach_dir.x, _beach_dir.y)
	var basj: Basis = Basis(Vector3.UP, yaw_j)
	var root: Node3D = Node3D.new()
	root.name = "Jetty"
	root.position = Vector3(start2.x, 0.0, start2.y)
	root.rotation.y = yaw_j
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var deck_c: Color = Color(0.52, 0.42, 0.30)
	var pile_c: Color = Color(0.30, 0.24, 0.18)
	var deck_y: float = 0.55
	for pi2 in range(19):
		var pz2: float = -1.0 + float(pi2) * 0.95
		kit.box(Vector3(3.0, 0.09, 0.88), Vector3(0.0, deck_y, pz2), deck_c.darkened(0.04 * float(pi2 % 3)))
	for pj2 in range(6):
		var pz3: float = float(pj2) * 3.2 - 0.5
		for px9: float in [-1.35, 1.35]:
			kit.cylinder(0.09, 1.8, Vector3(px9, deck_y - 0.9, pz3), pile_c, 7)
	# End platform, wider, with side rails.
	kit.box(Vector3(5.2, 0.10, 3.6), Vector3(0.0, deck_y, 18.6), deck_c)
	for px10: float in [-2.45, 2.45]:
		kit.cylinder(0.09, 1.8, Vector3(px10, deck_y - 0.9, 20.2), pile_c, 7)
	for rz2: float in [17.4, 19.6]:
		kit.box(Vector3(0.07, 0.07, 3.4), Vector3(-2.5, deck_y + 0.85, rz2), deck_c.darkened(0.2))
		kit.box(Vector3(0.07, 0.07, 3.4), Vector3(2.5, deck_y + 0.85, rz2), deck_c.darkened(0.2))
	for rx2: float in [-2.5, 2.5]:
		for rz3: float in [17.2, 18.6, 20.0]:
			kit.box(Vector3(0.07, 0.85, 0.07), Vector3(rx2, deck_y + 0.42, rz3), pile_c)
	kit.commit(root, 0.8, 0.0, true, "JettyDeck")
	var skins4: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.55, 0.38, 0.26)]
	for fi6 in range(2):
		var fig: PedMesh = _make_figure(Color(0.45, 0.38, 0.30) if fi6 == 0 else Color(0.30, 0.42, 0.55), Color(0.25, 0.25, 0.28), skins4[fi6], Color(0.16, 0.11, 0.08), fi6 + 1)
		root.add_child(fig)
		fig.position = Vector3(-0.9 + float(fi6) * 1.7, deck_y - 0.38, 20.35)
		fig.rotation.y = 0.0
		if fig._leg_l != null:
			fig._leg_l.rotation.x = -0.95
		if fig._leg_r != null:
			fig._leg_r.rotation.x = -0.95
		if fig._arm_r != null:
			fig._arm_r.rotation.x = -0.55
		_jetty_figs.append(fig)
		var rod := MeshInstance3D.new()
		var rdm := CylinderMesh.new()
		rdm.top_radius = 0.012
		rdm.bottom_radius = 0.02
		rdm.height = 2.6
		rdm.radial_segments = 5
		rod.mesh = rdm
		var rodmat: StandardMaterial3D = StandardMaterial3D.new()
		rodmat.albedo_color = Color(0.20, 0.18, 0.16)
		rod.material_override = rodmat
		rod.position = Vector3(-0.9 + float(fi6) * 1.7 + 0.28, deck_y + 0.55, 20.35 + 1.15)
		rod.rotation.x = 1.05
		rod.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(rod)
	kit.cylinder(0.16, 0.30, Vector3(0.9, deck_y + 0.20, 19.9), Color(0.75, 0.22, 0.18), 9)
	kit.commit(root, 0.7, 0.1, false, "JettyKit2")


## Swimmers bobbing and drifting in the bay off the beach.
func _build_swimmers() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var root: Node3D = Node3D.new()
	root.name = "Swimmers"
	add_child(root)
	var along3: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var skins5: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.62, 0.45, 0.32), Color(0.40, 0.28, 0.20)]
	var cap_cols: Array[Color] = [Color(0.90, 0.30, 0.25), Color(0.20, 0.45, 0.85), Color(0.95, 0.80, 0.20)]
	for si6 in range(3):
		var centre4: Vector2 = _beach_land + _beach_dir * (20.0 + float(si6) * 3.0) + along3 * (float(si6) - 1.0) * 9.0
		holder_setup_swimmer(root, centre4, skins5[si6], cap_cols[si6], float(si6) * 2.1)


func holder_setup_swimmer(root: Node3D, centre4: Vector2, skin: Color, cap: Color, phase: float) -> void:
	var holder: Node3D = Node3D.new()
	root.add_child(holder)
	var head_m := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.14
	hm.height = 0.28
	hm.radial_segments = 10
	hm.rings = 6
	head_m.mesh = hm
	var hmat: StandardMaterial3D = StandardMaterial3D.new()
	hmat.albedo_color = skin
	hmat.roughness = 0.6
	head_m.material_override = hmat
	head_m.position = Vector3(0.0, 0.06, 0.0)
	head_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(head_m)
	var cap_m := MeshInstance3D.new()
	var cm3 := SphereMesh.new()
	cm3.radius = 0.145
	cm3.height = 0.29
	cm3.radial_segments = 10
	cm3.rings = 3
	cap_m.mesh = cm3
	var cmat3: StandardMaterial3D = StandardMaterial3D.new()
	cmat3.albedo_color = cap
	cmat3.roughness = 0.5
	cap_m.material_override = cmat3
	cap_m.position = Vector3(0.0, 0.10, 0.0)
	cap_m.scale = Vector3(1.0, 0.55, 1.0)
	cap_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(cap_m)
	var sh_m := MeshInstance3D.new()
	var sm3 := SphereMesh.new()
	sm3.radius = 0.26
	sm3.height = 0.52
	sm3.radial_segments = 10
	sm3.rings = 5
	sh_m.mesh = sm3
	var smat3: StandardMaterial3D = StandardMaterial3D.new()
	smat3.albedo_color = cap.darkened(0.3)
	smat3.roughness = 0.7
	sh_m.material_override = smat3
	sh_m.position = Vector3(0.0, -0.16, 0.06)
	sh_m.scale = Vector3(1.15, 0.6, 0.9)
	sh_m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(sh_m)
	var centre3v: Vector3 = Vector3(centre4.x, 0.0, centre4.y)
	holder.global_position = centre3v
	_swimmers.append({"node": holder, "centre": centre3v, "radius": randf_range(3.0, 6.0), "speed": randf_range(0.04, 0.07) * (1.0 if phase < 3.0 else -1.0), "phase": phase})


func _update_swimmers(_delta: float) -> void:
	for sw: Dictionary in _swimmers:
		var node: Node3D = sw["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var centre5: Vector3 = sw["centre"] as Vector3
		var ang5: float = _crowd_t * float(sw["speed"]) + float(sw["phase"])
		var rad5: float = float(sw["radius"])
		var px5: float = centre5.x + cos(ang5) * rad5
		var pz5: float = centre5.z + sin(ang5) * rad5
		node.global_position = Vector3(px5, sin(_crowd_t * 1.7 + float(sw["phase"])) * 0.05, pz5)
		var tang: Vector3 = Vector3(-sin(ang5), 0.0, cos(ang5)) * signf(float(sw["speed"]))
		node.rotation.y = atan2(-tang.x, -tang.z)


## Lifeguard tower on the sand: four legs, platform, cabin with
## ramp up, and a rescue board leaning against the side.
func _build_lifeguard() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along4: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp4: Vector2 = _beach_land - _beach_dir * 5.0 + along4 * 16.0
	if WorldData.is_water(wp4):
		wp4 = _beach_land - _beach_dir * 12.0 + along4 * 16.0
	var gy4: float = WorldData.driving_surface_height(wp4)
	var root: Node3D = Node3D.new()
	root.name = "LifeguardTower"
	root.position = Vector3(wp4.x, gy4, wp4.y)
	root.rotation.y = atan2(_beach_dir.x, _beach_dir.y)
	add_child(root)
	_lifeguard_tower = root
	var kit: MeshKit = MeshKit.new()
	var white4: Color = Color(0.92, 0.94, 0.95)
	var red4: Color = Color(0.82, 0.16, 0.12)
	var wood4: Color = Color(0.62, 0.50, 0.36)
	for lx4: float in [-0.9, 0.9]:
		for lz4: float in [-0.9, 0.9]:
			kit.box(Vector3(0.14, 2.4, 0.14), Vector3(lx4, 1.2, lz4), white4)
	kit.box(Vector3(2.4, 0.14, 2.4), Vector3(0.0, 2.45, 0.0), wood4)
	kit.box(Vector3(2.0, 0.08, 0.9), Vector3(0.0, 1.25, 1.55), wood4, Vector3(0.62, 0.0, 0.0))
	kit.box(Vector3(2.0, 1.15, 1.8), Vector3(0.0, 3.10, -0.15), white4)
	kit.box(Vector3(2.06, 0.18, 1.86), Vector3(0.0, 3.72, -0.15), red4)
	kit.box(Vector3(1.7, 0.55, 0.06), Vector3(0.0, 3.30, 0.78), Color(0.16, 0.28, 0.36))
	kit.box(Vector3(1.7, 0.10, 0.06), Vector3(0.0, 2.95, 0.78), red4)
	kit.box(Vector3(2.3, 0.07, 2.3), Vector3(0.0, 2.62, 0.0), red4)
	kit.commit(root, 0.7, 0.0, true, "TowerKit")
	var board := MeshInstance3D.new()
	board.name = "RescueBoard"
	var bsm := SphereMesh.new()
	bsm.radius = 0.5
	bsm.height = 1.0
	bsm.radial_segments = 10
	bsm.rings = 8
	board.mesh = bsm
	var bmat4: StandardMaterial3D = StandardMaterial3D.new()
	bmat4.albedo_color = Color(0.92, 0.75, 0.16)
	bmat4.roughness = 0.45
	board.material_override = bmat4
	board.scale = Vector3(0.62, 2.7, 0.13)
	board.position = Vector3(1.35, 1.25, 0.4)
	board.rotation.x = -0.22
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(board)


## Dog walkers ambling the sidewalks near Bay Street: owner
## in mid-stride pose, dog trotting at their side with a
## wagging tail, ping-ponging along their road.
func _build_dog_walkers() -> void:
	var root: Node3D = Node3D.new()
	root.name = "DogWalkers"
	add_child(root)
	var road_ids2: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	var skins6: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.62, 0.45, 0.32), Color(0.40, 0.28, 0.20)]
	var dog_cols: Array[Color] = [Color(0.78, 0.62, 0.40), Color(0.30, 0.24, 0.20), Color(0.88, 0.85, 0.80)]
	var made_d: int = 0
	for ri2: int in road_ids2:
		if made_d >= 3:
			break
		var rd3: RoadData = WorldData.roads[ri2]
		if not rd3.is_drivable() or rd3.length < 70.0:
			continue
		var holder2: Node3D = Node3D.new()
		root.add_child(holder2)
		var owner: PedMesh = _make_figure(Color(0.35, 0.55, 0.35) if made_d == 0 else (Color(0.65, 0.40, 0.25) if made_d == 1 else Color(0.30, 0.35, 0.60)), Color(0.22, 0.22, 0.30), skins6[made_d % skins6.size()], Color(0.16, 0.11, 0.08), made_d % 4)
		holder2.add_child(owner)
		if owner._leg_l != null:
			owner._leg_l.rotation.x = 0.32
		if owner._leg_r != null:
			owner._leg_r.rotation.x = -0.32
		if owner._arm_r != null:
			owner._arm_r.rotation.x = -0.55
		var dog: Node3D = Node3D.new()
		dog.name = "Dog"
		dog.position = Vector3(0.62, 0.0, -0.35)
		holder2.add_child(dog)
		var dkit: MeshKit = MeshKit.new()
		var dc6: Color = dog_cols[made_d % dog_cols.size()]
		dkit.box(Vector3(0.30, 0.30, 0.62), Vector3(0.0, 0.42, 0.0), dc6)
		dkit.box(Vector3(0.24, 0.24, 0.26), Vector3(0.0, 0.58, -0.42), dc6)
		dkit.box(Vector3(0.16, 0.14, 0.18), Vector3(0.0, 0.50, -0.60), dc6.darkened(0.15))
		for ex6: float in [-0.09, 0.09]:
			dkit.box(Vector3(0.07, 0.16, 0.10), Vector3(ex6, 0.72, -0.40), dc6.darkened(0.3))
		for lx6: float in [-0.10, 0.10]:
			for lz6: float in [-0.22, 0.22]:
				dkit.cylinder(0.035, 0.30, Vector3(lx6, 0.15, lz6), dc6.darkened(0.12), 6)
		dkit.box(Vector3(0.32, 0.06, 0.10), Vector3(0.0, 0.52, -0.38), Color(0.75, 0.20, 0.15))
		dkit.commit(dog, 0.85, 0.0, false, "DogBody")
		var tail := MeshInstance3D.new()
		tail.name = "Tail"
		var tm6 := BoxMesh.new()
		tm6.size = Vector3(0.05, 0.05, 0.30)
		tail.mesh = tm6
		var tmat6: StandardMaterial3D = StandardMaterial3D.new()
		tmat6.albedo_color = dc6.darkened(0.15)
		tail.material_override = tmat6
		tail.position = Vector3(0.0, 0.52, 0.42)
		tail.rotation.x = -0.5
		tail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dog.add_child(tail)
		var lead := MeshInstance3D.new()
		var lm6 := CylinderMesh.new()
		lm6.top_radius = 0.015
		lm6.bottom_radius = 0.015
		lm6.height = 0.95
		lm6.radial_segments = 5
		lead.mesh = lm6
		var lmat6: StandardMaterial3D = StandardMaterial3D.new()
		lmat6.albedo_color = Color(0.20, 0.16, 0.14)
		lead.material_override = lmat6
		lead.position = Vector3(0.38, 0.62, -0.28)
		lead.rotation.z = 0.85
		lead.rotation.x = 0.3
		lead.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder2.add_child(lead)
		var side_d: float = 1.0 if made_d % 2 == 0 else -1.0
		if made_d == 1:
			var dog2b: Node3D = Node3D.new()
			dog2b.name = "Dog2"
			dog2b.position = Vector3(0.60, 0.0, 0.42)
			holder2.add_child(dog2b)
			var dkit2b: MeshKit = MeshKit.new()
			var dc2b: Color = Color(0.88, 0.84, 0.78)
			dkit2b.box(Vector3(0.24, 0.24, 0.48), Vector3(0.0, 0.34, 0.0), dc2b)
			dkit2b.box(Vector3(0.19, 0.20, 0.20), Vector3(0.0, 0.47, -0.33), dc2b)
			dkit2b.box(Vector3(0.13, 0.11, 0.14), Vector3(0.0, 0.41, -0.47), dc2b.darkened(0.15))
			for ex6b: float in [-0.07, 0.07]:
				dkit2b.box(Vector3(0.06, 0.13, 0.08), Vector3(ex6b, 0.58, -0.32), dc2b.darkened(0.3))
			for lx6b: float in [-0.08, 0.08]:
				for lz6b: float in [-0.17, 0.17]:
					dkit2b.cylinder(0.028, 0.24, Vector3(lx6b, 0.12, lz6b), dc2b.darkened(0.12), 6)
			dkit2b.box(Vector3(0.26, 0.05, 0.08), Vector3(0.0, 0.42, -0.30), Color(0.75, 0.20, 0.15))
			dkit2b.box(Vector3(0.04, 0.04, 0.22), Vector3(0.0, 0.42, 0.31), dc2b.darkened(0.15), Vector3(-0.5, 0.0, 0.0))
			dkit2b.commit(dog2b, 0.85, 0.0, false, "Dog2Body")
			holder2.set_meta("twodogs", true)
		_dog_walkers.append({"node": holder2, "dog": dog, "tail": tail, "road": rd3, "offset": rd3.length * (0.3 + 0.2 * float(made_d)), "dir": 1.0 if made_d % 2 == 0 else -1.0, "speed": 1.25 + 0.15 * float(made_d), "side": side_d, "phase": float(made_d) * 2.4})
		made_d += 1


func _place_dog_walker(wk: Dictionary, t: float) -> void:
	var node2: Node3D = wk["node"] as Node3D
	var rd4: RoadData = wk["road"] as RoadData
	if node2 == null or rd4 == null:
		return
	var off_d: float = clampf(float(wk["offset"]), 4.0, rd4.length - 4.0)
	var dirv2: Vector2 = rd4.direction_at_offset(off_d) * signf(float(wk["dir"]))
	var perp_d: Vector2 = Vector2(-dirv2.y, dirv2.x)
	var lat_d: float = (rd4.width * 0.5 + 1.3) * float(wk["side"])
	var p_d: Vector2 = rd4.point_at_offset(off_d) + perp_d * lat_d
	var gy_d: float = WorldData.driving_surface_height(p_d)
	var ph_d: float = float(wk["phase"])
	node2.global_position = Vector3(p_d.x, gy_d + absf(sin(t * 5.2 + ph_d)) * 0.035, p_d.y)
	node2.rotation = Vector3(0.0, atan2(-dirv2.x, -dirv2.y), sin(t * 5.2 + ph_d) * 0.03)
	var dog2: Node3D = wk["dog"] as Node3D
	if dog2 != null:
		dog2.position.y = absf(sin(t * 9.0 + ph_d)) * 0.045
	var tail2: Node3D = wk["tail"] as Node3D
	if tail2 != null:
		tail2.rotation.y = sin(t * 7.0 + ph_d) * 0.55


func _update_dog_walkers(delta: float) -> void:
	for wk2: Dictionary in _dog_walkers:
		var rd5: RoadData = wk2["road"] as RoadData
		if rd5 == null:
			continue
		var off_w: float = float(wk2["offset"]) + float(wk2["dir"]) * float(wk2["speed"]) * delta
		if off_w > rd5.length - 4.0:
			off_w = rd5.length - 4.0
			wk2["dir"] = -1.0
		elif off_w < 4.0:
			off_w = 4.0
			wk2["dir"] = 1.0
		wk2["offset"] = off_w
		_place_dog_walker(wk2, _crowd_t)


## Skateboarders cruising the quieter roads near Bay Street:
## board underfoot, arms out for balance, pushing foot
## implied by the bob, ping-ponging along their road.
func _build_skaters() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Skaters"
	add_child(root)
	var road_ids3: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	var skins7: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.55, 0.38, 0.26), Color(0.40, 0.28, 0.20)]
	var top_cols: Array[Color] = [Color(0.85, 0.55, 0.15), Color(0.20, 0.55, 0.70)]
	var made_s: int = 0
	for ri3: int in road_ids3:
		if made_s >= 2:
			break
		var rd6: RoadData = WorldData.roads[ri3]
		if not rd6.is_drivable() or rd6.length < 80.0:
			continue
		var holder3: Node3D = Node3D.new()
		root.add_child(holder3)
		var kid: PedMesh = _make_figure(top_cols[made_s % top_cols.size()], Color(0.25, 0.25, 0.30), skins7[made_s % skins7.size()], Color(0.20, 0.14, 0.10), (made_s + 1) % 4)
		holder3.add_child(kid)
		kid.rotation.y = PI * 0.5  # sideways stance on the board
		if kid._leg_l != null:
			kid._leg_l.rotation.x = -0.55
		if kid._leg_r != null:
			kid._leg_r.rotation.x = 0.25
		if kid._arm_l != null:
			kid._arm_l.rotation.z = 0.85
		if kid._arm_r != null:
			kid._arm_r.rotation.z = -0.85
		var bkit: MeshKit = MeshKit.new()
		bkit.box(Vector3(0.22, 0.03, 0.78), Vector3(0.0, 0.10, 0.0), Color(0.18, 0.14, 0.12))
		bkit.box(Vector3(0.20, 0.015, 0.76), Vector3(0.0, 0.12, 0.0), Color(0.80, 0.25, 0.18))
		bkit.commit(holder3, 0.6, 0.0, false, "Skateboard")
		if made_s == 0:
			holder3.scale = Vector3.ONE * 0.82
		_skaters.append({"node": holder3, "road": rd6, "offset": rd6.length * (0.35 + 0.25 * float(made_s)), "dir": 1.0 if made_s == 0 else -1.0, "speed": 3.4 + 0.5 * float(made_s), "phase": float(made_s) * 1.7})
		made_s += 1


func _place_skater(sk: Dictionary, t: float) -> void:
	var node3: Node3D = sk["node"] as Node3D
	var rd7: RoadData = sk["road"] as RoadData
	if node3 == null or rd7 == null:
		return
	var off_s: float = clampf(float(sk["offset"]), 4.0, rd7.length - 4.0)
	var dirv3: Vector2 = rd7.direction_at_offset(off_s) * signf(float(sk["dir"]))
	var perp_s: Vector2 = Vector2(-dirv3.y, dirv3.x)
	var lat_s: float = rd7.width * 0.5 - 1.4
	var p_s: Vector2 = rd7.point_at_offset(off_s) + perp_s * lat_s
	var gy_s: float = WorldData.driving_surface_height(p_s)
	var ph_s: float = float(sk["phase"])
	node3.global_position = Vector3(p_s.x, gy_s + absf(sin(t * 2.6 + ph_s)) * 0.05, p_s.y)
	node3.rotation = Vector3(0.0, atan2(-dirv3.x, -dirv3.y), sin(t * 2.6 + ph_s) * 0.10)


func _update_skaters(delta: float) -> void:
	for sk2: Dictionary in _skaters:
		var rd8: RoadData = sk2["road"] as RoadData
		if rd8 == null:
			continue
		var off_t: float = float(sk2["offset"]) + float(sk2["dir"]) * float(sk2["speed"]) * delta
		if off_t > rd8.length - 4.0:
			off_t = rd8.length - 4.0
			sk2["dir"] = -1.0
		elif off_t < 4.0:
			off_t = 4.0
			sk2["dir"] = 1.0
		sk2["offset"] = off_t
		_place_skater(sk2, _crowd_t)


## Picnic on the grass behind the beach: checked blanket,
## basket, plates and two friends sitting cross-legged.
func _build_picnic() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along6: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp6: Vector2 = _beach_land - _beach_dir * 14.0 - along6 * 22.0
	var gy6: float = WorldData.driving_surface_height(wp6)
	var root: Node3D = Node3D.new()
	root.name = "Picnic"
	root.position = Vector3(wp6.x, gy6, wp6.y)
	root.rotation.y = atan2(_beach_dir.x, _beach_dir.y) + 0.4
	add_child(root)
	_picnic_root = root
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(2.2, 0.04, 1.8), Vector3(0.0, 0.03, 0.0), Color(0.82, 0.30, 0.26))
	for bx6 in range(5):
		kit.box(Vector3(2.2, 0.045, 0.16), Vector3(0.0, 0.035, -0.72 + float(bx6) * 0.36), Color(0.94, 0.92, 0.88))
	kit.box(Vector3(0.5, 0.32, 0.34), Vector3(0.25, 0.20, -0.2), Color(0.66, 0.50, 0.30))
	kit.box(Vector3(0.42, 0.08, 0.28), Vector3(0.25, 0.40, -0.2), Color(0.58, 0.44, 0.26))
	for px12: float in [-0.5, 0.55]:
		kit.cylinder(0.11, 0.02, Vector3(px12, 0.07, 0.15), Color(0.95, 0.95, 0.93), 10)
		kit.cylinder(0.045, 0.09, Vector3(px12 + 0.22, 0.09, 0.0), Color(0.85, 0.30, 0.25), 8)
	kit.commit(root, 0.85, 0.0, false, "PicnicKit")
	var skins8: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.55, 0.38, 0.26)]
	for fi7 in range(2):
		var sitter: PedMesh = _make_figure(Color(0.90, 0.65, 0.30) if fi7 == 0 else Color(0.30, 0.55, 0.70), Color(0.55, 0.48, 0.38), skins8[fi7], Color(0.18, 0.12, 0.09), fi7 + 2)
		root.add_child(sitter)
		sitter.position = Vector3(-0.55 + float(fi7) * 1.1, -0.62, 0.45)
		sitter.rotation.y = PI if fi7 == 0 else PI * 0.85
		if sitter._leg_l != null:
			sitter._leg_l.rotation = Vector3(-1.35, 0.0, 0.55)
		if sitter._leg_r != null:
			sitter._leg_r.rotation = Vector3(-1.35, 0.0, -0.55)
		if sitter._arm_r != null:
			sitter._arm_r.rotation.x = -0.7


## Potholes: dark patched discs scattered on the roads near
## Bay Street, one merged mesh.
func _build_potholes() -> void:
	var road_ids4: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 380.0, 30)
	var root: Node3D = Node3D.new()
	root.name = "Potholes"
	add_child(root)
	var kit: MeshKit = MeshKit.new()
	var rng4: RandomNumberGenerator = RandomNumberGenerator.new()
	rng4.seed = 90210
	var made_p: int = 0
	for ri4: int in road_ids4:
		if made_p >= 14:
			break
		var rd9: RoadData = WorldData.roads[ri4]
		if not rd9.is_drivable() or rd9.length < 40.0:
			continue
		var off_p: float = rng4.randf_range(8.0, rd9.length - 8.0)
		var perp_p: Vector2 = Vector2(-rd9.direction_at_offset(off_p).y, rd9.direction_at_offset(off_p).x)
		var lat_p: float = rng4.randf_range(-1.0, 1.0) * (rd9.width * 0.32)
		var p_p: Vector2 = rd9.point_at_offset(off_p) + perp_p * lat_p
		var gy_p: float = WorldData.driving_surface_height(p_p)
		var sc_p: float = rng4.randf_range(0.5, 1.1)
		kit.cylinder(0.55 * sc_p, 0.012, Vector3(p_p.x, gy_p + 0.006, p_p.y), Color(0.16, 0.15, 0.14), 9)
		kit.cylinder(0.40 * sc_p, 0.014, Vector3(p_p.x + 0.1, gy_p + 0.008, p_p.y - 0.06), Color(0.10, 0.10, 0.10), 8)
		made_p += 1
	kit.commit(root, 0.95, 0.0, false, "PotholeKit")
	_pothole_count = made_p


## Morning joggers pounding the sidewalks near Bay Street:
## pumped arms, driving strides, headband on, ping-ponging
## along their roads faster than the dog walkers.
func _build_joggers() -> void:
	var root: Node3D = Node3D.new()
	root.name = "Joggers"
	add_child(root)
	var road_ids5: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	var skins9: Array[Color] = [Color(0.92, 0.76, 0.62), Color(0.48, 0.32, 0.22)]
	var kit_cols: Array[Color] = [Color(0.90, 0.35, 0.20), Color(0.15, 0.55, 0.80)]
	var made_j: int = 0
	for ri5: int in road_ids5:
		if made_j >= 2:
			break
		var rdj: RoadData = WorldData.roads[ri5]
		if not rdj.is_drivable() or rdj.length < 90.0:
			continue
		var holder4: Node3D = Node3D.new()
		root.add_child(holder4)
		var jogger: PedMesh = _make_figure(kit_cols[made_j % kit_cols.size()], Color(0.16, 0.16, 0.20), skins9[made_j % skins9.size()], Color(0.14, 0.10, 0.08), (made_j + 2) % 4)
		holder4.add_child(jogger)
		if jogger._leg_l != null:
			jogger._leg_l.rotation.x = -0.62
		if jogger._leg_r != null:
			jogger._leg_r.rotation.x = 0.48
		if jogger._arm_l != null:
			jogger._arm_l.rotation.x = -1.05
		if jogger._arm_r != null:
			jogger._arm_r.rotation.x = 0.35
		var band := MeshInstance3D.new()
		var bndm := BoxMesh.new()
		bndm.size = Vector3(0.26, 0.055, 0.26)
		band.mesh = bndm
		var bndmat: StandardMaterial3D = StandardMaterial3D.new()
		bndmat.albedo_color = kit_cols[made_j % kit_cols.size()].lightened(0.25)
		bndmat.roughness = 0.7
		band.material_override = bndmat
		band.position = Vector3(0.0, 1.60, 0.0)
		band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder4.add_child(band)
		_joggers.append({"node": holder4, "road": rdj, "offset": rdj.length * (0.28 + 0.3 * float(made_j)), "dir": 1.0 if made_j == 0 else -1.0, "speed": 3.3 + 0.6 * float(made_j), "side": 1.0 if made_j == 0 else -1.0, "phase": float(made_j) * 2.9})
		made_j += 1


func _place_jogger(jg: Dictionary, t: float) -> void:
	var node4: Node3D = jg["node"] as Node3D
	var rdj2: RoadData = jg["road"] as RoadData
	if node4 == null or rdj2 == null:
		return
	var off_j: float = clampf(float(jg["offset"]), 4.0, rdj2.length - 4.0)
	var dirv4: Vector2 = rdj2.direction_at_offset(off_j) * signf(float(jg["dir"]))
	var perp_j: Vector2 = Vector2(-dirv4.y, dirv4.x)
	var lat_j: float = (rdj2.width * 0.5 + 1.2) * float(jg["side"])
	var p_j: Vector2 = rdj2.point_at_offset(off_j) + perp_j * lat_j
	var gy_j: float = WorldData.driving_surface_height(p_j)
	var ph_j: float = float(jg["phase"])
	node4.global_position = Vector3(p_j.x, gy_j + absf(sin(t * 8.6 + ph_j)) * 0.055, p_j.y)
	node4.rotation = Vector3(-0.12, atan2(-dirv4.x, -dirv4.y), sin(t * 8.6 + ph_j) * 0.05)


func _update_joggers(delta: float) -> void:
	for jg2: Dictionary in _joggers:
		var rdj3: RoadData = jg2["road"] as RoadData
		if rdj3 == null:
			continue
		var off_k: float = float(jg2["offset"]) + float(jg2["dir"]) * float(jg2["speed"]) * delta
		if off_k > rdj3.length - 4.0:
			off_k = rdj3.length - 4.0
			jg2["dir"] = -1.0
		elif off_k < 4.0:
			off_k = 4.0
			jg2["dir"] = 1.0
		jg2["offset"] = off_k
		_place_jogger(jg2, _crowd_t)


## A surfer trudging the beachfront track with board tucked
## under one arm, out to the break and back again.
func _build_surfer_walker() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var holder5: Node3D = Node3D.new()
	holder5.name = "SurferWalker"
	add_child(holder5)
	var walker: PedMesh = _make_figure(Color(0.92, 0.55, 0.20), Color(0.85, 0.70, 0.45), Color(0.72, 0.52, 0.36), Color(0.30, 0.20, 0.10), 1)
	holder5.add_child(walker)
	if walker._leg_l != null:
		walker._leg_l.rotation.x = -0.38
	if walker._leg_r != null:
		walker._leg_r.rotation.x = 0.30
	if walker._arm_r != null:
		walker._arm_r.rotation.x = -0.25
		walker._arm_r.rotation.z = -0.5
	var board3 := MeshInstance3D.new()
	board3.name = "Board"
	var bsm3 := SphereMesh.new()
	bsm3.radius = 0.5
	bsm3.height = 1.0
	bsm3.radial_segments = 10
	bsm3.rings = 8
	board3.mesh = bsm3
	var bbmat3: StandardMaterial3D = StandardMaterial3D.new()
	bbmat3.albedo_color = Color(0.15, 0.65, 0.75)
	bbmat3.roughness = 0.35
	board3.material_override = bbmat3
	board3.scale = Vector3(0.55, 2.35, 0.09)
	board3.position = Vector3(0.38, 1.12, 0.05)
	board3.rotation.z = 0.10
	holder5.add_child(board3)
	var stripe3 := MeshInstance3D.new()
	var stsm := SphereMesh.new()
	stsm.radius = 0.5
	stsm.height = 1.0
	stsm.radial_segments = 10
	stsm.rings = 4
	stripe3.mesh = stsm
	var stmat3: StandardMaterial3D = StandardMaterial3D.new()
	stmat3.albedo_color = Color(0.95, 0.85, 0.30)
	stmat3.roughness = 0.4
	stripe3.material_override = stmat3
	stripe3.scale = Vector3(0.57, 0.5, 0.10)
	stripe3.position = Vector3(0.38, 1.12, 0.05)
	stripe3.rotation.z = 0.10
	holder5.add_child(stripe3)
	_surfer_walker = {"node": holder5, "phase": 0.7, "amp": 26.0}


func _update_surfer_walker(delta: float) -> void:
	if _surfer_walker.is_empty() or _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var node5: Node3D = _surfer_walker["node"] as Node3D
	if node5 == null or not is_instance_valid(node5):
		return
	var ph_w: float = float(_surfer_walker["phase"]) + delta * 0.045
	_surfer_walker["phase"] = ph_w
	var along7: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var amp_w: float = float(_surfer_walker["amp"])
	var slide_w: float = sin(ph_w) * amp_w
	var wp7: Vector2 = _beach_land - _beach_dir * 5.0 + along7 * slide_w
	var gy7: float = WorldData.driving_surface_height(wp7)
	var vel_sign: float = signf(cos(ph_w))
	var move_dir: Vector2 = along7 * vel_sign
	node5.global_position = Vector3(wp7.x, gy7 + absf(sin(_crowd_t * 5.4 + ph_w * 40.0)) * 0.03, wp7.y)
	node5.rotation = Vector3(0.0, atan2(-move_dir.x, -move_dir.y), sin(_crowd_t * 5.4 + ph_w * 40.0) * 0.03)


## A parent strolling the footpath pushing a pram: bassinet box
## on four little wheels with a hood, both arms to the handle,
## ambling along their road and back.
func _build_pram_walker() -> void:
	var road_ids6: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	for ri6: int in road_ids6:
		var rdw: RoadData = WorldData.roads[ri6]
		if not rdw.is_drivable() or rdw.length < 80.0:
			continue
		var root: Node3D = Node3D.new()
		root.name = "PramWalker"
		add_child(root)
		var parent_ped: PedMesh = _make_figure(Color(0.55, 0.45, 0.65), Color(0.25, 0.28, 0.35), Color(0.92, 0.76, 0.62), Color(0.35, 0.22, 0.12), 2)
		root.add_child(parent_ped)
		if parent_ped._leg_l != null:
			parent_ped._leg_l.rotation.x = -0.30
		if parent_ped._leg_r != null:
			parent_ped._leg_r.rotation.x = 0.26
		if parent_ped._arm_l != null:
			parent_ped._arm_l.rotation.x = -0.72
		if parent_ped._arm_r != null:
			parent_ped._arm_r.rotation.x = -0.72
		var pkit: MeshKit = MeshKit.new()
		var pram_col: Color = Color(0.35, 0.55, 0.75)
		pkit.box(Vector3(0.56, 0.34, 0.88), Vector3(0.0, 0.72, -0.78), pram_col)
		pkit.box(Vector3(0.50, 0.10, 0.80), Vector3(0.0, 0.93, -0.78), Color(0.92, 0.90, 0.86))
		pkit.box(Vector3(0.54, 0.30, 0.06), Vector3(0.0, 1.02, -1.08), pram_col.darkened(0.12), Vector3(-0.35, 0.0, 0.0))
		pkit.box(Vector3(0.05, 0.05, 0.55), Vector3(-0.24, 0.92, -0.42), Color(0.30, 0.30, 0.32), Vector3(0.5, 0.0, 0.0))
		pkit.box(Vector3(0.05, 0.05, 0.55), Vector3(0.24, 0.92, -0.42), Color(0.30, 0.30, 0.32), Vector3(0.5, 0.0, 0.0))
		pkit.box(Vector3(0.52, 0.05, 0.05), Vector3(0.0, 1.05, -0.30), Color(0.30, 0.30, 0.32))
		for wx6: float in [-0.24, 0.24]:
			for wz6: float in [-1.05, -0.52]:
				pkit.cylinder(0.11, 0.05, Vector3(wx6, 0.11, wz6), Color(0.10, 0.10, 0.11), 8, Vector3(0.0, 0.0, PI * 0.5))
		pkit.commit(root, 0.7, 0.1, false, "Pram")
		_pram_walker = {"node": root, "road": rdw, "offset": rdw.length * 0.4, "dir": 1.0, "speed": 1.35, "phase": 0.0}
		return


func _place_pram_walker(t: float) -> void:
	if _pram_walker.is_empty():
		return
	var node6: Node3D = _pram_walker["node"] as Node3D
	var rdw2: RoadData = _pram_walker["road"] as RoadData
	if node6 == null or rdw2 == null:
		return
	var off_p2: float = clampf(float(_pram_walker["offset"]), 4.0, rdw2.length - 4.0)
	var dirv6: Vector2 = rdw2.direction_at_offset(off_p2) * signf(float(_pram_walker["dir"]))
	var perp_w: Vector2 = Vector2(-dirv6.y, dirv6.x)
	var p_w: Vector2 = rdw2.point_at_offset(off_p2) + perp_w * (rdw2.width * 0.5 + 1.25)
	var gy_w: float = WorldData.driving_surface_height(p_w)
	node6.global_position = Vector3(p_w.x, gy_w + absf(sin(t * 4.6)) * 0.025, p_w.y)
	node6.rotation = Vector3(0.0, atan2(-dirv6.x, -dirv6.y), sin(t * 4.6) * 0.02)


func _update_pram_walker(delta: float) -> void:
	if _pram_walker.is_empty():
		return
	var rdw3: RoadData = _pram_walker["road"] as RoadData
	if rdw3 == null:
		return
	var off_q: float = float(_pram_walker["offset"]) + float(_pram_walker["dir"]) * float(_pram_walker["speed"]) * delta
	if off_q > rdw3.length - 4.0:
		off_q = rdw3.length - 4.0
		_pram_walker["dir"] = -1.0
	elif off_q < 4.0:
		off_q = 4.0
		_pram_walker["dir"] = 1.0
	_pram_walker["offset"] = off_q
	_place_pram_walker(_crowd_t)


## A wheelchair user rolling the footpaths near Bay Street:
## seated figure, big spoked-feel wheels, small casters, seat
## and push handles, cruising their road at a steady pace.
func _build_wheelchair_user() -> void:
	var road_ids7: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	for ri7: int in road_ids7:
		var rdc: RoadData = WorldData.roads[ri7]
		if not rdc.is_drivable() or rdc.length < 80.0:
			continue
		var root2: Node3D = Node3D.new()
		root2.name = "WheelchairUser"
		add_child(root2)
		var rider_w: PedMesh = _make_figure(Color(0.20, 0.45, 0.60), Color(0.22, 0.22, 0.26), Color(0.55, 0.38, 0.26), Color(0.12, 0.10, 0.09), 3)
		root2.add_child(rider_w)
		rider_w.position = Vector3(0.0, -0.52, 0.05)
		if rider_w._leg_l != null:
			rider_w._leg_l.rotation = Vector3(-1.45, 0.0, 0.08)
		if rider_w._leg_r != null:
			rider_w._leg_r.rotation = Vector3(-1.45, 0.0, -0.08)
		if rider_w._arm_l != null:
			rider_w._arm_l.rotation.x = -0.35
		if rider_w._arm_r != null:
			rider_w._arm_r.rotation.x = -0.35
		var wkit: MeshKit = MeshKit.new()
		var frame_w: Color = Color(0.18, 0.19, 0.22)
		wkit.box(Vector3(0.46, 0.07, 0.44), Vector3(0.0, 0.52, 0.02), Color(0.14, 0.14, 0.18))
		wkit.box(Vector3(0.46, 0.52, 0.06), Vector3(0.0, 0.82, 0.26), Color(0.14, 0.14, 0.18))
		wkit.box(Vector3(0.40, 0.05, 0.20), Vector3(0.0, 0.22, -0.28), frame_w)
		wkit.box(Vector3(0.05, 0.05, 0.42), Vector3(-0.24, 1.02, 0.34), frame_w, Vector3(-0.5, 0.0, 0.0))
		wkit.box(Vector3(0.05, 0.05, 0.42), Vector3(0.24, 1.02, 0.34), frame_w, Vector3(-0.5, 0.0, 0.0))
		wkit.commit(root2, 0.5, 0.5, false, "WheelchairFrame")
		var tyre_m: StandardMaterial3D = StandardMaterial3D.new()
		tyre_m.albedo_color = Color(0.10, 0.10, 0.11)
		tyre_m.roughness = 0.8
		for wx7: float in [-0.33, 0.33]:
			var wheel_big := MeshInstance3D.new()
			var tor_m := TorusMesh.new()
			tor_m.inner_radius = 0.26
			tor_m.outer_radius = 0.33
			tor_m.rings = 16
			tor_m.ring_segments = 8
			wheel_big.mesh = tor_m
			wheel_big.material_override = tyre_m
			wheel_big.rotation.z = PI * 0.5
			wheel_big.position = Vector3(wx7, 0.33, 0.08)
			wheel_big.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root2.add_child(wheel_big)
			var hub_c := MeshInstance3D.new()
			var hub_m := CylinderMesh.new()
			hub_m.top_radius = 0.045
			hub_m.bottom_radius = 0.045
			hub_m.height = 0.06
			hub_m.radial_segments = 8
			hub_c.mesh = hub_m
			hub_c.material_override = tyre_m
			hub_c.rotation.z = PI * 0.5
			hub_c.position = Vector3(wx7, 0.33, 0.08)
			hub_c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root2.add_child(hub_c)
			var caster := MeshInstance3D.new()
			var cas_m := SphereMesh.new()
			cas_m.radius = 0.085
			cas_m.height = 0.17
			cas_m.radial_segments = 8
			cas_m.rings = 5
			caster.mesh = cas_m
			caster.material_override = tyre_m
			caster.position = Vector3(wx7 * 0.8, 0.085, -0.34)
			caster.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root2.add_child(caster)
		_wheelchair = {"node": root2, "road": rdc, "offset": rdc.length * 0.55, "dir": -1.0, "speed": 1.7, "phase": 1.3}
		return


func _place_wheelchair(t: float) -> void:
	if _wheelchair.is_empty():
		return
	var node7: Node3D = _wheelchair["node"] as Node3D
	var rdc2: RoadData = _wheelchair["road"] as RoadData
	if node7 == null or rdc2 == null:
		return
	var off_c2: float = clampf(float(_wheelchair["offset"]), 4.0, rdc2.length - 4.0)
	var dirv7: Vector2 = rdc2.direction_at_offset(off_c2) * signf(float(_wheelchair["dir"]))
	var perp_c2: Vector2 = Vector2(-dirv7.y, dirv7.x)
	var p_c2: Vector2 = rdc2.point_at_offset(off_c2) + perp_c2 * (-(rdc2.width * 0.5 + 1.25))
	var gy_c2: float = WorldData.driving_surface_height(p_c2)
	node7.global_position = Vector3(p_c2.x, gy_c2, p_c2.y)
	node7.rotation = Vector3(0.0, atan2(-dirv7.x, -dirv7.y), sin(t * 3.1 + float(_wheelchair["phase"])) * 0.012)


func _update_wheelchair(delta: float) -> void:
	if _wheelchair.is_empty():
		return
	var rdc3: RoadData = _wheelchair["road"] as RoadData
	if rdc3 == null:
		return
	var off_d2: float = float(_wheelchair["offset"]) + float(_wheelchair["dir"]) * float(_wheelchair["speed"]) * delta
	if off_d2 > rdc3.length - 4.0:
		off_d2 = rdc3.length - 4.0
		_wheelchair["dir"] = -1.0
	elif off_d2 < 4.0:
		off_d2 = 4.0
		_wheelchair["dir"] = 1.0
	_wheelchair["offset"] = off_d2
	_place_wheelchair(_crowd_t)


## Street banner poles along the Bay Street strip: slim poles
## with an arm over the footpath and a tall banner that sways
## gently in the sea breeze.
func _build_banners() -> void:
	var hit_b: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR, 60.0)
	if hit_b.is_empty():
		return
	var rd_b: RoadData = hit_b.get("road") as RoadData
	if rd_b == null:
		return
	var base_off: float = float(hit_b.get("offset", 20.0))
	var root: Node3D = Node3D.new()
	root.name = "Banners"
	add_child(root)
	var banner_cols: Array[Color] = [Color(0.10, 0.55, 0.62), Color(0.90, 0.62, 0.16), Color(0.85, 0.32, 0.28), Color(0.16, 0.28, 0.55)]
	for bi_b in range(4):
		var off_b: float = clampf(base_off + (float(bi_b) - 1.5) * 22.0, 6.0, rd_b.length - 6.0)
		var side_b: float = 1.0 if bi_b % 2 == 0 else -1.0
		var dirv_b: Vector2 = rd_b.direction_at_offset(off_b)
		var perp_b: Vector2 = Vector2(-dirv_b.y, dirv_b.x) * side_b
		var p_b: Vector2 = rd_b.point_at_offset(off_b) + perp_b * (rd_b.width * 0.5 + 1.0)
		var gy_b: float = WorldData.driving_surface_height(p_b)
		var holder6: Node3D = Node3D.new()
		holder6.position = Vector3(p_b.x, gy_b, p_b.y)
		holder6.rotation.y = atan2(-dirv_b.x, -dirv_b.y)
		root.add_child(holder6)
		var pkit6: MeshKit = MeshKit.new()
		var pole_col: Color = Color(0.32, 0.33, 0.35)
		pkit6.cylinder(0.06, 5.4, Vector3(0.0, 2.7, 0.0), pole_col, 8)
		pkit6.box(Vector3(1.15, 0.06, 0.06), Vector3(-side_b * 0.55, 5.15, 0.0), pole_col)
		pkit6.cylinder(0.09, 0.5, Vector3(0.0, 0.25, 0.0), pole_col.darkened(0.2), 8)
		pkit6.commit(holder6, 0.5, 0.6, false, "Pole")
		var pivot_b: Node3D = Node3D.new()
		pivot_b.position = Vector3(-side_b * 1.05, 5.12, 0.0)
		holder6.add_child(pivot_b)
		var bkit6: MeshKit = MeshKit.new()
		var main_b: Color = banner_cols[bi_b % banner_cols.size()]
		bkit6.box(Vector3(0.95, 0.85, 0.04), Vector3(0.0, -0.45, 0.0), main_b)
		bkit6.box(Vector3(0.95, 0.42, 0.04), Vector3(0.0, -1.08, 0.0), Color(0.94, 0.93, 0.89))
		bkit6.box(Vector3(0.95, 0.85, 0.04), Vector3(0.0, -1.72, 0.0), main_b.darkened(0.12))
		bkit6.box(Vector3(0.95, 0.42, 0.04), Vector3(0.0, -2.35, 0.0), Color(0.94, 0.93, 0.89))
		bkit6.commit(pivot_b, 0.85, 0.0, false, "Banner")
		_banners.append({"node": pivot_b, "phase": float(bi_b) * 1.7})


func _update_banners(_delta: float) -> void:
	for bn: Dictionary in _banners:
		var pivot2: Node3D = bn["node"] as Node3D
		if pivot2 == null or not is_instance_valid(pivot2):
			continue
		var ph_b2: float = float(bn["phase"])
		pivot2.rotation.x = sin(_crowd_t * 1.3 + ph_b2) * 0.06
		pivot2.rotation.z = sin(_crowd_t * 0.9 + ph_b2 * 2.0) * 0.045


## A rollerblader gliding the footpaths: arms out for balance,
## long stride, inline skates with tiny wheels rolling along.
func _build_rollerblader() -> void:
	var road_ids8: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	for ri8: int in road_ids8:
		var rd8b: RoadData = WorldData.roads[ri8]
		if not rd8b.is_drivable() or rd8b.length < 90.0:
			continue
		var root: Node3D = Node3D.new()
		root.name = "Rollerblader"
		add_child(root)
		var blader: PedMesh = _make_figure(Color(0.75, 0.25, 0.55), Color(0.18, 0.18, 0.22), Color(0.92, 0.76, 0.62), Color(0.16, 0.11, 0.08), 0)
		root.add_child(blader)
		if blader._leg_l != null:
			blader._leg_l.rotation.x = -0.52
		if blader._leg_r != null:
			blader._leg_r.rotation.x = 0.42
		if blader._arm_l != null:
			blader._arm_l.rotation.z = 0.78
			blader._arm_l.rotation.x = -0.25
		if blader._arm_r != null:
			blader._arm_r.rotation.z = -0.78
			blader._arm_r.rotation.x = -0.25
		var skit: MeshKit = MeshKit.new()
		for sx8: float in [-0.12, 0.12]:
			var sz8: float = -0.22 if sx8 < 0.0 else 0.18
			skit.box(Vector3(0.10, 0.09, 0.32), Vector3(sx8, 0.10, sz8), Color(0.15, 0.15, 0.18))
			for wz8 in range(3):
				skit.sphere(0.035, Vector3(sx8, 0.035, sz8 - 0.11 + float(wz8) * 0.11), Color(0.85, 0.80, 0.30), 6, 3)
		skit.commit(root, 0.5, 0.3, false, "Skates")
		_rollerblader = {"node": root, "road": rd8b, "offset": rd8b.length * 0.35, "dir": 1.0, "speed": 4.6, "side": 1.0, "phase": 0.4}
		return


func _place_rollerblader(t: float) -> void:
	if _rollerblader.is_empty():
		return
	var node8: Node3D = _rollerblader["node"] as Node3D
	var rd8c: RoadData = _rollerblader["road"] as RoadData
	if node8 == null or rd8c == null:
		return
	var off_b8: float = clampf(float(_rollerblader["offset"]), 4.0, rd8c.length - 4.0)
	var dirv8: Vector2 = rd8c.direction_at_offset(off_b8) * signf(float(_rollerblader["dir"]))
	var perp_b8: Vector2 = Vector2(-dirv8.y, dirv8.x)
	var p_b8: Vector2 = rd8c.point_at_offset(off_b8) + perp_b8 * ((rd8c.width * 0.5 + 1.1) * float(_rollerblader["side"]))
	var gy_b8: float = WorldData.driving_surface_height(p_b8)
	var ph_b8: float = float(_rollerblader["phase"])
	node8.global_position = Vector3(p_b8.x, gy_b8 + absf(sin(t * 7.2 + ph_b8)) * 0.04, p_b8.y)
	node8.rotation = Vector3(-0.18, atan2(-dirv8.x, -dirv8.y), sin(t * 3.6 + ph_b8) * 0.07)


func _update_rollerblader(delta: float) -> void:
	if _rollerblader.is_empty():
		return
	var rd8d: RoadData = _rollerblader["road"] as RoadData
	if rd8d == null:
		return
	var off_c8: float = float(_rollerblader["offset"]) + float(_rollerblader["dir"]) * float(_rollerblader["speed"]) * delta
	if off_c8 > rd8d.length - 4.0:
		off_c8 = rd8d.length - 4.0
		_rollerblader["dir"] = -1.0
	elif off_c8 < 4.0:
		off_c8 = 4.0
		_rollerblader["dir"] = 1.0
	_rollerblader["offset"] = off_c8
	_place_rollerblader(_crowd_t)


## An e-scooter rider whirring along the footpath: standing on
## the deck, hands on the bars, stem and little wheels below.
func _build_scooter_rider() -> void:
	var road_ids9: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	for ri9: int in road_ids9:
		var rd9b: RoadData = WorldData.roads[ri9]
		if not rd9b.is_drivable() or rd9b.length < 90.0:
			continue
		var root3: Node3D = Node3D.new()
		root3.name = "ScooterRider"
		add_child(root3)
		var rider_s: PedMesh = _make_figure(Color(0.25, 0.30, 0.28), Color(0.20, 0.20, 0.24), Color(0.62, 0.45, 0.32), Color(0.10, 0.09, 0.09), 3)
		root3.add_child(rider_s)
		if rider_s._leg_l != null:
			rider_s._leg_l.rotation.x = -0.22
		if rider_s._leg_r != null:
			rider_s._leg_r.rotation.x = 0.16
		if rider_s._arm_l != null:
			rider_s._arm_l.rotation.x = -0.88
		if rider_s._arm_r != null:
			rider_s._arm_r.rotation.x = -0.88
		var skit9: MeshKit = MeshKit.new()
		var stem_c: Color = Color(0.16, 0.16, 0.19)
		skit9.box(Vector3(0.17, 0.05, 0.58), Vector3(0.0, 0.10, -0.06), stem_c)
		skit9.cylinder(0.026, 1.18, Vector3(0.0, 0.60, -0.32), stem_c, 6, Vector3(-0.28, 0.0, 0.0))
		skit9.box(Vector3(0.46, 0.045, 0.045), Vector3(0.0, 1.14, -0.48), stem_c)
		skit9.commit(root3, 0.4, 0.6, false, "Scooter")
		var wheel_m9: StandardMaterial3D = StandardMaterial3D.new()
		wheel_m9.albedo_color = Color(0.09, 0.09, 0.10)
		wheel_m9.roughness = 0.85
		for wz9: float in [-0.40, 0.26]:
			var swheel := MeshInstance3D.new()
			var stor_m := TorusMesh.new()
			stor_m.inner_radius = 0.075
			stor_m.outer_radius = 0.115
			stor_m.rings = 12
			stor_m.ring_segments = 6
			swheel.mesh = stor_m
			swheel.material_override = wheel_m9
			swheel.rotation.z = PI * 0.5
			swheel.position = Vector3(0.0, 0.115, wz9)
			swheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root3.add_child(swheel)
		_scooter_rider = {"node": root3, "road": rd9b, "offset": rd9b.length * 0.6, "dir": -1.0, "speed": 5.2, "side": -1.0, "phase": 2.1}
		return


func _place_scooter_rider(t: float) -> void:
	if _scooter_rider.is_empty():
		return
	var node9: Node3D = _scooter_rider["node"] as Node3D
	var rd9c: RoadData = _scooter_rider["road"] as RoadData
	if node9 == null or rd9c == null:
		return
	var off_s9: float = clampf(float(_scooter_rider["offset"]), 4.0, rd9c.length - 4.0)
	var dirv9: Vector2 = rd9c.direction_at_offset(off_s9) * signf(float(_scooter_rider["dir"]))
	var perp_s9: Vector2 = Vector2(-dirv9.y, dirv9.x)
	var p_s9: Vector2 = rd9c.point_at_offset(off_s9) + perp_s9 * ((rd9c.width * 0.5 + 1.1) * float(_scooter_rider["side"]))
	var gy_s9: float = WorldData.driving_surface_height(p_s9)
	var ph_s9: float = float(_scooter_rider["phase"])
	node9.global_position = Vector3(p_s9.x, gy_s9 + absf(sin(t * 11.0 + ph_s9)) * 0.012, p_s9.y)
	node9.rotation = Vector3(-0.08, atan2(-dirv9.x, -dirv9.y), sin(t * 2.2 + ph_s9) * 0.03)


func _update_scooter_rider(delta: float) -> void:
	if _scooter_rider.is_empty():
		return
	var rd9d: RoadData = _scooter_rider["road"] as RoadData
	if rd9d == null:
		return
	var off_t9: float = float(_scooter_rider["offset"]) + float(_scooter_rider["dir"]) * float(_scooter_rider["speed"]) * delta
	if off_t9 > rd9d.length - 4.0:
		off_t9 = rd9d.length - 4.0
		_scooter_rider["dir"] = -1.0
	elif off_t9 < 4.0:
		off_t9 = 4.0
		_scooter_rider["dir"] = 1.0
	_scooter_rider["offset"] = off_t9
	_place_scooter_rider(_crowd_t)


## A tradie striding to a job with a ladder on his shoulder:
## hi-vis shirt, hard hat, ladder rails and rungs bouncing
## along at a purposeful pace.
func _build_tradie() -> void:
	var road_ids10: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	for ri10: int in road_ids10:
		var rd10: RoadData = WorldData.roads[ri10]
		if not rd10.is_drivable() or rd10.length < 80.0:
			continue
		var root: Node3D = Node3D.new()
		root.name = "Tradie"
		add_child(root)
		var tradie: PedMesh = _make_figure(Color(0.92, 0.55, 0.12), Color(0.30, 0.28, 0.24), Color(0.62, 0.45, 0.32), Color(0.20, 0.14, 0.10), 1)
		root.add_child(tradie)
		if tradie._leg_l != null:
			tradie._leg_l.rotation.x = -0.42
		if tradie._leg_r != null:
			tradie._leg_r.rotation.x = 0.36
		if tradie._arm_r != null:
			tradie._arm_r.rotation.x = -0.55
			tradie._arm_r.rotation.z = -0.85
		if tradie._arm_l != null:
			tradie._arm_l.rotation.x = 0.30
		var tkit: MeshKit = MeshKit.new()
		tkit.box(Vector3(0.05, 0.05, 2.7), Vector3(0.24, 1.62, 0.15), Color(0.62, 0.64, 0.66), Vector3(0.16, 0.0, 0.10))
		tkit.box(Vector3(0.05, 0.05, 2.7), Vector3(0.44, 1.58, 0.15), Color(0.62, 0.64, 0.66), Vector3(0.16, 0.0, 0.10))
		for rung10 in range(6):
			var rz10: float = -1.05 + float(rung10) * 0.48
			var ry10: float = 1.60 + (rz10 - 0.15) * -0.16
			tkit.box(Vector3(0.24, 0.035, 0.05), Vector3(0.34, ry10, rz10), Color(0.55, 0.57, 0.59), Vector3(0.16, 0.0, 0.10))
		tkit.commit(root, 0.45, 0.6, false, "Ladder")
		var hat10 := MeshInstance3D.new()
		var hatm10 := SphereMesh.new()
		hatm10.radius = 0.165
		hatm10.height = 0.33
		hatm10.radial_segments = 10
		hatm10.rings = 5
		hat10.mesh = hatm10
		var hatmat10: StandardMaterial3D = StandardMaterial3D.new()
		hatmat10.albedo_color = Color(0.95, 0.78, 0.15)
		hatmat10.roughness = 0.45
		hat10.material_override = hatmat10
		hat10.scale = Vector3(1.0, 0.62, 1.0)
		hat10.position = Vector3(0.0, 1.66, 0.0)
		root.add_child(hat10)
		_tradie = {"node": root, "road": rd10, "offset": rd10.length * 0.45, "dir": 1.0, "speed": 1.55, "side": -1.0, "phase": 0.9}
		return


func _place_tradie(t: float) -> void:
	if _tradie.is_empty():
		return
	var node10: Node3D = _tradie["node"] as Node3D
	var rd10b: RoadData = _tradie["road"] as RoadData
	if node10 == null or rd10b == null:
		return
	var off_t10: float = clampf(float(_tradie["offset"]), 4.0, rd10b.length - 4.0)
	var dirv10: Vector2 = rd10b.direction_at_offset(off_t10) * signf(float(_tradie["dir"]))
	var perp_t10: Vector2 = Vector2(-dirv10.y, dirv10.x)
	var p_t10: Vector2 = rd10b.point_at_offset(off_t10) + perp_t10 * ((rd10b.width * 0.5 + 1.25) * float(_tradie["side"]))
	var gy_t10: float = WorldData.driving_surface_height(p_t10)
	var ph_t10: float = float(_tradie["phase"])
	node10.global_position = Vector3(p_t10.x, gy_t10 + absf(sin(t * 5.6 + ph_t10)) * 0.035, p_t10.y)
	node10.rotation = Vector3(0.0, atan2(-dirv10.x, -dirv10.y), sin(t * 5.6 + ph_t10) * 0.03)


func _update_tradie(delta: float) -> void:
	if _tradie.is_empty():
		return
	var rd10c: RoadData = _tradie["road"] as RoadData
	if rd10c == null:
		return
	var off_u10: float = float(_tradie["offset"]) + float(_tradie["dir"]) * float(_tradie["speed"]) * delta
	if off_u10 > rd10c.length - 4.0:
		off_u10 = rd10c.length - 4.0
		_tradie["dir"] = -1.0
	elif off_u10 < 4.0:
		off_u10 = 4.0
		_tradie["dir"] = 1.0
	_tradie["offset"] = off_u10
	_place_tradie(_crowd_t)


## Tourists taking in the sights: one snapping photos by the
## spray shop corner, one reading a map down at the jetty,
## both turning slowly to drink it all in.
func _build_tourists() -> void:
	var spots: Array[Vector2] = []
	var hit_t10: Dictionary = WorldData.nearest_road(RESPRAY_ANCHOR, 60.0)
	if not hit_t10.is_empty():
		var rd_t: RoadData = hit_t10.get("road") as RoadData
		if rd_t != null:
			var off_tour: float = float(hit_t10.get("offset", 20.0))
			var pt_tour: Vector2 = rd_t.point_at_offset(clampf(off_tour + 9.0, 5.0, rd_t.length - 5.0))
			var dir_tour: Vector2 = rd_t.direction_at_offset(clampf(off_tour + 9.0, 5.0, rd_t.length - 5.0))
			var perp_tour: Vector2 = Vector2(-dir_tour.y, dir_tour.x)
			spots.append(pt_tour + perp_tour * (rd_t.width * 0.5 + 1.4))
			spots.append(pt_tour - perp_tour * (rd_t.width * 0.5 + 1.4) + dir_tour * 4.0)
	if _beach_land != Vector2.ZERO and _beach_dir != Vector2.ZERO:
		spots.append(_beach_land + _beach_dir * 9.0)
	var shirt_cols: Array[Color] = [Color(0.85, 0.70, 0.25), Color(0.30, 0.65, 0.75)]
	for si10 in range(spots.size()):
		var holder10: Node3D = Node3D.new()
		holder10.name = "Tourist%d" % si10
		add_child(holder10)
		var tourist: PedMesh = _make_figure(shirt_cols[si10 % shirt_cols.size()], Color(0.45, 0.38, 0.30), Color(0.92, 0.76, 0.62) if si10 % 2 == 0 else Color(0.55, 0.38, 0.26), Color(0.16, 0.11, 0.08), si10 % 4)
		holder10.add_child(tourist)
		var gy_t10: float = WorldData.driving_surface_height(spots[si10])
		holder10.global_position = Vector3(spots[si10].x, gy_t10, spots[si10].y)
		var base_yaw: float = atan2(RESPRAY_ANCHOR.x - spots[si10].x, RESPRAY_ANCHOR.y - spots[si10].y) + PI
		holder10.rotation.y = base_yaw
		var tkit10: MeshKit = MeshKit.new()
		if si10 % 2 == 0:
			if tourist._arm_l != null:
				tourist._arm_l.rotation.x = -1.15
			if tourist._arm_r != null:
				tourist._arm_r.rotation.x = -1.15
			tkit10.box(Vector3(0.20, 0.13, 0.10), Vector3(0.0, 1.52, -0.30), Color(0.12, 0.12, 0.14))
			tkit10.cylinder(0.035, 0.10, Vector3(0.0, 1.53, -0.38), Color(0.20, 0.20, 0.24), 8, Vector3(PI * 0.5, 0.0, 0.0))
		else:
			if tourist._arm_l != null:
				tourist._arm_l.rotation.x = -0.85
			if tourist._arm_r != null:
				tourist._arm_r.rotation.x = -0.85
			tkit10.box(Vector3(0.42, 0.30, 0.03), Vector3(0.0, 1.25, -0.32), Color(0.94, 0.92, 0.86), Vector3(-0.35, 0.0, 0.0))
			tkit10.box(Vector3(0.36, 0.24, 0.035), Vector3(0.0, 1.26, -0.33), Color(0.65, 0.75, 0.85), Vector3(-0.35, 0.0, 0.0))
		tkit10.commit(holder10, 0.6, 0.2, false, "TouristKit")
		_tourists.append({"node": holder10, "base_yaw": base_yaw, "phase": float(si10) * 1.9})


func _update_tourists(delta: float) -> void:
	for to2: Dictionary in _tourists:
		var node_t2: Node3D = to2["node"] as Node3D
		if node_t2 == null or not is_instance_valid(node_t2):
			continue
		var ph_to: float = float(to2["phase"]) + delta * 0.35
		to2["phase"] = ph_to
		node_t2.rotation.y = float(to2["base_yaw"]) + sin(ph_to) * 0.55


## A bench-sitter feeding the pigeons down at the beach: slatted
## bench facing the water, crumbs scattered, and a little flock
## pecking and shuffling around their feet.
func _build_feeder() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along8: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp8: Vector2 = _beach_land - _beach_dir * 7.0 + along8 * 6.0
	var gy8: float = WorldData.driving_surface_height(wp8)
	var holder8: Node3D = Node3D.new()
	holder8.name = "PigeonFeeder"
	holder8.position = Vector3(wp8.x, gy8, wp8.y)
	holder8.rotation.y = atan2(-_beach_dir.x, _beach_dir.y)
	add_child(holder8)
	_feeder_root = holder8
	var bkit8: MeshKit = MeshKit.new()
	var bench_c: Color = Color(0.45, 0.32, 0.20)
	for sl8 in range(3):
		bkit8.box(Vector3(1.9, 0.05, 0.13), Vector3(0.0, 0.45, -0.16 + float(sl8) * 0.16), bench_c)
	for sl9 in range(2):
		bkit8.box(Vector3(1.9, 0.13, 0.04), Vector3(0.0, 0.72 + float(sl9) * 0.22, 0.24 + float(sl9) * 0.03), bench_c, Vector3(-0.18, 0.0, 0.0))
	for lx8: float in [-0.85, 0.85]:
		bkit8.box(Vector3(0.08, 0.45, 0.42), Vector3(lx8, 0.22, 0.0), Color(0.25, 0.24, 0.24))
		bkit8.box(Vector3(0.08, 0.55, 0.06), Vector3(lx8, 0.72, 0.26), Color(0.25, 0.24, 0.24), Vector3(-0.18, 0.0, 0.0))
	bkit8.commit(holder8, 0.8, 0.0, false, "Bench")
	var sitter_f: PedMesh = _make_figure(Color(0.45, 0.42, 0.38), Color(0.30, 0.28, 0.26), Color(0.92, 0.76, 0.62), Color(0.55, 0.52, 0.50), 2)
	holder8.add_child(sitter_f)
	sitter_f.position = Vector3(-0.25, -0.40, 0.08)
	if sitter_f._leg_l != null:
		sitter_f._leg_l.rotation.x = -1.45
	if sitter_f._leg_r != null:
		sitter_f._leg_r.rotation.x = -1.45
	if sitter_f._arm_r != null:
		sitter_f._arm_r.rotation.x = -0.55
	if sitter_f._arm_l != null:
		sitter_f._arm_l.rotation.x = -0.15
	var bird_cols: Array[Color] = [Color(0.48, 0.49, 0.53), Color(0.38, 0.39, 0.44), Color(0.60, 0.60, 0.63), Color(0.88, 0.87, 0.84), Color(0.44, 0.42, 0.46)]
	var bird_spots: Array[Vector3] = [Vector3(-0.55, 0.0, -0.85), Vector3(0.15, 0.0, -1.05), Vector3(0.55, 0.0, -0.75), Vector3(-0.15, 0.0, -1.35), Vector3(0.75, 0.0, -1.20)]
	for bi8 in range(5):
		var bird: Node3D = Node3D.new()
		bird.position = bird_spots[bi8]
		bird.rotation.y = PI + float(bi8) * 0.5
		holder8.add_child(bird)
		var body8 := MeshInstance3D.new()
		var bsm8 := SphereMesh.new()
		bsm8.radius = 0.5
		bsm8.height = 1.0
		bsm8.radial_segments = 8
		bsm8.rings = 5
		body8.mesh = bsm8
		var bmat8: StandardMaterial3D = StandardMaterial3D.new()
		bmat8.albedo_color = bird_cols[bi8]
		bmat8.roughness = 0.9
		body8.material_override = bmat8
		body8.scale = Vector3(0.34, 0.30, 0.50)
		body8.position = Vector3(0.0, 0.10, 0.02)
		body8.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(body8)
		var head8 := MeshInstance3D.new()
		var hsm8 := SphereMesh.new()
		hsm8.radius = 0.055
		hsm8.height = 0.11
		hsm8.radial_segments = 8
		hsm8.rings = 4
		head8.mesh = hsm8
		head8.material_override = bmat8
		head8.position = Vector3(0.0, 0.185, -0.13)
		head8.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(head8)
		var tail8 := MeshInstance3D.new()
		var tsm8 := BoxMesh.new()
		tsm8.size = Vector3(0.09, 0.018, 0.13)
		tail8.mesh = tsm8
		tail8.material_override = bmat8
		tail8.position = Vector3(0.0, 0.13, 0.17)
		tail8.rotation.x = 0.45
		tail8.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bird.add_child(tail8)
		_feeder_birds.append({"node": bird, "base_yaw": bird.rotation.y, "phase": float(bi8) * 1.37})


func _update_feeder(delta: float) -> void:
	for bd8: Dictionary in _feeder_birds:
		var bird2: Node3D = bd8["node"] as Node3D
		if bird2 == null or not is_instance_valid(bird2):
			continue
		var ph8: float = float(bd8["phase"]) + delta * 2.3
		bd8["phase"] = ph8
		var peck8: float = sin(ph8)
		bird2.rotation.x = -0.42 * peck8 * peck8 * (1.0 if peck8 > 0.0 else 0.0)
		bird2.rotation.y = float(bd8["base_yaw"]) + sin(ph8 * 0.23) * 0.45


## An off-leash dog doing laps of the beach park chasing its
## own tail around a red ball: loping circle with a wagging tail.
func _build_offleash_dog() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along9: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var c9: Vector2 = _beach_land - _beach_dir * 11.0 + along9 * 15.0
	_offleash_centre = Vector3(c9.x, WorldData.driving_surface_height(c9), c9.y)
	var ball9 := MeshInstance3D.new()
	var bsm9 := SphereMesh.new()
	bsm9.radius = 0.09
	bsm9.height = 0.18
	bsm9.radial_segments = 10
	bsm9.rings = 6
	ball9.mesh = bsm9
	var bmat9: StandardMaterial3D = StandardMaterial3D.new()
	bmat9.albedo_color = Color(0.80, 0.16, 0.12)
	bmat9.roughness = 0.6
	ball9.material_override = bmat9
	ball9.position = _offleash_centre + Vector3(1.3, 0.09, 0.4)
	ball9.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball9)
	var dog9: Node3D = Node3D.new()
	dog9.name = "OffLeashDog"
	_offleash_dog = dog9
	add_child(dog9)
	var dkit9: MeshKit = MeshKit.new()
	var dc9: Color = Color(0.72, 0.55, 0.34)
	dkit9.box(Vector3(0.30, 0.30, 0.62), Vector3(0.0, 0.42, 0.0), dc9)
	dkit9.box(Vector3(0.24, 0.24, 0.26), Vector3(0.0, 0.58, -0.42), dc9)
	dkit9.box(Vector3(0.16, 0.14, 0.18), Vector3(0.0, 0.50, -0.60), dc9.darkened(0.15))
	for ex9: float in [-0.09, 0.09]:
		dkit9.box(Vector3(0.07, 0.16, 0.10), Vector3(ex9, 0.72, -0.40), dc9.darkened(0.3))
	for lx9: float in [-0.10, 0.10]:
		for lz9: float in [-0.22, 0.22]:
			dkit9.cylinder(0.035, 0.30, Vector3(lx9, 0.15, lz9), dc9.darkened(0.12), 6)
	dkit9.box(Vector3(0.32, 0.06, 0.10), Vector3(0.0, 0.52, -0.38), Color(0.16, 0.45, 0.72))
	dkit9.commit(dog9, 0.85, 0.0, false, "OffLeashDogBody")
	var tail9 := MeshInstance3D.new()
	tail9.name = "Tail"
	var tm9 := BoxMesh.new()
	tm9.size = Vector3(0.05, 0.05, 0.30)
	tail9.mesh = tm9
	var tmat9: StandardMaterial3D = StandardMaterial3D.new()
	tmat9.albedo_color = dc9.darkened(0.15)
	tail9.material_override = tmat9
	tail9.position = Vector3(0.0, 0.52, 0.42)
	tail9.rotation.x = -0.5
	tail9.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	dog9.add_child(tail9)
	_offleash_tail = tail9
	_update_offleash(0.0)


func _update_offleash(delta: float) -> void:
	if _offleash_dog == null or not is_instance_valid(_offleash_dog):
		return
	_offleash_phase += delta * 0.55
	var ang9: float = _offleash_phase
	var rad9: float = 8.5 + sin(ang9 * 0.7) * 2.2
	var px9: float = _offleash_centre.x + cos(ang9) * rad9
	var pz9: float = _offleash_centre.z + sin(ang9) * rad9
	_offleash_dog.position = Vector3(px9, _offleash_centre.y + absf(sin(ang9 * 9.0)) * 0.07, pz9)
	_offleash_dog.rotation.y = PI - ang9
	if _offleash_tail != null and is_instance_valid(_offleash_tail):
		_offleash_tail.rotation.z = sin(ang9 * 26.0) * 0.55


## Two sunbathers stretched out on striped towels down the
## sand from the pigeon bench, beach bags at their sides.
func _build_sunbathers() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along10: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp10: Vector2 = _beach_land - _beach_dir * 9.0 - along10 * 10.0
	var gy10: float = WorldData.driving_surface_height(wp10)
	var holder10: Node3D = Node3D.new()
	holder10.name = "Sunbathers"
	holder10.position = Vector3(wp10.x, gy10, wp10.y)
	holder10.rotation.y = atan2(-_beach_dir.x, _beach_dir.y)
	add_child(holder10)
	_sun_root = holder10
	var towel_cols10: Array[Color] = [Color(0.85, 0.45, 0.25), Color(0.25, 0.55, 0.70)]
	for bi10 in range(2):
		var bx10: float = -0.95 + float(bi10) * 1.9
		var tkit10: MeshKit = MeshKit.new()
		for stripe10 in range(4):
			tkit10.box(Vector3(0.74, 0.03, 0.48), Vector3(bx10, 0.03, -0.72 + float(stripe10) * 0.48), towel_cols10[bi10].lightened(float(stripe10 % 2) * 0.25))
		tkit10.commit(holder10, 0.7, 0.0, false, "Towel")
		var bather10: PedMesh = _make_figure(Color(0.85, 0.30, 0.25) if bi10 == 0 else Color(0.20, 0.35, 0.65), Color(0.25, 0.22, 0.20), Color(0.92, 0.76, 0.62) if bi10 == 0 else Color(0.62, 0.45, 0.32), Color(0.20, 0.14, 0.10), bi10)
		bather10.rotation.x = PI * 0.5
		bather10.rotation.y = PI + float(bi10) * 0.35
		bather10.position = Vector3(bx10, 0.06, -0.85)
		holder10.add_child(bather10)
		var bag10 := MeshInstance3D.new()
		var bgm10 := BoxMesh.new()
		bgm10.size = Vector3(0.36, 0.26, 0.18)
		bag10.mesh = bgm10
		var bagmat10: StandardMaterial3D = StandardMaterial3D.new()
		bagmat10.albedo_color = Color(0.90, 0.75, 0.20) if bi10 == 0 else Color(0.75, 0.25, 0.45)
		bagmat10.roughness = 0.85
		bag10.material_override = bagmat10
		bag10.position = Vector3(bx10 + 0.62, 0.13, 0.45)
		bag10.rotation.y = 0.4 * float(bi10)
		bag10.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder10.add_child(bag10)


## Two slow promenade walkers: an elderly stroller leaning on
## a walking stick, and a shopper pushing a trolley with the
## groceries home, both ambling the footpaths near the shops.
func _build_prom_walkers() -> void:
	var root11: Node3D = Node3D.new()
	root11.name = "PromWalkers"
	add_child(root11)
	var road_ids11: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 420.0, 40)
	var made11: int = 0
	for ri11: int in road_ids11:
		if made11 >= 4:
			break
		var rd11: RoadData = WorldData.roads[ri11]
		if not rd11.is_drivable() or rd11.length < (110.0 if made11 < 2 else 90.0):
			continue
		var holder11: Node3D = Node3D.new()
		root11.add_child(holder11)
		if made11 == 0:
			var elder11: PedMesh = _make_figure(Color(0.55, 0.53, 0.50), Color(0.42, 0.40, 0.38), Color(0.92, 0.76, 0.62), Color(0.82, 0.80, 0.78), 3)
			holder11.add_child(elder11)
			elder11.rotation.x = 0.16
			if elder11._leg_l != null:
				elder11._leg_l.rotation.x = -0.20
			if elder11._leg_r != null:
				elder11._leg_r.rotation.x = 0.16
			if elder11._arm_r != null:
				elder11._arm_r.rotation.x = -0.52
			if elder11._arm_l != null:
				elder11._arm_l.rotation.x = -0.14
			var skit11: MeshKit = MeshKit.new()
			skit11.cylinder(0.02, 0.98, Vector3(0.30, 0.46, -0.20), Color(0.35, 0.26, 0.18), 6, Vector3(0.22, 0.0, 0.10))
			skit11.commit(holder11, 0.8, 0.0, false, "Stick")
		elif made11 == 1:
			var shop11: PedMesh = _make_figure(Color(0.30, 0.45, 0.62), Color(0.22, 0.22, 0.28), Color(0.62, 0.45, 0.32), Color(0.16, 0.11, 0.08), 1)
			holder11.add_child(shop11)
			if shop11._leg_l != null:
				shop11._leg_l.rotation.x = -0.28
			if shop11._leg_r != null:
				shop11._leg_r.rotation.x = 0.22
			if shop11._arm_l != null:
				shop11._arm_l.rotation.x = -0.92
			if shop11._arm_r != null:
				shop11._arm_r.rotation.x = -0.92
			var tkit11: MeshKit = MeshKit.new()
			var steel11: Color = Color(0.62, 0.64, 0.66)
			tkit11.box(Vector3(0.55, 0.05, 0.42), Vector3(0.0, 0.45, -0.62), steel11)
			for cx11: float in [-0.26, 0.26]:
				for cz11: float in [-0.20, 0.20]:
					tkit11.box(Vector3(0.035, 0.50, 0.035), Vector3(cx11, 0.71, -0.62 + cz11), steel11.darkened(0.1))
			for cz12: float in [-0.20, 0.20]:
				tkit11.box(Vector3(0.56, 0.04, 0.04), Vector3(0.0, 0.96, -0.62 + cz12), steel11)
			tkit11.box(Vector3(0.52, 0.045, 0.045), Vector3(0.0, 1.0, -0.36), steel11.darkened(0.15))
			tkit11.box(Vector3(0.30, 0.24, 0.26), Vector3(-0.10, 0.68, -0.64), Color(0.85, 0.55, 0.20))
			tkit11.box(Vector3(0.26, 0.20, 0.22), Vector3(0.13, 0.66, -0.58), Color(0.30, 0.62, 0.35))
			for wx11: float in [-0.24, 0.24]:
				tkit11.cylinder(0.09, 0.05, Vector3(wx11, 0.09, -0.46), Color(0.12, 0.12, 0.13), 8, Vector3(0.0, 0.0, PI * 0.5))
			tkit11.commit(holder11, 0.8, 0.0, false, "Trolley")
		elif made11 == 2:
			var his12: PedMesh = _make_figure(Color(0.35, 0.40, 0.55), Color(0.30, 0.28, 0.26), Color(0.62, 0.45, 0.32), Color(0.16, 0.11, 0.08), 0)
			his12.position = Vector3(-0.28, 0.0, 0.0)
			holder11.add_child(his12)
			var hers12: PedMesh = _make_figure(Color(0.78, 0.45, 0.30), Color(0.45, 0.35, 0.30), Color(0.92, 0.76, 0.62), Color(0.30, 0.18, 0.10), 2)
			hers12.position = Vector3(0.28, 0.0, 0.0)
			holder11.add_child(hers12)
			for fig12: PedMesh in [his12, hers12]:
				if fig12._leg_l != null:
					fig12._leg_l.rotation.x = -0.24
				if fig12._leg_r != null:
					fig12._leg_r.rotation.x = 0.20
				if fig12._arm_l != null:
					fig12._arm_l.rotation.x = -0.30
				if fig12._arm_r != null:
					fig12._arm_r.rotation.x = -0.30
		else:
			var gran18: PedMesh = _make_figure(Color(0.60, 0.52, 0.48), Color(0.45, 0.42, 0.40), Color(0.92, 0.76, 0.62), Color(0.85, 0.83, 0.80), 3)
			gran18.position = Vector3(-0.24, 0.0, 0.0)
			gran18.rotation.x = 0.15
			holder11.add_child(gran18)
			if gran18._leg_l != null:
				gran18._leg_l.rotation.x = -0.18
			if gran18._leg_r != null:
				gran18._leg_r.rotation.x = 0.14
			if gran18._arm_r != null:
				gran18._arm_r.rotation.x = -0.50
			if gran18._arm_l != null:
				gran18._arm_l.rotation.x = -0.28
			var tot18: PedMesh = _make_figure(Color(0.85, 0.35, 0.45), Color(0.30, 0.45, 0.65), Color(0.92, 0.76, 0.62), Color(0.16, 0.11, 0.08), 1)
			tot18.scale = Vector3.ONE * 0.55
			tot18.position = Vector3(0.30, 0.0, -0.05)
			holder11.add_child(tot18)
			if tot18._arm_l != null:
				tot18._arm_l.rotation.x = -0.45
			if tot18._arm_r != null:
				tot18._arm_r.rotation.x = -0.20
			var skit18: MeshKit = MeshKit.new()
			skit18.cylinder(0.02, 0.98, Vector3(-0.52, 0.46, -0.20), Color(0.35, 0.26, 0.18), 6, Vector3(0.22, 0.0, 0.10))
			skit18.commit(holder11, 0.8, 0.0, false, "Stick2")
		_prom_walkers.append({"node": holder11, "road": rd11, "offset": rd11.length * (0.3 + 0.25 * float(made11)), "dir": 1.0 if made11 == 0 else -1.0, "speed": 0.85 if made11 == 0 else (1.15 if made11 == 1 else (1.05 if made11 == 2 else 0.8)), "side": 1.0 if made11 == 0 else -1.0, "phase": float(made11) * 1.9})
		made11 += 1
	for pw11: Dictionary in _prom_walkers:
		_place_prom_walker(pw11)


func _place_prom_walker(wk11: Dictionary) -> void:
	var node11: Node3D = wk11["node"] as Node3D
	var rd11b: RoadData = wk11["road"] as RoadData
	if node11 == null or rd11b == null:
		return
	var off11: float = clampf(float(wk11["offset"]), 4.0, rd11b.length - 4.0)
	var dirv11: Vector2 = rd11b.direction_at_offset(off11) * signf(float(wk11["dir"]))
	var perp11: Vector2 = Vector2(-dirv11.y, dirv11.x)
	var lat11: float = (rd11b.width * 0.5 + 1.2) * float(wk11["side"])
	var p11: Vector2 = rd11b.point_at_offset(off11) + perp11 * lat11
	var gy11: float = WorldData.driving_surface_height(p11)
	var ph11: float = float(wk11["phase"])
	node11.global_position = Vector3(p11.x, gy11 + absf(sin(ph11)) * 0.02, p11.y)
	node11.rotation = Vector3(0.0, atan2(-dirv11.x, -dirv11.y), sin(ph11) * 0.02)


func _update_prom_walkers(delta: float) -> void:
	for wk12: Dictionary in _prom_walkers:
		var rd12: RoadData = wk12["road"] as RoadData
		if rd12 == null:
			continue
		var off12: float = float(wk12["offset"]) + float(wk12["dir"]) * float(wk12["speed"]) * delta
		if off12 > rd12.length - 6.0:
			off12 = rd12.length - 6.0
			wk12["dir"] = -1.0
		elif off12 < 6.0:
			off12 = 6.0
			wk12["dir"] = 1.0
		wk12["offset"] = off12
		wk12["phase"] = float(wk12["phase"]) + delta * float(wk12["speed"]) * 3.4
		_place_prom_walker(wk12)


## A metal detectorist sweeping the sand down the beach from
## the sunbathers: hunched figure swinging the coil low over
## the ground with headphones on.
func _build_detectorist() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along13: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp13: Vector2 = _beach_land - _beach_dir * 8.0 + along13 * 13.0
	var gy13: float = WorldData.driving_surface_height(wp13)
	var holder13: Node3D = Node3D.new()
	holder13.name = "Detectorist"
	holder13.position = Vector3(wp13.x, gy13, wp13.y)
	holder13.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + 0.5
	add_child(holder13)
	_detector_root = holder13
	var digger13: PedMesh = _make_figure(Color(0.45, 0.50, 0.30), Color(0.40, 0.36, 0.30), Color(0.62, 0.45, 0.32), Color(0.30, 0.22, 0.14), 1)
	digger13.rotation.x = 0.38
	holder13.add_child(digger13)
	if digger13._arm_r != null:
		digger13._arm_r.rotation.x = -0.85
	if digger13._arm_l != null:
		digger13._arm_l.rotation.x = -0.55
	var dkit13: MeshKit = MeshKit.new()
	dkit13.cylinder(0.018, 1.15, Vector3(0.26, 0.55, -0.48), Color(0.20, 0.20, 0.22), 6, Vector3(0.55, 0.0, 0.0))
	dkit13.cylinder(0.14, 0.035, Vector3(0.26, 0.07, -0.85), Color(0.16, 0.16, 0.18), 12, Vector3(0.35, 0.0, 0.0))
	dkit13.box(Vector3(0.20, 0.14, 0.06), Vector3(0.26, 1.02, -0.22), Color(0.85, 0.65, 0.15))
	dkit13.commit(holder13, 0.8, 0.0, false, "Detector")
	var phones13 := MeshInstance3D.new()
	var phm13 := BoxMesh.new()
	phm13.size = Vector3(0.27, 0.06, 0.27)
	phones13.mesh = phm13
	var phmat13: StandardMaterial3D = StandardMaterial3D.new()
	phmat13.albedo_color = Color(0.14, 0.14, 0.15)
	phmat13.roughness = 0.7
	phones13.material_override = phmat13
	phones13.position = Vector3(0.0, 1.62, -0.06)
	phones13.rotation.x = 0.38
	phones13.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder13.add_child(phones13)


## A drone pilot in the beach park flying slow circuits:
## thumbs on the controller, eyes up on the quadcopter
## hovering out over the sand with its rotors blurred.
func _build_drone_pilot() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along14: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp14: Vector2 = _beach_land - _beach_dir * 10.0 - along14 * 20.0
	var gy14: float = WorldData.driving_surface_height(wp14)
	var holder14: Node3D = Node3D.new()
	holder14.name = "DronePilot"
	holder14.position = Vector3(wp14.x, gy14, wp14.y)
	holder14.rotation.y = atan2(-_beach_dir.x, _beach_dir.y)
	add_child(holder14)
	var pilot14: PedMesh = _make_figure(Color(0.25, 0.28, 0.32), Color(0.20, 0.20, 0.24), Color(0.48, 0.34, 0.24), Color(0.12, 0.10, 0.09), 2)
	holder14.add_child(pilot14)
	if pilot14._arm_l != null:
		pilot14._arm_l.rotation.x = -1.15
	if pilot14._arm_r != null:
		pilot14._arm_r.rotation.x = -1.15
	var ckit14: MeshKit = MeshKit.new()
	ckit14.box(Vector3(0.30, 0.09, 0.16), Vector3(0.0, 1.18, -0.44), Color(0.14, 0.14, 0.16))
	ckit14.commit(holder14, 0.8, 0.0, false, "Controller")
	var drone14: Node3D = Node3D.new()
	drone14.name = "Drone"
	holder14.add_child(drone14)
	_drone = drone14
	var dkit14: MeshKit = MeshKit.new()
	var body14: Color = Color(0.22, 0.23, 0.26)
	dkit14.box(Vector3(0.30, 0.09, 0.30), Vector3.ZERO, body14)
	dkit14.sphere(0.055, Vector3(0.0, -0.05, -0.13), Color(0.10, 0.12, 0.18))
	for ax14: float in [-0.24, 0.24]:
		for az14: float in [-0.24, 0.24]:
			dkit14.box(Vector3(0.20, 0.04, 0.20), Vector3(ax14 * 0.55, 0.02, az14 * 0.55), body14.darkened(0.15), Vector3(0.0, atan2(-az14, ax14) + PI * 0.25, 0.0))
			dkit14.cylinder(0.115, 0.015, Vector3(ax14, 0.07, az14), Color(0.55, 0.56, 0.58), 10)
	dkit14.commit(drone14, 0.8, 0.0, false, "DroneBody")
	_update_drone(0.0)


func _update_drone(delta: float) -> void:
	if _drone == null or not is_instance_valid(_drone):
		return
	_drone_phase += delta
	var t14: float = _drone_phase
	_drone.position = Vector3(sin(t14 * 0.9) * 0.8, 6.5 + sin(t14 * 1.7) * 0.25, -3.5 + cos(t14 * 0.7) * 0.6)
	_drone.rotation.y = sin(t14 * 0.5) * 0.3


## Beach extras: a kayaker shouldering their boat toward the
## water, and the red-banded shark warning sign facing the
## swimmers coming off the sand.
func _build_beach_extras() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along15: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp15: Vector2 = _beach_land - _beach_dir * 6.0 + along15 * 24.0
	var gy15: float = WorldData.driving_surface_height(wp15)
	var holder15: Node3D = Node3D.new()
	holder15.name = "BeachExtras"
	holder15.position = Vector3(wp15.x, gy15, wp15.y)
	holder15.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder15)
	_beachx_root = holder15
	var kayaker15: PedMesh = _make_figure(Color(0.85, 0.45, 0.15), Color(0.20, 0.20, 0.24), Color(0.48, 0.34, 0.24), Color(0.16, 0.11, 0.08), 0)
	holder15.add_child(kayaker15)
	if kayaker15._arm_r != null:
		kayaker15._arm_r.rotation.x = -2.55
	if kayaker15._arm_l != null:
		kayaker15._arm_l.rotation.x = -0.35
	if kayaker15._leg_l != null:
		kayaker15._leg_l.rotation.x = -0.30
	if kayaker15._leg_r != null:
		kayaker15._leg_r.rotation.x = 0.24
	var kkit15: MeshKit = MeshKit.new()
	kkit15.box(Vector3(0.58, 0.26, 2.70), Vector3(0.44, 1.60, 0.0), Color(0.85, 0.45, 0.15))
	kkit15.box(Vector3(0.40, 0.08, 0.80), Vector3(0.44, 1.76, -0.15), Color(0.12, 0.12, 0.13))
	kkit15.commit(holder15, 0.8, 0.0, false, "Kayak")
	var skit15: MeshKit = MeshKit.new()
	var sign15: Color = Color(0.92, 0.92, 0.90)
	for px15: float in [-0.58, 0.58]:
		skit15.box(Vector3(0.09, 2.3, 0.09), Vector3(3.4 + px15, 1.15, -1.2), Color(0.42, 0.34, 0.26))
	skit15.box(Vector3(1.55, 0.90, 0.06), Vector3(3.4, 1.85, -1.2), sign15)
	skit15.box(Vector3(1.55, 0.24, 0.075), Vector3(3.4, 2.12, -1.2), Color(0.78, 0.16, 0.12))
	for ln15 in range(3):
		skit15.box(Vector3(1.15 - float(ln15) * 0.22, 0.07, 0.075), Vector3(3.4 - float(ln15) * 0.08, 1.82 - float(ln15) * 0.17, -1.2), Color(0.20, 0.20, 0.22))
	skit15.commit(holder15, 0.8, 0.0, false, "SharkSign")


## A kid digging a moat at the waterline: crouched over a
## brand-new sandcastle with turrets, red bucket in hand.
func _build_sandcastle_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along16: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp16: Vector2 = _beach_land - _beach_dir * 4.5 - along16 * 28.0
	var gy16: float = WorldData.driving_surface_height(wp16)
	var holder16: Node3D = Node3D.new()
	holder16.name = "SandcastleKid"
	holder16.position = Vector3(wp16.x, gy16, wp16.y)
	holder16.rotation.y = atan2(-_beach_dir.x, _beach_dir.y)
	add_child(holder16)
	_dig_root = holder16
	var kid16: PedMesh = _make_figure(Color(0.25, 0.65, 0.80), Color(0.85, 0.45, 0.25), Color(0.92, 0.76, 0.62), Color(0.30, 0.18, 0.10), 1)
	kid16.scale = Vector3.ONE * 0.72
	kid16.rotation.x = 0.62
	kid16.position = Vector3(0.0, 0.05, 0.55)
	holder16.add_child(kid16)
	if kid16._arm_r != null:
		kid16._arm_r.rotation.x = -0.9
	if kid16._arm_l != null:
		kid16._arm_l.rotation.x = -0.5
	var ckit16: MeshKit = MeshKit.new()
	var sand16: Color = Color(0.82, 0.72, 0.52)
	ckit16.cylinder(0.34, 0.30, Vector3(0.0, 0.15, -0.35), sand16, 10)
	ckit16.cylinder(0.13, 0.34, Vector3(-0.34, 0.17, -0.35), sand16.darkened(0.06), 8)
	ckit16.cylinder(0.13, 0.42, Vector3(0.34, 0.21, -0.35), sand16.darkened(0.06), 8)
	ckit16.cylinder(0.09, 0.26, Vector3(0.0, 0.42, -0.35), sand16.darkened(0.03), 8)
	ckit16.cylinder(0.11, 0.20, Vector3(0.38, 0.10, 0.05), Color(0.80, 0.16, 0.12), 10, Vector3.ZERO, 0.085)
	ckit16.box(Vector3(0.05, 0.16, 0.05), Vector3(0.30, 0.06, -0.15), Color(0.85, 0.70, 0.15), Vector3(0.5, 0.0, 0.3))
	ckit16.commit(holder16, 0.8, 0.0, false, "Sandcastle")


## A toddler riding on dad's shoulders down the sand: legs
## dangling, arms out for balance, broad hat flapping.
func _build_shoulder_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along17: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp17: Vector2 = _beach_land - _beach_dir * 7.5 - along17 * 36.0
	var gy17: float = WorldData.driving_surface_height(wp17)
	var holder17: Node3D = Node3D.new()
	holder17.name = "ShoulderKid"
	holder17.position = Vector3(wp17.x, gy17, wp17.y)
	holder17.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder17)
	_shoulder_root = holder17
	var dad17: PedMesh = _make_figure(Color(0.30, 0.55, 0.35), Color(0.35, 0.30, 0.26), Color(0.62, 0.45, 0.32), Color(0.20, 0.14, 0.10), 0)
	holder17.add_child(dad17)
	if dad17._arm_l != null:
		dad17._arm_l.rotation.x = -2.45
	if dad17._arm_r != null:
		dad17._arm_r.rotation.x = -2.45
	var tod17: PedMesh = _make_figure(Color(0.90, 0.55, 0.20), Color(0.85, 0.70, 0.30), Color(0.92, 0.76, 0.62), Color(0.16, 0.11, 0.08), 2)
	tod17.scale = Vector3.ONE * 0.55
	tod17.position = Vector3(0.0, 1.50, -0.02)
	holder17.add_child(tod17)
	if tod17._leg_l != null:
		tod17._leg_l.rotation.x = -1.25
	if tod17._leg_r != null:
		tod17._leg_r.rotation.x = -1.25
	if tod17._arm_l != null:
		tod17._arm_l.rotation.z = 0.85
	if tod17._arm_r != null:
		tod17._arm_r.rotation.z = -0.85
	var hkit17: MeshKit = MeshKit.new()
	hkit17.cylinder(0.20, 0.035, Vector3(0.0, 1.86, -0.02), Color(0.88, 0.80, 0.55), 12)
	hkit17.cylinder(0.105, 0.09, Vector3(0.0, 1.91, -0.02), Color(0.88, 0.80, 0.55), 10)
	hkit17.commit(holder17, 0.8, 0.0, false, "SunHat")


## Two mates tossing a frisbee in the beach park: one in
## follow-through, the other setting under the catch with
## the disc frozen mid-flight between them.
func _build_frisbee_pair() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along19: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp19: Vector2 = _beach_land - _beach_dir * 12.0 - along19 * 44.0
	var gy19: float = WorldData.driving_surface_height(wp19)
	var holder19: Node3D = Node3D.new()
	holder19.name = "FrisbeePair"
	holder19.position = Vector3(wp19.x, gy19, wp19.y)
	holder19.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder19)
	_frisbee_root = holder19
	var thrower19: PedMesh = _make_figure(Color(0.85, 0.60, 0.20), Color(0.25, 0.35, 0.55), Color(0.92, 0.76, 0.62), Color(0.20, 0.14, 0.10), 0)
	thrower19.position = Vector3(0.0, 0.0, -2.6)
	holder19.add_child(thrower19)
	if thrower19._arm_r != null:
		thrower19._arm_r.rotation.x = -0.85
		thrower19._arm_r.rotation.y = -0.5
	if thrower19._arm_l != null:
		thrower19._arm_l.rotation.x = 0.30
	var catcher19: PedMesh = _make_figure(Color(0.30, 0.60, 0.45), Color(0.55, 0.45, 0.30), Color(0.48, 0.34, 0.24), Color(0.12, 0.10, 0.09), 2)
	catcher19.position = Vector3(0.0, 0.0, 2.6)
	catcher19.rotation.y = PI
	holder19.add_child(catcher19)
	if catcher19._arm_l != null:
		catcher19._arm_l.rotation.x = -1.55
	if catcher19._arm_r != null:
		catcher19._arm_r.rotation.x = -1.45
	var fkit19: MeshKit = MeshKit.new()
	fkit19.cylinder(0.145, 0.025, Vector3(0.15, 1.35, 0.3), Color(0.85, 0.25, 0.20), 14, Vector3(0.25, 0.0, 0.15))
	fkit19.commit(holder19, 0.8, 0.0, false, "Frisbee")


## A beach artist working en plein air: beret on, brush up
## at a canvas on a tripod easel, palette in the other hand.
func _build_beach_artist() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along20: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp20: Vector2 = _beach_land - _beach_dir * 8.5 + along20 * 31.0
	var gy20: float = WorldData.driving_surface_height(wp20)
	var holder20: Node3D = Node3D.new()
	holder20.name = "BeachArtist"
	holder20.position = Vector3(wp20.x, gy20, wp20.y)
	holder20.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder20)
	_easel_root = holder20
	var artist20: PedMesh = _make_figure(Color(0.42, 0.36, 0.30), Color(0.30, 0.28, 0.34), Color(0.92, 0.76, 0.62), Color(0.16, 0.11, 0.08), 2)
	artist20.position = Vector3(0.0, 0.0, 0.55)
	holder20.add_child(artist20)
	if artist20._arm_r != null:
		artist20._arm_r.rotation.x = -1.35
	if artist20._arm_l != null:
		artist20._arm_l.rotation.x = -0.55
	var ekit20: MeshKit = MeshKit.new()
	var timber20: Color = Color(0.45, 0.33, 0.22)
	ekit20.box(Vector3(0.05, 1.85, 0.05), Vector3(-0.30, 0.92, -0.55), timber20, Vector3(0.10, 0.0, 0.06))
	ekit20.box(Vector3(0.05, 1.85, 0.05), Vector3(0.30, 0.92, -0.55), timber20, Vector3(0.10, 0.0, -0.06))
	ekit20.box(Vector3(0.05, 1.70, 0.05), Vector3(0.0, 0.85, -0.15), timber20, Vector3(-0.42, 0.0, 0.0))
	ekit20.box(Vector3(0.78, 0.06, 0.10), Vector3(0.0, 0.82, -0.50), timber20)
	ekit20.box(Vector3(0.72, 0.92, 0.04), Vector3(0.0, 1.38, -0.52), Color(0.93, 0.91, 0.85), Vector3(-0.10, 0.0, 0.0))
	ekit20.box(Vector3(0.30, 0.22, 0.02), Vector3(-0.15, 1.55, -0.495), Color(0.45, 0.65, 0.85), Vector3(-0.10, 0.0, 0.0))
	ekit20.box(Vector3(0.26, 0.18, 0.02), Vector3(0.16, 1.28, -0.50), Color(0.90, 0.60, 0.20), Vector3(-0.10, 0.0, 0.0))
	ekit20.cylinder(0.17, 0.025, Vector3(-0.34, 0.98, 0.28), Color(0.62, 0.48, 0.30), 12, Vector3(0.3, 0.0, 0.2))
	ekit20.cylinder(0.15, 0.035, Vector3(0.0, 1.70, 0.55), Color(0.30, 0.16, 0.14), 10, Vector3(0.25, 0.0, 0.15))
	ekit20.commit(holder20, 0.8, 0.0, false, "Easel")


## Surf lifesaving flags marking the patrolled swimming
## area: two tall poles at the waterline flying the red
## over yellow flag, rippling in the sea breeze.
func _build_surf_flags() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along21: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var holder21: Node3D = Node3D.new()
	holder21.name = "SurfFlags"
	add_child(holder21)
	_surf_flags_root = holder21
	var fkit21: MeshKit = MeshKit.new()
	for fi21 in range(2):
		var fp21: Vector2 = _beach_land - _beach_dir * 2.0 + along21 * (-22.0 + float(fi21) * 44.0)
		var fgy21: float = WorldData.driving_surface_height(fp21)
		var pole21: Node3D = Node3D.new()
		pole21.name = "FlagPole"
		pole21.position = Vector3(fp21.x, fgy21, fp21.y)
		pole21.rotation.y = atan2(-_beach_dir.x, _beach_dir.y)
		holder21.add_child(pole21)
		var pkit21: MeshKit = MeshKit.new()
		pkit21.cylinder(0.045, 3.4, Vector3(0.0, 1.7, 0.0), Color(0.85, 0.86, 0.87), 8)
		pkit21.sphere(0.07, Vector3(0.0, 3.44, 0.0), Color(0.85, 0.20, 0.16), 8, 6)
		pkit21.box(Vector3(0.95, 0.32, 0.03), Vector3(0.52, 3.08, 0.0), Color(0.85, 0.20, 0.16), Vector3(0.0, 0.25, 0.06))
		pkit21.box(Vector3(0.95, 0.32, 0.03), Vector3(0.52, 2.76, 0.0), Color(0.95, 0.80, 0.15), Vector3(0.0, 0.25, 0.06))
		pkit21.commit(pole21, 0.6, 0.0, false, "FlagPoleKit")


## A stand-up paddleboarder working along the shore:
## board, standing figure mid-stroke, paddle dipping --
## drifts slowly down the beach and bobs on the swell.
func _build_sup_paddler() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along22: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp22: Vector2 = _beach_land + _beach_dir * 26.0 - along22 * 58.0
	var holder22: Node3D = Node3D.new()
	holder22.name = "SupPaddler"
	holder22.position = Vector3(wp22.x, 0.06, wp22.y)
	holder22.rotation.y = atan2(-along22.x, -along22.y)
	add_child(holder22)
	_sup_root = holder22
	_sup_base = holder22.position
	_sup_dir = Vector3(along22.x, 0.0, along22.y)
	var rider22: PedMesh = _make_figure(Color(0.90, 0.35, 0.30), Color(0.15, 0.20, 0.35), Color(0.62, 0.45, 0.32), Color(0.16, 0.11, 0.08), 0)
	rider22.position = Vector3(0.0, 0.10, 0.15)
	holder22.add_child(rider22)
	if rider22._arm_r != null:
		rider22._arm_r.rotation.x = -0.85
		rider22._arm_r.rotation.z = -0.35
	if rider22._arm_l != null:
		rider22._arm_l.rotation.x = -1.25
		rider22._arm_l.rotation.z = 0.25
	var skit22: MeshKit = MeshKit.new()
	skit22.box(Vector3(0.64, 0.09, 3.30), Vector3(0.0, 0.02, 0.0), Color(0.15, 0.60, 0.65))
	skit22.box(Vector3(0.40, 0.03, 2.60), Vector3(0.0, 0.075, 0.0), Color(0.92, 0.92, 0.90))
	skit22.cylinder(0.028, 1.55, Vector3(0.34, 0.95, 0.30), Color(0.20, 0.20, 0.22), 8, Vector3(0.35, 0.0, -0.40))
	skit22.box(Vector3(0.20, 0.42, 0.04), Vector3(0.58, 0.35, 0.52), Color(0.15, 0.60, 0.65), Vector3(0.35, 0.0, -0.40))
	skit22.commit(holder22, 0.7, 0.0, false, "SupKit")


func _update_sup(delta: float) -> void:
	if _sup_root == null or not is_instance_valid(_sup_root):
		return
	_sup_t += delta
	var drift22: Vector3 = _sup_dir * _sup_t * 0.55
	_sup_root.position = _sup_base + drift22 + Vector3(0.0, sin(_sup_t * 1.6) * 0.045, 0.0)


## Outdoor gym station in the beach park: a stepper and a
## chest-press on the grass, one early-morning regular
## mid-stride on the stepper.
func _build_park_gym() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along23: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp23: Vector2 = _beach_land - _beach_dir * 18.0 + along23 * 55.0
	var gy23: float = WorldData.driving_surface_height(wp23)
	var holder23: Node3D = Node3D.new()
	holder23.name = "ParkGym"
	holder23.position = Vector3(wp23.x, gy23, wp23.y)
	holder23.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder23)
	_gym_root = holder23
	var gkit23: MeshKit = MeshKit.new()
	var frame23: Color = Color(0.25, 0.45, 0.65)
	var pad23: Color = Color(0.16, 0.17, 0.19)
	# Stepper: base rail, two pedals, uprights and swinging arms.
	gkit23.box(Vector3(0.70, 0.10, 1.50), Vector3(-1.1, 0.08, 0.0), frame23)
	gkit23.box(Vector3(0.30, 0.06, 0.55), Vector3(-1.1, 0.32, 0.28), pad23, Vector3(0.18, 0.0, 0.0))
	gkit23.box(Vector3(0.30, 0.06, 0.55), Vector3(-1.1, 0.20, -0.34), pad23, Vector3(-0.14, 0.0, 0.0))
	gkit23.box(Vector3(0.08, 1.25, 0.08), Vector3(-1.42, 0.72, 0.55), frame23)
	gkit23.box(Vector3(0.08, 1.25, 0.08), Vector3(-0.78, 0.72, 0.55), frame23)
	gkit23.box(Vector3(0.72, 0.08, 0.08), Vector3(-1.1, 1.32, 0.55), frame23)
	gkit23.box(Vector3(0.06, 0.85, 0.06), Vector3(-1.28, 1.05, 0.48), frame23, Vector3(0.30, 0.0, 0.0))
	gkit23.box(Vector3(0.06, 0.85, 0.06), Vector3(-0.92, 1.05, 0.48), frame23, Vector3(-0.18, 0.0, 0.0))
	# Chest press: seat, backrest, frame and push handles.
	gkit23.box(Vector3(0.55, 0.09, 0.55), Vector3(1.05, 0.55, -0.25), pad23)
	gkit23.box(Vector3(0.55, 0.70, 0.09), Vector3(1.05, 0.95, 0.28), pad23, Vector3(-0.20, 0.0, 0.0))
	gkit23.box(Vector3(0.09, 1.05, 0.09), Vector3(0.80, 0.60, 0.30), frame23)
	gkit23.box(Vector3(0.09, 1.05, 0.09), Vector3(1.30, 0.60, 0.30), frame23)
	gkit23.box(Vector3(0.09, 0.09, 0.85), Vector3(0.80, 1.12, -0.08), frame23, Vector3(0.12, 0.0, 0.0))
	gkit23.box(Vector3(0.09, 0.09, 0.85), Vector3(1.30, 1.12, -0.08), frame23, Vector3(0.12, 0.0, 0.0))
	gkit23.box(Vector3(0.65, 0.08, 1.10), Vector3(1.05, 0.06, -0.05), frame23)
	gkit23.commit(holder23, 0.8, 0.0, false, "GymKit")
	var user23: PedMesh = _make_figure(Color(0.85, 0.30, 0.45), Color(0.15, 0.15, 0.18), Color(0.92, 0.76, 0.62), Color(0.20, 0.14, 0.10), 0)
	user23.position = Vector3(-1.1, 0.34, 0.10)
	user23.rotation.y = PI * 0.5
	holder23.add_child(user23)
	if user23._leg_l != null:
		user23._leg_l.rotation.x = -0.55
	if user23._leg_r != null:
		user23._leg_r.rotation.x = 0.35
	if user23._arm_l != null:
		user23._arm_l.rotation.x = -0.95
	if user23._arm_r != null:
		user23._arm_r.rotation.x = -0.45


## A concrete chess table in the beach park: chequered
## top mid-battle, pieces set out, a player seated on
## one side sizing up the board, opponent's stool empty.
func _build_chess_table() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along24: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp24: Vector2 = _beach_land - _beach_dir * 20.0 + along24 * 68.0
	var gy24: float = WorldData.driving_surface_height(wp24)
	var holder24: Node3D = Node3D.new()
	holder24.name = "ChessTable"
	holder24.position = Vector3(wp24.x, gy24, wp24.y)
	holder24.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder24)
	_chess_root = holder24
	var ckit24: MeshKit = MeshKit.new()
	var conc24: Color = Color(0.72, 0.72, 0.70)
	ckit24.box(Vector3(0.85, 0.72, 0.18), Vector3(0.0, 0.36, 0.0), conc24)
	ckit24.box(Vector3(1.15, 0.07, 0.95), Vector3(0.0, 0.76, 0.0), conc24)
	for sq24_x in range(4):
		for sq24_z in range(4):
			var sq_col24: Color = Color(0.88, 0.86, 0.80) if (sq24_x + sq24_z) % 2 == 0 else Color(0.25, 0.24, 0.23)
			ckit24.box(Vector3(0.235, 0.02, 0.20), Vector3(-0.40 + float(sq24_x) * 0.265, 0.805, -0.33 + float(sq24_z) * 0.22), sq_col24)
	var light24: Color = Color(0.92, 0.90, 0.84)
	var dark24: Color = Color(0.22, 0.20, 0.19)
	# White pieces remaining: king, queen, two pawns, a rook.
	ckit24.cylinder(0.045, 0.20, Vector3(-0.28, 0.92, 0.22), light24, 10)
	ckit24.sphere(0.045, Vector3(-0.28, 1.05, 0.22), light24, 8, 6)
	ckit24.cylinder(0.04, 0.15, Vector3(-0.10, 0.895, 0.10), light24, 10)
	ckit24.sphere(0.04, Vector3(-0.10, 0.99, 0.10), light24, 8, 6)
	ckit24.cylinder(0.035, 0.11, Vector3(0.08, 0.87, -0.05), light24, 8)
	ckit24.cylinder(0.035, 0.11, Vector3(0.24, 0.87, 0.14), light24, 8)
	ckit24.cylinder(0.045, 0.13, Vector3(0.38, 0.88, -0.24), light24, 10)
	# Black pieces remaining: king, bishop, knight, two pawns, a rook.
	ckit24.cylinder(0.045, 0.20, Vector3(0.20, 0.92, -0.26), dark24, 10)
	ckit24.sphere(0.045, Vector3(0.20, 1.05, -0.26), dark24, 8, 6)
	ckit24.cylinder(0.04, 0.16, Vector3(-0.02, 0.90, -0.18), dark24, 10)
	ckit24.box(Vector3(0.07, 0.13, 0.09), Vector3(-0.20, 0.90, -0.08), dark24, Vector3(0.0, 0.4, 0.0))
	ckit24.cylinder(0.035, 0.11, Vector3(-0.34, 0.87, -0.20), dark24, 8)
	ckit24.cylinder(0.035, 0.11, Vector3(0.32, 0.87, 0.02), dark24, 8)
	ckit24.cylinder(0.045, 0.13, Vector3(-0.42, 0.88, 0.08), dark24, 10)
	# Stools either side.
	ckit24.cylinder(0.21, 0.06, Vector3(0.0, 0.48, 0.78), conc24, 12)
	ckit24.cylinder(0.16, 0.45, Vector3(0.0, 0.24, 0.78), conc24, 10)
	ckit24.cylinder(0.21, 0.06, Vector3(0.0, 0.48, -0.78), conc24, 12)
	ckit24.cylinder(0.16, 0.45, Vector3(0.0, 0.24, -0.78), conc24, 10)
	ckit24.commit(holder24, 0.8, 0.0, false, "ChessKit")
	var player24: PedMesh = _make_figure(Color(0.45, 0.40, 0.35), Color(0.30, 0.30, 0.32), Color(0.92, 0.76, 0.62), Color(0.55, 0.55, 0.55), 1)
	player24.position = Vector3(0.0, -0.32, 0.82)
	player24.rotation.y = PI
	holder24.add_child(player24)
	if player24._leg_l != null:
		player24._leg_l.rotation = Vector3(-1.35, 0.0, 0.30)
	if player24._leg_r != null:
		player24._leg_r.rotation = Vector3(-1.35, 0.0, -0.30)
	if player24._arm_r != null:
		player24._arm_r.rotation.x = -0.85
	if player24._arm_l != null:
		player24._arm_l.rotation.x = -0.35


## A kid chasing a butterfly across the beach park:
## net raised behind, body pitched into the sprint,
## the orange-winged quarry just ahead of the rim.
func _build_butterfly_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along25: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp25: Vector2 = _beach_land - _beach_dir * 15.0 - along25 * 62.0
	var gy25: float = WorldData.driving_surface_height(wp25)
	var holder25: Node3D = Node3D.new()
	holder25.name = "ButterflyKid"
	holder25.position = Vector3(wp25.x, gy25, wp25.y)
	holder25.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) - PI * 0.5
	add_child(holder25)
	_bfly_root = holder25
	var kid25: PedMesh = _make_figure(Color(0.95, 0.55, 0.20), Color(0.25, 0.45, 0.70), Color(0.92, 0.76, 0.62), Color(0.30, 0.20, 0.10), 3)
	kid25.scale = Vector3.ONE * 0.72
	kid25.position = Vector3(0.0, 0.10, 0.0)
	kid25.rotation.x = 0.38
	holder25.add_child(kid25)
	if kid25._leg_l != null:
		kid25._leg_l.rotation.x = -0.95
	if kid25._leg_r != null:
		kid25._leg_r.rotation.x = 0.70
	if kid25._arm_r != null:
		kid25._arm_r.rotation.x = -2.55
	if kid25._arm_l != null:
		kid25._arm_l.rotation.x = 0.55
	var nkit25: MeshKit = MeshKit.new()
	nkit25.cylinder(0.022, 0.85, Vector3(0.22, 1.02, -0.34), Color(0.55, 0.40, 0.25), 8, Vector3(0.85, 0.0, -0.25))
	nkit25.cylinder(0.20, 0.34, Vector3(0.24, 1.36, -0.62), Color(0.90, 0.90, 0.88), 12, Vector3(0.85, 0.0, -0.25), 0.13)
	nkit25.box(Vector3(0.16, 0.02, 0.12), Vector3(0.42, 1.02, 0.85), Color(0.95, 0.55, 0.15), Vector3(0.0, 0.3, 0.5))
	nkit25.box(Vector3(0.16, 0.02, 0.12), Vector3(0.58, 1.02, 0.85), Color(0.95, 0.55, 0.15), Vector3(0.0, 0.3, -0.5))
	nkit25.commit(holder25, 0.8, 0.0, false, "ButterflyKit")


## A unicyclist cruising the beach park path: wheel,
## fork and seat, rider pedalling one foot up one down
## with arms spread wide for balance.
func _build_unicyclist() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along26: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp26: Vector2 = _beach_land - _beach_dir * 13.5 - along26 * 28.0
	var gy26: float = WorldData.driving_surface_height(wp26)
	var holder26: Node3D = Node3D.new()
	holder26.name = "Unicyclist"
	holder26.position = Vector3(wp26.x, gy26, wp26.y)
	holder26.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder26)
	_uni_root = holder26
	var rider26: PedMesh = _make_figure(Color(0.55, 0.25, 0.65), Color(0.20, 0.20, 0.24), Color(0.48, 0.34, 0.24), Color(0.10, 0.08, 0.07), 2)
	rider26.position = Vector3(0.0, 0.62, 0.0)
	holder26.add_child(rider26)
	if rider26._leg_l != null:
		rider26._leg_l.rotation.x = -0.85
	if rider26._leg_r != null:
		rider26._leg_r.rotation.x = -0.15
	if rider26._arm_l != null:
		rider26._arm_l.rotation.z = 1.15
	if rider26._arm_r != null:
		rider26._arm_r.rotation.z = -1.05
		rider26._arm_r.rotation.x = -0.25
	var ukit26: MeshKit = MeshKit.new()
	ukit26.cylinder(0.30, 0.055, Vector3(0.0, 0.30, 0.0), Color(0.12, 0.12, 0.13), 16, Vector3(0.0, 0.0, PI * 0.5))
	ukit26.cylinder(0.07, 0.075, Vector3(0.0, 0.30, 0.0), Color(0.70, 0.71, 0.73), 10, Vector3(0.0, 0.0, PI * 0.5))
	ukit26.box(Vector3(0.05, 0.55, 0.07), Vector3(-0.09, 0.58, 0.0), Color(0.45, 0.46, 0.48))
	ukit26.box(Vector3(0.05, 0.55, 0.07), Vector3(0.09, 0.58, 0.0), Color(0.45, 0.46, 0.48))
	ukit26.box(Vector3(0.24, 0.07, 0.34), Vector3(0.0, 0.92, 0.02), Color(0.16, 0.16, 0.18))
	ukit26.cylinder(0.03, 0.34, Vector3(0.0, 0.30, 0.0), Color(0.55, 0.56, 0.58), 8, Vector3(0.0, 0.0, PI * 0.5))
	ukit26.box(Vector3(0.20, 0.04, 0.09), Vector3(-0.16, 0.44, 0.10), Color(0.20, 0.20, 0.22), Vector3(0.0, 0.0, -0.5))
	ukit26.box(Vector3(0.20, 0.04, 0.09), Vector3(0.16, 0.16, -0.10), Color(0.20, 0.20, 0.22), Vector3(0.0, 0.0, -0.5))
	ukit26.commit(holder26, 0.8, 0.0, false, "UnicycleKit")


## A bubble artist in the beach park: wand loop raised,
## soap bucket at the feet, three giant bubbles frozen
## drifting off across the grass.
func _build_bubble_artist() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along27: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp27: Vector2 = _beach_land - _beach_dir * 16.5 + along27 * 12.0
	var gy27: float = WorldData.driving_surface_height(wp27)
	var holder27: Node3D = Node3D.new()
	holder27.name = "BubbleArtist"
	holder27.position = Vector3(wp27.x, gy27, wp27.y)
	holder27.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.25
	add_child(holder27)
	_bubble_root = holder27
	var artist27: PedMesh = _make_figure(Color(0.85, 0.75, 0.25), Color(0.35, 0.30, 0.55), Color(0.92, 0.76, 0.62), Color(0.45, 0.25, 0.12), 1)
	artist27.position = Vector3(0.0, 0.0, 0.0)
	holder27.add_child(artist27)
	if artist27._arm_r != null:
		artist27._arm_r.rotation.x = -1.85
		artist27._arm_r.rotation.z = -0.30
	if artist27._arm_l != null:
		artist27._arm_l.rotation.x = -0.45
	var bub27: MeshKit = MeshKit.new()
	bub27.cylinder(0.018, 0.55, Vector3(0.30, 1.78, 0.42), Color(0.55, 0.40, 0.25), 8, Vector3(0.5, 0.0, -0.3))
	bub27.cylinder(0.16, 0.03, Vector3(0.40, 2.02, 0.55), Color(0.85, 0.88, 0.95), 14, Vector3(0.5, 0.0, -0.3))
	bub27.cylinder(0.19, 0.26, Vector3(-0.45, 0.13, 0.35), Color(0.30, 0.55, 0.80), 12)
	bub27.sphere(0.34, Vector3(1.15, 1.90, 1.15), Color(0.82, 0.88, 0.97), 12, 9)
	bub27.sphere(0.24, Vector3(1.85, 1.62, 1.75), Color(0.82, 0.88, 0.97), 12, 9)
	bub27.sphere(0.17, Vector3(2.35, 1.85, 2.30), Color(0.85, 0.90, 0.98), 10, 8)
	bub27.commit(holder27, 0.8, 0.0, false, "BubbleKit")


## A parkour traceur vaulting a park bench: body swung
## horizontal over the slats, one hand planted, legs
## tucked as the leap carries him clear onto the grass.
func _build_parkour_vaulter() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along28: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp28: Vector2 = _beach_land - _beach_dir * 19.0 - along28 * 38.0
	var gy28: float = WorldData.driving_surface_height(wp28)
	var holder28: Node3D = Node3D.new()
	holder28.name = "ParkourVaulter"
	holder28.position = Vector3(wp28.x, gy28, wp28.y)
	holder28.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder28)
	_vault_root = holder28
	var vkit28: MeshKit = MeshKit.new()
	var slat28: Color = Color(0.55, 0.40, 0.28)
	for sl28 in range(3):
		vkit28.box(Vector3(1.90, 0.05, 0.13), Vector3(0.0, 0.46, -0.16 + float(sl28) * 0.16), slat28)
	for bk28 in range(2):
		vkit28.box(Vector3(1.90, 0.05, 0.12), Vector3(0.0, 0.72 + float(bk28) * 0.18, 0.30), slat28, Vector3(-0.18, 0.0, 0.0))
	for lg28: float in [-0.80, 0.80]:
		vkit28.box(Vector3(0.08, 0.46, 0.42), Vector3(lg28, 0.23, 0.0), Color(0.20, 0.20, 0.22))
	vkit28.commit(holder28, 0.8, 0.0, false, "VaultBench")
	var runner28: PedMesh = _make_figure(Color(0.75, 0.25, 0.20), Color(0.16, 0.16, 0.20), Color(0.62, 0.45, 0.32), Color(0.10, 0.08, 0.07), 0)
	runner28.position = Vector3(-0.05, 0.62, -0.55)
	runner28.rotation.x = 0.95
	holder28.add_child(runner28)
	if runner28._leg_l != null:
		runner28._leg_l.rotation.x = -1.15
	if runner28._leg_r != null:
		runner28._leg_r.rotation.x = -0.55
	if runner28._arm_r != null:
		runner28._arm_r.rotation.x = -0.55
	if runner28._arm_l != null:
		runner28._arm_l.rotation.x = 0.65
		runner28._arm_l.rotation.z = 0.35


## A toddler wobbling along the park path on a balance
## bike: no pedals, feet skimming the ground, helmet
## on and both hands gripping the bars.
func _build_balance_bike_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along29: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp29: Vector2 = _beach_land - _beach_dir * 11.0 + along29 * 44.0
	var gy29: float = WorldData.driving_surface_height(wp29)
	var holder29: Node3D = Node3D.new()
	holder29.name = "BalanceBikeKid"
	holder29.position = Vector3(wp29.x, gy29, wp29.y)
	holder29.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder29)
	_balance_root = holder29
	var kid29: PedMesh = _make_figure(Color(0.30, 0.65, 0.85), Color(0.85, 0.45, 0.25), Color(0.92, 0.76, 0.62), Color(0.30, 0.20, 0.10), 2)
	kid29.scale = Vector3.ONE * 0.62
	kid29.position = Vector3(0.0, 0.30, -0.02)
	holder29.add_child(kid29)
	if kid29._arm_l != null:
		kid29._arm_l.rotation.x = -0.85
	if kid29._arm_r != null:
		kid29._arm_r.rotation.x = -0.85
	if kid29._leg_l != null:
		kid29._leg_l.rotation.x = -0.55
	if kid29._leg_r != null:
		kid29._leg_r.rotation.x = -0.30
	var bkit29: MeshKit = MeshKit.new()
	var frame29: Color = Color(0.85, 0.30, 0.25)
	bkit29.cylinder(0.13, 0.035, Vector3(0.0, 0.13, 0.34), Color(0.14, 0.14, 0.16), 12, Vector3(0.0, 0.0, PI * 0.5))
	bkit29.cylinder(0.13, 0.035, Vector3(0.0, 0.13, -0.36), Color(0.14, 0.14, 0.16), 12, Vector3(0.0, 0.0, PI * 0.5))
	bkit29.box(Vector3(0.05, 0.05, 0.62), Vector3(0.0, 0.30, -0.02), frame29, Vector3(-0.10, 0.0, 0.0))
	bkit29.box(Vector3(0.05, 0.30, 0.05), Vector3(0.0, 0.24, 0.34), frame29, Vector3(0.20, 0.0, 0.0))
	bkit29.box(Vector3(0.30, 0.04, 0.05), Vector3(0.0, 0.48, 0.38), Color(0.20, 0.20, 0.22), Vector3(0.0, 0.0, 0.0))
	bkit29.box(Vector3(0.14, 0.05, 0.24), Vector3(0.0, 0.42, -0.20), Color(0.20, 0.20, 0.22))
	bkit29.sphere(0.105, Vector3(0.0, 0.72, 0.02), Color(0.95, 0.80, 0.20), 10, 7)
	bkit29.commit(holder29, 0.8, 0.0, false, "BalanceBikeKit")


## A gardener watering the beach park beds: hat on,
## hose nozzle sweeping a frozen arc of spray over the
## shrubs, wheelie bin of cuttings at her feet.
func _build_gardener() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along30: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp30: Vector2 = _beach_land - _beach_dir * 21.5 - along30 * 55.0
	var gy30: float = WorldData.driving_surface_height(wp30)
	var holder30: Node3D = Node3D.new()
	holder30.name = "Gardener"
	holder30.position = Vector3(wp30.x, gy30, wp30.y)
	holder30.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder30)
	_hose_root = holder30
	var gardener30: PedMesh = _make_figure(Color(0.45, 0.55, 0.30), Color(0.85, 0.80, 0.65), Color(0.92, 0.76, 0.62), Color(0.55, 0.45, 0.30), 1)
	gardener30.position = Vector3(0.0, 0.0, 0.3)
	gardener30.rotation.y = PI * 0.15
	holder30.add_child(gardener30)
	if gardener30._arm_r != null:
		gardener30._arm_r.rotation.x = -0.95
		gardener30._arm_r.rotation.z = -0.30
	if gardener30._arm_l != null:
		gardener30._arm_l.rotation.x = -0.55
	var hkit30: MeshKit = MeshKit.new()
	var shrub30: Color = Color(0.28, 0.48, 0.24)
	hkit30.box(Vector3(2.6, 0.22, 0.85), Vector3(0.0, 0.11, -1.15), Color(0.42, 0.32, 0.22))
	for sh30 in range(4):
		hkit30.sphere(0.34, Vector3(-1.0 + float(sh30) * 0.65, 0.42, -1.15), shrub30, 8, 6)
	for fl30 in range(6):
		hkit30.sphere(0.06, Vector3(-1.05 + float(fl30) * 0.42, 0.62, -1.30 + (float(fl30) * 0.37 - floorf(float(fl30) * 0.37 / 0.4) * 0.4)), Color(0.90, 0.45, 0.60), 6, 5)
	for dr30 in range(9):
		var ft30: float = float(dr30) / 8.0
		hkit30.sphere(0.035 + ft30 * 0.03, Vector3(0.35 + ft30 * 0.75, 1.05 - ft30 * ft30 * 0.95, 0.15 - ft30 * 0.95), Color(0.75, 0.88, 0.98), 6, 5)
	hkit30.cylinder(0.025, 0.30, Vector3(0.32, 1.02, 0.18), Color(0.15, 0.15, 0.17), 8, Vector3(0.9, 0.0, -0.5))
	hkit30.box(Vector3(0.48, 0.85, 0.55), Vector3(-0.95, 0.43, 0.55), Color(0.25, 0.45, 0.25))
	hkit30.box(Vector3(0.52, 0.08, 0.59), Vector3(-0.95, 0.90, 0.55), Color(0.20, 0.38, 0.20))
	hkit30.sphere(0.20, Vector3(-0.95, 1.02, 0.55), Color(0.35, 0.55, 0.30), 8, 6)
	hkit30.commit(holder30, 0.8, 0.0, false, "GardenerKit")


## A reader settled on the grass in the beach park:
## legs crossed under a broadsheet newspaper held up
## at reading distance, takeaway coffee at his elbow.
func _build_park_reader() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along31: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp31: Vector2 = _beach_land - _beach_dir * 17.0 + along31 * 24.0
	var gy31: float = WorldData.driving_surface_height(wp31)
	var holder31: Node3D = Node3D.new()
	holder31.name = "ParkReader"
	holder31.position = Vector3(wp31.x, gy31, wp31.y)
	holder31.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder31)
	_reader_root = holder31
	var reader31: PedMesh = _make_figure(Color(0.60, 0.55, 0.45), Color(0.40, 0.38, 0.35), Color(0.92, 0.76, 0.62), Color(0.62, 0.62, 0.62), 1)
	reader31.position = Vector3(0.0, -0.58, 0.0)
	reader31.rotation.x = 0.10
	holder31.add_child(reader31)
	if reader31._leg_l != null:
		reader31._leg_l.rotation = Vector3(-1.45, 0.0, 0.85)
	if reader31._leg_r != null:
		reader31._leg_r.rotation = Vector3(-1.45, 0.0, -0.85)
	if reader31._arm_l != null:
		reader31._arm_l.rotation.x = -1.05
		reader31._arm_l.rotation.z = 0.30
	if reader31._arm_r != null:
		reader31._arm_r.rotation.x = -1.05
		reader31._arm_r.rotation.z = -0.30
	var rkit31: MeshKit = MeshKit.new()
	rkit31.box(Vector3(0.34, 0.44, 0.015), Vector3(-0.17, 0.98, 0.38), Color(0.93, 0.92, 0.88), Vector3(-0.25, 0.0, 0.06))
	rkit31.box(Vector3(0.34, 0.44, 0.015), Vector3(0.17, 0.98, 0.38), Color(0.90, 0.89, 0.85), Vector3(-0.25, 0.0, -0.06))
	rkit31.box(Vector3(0.26, 0.05, 0.015), Vector3(0.0, 1.16, 0.415), Color(0.25, 0.25, 0.28), Vector3(-0.25, 0.0, 0.0))
	rkit31.cylinder(0.045, 0.12, Vector3(0.42, 0.07, 0.25), Color(0.85, 0.80, 0.70), 10)
	rkit31.cylinder(0.048, 0.02, Vector3(0.42, 0.135, 0.25), Color(0.55, 0.35, 0.20), 10)
	rkit31.commit(holder31, 0.8, 0.0, false, "ReaderKit")


## A chalk artist crouched on the beach path: coloured
## rings and a spiral blooming across the pavement,
## chalk stub in hand, bucket of colours at her knee.
func _build_chalk_artist() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along32: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp32: Vector2 = _beach_land - _beach_dir * 10.5 - along32 * 72.0
	var gy32: float = WorldData.driving_surface_height(wp32)
	var holder32: Node3D = Node3D.new()
	holder32.name = "ChalkArtist"
	holder32.position = Vector3(wp32.x, gy32, wp32.y)
	holder32.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder32)
	_chalk_root = holder32
	var artist32: PedMesh = _make_figure(Color(0.65, 0.30, 0.55), Color(0.25, 0.25, 0.30), Color(0.92, 0.76, 0.62), Color(0.12, 0.10, 0.09), 2)
	artist32.position = Vector3(-0.85, -0.42, 0.55)
	artist32.rotation.x = 0.42
	holder32.add_child(artist32)
	if artist32._leg_l != null:
		artist32._leg_l.rotation.x = -1.55
	if artist32._leg_r != null:
		artist32._leg_r.rotation.x = -1.30
		artist32._leg_r.rotation.z = -0.25
	if artist32._arm_r != null:
		artist32._arm_r.rotation.x = -1.15
	if artist32._arm_l != null:
		artist32._arm_l.rotation.x = -0.70
		artist32._arm_l.rotation.z = 0.45
	var ckit32: MeshKit = MeshKit.new()
	var chalk_cols32: Array[Color] = [Color(0.95, 0.45, 0.35), Color(0.40, 0.65, 0.95), Color(0.55, 0.85, 0.45), Color(0.98, 0.85, 0.35), Color(0.85, 0.55, 0.90)]
	for ring32 in range(3):
		var rad32: float = 0.55 + float(ring32) * 0.38
		var cc32: Color = chalk_cols32[ring32 % chalk_cols32.size()]
		for seg32 in range(14):
			var aa32: float = TAU * float(seg32) / 14.0
			var ab32: float = TAU * float(seg32 + 1) / 14.0
			ckit32.box(Vector3(0.20, 0.018, 0.06), Vector3(cos((aa32 + ab32) * 0.5) * rad32, 0.02, sin((aa32 + ab32) * 0.5) * rad32), cc32, Vector3(0.0, -(aa32 + ab32) * 0.5, 0.0))
	ckit32.box(Vector3(0.30, 0.22, 0.30), Vector3(-1.25, 0.11, 0.95), Color(0.90, 0.75, 0.25))
	for ch32 in range(4):
		ckit32.cylinder(0.025, 0.09, Vector3(-1.32 + float(ch32) * 0.09, 0.25, 0.95), chalk_cols32[ch32], 6)
	ckit32.commit(holder32, 0.8, 0.0, false, "ChalkKit")


## A hula hooper working the beach park grass: arms
## spread for balance, broad hips set, the striped
## hoop frozen mid-swirl around her waist.
func _build_hula_hooper() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along33: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp33: Vector2 = _beach_land - _beach_dir * 14.5 + along33 * 82.0
	var gy33: float = WorldData.driving_surface_height(wp33)
	var holder33: Node3D = Node3D.new()
	holder33.name = "HulaHooper"
	holder33.position = Vector3(wp33.x, gy33, wp33.y)
	holder33.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder33)
	_hula_root = holder33
	var hooper33: PedMesh = _make_figure(Color(0.90, 0.45, 0.70), Color(0.25, 0.20, 0.35), Color(0.92, 0.76, 0.62), Color(0.20, 0.14, 0.10), 2)
	hooper33.position = Vector3(0.0, 0.0, 0.0)
	hooper33.rotation.y = 0.3
	holder33.add_child(hooper33)
	if hooper33._arm_l != null:
		hooper33._arm_l.rotation.z = 1.25
		hooper33._arm_l.rotation.x = -0.30
	if hooper33._arm_r != null:
		hooper33._arm_r.rotation.z = -1.10
		hooper33._arm_r.rotation.x = -0.20
	if hooper33._leg_l != null:
		hooper33._leg_l.rotation.z = 0.12
	if hooper33._leg_r != null:
		hooper33._leg_r.rotation.z = -0.12
		hooper33._leg_r.rotation.x = -0.15
	var hkit33: MeshKit = MeshKit.new()
	for seg33 in range(16):
		var aa33: float = TAU * float(seg33) / 16.0
		var hoop_p33: Vector3 = Vector3(cos(aa33) * 0.52, 0.98 + sin(aa33) * 0.10, sin(aa33) * 0.52)
		var hoop_c33: Color = Color(0.95, 0.60, 0.20) if seg33 % 2 == 0 else Color(0.30, 0.65, 0.85)
		hkit33.box(Vector3(0.22, 0.045, 0.045), hoop_p33, hoop_c33, Vector3(0.20, -aa33, 0.0))
	hkit33.commit(holder33, 0.8, 0.0, false, "HulaKit")


## A backyard badminton rally in the beach park: low
## net strung between poles, one player lunging for
## the shot, the other poised, shuttlecock frozen
## mid-flight over the tape.
func _build_badminton_pair() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along34: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp34: Vector2 = _beach_land - _beach_dir * 20.5 + along34 * 95.0
	var gy34: float = WorldData.driving_surface_height(wp34)
	var holder34: Node3D = Node3D.new()
	holder34.name = "BadmintonPair"
	holder34.position = Vector3(wp34.x, gy34, wp34.y)
	holder34.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder34)
	_badm_root = holder34
	var near34: PedMesh = _make_figure(Color(0.20, 0.55, 0.75), Color(0.90, 0.90, 0.88), Color(0.92, 0.76, 0.62), Color(0.16, 0.11, 0.08), 0)
	near34.position = Vector3(0.0, 0.0, 4.6)
	near34.rotation.y = PI
	near34.rotation.x = 0.18
	holder34.add_child(near34)
	if near34._arm_r != null:
		near34._arm_r.rotation.x = -1.65
	if near34._leg_l != null:
		near34._leg_l.rotation.x = -0.70
	if near34._leg_r != null:
		near34._leg_r.rotation.x = 0.45
	var far34: PedMesh = _make_figure(Color(0.85, 0.35, 0.25), Color(0.20, 0.20, 0.28), Color(0.48, 0.34, 0.24), Color(0.10, 0.08, 0.07), 1)
	far34.position = Vector3(0.3, 0.0, -4.6)
	far34.rotation.y = 0.15
	holder34.add_child(far34)
	if far34._arm_r != null:
		far34._arm_r.rotation.x = -0.55
	if far34._arm_l != null:
		far34._arm_l.rotation.x = -0.35
		far34._arm_l.rotation.z = 0.30
	var bkit34: MeshKit = MeshKit.new()
	bkit34.cylinder(0.035, 1.55, Vector3(-3.1, 0.78, 0.0), Color(0.70, 0.71, 0.73), 8)
	bkit34.cylinder(0.035, 1.55, Vector3(3.1, 0.78, 0.0), Color(0.70, 0.71, 0.73), 8)
	for row34 in range(5):
		bkit34.box(Vector3(6.2, 0.012, 0.03), Vector3(0.0, 1.12 + float(row34) * 0.09, 0.0), Color(0.30, 0.30, 0.32))
	bkit34.box(Vector3(6.2, 0.05, 0.04), Vector3(0.0, 1.53, 0.0), Color(0.92, 0.92, 0.90))
	for col34 in range(9):
		bkit34.box(Vector3(0.03, 0.42, 0.012), Vector3(-2.8 + float(col34) * 0.7, 1.32, 0.0), Color(0.35, 0.35, 0.37))
	bkit34.box(Vector3(0.03, 0.55, 0.03), Vector3(0.28, 1.78, 3.65), Color(0.45, 0.30, 0.18), Vector3(0.5, 0.0, -0.3))
	bkit34.cylinder(0.11, 0.02, Vector3(0.20, 2.02, 3.48), Color(0.80, 0.80, 0.82), 10, Vector3(0.5, 0.0, -0.3))
	bkit34.box(Vector3(0.03, 0.48, 0.03), Vector3(0.52, 1.32, -4.35), Color(0.45, 0.30, 0.18), Vector3(-0.4, 0.0, 0.2))
	bkit34.cylinder(0.11, 0.02, Vector3(0.58, 1.52, -4.55), Color(0.80, 0.80, 0.82), 10, Vector3(-0.4, 0.0, 0.2))
	bkit34.sphere(0.045, Vector3(0.55, 1.72, 0.9), Color(0.95, 0.95, 0.93), 7, 5)
	bkit34.cylinder(0.05, 0.09, Vector3(0.55, 1.63, 0.9), Color(0.85, 0.45, 0.30), 8, Vector3(0.9, 0.0, 0.4))
	bkit34.commit(holder34, 0.8, 0.0, false, "BadmintonKit")


## A kid bouncing on a pogo stick in the beach park:
## both hands on the bars, feet planted on the pegs,
## spring compressed at the bottom of the bounce.
func _build_pogo_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along35: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp35: Vector2 = _beach_land - _beach_dir * 12.5 - along35 * 80.0
	var gy35: float = WorldData.driving_surface_height(wp35)
	var holder35: Node3D = Node3D.new()
	holder35.name = "PogoKid"
	holder35.position = Vector3(wp35.x, gy35, wp35.y)
	holder35.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder35)
	_pogo_root = holder35
	var kid35: PedMesh = _make_figure(Color(0.30, 0.75, 0.45), Color(0.90, 0.70, 0.25), Color(0.92, 0.76, 0.62), Color(0.25, 0.16, 0.10), 3)
	kid35.scale = Vector3.ONE * 0.72
	kid35.position = Vector3(0.0, 0.30, 0.06)
	kid35.rotation.x = 0.16
	holder35.add_child(kid35)
	if kid35._arm_l != null:
		kid35._arm_l.rotation.x = -0.80
		kid35._arm_l.rotation.z = 0.35
	if kid35._arm_r != null:
		kid35._arm_r.rotation.x = -0.80
		kid35._arm_r.rotation.z = -0.35
	if kid35._leg_l != null:
		kid35._leg_l.rotation.x = -0.85
	if kid35._leg_r != null:
		kid35._leg_r.rotation.x = -0.85
	var pkit35: MeshKit = MeshKit.new()
	pkit35.cylinder(0.035, 1.05, Vector3(0.0, 0.62, 0.0), Color(0.85, 0.30, 0.25), 8)
	pkit35.box(Vector3(0.52, 0.045, 0.05), Vector3(0.0, 1.12, 0.0), Color(0.16, 0.16, 0.18))
	pkit35.box(Vector3(0.26, 0.04, 0.10), Vector3(-0.16, 0.34, 0.0), Color(0.16, 0.16, 0.18))
	pkit35.box(Vector3(0.26, 0.04, 0.10), Vector3(0.16, 0.34, 0.0), Color(0.16, 0.16, 0.18))
	pkit35.cylinder(0.055, 0.22, Vector3(0.0, 0.16, 0.0), Color(0.30, 0.30, 0.33), 8)
	pkit35.commit(holder35, 0.8, 0.0, false, "PogoKit")


## A kid cartwheeling across the beach park grass:
## body swung sideways through the turn, one hand
## planted, legs split wide in the air.
func _build_cartwheel_kid() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along36: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp36: Vector2 = _beach_land - _beach_dir * 16.0 + along36 * 105.0
	var gy36: float = WorldData.driving_surface_height(wp36)
	var holder36: Node3D = Node3D.new()
	holder36.name = "CartwheelKid"
	holder36.position = Vector3(wp36.x, gy36, wp36.y)
	holder36.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder36)
	_cart_root = holder36
	var kid36: PedMesh = _make_figure(Color(0.95, 0.75, 0.25), Color(0.85, 0.35, 0.55), Color(0.92, 0.76, 0.62), Color(0.35, 0.22, 0.12), 2)
	kid36.scale = Vector3.ONE * 0.75
	kid36.position = Vector3(0.0, 0.78, 0.0)
	kid36.rotation.z = 1.85
	holder36.add_child(kid36)
	if kid36._arm_r != null:
		kid36._arm_r.rotation.x = -0.15
	if kid36._arm_l != null:
		kid36._arm_l.rotation.x = -2.75
	if kid36._leg_l != null:
		kid36._leg_l.rotation.z = 0.45
	if kid36._leg_r != null:
		kid36._leg_r.rotation.z = -0.35
		kid36._leg_r.rotation.x = -0.20


## A wedding photo shoot on the sand: bride in a full
## white skirt clutching a bouquet, groom beside her,
## photographer crouched ahead framing the shot.
func _build_beach_wedding() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along37: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp37: Vector2 = _beach_land - _beach_dir * 16.0 - along37 * 96.0
	var gy37: float = WorldData.driving_surface_height(wp37)
	var holder37: Node3D = Node3D.new()
	holder37.name = "BeachWedding"
	holder37.position = Vector3(wp37.x, gy37, wp37.y)
	holder37.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder37)
	_bride_root = holder37
	var bride37: PedMesh = _make_figure(Color(0.96, 0.95, 0.92), Color(0.96, 0.95, 0.92), Color(0.92, 0.76, 0.62), Color(0.35, 0.22, 0.12), 2)
	bride37.position = Vector3(-0.35, 0.0, 0.0)
	bride37.rotation.y = PI * 0.5
	holder37.add_child(bride37)
	if bride37._arm_l != null:
		bride37._arm_l.rotation.x = -0.75
		bride37._arm_l.rotation.z = 0.20
	if bride37._arm_r != null:
		bride37._arm_r.rotation.x = -0.30
	var groom37: PedMesh = _make_figure(Color(0.16, 0.17, 0.22), Color(0.16, 0.17, 0.22), Color(0.62, 0.45, 0.32), Color(0.10, 0.08, 0.07), 0)
	groom37.position = Vector3(0.35, 0.0, 0.0)
	groom37.rotation.y = PI * 0.5
	holder37.add_child(groom37)
	if groom37._arm_l != null:
		groom37._arm_l.rotation.x = -0.35
		groom37._arm_l.rotation.z = 0.25
	if groom37._arm_r != null:
		groom37._arm_r.rotation.x = -0.15
	var tog37: PedMesh = _make_figure(Color(0.30, 0.30, 0.35), Color(0.25, 0.25, 0.28), Color(0.92, 0.76, 0.62), Color(0.20, 0.14, 0.10), 1)
	tog37.position = Vector3(0.0, -0.45, -2.6)
	tog37.rotation.y = -PI * 0.5
	tog37.rotation.x = 0.30
	holder37.add_child(tog37)
	if tog37._leg_l != null:
		tog37._leg_l.rotation.x = -1.45
	if tog37._leg_r != null:
		tog37._leg_r.rotation.x = -1.45
	if tog37._arm_l != null:
		tog37._arm_l.rotation.x = -1.25
	if tog37._arm_r != null:
		tog37._arm_r.rotation.x = -1.25
	var wkit37: MeshKit = MeshKit.new()
	wkit37.cylinder(0.16, 0.75, Vector3(-0.35, 0.38, 0.0), Color(0.96, 0.95, 0.92), 12, Vector3.ZERO, 0.30)
	wkit37.sphere(0.11, Vector3(-0.35, 1.02, 0.18), Color(0.90, 0.45, 0.55), 8, 6)
	wkit37.sphere(0.08, Vector3(-0.42, 1.08, 0.22), Color(0.95, 0.85, 0.60), 8, 6)
	wkit37.sphere(0.08, Vector3(-0.28, 1.08, 0.20), Color(0.95, 0.95, 0.92), 8, 6)
	wkit37.box(Vector3(0.10, 0.05, 0.22), Vector3(0.35, 1.32, 0.05), Color(0.85, 0.30, 0.35))
	wkit37.box(Vector3(0.16, 0.12, 0.18), Vector3(0.0, 1.18, -2.30), Color(0.12, 0.12, 0.14))
	wkit37.cylinder(0.045, 0.10, Vector3(0.0, 1.18, -2.18), Color(0.20, 0.20, 0.24), 8, Vector3(PI * 0.5, 0.0, 0.0))
	wkit37.commit(holder37, 0.8, 0.0, false, "WeddingKit")


## A koala dozing in a gum tree in the beach park:
## grey ball of fluff hugging the trunk, big ears out,
## nose to the bark above the picnic grass.
func _build_koala_tree() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along38: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp38: Vector2 = _beach_land - _beach_dir * 22.0 + along38 * 118.0
	var gy38: float = WorldData.driving_surface_height(wp38)
	var holder38: Node3D = Node3D.new()
	holder38.name = "KoalaTree"
	holder38.position = Vector3(wp38.x, gy38, wp38.y)
	holder38.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder38)
	_koala_root = holder38
	var kkit38: MeshKit = MeshKit.new()
	kkit38.cylinder(0.22, 3.6, Vector3(0.0, 1.8, 0.0), Color(0.62, 0.55, 0.45), 10, Vector3(0.0, 0.0, 0.06))
	kkit38.cylinder(0.09, 1.6, Vector3(0.55, 3.4, 0.1), Color(0.62, 0.55, 0.45), 8, Vector3(0.0, 0.0, -0.7))
	kkit38.cylinder(0.08, 1.4, Vector3(-0.5, 3.3, -0.1), Color(0.62, 0.55, 0.45), 8, Vector3(0.15, 0.0, 0.65))
	kkit38.sphere(1.55, Vector3(0.1, 4.5, 0.0), Color(0.35, 0.52, 0.28), 10, 7)
	kkit38.sphere(1.05, Vector3(1.2, 3.9, 0.3), Color(0.38, 0.55, 0.30), 9, 6)
	kkit38.sphere(0.95, Vector3(-1.1, 4.0, -0.2), Color(0.33, 0.50, 0.27), 9, 6)
	var fur38: Color = Color(0.62, 0.63, 0.66)
	kkit38.sphere(0.26, Vector3(0.16, 1.95, 0.22), fur38, 10, 8)
	kkit38.sphere(0.20, Vector3(0.20, 2.32, 0.26), fur38, 10, 8)
	kkit38.sphere(0.11, Vector3(0.02, 2.48, 0.30), fur38, 8, 6)
	kkit38.sphere(0.11, Vector3(0.38, 2.48, 0.30), fur38, 8, 6)
	kkit38.sphere(0.07, Vector3(0.20, 2.28, 0.44), Color(0.25, 0.24, 0.26), 8, 6)
	kkit38.sphere(0.09, Vector3(0.02, 1.80, 0.38), fur38, 8, 6)
	kkit38.sphere(0.09, Vector3(0.38, 1.80, 0.38), fur38, 8, 6)
	kkit38.commit(holder38, 0.8, 0.0, false, "KoalaKit")


## A beach-cruiser cyclist with a passenger: little dog
## sitting up in the front basket, ears bent back,
## while her rider pedals along the park path.
func _build_cyclist_dog() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along39: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp39: Vector2 = _beach_land - _beach_dir * 11.5 - along39 * 108.0
	var gy39: float = WorldData.driving_surface_height(wp39)
	var holder39: Node3D = Node3D.new()
	holder39.name = "CyclistDog"
	holder39.position = Vector3(wp39.x, gy39, wp39.y)
	holder39.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder39)
	_cycldog_root = holder39
	var rider39: PedMesh = _make_figure(Color(0.90, 0.70, 0.20), Color(0.30, 0.35, 0.60), Color(0.92, 0.76, 0.62), Color(0.45, 0.25, 0.12), 1)
	rider39.position = Vector3(0.0, 0.42, -0.05)
	rider39.rotation.x = 0.22
	holder39.add_child(rider39)
	if rider39._arm_l != null:
		rider39._arm_l.rotation.x = -0.85
	if rider39._arm_r != null:
		rider39._arm_r.rotation.x = -0.85
	if rider39._leg_l != null:
		rider39._leg_l.rotation.x = -0.95
	if rider39._leg_r != null:
		rider39._leg_r.rotation.x = -0.25
	var ckit39: MeshKit = MeshKit.new()
	var frame39: Color = Color(0.20, 0.60, 0.65)
	ckit39.cylinder(0.34, 0.045, Vector3(0.0, 0.34, -0.55), Color(0.14, 0.14, 0.16), 14, Vector3(0.0, 0.0, PI * 0.5))
	ckit39.cylinder(0.34, 0.045, Vector3(0.0, 0.34, 0.55), Color(0.14, 0.14, 0.16), 14, Vector3(0.0, 0.0, PI * 0.5))
	ckit39.box(Vector3(0.05, 0.05, 1.05), Vector3(0.0, 0.52, 0.0), frame39, Vector3(0.08, 0.0, 0.0))
	ckit39.box(Vector3(0.05, 0.05, 0.75), Vector3(0.0, 0.78, -0.42), frame39, Vector3(-0.35, 0.0, 0.0))
	ckit39.box(Vector3(0.05, 0.45, 0.05), Vector3(0.0, 0.62, 0.48), frame39, Vector3(0.30, 0.0, 0.0))
	ckit39.box(Vector3(0.46, 0.04, 0.05), Vector3(0.0, 0.92, 0.56), Color(0.20, 0.20, 0.22), Vector3(0.0, 0.0, 0.0))
	ckit39.box(Vector3(0.20, 0.05, 0.26), Vector3(0.0, 0.88, -0.52), Color(0.30, 0.20, 0.14))
	var wick39: Color = Color(0.65, 0.50, 0.32)
	ckit39.box(Vector3(0.34, 0.26, 0.30), Vector3(0.0, 0.78, 0.62), wick39)
	ckit39.sphere(0.13, Vector3(0.0, 1.00, 0.66), wick39, 9, 7)
	ckit39.sphere(0.055, Vector3(-0.11, 1.06, 0.62), wick39.darkened(0.25), 7, 5)
	ckit39.sphere(0.055, Vector3(0.11, 1.06, 0.62), wick39.darkened(0.25), 7, 5)
	ckit39.sphere(0.045, Vector3(0.0, 0.96, 0.77), Color(0.20, 0.16, 0.14), 7, 5)
	ckit39.box(Vector3(0.05, 0.16, 0.03), Vector3(-0.10, 1.02, 0.70), Color(0.85, 0.35, 0.30), Vector3(0.0, 0.0, 0.2))
	ckit39.box(Vector3(0.05, 0.16, 0.03), Vector3(0.10, 1.02, 0.70), Color(0.85, 0.35, 0.30), Vector3(0.0, 0.0, -0.2))
	ckit39.commit(holder39, 0.8, 0.0, false, "CyclistDogKit")


## A drinking bubbler on the beach path: concrete
## pedestal with twin basins, water arcing between,
## a runner bent double for a drink, bottle in hand.
func _build_bubbler() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along40: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp40: Vector2 = _beach_land - _beach_dir * 10.0 + along40 * 128.0
	var gy40: float = WorldData.driving_surface_height(wp40)
	var holder40: Node3D = Node3D.new()
	holder40.name = "DrinkingBubbler"
	holder40.position = Vector3(wp40.x, gy40, wp40.y)
	holder40.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder40)
	_bubbler_root = holder40
	var drinker40: PedMesh = _make_figure(Color(0.85, 0.45, 0.20), Color(0.16, 0.16, 0.20), Color(0.92, 0.76, 0.62), Color(0.20, 0.14, 0.10), 0)
	drinker40.position = Vector3(0.0, 0.0, 0.62)
	drinker40.rotation.y = PI
	drinker40.rotation.x = 0.62
	holder40.add_child(drinker40)
	if drinker40._arm_r != null:
		drinker40._arm_r.rotation.x = -0.55
	if drinker40._arm_l != null:
		drinker40._arm_l.rotation.x = -0.25
		drinker40._arm_l.rotation.z = 0.30
	var bkit40: MeshKit = MeshKit.new()
	var conc40: Color = Color(0.70, 0.70, 0.68)
	bkit40.box(Vector3(0.55, 0.85, 0.45), Vector3(0.0, 0.43, 0.0), conc40)
	bkit40.cylinder(0.24, 0.10, Vector3(0.0, 0.90, 0.0), conc40, 14)
	bkit40.cylinder(0.19, 0.05, Vector3(0.0, 0.94, 0.0), Color(0.55, 0.75, 0.85), 14)
	bkit40.cylinder(0.035, 0.07, Vector3(0.0, 0.99, 0.0), Color(0.60, 0.61, 0.63), 8)
	for arc40 in range(6):
		var ft40: float = float(arc40) / 5.0
		bkit40.sphere(0.022, Vector3(0.0, 1.02 + sin(ft40 * PI) * 0.17, 0.02 + ft40 * 0.30), Color(0.75, 0.88, 0.98), 6, 5)
	bkit40.box(Vector3(0.30, 0.06, 0.20), Vector3(0.0, 0.55, 0.30), conc40)
	bkit40.cylinder(0.04, 0.16, Vector3(0.18, 0.95, 0.42), Color(0.30, 0.60, 0.85), 8, Vector3(0.4, 0.0, 0.2))
	bkit40.commit(holder40, 0.8, 0.0, false, "BubblerKit")


## A sundial in the beach park garden: weathered stone
## plinth, bronze plate with hour ticks, and the angled
## gnomon throwing its shadow across the numerals.
func _build_sundial() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along41: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp41: Vector2 = _beach_land - _beach_dir * 23.0 - along41 * 68.0
	var gy41: float = WorldData.driving_surface_height(wp41)
	var holder41: Node3D = Node3D.new()
	holder41.name = "ParkSundial"
	holder41.position = Vector3(wp41.x, gy41, wp41.y)
	holder41.rotation.y = atan2(-_beach_dir.x, _beach_dir.y) + PI * 0.5
	add_child(holder41)
	_sundial_root = holder41
	var skit41: MeshKit = MeshKit.new()
	var stone41: Color = Color(0.68, 0.66, 0.60)
	skit41.box(Vector3(0.62, 0.10, 0.62), Vector3(0.0, 0.05, 0.0), stone41)
	skit41.box(Vector3(0.34, 0.85, 0.34), Vector3(0.0, 0.52, 0.0), stone41)
	skit41.box(Vector3(0.55, 0.09, 0.55), Vector3(0.0, 1.00, 0.0), stone41)
	skit41.cylinder(0.34, 0.035, Vector3(0.0, 1.07, 0.0), Color(0.55, 0.42, 0.22), 20)
	for tick41 in range(8):
		var ta41: float = -1.1 + float(tick41) * 0.31
		skit41.box(Vector3(0.035, 0.02, 0.09), Vector3(sin(ta41) * 0.27, 1.095, -cos(ta41) * 0.27), Color(0.30, 0.24, 0.14), Vector3(0.0, ta41, 0.0))
	var gnomon_pts41: Array[Vector3] = [Vector3(0.0, 1.09, 0.16), Vector3(0.0, 1.09, -0.20), Vector3(0.0, 1.30, -0.20)]
	skit41._add_tri(gnomon_pts41[0] + Vector3(-0.015, 0.0, 0.0), gnomon_pts41[1] + Vector3(-0.015, 0.0, 0.0), gnomon_pts41[2] + Vector3(-0.015, 0.0, 0.0), Color(0.55, 0.42, 0.22))
	skit41._add_tri(gnomon_pts41[0] + Vector3(0.015, 0.0, 0.0), gnomon_pts41[2] + Vector3(0.015, 0.0, 0.0), gnomon_pts41[1] + Vector3(0.015, 0.0, 0.0), Color(0.55, 0.42, 0.22))
	skit41.commit(holder41, 0.8, 0.0, false, "SundialKit")


## A bandstand rotunda anchoring the beach park:
## circular platform with railing, six slender columns
## and a green conical roof with a gold finial.
func _build_rotunda() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along42: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp42: Vector2 = _beach_land - _beach_dir * 27.0 + along42 * 142.0
	var gy42: float = WorldData.driving_surface_height(wp42)
	var holder42: Node3D = Node3D.new()
	holder42.name = "ParkRotunda"
	holder42.position = Vector3(wp42.x, gy42, wp42.y)
	add_child(holder42)
	_rotunda_root = holder42
	var rkit42: MeshKit = MeshKit.new()
	var stone42: Color = Color(0.72, 0.70, 0.64)
	var iron42: Color = Color(0.25, 0.42, 0.30)
	rkit42.cylinder(3.4, 0.35, Vector3(0.0, 0.18, 0.0), stone42, 24)
	rkit42.cylinder(3.15, 0.08, Vector3(0.0, 0.40, 0.0), Color(0.78, 0.76, 0.70), 24)
	for col42 in range(6):
		var ca42: float = TAU * float(col42) / 6.0 + 0.26
		var cpx42: float = cos(ca42) * 2.75
		var cpz42: float = sin(ca42) * 2.75
		rkit42.cylinder(0.09, 2.5, Vector3(cpx42, 1.65, cpz42), Color(0.88, 0.87, 0.82), 10)
		rkit42.box(Vector3(0.30, 0.12, 0.30), Vector3(cpx42, 0.50, cpz42), stone42)
		var na42: float = TAU * float(col42 + 1) / 6.0 + 0.26
		var npx42: float = cos(na42) * 2.75
		var npz42: float = sin(na42) * 2.75
		var mid42: Vector3 = Vector3((cpx42 + npx42) * 0.5, 0.0, (cpz42 + npz42) * 0.5)
		var seg42: int = 7
		for bal42 in range(seg42):
			var bt42: float = (float(bal42) + 0.5) / float(seg42)
			var bpx42: float = lerpf(cpx42, npx42, bt42)
			var bpz42: float = lerpf(cpz42, npz42, bt42)
			rkit42.cylinder(0.028, 0.55, Vector3(bpx42, 0.82, bpz42), iron42, 6)
		rkit42.box(Vector3(2.75, 0.05, 0.05), Vector3(mid42.x, 1.12, mid42.z), iron42, Vector3(0.0, -atan2(npz42 - cpz42, npx42 - cpx42), 0.0))
	rkit42.cylinder(3.30, 0.14, Vector3(0.0, 2.95, 0.0), Color(0.88, 0.87, 0.82), 24)
	rkit42.cylinder(0.15, 1.35, Vector3(0.0, 3.65, 0.0), iron42, 12, Vector3.ZERO, 3.05)
	rkit42.sphere(0.16, Vector3(0.0, 4.42, 0.0), Color(0.85, 0.70, 0.25), 10, 7)
	rkit42.commit(holder42, 0.8, 0.0, false, "RotundaKit")


## A maypole on the grass by the rotunda: tall striped
## pole crowned with a wreath, coloured ribbons
## streaming down to pegs in the turf.
func _build_maypole() -> void:
	if _beach_land == Vector2.ZERO or _beach_dir == Vector2.ZERO:
		return
	var along43: Vector2 = Vector2(-_beach_dir.y, _beach_dir.x)
	var wp43: Vector2 = _beach_land - _beach_dir * 24.0 + along43 * 132.0
	var gy43: float = WorldData.driving_surface_height(wp43)
	var holder43: Node3D = Node3D.new()
	holder43.name = "Maypole"
	holder43.position = Vector3(wp43.x, gy43, wp43.y)
	add_child(holder43)
	_maypole_root = holder43
	var mkit43: MeshKit = MeshKit.new()
	mkit43.cylinder(0.30, 0.25, Vector3(0.0, 0.13, 0.0), Color(0.55, 0.42, 0.30), 12)
	for band43 in range(6):
		var band_col43: Color = Color(0.92, 0.92, 0.90) if band43 % 2 == 0 else Color(0.80, 0.25, 0.25)
		mkit43.cylinder(0.055, 0.72, Vector3(0.0, 0.61 + float(band43) * 0.72, 0.0), band_col43, 10)
	mkit43.sphere(0.11, Vector3(0.0, 5.05, 0.0), Color(0.85, 0.70, 0.25), 10, 7)
	for wr43 in range(10):
		var wa43: float = TAU * float(wr43) / 10.0
		mkit43.sphere(0.09, Vector3(cos(wa43) * 0.30, 4.72, sin(wa43) * 0.30), Color(0.35, 0.55, 0.28), 7, 5)
	var rib_cols43: Array[Color] = [Color(0.90, 0.30, 0.30), Color(0.95, 0.80, 0.20), Color(0.30, 0.60, 0.90), Color(0.45, 0.80, 0.40), Color(0.90, 0.55, 0.85), Color(0.95, 0.60, 0.25)]
	for rib43 in range(6):
		var ra43: float = TAU * float(rib43) / 6.0 + 0.4
		var rc43: Color = rib_cols43[rib43]
		for seg43 in range(5):
			var st43: float = float(seg43) / 4.0
			var sr43: float = lerpf(0.25, 2.3, st43)
			var sy43: float = lerpf(4.65, 0.25, st43)
			mkit43.box(Vector3(0.55, 0.03, 0.07), Vector3(cos(ra43) * sr43, sy43, sin(ra43) * sr43), rc43, Vector3(0.0, -ra43, lerpf(-0.9, 0.35, st43)))
	mkit43.commit(holder43, 0.8, 0.0, false, "MaypoleKit")


## Spray the car in the bay: new paint, damage repaired, wanted cleared.
func _try_respray() -> bool:
	if not _in_respray_bay() or _dying_active or player == null or car == null:
		return false
	if car.speed_kmh > 4.0:
		if hud != null:
			hud.show_toast("Stop in the bay to spray")
		return true
	if player.cash < RESPRAY_PRICE:
		if hud != null:
			hud.show_toast("Respray costs $%d" % RESPRAY_PRICE, 2.6)
		return true
	player.change_cash(-RESPRAY_PRICE, "Respray")
	var paints: Array[Color] = TrafficManager.PAINTS
	var next_paint: Color = car.paint_color
	for attempt: int in range(6):
		var pick: Color = paints[randi() % paints.size()]
		if pick != car.paint_color:
			next_paint = pick
			break
	car.set_paint(next_paint)
	var style_name: String = car.cycle_paint_style()
	_heat = 0.0
	if wanted_stars > 0:
		wanted_stars = 0
		if police != null:
			police.set_wanted(0)
	Sfx.play(self, "cash", -12.0, 1.25)
	if hud != null:
		hud.show_toast("Sprayed (%s) · clean car, wanted cleared" % style_name)
	return true


func _open_shop(index: int) -> void:
	if _paused or _map_open or _shop_open or _mod_shop_open or _dying_active or player == null or shop_ui == null:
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
	_close_phone()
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


## Mod shop is reachable from the pause menu with the car stopped in the
## Bay St spray bay.
func mod_shop_available() -> bool:
	return in_vehicle and _in_respray_bay() and car != null and car.speed_kmh <= 4.0


func _mod_display_name(kind: String) -> String:
	match kind:
		"engine":
			return "Engine Upgrade"
		"grip":
			return "Grip & Brakes Upgrade"
		"armor":
			return "Armour Upgrade"
		"neon":
			return "Neon Underglow"
	return kind.to_upper()


## Rows for the ModShopUI: respray first, then the four upgrade lines.
func mod_rows() -> Array:
	var rows: Array = []
	if car == null or not is_instance_valid(car):
		return rows
	rows.append({"id": "respray", "name": "Respray", "desc": "New paint, repairs, clears wanted", "price": RESPRAY_PRICE, "state": ""})
	var kinds: Array[String] = ["engine", "grip", "armor", "neon"]
	var descs: Dictionary = {"engine": "More power and a longer top end", "grip": "Stickier tyres, later braking", "armor": "Reinforced panels, less crash damage", "neon": "Glowing underbody kit in three colours"}
	for kind: String in kinds:
		var price: int = car.mod_price(kind)
		rows.append({
			"id": kind,
			"name": _mod_display_name(kind),
			"desc": String(descs[kind]),
			"price": price,
			"state": ("LV %d/3" % car.mod_level(kind)) if price >= 0 else "MAXED",
		})
	return rows


## Buy one mod-shop row for the car Liam is sitting in. Cash moves only on
## success; returns {ok, message} for the shop UI status line.
func buy_car_mod(kind: String) -> Dictionary:
	if car == null or not is_instance_valid(car) or not in_vehicle or player == null:
		return {"ok": false, "message": "Mods fit to the car you're sitting in"}
	if kind == "respray":
		var sprayed: bool = _try_respray()
		return {"ok": sprayed, "message": "Sprayed · clean car, wanted cleared" if sprayed else "Respray needs a stop in the bay"}
	var price: int = car.mod_price(kind)
	if price < 0:
		return {"ok": false, "message": "%s already maxed out" % _mod_display_name(kind)}
	if player.cash < price:
		return {"ok": false, "message": "Not enough cash for %s ($%d)" % [_mod_display_name(kind), price]}
	player.change_cash(-price, "Mod shop")
	if not car.apply_mod(kind):
		return {"ok": false, "message": "Could not fit %s" % _mod_display_name(kind)}
	Sfx.play(self, "cash", -12.0, 1.25)
	return {"ok": true, "message": "%s fitted · level %d/3" % [_mod_display_name(kind), car.mod_level(kind)]}


func _open_mod_shop() -> void:
	if _mod_shop_open or _dying_active or player == null or mod_shop_ui == null:
		return
	if not mod_shop_available():
		if hud != null:
			hud.show_toast("Stop in the spray bay for the mod shop")
		return
	_end_talk()
	_mod_shop_open = true
	_paused = false
	Engine.time_scale = 1.0
	player.focus_active = false
	player.external_hint = ""
	touch_controls.reset_inputs()
	player.close_wheel(false)
	_close_phone()
	if pause_menu != null:
		pause_menu.close()
	mod_shop_ui.open_mod_shop(self, player)
	_set_mouse_visible()
	get_tree().paused = true


func _close_mod_shop() -> void:
	if not _mod_shop_open:
		return
	_mod_shop_open = false
	get_tree().paused = false
	if mod_shop_ui != null:
		mod_shop_ui.close()
	if player != null:
		player.external_hint = ""
	_set_mouse_captured(not in_vehicle)


func _pause_mod_shop() -> void:
	_resume_game()
	_open_mod_shop()


func _on_shop_purchased(message: String, ok: bool) -> void:
	# The "-$N" note comes from Player.cash_changed, like every other cash move.
	if hud != null and ok:
		hud.show_toast(message)


func _on_shop_changed() -> void:
	if shops == null or player == null:
		return
	Sfx.play(self, "door", -5.0, randf_range(0.94, 1.06))
	if shops.at_shop_index() >= 0:
		player.teleport_on_foot(shops.interior_spawn_pos())
		player.look_yaw = shops.interior_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.10
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Inside %s · Y at the counter to shop" % shops.active_name())
	else:
		player.teleport_on_foot(shops.last_outside_pos())
		player.look_yaw = shops.last_outside_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.12
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Back on the street")


func _on_robbery_changed() -> void:
	if robberies == null or player == null:
		return
	Sfx.play(self, "door", -5.0, randf_range(0.94, 1.06))
	if robberies.at_spot_index() >= 0:
		player.teleport_on_foot(robberies.interior_spawn_pos())
		player.look_yaw = robberies.interior_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.10
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Inside %s · aim your gun at the cashier to hold up the till" % robberies.active_name(), 3.4)
	else:
		player.teleport_on_foot(robberies.last_outside_pos())
		player.look_yaw = robberies.last_outside_yaw()
		player.facing_yaw = player.look_yaw
		player.look_pitch = -0.12
		_update_mode_targets()
		if hud != null:
			hud.show_toast("Back on the street")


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
	if _talk_family >= 0:
		var fam_still: bool = not in_vehicle and not _paused and not _map_open and not _shop_open and not _dying_active \
			and home != null and home.at_home and home.family_level(_talk_family) == home.home_level \
			and player != null and player.global_position.distance_to(home.family_world_pos(_talk_family)) < 4.0
		if not fam_still:
			_end_talk()
		return
	if _talk_ped < 0:
		return
	var still_talking: bool = not in_vehicle and not _paused and not _map_open and not _shop_open and not _dying_active and people != null and people.talk_state(_talk_ped) == "talk"
	if not still_talking:
		_end_talk()


## Stairs at home: Y moves Liam between the ground floor and upstairs.
func _on_home_stairs() -> void:
	if home == null or player == null:
		return
	_end_talk()
	Sfx.play(self, "step", -5.0, randf_range(0.9, 1.1))
	var up: bool = home.home_level == 2
	player.teleport_on_foot(home.stair_spawn_pos())
	player.look_yaw = home.stair_spawn_yaw()
	player.facing_yaw = player.look_yaw
	player.look_pitch = -0.12
	_update_mode_targets()
	if hud != null:
		hud.show_toast("Upstairs · bedrooms and bathroom" if up else "Downstairs · lounge and kitchen")


## Y near Leah, Mark or Zara: a short family chat with the same Y / B flow
## as the street conversations.
func _start_family_talk(fam_index: int) -> void:
	if home == null or player == null:
		return
	var lines: Array[String] = home.family_lines(fam_index)
	if lines.is_empty():
		return
	_end_talk()
	_talk_family = fam_index
	_talk_speaker = home.family_speaker(fam_index)
	_talk_lines.clear()
	_talk_lines.append_array(lines)
	_talk_line_index = 0
	home.set_family_talking(fam_index, true)
	player.external_hint = ""
	player.facing_yaw = player.look_yaw
	if hud != null:
		hud.set_dialogue(_talk_speaker, _talk_lines[0])


func _advance_family_talk() -> void:
	if _talk_family < 0:
		return
	_talk_line_index += 1
	if _talk_line_index >= _talk_lines.size():
		var who: String = _talk_speaker.get_slice(" (", 0)
		_end_talk()
		if hud != null:
			hud.show_toast("Chat with %s finished" % who)
		return
	if hud != null:
		hud.set_dialogue(_talk_speaker, _talk_lines[_talk_line_index])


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
	if _talk_family >= 0:
		_advance_family_talk()
		return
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
	# Any exit (shop, home, car, pause, map, death) also ends the mission chat.
	if mission != null:
		mission.end_talk()
	if _talk_ped >= 0 and people != null:
		people.end_talk(_talk_ped)
	if _talk_family >= 0 and home != null:
		home.set_family_talking(_talk_family, false)
	_talk_ped = -1
	_talk_family = -1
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
	player.change_cash(amount, "robbery")
	_save_game()
	if people != null:
		people.alert_robbery(pos, 38.0)
	_add_heat(22.0, "Robbery")
	if mission != null:
		mission.notify_robbed(amount, spot_name, pos)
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
	police.use_fallback = not in_vehicle and ((home != null and home.at_home) or (shops != null and shops.at_shop_index() >= 0) or (robberies != null and robberies.at_spot_index() >= 0))
	if home != null:
		police.fallback_target = home.house_center() + HomeManager.OUT_NORMAL * 10.0
	if wanted_stars <= 0:
		_heat = maxf(0.0, _heat - 1.5 * delta)
		return
	if _dying_active:
		return
	# The police fallback target while Liam is indoors is that building's door.
	if shops != null and shops.at_shop_index() >= 0:
		police.fallback_target = shops.active_door_pos()
	elif robberies != null and robberies.at_spot_index() >= 0:
		police.fallback_target = robberies.active_door_pos()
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
	player.change_cash(-fine, "fine")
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
	player.change_cash(-_death_bill, "bill")
	_clear_wanted_state()
	if mission != null:
		mission.end_talk()
	touch_controls.reset_inputs()
	_close_phone()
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
		home.home_level = 0
	if shops != null:
		shops.force_leave()
	if robberies != null:
		robberies.force_leave()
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


## Story missions (First Day, then Meet Ishaan): per-frame state and HUD text.
func _update_mission(delta: float) -> void:
	if mission == null:
		return
	var on_foot: bool = (not in_vehicle) and player != null and player.active_on_foot
	mission.update(delta, on_foot, wanted_stars)
	_rest_heal_tick(delta)
	if mission.talking and on_foot and player != null:
		# Walk away from the person Liam is talking to and the chat ends.
		var mp: Vector3 = mission.talk_anchor_pos()
		if Vector2(player.global_position.x, player.global_position.z).distance_to(Vector2(mp.x, mp.z)) > 8.0:
			mission.end_talk()
	if hud != null:
		var want_title: String = mission.mission_title()
		var want_text: String = mission.mission_text()
		if hud.mission_title_text() != want_title or hud.mission_text() != want_text:
			hud.set_mission(want_title, want_text)


func _sync_mission_ui() -> void:
	if map_screen != null and mission != null:
		if mission.has_objective():
			map_screen.set_objective(mission.objective_pos(), mission.objective_label())
		else:
			map_screen.clear_objective()
	if hud != null and mission != null:
		hud.set_mission(mission.mission_title(), mission.mission_text())


func _on_mission_objective_changed() -> void:
	_sync_mission_ui()


func _on_mission_dialogue(speaker: String, text: String) -> void:
	if hud != null:
		hud.set_dialogue(speaker, text)


func _on_mission_dialogue_ended() -> void:
	if hud != null:
		hud.clear_dialogue()


func _on_mission_reward(amount: int) -> void:
	if player != null:
		player.change_cash(amount, "reward")
	_save_game()


## Every gain or spend of Liam's cash arrives here as one HUD note ("+$N"
## or "-$N") on the right of the screen.
func _on_player_cash_changed(delta: int, _reason: String) -> void:
	if hud != null:
		hud.show_money(delta)


func _on_radio_line(text: String) -> void:
	if hud != null:
		# Keep the subtitle up while the voice reads the whole line.
		var words: int = text.split(" ", false).size()
		hud.show_radio_line(text, clampf(2.8 + float(words) * 0.38, 3.6, 9.5))


## Every gunshot can hit a robbery cashier and is heard by the police radio.
func _on_player_shot_fired(from_pos: Vector3, dir: Vector3, max_dist: float, damage: float) -> void:
	if robberies != null:
		robberies.shot_at(from_pos, dir, max_dist, damage)
	if police != null:
		police.notify_gunfire(from_pos)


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


func _on_car_stuck_recovery() -> void:
	if in_vehicle:
		_reset_car()


func _reset_car() -> void:
	if in_vehicle:
		car.reset_to_road()
		hud.show_toast("Reset to the nearest road")
	elif car != null and car.needs_tow():
		car.reset_to_road()
		hud.show_toast("Car towed back to the nearest road")
	elif player != null:
		_reset_player_on_foot()
		if car != null and (car.flooded or car.chassis_clearance() < -0.45):
			car.reset_to_road()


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
	if not connected and Input.get_connected_joypads().is_empty():
		_last_input_joypad = false
	if connected:
		_last_input_joypad = true


## Steal a traffic car: the driveable car takes its place, paint and heading.
func _steal_traffic_car(index: int) -> void:
	if in_vehicle or _dying_active or traffic == null or player == null or car == null:
		return
	var info: Dictionary = traffic.steal_car(index)
	if info.is_empty():
		return
	_end_talk()
	car.adopt_stolen(info["transform"] as Transform3D, info["paint"] as Color, int(info.get("handling_profile", 0)))
	_add_heat(10.0, "Stolen car")
	_try_enter_vehicle()
	if hud != null and in_vehicle:
		hud.show_toast("Car stolen · it is yours now")
	Sfx.play(self, "alarm", -9.0, 1.0)


## Steal a police car (when one is stopped beside Liam on foot).
func _steal_police_car(index: int) -> bool:
	if in_vehicle or _dying_active or police == null or player == null or car == null:
		return false
	var info: Dictionary = police.steal_car(index)
	if info.is_empty():
		return false
	_end_talk()
	car.adopt_stolen(info["transform"] as Transform3D, info["paint"] as Color, int(info.get("handling_profile", 0)))
	_add_heat(12.0, "Stolen police car")
	_try_enter_vehicle()
	if hud != null and in_vehicle:
		hud.show_toast("Police car stolen!")
	Sfx.play(self, "alarm", -9.0, 1.0)
	return true


func _on_car_sank() -> void:
	if hud == null:
		return
	if in_vehicle:
		hud.show_toast("ENGINE FLOODED! Press Y to get out", 3.8)
		if touch_controls != null:
			touch_controls.reset_inputs()
	else:
		hud.show_toast("The car is flooded in the water - " + ("Guide or Pause > RESET TO ROAD" if _joypad_mode() else "press R or Pause > RESET TO ROAD") + " to tow it back", 3.8)


# ---------------------------------------------------------------------------
# Headless smoke test: godot --headless --path . -- --selftest
# ---------------------------------------------------------------------------

func _next_selftest_stage(stage: int) -> void:
	_selftest_stage = stage
	_selftest_stage_time = 0.0


func _selftest_tick(delta: float) -> void:
	_selftest_time += delta
	_selftest_stage_time += delta
	# Crash stage: watch Liam's car attitude and the hit traffic car every frame.
	if _selftest_stage == 14 and _selftest_crash_setup_ok:
		if car != null:
			var cg: float = WorldData.driving_surface_height(Vector2(car.global_position.x, car.global_position.z))
			_crash_car_min_up = minf(_crash_car_min_up, car.global_transform.basis.y.y)
			_crash_car_max_air = maxf(_crash_car_max_air, car.global_position.y - cg - 0.12)
			_crash_car_min_clear = minf(_crash_car_min_clear, car.chassis_clearance())
			if _crash_free_seen:
				_crash_car_after_speed = maxf(_crash_car_after_speed, Vector2(car.linear_velocity.x, car.linear_velocity.z).length())
			else:
				_crash_frames_pre += 1
				_crash_hero_max_pre = maxf(_crash_hero_max_pre, Vector2(car.linear_velocity.x, car.linear_velocity.z).length())
		if not _crash_free_seen and traffic != null and _crash_body != null and is_instance_valid(_crash_body):
			var ce: int = traffic._entry_index_for_body(_crash_body)
			if ce >= 0:
				var centry: Dictionary = traffic._cars[ce]
				if bool(centry.get("free", false)) or bool(centry.get("wreck", false)):
					_crash_free_seen = true
					_crash_hit_pos = _crash_body.global_position
					_crash_hit_speed = maxf(_crash_hit_speed, Vector2(_crash_body.linear_velocity.x, _crash_body.linear_velocity.z).length())
					if car != null:
						_crash_gap_at_free = Vector2(car.global_position.x - _crash_body.global_position.x, car.global_position.z - _crash_body.global_position.z).length()
	# Side-crash stage: watch the same things for the door hit.
	if _selftest_stage == 15 and _selftest_side_setup_ok:
		if car != null:
			var cg2: float = WorldData.driving_surface_height(Vector2(car.global_position.x, car.global_position.z))
			_side_car_min_up = minf(_side_car_min_up, car.global_transform.basis.y.y)
			_side_car_max_air = maxf(_side_car_max_air, car.global_position.y - cg2 - 0.12)
			_side_car_min_clear = minf(_side_car_min_clear, car.chassis_clearance())
			if _side_body != null and is_instance_valid(_side_body):
				var dx2: float = car.global_position.x - _side_body.global_position.x
				var dz2: float = car.global_position.z - _side_body.global_position.z
				if not _side_hit_seen:
					_side_hit_speed = maxf(_side_hit_speed, Vector2(car.linear_velocity.x, car.linear_velocity.z).length())
					if dx2 * dx2 + dz2 * dz2 < 3.6 * 3.6:
						_side_hit_seen = true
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
				var home_spawn: Vector3 = home.drive_spawn_transform().origin if home != null else Vector3.ZERO
				_selftest_spawn_home_ok = home != null and car.global_position.distance_to(home_spawn) < 6.0
				print("SELFTEST settled pos=%s chunks=%d tris=%d colliders_ok=%s spawn_home=%s" % [
					car.global_position, chunk_manager.loaded_chunk_count(), chunk_manager.built_triangles,
					str(WorldData.nearest_road(Vector2(car.global_position.x, car.global_position.z), 60.0) != {}),
					str(_selftest_spawn_home_ok)
				])
				_selftest_rain_wetness = sky_controller.wetness
				var weather_before: String = sky_controller.weather_name()
				sky_controller.cycle_weather()
				var weather_after: String = sky_controller.weather_name()
				_selftest_weather_cycle_ok = weather_after != weather_before
				print("SELFTEST weather_cycle %s -> %s" % [weather_before, weather_after])
				# The driving run below uses dry, clear roads.
				sky_controller.set_weather(SkyController.Weather.CLEAR)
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
				var accept_ok: bool = map_screen.has_waypoint() and map_screen.waypoint_world().distance_to(map_screen.aim_world()) < 0.05
				# LT / RT analog zoom: RT zooms in, LT zooms back out.
				var zoom_before: float = map_screen.radius_now()
				Input.action_press("map_zoom_in")
				map_screen._process(0.25)
				Input.action_release("map_zoom_in")
				var zoom_in_r: float = map_screen.radius_now()
				var zoom_in_ok: bool = zoom_in_r < zoom_before - 5.0
				Input.action_press("map_zoom_out")
				map_screen._process(0.25)
				Input.action_release("map_zoom_out")
				var zoom_out_ok: bool = map_screen.radius_now() > zoom_in_r + 5.0
				# Touch screens: two fingers pinch to zoom and drag to pan.
				var pinch_r0: float = map_screen.radius_now()
				var pinch_c0: Vector2 = map_screen.center_world()
				var t1: InputEventScreenTouch = InputEventScreenTouch.new()
				t1.index = 0
				t1.position = Vector2(560.0, 420.0)
				t1.pressed = true
				map_screen._gui_input(t1)
				var t2: InputEventScreenTouch = InputEventScreenTouch.new()
				t2.index = 1
				t2.position = Vector2(660.0, 420.0)
				t2.pressed = true
				map_screen._gui_input(t2)
				var d1: InputEventScreenDrag = InputEventScreenDrag.new()
				d1.index = 0
				d1.position = Vector2(520.0, 380.0)
				d1.relative = Vector2(-40.0, -40.0)
				map_screen._gui_input(d1)
				var d2: InputEventScreenDrag = InputEventScreenDrag.new()
				d2.index = 1
				d2.position = Vector2(700.0, 380.0)
				d2.relative = Vector2(40.0, -40.0)
				map_screen._gui_input(d2)
				var pinch_ok: bool = map_screen.radius_now() < pinch_r0 - 5.0 \
					and map_screen.center_world().distance_to(pinch_c0) > 0.5
				for idx: int in [0, 1]:
					var up: InputEventScreenTouch = InputEventScreenTouch.new()
					up.index = idx
					up.position = Vector2(520.0, 380.0)
					up.pressed = false
					map_screen._gui_input(up)
				pinch_ok = pinch_ok and not map_screen._pinch_active and map_screen._touches.is_empty()
				# the cursor locks onto nearby points of interest
				map_screen.move_cursor_to(home.house_center() + Vector2(8.0, -6.0))
				map_screen._process(0.016)
				var lock_ok: bool = map_screen.has_poi_lock() and map_screen.locked_poi_name() == "139 Cruikshank St" \
					and map_screen.aim_world().distance_to(home.house_center()) < 0.01
				Input.action_press("ui_accept")
				map_screen._process(0.016)
				Input.action_release("ui_accept")
				lock_ok = lock_ok and map_screen.has_waypoint() and map_screen.waypoint_world().distance_to(home.house_center()) < 0.05 \
					and map_screen.waypoint_street() == "139 Cruikshank St"
				# Real named places from OSM are on the map and can be locked onto.
				var places_ok: bool = WorldData.pois.size() >= 100 and map_screen.poi_count() >= WorldData.pois.size()
				var real_lock_ok: bool = false
				var town_hall: Vector2 = Vector2.ZERO
				for entry_v: Variant in WorldData.pois:
					var entry: Dictionary = entry_v as Dictionary
					if String(entry["name"]) == "Port Melbourne Town Hall":
						var tpos: Vector2 = entry["pos"] as Vector2
						town_hall = tpos
						map_screen.move_cursor_to(tpos + Vector2(4.0, 3.0))
						real_lock_ok = map_screen.has_poi_lock() and map_screen.locked_poi_name() == "Port Melbourne Town Hall" \
							and map_screen.aim_world().distance_to(tpos) < 0.01
						Input.action_press("ui_accept")
						map_screen._process(0.016)
						Input.action_release("ui_accept")
						real_lock_ok = real_lock_ok and map_screen.has_waypoint() \
							and map_screen.waypoint_world().distance_to(tpos) < 0.05 \
							and map_screen.waypoint_street() == "Port Melbourne Town Hall"
						break
				# GPS route along real roads to the locked destination (Town Hall).
				map_screen._process(0.05)
				var route_ok: bool = map_screen.route_points().size() >= 2
				# Routing must work from every direction around the house (stub
				# roads next to the start must never leave the GPS line blank).
				var route_near_ok: bool = true
				if town_hall != Vector2.ZERO and home != null:
					var probe: RoutePlanner = RoutePlanner.new()
					var hc: Vector2 = home.house_center()
					for k: int in range(8):
						var ang: float = float(k) * TAU / 8.0
						var fp: Vector2 = hc + Vector2(cos(ang), sin(ang)) * 40.0
						if probe.plan(fp, town_hall).size() < 2:
							route_near_ok = false
				route_ok = route_ok and route_near_ok
				# Heading-up minimap: straight ahead of the car maps straight up,
				# and the car's right maps to the right of the circle. On foot the
				# target is Liam's look yaw: walking east puts east at the top (the
				# old negative yaw turned the map the wrong way on foot). Cached
				# map layers are clipped to the circle and fit in pixels.
				var minimap_ok: bool = false
				var minimap_clip_ok: bool = false
				if hud != null and hud._map != null:
					var mm: Minimap = hud._map
					var saved_heading: float = mm._heading
					mm._heading = 0.7
					var mm_fwd: Vector2 = mm._to_map(Vector2(-sin(0.7), -cos(0.7)) * 60.0, Vector2.ZERO, Vector2.ZERO, 1.0)
					var mm_right: Vector2 = mm._to_map(Vector2(cos(0.7), -sin(0.7)) * 60.0, Vector2.ZERO, Vector2.ZERO, 1.0)
					minimap_ok = mm_fwd.distance_to(Vector2(0.0, -60.0)) < 0.05 and mm_right.distance_to(Vector2(60.0, 0.0)) < 0.05
					var walk_heading: float = Minimap.heading_for(true, -PI * 0.5, 0.0)
					var car_test_heading: float = Minimap.heading_for(false, 0.0, -PI * 0.5)
					mm._heading = walk_heading
					var east_up: Vector2 = mm._to_map(Vector2(40.0, 0.0), Vector2.ZERO, Vector2.ZERO, 1.0)
					var heading_ok: bool = is_equal_approx(walk_heading, -PI * 0.5) and is_equal_approx(car_test_heading, -PI * 0.5) \
						and minimap_ok and east_up.distance_to(Vector2(0.0, -40.0)) < 0.05
					# The cached layers (pixels) must stay inside the circle.
					minimap_clip_ok = mm._radius_px > 10.0 and mm._radius_px < minf(mm.size.x, mm.size.y) * 0.5 \
						and not mm._road_pts.is_empty() and mm.cached_max_radius() <= mm._radius_px + 0.05
					minimap_ok = heading_ok
					mm._heading = saved_heading
				var map_ctrl_ok: bool = panned_ok and cursor_ok and edge_ok and accept_ok and zoom_in_ok and zoom_out_ok and pinch_ok \
					and lock_ok and places_ok and real_lock_ok and route_ok and map_screen.poi_count() >= 8 and minimap_ok and minimap_clip_ok
				print("SELFTEST mapctrl pan=%s cur=%s edge=%s acc=%s zin=%s zout=%s pinch=%s lock=%s places=%s real=%s route=%s near=%s(%d) poi=%d minimap=%s mmclip=%s" % [
					str(panned_ok), str(cursor_ok), str(edge_ok), str(accept_ok), str(zoom_in_ok), str(zoom_out_ok), str(pinch_ok),
					str(lock_ok), str(places_ok), str(real_lock_ok), str(route_ok), str(route_near_ok), map_screen.route_points().size(), map_screen.poi_count(),
					str(minimap_ok), str(minimap_clip_ok)
				])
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
				# Touch controls default OFF and toggle from the pause menu.
				var touch_ok: bool = (not _touch_on) and (not touch_controls.is_enabled()) and pause_menu.touch_button_text() == "TOUCH CONTROLS: OFF"
				_toggle_touch_controls()
				touch_ok = touch_ok and _touch_on and touch_controls.is_enabled() and pause_menu.touch_button_text() == "TOUCH CONTROLS: ON"
				_toggle_touch_controls()
				touch_ok = touch_ok and (not _touch_on) and (not touch_controls.is_enabled()) and pause_menu.touch_button_text() == "TOUCH CONTROLS: OFF"
				# Touch layout: the driving buttons lift the speedometer above the
				# steering pad, and the phone moves to the top centre clear of the
				# walking buttons.
				touch_controls._drive_root.visible = true
				hud._process(0.016)
				var speedo_ok: bool = hud._speedo.offset_top < -500.0 and hud._speedo.offset_bottom < -180.0
				touch_controls._drive_root.visible = false
				hud._process(0.016)
				speedo_ok = speedo_ok and is_equal_approx(hud._speedo.offset_top, -334.0) and is_equal_approx(hud._speedo.offset_bottom, -14.0)
				var old_hint: bool = phone_ui.touch_hint
				phone_ui.touch_hint = false
				var p_right: Vector2 = phone_ui._panel_origin()
				phone_ui.touch_hint = true
				var p_touch: Vector2 = phone_ui._panel_origin()
				phone_ui.touch_hint = old_hint
				var pv: Vector2 = phone_ui.size
				var phone_ok: bool = pv.x > 900.0 and p_touch.y < 90.0 and p_touch.x > 200.0 \
					and p_touch.x < p_right.x - 100.0 and p_right.x > pv.x - 360.0 \
					and p_touch.x + 310.0 < pv.x - 380.0
				touch_ok = touch_ok and speedo_ok and phone_ok
				_selftest_touch_ok = touch_ok
				# Police radio voices exist and the HUD has a subtitle for them.
				var radio_ok: bool = police != null and police.radio != null and hud.has_method("show_radio_line") and _on_radio_text_ok()
				var home_ok: bool = home != null and home.excluded_index() >= 0 and not home.at_home and home.foot_spawn_pos() != Vector3.ZERO
				var shops_n: int = shops.shop_count() if shops != null else 0
				var shops_ok: bool = shops != null and shops.supermarket_count() >= 1 and shops.gun_shop_count() >= 1
				var enter_ok: bool = _selftest_enterables()
				var heat_ok: bool = _stars_for_heat(10.0) == 0 and _stars_for_heat(22.0) == 1 and _stars_for_heat(104.0) == 5
				_apply_quality(true)
				var low_ok: bool = not sun.shadow_enabled and not world_environment.environment.glow_enabled and not _post_rect.visible and chunk_manager.build_radius < 1000.0 and chunk_manager.shadow_radius == 0.0 and traffic.max_cars == TrafficManager.LOW_CARS and get_viewport().scaling_3d_scale < 0.9 and WorldMaterials.low_detail() and hud.quality_label == "LOW" and weather_effects.quality_low()
				# 30 FPS governor trim step: shorter view, fewer cars, people and colliders.
				_perf_trim = 2
				_apply_trim()
				var trim_ok: bool = chunk_manager.build_radius <= 360.0 and chunk_manager.collider_radius <= 120.0 and chunk_manager.build_interval == 2 and traffic.max_cars == TRIM_CARS[2] and people.max_civilians == TRIM_PEDS[2]
				# Balanced tier (iPad Air default): mid view/cars/peds, shadows and
				# glow on, cheap sky, and a 30 FPS lock on touch platforms.
				_apply_quality_tier(QUALITY_BALANCED)
				var balanced_ok: bool = _quality_tier == QUALITY_BALANCED and not _quality_low and hud.quality_label == "BALANCED" and chunk_manager.build_radius > 500.0 and chunk_manager.build_radius < 700.0 and chunk_manager.shadow_radius == 180.0 and sun.directional_shadow_max_distance == 180.0 and traffic.max_cars == BALANCED_CARS and people.max_civilians == BALANCED_PEDS and world_environment.environment.glow_enabled and not WorldMaterials.low_detail() and not weather_effects.quality_low() and weather_effects._rain.amount == WeatherEffects.BALANCED_RAIN_AMOUNT and Engine.max_fps == (30 if _fps_locked_30 else 60)
				# Respray bay: paint changes, cash pays, wanted clears.
				var paint_before: Color = car.paint_color
				var car_tf_before: Transform3D = car.global_transform
				player.change_cash(1000)
				var cash_before_respray: int = player.cash
				_heat = 40.0
				wanted_stars = 2
				if police != null:
					police.set_wanted(2)
				car.global_position = respray_pos + Vector3(0.0, 0.6, 0.0)
				car.linear_velocity = Vector3.ZERO
				car.angular_velocity = Vector3.ZERO
				car.speed_kmh = 0.0
				var respray_ok: bool = _try_respray() and car.paint_color != paint_before and player.cash == cash_before_respray - RESPRAY_PRICE and wanted_stars == 0
				respray_ok = respray_ok and hud.respray_marker_shown() and hud.respray_marker_pos().distance_to(RESPRAY_ANCHOR) <= 95.0
				car.global_transform = car_tf_before
				car.linear_velocity = Vector3.ZERO
				car.set_paint(paint_before)
				# Save/load round-trip into the test save file.
				player.health = 50.0
				_save_game(true)
				player.health = 99.0
				player.change_cash(-500)
				var save_load_ok: bool = _load_game(true) and is_equal_approx(player.health, 50.0) and player.cash == cash_before_respray - RESPRAY_PRICE
				car.global_transform = car_tf_before
				car.linear_velocity = Vector3.ZERO
				car.set_paint(paint_before)
				_apply_quality(false)
				var high_ok: bool = sun.shadow_enabled and world_environment.environment.glow_enabled and _post_rect.visible and traffic.max_cars == TrafficManager.MAX_CARS and people.max_civilians == PedestrianManager.MAX_CIVILIANS and chunk_manager.build_radius > 700.0 and hud.quality_label == "HIGH" and not weather_effects.quality_low() and not WorldMaterials.low_detail() and not hud.fps_text().is_empty()
				var quality_ok: bool = low_ok and balanced_ok and high_ok and trim_ok and respray_ok and save_load_ok
				var block_ok: bool = _selftest_roadblock()
				var door_ok: bool = car.has_method("open_door") and is_equal_approx(car.door_open_amount(), 0.0)
				var steal_ok: bool = traffic.has_method("steal_candidate") and police.has_method("steal_candidate") and traffic.max_cars > 0
				# Parks: raised kerb at the edge, grass inside and solid tree trunks.
				var offroad_ok: bool = _selftest_offroad()
				# Right stick look: push the stick, let go, and the view eases back
				# to the centre behind Liam.
				var recentre_ok: bool = _selftest_look_recentre()
				# Rolling backwards: the brake slows the roll instead of selecting R,
				# and the accelerator in R pulls forward at once to brake the roll.
				var rollback_ok: bool = _selftest_rollback()
				# Automatic gearbox: one-step kickdown under the redline and no
				# shift hunting at part throttle.
				var gearbox_ok: bool = _selftest_gearbox()
				# Crash effects: floor scrapes throw sparks, off-centre hits spin.
				var crash_fx_ok: bool = _selftest_crash_fx()
				# Graphics pass: runtime noise atlas, street lamp glow layer, car
				# contact shadow, skid marks, soft smoke and the glow trim.
				var graphics_ok: bool = _selftest_graphics()
				var new_ok: bool = wheel_ok and unarmed_ok and rearm_ok and help_hidden_ok and map_close_ok and touch_ok and radio_ok and map_ctrl_ok and home_ok and shops_ok and enter_ok and heat_ok and quality_ok and door_ok and steal_ok and offroad_ok and recentre_ok and rollback_ok and gearbox_ok and crash_fx_ok and graphics_ok and block_ok
				var balloon_ok: bool = _balloon != null
				if balloon_ok:
					var bp_before: Vector3 = _balloon.position
					_update_balloon(1.0)
					balloon_ok = _balloon.position.distance_squared_to(bp_before) > 0.01
				var pigeon_ok: bool = _pigeons.size() >= 6
				if pigeon_ok:
					var pnode0: Node3D = (_pigeons[0] as Dictionary)["node"] as Node3D
					var phome0: Vector3 = pnode0.position
					_scatter_pigeons()
					_update_pigeons(0.3)
					pigeon_ok = pnode0.position.distance_squared_to(phome0) > 0.02
					for bird_v: Variant in _pigeons:
						var bird_d: Dictionary = bird_v as Dictionary
						bird_d["mode"] = 0
						bird_d["mode_t"] = 0.0
						var bnode: Node3D = bird_d["node"] as Node3D
						bnode.position = bird_d["home"]
						bnode.rotation = Vector3.ZERO
				var fountain_ok: bool = _jets.size() >= 5
				if fountain_ok:
					var fnode0: MeshInstance3D = (_jets[0] as Dictionary)["node"] as MeshInstance3D
					var fsy0: float = fnode0.scale.y
					_update_fountain(0.9)
					fountain_ok = absf(fnode0.scale.y - fsy0) > 0.01
				var palm_ok: bool = _palm_crowns.size() >= 2
				if palm_ok:
					var pcrown0: Node3D = (_palm_crowns[0] as Dictionary)["node"] as Node3D
					var prz0: float = pcrown0.rotation.z
					var prx0: float = pcrown0.rotation.x
					_update_palms(2.3)
					palm_ok = absf(pcrown0.rotation.z - prz0) + absf(pcrown0.rotation.x - prx0) > 0.004
				var leaf_ok: bool = _leaves.size() >= 12
				if leaf_ok:
					var lnode0: MeshInstance3D = (_leaves[0] as Dictionary)["node"] as MeshInstance3D
					var lp0: Vector3 = lnode0.position
					_update_leaves(0.4)
					leaf_ok = lnode0.position.distance_to(lp0) > 0.05
				var devil_ok: bool = _devil != null
				if devil_ok:
					var dvp0: Vector3 = _devil.position
					for dv_step in range(10):
						_update_dust_devil(0.5)
					devil_ok = _devil.position.distance_to(dvp0) > 4.0
				var mote_ok: bool = _motes.size() >= 20
				if mote_ok:
					var mtnode0: MeshInstance3D = (_motes[0] as Dictionary)["node"] as MeshInstance3D
					var mtp0: Vector3 = mtnode0.position
					_update_motes(1.5)
					mote_ok = mtnode0.position.distance_to(mtp0) > 0.3
				var plane_ok: bool = _seaplane != null
				if plane_ok:
					var spp0: Vector3 = _seaplane.position
					_update_seaplane(12.0)
					plane_ok = _seaplane.position.distance_to(spp0) > 60.0
				var statue_ok: bool = _statue_head != null
				if statue_ok:
					var shy0: float = _statue_head.rotation.y
					_update_statue(5.0)
					statue_ok = absf(_statue_head.rotation.y - shy0) > 0.05
				var playground_ok: bool = _swings.size() >= 2 and _roundabout != null
				if playground_ok:
					var spiv0: Node3D = (_swings[0] as Dictionary)["node"] as Node3D
					var srx0: float = spiv0.rotation.x
					_update_playground(0.9)
					playground_ok = absf(spiv0.rotation.x - srx0) > 0.05
				var flykite_ok: bool = _kite != null and _kite_string != null
				if flykite_ok:
					var kp_old: Vector3 = _kite.position
					_update_kite_flyer(2.5)
					flykite_ok = _kite.position.distance_to(kp_old) > 1.0
				var kayak_ok: bool = _kayak != null and _kayak_paddle != null
				if kayak_ok:
					var ykp0: Vector3 = _kayak.position
					var ykr0: float = _kayak_paddle.rotation.z
					_update_kayaker(6.0)
					kayak_ok = _kayak.position.distance_to(ykp0) > 8.0 and absf(_kayak_paddle.rotation.z - ykr0) > 0.05
				var cargo_ok: bool = _cargo != null
				if cargo_ok:
					var cgp0: Vector3 = _cargo.position
					_update_cargo_ship(20.0)
					cargo_ok = _cargo.position.distance_to(cgp0) > 100.0
				var whale_ok: bool = _whale != null and _whale_back != null
				if whale_ok:
					var wyn: float = _whale.position.y
					var wyf: float = wyn
					for wy_step in range(12):
						_update_whale(12.0)
						wyn = minf(wyn, _whale.position.y)
						wyf = maxf(wyf, _whale.position.y)
					whale_ok = wyf - wyn > 0.8
				var van_ok: bool = Sfx.stream("jingle") != null
				var stall_ok: bool = _stall_flags.size() >= 2
				if stall_ok:
					var sflag0: Node3D = _stall_flags[0]
					var sfy0: float = sflag0.rotation.y
					_update_market_stalls(0.7)
					stall_ok = absf(sflag0.rotation.y - sfy0) > 0.03
				var postbox_ok: bool = _postboxes >= 2
				var bike_ok: bool = _bikes >= 2
				var balloon2_ok: bool = _balloon2 != null
				if balloon2_ok:
					var b2p0: Vector3 = _balloon2.position
					_update_balloon2(30.0)
					balloon2_ok = _balloon2.position.distance_to(b2p0) > 150.0
				var gust_ok: bool = _gust_canopy != null
				if gust_ok:
					var gr_min: float = 99.0
					var gr_max: float = -99.0
					for gr_step in range(80):
						_update_gusty_umbrella(0.5)
						gr_min = minf(gr_min, _gust_canopy.rotation.x)
						gr_max = maxf(gr_max, _gust_canopy.rotation.x)
					gust_ok = gr_max - gr_min > 0.5
				var crab_ok: bool = _crabs.size() >= 2
				if crab_ok:
					var cbnode0: Node3D = (_crabs[0] as Dictionary)["node"] as Node3D
					# Force a dart now: the freeze/dart phase at test time is
					# whatever the wall-clock self-test happened to reach.
					var cb0d: Dictionary = _crabs[0] as Dictionary
					cb0d["darting"] = false
					cb0d["timer"] = 0.1
					cb0d["dart_t"] = 0.0
					var cbp0: Vector3 = cbnode0.position
					var cb_best: float = 0.0
					for cb_step in range(10):
						_update_crabs(0.5)
					cb_best = maxf(cb_best, cbnode0.position.distance_to(cbp0))
					crab_ok = cb_best > 0.4
				var dogwalk_ok: bool = _walker != null and _walker_dog != null
				if dogwalk_ok:
					var dwp0: Vector3 = _walker.position
					_update_dog_walker(6.0)
					dogwalk_ok = _walker.position.distance_to(dwp0) > 4.0 and _walker.position.distance_to(_walker_dog.position) < 10.0
				var lampglow_ok: bool = _lamp_glow != null and _lamp_glow_mat != null
				if lampglow_ok:
					var lgs0: float = _lamp_glow.scale.x
					_update_lighthouse(1.1)
					lampglow_ok = absf(_lamp_glow.scale.x - lgs0) > 0.005
				var wetpaint_ok: bool = car != null and is_instance_valid(car)
				if wetpaint_ok:
					var wp_saved: float = car.road_wetness
					car.road_wetness = 0.0
					car.refresh_wet_paint()
					var wp_r0: float = car.paint_roughness()
					car.road_wetness = 1.0
					car.refresh_wet_paint()
					var wp_r1: float = car.paint_roughness()
					car.road_wetness = wp_saved
					car.refresh_wet_paint()
					wetpaint_ok = wp_r0 > 0.0 and wp_r1 < wp_r0 - 0.05
				var ferrylight_ok: bool = _ferry_light_mats.size() >= 3
				var regatta_ok: bool = _regatta.size() >= 3
				if regatta_ok:
					var rgbnode0: Node3D = (_regatta[0] as Dictionary)["node"] as Node3D
					var rgbp0: Vector3 = rgbnode0.position
					_update_regatta(20.0)
					regatta_ok = rgbnode0.position.distance_to(rgbp0) > 80.0
				var windsock_ok: bool = _sock_pivot != null and _sock_cone != null
				if windsock_ok:
					var wdy0: float = _sock_pivot.rotation.y
					_update_windsock(3.0)
					windsock_ok = absf(_sock_pivot.rotation.y - wdy0) > 0.03
				var pelican_ok: bool = _pelican_heads.size() >= 2
				if pelican_ok:
					var plh0: float = ((_pelican_heads[0] as Dictionary)["node"] as Node3D).rotation.y
					var pl_range: float = 0.0
					var pl_prev: float = plh0
					for pl_step in range(6):
						_update_pelicans(0.9)
						var pl_now: float = ((_pelican_heads[0] as Dictionary)["node"] as Node3D).rotation.y
						pl_range = maxf(pl_range, absf(pl_now - pl_prev))
						pl_prev = pl_now
					pelican_ok = pl_range > 0.05
				var cottage_ok: bool = _cottage != null
				var cormorant_ok: bool = _cormorants.size() >= 1
				if cormorant_ok:
					var cwl0: Node3D = (_cormorants[0] as Dictionary)["wl"] as Node3D
					var cw_range: float = 0.0
					var cw_prev: float = cwl0.rotation.z
					for cw_step in range(10):
						_update_cormorants(1.3)
						cw_range = maxf(cw_range, absf(cwl0.rotation.z - cw_prev))
						cw_prev = cwl0.rotation.z
					cormorant_ok = cw_range > 0.03
				var clock_ok: bool = _clock_hour != null and _clock_min != null
				if clock_ok:
					var clk_saved: float = sky_controller.time_of_day
					var clk_h0: float = _clock_hour.rotation.z
					sky_controller.set_time(clk_saved + 3.0)
					_update_clock_post(0.0)
					var clk_h1: float = _clock_hour.rotation.z
					sky_controller.set_time(clk_saved)
					_update_clock_post(0.0)
					clock_ok = absf(clk_h1 - clk_h0) > 0.5
				var boardwalk_ok: bool = _boardwalk_planks >= 20 and _boardwalk_lamp_mat != null
				var shack_ok: bool = _shack_flag != null
				if shack_ok:
					var sf_min: float = _shack_flag.rotation.y
					var sf_max: float = _shack_flag.rotation.y
					for sf_step in range(7):
						_update_surf_shack(0.45)
						sf_min = minf(sf_min, _shack_flag.rotation.y)
						sf_max = maxf(sf_max, _shack_flag.rotation.y)
					shack_ok = sf_max - sf_min > 0.1
				var dive_ok: bool = false
				var twirl_ok: bool = false
				if people != null and not people._peds.is_empty():
					var dp0: Dictionary = people._peds[0] as Dictionary
					var dpos: Vector2 = dp0["pos"] as Vector2
					var dyaw: float = float(dp0["yaw"])
					var dfwd: Vector2 = Vector2(-sin(dyaw), -cos(dyaw))
					people._check_car_threat(dp0, dpos, dpos - dfwd * 12.0, dfwd * 20.0)
					dive_ok = bool(dp0.get("dive", false)) and float(dp0["dodge_speed"]) > 6.0
					dp0["state"] = "walk"
					dp0["dive"] = false
					dp0["timer"] = 0.0
					people._peds[0] = dp0
					if people._peds.size() > 1:
						var tp1: Dictionary = people._peds[1] as Dictionary
						var tnode: PedMesh = tp1["node"] as PedMesh
						if tnode != null and tnode.set_umbrella(true):
							tp1["twirl_t"] = 0.1
							var tw0: float = tnode._umbrella.rotation.y
							for tw_step in range(6):
								people._update_ped_umbrella(tp1, tnode, 0.05)
							twirl_ok = absf(tnode._umbrella.rotation.y - tw0) > 0.5
							tnode._umbrella.rotation.y = 0.0
							tnode.set_umbrella(false)
				var busqueue_ok: bool = false
				var cross_ok: bool = false
				var photo_ok: bool = false
				var zombie_ok: bool = false
				var kid_ok: bool = false
				var shelter_ok: bool = _shelter_up(0.9) and not _shelter_up(0.1) and _shelter_figs.size() >= 3
				if not _bus_peds.is_empty():
					var bmin: float = (_bus_peds[0] as Node3D).rotation.y
					var bmax: float = bmin
					for cr_step in range(10):
						_update_crowd(0.5)
						bmin = minf(bmin, (_bus_peds[0] as Node3D).rotation.y)
						bmax = maxf(bmax, (_bus_peds[0] as Node3D).rotation.y)
					busqueue_ok = _bus_peds.size() >= 3 and bmax - bmin > 0.02
				if _cross_peds.size() >= 2:
					var cmin: float = (_cross_peds[0] as Node3D).rotation.y
					var cmax: float = cmin
					for cr_step2 in range(12):
						_update_crowd(0.5)
						cmax = maxf(cmax, (_cross_peds[0] as Node3D).rotation.y)
						cmin = minf(cmin, (_cross_peds[0] as Node3D).rotation.y)
					cross_ok = cmax - cmin > 0.25
				if _photo_flash != null:
					var fmax: float = 0.0
					for ph_step in range(40):
						_update_crowd(0.18)
						fmax = maxf(fmax, _photo_flash.scale.x)
					photo_ok = fmax > 0.5
				if not _zombie.is_empty():
					var zn2: PedMesh = _zombie["node"] as PedMesh
					var zprev: Vector3 = zn2.global_position
					var zpath: float = 0.0
					for zb_step in range(12):
						_update_crowd(0.5)
						zpath += zn2.global_position.distance_to(zprev)
						zprev = zn2.global_position
					zombie_ok = zpath > 3.0
				if not _beach_pair.is_empty():
					var bn2: MeshInstance3D = _beach_pair["balloon"] as MeshInstance3D
					var kn2: PedMesh = _beach_pair["kid"] as PedMesh
					var bxmin: float = bn2.global_position.x
					var bxmax: float = bxmin
					var bzmin: float = bn2.global_position.z
					var bzmax: float = bzmin
					for kd_step in range(12):
						_update_crowd(0.5)
						bxmin = minf(bxmin, bn2.global_position.x)
						bxmax = maxf(bxmax, bn2.global_position.x)
						bzmin = minf(bzmin, bn2.global_position.z)
						bzmax = maxf(bzmax, bn2.global_position.z)
					kid_ok = (bxmax - bxmin) + (bzmax - bzmin) > 0.3 and kn2.scale.y < 0.75
				var foodqueue_ok: bool = _food_peds.size() >= 3
				var temper_ok: bool = traffic != null and traffic._temper_pick(0.1) == 0 and traffic._temper_pick(0.5) == 1 and traffic._temper_pick(0.95) == 2 and traffic._temper_speed(0) < traffic._temper_speed(1) and traffic._temper_speed(2) > traffic._temper_speed(1)
				var rush_ok: bool = traffic != null and traffic._rush_factor(8.0) > 1.2 and traffic._rush_factor(17.5) > 1.2 and traffic._rush_factor(12.0) < 1.05 and traffic._rush_factor(3.0) < 1.05
				var overtake_ok: bool = traffic != null and traffic._overtake_wanted(2, 11.0, 3.0, 5.0, false, false, 0.0) and not traffic._overtake_wanted(0, 11.0, 3.0, 5.0, false, false, 0.0) and not traffic._overtake_wanted(2, 11.0, 3.0, 5.0, true, false, 0.0) and not traffic._overtake_wanted(2, 11.0, 3.0, 5.0, false, true, 0.0) and not traffic._overtake_wanted(1, 10.0, 9.0, 5.0, false, false, 0.0) and traffic._overtake_wanted(1, 10.0, 2.0, 5.0, false, false, 0.0)
				var wetlive_ok: bool = traffic != null and traffic._wet_speed_factor(0.0) > 0.99 and traffic._wet_speed_factor(1.0) < 0.85 and traffic._wet_speed_factor(0.5) > traffic._wet_speed_factor(1.0)
				var driftsmoke_ok: bool = false
				var backfire_ok: bool = false
				var furniture_ok: bool = false
				if car != null:
					var ds_hand: bool = car.handbrake
					var ds_thr: float = car.throttle
					var ds_spd: float = car.speed_mps
					var ds_gear: int = car.gear
					car.handbrake = true
					car.speed_mps = 15.0
					car.throttle = 0.0
					car._drift_puff_total = 0
					for ds_step in range(6):
						car._update_car_dressing(0.1)
					driftsmoke_ok = car._drift_puff_total > 2
					car.handbrake = false
					car.throttle = 0.9
					car.speed_mps = 0.0
					car._dress_gear = 1
					car.gear = 2
					car._backfire_total = 0
					car._update_car_dressing(0.1)
					backfire_ok = car._backfire_total > 0
					car.handbrake = ds_hand
					car.throttle = ds_thr
					car.speed_mps = ds_spd
					car.gear = ds_gear
					car._dress_gear = ds_gear
					car.respawn()
				furniture_ok = _furniture_count >= 40 and _crossing_count >= 8
				var beam_ok: bool = false
				var glare_ok: bool = false
				if car != null:
					beam_ok = car._beam_mat != null and car._beam_left != null and car._beam_right != null and car._beam_alpha(true, 0.0) > 0.03 and car._beam_alpha(true, 1.0) > car._beam_alpha(true, 0.0) and car._beam_alpha(false, 1.0) < 0.001
				glare_ok = _sun_glare != null and _sun_glare_strength(1.0, 0.5) > 0.2 and _sun_glare_strength(0.0, 0.5) < 0.001 and _sun_glare_strength(1.0, -0.2) < 0.001
				var bundles_ok: bool = _bundles_total >= 20
				var bundlecol_ok: bool = false
				var ramps_ok: bool = _ramps.size() >= 3
				if bundles_ok and not _bundles.is_empty():
					var got0: int = _collect_bundle_at(_bundles[0]["pos"] as Vector3)
					bundlecol_ok = got0 == 150 and bool(_bundles[0]["taken"])
				var shopfront_ok: bool = _shopfront_count >= 6
				var npcfx_ok: bool = false
				var npcsmoke_ok: bool = false
				if traffic != null and not traffic._cars.is_empty():
					var te0: Dictionary = traffic._cars[0] as Dictionary
					var tb0: RigidBody3D = te0["body"] as RigidBody3D
					if tb0 != null and is_instance_valid(tb0):
						traffic._traffic_hit_fx(te0, tb0.global_position + Vector3(0.0, 0.8, 0.0), 14.0)
						var saw_shard2: bool = false
						for shx: Dictionary in traffic._shard_pool:
							var shn: Node3D = shx["node"] as Node3D
							if shn != null and shn.visible:
								saw_shard2 = true
								break
						npcfx_ok = saw_shard2 and float(te0.get("dmg", 0.0)) > 0.3 and absf(float(te0.get("dmg_lean", 0.0))) > 0.005
						traffic._update_traffic_fx(0.05)
						var saw_puff2: bool = false
						for pvx: Dictionary in traffic._puff_pool:
							var pvn: Node3D = pvx["node"] as Node3D
							if pvn != null and pvn.visible:
								saw_puff2 = true
								break
						npcsmoke_ok = saw_puff2
				var gunpanic_ok: bool = false
				var brakeheat_ok: bool = false
				if people != null and not people._peds.is_empty():
					var gp0: Dictionary = people._peds[0] as Dictionary
					var gnode0: Node3D = gp0["node"] as Node3D
					if gnode0 != null and String(gp0.get("kind", "civilian")) != "cop":
						var gstate0: String = String(gp0["state"])
						gp0["state"] = "walk"
						people._peds[0] = gp0
						people.alert_gunfire(gnode0.global_position, 27.0, false)
						var gp1: Dictionary = people._peds[0] as Dictionary
						gunpanic_ok = String(gp1["state"]) == "dodge" or String(gp1["state"]) == "handsup"
						gp1["state"] = gstate0
						gp1["dive"] = false
						people._peds[0] = gp1
				if car != null and car._disc_mat != null:
					var bh_brk: float = car.brake_input
					var bh_spd: float = car.speed_mps
					car.brake_input = 1.0
					car.speed_mps = 22.0
					car._brake_heat = 0.0
					for bh_step in range(8):
						car._update_car_dressing(0.25)
					var bh_hot: bool = car._brake_heat > 0.25
					car.brake_input = 0.0
					for bh_step2 in range(10):
						car._update_car_dressing(0.25)
					brakeheat_ok = bh_hot and car._brake_heat < 0.35
					car.brake_input = bh_brk
					car.speed_mps = bh_spd
					car._brake_heat = 0.0
					car.respawn()
				var cafe_ok: bool = _cafe_figs.size() >= 6
				var driftcam_ok: bool = false
				var driftamt_ok: bool = false
				if car != null:
					var dc_vel_save: Vector3 = car.linear_velocity
					var dc_spd_save: float = car.speed_mps
					car.speed_mps = 15.0
					car.linear_velocity = car.global_transform.basis.x * 7.0
					car._drift_amount = 0.0
					for dc_step in range(3):
						car._update_car_dressing(0.3)
					driftamt_ok = car._drift_amount > 0.3
					car.linear_velocity = dc_vel_save
					car.speed_mps = dc_spd_save
					car._drift_amount = 0.0
					car.respawn()
				if camera_rig != null:
					camera_rig._drift_pull = 0.0
					car._drift_amount = 1.0
					for dc_step2 in range(4):
						camera_rig._tick_kick(0.25)
					var dc_hot: bool = camera_rig._drift_pull > 0.5
					car._drift_amount = 0.0
					for dc_step3 in range(8):
						camera_rig._tick_kick(0.25)
					driftcam_ok = dc_hot and camera_rig._drift_pull < 0.3
					car.respawn()
				var paintpat_ok: bool = false
				var festoon_ok: bool = _festoon_count >= 40
				if car != null:
					var pp_save: int = car.paint_style
					var pp_r0: float = car.paint_roughness()
					var pp_name: String = car.cycle_paint_style()
					var pp_r1: float = car.paint_roughness()
					paintpat_ok = car.paint_style != pp_save and pp_name.length() > 0 and absf(pp_r1 - pp_r0) > 0.03
					car.set_paint_style(pp_save)
					car.respawn()
				var tramlamp_ok: bool = false
				var ripple_ok: bool = false
				if trams != null and not trams._trams.is_empty():
					var tt0: Dictionary = trams._trams[0] as Dictionary
					var tb9: RigidBody3D = tt0["body"] as RigidBody3D
					if tb9 != null and is_instance_valid(tb9):
						tramlamp_ok = tb9.get_node_or_null("HeadLampFront") != null and tb9.get_node_or_null("TailLampRear") != null
				if sky_controller != null:
					var rain_save: float = sky_controller.rain_amount
					sky_controller.rain_amount = 0.9
					_update_rain_ripples(0.3)
					var ripple_seen: int = 0
					for rpx: Dictionary in _ripples:
						var rpn: Node3D = rpx["node"] as Node3D
						if rpn != null and rpn.visible:
							ripple_seen += 1
					ripple_ok = ripple_seen >= 8
					sky_controller.rain_amount = rain_save
				var site_ok: bool = get_node_or_null("ConstructionSite") != null
				var delivery_ok: bool = false
				if traffic != null:
					for de: Dictionary in traffic._cars:
						if bool(de.get("hazards", false)):
							delivery_ok = true
							break
				var flashlight_ok: bool = false
				var flame_ok: bool = false
				var brakedust_ok: bool = false
				if player != null:
					var fl_before: bool = player.flashlight_on
					var fl_now: bool = player.toggle_flashlight()
					flashlight_ok = fl_now == (not fl_before) and player._flashlight != null and (player._flashlight.light_energy > 1.0) == fl_now
					if player.flashlight_on != fl_before:
						player.toggle_flashlight()
				if car != null:
					var bd_brk: float = car.brake_input
					var bd_spd: float = car.speed_mps
					var bd_thr: float = car.throttle
					car.handbrake = false
					car.wheelspin = 0.0
					car.brake_input = 1.0
					car.speed_mps = 20.0
					car.throttle = 0.0
					car._drift_puff_total = 0
					car._drift_smoke_t = 0.0
					for bd_step in range(4):
						car._update_car_dressing(0.1)
					brakedust_ok = car._drift_puff_total > 2
					car.brake_input = 0.0
					car.throttle = 0.9
					car.speed_mps = 0.0
					car.wheelspin = 0.0
					car._dress_gear = 1
					car.gear = 3
					car._flame_t = 0.0
					car._update_car_dressing(0.05)
					flame_ok = car._flame_t > 0.0 and not car._flames.is_empty()
					car.brake_input = bd_brk
					car.speed_mps = bd_spd
					car.throttle = bd_thr
					car.gear = 1
					car._dress_gear = 1
					car.respawn()
				var limiter_ok: bool = false
				var brakepool_ok: bool = false
				var works_ok: bool = get_node_or_null("Roadworks") != null
				if car != null:
					var lm_thr: float = car.throttle
					var lm_rpm: float = car.rpm
					car.throttle = 1.0
					car.rpm = 99999.0
					car._flame_t = 0.0
					car._update_car_dressing(0.5)
					limiter_ok = car._flame_t > 0.0
					car.throttle = lm_thr
					car.rpm = lm_rpm
					var bp_brk: bool = car.braking
					car.braking = true
					car._update_lamps(0.5)
					brakepool_ok = car._brake_pool_mat != null and car._brake_pool_mat.albedo_color.a > 0.08
					car.braking = bp_brk
					car._update_lamps(0.5)
				if works_ok:
					_update_roadworks(0.4)
					works_ok = _works_beacon_mat != null and _works_beacon_mat.albedo_color.r > 0.5
				car.respawn()
				var cyclist_ok: bool = _cyclists.size() >= 3
				var cycmove_ok: bool = false
				var wrongway_ok: bool = false
				if cyclist_ok:
					var cy0: Dictionary = _cyclists[0] as Dictionary
					var cyn0: Node3D = cy0["node"] as Node3D
					if cyn0 != null:
						var cy_p0: Vector3 = cyn0.global_position
						for cy_step in range(3):
							_update_cyclists(1.0)
						cycmove_ok = cyn0.global_position.distance_to(cy_p0) > 2.0
				wrongway_ok = _wrong_way_check(3.0, 10.0, false) and not _wrong_way_check(-3.0, 10.0, false) and _wrong_way_check(0.0, -8.0, true) and not _wrong_way_check(3.0, 2.0, false)
				var sweeper_ok: bool = false
				var photofilter_ok: bool = false
				if traffic != null:
					var sw_body: RigidBody3D = traffic._build_car(Color(0.30, 0.55, 0.28), 11)
					sweeper_ok = sw_body != null and sw_body.get_node_or_null("Brush") != null and sw_body.has_meta("beacon_l_mat")
					if sw_body != null:
						sw_body.free()
				if sky_controller != null and sky_controller.environment != null:
					_apply_photo_filter(2)
					photofilter_ok = sky_controller.environment.adjustment_enabled and sky_controller.environment.adjustment_saturation < 0.01 and _photo_filter == 2
					_apply_photo_filter(0)
					photofilter_ok = photofilter_ok and not sky_controller.environment.adjustment_enabled
				var taxi_ok: bool = false
				var jetty_ok: bool = get_node_or_null("Jetty") != null and _jetty_figs.size() >= 2
				var swimmer_ok: bool = _swimmers.size() >= 3
				var swimove_ok: bool = false
				if traffic != null:
					var taxi_body: RigidBody3D = traffic._build_car(Color(0.93, 0.72, 0.14), 7)
					taxi_ok = taxi_body != null and taxi_body.has_meta("taxi_sign_mat") and taxi_body.get_node_or_null("TaxiSign") != null
					if taxi_body != null:
						taxi_body.free()
				if swimmer_ok:
					var sw0: Dictionary = _swimmers[0] as Dictionary
					var swn0: Node3D = sw0["node"] as Node3D
					var swp0: Vector3 = swn0.global_position
					_update_swimmers(2.0)
					swimove_ok = swn0.global_position.distance_to(swp0) > 0.05
				var tower_ok: bool = _lifeguard_tower != null and get_node_or_null("LifeguardTower") != null
				var ute_ok: bool = false
				var dog_ok: bool = _dog_walkers.size() >= 2
				var dogmove_ok: bool = false
				if traffic != null:
					var ute_body: RigidBody3D = traffic._build_car(Color(0.45, 0.50, 0.55), 12)
					ute_ok = ute_body != null and ute_body.has_meta("ute_tray")
					if ute_body != null:
						ute_body.free()
				if dog_ok:
					var dw0: Dictionary = _dog_walkers[0] as Dictionary
					var dwn0: Node3D = dw0["node"] as Node3D
					_place_dog_walker(dw0, _crowd_t)
					var dwp0: Vector3 = dwn0.global_position
					_update_dog_walkers(2.0)
					dogmove_ok = dwn0.global_position.distance_to(dwp0) > 0.5
				var skate_ok: bool = _skaters.size() >= 1
				var picnic_ok: bool = _picnic_root != null and get_node_or_null("Picnic") != null
				var pothole_ok: bool = _pothole_count >= 6
				var skatemove_ok: bool = false
				if skate_ok:
					var sk0: Dictionary = _skaters[0] as Dictionary
					var skn0: Node3D = sk0["node"] as Node3D
					_place_skater(sk0, _crowd_t)
					var skp0: Vector3 = skn0.global_position
					_update_skaters(1.0)
					skatemove_ok = skn0.global_position.distance_to(skp0) > 1.0
				var matpack_ok: bool = false
				var cb_test: ChunkBuilder = ChunkBuilder.new(WorldData)
				var bd_test: BuildingData = BuildingData.new()
				bd_test.setup(PackedVector2Array([Vector2(0.0, 0.0), Vector2(10.0, 0.0), Vector2(10.0, 10.0), Vector2(0.0, 10.0)]), 6.0, 1, -1, -1, 0, 3)
				var packed_col: Color = cb_test._wall_color(bd_test, 6.0, false)
				var packed_code: float = packed_col.a * 120.0
				matpack_ok = absf(packed_code - 23.0) < 0.6
				var sh_text: String = FileAccess.get_file_as_string("res://shaders/building.gdshader")
				matpack_ok = matpack_ok and sh_text.contains("mat_code") and sh_text.contains("downpipe") and sh_text.contains("is_metal_wall")
				var frontdetail_ok: bool = false
				var yarddetail_ok: bool = false
				var tried_fd: int = 0
				for bd_cand: BuildingData in WorldData.buildings:
					if (frontdetail_ok and yarddetail_ok) or tried_fd >= 8:
						break
					if (bd_cand.kind == 0 or bd_cand.kind == 1) and bd_cand.height <= 10.5 and bd_cand.center.distance_to(RESPRAY_ANCHOR) < 400.0:
						tried_fd += 1
						var cb_fd: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_fd._build_building(bd_cand, Rect2(bd_cand.center - Vector2(80.0, 80.0), Vector2(160.0, 160.0)))
						frontdetail_ok = frontdetail_ok or cb_fd.front_detail_count >= 2
						yarddetail_ok = yarddetail_ok or (cb_fd.fence_count > 0 and cb_fd.yard_count > 0)
				var solar_ok: bool = false
				var cb_sol: ChunkBuilder = ChunkBuilder.new(WorldData)
				for s_try in range(20):
					if solar_ok:
						break
					cb_sol._hip_roof(Vector2.RIGHT, Vector2(0.0, 1.0), 0.0, 12.0, 0.0, 8.0, 3.0, Color(0.7, 0.6, 0.5), Vector2(-1.0, 0.0), Vector2(float(s_try) * 37.0, float(s_try) * 91.0), true)
					solar_ok = cb_sol.solar_count > 0
				var realism2_ok: bool = solar_ok and FileAccess.get_file_as_string("res://shaders/building.gdshader").contains("Graffiti")
				var aptdock_ok: bool = false
				var cb_ad: ChunkBuilder = ChunkBuilder.new(WorldData)
				var apt_pts: PackedVector2Array = PackedVector2Array()
				for apt_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
					apt_pts.append(RESPRAY_ANCHOR + apt_p)
				var bd_apt: BuildingData = BuildingData.new()
				bd_apt.setup(apt_pts, 14.0, 1, -1, -1, 0, 2)
				cb_ad._build_building(bd_apt, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				var apt_ok2: bool = cb_ad.balcony_count > 0
				var dock_ok2: bool = false
				for dock_off: Vector2 in [Vector2.ZERO, Vector2(40.0, 0.0), Vector2(0.0, 40.0), Vector2(-40.0, 0.0)]:
					if dock_ok2:
						break
					var dw_pts: PackedVector2Array = PackedVector2Array()
					for dw_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						dw_pts.append(RESPRAY_ANCHOR + dock_off + dw_p)
					var bd_dw: BuildingData = BuildingData.new()
					bd_dw.setup(dw_pts, 6.0, 2, -1, -1, 0, 4)
					var cb_dw: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_dw._build_building(bd_dw, Rect2(RESPRAY_ANCHOR + dock_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					dock_ok2 = cb_dw.dock_count > 0
				aptdock_ok = apt_ok2 and dock_ok2
				var b30_ok: bool = false
				var terr_ok2: bool = false
				var rear_ok3: bool = false
				var fire_ok2: bool = false
				for b30_off: Vector2 in [Vector2.ZERO, Vector2(45.0, 0.0), Vector2(0.0, 45.0), Vector2(-45.0, 0.0), Vector2(0.0, -45.0), Vector2(60.0, 60.0), Vector2(-60.0, 40.0), Vector2(30.0, -70.0)]:
					if terr_ok2 and rear_ok3 and fire_ok2:
						break
					var h_pts: PackedVector2Array = PackedVector2Array()
					for h_p: Vector2 in [Vector2(-6.0, -4.5), Vector2(6.0, -4.5), Vector2(6.0, 4.5), Vector2(-6.0, 4.5)]:
						h_pts.append(RESPRAY_ANCHOR + b30_off + h_p)
					var bd_h30: BuildingData = BuildingData.new()
					bd_h30.setup(h_pts, 6.5, 1, -1, -1, 2, 1)
					var cb_h30: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_h30._build_building(bd_h30, Rect2(RESPRAY_ANCHOR + b30_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					terr_ok2 = terr_ok2 or cb_h30.terrace_count > 0
					rear_ok3 = rear_ok3 or cb_h30.reargarage_count > 0
					var w_pts: PackedVector2Array = PackedVector2Array()
					for w_p: Vector2 in [Vector2(-8.0, -5.0), Vector2(8.0, -5.0), Vector2(8.0, 5.0), Vector2(-8.0, 5.0)]:
						w_pts.append(RESPRAY_ANCHOR + b30_off + w_p)
					var bd_w30: BuildingData = BuildingData.new()
					bd_w30.setup(w_pts, 11.0, 2, -1, -1, 1, 4)
					var cb_w30: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_w30._build_building(bd_w30, Rect2(RESPRAY_ANCHOR + b30_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					fire_ok2 = fire_ok2 or cb_w30.fireesc_count > 0
				b30_ok = terr_ok2 and rear_ok3 and fire_ok2
				var b31_ok: bool = false
				var ver_ok2: bool = false
				var gar_ok2: bool = false
				var play_ok2: bool = false
				for b31_off: Vector2 in [Vector2.ZERO, Vector2(45.0, 0.0), Vector2(0.0, 45.0), Vector2(-45.0, 0.0), Vector2(0.0, -45.0), Vector2(60.0, 60.0), Vector2(-60.0, 40.0), Vector2(30.0, -70.0)]:
					if ver_ok2 and gar_ok2 and play_ok2:
						break
					var v_pts: PackedVector2Array = PackedVector2Array()
					for v_p: Vector2 in [Vector2(-6.0, -4.5), Vector2(6.0, -4.5), Vector2(6.0, 4.5), Vector2(-6.0, 4.5)]:
						v_pts.append(RESPRAY_ANCHOR + b31_off + v_p)
					var bd_v31: BuildingData = BuildingData.new()
					bd_v31.setup(v_pts, 4.6, 1, -1, -1, 2, 3)
					var cb_v31: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_v31._build_building(bd_v31, Rect2(RESPRAY_ANCHOR + b31_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					ver_ok2 = ver_ok2 or cb_v31.veranda_count > 0
					gar_ok2 = gar_ok2 or cb_v31.garden_count > 0
					play_ok2 = play_ok2 or cb_v31.play_count > 0
				b31_ok = ver_ok2 and gar_ok2 and play_ok2
				var jogger_ok: bool = _joggers.size() >= 1
				var jogmove_ok: bool = false
				var surfer_ok: bool = not _surfer_walker.is_empty()
				var surfermove_ok: bool = false
				if jogger_ok:
					var jg0: Dictionary = _joggers[0] as Dictionary
					var jgn0: Node3D = jg0["node"] as Node3D
					_place_jogger(jg0, _crowd_t)
					var jgp0: Vector3 = jgn0.global_position
					_update_joggers(1.5)
					jogmove_ok = jgn0.global_position.distance_to(jgp0) > 2.0
				if surfer_ok:
					_update_surfer_walker(0.5)
					var swn1: Node3D = _surfer_walker["node"] as Node3D
					var swp1: Vector3 = swn1.global_position
					_update_surfer_walker(4.0)
					surfermove_ok = swn1.global_position.distance_to(swp1) > 0.5
				var b33_ok: bool = false
				var aframe_ok2: bool = false
				var tank_ok2: bool = false
				for b33_off: Vector2 in [Vector2.ZERO, Vector2(45.0, 0.0), Vector2(0.0, 45.0), Vector2(-45.0, 0.0), Vector2(0.0, -45.0), Vector2(60.0, 60.0), Vector2(-60.0, 40.0), Vector2(30.0, -70.0)]:
					if aframe_ok2 and tank_ok2:
						break
					var s_pts: PackedVector2Array = PackedVector2Array()
					for s_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						s_pts.append(RESPRAY_ANCHOR + b33_off + s_p)
					var bd_s33: BuildingData = BuildingData.new()
					bd_s33.setup(s_pts, 7.0, 3, -1, -1, 1, 2)
					var cb_s33: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_s33._build_building(bd_s33, Rect2(RESPRAY_ANCHOR + b33_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					aframe_ok2 = aframe_ok2 or cb_s33.aframe_count > 0
					var t_pts: PackedVector2Array = PackedVector2Array()
					for t_p: Vector2 in [Vector2(-6.0, -4.5), Vector2(6.0, -4.5), Vector2(6.0, 4.5), Vector2(-6.0, 4.5)]:
						t_pts.append(RESPRAY_ANCHOR + b33_off + t_p)
					var bd_t33: BuildingData = BuildingData.new()
					bd_t33.setup(t_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_t33: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_t33._build_building(bd_t33, Rect2(RESPRAY_ANCHOR + b33_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					tank_ok2 = tank_ok2 or cb_t33.tank_count > 0
				b33_ok = aframe_ok2 and tank_ok2
				var pram_ok: bool = not _pram_walker.is_empty()
				var prammove_ok: bool = false
				var chair_ok: bool = not _wheelchair.is_empty()
				var chairmove_ok: bool = false
				if pram_ok:
					_place_pram_walker(_crowd_t)
					var prn0: Node3D = _pram_walker["node"] as Node3D
					var prp0: Vector3 = prn0.global_position
					_update_pram_walker(2.0)
					prammove_ok = prn0.global_position.distance_to(prp0) > 1.0
				if chair_ok:
					_place_wheelchair(_crowd_t)
					var whn0: Node3D = _wheelchair["node"] as Node3D
					var whp0: Vector3 = whn0.global_position
					_update_wheelchair(2.0)
					chairmove_ok = whn0.global_position.distance_to(whp0) > 1.0
				var b35_ok: bool = false
				var dorm_ok2: bool = false
				var gut_ok2: bool = false
				for b35_off: Vector2 in [Vector2.ZERO, Vector2(45.0, 0.0), Vector2(0.0, 45.0), Vector2(-45.0, 0.0), Vector2(0.0, -45.0), Vector2(60.0, 60.0), Vector2(-60.0, 40.0), Vector2(30.0, -70.0)]:
					if dorm_ok2 and gut_ok2:
						break
					var d_pts: PackedVector2Array = PackedVector2Array()
					for d_p: Vector2 in [Vector2(-6.0, -4.5), Vector2(6.0, -4.5), Vector2(6.0, 4.5), Vector2(-6.0, 4.5)]:
						d_pts.append(RESPRAY_ANCHOR + b35_off + d_p)
					var bd_d35: BuildingData = BuildingData.new()
					bd_d35.setup(d_pts, 6.5, 1, -1, -1, 2, 1)
					var cb_d35: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_d35._build_building(bd_d35, Rect2(RESPRAY_ANCHOR + b35_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					dorm_ok2 = dorm_ok2 or cb_d35.dormer_count > 0
					gut_ok2 = gut_ok2 or cb_d35.gutter_count > 0
				b35_ok = dorm_ok2 and gut_ok2
				var banner_ok: bool = _banners.size() >= 3
				var roofload_ok: bool = false
				if traffic != null:
					for rl_try in range(30):
						if roofload_ok:
							break
						var rl_body: RigidBody3D = traffic._build_car(Color(0.45, 0.50, 0.55), rl_try % 4)
						roofload_ok = rl_body != null and rl_body.has_meta("roof_load")
						if rl_body != null:
							rl_body.free()
				var b37_ok: bool = false
				var carp_ok2: bool = false
				var perg_ok2: bool = false
				var shed_ok2: bool = false
				var b37_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx37 in range(-3, 4):
					for gy37 in range(-3, 4):
						if gx37 != 0 or gy37 != 0:
							b37_offsets.append(Vector2(float(gx37) * 53.0, float(gy37) * 53.0))
				for b37_off: Vector2 in b37_offsets:
					if carp_ok2 and perg_ok2 and shed_ok2:
						break
					var c_pts: PackedVector2Array = PackedVector2Array()
					for c_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						c_pts.append(RESPRAY_ANCHOR + b37_off + c_p)
					var bd_c37: BuildingData = BuildingData.new()
					bd_c37.setup(c_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_c37: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_c37._build_building(bd_c37, Rect2(RESPRAY_ANCHOR + b37_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					carp_ok2 = carp_ok2 or cb_c37.carport_count > 0
					perg_ok2 = perg_ok2 or cb_c37.pergola_count > 0
					shed_ok2 = shed_ok2 or cb_c37.shed_count > 0
				b37_ok = carp_ok2 and perg_ok2 and shed_ok2
				var blade_ok: bool = not _rollerblader.is_empty()
				var blademove_ok: bool = false
				var scooter_ok2: bool = not _scooter_rider.is_empty()
				var scootermove_ok: bool = false
				var utecanopy_ok: bool = false
				if blade_ok:
					_place_rollerblader(_crowd_t)
					var bln0: Node3D = _rollerblader["node"] as Node3D
					var blp0: Vector3 = bln0.global_position
					_update_rollerblader(1.5)
					blademove_ok = bln0.global_position.distance_to(blp0) > 3.0
				if scooter_ok2:
					_place_scooter_rider(_crowd_t)
					var scn0: Node3D = _scooter_rider["node"] as Node3D
					var scp0: Vector3 = scn0.global_position
					_update_scooter_rider(1.5)
					scootermove_ok = scn0.global_position.distance_to(scp0) > 3.0
				if traffic != null:
					for uc_try in range(14):
						if utecanopy_ok:
							break
						var uc_body: RigidBody3D = traffic._build_car(Color(0.45, 0.50, 0.55), 12)
						utecanopy_ok = uc_body != null and uc_body.has_meta("ute_canopy")
						if uc_body != null:
							uc_body.free()
				var flag_ok2: bool = false
				for flag_off: Vector2 in [Vector2.ZERO, Vector2(45.0, 0.0), Vector2(0.0, 45.0), Vector2(-45.0, 0.0), Vector2(0.0, -45.0), Vector2(60.0, 60.0), Vector2(-60.0, 40.0), Vector2(30.0, -70.0), Vector2(80.0, -30.0), Vector2(-30.0, -80.0)]:
					if flag_ok2:
						break
					var f_pts: PackedVector2Array = PackedVector2Array()
					for f_p: Vector2 in [Vector2(-8.0, -6.0), Vector2(8.0, -6.0), Vector2(8.0, 6.0), Vector2(-8.0, 6.0)]:
						f_pts.append(RESPRAY_ANCHOR + flag_off + f_p)
					var bd_f39: BuildingData = BuildingData.new()
					bd_f39.setup(f_pts, 8.0, 4, -1, -1, 1, 2)
					var cb_f39: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_f39._build_building(bd_f39, Rect2(RESPRAY_ANCHOR + flag_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					flag_ok2 = cb_f39.flag_count > 0
				var tradie_ok: bool = not _tradie.is_empty()
				var tradiemove_ok: bool = false
				var tourist_ok: bool = _tourists.size() >= 2
				var touristsway_ok: bool = false
				if tradie_ok:
					_place_tradie(_crowd_t)
					var trn0: Node3D = _tradie["node"] as Node3D
					var trp0: Vector3 = trn0.global_position
					_update_tradie(2.0)
					tradiemove_ok = trn0.global_position.distance_to(trp0) > 1.5
				if tourist_ok:
					var ton0: Node3D = (_tourists[0] as Dictionary)["node"] as Node3D
					var toy0: float = ton0.rotation.y
					for tw_try in range(6):
						_update_tourists(0.8)
						if absf(wrapf(ton0.rotation.y - toy0, -PI, PI)) > 0.08:
							touristsway_ok = true
				var b41_ok: bool = false
				var awn_ok2: bool = false
				var dish_ok2: bool = false
				var b41_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx41 in range(-3, 4):
					for gy41 in range(-3, 4):
						if gx41 != 0 or gy41 != 0:
							b41_offsets.append(Vector2(float(gx41) * 53.0, float(gy41) * 53.0))
				for b41_off: Vector2 in b41_offsets:
					if awn_ok2 and dish_ok2:
						break
					var a_pts: PackedVector2Array = PackedVector2Array()
					for a_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						a_pts.append(RESPRAY_ANCHOR + b41_off + a_p)
					var bd_a41: BuildingData = BuildingData.new()
					bd_a41.setup(a_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_a41: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_a41._build_building(bd_a41, Rect2(RESPRAY_ANCHOR + b41_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					awn_ok2 = awn_ok2 or cb_a41.awn_count > 0
					var d_pts2: PackedVector2Array = PackedVector2Array()
					for d_p2: Vector2 in [Vector2(-8.0, -6.0), Vector2(8.0, -6.0), Vector2(8.0, 6.0), Vector2(-8.0, 6.0)]:
						d_pts2.append(RESPRAY_ANCHOR + b41_off + d_p2)
					var bd_d41: BuildingData = BuildingData.new()
					bd_d41.setup(d_pts2, 7.0, 3, -1, -1, 1, 2)
					var cb_d41: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_d41._build_building(bd_d41, Rect2(RESPRAY_ANCHOR + b41_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					dish_ok2 = dish_ok2 or cb_d41.dish_count > 0
				b41_ok = awn_ok2 and dish_ok2
				var deliv_ok2: bool = false
				for cyc_d: Dictionary in _cyclists:
					var cycn_d: Node3D = cyc_d["node"] as Node3D
					if cycn_d != null and cycn_d.has_meta("delivery"):
						deliv_ok2 = true
				var feedr_ok: bool = _feeder_root != null and _feeder_birds.size() >= 4
				var peck_ok3: bool = false
				if feedr_ok:
					var pbn0: Node3D = (_feeder_birds[0] as Dictionary)["node"] as Node3D
					var pbx0: float = pbn0.rotation.x
					for pk_try in range(4):
						_update_feeder(0.7)
						if absf(pbn0.rotation.x - pbx0) > 0.05:
							peck_ok3 = true
				var b43_ok: bool = false
				var saw_ok2: bool = false
				var spire_ok2: bool = false
				var saw_pts: PackedVector2Array = PackedVector2Array()
				for saw_p: Vector2 in [Vector2(-9.0, -6.0), Vector2(9.0, -6.0), Vector2(9.0, 6.0), Vector2(-9.0, 6.0)]:
					saw_pts.append(RESPRAY_ANCHOR + saw_p)
				var bd_saw: BuildingData = BuildingData.new()
				bd_saw.setup(saw_pts, 6.0, 1, -1, -1, 1, 1)
				bd_saw.roof_shape = 7
				var cb_saw: ChunkBuilder = ChunkBuilder.new(WorldData)
				cb_saw._build_building(bd_saw, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				saw_ok2 = cb_saw.saw_count > 0
				var sp_pts: PackedVector2Array = PackedVector2Array()
				for sp_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
					sp_pts.append(RESPRAY_ANCHOR + sp_p)
				var bd_sp: BuildingData = BuildingData.new()
				bd_sp.setup(sp_pts, 12.0, 4, -1, -1, 1, 2)
				bd_sp.roof_shape = 2
				var cb_sp: ChunkBuilder = ChunkBuilder.new(WorldData)
				cb_sp._build_building(bd_sp, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				spire_ok2 = cb_sp.spire_count > 0
				b43_ok = saw_ok2 and spire_ok2
				var b44_ok: bool = false
				var mansard_ok2: bool = false
				var bulk_ok2: bool = false
				var lean_ok2: bool = false
				var b44_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx44 in range(-3, 4):
					for gy44 in range(-3, 4):
						if gx44 != 0 or gy44 != 0:
							b44_offsets.append(Vector2(float(gx44) * 53.0, float(gy44) * 53.0))
				for b44_off: Vector2 in b44_offsets:
					if mansard_ok2 and bulk_ok2 and lean_ok2:
						break
					var m_pts: PackedVector2Array = PackedVector2Array()
					for m_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						m_pts.append(RESPRAY_ANCHOR + b44_off + m_p)
					var bd_m44: BuildingData = BuildingData.new()
					bd_m44.setup(m_pts, 12.0, 0, -1, -1, 0, 2)
					var cb_m44: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_m44._build_building(bd_m44, Rect2(RESPRAY_ANCHOR + b44_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					mansard_ok2 = mansard_ok2 or cb_m44.mansard_count > 0
					var bk_pts: PackedVector2Array = PackedVector2Array()
					for bk_p: Vector2 in [Vector2(-10.0, -7.5), Vector2(10.0, -7.5), Vector2(10.0, 7.5), Vector2(-10.0, 7.5)]:
						bk_pts.append(RESPRAY_ANCHOR + b44_off + bk_p)
					var bd_bk44: BuildingData = BuildingData.new()
					bd_bk44.setup(bk_pts, 7.0, 3, -1, -1, 0, 2)
					var cb_bk44: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_bk44._build_building(bd_bk44, Rect2(RESPRAY_ANCHOR + b44_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					bulk_ok2 = bulk_ok2 or cb_bk44.bulk_count > 0
					var ln_pts: PackedVector2Array = PackedVector2Array()
					for ln_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						ln_pts.append(RESPRAY_ANCHOR + b44_off + ln_p)
					var bd_ln44: BuildingData = BuildingData.new()
					bd_ln44.setup(ln_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_ln44: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_ln44._build_building(bd_ln44, Rect2(RESPRAY_ANCHOR + b44_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					lean_ok2 = lean_ok2 or cb_ln44.lean_count > 0
				b44_ok = mansard_ok2 and bulk_ok2 and lean_ok2
				var b45_ok: bool = false
				var skill_ok3: bool = false
				var pool_ok3: bool = false
				var b45_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx45 in range(-3, 4):
					for gy45 in range(-3, 4):
						if gx45 != 0 or gy45 != 0:
							b45_offsets.append(Vector2(float(gx45) * 53.0, float(gy45) * 53.0))
				for b45_off: Vector2 in b45_offsets:
					if skill_ok3 and pool_ok3:
						break
					var sk_pts: PackedVector2Array = PackedVector2Array()
					for sk_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						sk_pts.append(RESPRAY_ANCHOR + b45_off + sk_p)
					var bd_sk45: BuildingData = BuildingData.new()
					bd_sk45.setup(sk_pts, 5.0, 1, -1, -1, 6, 2)
					var cb_sk45: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_sk45._build_building(bd_sk45, Rect2(RESPRAY_ANCHOR + b45_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					skill_ok3 = skill_ok3 or cb_sk45.skill_count > 0
					var pl_pts: PackedVector2Array = PackedVector2Array()
					for pl_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						pl_pts.append(RESPRAY_ANCHOR + b45_off + pl_p)
					var bd_pl45: BuildingData = BuildingData.new()
					bd_pl45.setup(pl_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_pl45: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_pl45._build_building(bd_pl45, Rect2(RESPRAY_ANCHOR + b45_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					pool_ok3 = pool_ok3 or cb_pl45.pool_count > 0
				b45_ok = skill_ok3 and pool_ok3
				var b46_ok: bool = false
				var cone_ok3: bool = false
				var shopawn_ok3: bool = false
				var cn_pts: PackedVector2Array = PackedVector2Array()
				for cn_p: Vector2 in [Vector2(-3.5, -3.5), Vector2(3.5, -3.5), Vector2(3.5, 3.5), Vector2(-3.5, 3.5)]:
					cn_pts.append(RESPRAY_ANCHOR + cn_p)
				var bd_cn46: BuildingData = BuildingData.new()
				bd_cn46.setup(cn_pts, 5.0, 0, -1, -1, 7, 2)
				var cb_cn46: ChunkBuilder = ChunkBuilder.new(WorldData)
				cb_cn46._build_building(bd_cn46, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				cone_ok3 = cb_cn46.cone_count > 0
				var b46_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx46 in range(-3, 4):
					for gy46 in range(-3, 4):
						if gx46 != 0 or gy46 != 0:
							b46_offsets.append(Vector2(float(gx46) * 53.0, float(gy46) * 53.0))
				for b46_off: Vector2 in b46_offsets:
					if shopawn_ok3:
						break
					var sa_pts: PackedVector2Array = PackedVector2Array()
					for sa_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						sa_pts.append(RESPRAY_ANCHOR + b46_off + sa_p)
					var bd_sa46: BuildingData = BuildingData.new()
					bd_sa46.setup(sa_pts, 6.0, 3, -1, -1, 0, 2)
					var cb_sa46: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_sa46._build_building(bd_sa46, Rect2(RESPRAY_ANCHOR + b46_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					shopawn_ok3 = shopawn_ok3 or cb_sa46.shopawn_count > 0
				b46_ok = cone_ok3 and shopawn_ok3
				var b47_ok: bool = false
				var ridge_ok3: bool = false
				var fascia_ok3: bool = false
				var rg_pts: PackedVector2Array = PackedVector2Array()
				for rg_p: Vector2 in [Vector2(-6.5, -4.0), Vector2(6.5, -4.0), Vector2(6.5, 4.0), Vector2(-6.5, 4.0)]:
					rg_pts.append(RESPRAY_ANCHOR + rg_p)
				var bd_rg47: BuildingData = BuildingData.new()
				bd_rg47.setup(rg_pts, 4.6, 0, -1, -1, 2, 2)
				var cb_rg47: ChunkBuilder = ChunkBuilder.new(WorldData)
				cb_rg47._build_building(bd_rg47, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				ridge_ok3 = cb_rg47.ridge_count > 0
				fascia_ok3 = cb_rg47.fascia_count > 0
				b47_ok = ridge_ok3 and fascia_ok3
				var b48_ok: bool = false
				var gamb_ok3: bool = false
				var velux_ok3: bool = false
				var gm_pts: PackedVector2Array = PackedVector2Array()
				for gm_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
					gm_pts.append(RESPRAY_ANCHOR + gm_p)
				var bd_gm48: BuildingData = BuildingData.new()
				bd_gm48.setup(gm_pts, 5.0, 0, -1, -1, 5, 2)
				var cb_gm48: ChunkBuilder = ChunkBuilder.new(WorldData)
				cb_gm48._build_building(bd_gm48, Rect2(RESPRAY_ANCHOR - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
				gamb_ok3 = cb_gm48.gambrel_count > 0
				var b48_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx48 in range(-3, 4):
					for gy48 in range(-3, 4):
						if gx48 != 0 or gy48 != 0:
							b48_offsets.append(Vector2(float(gx48) * 53.0, float(gy48) * 53.0))
				for b48_off: Vector2 in b48_offsets:
					if velux_ok3:
						break
					var vx_pts: PackedVector2Array = PackedVector2Array()
					for vx_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						vx_pts.append(RESPRAY_ANCHOR + b48_off + vx_p)
					var bd_vx48: BuildingData = BuildingData.new()
					bd_vx48.setup(vx_pts, 4.6, 0, -1, -1, 2, 2)
					var cb_vx48: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_vx48._build_building(bd_vx48, Rect2(RESPRAY_ANCHOR + b48_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					velux_ok3 = velux_ok3 or cb_vx48.velux_count > 0
				b48_ok = gamb_ok3 and velux_ok3
				var b49_ok: bool = false
				var whirly_ok3: bool = false
				var hood_ok3: bool = false
				var b49_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx49 in range(-3, 4):
					for gy49 in range(-3, 4):
						if gx49 != 0 or gy49 != 0:
							b49_offsets.append(Vector2(float(gx49) * 53.0, float(gy49) * 53.0))
				for b49_off: Vector2 in b49_offsets:
					if whirly_ok3 and hood_ok3:
						break
					var wh_pts: PackedVector2Array = PackedVector2Array()
					for wh_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						wh_pts.append(RESPRAY_ANCHOR + b49_off + wh_p)
					var bd_wh49: BuildingData = BuildingData.new()
					bd_wh49.setup(wh_pts, 4.6, 0, -1, -1, 2, 2)
					var cb_wh49: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_wh49._build_building(bd_wh49, Rect2(RESPRAY_ANCHOR + b49_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					whirly_ok3 = whirly_ok3 or cb_wh49.whirly_count > 0
					var hd_pts: PackedVector2Array = PackedVector2Array()
					for hd_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						hd_pts.append(RESPRAY_ANCHOR + b49_off + hd_p)
					var bd_hd49: BuildingData = BuildingData.new()
					bd_hd49.setup(hd_pts, 4.6, 1, -1, -1, 2, 2)
					var cb_hd49: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_hd49._build_building(bd_hd49, Rect2(RESPRAY_ANCHOR + b49_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					hood_ok3 = hood_ok3 or cb_hd49.hood_count > 0
				b49_ok = whirly_ok3 and hood_ok3
				var b50_ok: bool = false
				var cat_ok3: bool = false
				var pipevent_ok3: bool = false
				var b50_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx50 in range(-3, 4):
					for gy50 in range(-3, 4):
						if gx50 != 0 or gy50 != 0:
							b50_offsets.append(Vector2(float(gx50) * 53.0, float(gy50) * 53.0))
				for b50_off: Vector2 in b50_offsets:
					if cat_ok3 and pipevent_ok3:
						break
					var ct_pts: PackedVector2Array = PackedVector2Array()
					for ct_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						ct_pts.append(RESPRAY_ANCHOR + b50_off + ct_p)
					var bd_ct50: BuildingData = BuildingData.new()
					bd_ct50.setup(ct_pts, 4.6, 0, -1, -1, 2, 2)
					var cb_ct50: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_ct50._build_building(bd_ct50, Rect2(RESPRAY_ANCHOR + b50_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					cat_ok3 = cat_ok3 or cb_ct50.cat_count > 0
					pipevent_ok3 = pipevent_ok3 or cb_ct50.pipevent_count > 0
				b50_ok = cat_ok3 and pipevent_ok3
				var b51_ok: bool = false
				var butterfly_ok3: bool = false
				var deck_ok3: bool = false
				var b51_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx51 in range(-3, 4):
					for gy51 in range(-3, 4):
						if gx51 != 0 or gy51 != 0:
							b51_offsets.append(Vector2(float(gx51) * 53.0, float(gy51) * 53.0))
				for b51_off: Vector2 in b51_offsets:
					if butterfly_ok3 and deck_ok3:
						break
					var bf_pts: PackedVector2Array = PackedVector2Array()
					for bf_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						bf_pts.append(RESPRAY_ANCHOR + b51_off + bf_p)
					var bd_bf51: BuildingData = BuildingData.new()
					bd_bf51.setup(bf_pts, 5.0, 1, -1, -1, 1, 2)
					var cb_bf51: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_bf51._build_building(bd_bf51, Rect2(RESPRAY_ANCHOR + b51_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					butterfly_ok3 = butterfly_ok3 or cb_bf51.butterfly_count > 0
					deck_ok3 = deck_ok3 or cb_bf51.deck_count > 0
				b51_ok = butterfly_ok3 and deck_ok3
				var b52_ok: bool = false
				var arch_ok3: bool = false
				var lantern_ok3: bool = false
				var b52_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx52 in range(-3, 4):
					for gy52 in range(-3, 4):
						if gx52 != 0 or gy52 != 0:
							b52_offsets.append(Vector2(float(gx52) * 53.0, float(gy52) * 53.0))
				for b52_off: Vector2 in b52_offsets:
					if arch_ok3 and lantern_ok3:
						break
					var aw_pts: PackedVector2Array = PackedVector2Array()
					for aw_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						aw_pts.append(RESPRAY_ANCHOR + b52_off + aw_p)
					var bd_aw52: BuildingData = BuildingData.new()
					bd_aw52.setup(aw_pts, 12.0, 4, -1, -1, 0, 2)
					var cb_aw52: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_aw52._build_building(bd_aw52, Rect2(RESPRAY_ANCHOR + b52_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					arch_ok3 = arch_ok3 or cb_aw52.archwin_count > 0
					var ln_pts52: PackedVector2Array = PackedVector2Array()
					for ln_p52: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
						ln_pts52.append(RESPRAY_ANCHOR + b52_off + ln_p52)
					var bd_ln52: BuildingData = BuildingData.new()
					bd_ln52.setup(ln_pts52, 4.6, 1, -1, -1, 2, 2)
					var cb_ln52: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_ln52._build_building(bd_ln52, Rect2(RESPRAY_ANCHOR + b52_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					lantern_ok3 = lantern_ok3 or cb_ln52.lantern_count > 0
				b52_ok = arch_ok3 and lantern_ok3
				var b53_ok: bool = false
				var apterrace_ok3: bool = false
				var oriel_ok3: bool = false
				var b53_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx53 in range(-3, 4):
					for gy53 in range(-3, 4):
						if gx53 != 0 or gy53 != 0:
							b53_offsets.append(Vector2(float(gx53) * 53.0, float(gy53) * 53.0))
				for b53_off: Vector2 in b53_offsets:
					if apterrace_ok3 and oriel_ok3:
						break
					var at_pts: PackedVector2Array = PackedVector2Array()
					for at_p: Vector2 in [Vector2(-8.0, -6.0), Vector2(8.0, -6.0), Vector2(8.0, 6.0), Vector2(-8.0, 6.0)]:
						at_pts.append(RESPRAY_ANCHOR + b53_off + at_p)
					var bd_at53: BuildingData = BuildingData.new()
					bd_at53.setup(at_pts, 12.0, 1, -1, -1, 0, 2)
					var cb_at53: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_at53._build_building(bd_at53, Rect2(RESPRAY_ANCHOR + b53_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					apterrace_ok3 = apterrace_ok3 or cb_at53.apterrace_count > 0
					oriel_ok3 = oriel_ok3 or cb_at53.oriel_count > 0
				b53_ok = apterrace_ok3 and oriel_ok3
				var b54_ok: bool = false
				var pole_ok3: bool = false
				var wire_ok3: bool = false
				var pw_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 160.0, 8)
				for pw_id: int in pw_ids:
					if pole_ok3 and wire_ok3:
						break
					var pw_road: RoadData = WorldData.roads[pw_id]
					if pw_road == null or pw_road.length < 150.0:
						continue
					var cb_pw54: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_pw54._build_power_lines(pw_road, Rect2(RESPRAY_ANCHOR - Vector2(200.0, 200.0), Vector2(400.0, 400.0)), pw_id)
					pole_ok3 = pole_ok3 or cb_pw54.pole_count > 0
					wire_ok3 = wire_ok3 or cb_pw54.wire_count > 0
				b54_ok = pole_ok3 and wire_ok3
				var b55_ok: bool = false
				var parkcar_ok3: bool = false
				var pc_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 160.0, 8)
				for pc_id: int in pc_ids:
					if parkcar_ok3:
						break
					var pc_road: RoadData = WorldData.roads[pc_id]
					if pc_road == null or pc_road.length < 150.0:
						continue
					var cb_pc55: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_pc55._build_parked_cars(pc_road, Rect2(RESPRAY_ANCHOR - Vector2(200.0, 200.0), Vector2(400.0, 400.0)), pc_id)
					parkcar_ok3 = parkcar_ok3 or cb_pc55.parkedcar_count > 0
				b55_ok = parkcar_ok3
				var b56_ok: bool = false
				var newsbox_ok3: bool = false
				var hump_ok3: bool = false
				for nb_id in range(WorldData.roads.size()):
					if newsbox_ok3 and hump_ok3:
						break
					var nb_road: RoadData = WorldData.roads[nb_id]
					if nb_road == null or nb_road.length < 200.0:
						continue
					if not newsbox_ok3:
						var cb_nb56: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_nb56._build_street_props(nb_road, Rect2(RESPRAY_ANCHOR - Vector2(200.0, 200.0), Vector2(400.0, 400.0)), nb_id)
						newsbox_ok3 = newsbox_ok3 or cb_nb56.newsbox_count > 0
					if (nb_road.road_class == 3 or nb_road.road_class == 4) and not hump_ok3:
						var mid_h: Vector2 = nb_road.point_at_offset(nb_road.length * 0.5)
						var cb_h56: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_h56._build_speed_humps(nb_road, Rect2(mid_h - Vector2(350.0, 350.0), Vector2(700.0, 700.0)), nb_id)
						hump_ok3 = cb_h56.hump_count > 0
				b56_ok = newsbox_ok3 and hump_ok3
				var b57_ok: bool = false
				var bikelane_ok3: bool = false
				var buslane_ok3: bool = false
				for bl_id in range(WorldData.roads.size()):
					if bikelane_ok3 and buslane_ok3:
						break
					var bl_road: RoadData = WorldData.roads[bl_id]
					if bl_road == null or bl_road.length < 200.0 or bl_road.is_bridge:
						continue
					if bl_road.road_class < 4:
						continue
					var bl_mid: Vector2 = bl_road.point_at_offset(bl_road.length * 0.5)
					var bl_rect: Rect2 = Rect2(bl_mid - Vector2(250.0, 250.0), Vector2(500.0, 500.0))
					var cb_bl57: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_bl57._build_road(bl_road, bl_rect, bl_rect, bl_id)
					bikelane_ok3 = bikelane_ok3 or cb_bl57.bikelane_count > 0
					buslane_ok3 = buslane_ok3 or cb_bl57.buslane_count > 0
				b57_ok = bikelane_ok3 and buslane_ok3
				var b58_ok: bool = false
				var median_ok3: bool = false
				for md_id in range(WorldData.roads.size()):
					if median_ok3:
						break
					var md_road: RoadData = WorldData.roads[md_id]
					if md_road == null or md_road.length < 200.0 or md_road.is_bridge:
						continue
					if md_road.road_class < 4 or md_road.width < 11.0:
						continue
					var md_mid: Vector2 = md_road.point_at_offset(md_road.length * 0.5)
					var md_rect: Rect2 = Rect2(md_mid - Vector2(250.0, 250.0), Vector2(500.0, 500.0))
					var cb_md58: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_md58._build_road(md_road, md_rect, md_rect, md_id)
					median_ok3 = median_ok3 or cb_md58.median_count > 0
				b58_ok = median_ok3
				var b59_ok: bool = false
				var soundwall_ok3: bool = false
				for sw_id in range(WorldData.roads.size()):
					if soundwall_ok3:
						break
					var sw_road: RoadData = WorldData.roads[sw_id]
					if sw_road == null or sw_road.length < 200.0 or sw_road.is_bridge:
						continue
					if sw_road.road_class < 5 or sw_road.width < 13.0:
						continue
					var sw_mid: Vector2 = sw_road.point_at_offset(sw_road.length * 0.5)
					var sw_rect: Rect2 = Rect2(sw_mid - Vector2(250.0, 250.0), Vector2(500.0, 500.0))
					var cb_sw59: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_sw59._build_road(sw_road, sw_rect, sw_rect, sw_id)
					soundwall_ok3 = soundwall_ok3 or cb_sw59.soundwall_count > 0
				b59_ok = soundwall_ok3
				var b60_ok: bool = false
				var guardrail_ok3: bool = false
				var grate_ok3: bool = false
				for gr_id in range(WorldData.roads.size()):
					if guardrail_ok3 and grate_ok3:
						break
					var gr_road: RoadData = WorldData.roads[gr_id]
					if gr_road == null or gr_road.length < 200.0 or gr_road.is_bridge:
						continue
					if gr_road.road_class < 3:
						continue
					var gr_mid: Vector2 = gr_road.point_at_offset(gr_road.length * 0.5)
					var gr_rect: Rect2 = Rect2(gr_mid - Vector2(250.0, 250.0), Vector2(500.0, 500.0))
					var cb_gr60: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_gr60._build_road(gr_road, gr_rect, gr_rect, gr_id)
					guardrail_ok3 = guardrail_ok3 or cb_gr60.guardrail_count > 0
					grate_ok3 = grate_ok3 or cb_gr60.grate_count > 0
				b60_ok = guardrail_ok3 and grate_ok3
				var b61_ok: bool = false
				var sign_ok3: bool = false
				var library_ok3: bool = false
				for sg_id in range(WorldData.roads.size()):
					if sign_ok3 and library_ok3:
						break
					var sg_road: RoadData = WorldData.roads[sg_id]
					if sg_road == null or sg_road.length < 120.0 or sg_road.points.size() < 2:
						continue
					if not sign_ok3:
						var sg_rect: Rect2 = Rect2(sg_road.points[0] - Vector2(200.0, 200.0), Vector2(400.0, 400.0))
						var cb_sg61: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_sg61._build_road(sg_road, sg_rect, sg_rect, sg_id)
						sign_ok3 = cb_sg61.sign_count > 0
					if not library_ok3 and sg_road.point_at_offset(sg_road.length * 0.5).distance_to(RESPRAY_ANCHOR) < 220.0:
						var cb_lb61: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_lb61._build_street_props(sg_road, Rect2(RESPRAY_ANCHOR - Vector2(200.0, 200.0), Vector2(400.0, 400.0)), sg_id)
						library_ok3 = library_ok3 or cb_lb61.library_count > 0
				b61_ok = sign_ok3 and library_ok3
				var b62_ok: bool = false
				var extstair_ok3: bool = false
				var balscreen_ok3: bool = false
				var b62_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx62 in range(-3, 4):
					for gy62 in range(-3, 4):
						if gx62 != 0 or gy62 != 0:
							b62_offsets.append(Vector2(float(gx62) * 53.0, float(gy62) * 53.0))
				for b62_off: Vector2 in b62_offsets:
					if extstair_ok3 and balscreen_ok3:
						break
					var es_pts: PackedVector2Array = PackedVector2Array()
					for es_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						es_pts.append(RESPRAY_ANCHOR + b62_off + es_p)
					var bd_es62: BuildingData = BuildingData.new()
					bd_es62.setup(es_pts, 9.0, 1, -1, -1, 0, 2)
					var cb_es62: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_es62._build_building(bd_es62, Rect2(RESPRAY_ANCHOR + b62_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					extstair_ok3 = extstair_ok3 or cb_es62.extstair_count > 0
					var bs_pts: PackedVector2Array = PackedVector2Array()
					for bs_p: Vector2 in [Vector2(-7.0, -5.0), Vector2(7.0, -5.0), Vector2(7.0, 5.0), Vector2(-7.0, 5.0)]:
						bs_pts.append(RESPRAY_ANCHOR + b62_off + bs_p)
					var bd_bs62: BuildingData = BuildingData.new()
					bd_bs62.setup(bs_pts, 12.0, 1, -1, -1, 0, 2)
					var cb_bs62: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_bs62._build_building(bd_bs62, Rect2(RESPRAY_ANCHOR + b62_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					balscreen_ok3 = balscreen_ok3 or cb_bs62.balscreen_count > 0
				b62_ok = extstair_ok3 and balscreen_ok3
				var b63_ok: bool = false
				var billboard_ok3: bool = false
				var elevtank_ok3: bool = false
				var b63_offsets: Array[Vector2] = [Vector2.ZERO]
				for gx63 in range(-3, 4):
					for gy63 in range(-3, 4):
						if gx63 != 0 or gy63 != 0:
							b63_offsets.append(Vector2(float(gx63) * 53.0, float(gy63) * 53.0))
				for b63_off: Vector2 in b63_offsets:
					if billboard_ok3 and elevtank_ok3:
						break
					var bb_pts: PackedVector2Array = PackedVector2Array()
					for bb_p: Vector2 in [Vector2(-11.0, -6.5), Vector2(11.0, -6.5), Vector2(11.0, 6.5), Vector2(-11.0, 6.5)]:
						bb_pts.append(RESPRAY_ANCHOR + b63_off + bb_p)
					var bd_bb63: BuildingData = BuildingData.new()
					bd_bb63.setup(bb_pts, 10.0, 3, -1, -1, 0, 2)
					var cb_bb63: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_bb63._build_building(bd_bb63, Rect2(RESPRAY_ANCHOR + b63_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
					billboard_ok3 = billboard_ok3 or cb_bb63.billboard_count > 0
					elevtank_ok3 = elevtank_ok3 or cb_bb63.elevtank_count > 0
				b63_ok = billboard_ok3 and elevtank_ok3
				var b64_ok: bool = false
				var gnome_ok3: bool = false
				var kerbbin_ok3: bool = false
				for gx64 in range(-3, 4):
					for gy64 in range(-3, 4):
						var g64_off: Vector2 = Vector2(float(gx64) * 53.0, float(gy64) * 53.0)
						if gnome_ok3:
							break
						var gn_pts: PackedVector2Array = PackedVector2Array()
						for gn_p: Vector2 in [Vector2(-6.5, -4.5), Vector2(6.5, -4.5), Vector2(6.5, 4.5), Vector2(-6.5, 4.5)]:
							gn_pts.append(RESPRAY_ANCHOR + g64_off + gn_p)
						var bd_gn64: BuildingData = BuildingData.new()
						bd_gn64.setup(gn_pts, 4.6, 1, -1, -1, 2, 2)
						var cb_gn64: ChunkBuilder = ChunkBuilder.new(WorldData)
						cb_gn64._build_building(bd_gn64, Rect2(RESPRAY_ANCHOR + g64_off - Vector2(60.0, 60.0), Vector2(120.0, 120.0)))
						gnome_ok3 = gnome_ok3 or cb_gn64.gnome_count > 0
				var kb_ids: Array[int] = WorldData.roads_in_radius(RESPRAY_ANCHOR, 160.0, 8)
				for kb_id: int in kb_ids:
					if kerbbin_ok3:
						break
					var kb_road: RoadData = WorldData.roads[kb_id]
					if kb_road == null or kb_road.length < 150.0:
						continue
					var cb_kb64: ChunkBuilder = ChunkBuilder.new(WorldData)
					cb_kb64._build_parked_cars(kb_road, Rect2(RESPRAY_ANCHOR - Vector2(200.0, 200.0), Vector2(400.0, 400.0)), kb_id)
					kerbbin_ok3 = kerbbin_ok3 or cb_kb64.kerbbin_count > 0
				b64_ok = gnome_ok3 and kerbbin_ok3
				var b65_ok: bool = false
				var beacon_ok3: bool = false
				if traffic != null:
					for bc_try in range(40):
						if beacon_ok3:
							break
						var bc_body: RigidBody3D = traffic._build_car(Color(0.55, 0.56, 0.58), 7 + (bc_try % 3))
						beacon_ok3 = bc_body != null and bc_body.has_meta("beacon")
						if bc_body != null:
							bc_body.free()
				var offleash_ok3: bool = _offleash_dog != null and is_instance_valid(_offleash_dog)
				var offleashmove_ok3: bool = false
				if offleash_ok3:
					var olp0: Vector3 = _offleash_dog.position
					_update_offleash(0.8)
					offleashmove_ok3 = _offleash_dog.position.distance_to(olp0) > 0.5
				b65_ok = beacon_ok3 and offleash_ok3 and offleashmove_ok3
				var b66_ok: bool = false
				var ladder_ok3: bool = false
				if traffic != null:
					for ld_try in range(40):
						if ladder_ok3:
							break
						var ld_body: RigidBody3D = traffic._build_car(Color(0.50, 0.52, 0.55), 2)
						ladder_ok3 = ld_body != null and ld_body.has_meta("roof_ladder")
						if ld_body != null:
							ld_body.free()
				var childseat_ok3: bool = false
				for cyc_e: Dictionary in _cyclists:
					var cycn_e: Node3D = cyc_e["node"] as Node3D
					if cycn_e != null and cycn_e.has_meta("childseat"):
						childseat_ok3 = true
				b66_ok = ladder_ok3 and childseat_ok3
				var b67_ok: bool = false
				var sun_ok3: bool = _sun_root != null and is_instance_valid(_sun_root)
				var pplate_ok3: bool = false
				if traffic != null:
					for pp_try in range(60):
						if pplate_ok3:
							break
						var pp_body: RigidBody3D = traffic._build_car(Color(0.52, 0.53, 0.55), pp_try % 4)
						pplate_ok3 = pp_body != null and pp_body.has_meta("p_plate")
						if pp_body != null:
							pp_body.free()
				b67_ok = sun_ok3 and pplate_ok3
				var b68_ok: bool = false
				var prom_ok4: bool = _prom_walkers.size() >= 4
				var prommove_ok4: bool = false
				if prom_ok4:
					var prn0: Node3D = (_prom_walkers[0] as Dictionary)["node"] as Node3D
					var prp0: Vector3 = prn0.global_position
					_update_prom_walkers(0.9)
					prommove_ok4 = prn0.global_position.distance_to(prp0) > 0.3
				b68_ok = prom_ok4 and prommove_ok4
				var b69_ok: bool = false
				var bikerack_ok3: bool = false
				if traffic != null:
					for br_try in range(80):
						if bikerack_ok3:
							break
						var br_body: RigidBody3D = traffic._build_car(Color(0.48, 0.50, 0.53), br_try % 4)
						bikerack_ok3 = br_body != null and br_body.has_meta("bike_rack")
						if br_body != null:
							br_body.free()
				b69_ok = bikerack_ok3 and prom_ok4
				var b70_ok: bool = false
				var bullbar_ok3: bool = false
				if traffic != null:
					for bb_try in range(40):
						if bullbar_ok3:
							break
						var bb_body: RigidBody3D = traffic._build_car(Color(0.55, 0.50, 0.45), 12)
						bullbar_ok3 = bb_body != null and bb_body.has_meta("bullbar")
						if bb_body != null:
							bb_body.free()
				var det_ok3: bool = _detector_root != null and is_instance_valid(_detector_root)
				b70_ok = bullbar_ok3 and det_ok3
				var b71_ok: bool = false
				var spot_ok3: bool = false
				if traffic != null:
					for sp_try in range(40):
						if spot_ok3:
							break
						var sp_body: RigidBody3D = traffic._build_car(Color(0.52, 0.48, 0.42), 12)
						spot_ok3 = sp_body != null and sp_body.has_meta("spotlights")
						if sp_body != null:
							sp_body.free()
				var drone_ok3: bool = _drone != null and is_instance_valid(_drone)
				var dronemove_ok3: bool = false
				if drone_ok3:
					var drp0: Vector3 = _drone.position
					_update_drone(0.9)
					dronemove_ok3 = _drone.position.distance_to(drp0) > 0.15
				b71_ok = spot_ok3 and drone_ok3 and dronemove_ok3
				var b72_ok: bool = false
				var kayak_ok3: bool = false
				if traffic != null:
					for ky_try in range(160):
						if kayak_ok3:
							break
						var ky_body: RigidBody3D = traffic._build_car(Color(0.50, 0.48, 0.50), ky_try % 4)
						kayak_ok3 = ky_body != null and ky_body.has_meta("kayak_load")
						if ky_body != null:
							ky_body.free()
				var twodogs_ok3: bool = false
				for dwk_t: Dictionary in _dog_walkers:
					var dwn_t: Node3D = dwk_t["node"] as Node3D
					if dwn_t != null and dwn_t.has_meta("twodogs"):
						twodogs_ok3 = true
				b72_ok = kayak_ok3 and twodogs_ok3
				var b73_ok: bool = false
				var trayboard_ok3: bool = false
				if traffic != null:
					for tb_try in range(40):
						if trayboard_ok3:
							break
						var tb_body: RigidBody3D = traffic._build_car(Color(0.60, 0.55, 0.48), 12)
						trayboard_ok3 = tb_body != null and tb_body.has_meta("tray_board")
						if tb_body != null:
							tb_body.free()
				var beachx_ok3: bool = _beachx_root != null and is_instance_valid(_beachx_root)
				b73_ok = trayboard_ok3 and beachx_ok3
				var b74_ok: bool = false
				var headache_ok3: bool = false
				if traffic != null:
					for hr_try in range(40):
						if headache_ok3:
							break
						var hr_body: RigidBody3D = traffic._build_car(Color(0.58, 0.52, 0.46), 12)
						headache_ok3 = hr_body != null and hr_body.has_meta("headache_rack")
						if hr_body != null:
							hr_body.free()
				var dig_ok3: bool = _dig_root != null and is_instance_valid(_dig_root)
				b74_ok = headache_ok3 and dig_ok3
				var b75_ok: bool = false
				var shoulder_ok3: bool = _shoulder_root != null and is_instance_valid(_shoulder_root)
				var toolbox_ok3: bool = false
				if traffic != null:
					for tx_try in range(40):
						if toolbox_ok3:
							break
						var tx_body: RigidBody3D = traffic._build_car(Color(0.62, 0.58, 0.50), 12)
						toolbox_ok3 = tx_body != null and tx_body.has_meta("toolboxes")
						if tx_body != null:
							tx_body.free()
				b75_ok = shoulder_ok3 and toolbox_ok3
				var b76_ok: bool = false
				var spoiler_ok3: bool = false
				if traffic != null:
					for spo_try in range(60):
						if spoiler_ok3:
							break
						var spo_body: RigidBody3D = traffic._build_car(Color(0.55, 0.30, 0.28), 3)
						spoiler_ok3 = spo_body != null and spo_body.has_meta("spoiler")
						if spo_body != null:
							spo_body.free()
				b76_ok = spoiler_ok3 and prom_ok4
				var b77_ok: bool = false
				var tint_ok3: bool = false
				if traffic != null:
					for tt_try in range(60):
						if tint_ok3:
							break
						var tt_body: RigidBody3D = traffic._build_car(Color(0.45, 0.48, 0.52), tt_try % 4)
						tint_ok3 = tt_body != null and tt_body.has_meta("tint_strip")
						if tt_body != null:
							tt_body.free()
				var frisbee_ok3: bool = _frisbee_root != null and is_instance_valid(_frisbee_root)
				b77_ok = tint_ok3 and frisbee_ok3
				var b78_ok: bool = false
				var bumper_ok3: bool = false
				if traffic != null:
					for bu_try in range(60):
						if bumper_ok3:
							break
						var bu_body: RigidBody3D = traffic._build_car(Color(0.50, 0.52, 0.55), 0)
						bumper_ok3 = bu_body != null and bu_body.has_meta("chrome_bumpers")
						if bu_body != null:
							bu_body.free()
				var easel_ok3: bool = _easel_root != null and is_instance_valid(_easel_root)
				b78_ok = bumper_ok3 and easel_ok3
				var b79_ok: bool = false
				var brail_ok3: bool = false
				if traffic != null:
					for br_try in range(60):
						if brail_ok3:
							break
						var br_body: RigidBody3D = traffic._build_car(Color(0.55, 0.40, 0.30), 2)
						brail_ok3 = br_body != null and br_body.has_meta("roof_rails")
						if br_body != null:
							br_body.free()
				var surf_flag_ok3: bool = _surf_flags_root != null and is_instance_valid(_surf_flags_root)
				b79_ok = brail_ok3 and surf_flag_ok3
				var b80_ok: bool = false
				var towbar_ok3: bool = false
				if traffic != null:
					for tb_try in range(60):
						if towbar_ok3:
							break
						var tb_body: RigidBody3D = traffic._build_car(Color(0.40, 0.42, 0.45), 2 if tb_try % 2 == 0 else 12)
						towbar_ok3 = tb_body != null and tb_body.has_meta("towbar")
						if tb_body != null:
							tb_body.free()
				var sup_ok3: bool = _sup_root != null and is_instance_valid(_sup_root)
				var supmove_ok3: bool = false
				if sup_ok3:
					var sup_p0: Vector3 = _sup_root.position
					_update_sup(1.5)
					supmove_ok3 = _sup_root.position.distance_to(sup_p0) > 0.05
				b80_ok = towbar_ok3 and sup_ok3 and supmove_ok3
				var b81_ok: bool = false
				var nudge_ok3: bool = false
				if traffic != null:
					for ng_try in range(60):
						if nudge_ok3:
							break
						var ng_body: RigidBody3D = traffic._build_car(Color(0.35, 0.38, 0.42), 4)
						nudge_ok3 = ng_body != null and ng_body.has_meta("nudge_bar")
						if ng_body != null:
							ng_body.free()
				var gym_ok3: bool = _gym_root != null and is_instance_valid(_gym_root)
				b81_ok = nudge_ok3 and gym_ok3
				var b82_ok: bool = false
				var snorkel_ok3: bool = false
				if traffic != null:
					for sn_try in range(60):
						if snorkel_ok3:
							break
						var sn_body: RigidBody3D = traffic._build_car(Color(0.30, 0.35, 0.28), 4)
						snorkel_ok3 = sn_body != null and sn_body.has_meta("snorkel")
						if sn_body != null:
							sn_body.free()
				var chess_ok3: bool = _chess_root != null and is_instance_valid(_chess_root)
				b82_ok = snorkel_ok3 and chess_ok3
				var b83_ok: bool = false
				var sidestep_ok3: bool = false
				if traffic != null:
					for ss_try in range(60):
						if sidestep_ok3:
							break
						var ss_body: RigidBody3D = traffic._build_car(Color(0.45, 0.30, 0.25), 4 if ss_try % 2 == 0 else 12)
						sidestep_ok3 = ss_body != null and ss_body.has_meta("side_steps")
						if ss_body != null:
							ss_body.free()
				var bfly_ok3: bool = _bfly_root != null and is_instance_valid(_bfly_root)
				b83_ok = sidestep_ok3 and bfly_ok3
				var b84_ok: bool = false
				var fin_ok3: bool = false
				if traffic != null:
					for fn_try in range(60):
						if fin_ok3:
							break
						var fn_body: RigidBody3D = traffic._build_car(Color(0.50, 0.50, 0.52), fn_try % 4)
						fin_ok3 = fn_body != null and fn_body.has_meta("fin_antenna")
						if fn_body != null:
							fn_body.free()
				var uni_ok3: bool = _uni_root != null and is_instance_valid(_uni_root)
				b84_ok = fin_ok3 and uni_ok3
				var b85_ok: bool = false
				var rwiper_ok3: bool = false
				if traffic != null:
					for rw_try in range(60):
						if rwiper_ok3:
							break
						var rw_body: RigidBody3D = traffic._build_car(Color(0.42, 0.44, 0.48), 3)
						rwiper_ok3 = rw_body != null and rw_body.has_meta("rear_wiper")
						if rw_body != null:
							rw_body.free()
				var bubble_ok3: bool = _bubble_root != null and is_instance_valid(_bubble_root)
				b85_ok = rwiper_ok3 and bubble_ok3
				var b86_ok: bool = false
				var bprot_ok3: bool = false
				if traffic != null:
					for bp_try in range(60):
						if bprot_ok3:
							break
						var bp_body: RigidBody3D = traffic._build_car(Color(0.38, 0.40, 0.36), 4 if bp_try % 2 == 0 else 12)
						bprot_ok3 = bp_body != null and bp_body.has_meta("bonnet_protector")
						if bp_body != null:
							bp_body.free()
				var vault_ok3: bool = _vault_root != null and is_instance_valid(_vault_root)
				b86_ok = bprot_ok3 and vault_ok3
				var b87_ok: bool = false
				var lightbar_ok3: bool = false
				if traffic != null:
					for lb_try in range(60):
						if lightbar_ok3:
							break
						var lb_body: RigidBody3D = traffic._build_car(Color(0.32, 0.34, 0.38), 4)
						lightbar_ok3 = lb_body != null and lb_body.has_meta("light_bar")
						if lb_body != null:
							lb_body.free()
				var balance_ok3: bool = _balance_root != null and is_instance_valid(_balance_root)
				b87_ok = lightbar_ok3 and balance_ok3
				var b88_ok: bool = false
				var awning_ok3: bool = false
				if traffic != null:
					for aw_try in range(60):
						if awning_ok3:
							break
						var aw_body: RigidBody3D = traffic._build_car(Color(0.55, 0.52, 0.48), 9)
						awning_ok3 = aw_body != null and aw_body.has_meta("side_awning")
						if aw_body != null:
							aw_body.free()
				var hose_ok3: bool = _hose_root != null and is_instance_valid(_hose_root)
				b88_ok = awning_ok3 and hose_ok3
				var b89_ok: bool = false
				var mudflap_ok3: bool = false
				if traffic != null:
					for mf_try in range(60):
						if mudflap_ok3:
							break
						var mf_body: RigidBody3D = traffic._build_car(Color(0.30, 0.32, 0.35), 4 if mf_try % 2 == 0 else 12)
						mudflap_ok3 = mf_body != null and mf_body.has_meta("mud_flaps")
						if mf_body != null:
							mf_body.free()
				var reader_ok3: bool = _reader_root != null and is_instance_valid(_reader_root)
				b89_ok = mudflap_ok3 and reader_ok3
				var b90_ok: bool = false
				var whip_ok3: bool = false
				if traffic != null:
					for wp_try in range(60):
						if whip_ok3:
							break
						var wp_body: RigidBody3D = traffic._build_car(Color(0.42, 0.44, 0.40), 4 if wp_try % 2 == 0 else 12)
						whip_ok3 = wp_body != null and wp_body.has_meta("whip_aerial")
						if wp_body != null:
							wp_body.free()
				var chalk_ok3: bool = _chalk_root != null and is_instance_valid(_chalk_root)
				b90_ok = whip_ok3 and chalk_ok3
				var b91_ok: bool = false
				var lampcover_ok3: bool = false
				if traffic != null:
					for lc_try in range(60):
						if lampcover_ok3:
							break
						var lc_body: RigidBody3D = traffic._build_car(Color(0.36, 0.38, 0.34), 4 if lc_try % 2 == 0 else 12)
						lampcover_ok3 = lc_body != null and lc_body.has_meta("lamp_covers")
						if lc_body != null:
							lc_body.free()
				var hula_ok3: bool = _hula_root != null and is_instance_valid(_hula_root)
				b91_ok = lampcover_ok3 and hula_ok3
				var b92_ok: bool = false
				var visor_ok3: bool = false
				if traffic != null:
					for vs_try in range(60):
						if visor_ok3:
							break
						var vs_body: RigidBody3D = traffic._build_car(Color(0.48, 0.46, 0.44), vs_try % 4)
						visor_ok3 = vs_body != null and vs_body.has_meta("window_visors")
						if vs_body != null:
							vs_body.free()
				var badm_ok3: bool = _badm_root != null and is_instance_valid(_badm_root)
				b92_ok = visor_ok3 and badm_ok3
				var b93_ok: bool = false
				var exhaust_ok3: bool = false
				if traffic != null:
					for ex_try in range(60):
						if exhaust_ok3:
							break
						var ex_body: RigidBody3D = traffic._build_car(Color(0.55, 0.20, 0.18), 1 if ex_try % 2 == 0 else 3)
						exhaust_ok3 = ex_body != null and ex_body.has_meta("sports_exhaust")
						if ex_body != null:
							ex_body.free()
				var pogo_ok3: bool = _pogo_root != null and is_instance_valid(_pogo_root)
				b93_ok = exhaust_ok3 and pogo_ok3
				var b94_ok: bool = false
				var spare_ok3: bool = false
				if traffic != null:
					for sp_try in range(60):
						if spare_ok3:
							break
						var sp_body: RigidBody3D = traffic._build_car(Color(0.34, 0.38, 0.42), 4)
						spare_ok3 = sp_body != null and sp_body.has_meta("rear_spare")
						if sp_body != null:
							sp_body.free()
				var cart_ok3: bool = _cart_root != null and is_instance_valid(_cart_root)
				b94_ok = spare_ok3 and cart_ok3
				var b95_ok: bool = false
				var scoop_ok3: bool = false
				if traffic != null:
					for sc_try in range(60):
						if scoop_ok3:
							break
						var sc_body: RigidBody3D = traffic._build_car(Color(0.60, 0.20, 0.18), 1)
						scoop_ok3 = sc_body != null and sc_body.has_meta("bonnet_scoop")
						if sc_body != null:
							sc_body.free()
				var bride_ok3: bool = _bride_root != null and is_instance_valid(_bride_root)
				b95_ok = scoop_ok3 and bride_ok3
				var b96_ok: bool = false
				var jerry_ok3: bool = false
				if traffic != null:
					for jc_try in range(80):
						if jerry_ok3:
							break
						var jc_body: RigidBody3D = traffic._build_car(Color(0.45, 0.48, 0.40), 12)
						jerry_ok3 = jc_body != null and jc_body.has_meta("jerry_can")
						if jc_body != null:
							jc_body.free()
				var koala_ok3: bool = _koala_root != null and is_instance_valid(_koala_root)
				b96_ok = jerry_ok3 and koala_ok3
				var b97_ok: bool = false
				var diffuser_ok3: bool = false
				if traffic != null:
					for df_try in range(60):
						if diffuser_ok3:
							break
						var df_body: RigidBody3D = traffic._build_car(Color(0.25, 0.28, 0.45), 1 if df_try % 2 == 0 else 3)
						diffuser_ok3 = df_body != null and df_body.has_meta("diffuser")
						if df_body != null:
							df_body.free()
				var cycldog_ok3: bool = _cycldog_root != null and is_instance_valid(_cycldog_root)
				b97_ok = diffuser_ok3 and cycldog_ok3
				var b98_ok: bool = false
				var sunroof_ok3: bool = false
				if traffic != null:
					for sr_try in range(60):
						if sunroof_ok3:
							break
						var sr_body: RigidBody3D = traffic._build_car(Color(0.44, 0.46, 0.50), sr_try % 4)
						sunroof_ok3 = sr_body != null and sr_body.has_meta("sunroof")
						if sr_body != null:
							sr_body.free()
				var bubbler_ok3: bool = _bubbler_root != null and is_instance_valid(_bubbler_root)
				b98_ok = sunroof_ok3 and bubbler_ok3
				var b99_ok: bool = false
				var reartint_ok3: bool = false
				if traffic != null:
					for rt_try in range(60):
						if reartint_ok3:
							break
						var rt_body: RigidBody3D = traffic._build_car(Color(0.40, 0.42, 0.46), rt_try % 4)
						reartint_ok3 = rt_body != null and rt_body.has_meta("rear_tint")
						if rt_body != null:
							rt_body.free()
				var sundial_ok3: bool = _sundial_root != null and is_instance_valid(_sundial_root)
				b99_ok = reartint_ok3 and sundial_ok3
				var b100_ok: bool = false
				var stripes_ok3: bool = false
				if traffic != null:
					for st_try in range(60):
						if stripes_ok3:
							break
						var st_body: RigidBody3D = traffic._build_car(Color(0.55, 0.22, 0.20), 1 if st_try % 2 == 0 else 3)
						stripes_ok3 = st_body != null and st_body.has_meta("racing_stripes")
						if st_body != null:
							st_body.free()
				var rotunda_ok3: bool = _rotunda_root != null and is_instance_valid(_rotunda_root)
				b100_ok = stripes_ok3 and rotunda_ok3
				var b101_ok: bool = false
				var acc_ok3: bool = false
				var acc_tot: int = WorldData.buildings.size()
				var acc_wall: int = 0
				var acc_roof: int = 0
				var acc_shape: int = 0
				var acc_k5: Array[float] = []
				var acc_k1: Array[float] = []
				var acc_k0def: int = 0
				var acc_k0: int = 0
				for acc_b in WorldData.buildings:
					if acc_b.wall_color >= 0:
						acc_wall += 1
					if acc_b.roof_color >= 0:
						acc_roof += 1
					if acc_b.roof_shape >= 1:
						acc_shape += 1
					if acc_b.kind == 5:
						acc_k5.append(acc_b.height)
					elif acc_b.kind == 1:
						acc_k1.append(acc_b.height)
					elif acc_b.kind == 0:
						acc_k0 += 1
						if absf(acc_b.height - 9.0) < 0.05:
							acc_k0def += 1
				acc_k5.sort()
				acc_k1.sort()
				var acc_k5med: float = acc_k5[acc_k5.size() / 2] if acc_k5.size() > 0 else 99.0
				var acc_k1med: float = acc_k1[acc_k1.size() / 2] if acc_k1.size() > 0 else 99.0
				acc_ok3 = acc_tot > 0 and acc_wall == acc_tot and acc_roof == acc_tot and acc_shape == acc_tot and acc_k5med >= 2.8 and acc_k5med <= 3.8 and acc_k1med >= 4.0 and acc_k1med <= 5.0 and (acc_k0 == 0 or float(acc_k0def) / float(acc_k0) <= 0.02)
				b101_ok = acc_ok3
				var b102_ok: bool = false
				var gate_ok3: bool = false
				var homefence_ok3: bool = false
				var hb102: ChunkBuilder = ChunkBuilder.new(WorldData)
				var hb_t0: int = Time.get_ticks_usec()
				var hres102: Dictionary = hb102.build_chunk(WorldData.chunk_of(Vector2(1918.2, -484.3)))
				var home_ms: float = float(Time.get_ticks_usec() - hb_t0) / 1000.0
				var home_tris: int = 0
				var home_mesh: ArrayMesh = hres102.get("mesh") as ArrayMesh
				if home_mesh != null:
					for surf_i in range(home_mesh.get_surface_count()):
						var sarr: Array = home_mesh.surface_get_arrays(surf_i)
						home_tris += (sarr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
				var home_cols: int = (hres102.get("colliders", []) as Array).size()
				gate_ok3 = not hres102.is_empty() and hb102.gate_count >= 2
				homefence_ok3 = hb102.fence_count >= 2
				b102_ok = gate_ok3 and homefence_ok3
				var b103_ok: bool = false
				var perf_ok3: bool = home_ms < 2500.0 and home_tris > 1000 and home_tris < 600000 and home_cols < 6000
				b103_ok = perf_ok3
				var b104_ok: bool = false
				var slice_ok3: bool = false
				var hb104: ChunkBuilder = ChunkBuilder.new(WorldData)
				var slice_steps: int = 0
				var slice_done: bool = false
				if hb104.begin_chunk(WorldData.chunk_of(Vector2(1918.2, -484.3))):
					while not slice_done and slice_steps < 100000:
						slice_done = hb104.step_chunk(30)
						slice_steps += 1
					var sres104: Dictionary = hb104.finish_chunk()
					slice_ok3 = slice_done and slice_steps > 3 and not sres104.is_empty() and hb104.gate_count >= 2
				b104_ok = slice_ok3
				var b105_ok: bool = false
				var sidestripe_ok3: bool = false
				if traffic != null:
					for ss3_try in range(60):
						if sidestripe_ok3:
							break
						var ss3_body: RigidBody3D = traffic._build_car(Color(0.45, 0.50, 0.55), ss3_try % 4)
						sidestripe_ok3 = ss3_body != null and ss3_body.has_meta("side_stripe")
						if ss3_body != null:
							ss3_body.free()
				var maypole_ok3: bool = _maypole_root != null and is_instance_valid(_maypole_root)
				b105_ok = sidestripe_ok3 and maypole_ok3
				var b106_ok: bool = false
				var introfix_ok3: bool = false
				if _intro_layer != null and player != null:
					var saved_budget106: int = chunk_manager.build_budget_usec if chunk_manager != null else ChunkManager.BUILD_BUDGET_USEC
					_start_intro()
					var filters_ok106: bool = _intro_active
					for ctrl106: Node in _intro_layer.get_children():
						if ctrl106 is Control and (ctrl106 as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
							filters_ok106 = false
					var tap106: InputEventScreenTouch = InputEventScreenTouch.new()
					tap106.pressed = true
					_intro_ready = true
					_unhandled_input(tap106)
					introfix_ok3 = filters_ok106 and _intro_swooping
					_finish_intro()
					_start_intro()
					_intro_t = 31.0
					_update_intro(0.01)
					introfix_ok3 = introfix_ok3 and _intro_swooping
					_finish_intro()
					if chunk_manager != null:
						chunk_manager.build_budget_usec = saved_budget106
					introfix_ok3 = introfix_ok3 and not _intro_active and not player.input_locked
				b106_ok = introfix_ok3
				var b107_ok: bool = false
				var padtext_ok3: bool = false
				var saved_pad107: bool = _last_input_joypad
				_last_input_joypad = true
				_intro_hint_mode = -1
				_refresh_intro_texts()
				padtext_ok3 = _intro_prompt != null and _intro_prompt.text == "Press A or tap to play" and _intro_hint != null and _intro_hint.text.contains("Guide")
				_last_input_joypad = false
				_intro_hint_mode = -1
				_refresh_intro_texts()
				padtext_ok3 = padtext_ok3 and _intro_prompt != null and not _intro_prompt.text.begins_with("Press A")
				_last_input_joypad = saved_pad107
				_intro_hint_mode = -1
				_refresh_intro_texts()
				var reset_bound_ok3: bool = false
				for rev107: Resource in InputMap.action_get_events("reset_car"):
					if rev107 is InputEventJoypadButton:
						reset_bound_ok3 = true
				b107_ok = padtext_ok3 and reset_bound_ok3
				var b108_ok: bool = false
				var realism_ok3: bool = false
				var hb108: ChunkBuilder = ChunkBuilder.new(WorldData)
				var res108: Dictionary = hb108.build_chunk(WorldData.chunk_of(Vector2(1918.2, -484.3)))
				realism_ok3 = not res108.is_empty() and hb108.skirt_count >= 10 and hb108.wear_count >= 1
				b108_ok = realism_ok3
				var b109_ok: bool = false
				var physics_ok3: bool = str(ProjectSettings.get_setting("physics/3d/physics_engine", "")) == "GodotPhysics"
				b109_ok = physics_ok3
				var b110_ok: bool = false
				var roadlookup_ok3: bool = false
				if not WorldData.roads.is_empty():
					var rl_road: RoadData = null
					for rl_r: RoadData in WorldData.roads:
						if rl_r.points.size() >= 6 and rl_r.length > 60.0:
							rl_road = rl_r
							break
					if rl_road != null:
						var rl_mid: float = rl_road.length * 0.5
						var rl_pt: Vector2 = rl_road.point_at_offset(rl_mid)
						var rl_hit: Dictionary = rl_road.closest_point(rl_pt)
						roadlookup_ok3 = rl_pt.distance_to(rl_road.points[0]) > 1.0 and absf(float(rl_hit["offset"]) - rl_mid) < 6.0 and rl_road.point_at_offset(0.0).distance_to(rl_road.points[0]) < 0.01 and rl_road.point_at_offset(rl_road.length + 50.0).distance_to(rl_road.points[rl_road.points.size() - 1]) < 0.01
				b110_ok = roadlookup_ok3
				var b111_ok: bool = false
				var installok3: bool = false
				var hb111: ChunkBuilder = ChunkBuilder.new(WorldData)
				var res111: Dictionary = hb111.build_chunk(WorldData.chunk_of(Vector2(1918.2, -484.3)))
				installok3 = not res111.is_empty() and int(res111.get("tris", 0)) > 1000 and int(res111.get("tris", 0)) < 600000
				b111_ok = installok3
				var b112_ok: bool = false
				var colliderok3: bool = false
				if chunk_manager != null and not chunk_manager._chunks.is_empty():
					var bodies112: int = 0
					for ent112_v: Variant in chunk_manager._chunks.values():
						var ent112: Dictionary = ent112_v as Dictionary
						if ent112.get("body") != null:
							bodies112 += 1
					colliderok3 = bodies112 >= 1
				b112_ok = colliderok3
				var b113_ok: bool = false
				var queryok3: bool = false
				if not WorldData.roads.is_empty():
					var q_anchor: Vector2 = Vector2(1918.2, -484.3)
					var q_hit: Dictionary = WorldData.nearest_road(q_anchor, 60.0)
					var q_gh: float = WorldData.ground_height(q_anchor)
					queryok3 = not q_hit.is_empty() and float(q_hit.get("distance", 999.0)) < 60.0 and q_gh >= 0.0
				b113_ok = queryok3
				var b115_ok: bool = false
				var budgetok3: bool = chunk_manager != null and chunk_manager.build_budget_usec > 0
				b115_ok = budgetok3
				var b117_ok: bool = false
				var tricount_ok3: bool = false
				var hb117: ChunkBuilder = ChunkBuilder.new(WorldData)
				var res117: Dictionary = hb117.build_chunk(WorldData.chunk_of(Vector2(1918.2, -484.3)))
				tricount_ok3 = not res117.is_empty() and int(res117.get("tris", 0)) >= 100000 and hb117._tris_building > 0 and hb117._tris_road > 0
				b117_ok = tricount_ok3
				var crashdetail_ok: bool = false
				var doorpop_ok: bool = false
				var lampdmg_ok: bool = false
				var deflate_ok: bool = false
				var settle_ok: bool = false
				if car != null:
					car.respawn()
					var hit_w: Vector3 = car.global_transform * Vector3(1.0, 0.8, -1.2)
					car._spawn_crash_detail(hit_w, Vector3(1.0, 0.0, 0.0), 15.0)
					doorpop_ok = car._door_open > 0.5
					var shard_node: MeshInstance3D = null
					var shard_seen: bool = false
					for sh_entry: Dictionary in car._shard_pool:
						if bool(sh_entry["active"]):
							shard_node = sh_entry["node"] as MeshInstance3D
							shard_seen = true
							break
					var shard_y0: float = shard_node.global_position.y if shard_node != null else 0.0
					var shard_moved: bool = false
					for sh_step in range(8):
						car._update_crash_detail(0.05)
						if shard_node != null and absf(shard_node.global_position.y - shard_y0) > 0.05:
							shard_moved = true
					var haz_seen: bool = false
					for hz_step in range(50):
						car._update_lamps(1.0 / 60.0)
						if car._ind_left_mat.emission_energy_multiplier > 1.0 and car._ind_right_mat.emission_energy_multiplier > 1.0:
							haz_seen = true
					var settle_seen: bool = false
					var base_pitch: float = car._body_instance.rotation.x
					for st_step in range(16):
						car._update_car_dressing(1.0 / 60.0)
						if absf(car._body_instance.rotation.x - base_pitch) > 0.006:
							settle_seen = true
					crashdetail_ok = shard_seen and shard_moved and haz_seen
					settle_ok = settle_seen
					car.damage = 60.0
					car._update_lamps(1.0 / 60.0)
					var cracked_seen: bool = car._lamp_broken and car._body_instance.get_surface_override_material(4) != null
					car.damage = 0.0
					car._update_lamps(1.0 / 60.0)
					lampdmg_ok = cracked_seen and not car._lamp_broken
					car.damage = 90.0
					car._update_wheel_visuals()
					var squashed: bool = car._wheel_spins[0].scale.y < 0.9
					car.damage = 0.0
					car._update_wheel_visuals()
					deflate_ok = squashed and car._wheel_spins[0].scale.y > 0.97
					car.respawn()
				var lamps_ok: bool = false
				var dress_ok: bool = false
				var camfeel_ok: bool = false
				if car != null:
					car.respawn()
					car.braking = true
					for lamp_step in range(14):
						car._update_lamps(1.0 / 60.0)
					var brake_peak: float = car._brake_material.emission_energy_multiplier
					car.braking = false
					car.gear = -1
					car.steer_input = 0.0
					car.steer_input = 1.0
					var ind_seen: bool = false
					for lamp_step2 in range(60):
						car._update_lamps(1.0 / 60.0)
						if car._ind_right_mat != null and car._ind_right_mat.emission_energy_multiplier > 1.0:
							ind_seen = true
					lamps_ok = brake_peak > 3.0 and ind_seen and car._reverse_material != null and car._reverse_material.emission_energy_multiplier > 2.0
					car.gear = 1
					car.steer_input = 0.0
					car.throttle = 1.0
					for dress_step in range(30):
						car._update_car_dressing(1.0 / 60.0)
					var pitch_hit: bool = car._body_instance.rotation.x > 0.006
					car.throttle = 0.0
					car.road_wetness = 0.9
					var wiper_seen: bool = car._wiper_pivot != null
					if wiper_seen:
						var wiper_min: float = car._wiper_pivot.rotation.z
						var wiper_max: float = wiper_min
						for dress_step2 in range(120):
							car._update_car_dressing(1.0 / 60.0)
							wiper_min = minf(wiper_min, car._wiper_pivot.rotation.z)
							wiper_max = maxf(wiper_max, car._wiper_pivot.rotation.z)
						wiper_seen = wiper_max - wiper_min > 0.3
					dress_ok = pitch_hit and wiper_seen
					car.road_wetness = 0.0
					car._update_car_dressing(0.5)
					if camera_rig != null:
						if camera_rig.target == null:
							camera_rig.target = car
						camera_rig._prev_gear = 2
						car.gear = 3
						camera_rig._tick_kick(0.016)
						var kick_after: float = camera_rig._kick
						camera_rig._tick_kick(0.8)
						camfeel_ok = kick_after > 0.5 and camera_rig._kick < kick_after
					car.respawn()
				var ac_ok: bool = _ac_count >= 5
				var roofs_ok: bool = _tower_count >= 2 and _beacon_nodes.size() >= 4 and _chimney_count >= 2
				var chimney_ok: bool = not _chimney_puffs.is_empty() and _beacon_nodes.size() > 0
				var crane_rmin: float = 0.0
				var crane_rmax: float = 0.0
				if chimney_ok:
					var bk_min: float = _beacon_nodes[0].scale.x
					var bk_max: float = bk_min
					var puff0: MeshInstance3D = (_chimney_puffs[0] as Dictionary)["node"] as MeshInstance3D
					var puff_min: float = puff0.position.y
					var puff_max: float = puff_min
					if _crane_pivot != null:
						crane_rmin = _crane_pivot.rotation.z
						crane_rmax = crane_rmin
					for roof_step in range(10):
						_update_rooftops(0.6)
						bk_min = minf(bk_min, _beacon_nodes[0].scale.x)
						bk_max = maxf(bk_max, _beacon_nodes[0].scale.x)
						puff_min = minf(puff_min, puff0.position.y)
						puff_max = maxf(puff_max, puff0.position.y)
						if _crane_pivot != null:
							crane_rmin = minf(crane_rmin, _crane_pivot.rotation.z)
							crane_rmax = maxf(crane_rmax, _crane_pivot.rotation.z)
					chimney_ok = bk_max - bk_min > 0.08 and puff_max - puff_min > 0.8
				var crane_ok: bool = _crane_pivot != null and crane_rmax - crane_rmin > 0.01
				var gardensigns_ok: bool = _garden_count >= 2 and _sign_count >= 4 and _billboard_count >= 2 and _escape_count >= 2
				var skyline_ok: bool = _skyline_boxes >= 35 and _mountain_count >= 4
				var intro_ok: bool = _intro_cam != null and _intro_layer != null and not _intro_active
				var roadreset_ok: bool = false
				var footreset_ok: bool = false
				if car != null and player != null:
					var rr_saved: Vector3 = player.global_position
					car.respawn()
					car.global_position.y -= 0.9
					car.reset_to_road()
					roadreset_ok = car.chassis_clearance() > -0.1 and car.global_transform.basis.y.y > 0.9
					player.teleport_on_foot(car.global_position + Vector3(30.0, 0.0, 30.0))
					player.global_position.y -= 5.0
					_reset_player_on_foot()
					var feet_ground: float = WorldData.driving_surface_height(Vector2(player.global_position.x, player.global_position.z))
					footreset_ok = player.global_position.y >= feet_ground - 0.01 and player.global_position.y > -2.0
					player.teleport_on_foot(rr_saved)
					car.respawn()
				var wedge_ok: bool = false
				var stuck_ok: bool = false
				if car != null:
					var wedge_fired: Array[bool] = [false]
					var wedge_handler: Callable = func() -> void: wedge_fired[0] = true
					car.stuck_recovery_requested.connect(wedge_handler)
					car.respawn()
					car.global_position.y -= 0.9
					for wedge_step in range(60):
						car._update_wedge_recovery(1.0 / 60.0)
					wedge_ok = car.chassis_clearance() > -0.25
					car.global_transform = Transform3D(Basis(Vector3(1.0, 0.0, 0.0), 1.2), car.global_position)
					car.linear_velocity = Vector3.ZERO
					car.angular_velocity = Vector3.ZERO
					for stuck_step in range(420):
						car._update_wedge_recovery(1.0 / 60.0)
					stuck_ok = wedge_fired[0]
					car.stuck_recovery_requested.disconnect(wedge_handler)
					car.respawn()
				var glasshouse_ok: bool = not _glasshouse_dials.is_empty()
				if glasshouse_ok:
					var ghdr0: float = (_glasshouse_dials[0] as Node3D).rotation.z
					_update_glasshouse(1.6)
					glasshouse_ok = absf((_glasshouse_dials[0] as Node3D).rotation.z - ghdr0) > 0.01
				var trawler_ok: bool = _trawler != null and _trawler_gulls.size() >= 3
				if trawler_ok:
					var trp0: Vector3 = _trawler.position
					var trg0: Node3D = (_trawler_gulls[0] as Dictionary)["node"] as Node3D
					var trgp0: Vector3 = trg0.position
					_update_trawler(15.0)
					trawler_ok = _trawler.position.distance_to(trp0) > 30.0 and trg0.position.distance_to(trgp0) > 3.0
				var shower_ok: bool = _shower_cone != null
				if shower_ok:
					var shs0: float = _shower_cone.scale.x
					_update_beach_shower(0.8)
					shower_ok = absf(_shower_cone.scale.x - shs0) > 0.01
				var bonfire_ok: bool = _bonfire_smoke.size() >= 4 and _ember != null
				if bonfire_ok:
					var bfnode0: MeshInstance3D = (_bonfire_smoke[0] as Dictionary)["node"] as MeshInstance3D
					var bfp0: Vector3 = bfnode0.position
					_update_bonfire(3.0)
					bonfire_ok = bfnode0.position.distance_to(bfp0) > 0.8
				var rowboat_ok: bool = _rowboat != null
				if rowboat_ok:
					var rby_min: float = _rowboat.position.y
					var rby_max: float = _rowboat.position.y
					for rb_step in range(6):
						_update_rowboat(0.7)
						rby_min = minf(rby_min, _rowboat.position.y)
						rby_max = maxf(rby_max, _rowboat.position.y)
					rowboat_ok = rby_max - rby_min > 0.03
				var bow_ok: bool = _fountain_bow != null and _bow_mats.size() >= 3
				if bow_ok:
					_update_fountain(0.1)
					bow_ok = _bow_mats[0].albedo_color.a > 0.05
				var taichi_ok: bool = _taichi_arms.size() >= 3
				if taichi_ok:
					var tcarm: Node3D = (_taichi_arms[0] as Dictionary)["r"] as Node3D
					if tcarm == null:
						taichi_ok = false
					else:
						var tar0: float = tcarm.rotation.x
						_update_taichi(2.0)
						taichi_ok = absf(tcarm.rotation.x - tar0) > 0.05
				var festkite_ok: bool = _festkites.size() >= 2
				if festkite_ok:
					var fk0: Node3D = (_festkites[0] as Dictionary)["kite"] as Node3D
					var fkp0: Vector3 = fk0.position
					_update_festival_kites(2.0)
					festkite_ok = fk0.position.distance_to(fkp0) > 1.5
				var busstop_ok: bool = _bus_waiter != null
				if busstop_ok:
					var bwy0: float = _bus_waiter.rotation.y
					_update_bus_stop(2.2)
					busstop_ok = absf(_bus_waiter.rotation.y - bwy0) > 0.03
				var dolphin_ok: bool = _dolphins.size() >= 2
				if dolphin_ok:
					var dlnode0: Node3D = (_dolphins[0] as Dictionary)["node"] as Node3D
					var dlp0: Vector3 = dlnode0.position
					_update_dolphins(9.0)
					dolphin_ok = dlnode0.position.distance_to(dlp0) > 15.0
				var castle_ok: bool = _castle_flags.size() >= 2
				if castle_ok:
					var cflag0: Node3D = _castle_flags[0]
					var cf_min: float = cflag0.rotation.y
					var cf_max: float = cflag0.rotation.y
					for cf_step in range(9):
						_update_sandcastles(0.45)
						cf_min = minf(cf_min, cflag0.rotation.y)
						cf_max = maxf(cf_max, cflag0.rotation.y)
					castle_ok = cf_max - cf_min > 0.1
				var glider_ok: bool = _glider != null and _glider_pilot != null
				if glider_ok:
					var glp0: Vector3 = _glider.position
					_update_paraglider(10.0)
					glider_ok = _glider.position.distance_to(glp0) > 20.0
				var mist_ok: bool = _mists.size() >= 5 and _mist_mat != null
				if mist_ok:
					var mnode0: MeshInstance3D = (_mists[0] as Dictionary)["node"] as MeshInstance3D
					_update_mist(0.0)
					var mp0: Vector3 = mnode0.position
					_mist_override = 0.85
					_update_mist(2.0)
					_mist_override = -1.0
					mist_ok = mnode0.position.distance_to(mp0) > 1.0 and _mist_mat.albedo_color.a > 0.04
				var flock_ok: bool = _flock_birds.size() >= 5
				if flock_ok:
					var fbnode0: Node3D = (_flock_birds[0] as Dictionary)["node"] as Node3D
					var fp0: Vector3 = fbnode0.position
					_update_flock(6.0)
					flock_ok = fbnode0.position.distance_to(fp0) > 150.0
				var duck_ok: bool = _ducks.size() >= 3
				if duck_ok:
					var dnode0: Node3D = (_ducks[0] as Dictionary)["node"] as Node3D
					_update_ducks(0.1)
					var dp0: Vector3 = dnode0.position
					_update_ducks(6.0)
					duck_ok = dnode0.position.distance_to(dp0) > 2.0
				var ice_ok: bool = _ice_sign != null
				if ice_ok:
					var isr0: float = _ice_sign.rotation.y
					_update_icecream_cart(1.2)
					ice_ok = absf(_ice_sign.rotation.y - isr0) > 0.2
				var lg_ok: bool = _lg_flag != null
				if lg_ok:
					var lyr0: float = _lg_flag.rotation.y
					_update_lifeguard_tower(0.8)
					lg_ok = absf(_lg_flag.rotation.y - lyr0) > 0.03
				var fw_ok: bool = _fw_root != null and _fw_frags.size() >= 12
				if fw_ok:
					_launch_firework()
					_update_fireworks(0.45)
					var fnode: MeshInstance3D = (_fw_frags[0] as Dictionary)["node"] as MeshInstance3D
					fw_ok = _fw_active >= 0.0 and fnode.position.length() > 3.0
					_fw_active = -1.0
					_fw_root.visible = false
				var blimp_ok: bool = _blimp != null
				if blimp_ok:
					var bp0: Vector3 = _blimp.position
					_update_blimp(15.0)
					blimp_ok = _blimp.position.distance_to(bp0) > 20.0
				var carousel_ok: bool = _carousel_top != null and _carousel_horses.size() >= 4
				if carousel_ok:
					var cr0: float = _carousel_top.rotation.y
					_update_carousel(0.8)
					carousel_ok = absf(_carousel_top.rotation.y - cr0) > 0.05
				var ferris_ok: bool = _wheel_rim != null and _wheel_cabins.size() >= 6
				if ferris_ok:
					var wr0: float = _wheel_rim.rotation.z
					_update_ferris_wheel(2.0)
					ferris_ok = absf(_wheel_rim.rotation.z - wr0) > 0.02
				var pedalo_ok: bool = _pedalos.size() >= 2
				if pedalo_ok:
					var pnode0: Node3D = (_pedalos[0] as Dictionary)["node"] as Node3D
					var py0: float = pnode0.position.y
					_update_pedalos(0.7)
					pedalo_ok = absf(pnode0.position.y - py0) > 0.002
				var volley_ok: bool = _volley_ball != null
				if volley_ok:
					var vb0: Vector3 = _volley_ball.position
					_update_volleyball(0.8)
					volley_ok = _volley_ball.position.distance_to(vb0) > 0.5
				var yacht_ok: bool = _yacht != null
				if yacht_ok:
					var yp0: Vector3 = _yacht.position
					_update_yacht(8.0)
					yacht_ok = _yacht.position.distance_to(yp0) > 5.0
				var kite_ok: bool = _kiter != null and _kiter_kite != null
				if kite_ok:
					var kp0: Vector3 = _kiter.position
					_update_kitesurfer(3.0)
					kite_ok = _kiter.position.distance_to(kp0) > 5.0
				var buoy_ok: bool = _buoys.size() >= 3
				if buoy_ok:
					var bnode0: Node3D = (_buoys[0] as Dictionary)["node"] as Node3D
					var byy0: float = bnode0.position.y
					_update_buoys(0.9)
					buoy_ok = absf(bnode0.position.y - byy0) > 0.002
				var gulls_ok: bool = _perched_gulls.size() >= 2
				if gulls_ok:
					var gnode0: Node3D = (_perched_gulls[0] as Dictionary)["node"] as Node3D
					var gyaw0: float = gnode0.rotation.y
					_update_perched_gulls(0.8)
					gulls_ok = absf(gnode0.rotation.y - gyaw0) > 0.005
				var fisher_ok: bool = _fisherman != null and _bobber != null
				if fisher_ok:
					var by0: float = _bobber.position.y
					_update_fisherman(0.7)
					fisher_ok = absf(_bobber.position.y - by0) > 0.005
				var ferry_ok: bool = _ferry != null
				if ferry_ok:
					var fp0: Vector3 = _ferry.position
					_update_ferry(2.0)
					ferry_ok = _ferry.position.distance_squared_to(fp0) > 0.04
				var cart_ok: bool = _hotdog_cart != null and _cart_vendor != null
				var cat_ok: bool = _cat != null and _cat_tail != null
				if cat_ok:
					var tail0: float = _cat_tail.rotation.y
					_update_cat(0.7)
					cat_ok = absf(_cat_tail.rotation.y - tail0) > 0.01
				var bell_ok: bool = false
				_ring_bell(2)
				var bells0: int = _bells_played
				_update_bells(0.1)
				bell_ok = _bells_played == bells0 + 1
				_bell_strikes_left = 0
				var beach_ok: bool = _beach_sets >= 3
				var busker_ok: bool = _busker != null and _busker.has_guitar()
				if busker_ok:
					_busker_note_timer = 0.0
					var notes0: int = _busker_notes_played
					_update_busker(0.1, true)
					busker_ok = _busker_notes_played == notes0 + 1
				var bag_ok: bool = false
				var bag_ped := PedMesh.new()
				bag_ped.setup(Color(0.5, 0.5, 0.5), Color(0.2, 0.2, 0.2), Color(0.7, 0.5, 0.4), Color(0.1, 0.1, 0.1), false, 3, 7)
				bag_ok = bag_ped.has_bag()
				bag_ped.free()
				var steam_ok: bool = _steam_vents.size() >= 2
				if steam_ok:
					var puff0: MeshInstance3D = (_steam_vents[0] as Dictionary)["puff"] as MeshInstance3D
					var sc0: Vector3 = puff0.scale
					_update_steam(0.5)
					steam_ok = puff0.scale.distance_squared_to(sc0) > 0.001
				var turbine_ok: bool = _turbine_hubs.size() >= 2
				if turbine_ok:
					var ta0: float = _turbine_angle
					_update_turbines(0.5)
					turbine_ok = _turbine_angle > ta0 + 0.05
				var lighthouse_ok: bool = _lighthouse_beam != null
				if lighthouse_ok:
					var lr0: float = _lighthouse_beam.rotation.y
					_update_lighthouse(0.5)
					lighthouse_ok = absf(_lighthouse_beam.rotation.y - lr0) > 0.01
				var umb_ok: bool = false
				if people != null:
					people.set_rain_umbrellas(true)
					umb_ok = people.umbrellas_up() > 0
					people.set_rain_umbrellas(false)
					umb_ok = umb_ok and people.umbrellas_up() == 0
				var extra_ok: bool = _selftest_focus_on and _selftest_focus_off and map_ok and help_ok and peds_ok and boats_ok and rob_ok and new_ok and umb_ok and balloon_ok and turbine_ok and lighthouse_ok and bag_ok and steam_ok and pigeon_ok and busker_ok and beach_ok and cat_ok and bell_ok and cart_ok and ferry_ok and gulls_ok and fisher_ok and buoy_ok and yacht_ok and kite_ok and pedalo_ok and volley_ok and fountain_ok and ferris_ok and blimp_ok and carousel_ok and palm_ok and fw_ok and ice_ok and lg_ok and duck_ok and leaf_ok and flock_ok and mist_ok and devil_ok and mote_ok and plane_ok and glider_ok and statue_ok and playground_ok and flykite_ok and castle_ok and kayak_ok and cargo_ok and whale_ok and dolphin_ok and van_ok and stall_ok and busstop_ok and postbox_ok and bike_ok and balloon2_ok and festkite_ok and gust_ok and crab_ok and dogwalk_ok and taichi_ok and lampglow_ok and wetpaint_ok and ferrylight_ok and bow_ok and regatta_ok and windsock_ok and rowboat_ok and pelican_ok and cottage_ok and cormorant_ok and bonfire_ok and clock_ok and boardwalk_ok and shack_ok and shower_ok and trawler_ok and glasshouse_ok and wedge_ok and stuck_ok and roadreset_ok and footreset_ok and intro_ok and ac_ok and roofs_ok and chimney_ok and gardensigns_ok and skyline_ok and crane_ok and lamps_ok and dress_ok and camfeel_ok and crashdetail_ok and doorpop_ok and lampdmg_ok and deflate_ok and settle_ok and dive_ok and twirl_ok and busqueue_ok and cross_ok and photo_ok and zombie_ok and kid_ok and foodqueue_ok and shelter_ok and temper_ok and rush_ok and overtake_ok and wetlive_ok and driftsmoke_ok and backfire_ok and furniture_ok and beam_ok and glare_ok and bundles_ok and bundlecol_ok and ramps_ok and shopfront_ok and npcfx_ok and npcsmoke_ok and gunpanic_ok and brakeheat_ok and cafe_ok and driftcam_ok and driftamt_ok and paintpat_ok and festoon_ok and tramlamp_ok and ripple_ok and site_ok and delivery_ok and flashlight_ok and flame_ok and brakedust_ok and limiter_ok and brakepool_ok and works_ok and cyclist_ok and cycmove_ok and wrongway_ok and sweeper_ok and photofilter_ok and taxi_ok and jetty_ok and swimmer_ok and swimove_ok and tower_ok and volley_ok and ute_ok and dog_ok and dogmove_ok and skate_ok and picnic_ok and pothole_ok and skatemove_ok and matpack_ok and frontdetail_ok and realism2_ok and yarddetail_ok and aptdock_ok and b30_ok and b31_ok and jogger_ok and jogmove_ok and surfer_ok and surfermove_ok and b33_ok and pram_ok and prammove_ok and chair_ok and chairmove_ok and b35_ok and banner_ok and roofload_ok and b37_ok and blade_ok and blademove_ok and scooter_ok2 and scootermove_ok and utecanopy_ok and flag_ok2 and tradie_ok and tradiemove_ok and tourist_ok and touristsway_ok and b41_ok and deliv_ok2 and feedr_ok and peck_ok3 and b43_ok and b44_ok and b45_ok and b46_ok and b47_ok and b48_ok and b49_ok and b50_ok and b51_ok and b52_ok and b53_ok and b54_ok and b55_ok and b56_ok and b57_ok and b58_ok and b59_ok and b60_ok and b61_ok and b62_ok and b63_ok and b64_ok and b65_ok and b66_ok and b67_ok and b68_ok and b69_ok and b70_ok and b71_ok and b72_ok and b73_ok and b74_ok and b75_ok and b76_ok and b77_ok and b78_ok and b79_ok and b80_ok and b81_ok and b82_ok and b83_ok and b84_ok and b85_ok and b86_ok and b87_ok and b88_ok and b89_ok and b90_ok and b91_ok and b92_ok and b93_ok and b94_ok and b95_ok and b96_ok and b97_ok and b98_ok and b99_ok and b100_ok and b101_ok and b102_ok and b103_ok and b104_ok and b105_ok and b106_ok and b107_ok and b108_ok and b109_ok and b110_ok and b111_ok and b112_ok and b113_ok and b115_ok and b117_ok
				print("SELFTEST worldperf slice=%s gates=%s realism=%s roadlookup=%s perf=%s introfix=%s padtext=%s physics=%s installok=%s collider=%s query=%s budget=%s tricount=%s home_ms=%.0f home_tris=%d home_cols=%d" % [str(slice_ok3), str(gate_ok3), str(realism_ok3), str(roadlookup_ok3), str(perf_ok3), str(introfix_ok3), str(padtext_ok3), str(physics_ok3), str(installok3), str(colliderok3), str(queryok3), str(budgetok3), str(tricount_ok3), home_ms, home_tris, home_cols])
				print("SELFTEST world focus_on=%s focus_off=%s map_ok=%s pause_help_ok=%s peds=%d footpath_ok=%s boats=%d water_ok=%s robberies=%d robberies_ok=%s umb=%s balloon=%s turbines=%s lighthouse=%s bags=%s steam=%s pigeons=%s busker=%s beach=%s beachtried=%d cat=%s bell=%s cart=%s ferry=%s gulls=%s fisher=%s buoy=%s yacht=%s kite=%s pedalo=%s volley=%s fountain=%s ferris=%s blimp=%s carousel=%s palm=%s fw=%s ice=%s lg=%s duck=%s leaf=%s flock=%s mist=%s devil=%s mote=%s plane=%s glider=%s statue=%s playground=%s flykite=%s castle=%s kayak=%s cargo=%s whale=%s dolphin=%s van=%s stall=%s busstop=%s postbox=%s bike=%s balloon2=%s festkite=%s gust=%s crab=%s dogwalk=%s taichi=%s lampglow=%s wetpaint=%s ferrylight=%s bow=%s regatta=%s windsock=%s rowboat=%s pelican=%s cottage=%s cormorant=%s bonfire=%s clock=%s boardwalk=%s shack=%s shower=%s trawler=%s glasshouse=%s wedge=%s stuck=%s roadreset=%s footreset=%s intro=%s acunits=%s roofs=%s chimney=%s gardensigns=%s skyline=%s crane=%s lamps=%s dress=%s camfeel=%s crashdetail=%s doorpop=%s lampdmg=%s deflate=%s settle=%s dive=%s twirl=%s busqueue=%s cross=%s photo=%s zombie=%s kid=%s foodqueue=%s shelter=%s temper=%s rush=%s overtake=%s wetlive=%s driftsmoke=%s backfire=%s furniture=%s beam=%s glare=%s bundles=%s bundlecol=%s ramps=%s shops=%s npcfx=%s npcsmoke=%s gunpanic=%s brakeheat=%s cafe=%s driftcam=%s driftamt=%s paintpat=%s festoon=%s tramlamp=%s ripple=%s site=%s delivery=%s flashlight=%s flame=%s brakedust=%s limiter=%s brakepool=%s works=%s cyclist=%s cycmove=%s wrongway=%s sweeper=%s photofilter=%s taxi=%s jetty=%s swimmer=%s swimove=%s tower=%s volley=%s ute=%s dog=%s dogmove=%s skate=%s picnic=%s pothole=%s skatemove=%s matpack=%s frontdetail=%s realism2=%s yarddetail=%s aptdock=%s b30=%s b31=%s jogger=%s jogmove=%s surfer=%s surfermove=%s b33=%s pram=%s prammove=%s chair=%s chairmove=%s b35=%s banner=%s roofload=%s b37=%s carp=%s perg=%s shed=%s blade=%s blademove=%s scooter=%s scootermove=%s utecanopy=%s flag=%s tradie=%s tradiemove=%s tourist=%s touristsway=%s b41=%s awn=%s dish=%s delivery=%s feeder=%s peck=%s b43=%s saw=%s spire=%s mansard=%s bulk=%s lean=%s skill=%s pool=%s cone=%s shopawn=%s ridge=%s fascia=%s gambrel=%s velux=%s whirly=%s hood=%s cat=%s pipevents=%s butterfly=%s deck=%s archwin=%s lantern=%s apterrace=%s oriel=%s poles=%s wires=%s parkedcars=%s newsbox=%s humps=%s bikelanes=%s buslanes=%s medians=%s soundwalls=%s guardrails=%s grates=%s signs=%s library=%s extstair=%s balscreens=%s billboards=%s elevtanks=%s gnomes=%s kerbbins=%s beacons=%s offleash=%s offleashmove=%s ladders=%s childseats=%s sunbathers=%s pplates=%s prom=%s prommove=%s bikeracks=%s bullbars=%s detectorist=%s spotlights=%s drone=%s dronemove=%s kayaks=%s twodogs=%s trayboards=%s beachx=%s headache=%s sandcastle=%s shoulder=%s toolboxes=%s spoilers=%s tint=%s frisbee=%s bumpers=%s easel=%s rails=%s surfflags=%s towbars=%s sup=%s supmove=%s nudge=%s gym=%s snorkel=%s chess=%s sidesteps=%s butterfly=%s fin=%s unicycle=%s rwiper=%s bubbles=%s bprot=%s vault=%s lightbar=%s balancebike=%s awnings=%s gardener=%s mudflaps=%s reader=%s whip=%s chalk=%s lampcovers=%s hula=%s visors=%s badminton=%s exhaust=%s pogo=%s spare=%s cartwheel=%s scoop=%s wedding=%s jerrycan=%s koala=%s diffuser=%s cycldog=%s sunroof=%s bubbler=%s reartint=%s sundial=%s stripes=%s rotunda=%s accuracy=%s homegates=%s slice=%s sidestripe=%s maypole=%s introfix=%s padtext=%s realism=%s physics=%s roadlookup=%s installok=%s collider=%s query=%s budget=%s tricount=%s home_ms=%.0f home_tris=%d home_cols=%d castles=%d" % [
					str(_selftest_focus_on), str(_selftest_focus_off), str(map_ok), str(help_ok),
					people.ped_count(), str(peds_ok), boats.boat_count(), str(boats_ok),
					robberies.spot_count(), str(rob_ok), str(umb_ok), str(balloon_ok), str(turbine_ok), str(lighthouse_ok), str(bag_ok), str(steam_ok), str(pigeon_ok), str(busker_ok), str(beach_ok), _beach_tried, str(cat_ok), str(bell_ok), str(cart_ok), str(ferry_ok), str(gulls_ok), str(fisher_ok), str(buoy_ok), str(yacht_ok), str(kite_ok), str(pedalo_ok), str(volley_ok), str(fountain_ok), str(ferris_ok), str(blimp_ok), str(carousel_ok), str(palm_ok), str(fw_ok), str(ice_ok), str(lg_ok), str(duck_ok), str(leaf_ok), str(flock_ok), str(mist_ok), str(devil_ok), str(mote_ok), str(plane_ok), str(glider_ok), str(statue_ok), str(playground_ok), str(flykite_ok), str(castle_ok), str(kayak_ok), str(cargo_ok), str(whale_ok), str(dolphin_ok), str(van_ok), str(stall_ok), str(busstop_ok), str(postbox_ok), str(bike_ok), str(balloon2_ok), str(festkite_ok), str(gust_ok), str(crab_ok), str(dogwalk_ok), str(taichi_ok), str(lampglow_ok), str(wetpaint_ok), str(ferrylight_ok), str(bow_ok), str(regatta_ok), str(windsock_ok), str(rowboat_ok), str(pelican_ok), str(cottage_ok), str(cormorant_ok), str(bonfire_ok), str(clock_ok), str(boardwalk_ok), str(shack_ok), str(shower_ok), str(trawler_ok), str(glasshouse_ok), str(wedge_ok), str(stuck_ok), str(roadreset_ok), str(footreset_ok), str(intro_ok), str(ac_ok), str(roofs_ok), str(chimney_ok), str(gardensigns_ok), str(skyline_ok), str(crane_ok), str(lamps_ok), str(dress_ok), str(camfeel_ok), str(crashdetail_ok), str(doorpop_ok), str(lampdmg_ok), str(deflate_ok), str(settle_ok), str(dive_ok), str(twirl_ok), str(busqueue_ok), str(cross_ok), str(photo_ok), str(zombie_ok), str(kid_ok), str(foodqueue_ok), str(shelter_ok), str(temper_ok), str(rush_ok), str(overtake_ok), str(wetlive_ok), str(driftsmoke_ok), str(backfire_ok), str(furniture_ok), str(beam_ok), str(glare_ok), str(bundles_ok), str(bundlecol_ok), str(ramps_ok), str(shopfront_ok), str(npcfx_ok), str(npcsmoke_ok), str(gunpanic_ok), str(brakeheat_ok), str(cafe_ok), str(driftcam_ok), str(driftamt_ok), str(paintpat_ok), str(festoon_ok), str(tramlamp_ok), str(ripple_ok), str(site_ok), str(delivery_ok), str(flashlight_ok), str(flame_ok), str(brakedust_ok), str(limiter_ok), str(brakepool_ok), str(works_ok), str(cyclist_ok), str(cycmove_ok), str(wrongway_ok), str(sweeper_ok), str(photofilter_ok), str(taxi_ok), str(jetty_ok), str(swimmer_ok), str(swimove_ok), str(tower_ok), str(volley_ok), str(ute_ok), str(dog_ok), str(dogmove_ok), str(skate_ok), str(picnic_ok), str(pothole_ok), str(skatemove_ok), str(matpack_ok), str(frontdetail_ok), str(realism2_ok), str(yarddetail_ok), str(aptdock_ok), str(b30_ok), str(b31_ok), str(jogger_ok), str(jogmove_ok), str(surfer_ok), str(surfermove_ok), str(b33_ok), str(pram_ok), str(prammove_ok), str(chair_ok), str(chairmove_ok), str(b35_ok), str(banner_ok), str(roofload_ok), str(b37_ok), str(carp_ok2), str(perg_ok2), str(shed_ok2), str(blade_ok), str(blademove_ok), str(scooter_ok2), str(scootermove_ok), str(utecanopy_ok), str(flag_ok2), str(tradie_ok), str(tradiemove_ok), str(tourist_ok), str(touristsway_ok), str(b41_ok), str(awn_ok2), str(dish_ok2), str(deliv_ok2), str(feedr_ok), str(peck_ok3), str(b43_ok), str(saw_ok2), str(spire_ok2), str(mansard_ok2), str(bulk_ok2), str(lean_ok2), str(skill_ok3), str(pool_ok3), str(cone_ok3), str(shopawn_ok3), str(ridge_ok3), str(fascia_ok3), str(gamb_ok3), str(velux_ok3), str(whirly_ok3), str(hood_ok3), str(cat_ok3), str(pipevent_ok3), str(butterfly_ok3), str(deck_ok3), str(arch_ok3), str(lantern_ok3), str(apterrace_ok3), str(oriel_ok3), str(pole_ok3), str(wire_ok3), str(parkcar_ok3), str(newsbox_ok3), str(hump_ok3), str(bikelane_ok3), str(buslane_ok3), str(median_ok3), str(soundwall_ok3), str(guardrail_ok3), str(grate_ok3), str(sign_ok3), str(library_ok3), str(extstair_ok3), str(balscreen_ok3), str(billboard_ok3), str(elevtank_ok3), str(gnome_ok3), str(kerbbin_ok3), str(beacon_ok3), str(offleash_ok3), str(offleashmove_ok3), str(ladder_ok3), str(childseat_ok3), str(sun_ok3), str(pplate_ok3), str(prom_ok4), str(prommove_ok4), str(bikerack_ok3), str(bullbar_ok3), str(det_ok3), str(spot_ok3), str(drone_ok3), str(dronemove_ok3), str(kayak_ok3), str(twodogs_ok3), str(trayboard_ok3), str(beachx_ok3), str(headache_ok3), str(dig_ok3), str(shoulder_ok3), str(toolbox_ok3), str(spoiler_ok3), str(tint_ok3), str(frisbee_ok3), str(bumper_ok3), str(easel_ok3), str(brail_ok3), str(surf_flag_ok3), str(towbar_ok3), str(sup_ok3), str(supmove_ok3), str(nudge_ok3), str(gym_ok3), str(snorkel_ok3), str(chess_ok3), str(sidestep_ok3), str(bfly_ok3), str(fin_ok3), str(uni_ok3), str(rwiper_ok3), str(bubble_ok3), str(bprot_ok3), str(vault_ok3), str(lightbar_ok3), str(balance_ok3), str(awning_ok3), str(hose_ok3), str(mudflap_ok3), str(reader_ok3), str(whip_ok3), str(chalk_ok3), str(lampcover_ok3), str(hula_ok3), str(visor_ok3), str(badm_ok3), str(exhaust_ok3), str(pogo_ok3), str(spare_ok3), str(cart_ok3), str(scoop_ok3), str(bride_ok3), str(jerry_ok3), str(koala_ok3), str(diffuser_ok3), str(cycldog_ok3), str(sunroof_ok3), str(bubbler_ok3), str(reartint_ok3), str(sundial_ok3), str(stripes_ok3), str(rotunda_ok3), str(acc_ok3), str(gate_ok3), str(slice_ok3), str(sidestripe_ok3), str(maypole_ok3), str(introfix_ok3), str(padtext_ok3), str(realism_ok3), str(physics_ok3), str(roadlookup_ok3), str(installok3), str(colliderok3), str(queryok3), str(budgetok3), str(tricount_ok3), home_ms, home_tris, home_cols, _castle_flags.size()
				])
				print("SELFTEST upgrade shops=%d home_ok=%s enter_ok=%s wheel_ok=%s unarmed_ok=%s help_hidden_ok=%s map_close_ok=%s map_ctrl_ok=%s places_ok=%s real_lock_ok=%s heat_ok=%s quality_ok=%s trim_ok=%s fps_label=%s new_ok=%s extra_ok=%s" % [
					shops_n, str(home_ok), str(enter_ok), str(wheel_ok and rearm_ok), str(unarmed_ok),
					str(help_hidden_ok), str(map_close_ok), str(map_ctrl_ok), str(places_ok), str(real_lock_ok), str(heat_ok), str(quality_ok), str(trim_ok), hud.fps_text(), str(new_ok), str(extra_ok)
				])
				_selftest_extra_ok = extra_ok
				# ---- staged tests on real physics frames: enter the house, stay
				# inside, leave, close the phone with B, play the mission, traffic --
				if in_vehicle and car.speed_kmh <= 12.0:
					_try_exit_vehicle()
				shops.force_leave()
				robberies.force_leave()
				home.at_home = false
				home.home_level = 0
				player.teleport_on_foot(home.door_pos())
				_selftest_mission_cash_before = player.cash
				_selftest_mission_setup_ok = mission != null and mission.step == MissionManager.STEP_MEET \
					and mission.actors_ready() and people.actor_exists("finn") and people.actor_exists("oscar") \
					and mission.gyg_built() and mission.meet_clear_of_road() \
					and map_screen.has_objective() and map_screen.objective_world().distance_to(mission.objective_pos()) < 0.05 \
					and mission.gyg_pos().distance_to(home.house_center()) > 50.0 \
					and mission.gyg_center().distance_to(MissionManager.GYG_NODE) < 6.0
				print("SELFTEST mission gyg=%s gyg_home=%.0fm gyg_center=%s gyg_addr=%.1fm built=%s clear=%s" % [
					mission.gyg_pos(), mission.gyg_pos().distance_to(home.house_center()), mission.gyg_center(),
					mission.gyg_center().distance_to(MissionManager.GYG_NODE), str(mission.gyg_built()), str(mission.meet_clear_of_road())
				])
				_interact_pressed()
				_selftest_home_enter_ok = home.at_home and (not in_vehicle) and player.active_on_foot
				_next_selftest_stage(13)
		13:
			if _selftest_stage_time > 1.5:
				_selftest_home_inside_ok = _selftest_home_enter_ok and home.at_home and home.home_level == 1 and (not in_vehicle) and player.active_on_foot \
					and player.global_position.distance_to(home.interior_spawn_pos()) < 1.2 \
					and not WorldData.is_water(Vector2(player.global_position.x, player.global_position.z))
				# House life: stairs up and down, and a chat with Leah, then Zara upstairs.
				_selftest_home_life_ok = _selftest_home_inside_ok and _selftest_home_life()
				player.health = 40.0
				_rest_heal_tick(2.0)
				var heal_ok: bool = player.health > 51.0 and player.health <= Player.MAX_HEALTH
				player.health = Player.MAX_HEALTH
				_selftest_home_life_ok = _selftest_home_life_ok and heal_ok
				# Leave through the inside door: back on Cruikshank St.
				player.teleport_on_foot(home.interior_spawn_pos())
				_interact_pressed()
				_selftest_home_leave_ok = (not home.at_home) and player.active_on_foot \
					and player.global_position.distance_to(home.foot_spawn_pos()) < 0.8
				# Phone: D-pad up opens it, B (map_close) puts it away.
				_toggle_phone()
				var phone_open_ok: bool = phone_ui.visible and player.phone_open
				var b_event: InputEventAction = InputEventAction.new()
				b_event.action = &"map_close"
				b_event.pressed = true
				_input(b_event)
				_selftest_phone_ok = phone_open_ok and (not phone_ui.visible) and (not player.phone_open)
				_close_phone()
				# First mission: meet Finn & Oscar -> rob -> return -> passed.
				var cash0: int = player.cash
				player.teleport_on_foot(mission.gyg_meet_pos())
				_interact_pressed()
				var talk_ok: bool = mission.talking and hud.dialogue_visible() and mission.dialogue_speaker() == "Finn"
				var guard: int = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var step_rob_ok: bool = (not mission.talking) and mission.step == MissionManager.STEP_ROB \
					and (not hud.dialogue_visible()) and map_screen.has_objective() \
					and map_screen.objective_world().distance_to(mission.objective_pos()) < 0.05 \
					and hud.mission_text().begins_with("Hold up the cashier")
				var ridx: int = mission.rob_target_spot()
				step_rob_ok = step_rob_ok and ridx >= 0 and ridx < robberies.spot_count() \
					and not bool((robberies.spots()[ridx] as Dictionary)["robbed"])
				# The robbery result goes through the real handler (cash, heat, mission).
				_on_robbed(450, "Test store", player.global_position)
				var rob_popup_ok: bool = hud.money_popup_text() == "+$450"
				var step_ret_ok: bool = mission.step == MissionManager.STEP_RETURN and wanted_stars >= 1 \
					and map_screen.has_objective() and map_screen.objective_world().distance_to(mission.objective_pos()) < 0.05
				_clear_wanted_state()
				mission.update(0.0, true, 0)
				player.teleport_on_foot(mission.gyg_meet_pos())
				_interact_pressed()
				var ret_talk: bool = mission.talking and mission.dialogue_speaker() == "Finn"
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				# First Day pays out, shows +$600 on the HUD and hands straight
				# over to the second mission: Meet Ishaan at Station Pier.
				var done_ok: bool = mission.completed and mission.step == MissionManager.STEP_ISHAAN_MEET \
					and player.cash == cash0 + 450 + MissionManager.REWARD_CASH \
					and hud.money_popup_text() == "+$%d" % MissionManager.REWARD_CASH \
					and map_screen.has_objective() \
					and map_screen.objective_world().distance_to(mission.objective_pos()) < 0.05 \
					and map_screen.objective_world().distance_to(Vector2(mission.ishaan_meet_pos().x, mission.ishaan_meet_pos().z)) < 0.05 \
					and mission.objective_label() == MissionManager.ISHAAN_LABEL \
					and mission.mission_title() == "MEET ISHAAN" and hud.mission_title_text() == "MEET ISHAAN" \
					and hud.mission_text().begins_with("Drive to Station Pier")
				# After First Day, a chat with Finn & Oscar at GYG must stay open.
				# It used to end on the next frame because the walk-away anchor was
				# already Ishaan's spot at the pier.
				player.teleport_on_foot(mission.gyg_meet_pos())
				_interact_pressed()
				var flavor_ok: bool = mission.talking and mission.dialogue_speaker() == "Finn"
				mission.update(0.05, true, 0)
				_update_mission(0.05)
				flavor_ok = flavor_ok and mission.talking and hud.dialogue_visible()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				flavor_ok = flavor_ok and (not mission.talking) and mission.step == MissionManager.STEP_ISHAAN_MEET
				# Second mission: Ishaan waits at the Station Pier entrance, on
				# the footpath by the pier approach road near the real gatehouse.
				# Liam walks up, talks and gets paid; the HUD shows +$350.
				var ishaan_setup_ok: bool = mission.ishaan_ready() and mission.ishaan_spot_clear() \
					and mission.ishaan_pier_distance() < 100.0 \
					and mission.ishaan_pos.distance_to(home.house_center()) > 50.0 \
					and mission.ishaan_pos.distance_to(mission.gyg_pos()) > 50.0
				player.teleport_on_foot(mission.ishaan_meet_pos())
				var ishaan_hint: String = mission.hint_at(player.global_position, true)
				_interact_pressed()
				var ishaan_talk: bool = mission.talking and hud.dialogue_visible() and mission.dialogue_speaker() == "Ishaan"
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var ishaan_done_ok: bool = ishaan_talk and ishaan_hint.begins_with("Y") and ishaan_hint.contains("Ishaan") \
					and mission.completed_ishaan and mission.step == MissionManager.STEP_ISHAAN_DONE \
					and (not mission.talking) and (not hud.dialogue_visible()) and (not map_screen.has_objective()) \
					and player.cash == cash0 + 450 + MissionManager.REWARD_CASH + MissionManager.ISHAAN_REWARD \
					and hud.money_popup_text() == "+$%d" % MissionManager.ISHAAN_REWARD \
					and hud.mission_title_text() == "MEET ISHAAN" and hud.mission_text().begins_with("Mission passed")
				print("SELFTEST ishaan ready=%s clear=%s pos=%s pier=%.0fm home=%.0fm gyg=%.0fm hint=%s talk=%s second_mission=%s flavor=%s" % [
					str(mission.ishaan_ready()), str(mission.ishaan_spot_clear()), mission.ishaan_pos,
					mission.ishaan_pier_distance(), mission.ishaan_pos.distance_to(home.house_center()), mission.ishaan_pos.distance_to(mission.gyg_pos()),
					str(ishaan_hint), str(ishaan_talk), str(ishaan_setup_ok and ishaan_done_ok and done_ok and flavor_ok), str(flavor_ok)
				])
				# One cash path: a gain shows "+$N", a spend shows "-$N", and the
				# balance comes back to where it started.
				player.cash = _selftest_mission_cash_before
				var cash_restore: int = player.cash
				player.change_cash(100, "test")
				var gain_ok: bool = player.cash == cash_restore + 100 and hud.money_popup_text() == "+$100"
				player.change_cash(-40, "test")
				var spend_ok: bool = player.cash == cash_restore + 60 and hud.money_popup_text() == "-$40"
				player.change_cash(-60, "test")
				var cash_path_ok: bool = gain_ok and spend_ok and player.cash == cash_restore
				print("SELFTEST cash_path gain=%s spend=%s balance_restored=%s" % [
					str(gain_ok), str(spend_ok), str(player.cash == cash_restore)
				])
				# Extended jobs: Courier (Ishaan -> GYG) then Big Score (rob + return).
				player.teleport_on_foot(mission.ishaan_meet_pos())
				_interact_pressed()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var courier_ok: bool = mission.step == MissionManager.STEP_PARCEL_DELIVER
				player.teleport_on_foot(mission.gyg_meet_pos())
				mission.update(0.05, true, 0)
				courier_ok = courier_ok and mission.step == MissionManager.STEP_BIG_ROB and mission.completed_parcel
				mission.notify_robbed(500, "store", Vector3.ZERO)
				courier_ok = courier_ok and mission.step == MissionManager.STEP_BIG_RETURN
				mission.update(0.05, true, 0)
				_interact_pressed()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var extended_ok: bool = courier_ok and mission.completed_big and mission.step == MissionManager.STEP_ALL_DONE
				# After the Big Score the courier loop repeats for the same fee.
				var cash_before_repeat: int = player.cash
				player.teleport_on_foot(mission.ishaan_meet_pos())
				_interact_pressed()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var repeat_ok: bool = mission.step == MissionManager.STEP_PARCEL_DELIVER
				player.teleport_on_foot(mission.gyg_meet_pos())
				mission.update(0.05, true, 0)
				repeat_ok = repeat_ok and mission.step == MissionManager.STEP_ALL_DONE and mission.completed_big \
					and player.cash == cash_before_repeat + MissionManager.PARCEL_REWARD
				# Next loop job alternates to Wheelman: deliver a car to Ishaan.
				var cash_before_wheel: int = player.cash
				player.teleport_on_foot(mission.ishaan_meet_pos())
				_interact_pressed()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var wheel_ok: bool = mission.step == MissionManager.STEP_WHEELMAN
				mission.update(0.05, false, 0)
				wheel_ok = wheel_ok and mission.step == MissionManager.STEP_ALL_DONE and mission.completed_wheelman \
					and player.cash == cash_before_wheel + MissionManager.WHEELMAN_REWARD
				# Third loop job is a Street Race: talk, then teleport through
				# every checkpoint the route lays out.
				var cash_before_race: int = player.cash
				player.teleport_on_foot(mission.ishaan_meet_pos())
				_interact_pressed()
				guard = 0
				while mission.talking and guard < 20:
					_interact_pressed()
					guard += 1
				var race_ok: bool = mission.step == MissionManager.STEP_RACE and mission.race_checkpoint_count() >= 2
				var race_count0: int = mission.race_checkpoint_count()
				var race_guard: int = 0
				while mission.step == MissionManager.STEP_RACE and race_guard < 160:
					race_guard += 1
					player.teleport_on_foot(mission.current_race_point())
					mission.update(0.05, true, 0)
				race_ok = race_ok and mission.step == MissionManager.STEP_ALL_DONE and mission.completed_race \
					and player.cash == cash_before_race + mission.race_reward_value() + mission.race_bonus_value()
				print("SELFTEST mission_parts talk=%s rob=%s robpop=%s ret=%s rettalk=%s done=%s flavor=%s ishaan_setup=%s ishaan_done=%s courier=%s extended=%s repeat=%s wheel=%s race=%s cash=%s race_count=%d race_iters=%d race_step=%d race_completed=%s race_cash_delta=%d race_reward=%d race_bonus=%d" % [
					str(talk_ok), str(step_rob_ok), str(rob_popup_ok), str(step_ret_ok), str(ret_talk), str(done_ok), str(flavor_ok),
					str(ishaan_setup_ok), str(ishaan_done_ok), str(courier_ok), str(extended_ok), str(repeat_ok), str(wheel_ok), str(race_ok), str(cash_path_ok), race_count0, race_guard, mission.step, str(mission.completed_race), player.cash - cash_before_race, mission.race_reward_value(), mission.race_bonus_value()])
				_selftest_mission_flow_ok = talk_ok and step_rob_ok and rob_popup_ok and step_ret_ok and ret_talk and done_ok \
					and flavor_ok and ishaan_setup_ok and ishaan_done_ok and cash_path_ok and extended_ok and repeat_ok and wheel_ok and race_ok
				# Traffic must be out on the roads and driving.
				var ts: Dictionary = traffic.debug_stats()
				var music_pref_before: bool = _music_on
				_toggle_music()
				var music_toggle_ok: bool = _music_on != music_pref_before and pause_menu.music_button_text() == ("MUSIC: OFF" if not _music_on else "MUSIC: ON")
				_toggle_music()
				music_toggle_ok = music_toggle_ok and _music_on == music_pref_before
				var horn_ok: bool = Sfx.stream("horn") != null
				_toggle_photo_mode()
				var photo_ok: bool = _photo_mode and hud != null and not hud.visible and _photo_cam != null and _photo_cam.current
				var yaw_before_photo: float = _photo_yaw
				var drag_ev: InputEventMouseMotion = InputEventMouseMotion.new()
				drag_ev.relative = Vector2(160.0, 0.0)
				_unhandled_input(drag_ev)
				photo_ok = photo_ok and absf(_photo_yaw - yaw_before_photo) > 0.1
				_toggle_photo_mode()
				photo_ok = photo_ok and not _photo_mode and hud.visible
				var settings_ok: bool = true
				var fov_before: float = player.fov_offset
				_cycle_fov()
				settings_ok = settings_ok and absf(player.fov_offset - fov_before) > 0.01 and pause_menu.fov_button_text() == "FOV: %d" % int(roundf(70.0 + player.fov_offset))
				var sens_before: float = player.look_sensitivity
				_cycle_look_sens()
				settings_ok = settings_ok and absf(player.look_sensitivity - sens_before) > 0.01 and pause_menu.looksens_button_text() == "LOOK SENS: %.1fx" % player.look_sensitivity
				var inv_before: bool = player.invert_look
				_toggle_invert_look()
				settings_ok = settings_ok and player.invert_look != inv_before and pause_menu.invertlook_button_text() == ("INVERT LOOK: ON" if player.invert_look else "INVERT LOOK: OFF")
				var mph_before: bool = hud.speedo_mph()
				_toggle_speedo()
				settings_ok = settings_ok and hud.speedo_mph() != mph_before and pause_menu.speedo_button_text() == ("SPEEDO: MPH" if hud.speedo_mph() else "SPEEDO: KM/H")
				_toggle_speedo()
				settings_ok = settings_ok and hud.speedo_mph() == mph_before
				var restore_guard: int = 0
				while absf(player.fov_offset - fov_before) > 0.01 and restore_guard < 8:
					_cycle_fov()
					restore_guard += 1
				restore_guard = 0
				while absf(player.look_sensitivity - sens_before) > 0.01 and restore_guard < 8:
					_cycle_look_sens()
					restore_guard += 1
				if player.invert_look != inv_before:
					_toggle_invert_look()
				settings_ok = settings_ok and absf(player.fov_offset - fov_before) <= 0.01 and absf(player.look_sensitivity - sens_before) <= 0.01 and player.invert_look == inv_before
				var music_ok: bool = _music_player != null and _music_player.stream != null and music_toggle_ok and horn_ok and photo_ok and settings_ok
				var parked_ok: bool = int(ts.get("parked", 0)) >= 1
				var ao_ok: bool = CarMesh.paint_material(Color.WHITE).vertex_color_use_as_albedo
				var taxi_body: RigidBody3D = traffic._build_car(Color.WHITE, 7)
				var taxi_ok: bool = taxi_body != null and taxi_body.get_child_count() >= 2
				taxi_body.queue_free()
				var brake_body: RigidBody3D = traffic._build_car(Color.WHITE, 0)
				var brake_ok: bool = brake_body != null and brake_body.has_meta("tail_mat") and traffic._tail_alpha(0.0, true) > traffic._tail_alpha(0.0, false) * 2.0
				brake_body.queue_free()
				var exh_body: RigidBody3D = traffic._build_car(Color.WHITE, 0)
				var exh_ok: bool = exh_body != null
				exh_body.queue_free()
				var truck_body: RigidBody3D = traffic._build_car(Color.WHITE, 8)
				var truck_ok: bool = truck_body != null and truck_body.has_meta("tail_mat") and truck_body.get_child_count() >= 3
				truck_body.queue_free()
				hud.set_cop_markers(PackedVector2Array([Vector2.ZERO, Vector2(10.0, 10.0)]))
				var cop_ok: bool = hud.cop_marker_count() == 2
				hud.set_cop_markers(PackedVector2Array())
				var tram_body: RigidBody3D = trams._build_tram()
				var tram_ok: bool = tram_body != null and tram_body.get_child_count() >= 2
				tram_body.queue_free()
				hud.wanted_spotted = false
				var spot_ok: bool = hud._wanted.spotted == false and police.any_sees() == police.any_sees()
				hud.wanted_spotted = true
				var player_horn_ok: bool = car._try_horn() and not car._try_horn()
				var heli_root: Node3D = police._build_heli()
				var heli_ok: bool = heli_root != null and heli_root.get_child_count() >= 3
				heli_root.queue_free()
				var wet_factor: float = traffic._weather_speed_factor()
				var wet_ok: bool = wet_factor >= 0.86 and wet_factor <= 1.0
				var conv_body: RigidBody3D = traffic._build_car(Color.WHITE, 0, true)
				var conv_ok: bool = conv_body != null and conv_body.has_meta("tail_mat")
				conv_body.queue_free()
				var bell_ok: bool = Sfx.stream("tram_bell") != null
				var gull_body: Node3D = gulls._build_gull()
				var gull_ok: bool = gull_body != null and gull_body.get_child_count() >= 3
				gull_body.queue_free()
				var ind_body: RigidBody3D = traffic._build_car(Color.WHITE, 0)
				var ind_ok: bool = ind_body != null and ind_body.has_meta("ind_l_mat") and ind_body.has_meta("ind_r_mat")
				ind_body.queue_free()
				var dog_body: Node3D = people._make_dog(Color(0.5, 0.4, 0.3))
				var dog_ok: bool = dog_body != null and dog_body.get_child_count() >= 2
				dog_body.queue_free()
				var coupe_ok: bool = true
				for ci in range(10):
					var cb: RigidBody3D = traffic._build_car(Color.WHITE, 1)
					coupe_ok = coupe_ok and cb != null
					cb.queue_free()
				var bat_no_before: bool = not player.slot_available(player.slot_for_id("melee"))
				var bat_ok: bool = bat_no_before and player.give_bat() and player.has_bat and player.equipped_id == "melee" and player.mesh_rig != null and player.mesh_rig._weapon_id == "melee"
				var bat_swing_ok: bool = false
				if bat_ok:
					player.teleport_on_foot(car.global_transform * Vector3(1.45, 0.0, 0.15))
					var bat_dir: Vector3 = Vector3(-sin(player.look_yaw), 0.0, -cos(player.look_yaw))
					var bat_idx: int = -1
					for bi in range(people._peds.size()):
						if String((people._peds[bi] as Dictionary).get("state", "")) != "down":
							bat_idx = bi
							break
					if bat_idx < 0:
						people.spawn_cop(player.global_position + bat_dir * 1.4, 0)
						for bi2 in range(people._peds.size()):
							var bped2: Dictionary = people._peds[bi2] as Dictionary
							if String(bped2.get("kind", "")) == "cop" and String(bped2.get("state", "")) != "down":
								bat_idx = bi2
								break
					if bat_idx >= 0:
						var bat_ped: Dictionary = people._peds[bat_idx] as Dictionary
						var bat_spot: Vector3 = player.global_position + bat_dir * 1.4
						var bat_before: float = float(bat_ped.get("health", 100.0))
						bat_ped["pos"] = Vector2(bat_spot.x, bat_spot.z)
						var bat_node: Node3D = bat_ped.get("node", null) as Node3D
						if bat_node != null:
							bat_node.global_position = Vector3(bat_spot.x, WorldData.driving_surface_height(Vector2(bat_spot.x, bat_spot.z)), bat_spot.z)
						player._do_melee()
						var bat_after: float = float(bat_ped.get("health", 100.0))
						bat_swing_ok = bat_after < bat_before - 60.0
						bat_ped["health"] = bat_before
						if String(bat_ped.get("state", "")) == "fight":
							bat_ped["state"] = "walk"
					bat_ok = bat_ok and bat_swing_ok
				if player.has_bat:
					player.equip_slot(player.slot_for_id("pistol"))
				var mod_ok: bool = false
				if car != null and respray_pos != Vector3.ZERO:
					var mod_cash0: int = player.cash
					player.change_cash(60000, "test")
					car.set_spawn(Transform3D(Basis(Vector3.UP, _respray_root.rotation.y), respray_pos))
					car.linear_velocity = Vector3.ZERO
					car.angular_velocity = Vector3.ZERO
					car.speed_kmh = 0.0
					player.teleport_on_foot(car.global_transform * Vector3(1.45, 0.0, 0.15))
					_interact_pressed()
					if in_vehicle and mod_shop_ui != null:
						var r1: Dictionary = buy_car_mod("engine")
						var r2: Dictionary = buy_car_mod("engine")
						var r3: Dictionary = buy_car_mod("engine")
						var r4: Dictionary = buy_car_mod("engine")
						var r5: Dictionary = buy_car_mod("grip")
						var r6: Dictionary = buy_car_mod("armor")
						car.apply_mod("neon")
						car.apply_mod("neon")
						var neon_ok: bool = car.mod_neon == 2 and car.underglow_visible() and car.mod_price("neon") == 1200
						mod_ok = bool(r1.get("ok", false)) and bool(r2.get("ok", false)) and bool(r3.get("ok", false)) \
							and not bool(r4.get("ok", false)) and bool(r5.get("ok", false)) and bool(r6.get("ok", false)) \
							and car.mod_engine == 3 and car.mod_grip == 1 and car.mod_armor == 1 \
							and car.mod_factor("engine") > 1.39 and car.mod_factor("grip") > 1.09 and car.mod_factor("armor") < 0.86 \
							and mod_rows().size() == 5 and mod_shop_available() and neon_ok
						player.change_cash(-player.cash, "test")
						var r7: Dictionary = buy_car_mod("grip")
						mod_ok = mod_ok and not bool(r7.get("ok", false)) and car.mod_grip == 1
						car.set_mods(0, 0, 0, 0)
						player.change_cash(mod_cash0 - player.cash, "test")
				var near_ok: bool = false
				var ng_fwd: Vector2 = Vector2(1.0, 0.0)
				var ng_right: Vector2 = Vector2(0.0, 1.0)
				near_ok = _near_miss_geometry(Vector2(0.0, 2.3), ng_fwd, ng_right) \
					and not _near_miss_geometry(Vector2(0.0, 3.4), ng_fwd, ng_right) \
					and not _near_miss_geometry(Vector2(3.0, 2.3), ng_fwd, ng_right) \
					and not _near_miss_geometry(Vector2(0.0, 1.2), ng_fwd, ng_right)
				if near_ok and player != null:
					var near_cash0: int = player.cash
					var near_first: bool = _award_near_miss(987654321)
					var near_second: bool = _award_near_miss(987654321)
					near_ok = near_first and not near_second and player.cash == near_cash0 + NEAR_MISS_REWARD
					var near_third: bool = _award_near_miss(987654322)
					near_ok = near_ok and near_third and _near_chain == 2 \
						and player.cash == near_cash0 + NEAR_MISS_REWARD * 3
					_near_chain = 0
					_near_chain_until = 0
				var drift_air_ok: bool = false
				if player != null:
					var da_cash0: int = player.cash
					_drift_time = 1.6
					_drift_cooldown_until = 0
					var drift_paid: bool = _bank_drift()
					drift_air_ok = drift_paid and player.cash == da_cash0 + _drift_reward_for(1.6)
					_drift_time = 0.3
					drift_air_ok = drift_air_ok and not _bank_drift() and player.cash == da_cash0 + _drift_reward_for(1.6)
					_drift_time = 1.6
					_drift_cooldown_until = 0
					var drift2_paid: bool = _bank_drift()
					drift_air_ok = drift_air_ok and drift2_paid and _drift_chain == 2 \
						and player.cash == da_cash0 + _drift_reward_for(1.6) * 3
					_drift_time = 0.0
					_drift_cooldown_until = 0
					_drift_chain = 0
					_drift_chain_until = 0
					_air_time = 1.3
					_air_max_speed = 80.0
					var air_paid: bool = _bank_air()
					drift_air_ok = drift_air_ok and air_paid and player.cash == da_cash0 + _drift_reward_for(1.6) * 3 + _air_reward_for(1.3, 80.0)
					_air_time = 0.2
					_air_max_speed = 80.0
					drift_air_ok = drift_air_ok and not _bank_air()
					_air_time = 0.0
					_air_max_speed = 0.0
					_air_was_airborne = false
				var swim_ok: bool = player._swim_feet_target(true, 0.0) < -1.0 and player._swim_feet_target(false, 0.26) >= 0.26
				player.swimming = false
				player._swim_update(0.016, 0.3, 0.0, true)
				swim_ok = swim_ok and player.swimming
				var swim_y: float = -1.29
				player._swim_update(0.016, swim_y, 0.26, false)
				var swim_still: bool = player.swimming
				for si in range(240):
					swim_y = move_toward(swim_y, player._swim_feet_target(false, 0.26), 4.0 * 0.016)
					player._swim_update(0.016, swim_y, 0.26, false)
				swim_ok = swim_ok and swim_still and not player.swimming
				player.swimming = false
				var street_ok: bool = hud != null and hud.has_method("notify_street_changed")
				if street_ok:
					hud.notify_street_changed()
					street_ok = hud.street_pulse_value() > 0.9
				var alarm_ok: bool = Sfx.stream("alarm") != null and Sfx.stream("whoosh") != null
				var idle_ok: bool = false
				if player != null and player.mesh_rig != null:
					var idle_before: float = player.mesh_rig._idle_t
					for ii in range(30):
						player.mesh_rig.animate(0.016, 0.0, true, false, false, false, 0.0, false)
					idle_ok = player.mesh_rig._idle_t > idle_before + 0.3
				print("SELFTEST stage2 music=%s parked=%d ao=%s music_toggle=%s photo=%s taxi=%s settings=%s bat=%s swing=%s mod=%s near=%s drift_air=%s swim=%s street=%s alarm=%s idle=%s" % [str(music_ok), int(ts.get("parked", 0)), str(ao_ok), str(music_toggle_ok), str(photo_ok), str(taxi_ok), str(settings_ok), str(bat_ok), str(bat_swing_ok), str(mod_ok), str(near_ok), str(drift_air_ok), str(swim_ok), str(street_ok), str(alarm_ok), str(idle_ok)])
				_selftest_traffic_ok = int(ts.get("cars", 0)) >= 1 and int(ts.get("moving", 0)) >= 1 and int(ts.get("valid_on_road", 0)) >= 1 and taxi_ok and brake_ok and exh_ok and truck_ok and cop_ok and tram_ok and spot_ok and player_horn_ok and heli_ok and wet_ok and conv_ok and bell_ok and gull_ok and ind_ok and dog_ok and coupe_ok and bat_ok and mod_ok and near_ok and drift_air_ok and swim_ok and street_ok and alarm_ok and idle_ok
				player.teleport_on_foot(car.global_transform * Vector3(1.45, 0.0, 0.15))
				_interact_pressed()
				var back_ok: bool = in_vehicle
				var final_extra: bool = _selftest_extra_ok and _selftest_spawn_home_ok and _selftest_home_enter_ok \
					and _selftest_home_inside_ok and _selftest_home_life_ok and _selftest_home_leave_ok and _selftest_phone_ok and _selftest_touch_ok \
					and _selftest_mission_setup_ok and _selftest_mission_flow_ok and _selftest_traffic_ok and back_ok and music_ok and parked_ok and ao_ok
				print("SELFTEST final spawn_home=%s home_enter=%s home_inside=%s home_life=%s home_leave=%s phone_b=%s touch=%s mission_setup=%s mission_flow=%s traffic_cars=%d traffic_moving=%d traffic_on_road=%d back_in_car=%s final_ok=%s" % [
					str(_selftest_spawn_home_ok), str(_selftest_home_enter_ok), str(_selftest_home_inside_ok), str(_selftest_home_life_ok), str(_selftest_home_leave_ok),
					str(_selftest_phone_ok), str(_selftest_touch_ok), str(_selftest_mission_setup_ok), str(_selftest_mission_flow_ok),
					int(ts.get("cars", 0)), int(ts.get("moving", 0)), int(ts.get("valid_on_road", 0)), str(back_ok), str(final_extra)
				])
				_selftest_final_extra = _selftest_final_foot_ok and final_extra
				# Crash stage: ram a traffic car at speed on real physics frames.
				_selftest_prepare_crash()
				_next_selftest_stage(14)
		14:
			if _selftest_stage_time > 2.0:
				_selftest_crash_ok = _selftest_check_crash()
				_selftest_prepare_side_crash()
				_next_selftest_stage(15)
		15:
			if _selftest_stage_time > 1.6:
				_selftest_side_ok = _selftest_check_side_crash()
				_selftest_finish(car.global_position.distance_to(_selftest_start), _selftest_brake_ok, _selftest_final_extra and _selftest_crash_ok and _selftest_side_ok)


## Parks, kerbs and trees: the car has to climb a kerb to enter a park, the
## middle of the park is grass and the park trees have solid trunk colliders.
func _selftest_offroad() -> bool:
	# Garden beside the house (kind 7 green polygon near 139 Cruikshank St).
	var kerb_pt: Vector2 = Vector2(1926.274, -441.916)
	var outside_pt: Vector2 = Vector2(1925.785, -441.46)
	var open_pt: Vector2 = Vector2(1938.45, -462.2)
	var kerb_ok: bool = WorldData.is_kerb(kerb_pt) \
		and is_equal_approx(WorldData.driving_surface_height(kerb_pt), WorldData.KERB_Y) \
		and String(WorldData.surface_at(kerb_pt).get("label", "")) == "kerb" \
		and not WorldData.is_kerb(outside_pt) and WorldData.driving_surface_height(outside_pt) < 0.01 \
		and not WorldData.is_kerb(open_pt) and WorldData.driving_surface_height(open_pt) < 0.01 \
		and String(WorldData.surface_at(open_pt).get("label", "")) == "grass"
	# Footpaths are raised to pavement height beside roads.
	var footpath_ok: bool = is_equal_approx(WorldData.driving_surface_height(Vector2(1163.6, 32.3)), WorldData.SIDEWALK_Y) \
		and is_equal_approx(WorldData.driving_surface_height(Vector2(1172.13, 30.08)), WorldData.ROAD_SURFACE_Y)
	# Build the home park chunk fresh and count the tree trunk colliders.
	var builder: ChunkBuilder = ChunkBuilder.new(WorldData)
	var built: Dictionary = builder.build_chunk(WorldData.chunk_of(open_pt))
	var tree_colliders: int = 0
	for c_v: Variant in (built["colliders"] as Array):
		var c: Dictionary = c_v as Dictionary
		var csize: Vector3 = c["size"] as Vector3
		if csize.x > 0.2 and csize.x < 0.8 and is_equal_approx(csize.x, csize.z):
			tree_colliders += 1
	var trees_ok: bool = tree_colliders >= 2
	print("SELFTEST offroad kerb_ok=%s footpath_ok=%s park_trees=%d trees_ok=%s" % [
		str(kerb_ok), str(footpath_ok), tree_colliders, str(trees_ok)
	])
	return kerb_ok and footpath_ok and trees_ok


## Right-stick look returns to the centre view after the stick is released.
## Calls the player's look update directly with a fake stick push and leaves
## the player's view exactly as it was.
func _selftest_look_recentre() -> bool:
	if player == null:
		return false
	var saved_yaw: float = player.look_yaw
	var saved_pitch: float = player.look_pitch
	var saved_auto: bool = player._look_auto
	var saved_idle: float = player._look_idle
	var saved_aiming: bool = player.aiming
	var saved_wheel: bool = player.wheel_open
	player.aiming = false
	player.wheel_open = false
	player.look_yaw = player.facing_yaw
	player.look_pitch = Player.LOOK_REST_PITCH
	player._look_auto = false
	player._look_idle = 0.0
	Input.action_press("look_right")
	Input.action_press("look_up")
	for _i in range(20):
		player._update_look_stick(0.05)
	Input.action_release("look_right")
	Input.action_release("look_up")
	var yaw_off: float = absf(wrapf(player.look_yaw - player.facing_yaw, -PI, PI))
	var pitch_off: float = absf(player.look_pitch - Player.LOOK_REST_PITCH)
	for _i in range(32):
		player._update_look_stick(0.05)
	var recentre_ok: bool = yaw_off > 0.5 and pitch_off > 0.1 \
		and absf(wrapf(player.look_yaw - player.facing_yaw, -PI, PI)) < 0.01 \
		and absf(player.look_pitch - Player.LOOK_REST_PITCH) < 0.02
	print("SELFTEST look_recentre yaw_off=%.2f pitch_off=%.2f recentre_ok=%s" % [yaw_off, pitch_off, str(recentre_ok)])
	player.look_yaw = saved_yaw
	player.look_pitch = saved_pitch
	player._look_auto = saved_auto
	player._look_idle = saved_idle
	player.aiming = saved_aiming
	player.wheel_open = saved_wheel
	return recentre_ok


## Car rolling backwards: with the brake held in first gear the gearbox must
## stay in drive (the brake slows the roll, no auto-reverse), and in reverse
## the accelerator must leave R at once so first gear brakes the roll. Leaves
## the car exactly as it was.
func _selftest_rollback() -> bool:
	if car == null:
		return false
	var saved_vel: Vector3 = car.linear_velocity
	var saved_ang: Vector3 = car.angular_velocity
	var saved_gear: int = car.gear
	var saved_shift: float = car._shift_timer
	var saved_manual: float = car._manual_timer
	var saved_tcs: float = car._tcs_cut
	var saved_braking: bool = car.braking
	var saved_rpm: float = car.rpm
	var saved_throttle: float = car.throttle
	var saved_brake: float = car.brake_input
	var fwd: Vector3 = -car.global_transform.basis.z
	# 1) First gear, rolling backwards slowly (and then faster) on the brake.
	car.throttle = 0.0
	car.brake_input = 1.0
	car.gear = 1
	car._shift_timer = 0.0
	car._manual_timer = 0.0
	car.linear_velocity = -fwd * 0.25
	car._update_drivetrain(0.016)
	var slow_ok: bool = car.gear == 1
	car.linear_velocity = -fwd * 3.0
	car._update_drivetrain(0.016)
	var fast_ok: bool = car.gear == 1
	# 2) Reverse gear, rolling backwards, accelerator pressed: leave R at once
	# and make forward torque in first gear to brake the roll.
	car.throttle = 1.0
	car.brake_input = 0.0
	car.gear = -1
	car._shift_timer = 0.0
	car._manual_timer = 0.0
	car.linear_velocity = -fwd * 3.0
	car._update_drivetrain(0.016)
	var reverse_ok: bool = car.gear == 1 and car._shift_timer <= 0.0 and car._axle_torque > 50.0
	# 3) Standstill on the brake still selects reverse as before.
	car.throttle = 0.0
	car.brake_input = 1.0
	car.gear = 1
	car._shift_timer = 0.0
	car.linear_velocity = Vector3.ZERO
	car._update_drivetrain(0.016)
	var standstill_ok: bool = car.gear == -1
	car.linear_velocity = saved_vel
	car.angular_velocity = saved_ang
	car.gear = saved_gear
	car._shift_timer = saved_shift
	car._manual_timer = saved_manual
	car._tcs_cut = saved_tcs
	car.braking = saved_braking
	car.rpm = saved_rpm
	car.throttle = saved_throttle
	car.brake_input = saved_brake
	print("SELFTEST rollback slow_ok=%s fast_ok=%s reverse_ok=%s standstill_ok=%s" % [
		str(slow_ok), str(fast_ok), str(reverse_ok), str(standstill_ok)
	])
	return slow_ok and fast_ok and reverse_ok and standstill_ok


## Automatic gearbox, pure replay of Car.auto_shift:
## 1. Right at the upshift point of every gear, at pedals from 85 % to full,
##    the box must not kick straight back down. That was the shift hunting.
## 2. A full-throttle kickdown from top gear at 100 km/h must pick one safe
##    gear in a single step, under the kickdown ceiling and the redline.
## 3. A light pedal must never kick down. The car is not touched.
## Police roadblock: at 4+ stars a cruiser parks across the road ahead,
## then pulls into the chase when Liam closes in.
func _selftest_roadblock() -> bool:
	if police == null or car == null or respray_pos == Vector3.ZERO:
		return false
	var saved_tf: Transform3D = car.global_transform
	var placed_ok: bool = false
	var found_ok: bool = false
	var converted_ok: bool = false
	var anchor2: Vector2 = Vector2(respray_pos.x, respray_pos.z)
	var hit: Dictionary = WorldData.nearest_road(anchor2, 80.0)
	var road: RoadData = hit.get("road", null) as RoadData
	var start_off: float = -1.0
	var travel: float = 1.0
	if road != null and road.is_drivable() and not road.is_bridge and road.length >= 120.0:
		var hit_off: float = float(hit["offset"])
		for cand: float in [hit_off, hit_off + 30.0, hit_off + 60.0, hit_off - 30.0, hit_off - 60.0]:
			var co: float = clampf(cand, 4.0, road.length - 4.0)
			for ct: float in [1.0, -1.0]:
				var ahead0: float = co + ct * PoliceManager.BLOCK_AHEAD
				if ahead0 >= 3.0 and ahead0 <= road.length - 3.0:
					start_off = co
					travel = ct
					break
			if start_off >= 0.0:
				break
	if start_off < 0.0:
		# Fall back to any long drivable road near the respray bay.
		for idx: int in WorldData.roads_in_radius(anchor2, 350.0, 60):
			var cand_road: RoadData = WorldData.roads[idx]
			if cand_road.is_drivable() and not cand_road.is_bridge and cand_road.length >= 150.0:
				road = cand_road
				start_off = 40.0
				travel = 1.0
				break
	if road != null and start_off >= 0.0:
		var pt: Vector2 = road.point_at_offset(start_off)
		var dirv: Vector2 = road.direction_at_offset(start_off) * travel
		car.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dirv.x, -dirv.y)), Vector3(pt.x, WorldData.driving_surface_height(pt) + 0.6, pt.y))
		car.linear_velocity = Vector3.ZERO
		car.angular_velocity = Vector3.ZERO
		police.in_vehicle = true
		police.set_wanted(5)
		placed_ok = police._try_place_roadblock()
		var block_pos: Vector2 = Vector2.ZERO
		for bentry: Dictionary in police._cars:
			if String(bentry.get("mode", "")) == "block":
				var bnode: Node3D = bentry["node"] as Node3D
				if is_instance_valid(bnode):
					block_pos = Vector2(bnode.global_position.x, bnode.global_position.z)
		found_ok = block_pos != Vector2.ZERO and police.nearest_mode(car.global_position) == "block"
		if found_ok:
			var approach: Vector2 = block_pos - (block_pos - pt).normalized() * 9.0
			car.global_position = Vector3(approach.x, WorldData.driving_surface_height(approach) + 0.6, approach.y)
			car.linear_velocity = Vector3.ZERO
			police._physics_process(0.05)
			converted_ok = police.nearest_mode(car.global_position) != "block"
	police.set_wanted(0)
	car.global_transform = saved_tf
	car.linear_velocity = Vector3.ZERO
	car.angular_velocity = Vector3.ZERO
	var ok: bool = placed_ok and found_ok and converted_ok
	print("SELFTEST roadblock placed=%s found=%s converted=%s ok=%s" % [str(placed_ok), str(found_ok), str(converted_ok), str(ok)])
	return ok


func _selftest_gearbox() -> bool:
	if car == null:
		return false
	var no_hunt_ok: bool = true
	for pi in range(85, 101):
		var pedal: float = float(pi) / 100.0
		var up_rpm: float = lerpf(Car.UPSHIFT_LOW_RPM, Car.UPSHIFT_HIGH_RPM, pedal)
		for g in range(2, Car.GEAR_RATIOS.size() + 1):
			# Road speed right where the box upshifts from gear g-1 into gear g.
			var wheel_rpm: float = up_rpm / (Car.GEAR_RATIOS[g - 2] * Car.FINAL_DRIVE)
			var engine_rpm: float = wheel_rpm * Car.GEAR_RATIOS[g - 1] * Car.FINAL_DRIVE
			if car.auto_shift(g, pedal, wheel_rpm, engine_rpm) < g:
				no_hunt_ok = false
	var wheel_100: float = (100.0 / 3.6) / Car.WHEEL_RADIUS * 60.0 / TAU
	var top: int = Car.GEAR_RATIOS.size()
	var top_rpm: float = wheel_100 * Car.GEAR_RATIOS[top - 1] * Car.FINAL_DRIVE
	var kick: int = car.auto_shift(top, 1.0, wheel_100, top_rpm)
	var kick_rpm: float = wheel_100 * Car.GEAR_RATIOS[kick - 1] * Car.FINAL_DRIVE
	var kick_ok: bool = kick < top and kick > 1 and kick_rpm <= Car.KICKDOWN_CEILING_RPM + 1.0 \
		and kick_rpm < Car.REDLINE_RPM - 700.0
	if kick > 1:
		kick_ok = kick_ok and wheel_100 * Car.GEAR_RATIOS[kick - 2] * Car.FINAL_DRIVE > Car.KICKDOWN_CEILING_RPM
	var light_ok: bool = car.auto_shift(top, 0.5, wheel_100, top_rpm) == top
	print("SELFTEST gearbox no_hunt=%s kickdown=%d_to_%d rpm=%.0f kick_ok=%s light_ok=%s" % [
		str(no_hunt_ok), top, kick, kick_rpm, str(kick_ok), str(light_ok)
	])
	return no_hunt_ok and kick_ok and light_ok


## Crash effects: a chassis scraping the road at speed throws sparks, and a
## traffic car hit on a corner spins harder (and the other way) than the same
## hit square on the tail. The sparks expire on their own.
func _selftest_crash_fx() -> bool:
	if car == null or not car.driver_inside:
		return false
	var sparks_before: int = car.fx_sparks_spawned
	car._floor_scrape_speed = 8.0
	car._floor_scrape_point = car.global_position
	car._floor_scrape_normal = Vector3.UP
	car._floor_scrape_timer = 0.0
	car._update_floor_scrape(0.016)
	var spark_gain: int = car.fx_sparks_spawned - sparks_before
	var scrape_ok: bool = spark_gain > 0
	# Traffic car heading north (-z): a hit on its right rear corner turns it
	# harder than the same hit square on its tail, and the other way.
	var xf: Transform3D = Transform3D(Basis.IDENTITY, Vector3.ZERO)
	var rel: Vector3 = Vector3(0.0, 0.0, -8.0)
	var away: Vector2 = Vector2(0.0, -1.0)
	var square: float = TrafficManager.hit_spin_rate(xf, Vector3(0.0, 0.6, 2.0), rel, away, 8.0)
	var corner: float = TrafficManager.hit_spin_rate(xf, Vector3(0.85, 0.6, 2.0), rel, away, 8.0)
	var spin_ok: bool = absf(corner) > absf(square) and corner * square < 0.0 and absf(corner) < 3.0
	print("SELFTEST crash_fx sparks=+%d scrape_ok=%s spin_square=%.2f spin_corner=%.2f spin_ok=%s" % [
		spark_gain, str(scrape_ok), square, corner, str(spin_ok)
	])
	return scrape_ok and spin_ok


## Graphics pass: the runtime noise texture tiles without a seam and feeds the
## road, grass and building shaders, street lamps and their night glow layer
## are built into the streamed chunks, the glow trim is active, and the car's
## own `fx_graphics_ok()` checks its contact shadow, soft smoke and the real
## sliding path that lays tyre strips.
func _selftest_graphics() -> bool:
	var tex: ImageTexture = WorldTextures.noise_atlas()
	var noise_ok: bool = tex != null and tex.get_width() == WorldTextures.NOISE_SIZE and tex.get_height() == WorldTextures.NOISE_SIZE
	noise_ok = noise_ok and WorldTextures.noise_atlas() == tex
	# The tile must repeat without a seam and carry four different channels.
	var img: Image = tex.get_image() if noise_ok else null
	var tile_ok: bool = img != null and img.get_pixel(0, 0).r != img.get_pixel(0, 0).g
	if img != null:
		var n: int = WorldTextures.NOISE_SIZE
		for ch in range(4):
			for probe: int in [11, 96]:
				var px0: Color = img.get_pixel(0, probe)
				var px1: Color = img.get_pixel(1, probe)
				var pxw: Color = img.get_pixel(n - 1, probe)
				var py0: Color = img.get_pixel(probe, 0)
				var py1: Color = img.get_pixel(probe, 1)
				var pyw: Color = img.get_pixel(probe, n - 1)
				var v0: float = px0[ch]
				tile_ok = tile_ok and absf(v0 - pxw[ch]) <= 0.45 and absf(v0 - px1[ch]) <= 0.45
				tile_ok = tile_ok and absf(py0[ch] - pyw[ch]) <= 0.45 and absf(py0[ch] - py1[ch]) <= 0.45
	var mats_ok: bool = true
	for mat: ShaderMaterial in [WorldMaterials.road(), WorldMaterials.building(), WorldMaterials.ground()]:
		mats_ok = mats_ok and mat != null and mat.shader != null and mat.get_shader_parameter("noise_tex") == tex
	var glow_mat: ShaderMaterial = WorldMaterials.glow()
	var old_night: Variant = glow_mat.get_shader_parameter("night") if glow_mat != null else null
	WorldMaterials.set_night(0.5)
	var glow_ok: bool = glow_mat != null and glow_mat.shader != null and is_equal_approx(float(glow_mat.get_shader_parameter("night")), 0.5)
	WorldMaterials.set_night(float(old_night) if old_night != null else 0.0)
	var lamps_n: int = chunk_manager.built_lamps
	var lamps_ok: bool = lamps_n > 0
	var props_n: int = chunk_manager.built_props
	var props_ok: bool = props_n > 0
	var car_ok: bool = car != null and car.fx_graphics_ok()
	var env: Environment = world_environment.environment if world_environment != null else null
	var env_ok: bool = env != null and is_zero_approx(float(env.get("glow_levels/2"))) \
		and float(env.get("glow_levels/3")) > 0.0 and float(env.get("glow_levels/4")) > 0.0
	# FXAA is baked into the project settings (always on; it hides edge
	# shimmer at low render scales). MSAA is tier-driven at runtime, so
	# exercise both ends of the tier range and put the tier back.
	# FXAA and 4x anisotropic filtering are baked into project.godot.
	# The headless dummy driver in CI does not surface them through
	# ProjectSettings or the viewport, so read the shipped file itself
	# (plus the runtime values when the driver honours them).
	var fxaa_ok: bool = get_viewport().screen_space_aa == Viewport.SCREEN_SPACE_AA_FXAA \
		or int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/screen_space_aa", 0)) == 1
	var aniso_ok: bool = false
	var proj_text: String = FileAccess.get_file_as_string("res://project.godot")
	fxaa_ok = fxaa_ok or proj_text.contains("anti_aliasing/quality/screen_space_aa=1")
	aniso_ok = proj_text.contains("textures/default_filters/anisotropic_filtering_level=2")
	var saved_tier: int = _quality_tier
	_apply_quality_tier(QUALITY_HIGH)
	var msaa_high_ok: bool = get_viewport().msaa_3d != Viewport.MSAA_DISABLED
	_apply_quality_tier(QUALITY_LOW)
	var msaa_low_ok: bool = get_viewport().msaa_3d == Viewport.MSAA_DISABLED
	_apply_quality_tier(saved_tier)
	# Rain rings on the water and the wet-road glow boost round-trip.
	WorldMaterials.set_rain_rings(0.66)
	var rings_ok: bool = is_equal_approx(float(WorldMaterials.water().get_shader_parameter("rain_rings")), 0.66)
	rings_ok = rings_ok and is_equal_approx(float(WorldMaterials.ground().get_shader_parameter("rain_rings")), 0.66)
	rings_ok = rings_ok and is_equal_approx(float(WorldMaterials.building().get_shader_parameter("rain_drips")), 0.66)
	WorldMaterials.set_sun_glitter(0.8)
	rings_ok = rings_ok and is_equal_approx(float(WorldMaterials.water().get_shader_parameter("sun_glitter")), 0.8)
	rings_ok = rings_ok and is_equal_approx(float(WorldMaterials.road().get_shader_parameter("rain_amount")), 0.66)
	WorldMaterials.building().set_shader_parameter("neon_glow", 0.5)
	rings_ok = rings_ok and is_equal_approx(float(WorldMaterials.building().get_shader_parameter("neon_glow")), 0.5)
	WorldMaterials.building().set_shader_parameter("neon_glow", 1.0)
	WorldMaterials.set_sun_glitter(0.0)
	if sky_controller != null and sky_controller.sky_material != null:
		sky_controller.sky_material.set_shader_parameter("aurora", 0.7)
		rings_ok = rings_ok and is_equal_approx(float(sky_controller.sky_material.get_shader_parameter("aurora")), 0.7)
		sky_controller.sky_material.set_shader_parameter("aurora", 0.0)
	WorldMaterials.set_rain_rings(0.0)
	var old_wet: float = float(WorldMaterials.road().get_shader_parameter("wetness"))
	WorldMaterials.set_wetness(0.8)
	var wetglow_ok: bool = is_equal_approx(float(WorldMaterials.road().get_shader_parameter("wetness")), 0.8) \
		and is_equal_approx(float(WorldMaterials.ground().get_shader_parameter("wetness")), 0.8) \
		and float(WorldMaterials.glow().get_shader_parameter("wet_boost")) > 1.3
	WorldMaterials.set_wetness(old_wet)
	# Cloud shadows, wet roofs and cat's-eye studs in the built chunks.
	WorldMaterials.set_cloud_shadow(0.55)
	var cloud_ok: bool = is_equal_approx(float(WorldMaterials.road().get_shader_parameter("cloud_shadow")), 0.55) \
		and is_equal_approx(float(WorldMaterials.ground().get_shader_parameter("cloud_shadow")), 0.55)
	WorldMaterials.set_cloud_shadow(0.0)
	WorldMaterials.set_wetness(0.8)
	var roofwet_ok: bool = is_equal_approx(float(WorldMaterials.building().get_shader_parameter("wetness")), 0.8)
	WorldMaterials.set_wetness(old_wet)
	var cateyes_n: int = chunk_manager.built_cateyes
	var cateyes_ok: bool = cateyes_n > 0
	# Lightning flash lifts exposure; lamp flicker round-trips.
	sky_controller.apply()
	var exp_before: float = world_environment.environment.tonemap_exposure
	sky_controller.trigger_lightning()
	sky_controller.apply()
	var bolt_ok: bool = sky_controller.flash_level() > 0.4 \
		and world_environment.environment.tonemap_exposure > exp_before + 0.2
	WorldMaterials.set_lamp_flicker(0.42)
	var flick_ok: bool = is_equal_approx(float(WorldMaterials.glow().get_shader_parameter("flicker_amount")), 0.42)
	WorldMaterials.set_lamp_flicker(1.0)
	# Rainbow strength reaches the sky shader.
	sky_controller._rainbow = 0.8
	sky_controller.apply()
	var rainbow_ok: bool = is_equal_approx(float(sky_material.get_shader_parameter("rainbow")), 0.8)
	sky_controller._rainbow = 0.0
	sky_controller.apply()
	var gullcry_ok: bool = Sfx.stream("gull_cry") != null and Sfx.stream("gull_cry").data.size() > 44100
	var cones_n: int = chunk_manager.built_cones
	var cones_ok: bool = cones_n > 0
	# Shooting-star uniform round-trips on the sky material.
	sky_material.set_shader_parameter("shooting", 0.7)
	var shooting_ok: bool = is_equal_approx(float(sky_material.get_shader_parameter("shooting")), 0.7)
	sky_material.set_shader_parameter("shooting", 0.0)
	var foghorn_ok: bool = Sfx.stream("foghorn") != null and Sfx.stream("foghorn").data.size() > 88200
	var bellstream_ok: bool = Sfx.stream("church_bell") != null and Sfx.stream("church_bell").data.size() > 44100
	print("SELFTEST graphics noise=%s tile=%s mats=%s glow=%s lamps=%d props=%d car_fx=%s env=%s fxaa=%s msaa_hi=%s msaa_lo=%s rings=%s wetglow=%s cloud=%s roofwet=%s cateyes=%d aniso=%s bolt=%s flick=%s rainbow=%s gullcry=%s cones=%d shooting=%s foghorn=%s bellstream=%s atlas_ms=%.1f" % [
		str(noise_ok), str(tile_ok), str(mats_ok), str(glow_ok), lamps_n, props_n, str(car_ok), str(env_ok),
		str(fxaa_ok), str(msaa_high_ok), str(msaa_low_ok), str(rings_ok), str(wetglow_ok),
		str(cloud_ok), str(roofwet_ok), cateyes_n, str(aniso_ok), str(bolt_ok), str(flick_ok), str(rainbow_ok), str(gullcry_ok), cones_n, str(shooting_ok), str(foghorn_ok), str(bellstream_ok),
		float(WorldTextures.noise_build_usec) / 1000.0
	])
	return noise_ok and tile_ok and mats_ok and glow_ok and lamps_ok and props_ok and car_ok and env_ok \
		and fxaa_ok and msaa_high_ok and msaa_low_ok and rings_ok and wetglow_ok and cloud_ok and roofwet_ok and cateyes_ok and aniso_ok and bolt_ok and flick_ok and rainbow_ok and gullcry_ok and cones_ok and shooting_ok and foghorn_ok and bellstream_ok


## House: three family members inside, stairs up and down, family chat
## with Y and B. Puts Liam, the house level and the HUD back as they were.
func _selftest_home_life() -> bool:
	if home == null or player == null or hud == null:
		return false
	var fam_ok: bool = home.family_count() == 3 and home.family_name(0) == "Leah" and home.family_name(1) == "Mark" and home.family_name(2) == "Zara"
	var roles_ok: bool = fam_ok and home.family_role(0) == "Mum" and home.family_role(1) == "Dad" and home.family_role(2) == "Sister"
	var levels_ok: bool = roles_ok and home.family_level(0) == 1 and home.family_level(1) == 1 and home.family_level(2) == 2
	if not levels_ok:
		print("SELFTEST house family_ok=false")
		return false
	var inside_ok: bool = true
	for i: int in range(home.family_count()):
		var wp: Vector3 = home.family_world_pos(i)
		if WorldData.is_water(Vector2(wp.x, wp.z)):
			inside_ok = false
	var saved_at: bool = home.at_home
	var saved_level: int = home.home_level
	var saved_pos: Vector3 = player.global_position
	var saved_yaw: float = player.look_yaw
	var saved_pitch: float = player.look_pitch
	var saved_external: String = player.external_hint
	var walk_ok: bool = _home_spots_clear()
	home.at_home = true
	home.home_level = 1
	home._refresh_visible()
	# stairs: hint at the foot of the stairs, Y goes up, Y at the top comes down
	var g_trig: Vector3 = home._stair_trigger_world()
	var up_hint: String = home.stair_hint_at(g_trig)
	player.teleport_on_foot(g_trig)
	_interact_pressed()
	var up_ok: bool = home.home_level == 2 and player.global_position.distance_to(home.stair_spawn_pos()) < 0.8
	var u_trig: Vector3 = home._stair_trigger_world()
	var down_hint: String = home.stair_hint_at(u_trig)
	player.teleport_on_foot(u_trig)
	_interact_pressed()
	var down_ok: bool = home.home_level == 1 and player.global_position.distance_to(g_trig) < 1.5
	# family: Leah in the kitchen (ground floor), Zara upstairs, Y chat and B end
	var leah_pos: Vector3 = home.family_world_pos(0)
	var leah_hint: String = home.hint_at(leah_pos)
	player.teleport_on_foot(leah_pos)
	_interact_pressed()
	var talk_ok: bool = _talk_family == 0 and hud.dialogue_visible() and _talk_lines.size() >= 3 and _talk_speaker.begins_with("Leah")
	var adv_ok: bool = false
	if talk_ok:
		_interact_pressed()
		adv_ok = _talk_line_index == 1 and hud.dialogue_visible()
	_end_talk()
	var end_ok: bool = _talk_family < 0 and not hud.dialogue_visible()
	home.home_level = 2
	home._refresh_visible()
	var zara_pos: Vector3 = home.family_world_pos(2)
	var zara_ok: bool = home.hint_at(zara_pos).begins_with("Y  Talk to Zara") and home.family_talk_at(zara_pos) == 2
	var mark_ok: bool = home.family_talk_at(home.family_world_pos(2)) == 2
	# restore everything
	_end_talk()
	home.at_home = saved_at
	home.home_level = saved_level
	home._refresh_visible()
	player.teleport_on_foot(saved_pos)
	player.look_yaw = saved_yaw
	player.facing_yaw = saved_yaw
	player.look_pitch = saved_pitch
	player.external_hint = saved_external
	_update_mode_targets()
	print("SELFTEST house family=%d inside_ok=%s walk_ok=%s up_hint=%s down_hint=%s up_ok=%s down_ok=%s leah_hint=%s talk_ok=%s adv_ok=%s end_ok=%s zara_ok=%s" % [
		home.family_count(), str(inside_ok), str(walk_ok), up_hint, down_hint, str(up_ok), str(down_ok), leah_hint, str(talk_ok), str(adv_ok), str(end_ok), str(zara_ok)
	])
	return fam_ok and inside_ok and walk_ok and up_hint == "Y  Go upstairs" and down_hint == "Y  Go downstairs" and up_ok and down_ok and leah_hint.begins_with("Y  Talk to Leah") and talk_ok and adv_ok and end_ok and zara_ok and mark_ok


## True when Liam's on-foot capsule fits at every room standing spot in the
## house (spawn points, stair arrivals and one spot per room), so he can never
## be wedged inside furniture or a wall.
func _home_spots_clear() -> bool:
	if player == null or home == null:
		return false
	var spots: Array[Vector3] = home.walk_spots()
	if spots.size() < 12:
		return false
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = Player.CAPSULE_RADIUS - 0.02
	shape.height = Player.STAND_HEIGHT
	var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	params.shape = shape
	params.collision_mask = 1
	params.collide_with_bodies = true
	params.collide_with_areas = false
	params.exclude = [player.get_rid()]
	var space: PhysicsDirectSpaceState3D = player.get_world_3d().direct_space_state
	for spot: Vector3 in spots:
		params.transform = Transform3D(Basis.IDENTITY, spot + Vector3(0.0, shape.height * 0.5 + 0.02, 0.0))
		if not space.intersect_shape(params, 1).is_empty():
			return false
	return true


## Small side-effect-free check that the radio subtitle reaches the HUD and
## stays up for the whole spoken line.
func _on_radio_text_ok() -> bool:
	if hud == null or police == null or police.radio == null:
		return false
	var line: String = "All units, armed robbery in progress near Bay Street. Emergency response."
	var voice_s: float = float(police.radio._tts_seconds(line))
	var quiet_s: float = float(police.radio._estimate_seconds(line))
	_on_radio_line(line)
	# Godot only lists TTS voices when the project setting is on, and the radio
	# must speak real words, so a missing setting would bring back the babble.
	var tts_on: bool = bool(ProjectSettings.get_setting("audio/general/text_to_speech", false))
	var ok: bool = tts_on and hud.radio_text().begins_with("POLICE RADIO") and hud._radio_timer > 3.5 \
		and voice_s > quiet_s * 1.15
	hud._radio_timer = 0.0
	hud._radio_label.modulate.a = 0.0
	return ok


## True when p lies within `margin` metres of any bridge deck. Bridges raise
## the surface by metres, so the crash checks keep well clear of them (surface
## heights under or beside a deck would otherwise read as air or sinking).
func _near_bridge(p: Vector2, margin: float) -> bool:
	if not _bridge_rects_ready:
		_bridge_rects_ready = true
		for r: RoadData in WorldData.roads:
			if r.is_bridge:
				_bridge_rects.append(r.bounds)
	for rect: Rect2 in _bridge_rects:
		if rect.grow(margin).has_point(p):
			return true
	return false


## True when the chunk at p is loaded and its building colliders exist, so a
## physics shape query around p can see every building, fence and tree there.
func _chunk_colliders_ready(p: Vector2) -> bool:
	if chunk_manager == null:
		return false
	var key: Vector2i = WorldData.chunk_of(p)
	if not chunk_manager._chunks.has(key):
		return false
	var entry: Dictionary = chunk_manager._chunks[key] as Dictionary
	return entry.get("body") != null


## Crash test setup: line Liam's car up right behind a moving traffic car on
## a straight road and send it in at its own speed plus 14 m/s (about 80 km/h).
## The hit lands within about 0.1 s, before the traffic car can brake, swerve
## or reach a junction, so the ram is always square on the rear bumper.
func _selftest_prepare_crash() -> void:
	seed(424242)
	_selftest_crash_setup_ok = false
	_crash_body = null
	_crash_free_seen = false
	_crash_car_min_up = 1.0
	_crash_car_max_air = 0.0
	_crash_car_min_clear = 1.0
	_crash_car_after_speed = 0.0
	_crash_hit_speed = 0.0
	if traffic == null or car == null:
		return
	car.apply_handling_profile(0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var pick: int = -1
	# First pass wants a straight run well clear of junctions; later passes
	# relax that (but never the clear-spawn check) so the test still runs if
	# every traffic car happens to be near a bend or a junction right now.
	var min_margins: Array[float] = [14.0, 8.0, 0.0]
	var min_dots: Array[float] = [0.96, 0.90, -1.0]
	for pass_i in range(min_margins.size()):
		var min_margin: float = min_margins[pass_i]
		var min_dot: float = min_dots[pass_i]
		for i: int in range(traffic._cars.size()):
			var e: Dictionary = traffic._cars[i]
			if bool(e.get("free", false)) or bool(e.get("wreck", false)) or bool(e.get("dead", false)) or bool(e.get("parked", false)) or int(e.get("style", 0)) >= 5:
				continue
			var b: RigidBody3D = e["body"] as RigidBody3D
			if not is_instance_valid(b):
				continue
			var road: RoadData = e["road"] as RoadData
			if road == null or road.width < 6.0 or road.is_bridge or road.length < 40.0:
				continue
			if _near_bridge(Vector2(b.global_position.x, b.global_position.z), 50.0):
				continue
			var off: float = float(e.get("offset", 0.0))
			if off < min_margin or off > road.length - min_margin:
				continue
			if min_dot > -0.5:
				var dir_now: Vector2 = road.direction_at_offset(off)
				var dir_a: Vector2 = road.direction_at_offset(clampf(off - 10.0, 0.0, road.length))
				var dir_b: Vector2 = road.direction_at_offset(clampf(off + 10.0, 0.0, road.length))
				if dir_now.dot(dir_a) < min_dot or dir_now.dot(dir_b) < min_dot:
					continue
			var back_chk: Vector3 = b.global_transform.basis.z
			back_chk.y = 0.0
			if back_chk.length_squared() > 0.01:
				back_chk = back_chk.normalized()
				var sp_chk: Vector3 = b.global_position + back_chk * 5.4
				if _side_point_blocked(space, Vector3(sp_chk.x, WorldData.driving_surface_height(Vector2(sp_chk.x, sp_chk.z)) + 1.02, sp_chk.z)):
					continue
				# the launch corridor between spawn and the target's rear must
				# be clear too (a kerbside parked car there would slow the ram)
				var mid_chk: Vector3 = b.global_position + back_chk * 3.8
				if _side_point_blocked(space, Vector3(mid_chk.x, WorldData.driving_surface_height(Vector2(mid_chk.x, mid_chk.z)) + 1.02, mid_chk.z), 1.1):
					continue
				var mid_chk2: Vector3 = b.global_position + back_chk * 4.9
				if _side_point_blocked(space, Vector3(mid_chk2.x, WorldData.driving_surface_height(Vector2(mid_chk2.x, mid_chk2.z)) + 1.02, mid_chk2.z), 1.1):
					continue
			pick = i
			break
		if pick >= 0:
			_crash_pass = pass_i
			break
	if pick < 0:
		return
	var entry: Dictionary = traffic._cars[pick]
	var tbody: RigidBody3D = entry["body"] as RigidBody3D
	var back: Vector3 = tbody.global_transform.basis.z
	back.y = 0.0
	if back.length_squared() < 0.01:
		return
	back = back.normalized()
	# Right behind the traffic car's rear bumper (about 1.2 m gap): close
	# enough that its evade AI cannot dodge the ram.
	var start_pos: Vector3 = tbody.global_position + back * 5.4
	start_pos.y = WorldData.driving_surface_height(Vector2(start_pos.x, start_pos.z)) + 0.12
	if _side_point_blocked(space, start_pos + Vector3(0.0, 0.9, 0.0)):
		return
	var launch: float = minf(maxf(0.0, float(entry.get("cur_speed", 9.0))) + 14.0, 30.0)
	var yaw: float = atan2(back.x, back.z)
	car.set_spawn(Transform3D(Basis(Vector3.UP, yaw), start_pos))
	car._ground_ready = false
	car.linear_velocity = -back * launch
	# Hold the throttle through the ram, like a real drive: launched
	# ballistically the drivetrain drag would kill the speed before the
	# frozen traffic body registers the hit and the shove reads weak.
	Input.action_press("accelerate")
	_crash_launch_speed = launch
	_crash_target_speed0 = float(entry.get("cur_speed", 0.0))
	_crash_body = tbody
	_crash_hit_pos = tbody.global_position
	_selftest_crash_setup_ok = true


## Crash check: the traffic car must be shoved (free, moving), and Liam's car
## must stay upright and on the road (no flying, no flips).
func _selftest_check_crash() -> bool:
	Input.action_release("accelerate")
	var moved: float = 0.0
	if _crash_free_seen and _crash_body != null and is_instance_valid(_crash_body):
		moved = Vector2(_crash_body.global_position.x - _crash_hit_pos.x, _crash_body.global_position.z - _crash_hit_pos.z).length()
	var upright_ok: bool = _selftest_crash_setup_ok and _crash_car_min_up > 0.80
	var grounded_ok: bool = _selftest_crash_setup_ok and _crash_car_max_air < 0.45
	var floor_ok: bool = _selftest_crash_setup_ok and _crash_car_min_clear > -0.16
	var shove_ok: bool = _crash_free_seen and _crash_car_after_speed > 5.0
	var traffic_ok: bool = _crash_free_seen and _crash_hit_speed > 1.5 and moved > 0.6
	var ok: bool = upright_ok and grounded_ok and floor_ok and shove_ok and traffic_ok
	var crash_style: int = -1
	if traffic != null and _crash_body != null and is_instance_valid(_crash_body):
		var ce2: int = traffic._entry_index_for_body(_crash_body)
		if ce2 >= 0:
			crash_style = int(traffic._cars[ce2].get("style", -1))
	print("SELFTEST crash setup=%s free_seen=%s hit_speed=%.1f traffic_moved=%.1f car_min_up=%.2f car_max_air=%.2f car_min_clear=%.2f after_speed=%.1f style=%d launch=%.1f target0=%.1f pass=%d hero_pre=%.1f frames=%d gap_free=%.1f ok=%s" % [
		str(_selftest_crash_setup_ok), str(_crash_free_seen), _crash_hit_speed, moved, _crash_car_min_up, _crash_car_max_air,
		_crash_car_min_clear, _crash_car_after_speed, crash_style, _crash_launch_speed, _crash_target_speed0, _crash_pass, _crash_hero_max_pre, _crash_frames_pre, _crash_gap_at_free, str(ok)
	])
	return ok


## Side-crash test setup: ram a parked car-sized blocker in the doors at
## about 86 km/h on a clear straight road near the car. The blocker is a
## frozen physics body (not live traffic, so no swerve or AI can spoil the
## run), and the spot must sit in chunks whose building colliders already
## exist, so the clear-path checks can see every building. A side hit is the
## crash that used to roll the body and push it under the road, so this
## checks that the chassis stays on top of the road and upright.
func _selftest_prepare_side_crash() -> void:
	# Fresh deterministic RNG stream for the crash stages: their outcomes
	# must not drift when earlier stages gain new random draws.
	seed(424242)
	_selftest_side_setup_ok = false
	_side_body = null
	_side_hit_seen = false
	_side_car_min_up = 1.0
	_side_car_max_air = 0.0
	_side_car_min_clear = 1.0
	_side_hit_speed = 0.0
	if car == null:
		return
	car.apply_handling_profile(0)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var car2: Vector2 = Vector2(car.global_position.x, car.global_position.z)
	for ri: int in range(WorldData.roads.size()):
		var road: RoadData = WorldData.roads[ri]
		if road == null or road.width < 6.0 or road.is_bridge or road.length < 40.0:
			continue
		for frac: float in [0.5, 0.4, 0.6, 0.3, 0.7]:
			var offset: float = road.length * frac
			var base: Vector2 = road.point_at_offset(offset)
			if base.distance_to(car2) > 200.0 or _near_bridge(base, 50.0):
				continue
			var along: Vector2 = road.direction_at_offset(offset)
			if along.length_squared() < 0.01:
				continue
			along = along.normalized()
			var along_a: Vector2 = road.direction_at_offset(clampf(offset - 5.0, 0.0, road.length))
			var along_b: Vector2 = road.direction_at_offset(clampf(offset + 5.0, 0.0, road.length))
			if along.dot(along_a) < 0.95 or along.dot(along_b) < 0.95:
				continue
			var across: Vector2 = Vector2(-along.y, along.x)
			var road_y: float = WorldData.ROAD_SURFACE_Y + road.height_at_offset(offset)
			for side_sign: float in [1.0, -1.0]:
				var side2: Vector2 = across * side_sign
				var spawn2: Vector2 = base + side2 * 8.5
				var spot_ok: bool = true
				for di: int in range(9):
					var pt2: Vector2 = spawn2.lerp(base, float(di) / 8.0)
					if WorldData.is_water(pt2) or absf(WorldData.driving_surface_height(pt2) - road_y) > 0.3:
						spot_ok = false
						break
					if not _chunk_colliders_ready(pt2):
						spot_ok = false
						break
					if _side_point_blocked(space, Vector3(pt2.x, road_y + 0.9, pt2.y)):
						spot_ok = false
						break
				if not spot_ok:
					continue
				# Keep the blocker footprint clear of bridges and raised decks.
				for edge: Vector2 in [base + along * 2.2, base - along * 2.2]:
					if absf(WorldData.driving_surface_height(edge) - road_y) > 0.3:
						spot_ok = false
						break
				if spot_ok:
					_start_side_crash(base, side2, along, road_y)
					return


func _start_side_crash(target2: Vector2, side2: Vector2, along: Vector2, road_y: float) -> void:
	var blocker: RigidBody3D = RigidBody3D.new()
	blocker.name = "SelftestSideBlocker"
	blocker.freeze = true
	blocker.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	blocker.axis_lock_linear_y = true
	blocker.axis_lock_angular_x = true
	blocker.axis_lock_angular_z = true
	blocker.gravity_scale = 0.0
	blocker.collision_layer = 1
	blocker.collision_mask = 0
	var material: PhysicsMaterial = PhysicsMaterial.new()
	material.friction = 0.55
	material.bounce = 0.04
	blocker.physics_material_override = material
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.78, 1.05, 4.2)
	var col: CollisionShape3D = CollisionShape3D.new()
	col.shape = shape
	col.position = Vector3(0.0, 0.86, 0.0)
	blocker.add_child(col)
	add_child(blocker)
	var blocker_yaw: float = atan2(-along.x, -along.y)
	blocker.global_transform = Transform3D(Basis(Vector3.UP, blocker_yaw), Vector3(target2.x, road_y, target2.y))
	var spawn2: Vector2 = target2 + side2 * 8.5
	var dir: Vector3 = Vector3(-side2.x, 0.0, -side2.y)
	var start_pos: Vector3 = Vector3(spawn2.x, WorldData.driving_surface_height(spawn2) + 0.12, spawn2.y)
	var yaw: float = atan2(-dir.x, -dir.z)
	car.set_spawn(Transform3D(Basis(Vector3.UP, yaw), start_pos))
	car._ground_ready = false
	car.linear_velocity = dir * 24.0
	_side_body = blocker
	_selftest_side_setup_ok = true


func _side_point_blocked(space: PhysicsDirectSpaceState3D, p: Vector3, radius: float = 2.0) -> bool:
	var params: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var sphere: SphereShape3D = SphereShape3D.new()
	sphere.radius = radius
	params.shape = sphere
	params.collision_mask = 1
	params.transform = Transform3D(Basis.IDENTITY, p)
	return not space.intersect_shape(params, 1).is_empty()


## Side-crash check: Liam's car must hit the blocker, stay upright, stay on
## the road and never sink into the road surface (no going through the floor
## in the roll that a door hit causes).
func _selftest_check_side_crash() -> bool:
	var hit_ok: bool = _selftest_side_setup_ok and _side_hit_seen and _side_hit_speed > 12.0
	var upright_ok: bool = _selftest_side_setup_ok and _side_car_min_up > 0.80
	var grounded_ok: bool = _selftest_side_setup_ok and _side_car_max_air < 0.65
	var floor_ok: bool = _selftest_side_setup_ok and _side_car_min_clear > -0.25
	var ok: bool = hit_ok and upright_ok and grounded_ok and floor_ok
	print("SELFTEST crash_side setup=%s hit=%s hit_speed=%.1f car_min_up=%.2f car_max_air=%.2f car_min_clear=%.2f ok=%s" % [
		str(_selftest_side_setup_ok), str(_side_hit_seen), _side_hit_speed, _side_car_min_up, _side_car_max_air, _side_car_min_clear, str(ok)
	])
	if _side_body != null and is_instance_valid(_side_body):
		_side_body.queue_free()
	_side_body = null
	return ok


func _selftest_finish(travelled: float, brake_ok: bool, foot_ok: bool = true) -> void:
	var weather_ok: bool = _selftest_weather_cycle_ok and _selftest_rain_wetness > 0.05 and sky_controller.wetness < 0.6 and sky_controller.rain_amount < 0.05 and sky_controller.weather_name() == "CLEAR"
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
	# LB weapon wheel, X combat, Y interact, D-pad up phone, B reload, right stick look.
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
	if not _action_has_button(&"wheel_foot", 9) or not _action_has_button(&"reload_foot", 1):
		return false
	if not _action_has_button(&"combat", 2) or not _action_has_button(&"weapon_prev", 13):
		return false
	if not _action_has_button(&"weapon_next", 14):
		return false
	if not _action_has_button(&"map_close", 1) or not _action_has_button(&"drink_zombik", 12):
		return false
	# Map zoom: LT (axis 4) zooms out, RT (axis 5) zooms in.
	if not _action_has_axis(&"map_zoom_in", 5, 1.0) or not _action_has_axis(&"map_zoom_out", 4, 1.0):
		return false
	# Menus: A confirms, B goes back (built-in UI actions have no joypad by default).
	if not _action_has_button(&"ui_accept", 0) or not _action_has_button(&"ui_cancel", 1):
		return false
	return true


## Enterable shops and robbery shops: in real buildings, walk in at the door,
## use the counter, walk out again. Robbery shops: hold up the cashier at
## gunpoint or shoot them and open the register. Leaves the game state as it
## found it as far as possible.
func _selftest_enterables() -> bool:
	if shops == null or robberies == null or shops.shop_count() < 2 or robberies.spot_count() < 2:
		return false
	var in_buildings: bool = true
	for spot: Dictionary in shops.spots():
		var bi: int = int(spot["building"])
		if bi < 0 or not WorldData.excluded_buildings.has(bi):
			in_buildings = false
		if not ShopSite.clear_of_road(spot["pos"] as Vector2, 0.8):
			in_buildings = false
	for spot2: Dictionary in robberies.spots():
		var bi2: int = int(spot2["building"])
		if bi2 < 0 or not WorldData.excluded_buildings.has(bi2):
			in_buildings = false
		if not ShopSite.clear_of_road(spot2["pos"] as Vector2, 0.8):
			in_buildings = false

	# shop: door -> interior -> counter -> leave (no player needed)
	var shop_flow_ok: bool = false
	var s0: Dictionary = shops.spots()[0]
	var s_out: Vector3 = s0["outside_pos"] as Vector3
	if shops.try_interact(s0["door_pos"] as Vector3) == 1 and shops.at_shop_index() == 0:
		var interior: ShopInterior = s0["interior"] as ShopInterior
		var inside_ok: bool = shops.interior_spawn_pos().x < -8000.0 and not WorldData.is_water(Vector2(shops.interior_spawn_pos().x, shops.interior_spawn_pos().z))
		var visible_ok: bool = interior.visible and shops.stream_anchor() != null
		var counter_ok: bool = shops.try_interact(s0["counter_pos"] as Vector3) == 2
		var hints_ok: bool = shops.hint_at(s0["counter_pos"] as Vector3).begins_with("Y") and shops.hint_at(s0["door_inside"] as Vector3).begins_with("Y")
		var leave_ok: bool = shops.try_interact(s0["door_inside"] as Vector3) == 1 and shops.at_shop_index() == -1 \
			and shops.last_outside_pos().distance_to(s_out) < 0.05 and not interior.visible and shops.hint_at(s_out).begins_with("Y")
		shop_flow_ok = inside_ok and visible_ok and counter_ok and hints_ok and leave_ok
		shops.force_leave()

	# Everything else runs on foot.
	if in_vehicle and is_instance_valid(car) and car.speed_kmh <= 12.0 and not _dying_active:
		_try_exit_vehicle()
	if in_vehicle or not player.active_on_foot:
		return false
	var armed_ok: bool = player.active_weapon() != null and player.equipped_id != "unarmed"
	if not armed_ok:
		return false

	# robbery shop without robbing: door -> interior -> cashier + register hints -> leave
	var rob_flow_ok: bool = false
	var r0: Dictionary = robberies.spots()[0]
	player.teleport_on_foot(r0["outside_pos"] as Vector3)
	_interact_pressed()
	var in_r0_ok: bool = robberies.at_spot_index() == 0
	player.teleport_on_foot(r0["counter_pos"] as Vector3)
	var r_aim_hint: String = robberies.hint_at(player.global_position)
	var r_door_hint: String = robberies.hint_at(r0["door_inside"] as Vector3)
	var r_interior: ShopInterior = r0["interior"] as ShopInterior
	if in_r0_ok and not bool(r0["robbed"]):
		var r_cashier_ok: bool = bool(r0["cashier_alive"]) and String(robberies.cashier_state()) == "alive" and String(robberies.register_state()) == "closed"
		var r_hint_ok: bool = r_aim_hint.begins_with("Aim") and r_door_hint.begins_with("Y")
		# Y at the counter must NOT rob a live cashier any more.
		_interact_pressed()
		var no_y_rob: bool = not bool(r0["robbed"])
		player.teleport_on_foot(r0["door_inside"] as Vector3)
		_interact_pressed()
		var r_leave_ok: bool = robberies.at_spot_index() == -1 and player.global_position.distance_to(r0["outside_pos"] as Vector3) < 0.6 and not r_interior.visible
		rob_flow_ok = r_cashier_ok and r_hint_ok and no_y_rob and r_leave_ok
	robberies.force_leave()

	# full game flow: shop menu in/out, then hold-up at spot 0, then shoot + register at spot 1.
	var glue_ok: bool = false
	var cash_before: int = player.cash
	var g_shop: Dictionary = shops.spots()[1]
	player.teleport_on_foot(g_shop["outside_pos"] as Vector3)
	_interact_pressed()
	var in_shop_ok: bool = shops.at_shop_index() == 1 and player.global_position.distance_to(g_shop["inside_spawn"] as Vector3) < 0.6
	player.teleport_on_foot(g_shop["counter_pos"] as Vector3)
	_interact_pressed()
	var menu_ok: bool = _shop_open and shop_ui != null and shop_ui.is_open() and get_tree().paused
	_close_shop()
	var closed_ok: bool = not _shop_open and not get_tree().paused and (shop_ui == null or not shop_ui.is_open())
	player.teleport_on_foot(g_shop["door_inside"] as Vector3)
	_interact_pressed()
	var out_shop_ok: bool = shops.at_shop_index() == -1 and player.global_position.distance_to(g_shop["outside_pos"] as Vector3) < 0.6

	# hold-up: enter, stand at the counter, aim at the cashier, keep aiming.
	var g_rob: Dictionary = robberies.spots()[0]
	player.teleport_on_foot(g_rob["outside_pos"] as Vector3)
	_interact_pressed()
	var in_rob_ok: bool = robberies.at_spot_index() == 0
	player.teleport_on_foot(g_rob["counter_pos"] as Vector3)
	var cpos: Vector3 = robberies.active_cashier_pos()
	var ppos: Vector3 = player.global_position
	player.look_yaw = atan2(-(cpos.x - ppos.x), -(cpos.z - ppos.z))
	player.facing_yaw = player.look_yaw
	player.set_touch_aim(true)
	var mid_progress: float = 0.0
	for i in range(30):
		robberies._process(0.05)
		if i == 13:
			mid_progress = robberies.hold_up_progress()
	player.set_touch_aim(false)
	var robbed_ok: bool = bool(g_rob["robbed"]) and player.cash > cash_before
	var holdup_ok: bool = bool(g_rob["robbed"]) and String(robberies.register_state()) == "empty" \
		and String(robberies.cashier_state()) == "robbed" and mid_progress > 0.4
	player.teleport_on_foot(g_rob["door_inside"] as Vector3)
	_interact_pressed()
	var out_rob_ok: bool = robberies.at_spot_index() == -1 and player.global_position.distance_to(g_rob["outside_pos"] as Vector3) < 0.6

	# shoot path on spot 1: shoot the cashier, then Y at the register.
	var shot_ok: bool = false
	var g_rob2: Dictionary = robberies.spots()[1]
	var cash1: int = player.cash
	player.teleport_on_foot(g_rob2["outside_pos"] as Vector3)
	_interact_pressed()
	var in_rob2_ok: bool = robberies.at_spot_index() == 1
	if in_rob2_ok:
		player.teleport_on_foot(g_rob2["counter_pos"] as Vector3)
		var c2: Vector3 = robberies.active_cashier_pos()
		var p2: Vector3 = player.global_position
		var from2: Vector3 = Vector3(p2.x, p2.y + 1.35, p2.z)
		var to2: Vector3 = Vector3(c2.x, c2.y + 1.15, c2.z)
		var dir2: Vector3 = (to2 - from2).normalized()
		var shot_hit: bool = robberies.shot_at(from2, dir2, from2.distance_to(to2) + 1.5, 20.0)
		var cashier_down: bool = String(robberies.cashier_state()) == "down" and not bool(g_rob2["robbed"])
		var reg_hint: String = robberies.hint_at(player.global_position)
		_interact_pressed()
		shot_ok = shot_hit and cashier_down and reg_hint.begins_with("Y") and bool(g_rob2["robbed"]) \
			and player.cash > cash1 and String(robberies.register_state()) == "empty"
		player.teleport_on_foot(g_rob2["door_inside"] as Vector3)
		_interact_pressed()
	shot_ok = shot_ok and robberies.at_spot_index() == -1

	# restore state and get back in the car
	player.set_touch_aim(false)
	player.cash = cash_before
	_clear_wanted_state()
	shops.force_leave()
	robberies.force_leave()
	player.teleport_on_foot(car.global_transform * Vector3(1.45, 0.0, 0.15))
	_interact_pressed()
	glue_ok = in_shop_ok and menu_ok and closed_ok and out_shop_ok and in_rob_ok and robbed_ok and holdup_ok and out_rob_ok and shot_ok and in_vehicle
	print("SELFTEST enterables buildings=%s shop=%s rob=%s glue=%s in_shop=%s menu=%s out_shop=%s in_rob=%s hold=%s out_rob=%s shot=%s cashier_hint=%s" % [
		str(in_buildings), str(shop_flow_ok), str(rob_flow_ok), str(glue_ok), str(in_shop_ok), str(menu_ok),
		str(out_shop_ok), str(in_rob_ok), str(robbed_ok and holdup_ok), str(out_rob_ok), str(shot_ok), r_aim_hint
	])
	return in_buildings and shop_flow_ok and rob_flow_ok and glue_ok
