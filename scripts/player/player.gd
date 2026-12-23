class_name Player
extends CharacterBody3D
## On-foot player: third-person orbit camera, walking, sprint toggle, jump,
## cover crouch, phone, pickups and weapons (pistol / SMG, aim, shoot, reload,
## weapon wheel, melee) plus drive-by shooting from the car window.

signal notice(text: String)
signal phone_toggle_requested
signal enter_vehicle_requested
signal water_reset_requested
signal knocked_out
signal shot_fired(from_pos: Vector3, dir: Vector3, max_dist: float, damage: float)
## Liam's cash changed by `delta` (positive = in, negative = out).
signal cash_changed(delta: int, reason: String)

const MAX_HEALTH: float = 100.0
const REGEN_DELAY: float = 5.0
const REGEN_RATE: float = 2.2
const FOCUS_FACTOR: float = 0.55
const WALK_SPEED: float = 2.5
const SPRINT_SPEED: float = 6.2
const AIM_SPEED: float = 1.6
const COVER_SPEED: float = 1.5
const GROUND_ACCEL: float = 24.0
const AIR_ACCEL: float = 6.0
const JUMP_SPEED: float = 5.2
const GRAVITY: float = 15.0
const TURN_RATE: float = 12.0
const STICK_LOOK_SPEED: float = 2.6
## Right-stick look eases back to the centre view (behind Liam) after you let go.
const LOOK_RECENTRE_DELAY: float = 0.45
const LOOK_RECENTRE_SPEED: float = 7.5
const LOOK_REST_PITCH: float = -0.18
const MOUSE_SENSITIVITY: float = 0.0024
const PITCH_MIN: float = -1.15
const PITCH_MAX: float = 0.55
const STAND_HEIGHT: float = 1.8
const COVER_HEIGHT: float = 1.15
const CAPSULE_RADIUS: float = 0.36
const CAM_DISTANCE: float = 4.2
const CAM_AIM_DISTANCE: float = 2.35
const CAM_SHOULDER: float = 0.45
const CAM_AIM_SHOULDER: float = 0.58
const CAM_HEIGHT: float = 1.52
const CAM_COVER_HEIGHT: float = 1.02
const INTERACT_RANGE: float = 2.4
const EXIT_ANIM_TIME: float = 0.55
const MELEE_RANGE: float = 2.3
const BAT_RANGE: float = 2.7
const BAT_DAMAGE: float = 78.0
const BAT_COOLDOWN: float = 0.65
## Bay water surface (matches the WorldSurface plane) and the feet
## depth when floating at it (chin above water).
const WATER_Y: float = 0.06
const WATER_FEET_Y: float = WATER_Y - 1.35
const SWIM_SPEED: float = 2.7
const SWIM_SPRINT_SPEED: float = 3.9
const MAX_FX: int = 56
const RECOIL_RECOVERY: float = 9.0
const BLOOM_RECOVERY: float = 4.2
## GTA-style wheel: 8 fixed slots, clockwise from the top.
const WHEEL_SLOTS: Array = ["unarmed", "melee", "pistol", "smg", "shotgun", "rifle", "heavy", "thrown"]

var car: Car
var in_vehicle: bool = true
var active_on_foot: bool = false
var camera: Camera3D
var _flashlight: SpotLight3D = null
var flashlight_on: bool = false
var mesh_rig: PlayerMesh
var people: PedestrianManager
var health: float = MAX_HEALTH
var focus_active: bool = false
var external_hint: String = ""
var phone_open: bool = false
## Brief lockout of weapon buttons after closing the phone, so the B press
## that puts the phone away cannot also start a reload.
var action_lock: float = 0.0

var look_yaw: float = 0.0
var look_pitch: float = -0.18
## Pause-menu look settings (persisted by Game): additive FOV in degrees,
## look sensitivity multiplier and Y invert for mouse/touch/stick look.
var fov_offset: float = 0.0
var look_sensitivity: float = 1.0
var invert_look: bool = false
var facing_yaw: float = 0.0
var grounded: bool = true
var sprinting: bool = false
var in_cover: bool = false
var aiming: bool = false
var reloading: bool = false
var reload_left: float = 0.0

var weapons: Array[WeaponDef] = []
var equipped_id: String = "pistol"
var has_bat: bool = false
var weapon_index: int = 0
var wheel_open: bool = false
var wheel_index: int = 2
var cash: int = 0
var zombiks: int = 0
var energy_boost: float = 0.0
var dying: bool = false
var dying_time: float = 0.0
var exit_anim: float = 0.0

# touch input written by TouchControls
var touch_fwd: bool = false
var touch_back: bool = false
var touch_left: bool = false
var touch_right: bool = false
var touch_fire: bool = false
var touch_aim: bool = false
var touch_wheel: bool = false
var touch_focus: bool = false

var _l3_timer: float = -1.0
var _r3_timer: float = -1.0
var _chord_down: bool = false
var _hurt_timer: float = 0.0
var _regen_delay: float = 0.0
var _collision: CollisionShape3D
var _capsule: CapsuleShape3D
var _fire_held: bool = false
var _fire_cooldown: float = 0.0
var _punch_timer: float = 0.0
var _punch_cooldown: float = 0.0
var _punch_was_held: bool = false
var _shot_pose_timer: float = 0.0
var _wheel_held_prev: bool = false
var _wheel_stick_latched: bool = false
var _look_idle: float = 0.0
var _look_auto: bool = false
var _water_time: float = 0.0
var _stuck_time: float = 0.0
var input_locked: bool = false
var swimming: bool = false
var _walk_phase: float = 0.0
var _step_timer: float = 0.0
var _out_of_ammo_cooldown: float = 0.0

var _touch_jump_queued: bool = false
var _touch_combat_queued: bool = false
var _touch_reload_queued: bool = false

var _cam_pos: Vector3 = Vector3.ZERO
var _cam_look: Vector3 = Vector3.ZERO
var _cam_ready: bool = false

var _pickups: Array[Dictionary] = []
var _fx: Array[Dictionary] = []
var _tracer_material: StandardMaterial3D
var _spark_material: StandardMaterial3D
var _flash_material: StandardMaterial3D
var _smoke_material: StandardMaterial3D
var _casing_material: StandardMaterial3D
var _smoke_mesh: SphereMesh
var _spark_mesh: BoxMesh
var _casing_mesh: BoxMesh
var _flash_meshes: Dictionary = {}
var _recoil_pitch: float = 0.0
var _recoil_yaw: float = 0.0
var _spread_bloom: float = 0.0
var _gun_player: AudioStreamPlayer


func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	_capsule = CapsuleShape3D.new()
	_capsule.radius = CAPSULE_RADIUS
	_capsule.height = STAND_HEIGHT
	_collision = CollisionShape3D.new()
	_collision.shape = _capsule
	_collision.position = Vector3(0.0, STAND_HEIGHT * 0.5, 0.0)
	add_child(_collision)

	mesh_rig = PlayerMesh.new()
	mesh_rig.name = "Mesh"
	add_child(mesh_rig)

	camera = Camera3D.new()
	camera.name = "FootCamera"
	camera.near = 0.1
	camera.far = 4200.0
	camera.fov = 70.0
	camera.top_level = true
	add_child(camera)
	camera.current = false
	_flashlight = SpotLight3D.new()
	_flashlight.name = "Flashlight"
	_flashlight.position = Vector3(0.18, -0.12, -0.2)
	_flashlight.spot_range = 45.0
	_flashlight.spot_angle = 33.0
	_flashlight.spot_attenuation = 0.7
	_flashlight.light_energy = 0.0
	_flashlight.shadow_enabled = false
	camera.add_child(_flashlight)

	weapons = [WeaponDef.pistol(), WeaponDef.smg()]
	equipped_id = "pistol"
	weapon_index = 0
	wheel_index = slot_for_id("pistol")

	_tracer_material = _fx_material(Color(1.0, 0.82, 0.42), 4.0)
	_spark_material = _fx_material(Color(1.0, 0.62, 0.20), 4.5)
	_flash_material = _fx_material(Color(1.0, 0.86, 0.55), 6.0)
	_setup_shot_fx()

	_gun_player = AudioStreamPlayer.new()
	_gun_player.name = "GunAudio"
	_gun_player.volume_db = -9.0
	add_child(_gun_player)

	_set_active(false)
	set_process(true)
	set_physics_process(true)


func _fx_material(color: Color, energy: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	return mat


func _setup_shot_fx() -> void:
	_smoke_mesh = SphereMesh.new()
	_smoke_mesh.radius = 0.13
	_smoke_mesh.height = 0.26
	_smoke_mesh.radial_segments = 8
	_smoke_mesh.rings = 4
	_spark_mesh = BoxMesh.new()
	_spark_mesh.size = Vector3(0.022, 0.022, 0.085)
	_casing_mesh = BoxMesh.new()
	_casing_mesh.size = Vector3(0.016, 0.016, 0.044)
	_smoke_material = StandardMaterial3D.new()
	_smoke_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_material.albedo_color = Color(0.66, 0.67, 0.69, 0.42)
	_smoke_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_casing_material = StandardMaterial3D.new()
	_casing_material.albedo_color = Color(0.78, 0.55, 0.14)
	_casing_material.metallic = 0.85
	_casing_material.roughness = 0.28
	_casing_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_flash_meshes = {
		"pistol": _make_flash_mesh(0.85),
		"smg": _make_flash_mesh(0.72),
		"shotgun": _make_flash_mesh(1.65),
		"rifle": _make_flash_mesh(1.05),
	}


## Brighter multi-spike muzzle flash, built once per weapon size.
func _make_flash_mesh(flash_scale: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var parts: Array = [
		[Vector3(0.10, 0.10, 0.46), Vector3(0.0, 0.0, -0.18)],
		[Vector3(0.27, 0.032, 0.15), Vector3(0.0, 0.0, -0.03)],
		[Vector3(0.032, 0.27, 0.15), Vector3(0.0, 0.0, -0.03)],
		[Vector3(0.065, 0.065, 0.25), Vector3(0.10, 0.08, -0.29)],
		[Vector3(0.065, 0.065, 0.25), Vector3(-0.09, -0.07, -0.25)],
	]
	for part_v: Variant in parts:
		var part: Array = part_v as Array
		_append_flash_box(st, (part[1] as Vector3) * flash_scale, (part[0] as Vector3) * flash_scale)
	var mesh: ArrayMesh = ArrayMesh.new()
	st.commit(mesh)
	return mesh


func _append_flash_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z), center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z), center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z), center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z), center + Vector3(-h.x, h.y, h.z),
	]
	var faces: Array = [
		[0, 1, 2, 3, Vector3(0.0, 0.0, -1.0)],
		[5, 4, 7, 6, Vector3(0.0, 0.0, 1.0)],
		[4, 0, 3, 7, Vector3(-1.0, 0.0, 0.0)],
		[1, 5, 6, 2, Vector3(1.0, 0.0, 0.0)],
		[4, 5, 1, 0, Vector3(0.0, -1.0, 0.0)],
		[3, 2, 6, 7, Vector3(0.0, 1.0, 0.0)],
	]
	for face_v: Variant in faces:
		var face: Array = face_v as Array
		var normal: Vector3 = face[4] as Vector3
		var order: Array[int] = [int(face[0]), int(face[1]), int(face[2]), int(face[0]), int(face[2]), int(face[3])]
		for idx: int in order:
			st.set_normal(normal)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(corners[idx])



func _set_active(active: bool) -> void:
	active_on_foot = active
	visible = active
	if _collision != null:
		_collision.disabled = not active
	if camera != null:
		camera.current = active


func _set_stance_shapes() -> void:
	var height: float = COVER_HEIGHT if in_cover else STAND_HEIGHT
	_capsule.height = height
	_collision.position.y = height * 0.5


func enter_foot(p_car: Car, spot: Vector3, yaw: float) -> void:
	car = p_car
	in_vehicle = false
	var ground_y: float = WorldData.driving_surface_height(Vector2(spot.x, spot.z))
	global_position = Vector3(spot.x, ground_y, spot.z)
	velocity = Vector3.ZERO
	grounded = true
	_water_time = 0.0
	swimming = false
	exit_anim = 0.0
	look_yaw = yaw
	facing_yaw = yaw
	look_pitch = LOOK_REST_PITCH
	_look_idle = 0.0
	_look_auto = false
	sprinting = false
	in_cover = false
	aiming = false
	reloading = false
	reload_left = 0.0
	wheel_open = false
	wheel_index = slot_for_equipped()
	_fire_held = false
	_punch_was_held = false
	_punch_timer = 0.0
	_shot_pose_timer = 0.0
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_spread_bloom = 0.0
	_wheel_held_prev = false
	phone_open = false
	_step_timer = 0.0
	_cam_ready = false
	_l3_timer = -1.0
	_r3_timer = -1.0
	_chord_down = false
	_set_stance_shapes()
	_set_active(true)


## Step-out animation: he ducks out of the car and straightens up.
func play_exit_anim() -> void:
	exit_anim = EXIT_ANIM_TIME


func leave_foot() -> void:
	_set_active(false)
	in_vehicle = true
	velocity = Vector3.ZERO
	grounded = true
	swimming = false
	aiming = false
	wheel_open = false
	reloading = false
	sprinting = false
	in_cover = false
	_fire_held = false
	phone_open = false
	_l3_timer = -1.0
	_r3_timer = -1.0
	_chord_down = false
	focus_active = false
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_spread_bloom = 0.0
	reset_touch_inputs()


func set_foot_camera_current(on: bool) -> void:
	if camera != null:
		camera.current = on
	if not on:
		_cam_ready = false


func teleport_on_foot(pos: Vector3) -> void:
	var ground_y: float = WorldData.driving_surface_height(Vector2(pos.x, pos.z))
	global_position = Vector3(pos.x, ground_y, pos.z)
	velocity = Vector3.ZERO
	grounded = true
	_water_time = 0.0
	_stuck_time = 0.0
	_cam_ready = false


func reset_touch_inputs() -> void:
	touch_fwd = false
	touch_back = false
	touch_left = false
	touch_right = false
	touch_fire = false
	touch_aim = false
	touch_wheel = false
	touch_focus = false
	_wheel_held_prev = false
	_touch_jump_queued = false
	_touch_combat_queued = false
	_touch_reload_queued = false


func set_touch_focus(pressed: bool) -> void:
	touch_focus = pressed


func take_damage(amount: float, _from_pos: Vector3) -> void:
	if health <= 0.0 or dying:
		return
	health = maxf(0.0, health - amount)
	_hurt_timer = 0.4
	_regen_delay = REGEN_DELAY
	if health <= 0.0:
		health = 0.0
		dying = true
		dying_time = 0.0
		wheel_open = false
		aiming = false
		sprinting = false
		in_cover = false
		reloading = false
		reload_left = 0.0
		_fire_held = false
		velocity.x = 0.0
		velocity.z = 0.0
		knocked_out.emit()


func revive() -> void:
	dying = false
	dying_time = 0.0
	health = MAX_HEALTH
	velocity = Vector3.ZERO
	grounded = true
	_hurt_timer = 0.0
	_regen_delay = 0.0
	_water_time = 0.0
	_recoil_pitch = 0.0
	_recoil_yaw = 0.0
	_spread_bloom = 0.0
	_cam_ready = false
	if mesh_rig != null:
		mesh_rig.reset_death()


func heal(amount: float) -> void:
	if dying:
		return
	health = minf(MAX_HEALTH, health + amount)
	_hurt_timer = 0.0
	_regen_delay = 0.0


func restore_health() -> void:
	health = MAX_HEALTH
	_hurt_timer = 0.0
	_regen_delay = 0.0


func drink_zombik() -> void:
	if dying or wheel_open:
		return
	if zombiks <= 0:
		notice.emit("No Zombik - buy one at a supermarket")
		return
	zombiks -= 1
	energy_boost = 14.0
	health = minf(MAX_HEALTH, health + 35.0)
	_regen_delay = 0.0
	Sfx.play(self, "slurp", -5.0)
	notice.emit("Zombik! +35 HP · ENERGY BOOST")


# ---------------------------------------------------------------------------
# Touch helpers (called by TouchControls)
# ---------------------------------------------------------------------------

func set_touch_wheel(pressed: bool) -> void:
	touch_wheel = pressed


func set_touch_fire(pressed: bool) -> void:
	touch_fire = pressed


func set_touch_aim(pressed: bool) -> void:
	touch_aim = pressed


func request_jump() -> void:
	_touch_jump_queued = true


func request_reload() -> void:
	_touch_reload_queued = true


func request_combat() -> void:
	_touch_combat_queued = true


func request_phone() -> void:
	if active_on_foot and not wheel_open:
		phone_toggle_requested.emit()


func toggle_sprint() -> void:
	if not active_on_foot or wheel_open:
		return
	if in_cover:
		in_cover = false
		_set_stance_shapes()
	sprinting = not sprinting


func toggle_cover() -> void:
	if not active_on_foot or wheel_open:
		return
	if sprinting:
		sprinting = false
	if aiming:
		aiming = false
	in_cover = not in_cover
	_set_stance_shapes()


func add_touch_look(delta_px: Vector2) -> void:
	if not active_on_foot:
		return
	var sens: float = MOUSE_SENSITIVITY * 1.15 * look_sensitivity
	look_yaw -= delta_px.x * sens
	look_pitch = clampf(look_pitch - delta_px.y * sens * (-1.0 if invert_look else 1.0), PITCH_MIN, PITCH_MAX)
	# a finger drag behaves like the right stick: the view eases back on release
	_look_idle = 0.0
	_look_auto = true


# ---------------------------------------------------------------------------
# Main loop
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if not active_on_foot or get_tree().paused:
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look_yaw -= motion.relative.x * MOUSE_SENSITIVITY * look_sensitivity
		look_pitch = clampf(look_pitch - motion.relative.y * MOUSE_SENSITIVITY * look_sensitivity * (-1.0 if invert_look else 1.0), PITCH_MIN, PITCH_MAX)
		# mouse look stays where you put it; only stick and touch let go
		_look_auto = false


func _process(delta: float) -> void:
	if input_locked:
		return
	if not active_on_foot:
		return
	_update_camera(delta)
	if mesh_rig != null:
		if dying:
			mesh_rig.animate_death(delta, dying_time)
			return
		var w: WeaponDef = active_weapon()
		mesh_rig.show_weapon(w.id if w != null else "")
		if exit_anim > 0.0:
			exit_anim = maxf(0.0, exit_anim - delta)
			mesh_rig.animate_exit(exit_anim / EXIT_ANIM_TIME)
			return
		var speed_h: float = Vector2(velocity.x, velocity.z).length()
		var reload_progress: float = 0.0
		if reloading and w != null:
			reload_progress = clampf(1.0 - reload_left / maxf(w.reload_time, 0.01), 0.0, 1.0)
		mesh_rig.animate(
			delta, speed_h, grounded, aiming or _shot_pose_timer > 0.0,
			sprinting, in_cover, _punch_timer, reloading, reload_progress
		)


func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_update_wheel_button()
	if in_vehicle:
		_update_vehicle_weapons()
		return
	if not active_on_foot:
		return
	if dying:
		_update_look_stick(delta)
		velocity.x = move_toward(velocity.x, 0.0, 16.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 16.0 * delta)
		if not grounded:
			velocity.y -= GRAVITY * delta
		move_and_slide()
		var dpos: Vector3 = global_position
		var dgy: float = WorldData.driving_surface_height(Vector2(dpos.x, dpos.z))
		if dpos.y <= dgy:
			dpos.y = dgy
			velocity.y = 0.0
			grounded = true
		global_position = dpos
		if mesh_rig != null:
			mesh_rig.rotation.y = facing_yaw
		return
	_update_look_stick(delta)
	_update_phone_input()
	_update_pickup_bob()
	if not wheel_open:
		_update_stance_input(delta)
	_update_movement(delta)
	_update_foot_weapons()


func _update_timers(delta: float) -> void:
	if dying:
		dying_time += delta
	_hurt_timer = maxf(0.0, _hurt_timer - delta)
	energy_boost = maxf(0.0, energy_boost - delta)
	if health > 0.0 and not dying and health < MAX_HEALTH:
		if _regen_delay > 0.0:
			_regen_delay = maxf(0.0, _regen_delay - delta)
		else:
			health = minf(MAX_HEALTH, health + REGEN_RATE * delta)
	_fire_cooldown = maxf(0.0, _fire_cooldown - delta)
	_step_timer = maxf(0.0, _step_timer - delta)
	action_lock = maxf(0.0, action_lock - delta)
	_punch_cooldown = maxf(0.0, _punch_cooldown - delta)
	_punch_timer = maxf(0.0, _punch_timer - delta)
	_shot_pose_timer = maxf(0.0, _shot_pose_timer - delta)
	_out_of_ammo_cooldown = maxf(0.0, _out_of_ammo_cooldown - delta)
	if reloading:
		reload_left -= delta
		if reload_left <= 0.0:
			_finish_reload()
	var recoil_blend: float = 1.0 - exp(-RECOIL_RECOVERY * delta)
	_recoil_pitch = lerpf(_recoil_pitch, 0.0, recoil_blend)
	_recoil_yaw = lerpf(_recoil_yaw, 0.0, recoil_blend)
	_spread_bloom = lerpf(_spread_bloom, 0.0, 1.0 - exp(-BLOOM_RECOVERY * delta))
	if _spread_bloom < 0.0002:
		_spread_bloom = 0.0
	_update_fx(delta)


func _update_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var entry: Dictionary = _fx[i]
		var ttl: float = float(entry["ttl"]) - delta
		var node: Node3D = entry["node"] as Node3D
		if ttl <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_fx.remove_at(i)
			continue
		entry["ttl"] = ttl
		var base_scale: Vector3 = entry["scale"] as Vector3
		if base_scale != Vector3.ZERO:
			var grow: float = 1.0 + (1.0 - ttl / float(entry["life"])) * 1.7
			node.scale = base_scale * grow
		var vel: Vector3 = entry["vel"] as Vector3
		var gravity: float = float(entry["gravity"])
		if vel != Vector3.ZERO or gravity != 0.0:
			vel.y -= gravity * delta
			var next_pos: Vector3 = node.global_position + vel * delta
			if bool(entry["floor"]):
				var floor_y: float = WorldData.driving_surface_height(Vector2(next_pos.x, next_pos.z)) + 0.02
				if next_pos.y <= floor_y:
					next_pos.y = floor_y
					vel = Vector3.ZERO
					gravity = 0.0
					entry["spin"] = Vector3.ZERO
					entry["gravity"] = 0.0
			node.global_position = next_pos
			entry["vel"] = vel
		var spin: Vector3 = entry["spin"] as Vector3
		if spin != Vector3.ZERO:
			node.rotation += spin * delta
		_fx[i] = entry


func _update_look_stick(delta: float) -> void:
	if wheel_open:
		return
	var lx: float = Input.get_action_strength("look_right") - Input.get_action_strength("look_left")
	var ly: float = Input.get_action_strength("look_up") - Input.get_action_strength("look_down")
	if absf(lx) > 0.01 or absf(ly) > 0.01:
		_look_idle = 0.0
		_look_auto = true
		if absf(lx) > 0.01:
			look_yaw -= lx * STICK_LOOK_SPEED * delta * look_sensitivity
		if absf(ly) > 0.01:
			look_pitch = clampf(look_pitch + ly * STICK_LOOK_SPEED * 0.7 * delta * look_sensitivity * (-1.0 if invert_look else 1.0), PITCH_MIN, PITCH_MAX)
		return
	if not _look_auto or aiming:
		return
	# Right stick let go: after a short pause the view eases back to the centre
	# of the screen, which is the direction Liam is facing.
	_look_idle += delta
	if _look_idle < LOOK_RECENTRE_DELAY:
		return
	var k: float = 1.0 - exp(-LOOK_RECENTRE_SPEED * delta)
	look_yaw = lerp_angle(look_yaw, facing_yaw, k)
	look_pitch = lerpf(look_pitch, LOOK_REST_PITCH, k * 0.8)
	if absf(wrapf(facing_yaw - look_yaw, -PI, PI)) < 0.002 and absf(look_pitch - LOOK_REST_PITCH) < 0.002:
		look_yaw = facing_yaw
		look_pitch = LOOK_REST_PITCH
		_look_auto = false
		_look_idle = 0.0


## Toggle the foot flashlight (F): a camera-mounted spotlight
## for dark streets and interiors.
func toggle_flashlight() -> bool:
	flashlight_on = not flashlight_on
	if _flashlight != null:
		_flashlight.light_energy = 2.6 if flashlight_on else 0.0
	return flashlight_on


func _update_phone_input() -> void:
	if not wheel_open and Input.is_action_just_pressed("phone"):
		phone_toggle_requested.emit()
	if not wheel_open and Input.is_action_just_pressed("flashlight"):
		toggle_flashlight()


func _update_stance_input(delta: float) -> void:
	if Input.is_action_just_pressed("sprint") and not aiming and not reloading:
		toggle_sprint()
	if Input.is_action_just_pressed("cover"):
		toggle_cover()
	_update_stick_chord(delta)
	var want_jump: bool = Input.is_action_just_pressed("jump") or _touch_jump_queued
	_touch_jump_queued = false
	if want_jump and grounded:
		if in_cover:
			in_cover = false
			_set_stance_shapes()
		grounded = false
		velocity.y = JUMP_SPEED


## L3 sprint, R3 cover, and pressing both within a short grace window is FOCUS
## (slow motion) instead of triggering sprint or cover.
func _update_stick_chord(delta: float) -> void:
	var l3_held: bool = Input.is_action_pressed("stick_left_click")
	var r3_held: bool = Input.is_action_pressed("stick_right_click")
	if Input.is_action_just_pressed("stick_left_click"):
		_l3_timer = 0.14
	if Input.is_action_just_pressed("stick_right_click"):
		_r3_timer = 0.14
	if not _chord_down and ((_l3_timer > 0.0 and r3_held) or (_r3_timer > 0.0 and l3_held)):
		_l3_timer = -1.0
		_r3_timer = -1.0
		_chord_down = true
	if not l3_held and not r3_held:
		_chord_down = false
	if _l3_timer > 0.0:
		_l3_timer -= delta
		if _l3_timer <= 0.0:
			_l3_timer = -1.0
			if not _chord_down and not (l3_held and r3_held):
				if not aiming and not reloading:
					toggle_sprint()
	if _r3_timer > 0.0:
		_r3_timer -= delta
		if _r3_timer <= 0.0:
			_r3_timer = -1.0
			if not _chord_down and not (l3_held and r3_held):
				toggle_cover()


## Desired feet height while swimming: submerged to the chin in open
## water, rising onto the ground as the shore does.
func _swim_feet_target(in_water: bool, ground_y: float) -> float:
	var bob: float = sin(float(Time.get_ticks_msec()) * 0.0022) * 0.05
	var ty: float = WATER_FEET_Y + bob
	if not in_water:
		ty = maxf(ty, ground_y)
	return ty


## Swim state transitions, run before movement integration each frame.
func _swim_update(_delta: float, pos_y: float, ground_y: float, in_water: bool) -> void:
	if swimming:
		if not in_water and pos_y >= ground_y - 0.55:
			swimming = false
		elif in_water and ground_y >= 0.24 and pos_y >= ground_y - 0.8:
			swimming = false
	else:
		if in_water and ground_y <= 0.10 and pos_y <= 0.35:
			swimming = true
			Sfx.play(self, "splash", -8.0, randf_range(0.9, 1.05))


func _update_movement(delta: float) -> void:
	var mx: float = Input.get_action_strength("move_right") - Input.get_action_strength("move_left")
	var my: float = Input.get_action_strength("move_forward") - Input.get_action_strength("move_back")
	mx += (1.0 if touch_right else 0.0) - (1.0 if touch_left else 0.0)
	my += (1.0 if touch_fwd else 0.0) - (1.0 if touch_back else 0.0)
	var move_in: Vector2 = Vector2(clampf(mx, -1.0, 1.0), clampf(my, -1.0, 1.0))
	if move_in.length() > 1.0:
		move_in = move_in.normalized()
	if wheel_open:
		move_in = Vector2.ZERO
	if input_locked:
		move_in = Vector2.ZERO

	var pre_flat: Vector2 = Vector2(global_position.x, global_position.z)
	_swim_update(delta, global_position.y, WorldData.driving_surface_height(pre_flat), WorldData.is_water(pre_flat))
	var forward: Vector3 = Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var right: Vector3 = Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var wish_dir: Vector3 = right * move_in.x + forward * move_in.y

	var speed: float = WALK_SPEED
	if in_cover:
		speed = COVER_SPEED
	elif aiming or reloading:
		speed = AIM_SPEED
	elif sprinting and move_in.y > 0.1:
		speed = SPRINT_SPEED
	if energy_boost > 0.0 and grounded:
		speed *= 1.15
	if focus_active:
		speed *= FOCUS_FACTOR
	if move_in.length() < 0.05:
		speed = 0.0
	if swimming:
		speed = SWIM_SPRINT_SPEED if sprinting else SWIM_SPEED
		if move_in.length() < 0.05:
			speed = 0.0
	var target_h: Vector3 = wish_dir.normalized() * speed if speed > 0.0 else Vector3.ZERO
	var accel: float = GROUND_ACCEL if grounded else AIR_ACCEL
	velocity.x = move_toward(velocity.x, target_h.x, accel * delta)
	velocity.z = move_toward(velocity.z, target_h.z, accel * delta)
	if grounded:
		velocity.y = 0.0
	elif swimming:
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	var face_target_yaw: float = facing_yaw
	if aiming or _shot_pose_timer > 0.0 or _punch_timer > 0.0:
		face_target_yaw = look_yaw
	elif wish_dir.length() > 0.05:
		face_target_yaw = atan2(-wish_dir.x, -wish_dir.z)
	facing_yaw = lerp_angle(facing_yaw, face_target_yaw, clampf(TURN_RATE * delta, 0.0, 1.0))

	move_and_slide()

	var pos: Vector3 = global_position
	var ground_y: float = WorldData.driving_surface_height(Vector2(pos.x, pos.z))
	if grounded:
		if ground_y >= pos.y - 0.65:
			pos.y = ground_y
			velocity.y = 0.0
		else:
			grounded = false
	elif pos.y <= ground_y and velocity.y <= 0.0:
		pos.y = ground_y
		velocity.y = 0.0
		grounded = true
	global_position = pos

	# soft footsteps while walking or sprinting
	var planar_speed: float = Vector2(velocity.x, velocity.z).length()
	if grounded and planar_speed > 0.6 and _step_timer <= 0.0:
		_step_timer = 0.25 if sprinting and planar_speed > 4.0 else 0.36
		Sfx.play(self, "step", -15.0, randf_range(0.9, 1.1))

	# swimming: float at the surface, feet rising onto the shore
	if swimming:
		var swim_flat: Vector2 = Vector2(pos.x, pos.z)
		var swim_target: float = _swim_feet_target(WorldData.is_water(swim_flat), WorldData.driving_surface_height(swim_flat))
		pos.y = move_toward(pos.y, swim_target, 4.0 * delta)
		velocity.y = 0.0
		grounded = false
		global_position = pos

	# Wedged against geometry: pushing at full tilt but going nowhere
	# for three seconds means climb back to the nearest road.
	if move_in.length() > 0.5 and not aiming and not in_cover and (grounded or swimming) and planar_speed < 0.4:
		_stuck_time += delta
	else:
		_stuck_time = 0.0
	if _stuck_time > 3.0:
		_stuck_time = 0.0
		water_reset_requested.emit()

	# overboard failsafe: never let a fall take Liam under the world
	if pos.y < -8.0:
		water_reset_requested.emit()
	elif not swimming and pos.y < ground_y - 3.0 and pos.y < -2.0:
		# Under the surface (fell through a gap, void in an interior):
		# climb back to dry land instead of wandering the underside.
		water_reset_requested.emit()

	if mesh_rig != null:
		mesh_rig.rotation.y = facing_yaw
		mesh_rig.rotation.x = lerpf(mesh_rig.rotation.x, -0.38 if swimming else 0.0, clampf(8.0 * delta, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Weapons and wheel
# ---------------------------------------------------------------------------

func active_weapon() -> WeaponDef:
	if equipped_id == "unarmed":
		return null
	return _find_weapon(equipped_id)


func _find_weapon(id: String) -> WeaponDef:
	for w: WeaponDef in weapons:
		if w.id == id:
			return w
	return null


func has_weapon(id: String) -> bool:
	if id == "unarmed":
		return true
	return _find_weapon(id) != null


func reserve_for(id: String) -> int:
	var w: WeaponDef = _find_weapon(id)
	return w.reserve if w != null else 0


func give_weapon(id: String) -> bool:
	if has_weapon(id):
		equip_slot(slot_for_id(id))
		return false
	var nw: WeaponDef = WeaponDef.by_id(id)
	if nw == null:
		return false
	weapons.append(nw)
	equip_slot(slot_for_id(id))
	return true


## Pick up the baseball bat: flags ownership and equips the melee slot.
## Returns true when the bat is newly taken.
func give_bat() -> bool:
	var had: bool = has_bat
	has_bat = true
	equip_slot(slot_for_id("melee"))
	return not had


func add_ammo(id: String, rounds: int) -> void:
	var w: WeaponDef = _find_weapon(id)
	if w != null:
		w.reserve += rounds


func wheel_slot_id(slot: int) -> String:
	return String(WHEEL_SLOTS[clampi(slot, 0, WHEEL_SLOTS.size() - 1)])


func slot_for_id(id: String) -> int:
	var i: int = WHEEL_SLOTS.find(id)
	return i if i >= 0 else 0


func slot_for_equipped() -> int:
	return slot_for_id(equipped_id)


func slot_available(slot: int) -> bool:
	var id: String = wheel_slot_id(slot)
	return id == "unarmed" or _find_weapon(id) != null or (id == "melee" and has_bat)


func slot_display_name(slot: int) -> String:
	match wheel_slot_id(slot):
		"unarmed":
			return "UNARMED"
		"melee":
			return "MELEE"
		"pistol":
			return "PISTOL"
		"smg":
			return "SMG"
		"shotgun":
			return "SHOTGUN"
		"rifle":
			return "RIFLE"
		"heavy":
			return "HEAVY"
		"thrown":
			return "THROWN"
	return "EMPTY"


func slot_ammo_text(slot: int) -> String:
	var id: String = wheel_slot_id(slot)
	if id == "unarmed":
		return "FISTS"
	if id == "melee":
		return "BASEBALL BAT" if has_bat else "NO WEAPON"
	var w: WeaponDef = _find_weapon(id)
	if w == null:
		return "NO WEAPON"
	return "%d / %d" % [w.mag, w.reserve]


func _update_wheel_button() -> void:
	var action: StringName = &"wheel_drive" if in_vehicle else &"wheel_foot"
	var held: bool = Input.is_action_pressed(action) or touch_wheel
	if dying:
		if wheel_open:
			close_wheel(false)
		_wheel_held_prev = held
		return
	if held and not _wheel_held_prev:
		open_wheel()
	elif not held and _wheel_held_prev:
		close_wheel(true)
	_wheel_held_prev = held
	if wheel_open:
		_update_wheel_selection()


func open_wheel() -> void:
	if dying:
		return
	wheel_open = true
	wheel_index = slot_for_equipped()
	aiming = false
	_wheel_stick_latched = false


func close_wheel(select: bool) -> void:
	if select and wheel_open:
		_wheel_apply(wheel_index)
	wheel_open = false


func _wheel_apply(slot: int) -> void:
	if not slot_available(slot):
		var current: WeaponDef = active_weapon()
		if current != null:
			notice.emit("No weapon in that slot - %s equipped" % current.display_name)
		else:
			notice.emit("No weapon in that slot")
		return
	var before: String = equipped_id
	if equip_slot(slot) and equipped_id != before:
		if equipped_id == "unarmed":
			notice.emit("Unarmed")
		else:
			var w: WeaponDef = active_weapon()
			if w != null:
				notice.emit("Equipped " + w.display_name)


func equip_slot(slot: int) -> bool:
	var id: String = wheel_slot_id(slot)
	if id == "melee":
		if not has_bat:
			return false
		if equipped_id != "melee":
			reloading = false
			reload_left = 0.0
		equipped_id = "melee"
		weapon_index = -1
		wheel_index = slot
		if mesh_rig != null:
			mesh_rig.show_weapon("melee")
		return true
	if id == "unarmed":
		if equipped_id != "unarmed":
			reloading = false
			reload_left = 0.0
		equipped_id = "unarmed"
		weapon_index = -1
		wheel_index = slot
		if mesh_rig != null:
			mesh_rig.show_weapon("")
		return true
	for i in range(weapons.size()):
		if weapons[i].id == id:
			if equipped_id != id:
				reloading = false
				reload_left = 0.0
			equipped_id = id
			weapon_index = i
			wheel_index = slot
			if mesh_rig != null:
				mesh_rig.show_weapon(id)
			return true
	return false


func select_weapon(index: int) -> void:
	if weapons.is_empty():
		return
	var next: int = clampi(index, 0, weapons.size() - 1)
	equip_slot(slot_for_id(weapons[next].id))
	wheel_open = false


func _cycle_weapon(step: int) -> void:
	var ids: Array[String] = ["unarmed"]
	for w: WeaponDef in weapons:
		ids.append(w.id)
	var cur: int = ids.find(equipped_id)
	if cur < 0:
		cur = 0
	var next: int = (cur + step + ids.size()) % ids.size()
	equip_slot(slot_for_id(ids[next]))
	if ids[next] == "unarmed":
		notice.emit("Unarmed")
	else:
		var w2: WeaponDef = active_weapon()
		if w2 != null:
			notice.emit("Equipped " + w2.display_name)


func _update_wheel_selection() -> void:
	var count: int = WHEEL_SLOTS.size()
	if Input.is_action_just_pressed("weapon_next"):
		wheel_index = (wheel_index + 1) % count
	elif Input.is_action_just_pressed("weapon_prev"):
		wheel_index = (wheel_index - 1 + count) % count
	else:
		var rx: float = Input.get_action_strength("look_right") - Input.get_action_strength("look_left")
		var ry: float = Input.get_action_strength("look_down") - Input.get_action_strength("look_up")
		var mag: float = Vector2(rx, ry).length()
		if mag > 0.6:
			var angle: float = atan2(rx, -ry)
			if angle < 0.0:
				angle += TAU
			wheel_index = int(round(angle / (TAU / float(count)))) % count
			_wheel_stick_latched = true
		elif mag < 0.3:
			_wheel_stick_latched = false


func _update_foot_weapons() -> void:
	if swimming:
		# Both hands are busy swimming: no shots, punches or reloads.
		aiming = false
		_fire_held = Input.is_action_pressed("shoot_foot") or touch_fire
		return
	if wheel_open:
		aiming = false
		return
	if phone_open:
		# The phone is in his hand: B puts it away instead of reloading.
		aiming = false
		_fire_held = Input.is_action_pressed("shoot_foot") or touch_fire
		return
	if action_lock > 0.0:
		# Just put the phone away with B: ignore the same press as a reload.
		aiming = false
		_fire_held = Input.is_action_pressed("shoot_foot") or touch_fire
		return

	# quick switch with D-pad left / right (cycles unarmed and carried guns)
	if Input.is_action_just_pressed("weapon_next"):
		_cycle_weapon(1)
	elif Input.is_action_just_pressed("weapon_prev"):
		_cycle_weapon(-1)
	var w: WeaponDef = active_weapon()

	# reload
	if Input.is_action_just_pressed("reload_foot") or _touch_reload_queued:
		_touch_reload_queued = false
		if w != null:
			_start_reload()
		elif _out_of_ammo_cooldown <= 0.0:
			_out_of_ammo_cooldown = 0.6
			notice.emit("No weapon equipped")

	# melee combat
	var combat_now: bool = Input.is_action_pressed("combat") or _touch_combat_queued
	_touch_combat_queued = false
	if combat_now and not _punch_was_held and _punch_cooldown <= 0.0 and not reloading:
		_do_melee()
		_punch_was_held = true
	elif not combat_now:
		_punch_was_held = false

	# aim
	aiming = (Input.is_action_pressed("aim") or touch_aim) and not reloading and not in_cover
	if aiming and _shot_pose_timer <= 0.0:
		facing_yaw = lerp_angle(facing_yaw, look_yaw, 0.35)

	# fire
	var held: bool = Input.is_action_pressed("shoot_foot") or touch_fire
	var pressed: bool = held and not _fire_held
	_fire_held = held
	if w == null:
		# unarmed: RT throws a punch
		if pressed and _punch_cooldown <= 0.0:
			_do_melee()
		return
	if reloading:
		return
	var want_fire: bool = false
	if w.automatic:
		want_fire = held and _fire_cooldown <= 0.0
	else:
		want_fire = pressed and _fire_cooldown <= 0.0
	if want_fire:
		if w.mag > 0:
			_fire_weapon(w, false)
		elif _out_of_ammo_cooldown <= 0.0:
			_out_of_ammo_cooldown = 0.8
			notice.emit("Out of ammo - reload")


func _update_vehicle_weapons() -> void:
	if car == null or not car.driver_inside:
		return
	if wheel_open:
		_fire_held = Input.is_action_pressed("shoot_drive") or touch_fire
		return
	var w: WeaponDef = active_weapon()
	if w == null:
		_fire_held = Input.is_action_pressed("shoot_drive") or touch_fire
		return
	if Input.is_action_just_pressed("reload_drive") or _touch_reload_queued:
		_touch_reload_queued = false
		_start_reload()
	var held: bool = Input.is_action_pressed("shoot_drive") or touch_fire
	var pressed: bool = held and not _fire_held
	_fire_held = held
	if reloading:
		return
	var want_fire: bool = false
	if w.automatic:
		want_fire = held and _fire_cooldown <= 0.0
	else:
		want_fire = pressed and _fire_cooldown <= 0.0
	if want_fire:
		if w.mag > 0:
			_fire_weapon(w, true)
		elif _out_of_ammo_cooldown <= 0.0:
			_out_of_ammo_cooldown = 0.8
			notice.emit("Out of ammo - reload")


func _start_reload() -> void:
	if reloading or wheel_open or dying:
		return
	var w: WeaponDef = active_weapon()
	if w == null:
		return
	if w.mag >= w.mag_size:
		return
	if w.reserve <= 0:
		if _out_of_ammo_cooldown <= 0.0:
			_out_of_ammo_cooldown = 0.8
			notice.emit("No spare ammo")
		return
	reloading = true
	reload_left = w.reload_time
	Sfx.play(self, "reload", -11.0, 1.0)


func _finish_reload() -> void:
	reloading = false
	reload_left = 0.0
	var w: WeaponDef = active_weapon()
	if w == null:
		return
	var need: int = mini(w.mag_size - w.mag, w.reserve)
	w.mag += need
	w.reserve -= need
	Sfx.play(self, "reload", -13.0, 1.18)


func _do_melee() -> void:
	var bat: bool = equipped_id == "melee" and has_bat
	var reach: float = BAT_RANGE if bat else MELEE_RANGE
	_punch_cooldown = BAT_COOLDOWN if bat else 0.5
	_punch_timer = 0.45 if bat else 0.32
	_shot_pose_timer = 0.35
	facing_yaw = look_yaw
	var origin: Vector3 = global_position + Vector3(0.0, 1.25, 0.0)
	var dir: Vector3 = Vector3(-sin(look_yaw), 0.0, -cos(look_yaw))
	var exclude: Array[RID] = [get_rid()]
	if people != null:
		var ped_hit: Dictionary = people.raycast_hit(origin, dir, reach)
		if not ped_hit.is_empty():
			people.apply_melee(int(ped_hit["index"]), origin, BAT_DAMAGE if bat else 32.0)
			_spawn_impact(ped_hit["point"] as Vector3, -dir)
			Sfx.play(self, "thump" if bat else "punch", -7.0, randf_range(0.92, 1.08))
			return
	var hit: Dictionary = _raycast(origin, origin + dir * reach, exclude)
	if not hit.is_empty():
		_spawn_impact(hit["position"] as Vector3, hit["normal"] as Vector3)
		Sfx.play(self, "thump" if bat else "punch", -9.0, randf_range(0.92, 1.08))


func _fire_weapon(w: WeaponDef, drive_by: bool) -> void:
	w.mag -= 1
	_fire_cooldown = w.fire_interval
	_shot_pose_timer = 0.45
	var muzzle: Vector3 = Vector3.ZERO
	var aim_point: Vector3 = Vector3.ZERO
	var spread: float = w.spread_hip + _spread_bloom
	var eject_right: Vector3 = Vector3(cos(look_yaw), 0.0, -sin(look_yaw))
	var exclude: Array[RID] = [get_rid()]
	if drive_by and car != null:
		var ct: Transform3D = car.global_transform
		muzzle = ct * Vector3(1.16, 1.0, -0.35)
		eject_right = ct.basis.x.normalized()
		var fwd: Vector3 = -ct.basis.z
		aim_point = muzzle + (fwd + ct.basis.y * 0.03).normalized() * 95.0
		spread = 0.055 + _spread_bloom * 0.5
		exclude.append(car.get_rid())
	else:
		var cam_origin: Vector3 = camera.global_position
		var cam_dir: Vector3 = -camera.global_transform.basis.z
		muzzle = mesh_rig.muzzle_global_position()
		aim_point = cam_origin + cam_dir * 95.0
		var cam_hit: Dictionary = _raycast(cam_origin, cam_origin + cam_dir * 140.0, exclude)
		if not cam_hit.is_empty():
			aim_point = cam_hit["position"] as Vector3
		spread = (w.spread_aim if aiming else w.spread_hip) + _spread_bloom
	var base_dir: Vector3 = (aim_point - muzzle).normalized()
	if base_dir.length_squared() < 0.01:
		base_dir = -camera.global_transform.basis.z
	var snapped_this_shot: bool = false
	if not drive_by and people != null:
		var snap: Dictionary = people.snap_target(muzzle, base_dir, 95.0, 1.3 if aiming else 0.85)
		if not snap.is_empty():
			var to_center: Vector3 = ((snap["center"] as Vector3) - muzzle).normalized()
			if to_center.length_squared() > 0.01:
				base_dir = to_center
				snapped_this_shot = true
	if w.id == "shotgun":
		spread = minf(spread, 0.075 + _spread_bloom) if aiming else 0.10 + _spread_bloom
	spread = minf(spread, 0.16)
	if snapped_this_shot:
		spread *= 0.45
	var any_ped_hit: bool = false
	var pellets: int = maxi(1, w.pellets)
	for pellet in range(pellets):
		var dir: Vector3 = _apply_spread(base_dir, spread)
		var end_point: Vector3 = muzzle + dir * 140.0
		var hit: Dictionary = _raycast(muzzle, end_point, exclude)
		var phys_dist: float = muzzle.distance_to(end_point)
		if not hit.is_empty():
			phys_dist = muzzle.distance_to(hit["position"] as Vector3)
		var ped_hit: Dictionary = {}
		if people != null:
			ped_hit = people.raycast_hit(muzzle, dir, phys_dist)
		if not ped_hit.is_empty():
			end_point = ped_hit["point"] as Vector3
			people.apply_shot(int(ped_hit["index"]), muzzle, w.damage)
			any_ped_hit = true
			if pellet == 0 or pellets <= 2:
				_spawn_impact(end_point, -dir)
		elif not hit.is_empty():
			end_point = hit["position"] as Vector3
			if pellet == 0 or pellets <= 2:
				_spawn_impact(end_point, hit["normal"] as Vector3)
		# Robbery cashiers and the police radio listen to this.
		shot_fired.emit(muzzle, dir, muzzle.distance_to(end_point), w.damage)
		if pellet == 0:
			_spawn_tracer(muzzle, end_point)
	_spawn_flash(muzzle, base_dir, w.id)
	_spawn_muzzle_smoke(muzzle, base_dir, w.id)
	_spawn_casing(muzzle, base_dir, eject_right, w.id)
	var sfx_kind: String = "pistol"
	if w.id == "smg":
		sfx_kind = "smg"
	elif w.id == "shotgun":
		sfx_kind = "shotgun"
	elif w.id == "rifle":
		sfx_kind = "rifle"
	_play_gunshot(sfx_kind, randf_range(0.94, 1.06), -7.0 if w.id == "shotgun" else -9.0)
	if people != null:
		people.alert_gunfire(muzzle, 40.0 if w.id == "shotgun" else 27.0, not any_ped_hit)
	var kick_scale: float = 1.0
	var kick_pitch: float = 0.024
	var kick_yaw: float = 0.007
	var bloom_add: float = 0.007
	match w.id:
		"smg":
			kick_scale = 0.65
			kick_pitch = 0.011
			kick_yaw = 0.005
			bloom_add = 0.0045
		"shotgun":
			kick_scale = 1.65
			kick_pitch = 0.052
			kick_yaw = 0.013
			bloom_add = 0.012
		"rifle":
			kick_scale = 1.0
			kick_pitch = 0.017
			kick_yaw = 0.006
			bloom_add = 0.0045
	if drive_by:
		kick_pitch *= 0.55
		kick_yaw *= 0.70
		bloom_add *= 0.6
	elif aiming:
		kick_pitch *= 0.72
		kick_yaw *= 0.80
		bloom_add *= 0.8
	_recoil_pitch = clampf(_recoil_pitch + kick_pitch, -0.03, 0.16)
	_recoil_yaw = clampf(_recoil_yaw + randf_range(-kick_yaw, kick_yaw), -0.05, 0.05)
	_spread_bloom = minf(_spread_bloom + bloom_add, 0.055)
	if not drive_by and mesh_rig != null:
		mesh_rig.on_fire(w.id, kick_scale)


func _raycast(from: Vector3, to: Vector3, exclude: Array[RID]) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1, exclude)
	query.collide_with_bodies = true
	query.collide_with_areas = false
	return get_world_3d().direct_space_state.intersect_ray(query)


func _apply_spread(dir: Vector3, angle: float) -> Vector3:
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
	var right: Vector3 = dir.cross(up).normalized()
	var true_up: Vector3 = right.cross(dir).normalized()
	var radius: float = tan(angle) * sqrt(randf())
	var theta: float = randf() * TAU
	return (dir + right * cos(theta) * radius + true_up * sin(theta) * radius).normalized()


func _play_gunshot(kind: String, pitch: float, volume: float) -> void:
	if _gun_player == null:
		return
	_gun_player.stream = Sfx.stream(kind)
	_gun_player.pitch_scale = pitch
	_gun_player.volume_db = volume
	_gun_player.play()


func _add_fx(
	node: Node3D, ttl: float, grow: Vector3 = Vector3.ZERO,
	vel: Vector3 = Vector3.ZERO, gravity: float = 0.0,
	spin: Vector3 = Vector3.ZERO, floor_hit: bool = false
) -> void:
	if _fx.size() >= MAX_FX:
		node.queue_free()
		return
	var parent: Node = get_parent()
	if parent == null:
		parent = self
	parent.add_child(node)
	_fx.append({
		"node": node, "ttl": ttl, "life": ttl, "scale": grow,
		"vel": vel, "gravity": gravity, "spin": spin, "floor": floor_hit,
	})


func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var length: float = from.distance_to(to)
	if length < 0.6:
		return
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(0.022, 0.022, length)
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _tracer_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_add_fx(instance, 0.055)
	instance.global_position = (from + to) * 0.5
	var dir: Vector3 = (to - from).normalized()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	instance.look_at(instance.global_position + dir, up)


func _spawn_impact(pos: Vector3, normal: Vector3) -> void:
	if _fx.size() >= MAX_FX - 2:
		return
	_spawn_puff(pos + normal * 0.05, normal * 0.5 + Vector3.UP * 0.15, 0.20, 0.38)
	for _i in range(2):
		if _fx.size() >= MAX_FX:
			break
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = _spark_mesh
		instance.material_override = _spark_material
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		instance.scale = Vector3.ONE * randf_range(0.7, 1.2)
		var tangent: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.1, 1.0), randf_range(-1.0, 1.0)).normalized()
		var vel: Vector3 = (normal * 0.8 + tangent).normalized() * randf_range(1.8, 3.8)
		var spin: Vector3 = Vector3(randf_range(-10.0, 10.0), randf_range(-10.0, 10.0), randf_range(-10.0, 10.0))
		_add_fx(instance, randf_range(0.12, 0.22), Vector3.ZERO, vel, 7.5, spin, false)
		instance.global_position = pos + normal * 0.05
		var up: Vector3 = Vector3.UP if absf(vel.y) < 0.95 else Vector3.RIGHT
		instance.look_at(instance.global_position + vel.normalized(), up)


func _spawn_flash(pos: Vector3, dir: Vector3, weapon_id: String) -> void:
	var key: String = weapon_id if _flash_meshes.has(weapon_id) else "pistol"
	if _fx.size() >= MAX_FX - 1:
		return
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _flash_meshes[key] as ArrayMesh
	instance.material_override = _flash_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.scale = Vector3.ONE * randf_range(0.85, 1.15)
	_add_fx(instance, 0.055)
	instance.global_position = pos + dir * 0.03
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	instance.look_at(instance.global_position + dir, up)
	instance.rotate_object_local(Vector3(0.0, 0.0, 1.0), randf() * TAU)
	var light: OmniLight3D = OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.42)
	light.light_energy = 6.0 if weapon_id == "shotgun" else 4.2
	light.omni_range = 9.0 if weapon_id == "shotgun" else 7.0
	_add_fx(light, 0.06)
	light.global_position = pos + dir * 0.08


func _spawn_puff(pos: Vector3, vel: Vector3, life: float, size_mul: float) -> void:
	if _fx.size() >= MAX_FX or _smoke_mesh == null:
		return
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _smoke_mesh
	instance.material_override = _smoke_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.scale = Vector3.ONE * size_mul
	_add_fx(instance, life, Vector3.ONE * size_mul, vel, -0.6, Vector3.ZERO, false)
	instance.global_position = pos


func _spawn_muzzle_smoke(pos: Vector3, dir: Vector3, weapon_id: String) -> void:
	var size_mul: float = 1.0
	if weapon_id == "shotgun":
		size_mul = 1.8
	elif weapon_id == "smg":
		size_mul = 0.72
	var life: float = 0.24 if weapon_id == "smg" else 0.34
	var vel: Vector3 = dir * randf_range(1.4, 2.3) + Vector3.UP * 0.55
	_spawn_puff(pos + dir * 0.12, vel, life, size_mul)


func _spawn_casing(muzzle: Vector3, dir: Vector3, right: Vector3, weapon_id: String) -> void:
	if _fx.size() >= MAX_FX or _casing_mesh == null:
		return
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = _casing_mesh
	instance.material_override = _casing_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var scale_mul: float = 1.0
	if weapon_id == "shotgun":
		scale_mul = 1.35
	elif weapon_id == "smg":
		scale_mul = 0.85
	instance.scale = Vector3.ONE * scale_mul
	var vel: Vector3 = right * randf_range(2.0, 3.0) + Vector3.UP * randf_range(1.5, 2.2) - dir * 0.35
	var spin: Vector3 = Vector3(randf_range(-14.0, 14.0), randf_range(-10.0, 10.0), randf_range(-12.0, 12.0))
	_add_fx(instance, randf_range(0.55, 0.75), Vector3.ZERO, vel, 9.0, spin, true)
	instance.global_position = muzzle - dir * 0.28 + right * 0.20 + Vector3.UP * 0.06
	instance.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)


# ---------------------------------------------------------------------------
# Camera
# ---------------------------------------------------------------------------

func _update_camera(delta: float) -> void:
	if camera == null:
		return
	var cam_pitch: float = clampf(look_pitch + _recoil_pitch, PITCH_MIN - 0.12, PITCH_MAX + 0.12)
	var cam_yaw: float = look_yaw + _recoil_yaw
	var cp: float = cos(cam_pitch)
	var sp: float = sin(cam_pitch)
	var dir: Vector3 = Vector3(-sin(cam_yaw) * cp, sp, -cos(cam_yaw) * cp)
	var right: Vector3 = Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw))
	var dying_k: float = clampf(dying_time / 0.9, 0.0, 1.0) if dying else 0.0
	var pivot_y: float = CAM_COVER_HEIGHT if in_cover else CAM_HEIGHT
	pivot_y = lerpf(pivot_y, 0.45, dying_k)
	var pivot: Vector3 = global_position + Vector3(0.0, pivot_y, 0.0)
	var shoulder: float = CAM_AIM_SHOULDER if aiming else CAM_SHOULDER
	shoulder = lerpf(shoulder, 0.15, dying_k)
	var dist: float = CAM_AIM_DISTANCE if aiming else CAM_DISTANCE
	if in_cover:
		dist *= 0.85
	dist = lerpf(dist, 3.0, dying_k)
	var anchor: Vector3 = pivot + right * shoulder
	var desired: Vector3 = anchor - dir * dist
	var ground_cam: float = WorldData.driving_surface_height(Vector2(desired.x, desired.z)) + 0.30
	if desired.y < ground_cam:
		desired.y = ground_cam

	var exclude: Array[RID] = [get_rid()]
	var from: Vector3 = pivot + right * (shoulder * 0.45)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, desired, 1, exclude)
	query.collide_with_bodies = true
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		var hn: Vector3 = hit["normal"] as Vector3
		var safe: Vector3 = hp + hn * 0.26
		if anchor.distance_to(safe) < anchor.distance_to(desired):
			desired = safe

	var look_target: Vector3 = pivot + dir * lerpf(20.0, 7.0, dying_k) + right * shoulder
	if not _cam_ready:
		_cam_pos = desired
		_cam_look = look_target
		_cam_ready = true
	var k: float = 1.0 - exp(-20.0 * delta)
	_cam_pos = _cam_pos.lerp(desired, k)
	_cam_look = _cam_look.lerp(look_target, k)
	camera.global_position = _cam_pos
	if _cam_pos.distance_squared_to(_cam_look) > 0.01:
		camera.look_at(_cam_look, Vector3.UP)
	var target_fov: float = 56.0 if aiming else (74.0 if sprinting else 70.0)
	if focus_active:
		target_fov -= 6.0
	target_fov = clampf(target_fov + fov_offset, 50.0, 100.0)
	if dying:
		target_fov = lerpf(target_fov, 60.0, dying_k)
	camera.fov = lerpf(camera.fov, target_fov, 1.0 - exp(-10.0 * delta))


# ---------------------------------------------------------------------------
# Pickups and interaction
# ---------------------------------------------------------------------------

func setup_pickups(spawn: Transform3D) -> void:
	for entry: Dictionary in _pickups:
		var old: Node3D = entry["node"] as Node3D
		if is_instance_valid(old):
			old.queue_free()
	_pickups.clear()
	var origin: Vector3 = spawn.origin
	var right: Vector3 = spawn.basis.x.normalized()
	var fwd: Vector3 = -spawn.basis.z.normalized()
	var specs: Array[Dictionary] = [
		{"kind": "pistol_ammo", "name": "pistol ammo", "offset": fwd * 6.0 + right * 2.2, "color": Color(0.95, 0.72, 0.25)},
		{"kind": "smg_ammo", "name": "SMG ammo", "offset": fwd * 9.5 - right * 2.0, "color": Color(0.35, 0.68, 0.95)},
		{"kind": "bat", "name": "baseball bat", "offset": fwd * 7.8 - right * 2.4, "color": Color(0.78, 0.60, 0.38)},
		{"kind": "cash", "name": "cash", "offset": fwd * 13.0 + right * 1.0, "color": Color(0.36, 0.82, 0.45)},
	]
	var parent: Node = get_parent()
	if parent == null:
		parent = self
	for i in range(specs.size()):
		var spec: Dictionary = specs[i]
		var p: Vector3 = origin + (spec["offset"] as Vector3)
		if WorldData.is_water(Vector2(p.x, p.z)):
			p = origin + fwd * (6.0 + float(i) * 3.5)
		var y: float = WorldData.driving_surface_height(Vector2(p.x, p.z))
		var node: Node3D = Node3D.new()
		node.name = "Pickup_" + String(spec["kind"])
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = Vector3(0.34, 0.26, 0.34)
		var instance: MeshInstance3D = MeshInstance3D.new()
		instance.mesh = box_mesh
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = spec["color"] as Color
		mat.roughness = 0.4
		mat.metallic = 0.25
		mat.emission_enabled = true
		mat.emission = spec["color"] as Color
		mat.emission_energy_multiplier = 0.35
		instance.material_override = mat
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		node.add_child(instance)
		var label: Label3D = Label3D.new()
		label.text = String(spec["name"])
		label.font_size = 34
		label.pixel_size = 0.004
		label.outline_size = 10
		label.modulate = Color(1.0, 0.94, 0.78)
		label.outline_modulate = Color(0.0, 0.0, 0.0, 0.85)
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = Vector3(0.0, 0.62, 0.0)
		node.add_child(label)
		node.position = Vector3(p.x, y + 0.36, p.z)
		parent.add_child(node)
		_pickups.append({
			"node": node, "kind": String(spec["kind"]), "name": String(spec["name"]),
			"base_y": y + 0.36, "phase": float(i) * 1.7,
		})


func _update_pickup_bob() -> void:
	var t: float = Time.get_ticks_msec() * 0.001
	for i in range(_pickups.size()):
		var entry: Dictionary = _pickups[i]
		var node: Node3D = entry["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var phase: float = float(entry["phase"])
		node.position.y = float(entry["base_y"]) + sin(t * 2.2 + phase) * 0.08
		node.rotation.y = t * 0.8 + phase


func _nearest_pickup_index() -> int:
	var best: int = -1
	var best_dist: float = INTERACT_RANGE
	for i in range(_pickups.size()):
		var node: Node3D = _pickups[i]["node"] as Node3D
		if not is_instance_valid(node):
			continue
		var d: float = Vector2(node.global_position.x - global_position.x, node.global_position.z - global_position.z).length()
		if d < best_dist:
			best_dist = d
			best = i
	return best


func _collect_pickup(index: int) -> void:
	var entry: Dictionary = _pickups[index]
	var kind: String = String(entry["kind"])
	var label: String = String(entry["name"])
	match kind:
		"pistol_ammo":
			add_ammo("pistol", 24)
			notice.emit("Took pistol ammo (+24)")
		"smg_ammo":
			add_ammo("smg", 60)
			notice.emit("Took SMG ammo (+60)")
		"bat":
			var fresh_bat: bool = give_bat()
			notice.emit("Took the baseball bat" if fresh_bat else "Baseball bat already in hand")
		"cash":
			change_cash(250, "pickup")
			notice.emit("Took cash (+$250)")
		_:
			notice.emit("Took " + label)
	var node: Node3D = entry["node"] as Node3D
	if is_instance_valid(node):
		node.queue_free()
	_pickups.remove_at(index)


## The only place Liam's cash changes. `delta` may be negative; the balance
## never drops below zero. Emits `cash_changed` with the real change so the
## HUD shows one note for every gain or spend.
func change_cash(delta: int, reason: String = "") -> void:
	if delta == 0:
		return
	var before: int = cash
	cash = maxi(0, cash + delta)
	var real_delta: int = cash - before
	if real_delta != 0:
		cash_changed.emit(real_delta, reason)


func distance_to_car() -> float:
	if car == null or not is_instance_valid(car):
		return 999.0
	var local: Vector3 = car.global_transform.affine_inverse() * global_position
	var cx: float = clampf(local.x, -0.95, 0.95)
	var cz: float = clampf(local.z, -2.15, 2.15)
	return Vector2(local.x - cx, local.z - cz).length()


func try_interact() -> void:
	if not active_on_foot or wheel_open:
		return
	var pickup_index: int = _nearest_pickup_index()
	if pickup_index >= 0:
		_collect_pickup(pickup_index)
		return
	if car != null and distance_to_car() <= INTERACT_RANGE:
		enter_vehicle_requested.emit()


func is_showing_crosshair() -> bool:
	return aiming or _shot_pose_timer > 0.0 or _punch_timer > 0.0


func interaction_hint() -> String:
	if not active_on_foot or wheel_open:
		return ""
	if not external_hint.is_empty():
		return external_hint
	var pickup_index: int = _nearest_pickup_index()
	if pickup_index >= 0:
		return "Y  Take " + String(_pickups[pickup_index]["name"])
	if car != null and distance_to_car() <= INTERACT_RANGE:
		return "Y  Get in vehicle"
	return ""
