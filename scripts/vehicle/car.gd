class_name Car
extends RigidBody3D
## Rigid-body road car: four struts with progressive springs, bump stops,
## dampers and anti-roll bars; slip-angle and slip-ratio tyres with load
## sensitivity, a combined grip circle and ABS; a torque-curve engine, six-speed
## automatic with manual override (Q/E, D-pad left/right), engine braking and
## torque converter creep. Handles bridges, grass, gravel, wet roads and water.
## When the driver is on foot (`driver_inside == false`) the car parks itself.

signal sank
signal crashed(strength: float)
## Emitted once per physics step for the strongest solid contact (buildings,
## trees, fences, traffic or police cars), so those bodies can react.
signal vehicle_contact(other: Object, closing: float, rel_velocity: Vector3, point: Vector3)
signal stuck_recovery_requested

# ---- chassis ----
const BODY_MASS: float = 1420.0
const WHEEL_RADIUS: float = 0.35
const WHEEL_WIDTH: float = 0.26
const WHEELBASE: float = 2.62
const TRACK_FRONT: float = 1.68
const WHEEL_MOUNT_Y: float = 0.58
const CENTER_OF_MASS: Vector3 = Vector3(0.0, 0.40, 0.06)

# ---- suspension ----
const REST_LENGTH: float = 0.30
const TRAVEL: float = 0.20
const SPRING: float = 42000.0
const DAMPER_BUMP: float = 3600.0
const DAMPER_REBOUND: float = 5200.0
const BUMP_STOP_START: float = 0.12
const BUMP_STOP_RATE: float = 85000.0
const MAX_SPRING_FORCE: float = 44000.0
## The wheel ground height follows steps (kerbs, footpaths) at this rate, so
## a 14 cm kerb is climbed in about 60 ms instead of launching the car.
const GROUND_RISE_RATE: float = 2.4
const GROUND_FALL_RATE: float = 7.0
## Custom moments of inertia (pitch, yaw, roll). A heavy roll inertia keeps the
## car from flipping like a toy when it hits a kerb or a wall.
const INERTIA_VECTOR: Vector3 = Vector3(2400.0, 2600.0, 1200.0)
## Stability assist: roll damping and a low-centre-of-mass righting torque so
## a crash slides and spins the car instead of throwing it into the air.
const ROLL_DAMP_GROUND: float = 1.0
const ROLL_DAMP_AIR: float = 2.4
const ROLL_DAMP_TILT: float = 6.5
const RIGHTING_GROUND: float = 5.5
const RIGHTING_AIR: float = 1.2
const ANTI_ROLL_FRONT: float = 22000.0
const ANTI_ROLL_REAR: float = 15000.0

# ---- body floor contact ----
## The suspension holds the four wheels, but the body itself has no ground
## collider. A flat physics floor follows the car just under the road so the
## nose, sides or roof hit the road in a hard crash and scrape along it
## instead of sinking through. Only the car scans this layer.
const FLOOR_LAYER_MASK: int = 16
const FLOOR_SIZE: float = 12.0
const FLOOR_THICKNESS: float = 0.8
## The floor top sits this far under the surface, so mounting a kerb or a
## footpath never bumps the body but a crash still cannot sink far.
const FLOOR_SINK: float = 0.03
## Chassis corners checked by `chassis_clearance()` for the crash self-test.
const BODY_CHECK_CORNERS: Array[Vector3] = [
	Vector3(-0.93, 0.18, -2.13), Vector3(0.93, 0.18, -2.13),
	Vector3(-0.93, 0.18, 2.13), Vector3(0.93, 0.18, 2.13),
	Vector3(-0.93, 0.76, -2.13), Vector3(0.93, 0.76, -2.13),
	Vector3(-0.93, 0.76, 2.13), Vector3(0.93, 0.76, 2.13),
	Vector3(-0.78, 1.27, -0.94), Vector3(0.78, 1.27, -0.94),
	Vector3(-0.78, 1.27, 1.06), Vector3(0.78, 1.27, 1.06),
]
## Share of Liam's speed kept after ramming a traffic car. The traffic car is
## freed on the same frame, so the hit shoves it ahead instead of stopping
## Liam dead as if he had hit a wall.
const TRAFFIC_SHOVE_KEEP: float = 0.62
const TRAFFIC_SHOVE_MIN_CLOSING: float = 3.5

# ---- engine and drivetrain ----
const PEAK_TORQUE: float = 470.0
const IDLE_RPM: float = 850.0
const REDLINE_RPM: float = 7200.0
const FINAL_DRIVE: float = 3.75
const GEAR_RATIOS: Array[float] = [3.55, 2.42, 1.86, 1.48, 1.22, 1.02]
const REVERSE_RATIO: float = 3.10
const DRIVETRAIN_EFFICIENCY: float = 0.9
const ENGINE_BRAKE_TORQUE: float = 36.0
const CREEP_TORQUE: float = 42.0
const CONVERTER_STALL: float = 1500.0
const SHIFT_UP_TIME: float = 0.14
const SHIFT_DOWN_TIME: float = 0.12
const KICKDOWN_TIME: float = 0.10
## Kickdown: the pedal pressed past KICKDOWN_PEDAL while the engine sits low in
## its power band picks the lowest gear whose rpm stays under
## KICKDOWN_CEILING_RPM, so the box drops straight to one gear instead of
## stepping down one gear at a time. A kickdown never picks a gear its own
## pedal would upshift from soon (KICKDOWN_MARGIN_RPM below the upshift rpm),
## so the box cannot upshift and kick straight back down at part throttle.
const KICKDOWN_PEDAL: float = 0.85
const KICKDOWN_CEILING_RPM: float = 4700.0
const KICKDOWN_MARGIN_RPM: float = 600.0
## Automatic upshift rpm at no pedal and at full pedal.
const UPSHIFT_LOW_RPM: float = 2700.0
const UPSHIFT_HIGH_RPM: float = 6750.0

# ---- brakes and steering ----
const MAX_STEER: float = 0.55
const STEER_LATERAL_REF: float = 10.0
const STEER_RATE_LOW: float = 16.0
const STEER_RATE_HIGH: float = 9.5
const STEER_CENTRE_BOOST: float = 1.8
const FRONT_BRAKE_TORQUE: float = 2400.0
const REAR_BRAKE_TORQUE: float = 1320.0
const HANDBRAKE_TORQUE: float = 2600.0
const BRAKE_BLEND: float = 0.35

# ---- tyres ----
const TYRE_GRIP: float = 1.12
const WHEEL_INERTIA: float = 1.5
const ENGINE_INERTIA: float = 0.20
const LOW_SPEED_REF: float = 2.0
const LOAD_SENSITIVITY: float = 0.10
const LAT_PEAK: float = 0.13
const LONG_PEAK: float = 0.11
const SLIDE_RATIO: float = 0.72
const LOOSE_LAT_PEAK: float = 0.20
const LOOSE_LONG_PEAK: float = 0.17
const LOOSE_SLIDE_RATIO: float = 0.86
const WET_LAT_PEAK: float = 0.15
const WET_LONG_PEAK: float = 0.13
const WET_SLIDE_RATIO: float = 0.66

# ---- aerodynamics ----
const DRAG_COEFF: float = 0.40
const DOWNFORCE_COEFF: float = 0.22

const WHEEL_LOCAL: Array[Vector3] = [
	Vector3(-0.84, WHEEL_MOUNT_Y, -1.30),
	Vector3(0.84, WHEEL_MOUNT_Y, -1.30),
	Vector3(-0.85, WHEEL_MOUNT_Y, 1.32),
	Vector3(0.85, WHEEL_MOUNT_Y, 1.32),
]

const CRASH_MIN_IMPACT: float = 3.6
const CRASH_COOLDOWN: float = 0.35
const DAMAGE_BUCKET: float = 12.0
const LIGHT_DAMAGE: float = 65.0
const MAX_FX: int = 44
const MAX_FX_POOL: int = 24

var paint_color: Color = Color(0.62, 0.07, 0.08)
var paint_style: int = 0
const PAINT_STYLE_NAMES: Array[String] = ["Stock", "Chrome", "Matte", "Pearl"]

var throttle: float = 0.0
var brake_input: float = 0.0
var steer_input: float = 0.0
var handbrake: bool = false
var braking: bool = false
var abs_active: bool = false
var wheelspin: float = 0.0

# touch input, written by the on-screen controls
var touch_throttle: float = 0.0
var touch_brake: float = 0.0
var touch_steer_left: float = 0.0
var touch_steer_right: float = 0.0
var touch_handbrake: bool = false

var gear: int = 1
var rpm: float = IDLE_RPM
var speed_mps: float = 0.0
var speed_kmh: float = 0.0
var slip_amount: float = 0.0
var surface_label: String = "asphalt"
var headlights_on: bool = false
var driver_inside: bool = true
var water_time: float = 0.0
var flooded: bool = false
var road_wetness: float = 0.0
var _last_wet_paint: float = -1.0
var damage: float = 0.0

var _prev_velocity: Vector3 = Vector3.ZERO
## Velocity at the start of this physics frame (before the solver step).
var _move_velocity: Vector3 = Vector3.ZERO
var _frozen_shove_speed: float = 0.0
var _frozen_shove_dir: Vector3 = Vector3.ZERO
## Chassis-to-road contact seen by the contact callback this step.
var _floor_scrape_speed: float = 0.0
var _floor_scrape_point: Vector3 = Vector3.ZERO
var _floor_scrape_normal: Vector3 = Vector3.UP
var _floor_scrape_timer: float = 0.0
var _floor_body: StaticBody3D = null
var _crash_cd: float = 0.0
var _crash_player: AudioStreamPlayer = null
var _steer_angle: float = 0.0
var _shift_timer: float = 0.0
var _manual_timer: float = 0.0
var _axle_torque: float = 0.0
var _tcs_cut: float = 0.0
var _nominal_load: float = BODY_MASS * 9.81 * 0.25
var _compression: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _prev_compression: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _spring_force: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _arb_force: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheel_load: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheel_omega: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _wheel_spin: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _abs_level: PackedFloat32Array = PackedFloat32Array([1.0, 1.0, 1.0, 1.0])
var _touching: Array[bool] = [false, false, false, false]
var _ground_y: PackedFloat32Array = PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
var _ground_ready: bool = false
var _contact_offset: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
var _wheel_pivots: Array[Node3D] = []
var _wheel_spins: Array[Node3D] = []
var _headlights: Array[SpotLight3D] = []
var _beam_pivots: Array[Node3D] = []
var _brake_material: StandardMaterial3D = null
var _ind_left_mat: StandardMaterial3D = null
var _ind_right_mat: StandardMaterial3D = null
var _ind_t: float = 0.0
var _brake_level: float = 0.0
var _exhaust_flip: bool = false
var _wiper_pivot: Node3D = null
var _steer_wheel_spin: Node3D = null
var _pool_mat: StandardMaterial3D = null
var _shard_pool: Array[Dictionary] = []
var _hazard_t: float = 0.0
var _settle_x: float = 0.0
var _settle_v: float = 0.0
var _lamp_broken: bool = false
var _cracked_mat: StandardMaterial3D = null
var _steam_mat: StandardMaterial3D = null
var _drift_smoke_t: float = 0.0
var _dress_gear: int = 1
var _drift_puff_total: int = 0
var _backfire_total: int = 0
var _beam_left: MeshInstance3D = null
var _beam_right: MeshInstance3D = null
var _beam_mat: StandardMaterial3D = null
var _disc_mat: StandardMaterial3D = null
var _brake_heat: float = 0.0
var _drift_amount: float = 0.0
var _flame_mat: StandardMaterial3D = null
var _flame_t: float = 0.0
var _flames: Array[MeshInstance3D] = []
var _brake_pool_mat: StandardMaterial3D = null
var _reverse_material: StandardMaterial3D = null
var _spawn: Transform3D = Transform3D.IDENTITY
var _flipped_time: float = 0.0
var _audio: CarAudio = null
var _door_pivot: Node3D = null
var _door_cavity: MeshInstance3D = null
var _door_open: float = 0.0
var _door_target: float = 0.0
var _door_hold: float = 0.0
var _body_instance: MeshInstance3D = null
var _damage_bucket: int = 0
## Damage mesh rebuilds are deferred and coalesced: rebuilding the whole
## lofted body inside the crash moment caused a sharp FPS dip on iPad.
var _pending_damage_bucket: int = -1
var _damage_rebuild_t: float = 0.0
var _headlight_pool: MeshInstance3D = null
## Per-car handling profile multipliers (1.0 = Liam's own car). Set when a
## traffic/police car is stolen: styles handle differently, GTA-style.
var handling_power: float = 1.0
var handling_ratio: float = 1.0
var handling_grip: float = 1.0
var handling_steer: float = 1.0
## Bay St Spray performance mods (levels 0-3), bought while seated in
## the car. Factors multiply the profile values at their use sites, so
## reapplying a handling profile after a steal never wipes them.
var mod_engine: int = 0
var mod_neon: int = 0
var _underglow: MeshInstance3D = null
var _underglow_mat: StandardMaterial3D = null
var _underglow_t: float = 0.0
var _wedge_time: float = 0.0
var _wedge_cooldown: float = 0.0
var _wedge_scan: float = 0.0
var _last_clearance: float = 1.0
var _episode_time: float = 0.0
var _recent_lifts: int = 0
var _recent_lift_time: float = 99.0
var mod_grip: int = 0
var mod_armor: int = 0
var _contact_impact: float = 0.0
var _contact_point: Vector3 = Vector3.ZERO
var _contact_normal: Vector3 = Vector3.UP
var _fx: Array[Dictionary] = []
## Pooled spark/puff instances, reused instead of allocating a node per
## spark (floor scrapes can spawn ~100/s while sliding).
var _spark_pool: Array[MeshInstance3D] = []
var _puff_pool: Array[MeshInstance3D] = []
## Sparks thrown so far. The self-test reads it to check floor scrapes.
var fx_sparks_spawned: int = 0
## Torque-cut time chosen by the last `auto_shift()` call, seconds.
var _auto_shift_time: float = 0.0
var _fx_spark_mat: StandardMaterial3D = null
var _fx_smoke_mat: StandardMaterial3D = null
var _fx_dust_mat: StandardMaterial3D = null
var _fx_engine_mat: StandardMaterial3D = null
var _fx_spark_mesh: BoxMesh = null
var _fx_puff_mesh: QuadMesh = null
var _smoke_timer: float = 0.0
var _tyre_smoke_timer: float = 0.0
var _spray_timer: float = 0.0
var _exhaust_timer: float = 0.0
var _horn_cd: float = 0.0
## Dark tyre strips on the road while the rear wheels slide.
var _skid: SkidMarks = null
var _skid_timer: float = 0.0
## Soft dark oval under the car so it sits on the road even without sun shadows.
var _blob_shadow: MeshInstance3D = null


func _ready() -> void:
	mass = BODY_MASS
	gravity_scale = 1.0
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = CENTER_OF_MASS
	# Replace the project default damping; aero drag is modelled separately.
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	angular_damp = 0.05
	continuous_cd = true
	can_sleep = false
	contact_monitor = true
	max_contacts_reported = 8
	inertia = INERTIA_VECTOR
	# Scan the normal city layer plus the private road-floor layer.
	collision_mask = 1 | FLOOR_LAYER_MASK

	var lower_shape: BoxShape3D = BoxShape3D.new()
	lower_shape.size = Vector3(1.86, 0.58, 4.26)
	var lower_collision: CollisionShape3D = CollisionShape3D.new()
	lower_collision.shape = lower_shape
	lower_collision.position = Vector3(0.0, 0.47, 0.0)
	add_child(lower_collision)

	var cabin_shape: BoxShape3D = BoxShape3D.new()
	cabin_shape.size = Vector3(1.56, 0.50, 2.0)
	var cabin_collision: CollisionShape3D = CollisionShape3D.new()
	cabin_collision.shape = cabin_shape
	cabin_collision.position = Vector3(0.0, 1.02, 0.06)
	add_child(cabin_collision)

	# Low body friction: the tyres make the grip. Against walls and other cars
	# the shell slides and crumples instead of gripping and rolling over.
	var physics_material: PhysicsMaterial = PhysicsMaterial.new()
	physics_material.friction = 0.18
	physics_material.bounce = 0.02
	physics_material_override = physics_material

	# Flat floor under the car so the chassis cannot pass through the road.
	_floor_body = StaticBody3D.new()
	_floor_body.name = "RoadFloor"
	_floor_body.top_level = true
	_floor_body.collision_layer = FLOOR_LAYER_MASK
	_floor_body.collision_mask = 0
	var floor_shape: BoxShape3D = BoxShape3D.new()
	floor_shape.size = Vector3(FLOOR_SIZE, FLOOR_THICKNESS, FLOOR_SIZE)
	var floor_cs: CollisionShape3D = CollisionShape3D.new()
	floor_cs.shape = floor_shape
	_floor_body.add_child(floor_cs)
	var floor_material: PhysicsMaterial = PhysicsMaterial.new()
	floor_material.friction = 0.55
	floor_material.bounce = 0.0
	_floor_body.physics_material_override = floor_material
	add_child(_floor_body)

	_body_instance = MeshInstance3D.new()
	_body_instance.name = "Body"
	_body_instance.mesh = CarMesh.build_body(paint_color, damage, paint_style)
	_body_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_body_instance)
	_build_door()
	_build_fx()
	_build_blob_shadow()
	_skid = SkidMarks.new()
	_skid.name = "SkidMarks"
	_skid.top_level = true
	add_child(_skid)

	_brake_material = CarMesh.lamp_material(Color(0.35, 0.02, 0.02), Color(1.0, 0.06, 0.03))
	var brake_instance: MeshInstance3D = MeshInstance3D.new()
	brake_instance.name = "BrakeLights"
	brake_instance.mesh = CarMesh.build_lamp_mesh(true)
	brake_instance.material_override = _brake_material
	add_child(brake_instance)

	_reverse_material = CarMesh.lamp_material(Color(0.62, 0.64, 0.66), Color(0.95, 0.97, 1.0))
	var reverse_instance: MeshInstance3D = MeshInstance3D.new()
	reverse_instance.name = "ReverseLights"
	reverse_instance.mesh = CarMesh.build_lamp_mesh(false)
	reverse_instance.material_override = _reverse_material
	add_child(reverse_instance)
	_ind_left_mat = CarMesh.lamp_material(Color(0.45, 0.20, 0.02), Color(1.0, 0.55, 0.08))
	_ind_right_mat = CarMesh.lamp_material(Color(0.45, 0.20, 0.02), Color(1.0, 0.55, 0.08))
	for spec: Array in [[-0.80, 0.565, -2.16, 0], [0.80, 0.565, -2.16, 1], [-0.82, 0.665, 2.14, 0], [0.82, 0.665, 2.14, 1]]:
		var ind_mi := MeshInstance3D.new()
		var ind_bm := BoxMesh.new()
		ind_bm.size = Vector3(0.24, 0.09, 0.05)
		ind_mi.mesh = ind_bm
		ind_mi.material_override = _ind_left_mat if int(spec[3]) == 0 else _ind_right_mat
		ind_mi.position = Vector3(float(spec[0]), float(spec[1]), float(spec[2]))
		ind_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ind_mi)
	_pool_mat = StandardMaterial3D.new()
	_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_mat.albedo_texture = CarMesh.glow_texture()
	_pool_mat.albedo_color = Color(1.0, 0.92, 0.72, 0.0)
	_pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_pool_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pool := MeshInstance3D.new()
	pool.name = "HeadlightPool"
	var pool_qm := QuadMesh.new()
	pool_qm.size = Vector2(2.6, 4.2)
	pool.mesh = pool_qm
	pool.material_override = _pool_mat
	pool.rotation.x = -PI * 0.5
	pool.position = Vector3(0.0, -0.28, -4.3)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(pool)
	_beam_mat = StandardMaterial3D.new()
	_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_beam_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_beam_mat.albedo_color = Color(1.0, 0.88, 0.66, 0.0)
	_beam_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.07
	beam_mesh.bottom_radius = 0.62
	beam_mesh.height = 4.6
	beam_mesh.radial_segments = 10
	for bx3: float in [-0.56, 0.56]:
		var beam := MeshInstance3D.new()
		beam.name = "HeadlightBeam"
		beam.mesh = beam_mesh
		beam.material_override = _beam_mat
		beam.rotation.x = -PI * 0.5
		beam.position = Vector3(bx3, 0.60, -4.15)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.visible = false
		add_child(beam)
		if bx3 < 0.0:
			_beam_left = beam
		else:
			_beam_right = beam
	_brake_pool_mat = StandardMaterial3D.new()
	_brake_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_brake_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_brake_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_brake_pool_mat.albedo_texture = CarMesh.glow_texture()
	_brake_pool_mat.albedo_color = Color(1.0, 0.16, 0.10, 0.0)
	_brake_pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_brake_pool_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var brake_pool := MeshInstance3D.new()
	brake_pool.name = "BrakePool"
	var bpqm := QuadMesh.new()
	bpqm.size = Vector2(2.3, 1.6)
	brake_pool.mesh = bpqm
	brake_pool.material_override = _brake_pool_mat
	brake_pool.rotation.x = -PI * 0.5
	brake_pool.position = Vector3(0.0, -0.30, 2.9)
	brake_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(brake_pool)
	var wiper_base: Node3D = Node3D.new()
	wiper_base.name = "WiperBase"
	wiper_base.position = Vector3(0.0, 0.94, -0.97)
	wiper_base.rotation.x = -0.52
	add_child(wiper_base)
	_wiper_pivot = Node3D.new()
	_wiper_pivot.name = "WiperArm"
	wiper_base.add_child(_wiper_pivot)
	var wiper_arm := MeshInstance3D.new()
	var wm2 := BoxMesh.new()
	wm2.size = Vector3(0.035, 0.52, 0.02)
	wiper_arm.mesh = wm2
	var dress_mat: StandardMaterial3D = StandardMaterial3D.new()
	dress_mat.albedo_color = Color(0.08, 0.08, 0.09)
	dress_mat.roughness = 0.6
	wiper_arm.material_override = dress_mat
	wiper_arm.position = Vector3(0.0, 0.26, 0.0)
	wiper_arm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wiper_pivot.add_child(wiper_arm)
	var wheel_tilt: Node3D = Node3D.new()
	wheel_tilt.name = "SteeringWheelTilt"
	wheel_tilt.position = Vector3(-0.34, 0.98, -0.66)
	wheel_tilt.rotation.x = -0.62
	add_child(wheel_tilt)
	_steer_wheel_spin = Node3D.new()
	_steer_wheel_spin.name = "SteeringWheel"
	wheel_tilt.add_child(_steer_wheel_spin)
	var swheel := MeshInstance3D.new()
	var swm := TorusMesh.new()
	swm.inner_radius = 0.085
	swm.outer_radius = 0.125
	swm.rings = 14
	swm.ring_segments = 6
	swheel.mesh = swm
	swheel.material_override = dress_mat
	swheel.rotation.x = PI * 0.5
	swheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_steer_wheel_spin.add_child(swheel)

	_disc_mat = StandardMaterial3D.new()
	_disc_mat.albedo_color = Color(0.32, 0.32, 0.35)
	_disc_mat.metallic = 0.85
	_disc_mat.roughness = 0.35
	_disc_mat.emission_enabled = true
	_disc_mat.emission = Color(1.0, 0.32, 0.06)
	_disc_mat.emission_energy_multiplier = 0.0
	var disc_mesh := CylinderMesh.new()
	disc_mesh.top_radius = 0.155
	disc_mesh.bottom_radius = 0.155
	disc_mesh.height = 0.035
	disc_mesh.radial_segments = 14
	for i in range(4):
		var pivot: Node3D = CarMesh.create_wheel(self, WHEEL_RADIUS, WHEEL_WIDTH)
		pivot.position = WHEEL_LOCAL[i] - Vector3(0.0, REST_LENGTH, 0.0)
		_wheel_pivots.append(pivot)
		_wheel_spins.append(pivot.get_node("Spin") as Node3D)
		var disc := MeshInstance3D.new()
		disc.name = "BrakeDisc"
		disc.mesh = disc_mesh
		disc.material_override = _disc_mat
		disc.rotation.z = PI * 0.5
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(_wheel_spins[i] as Node3D).add_child(disc)

	for side: float in [-1.0, 1.0]:
		var light: SpotLight3D = SpotLight3D.new()
		light.position = Vector3(0.52 * side, 0.60, -2.05)
		light.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		light.spot_range = 80.0
		light.spot_angle = 40.0
		light.spot_attenuation = 0.65
		light.light_energy = 6.5
		light.light_color = Color(1.0, 0.94, 0.82)
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_headlights.append(light)

	for side: float in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.name = "BeamPivot"
		pivot.position = Vector3(0.52 * side, 0.60, -2.05)
		pivot.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
		add_child(pivot)
		var cone := CylinderMesh.new()
		cone.top_radius = 1.15
		cone.bottom_radius = 0.10
		cone.height = 11.0
		cone.radial_segments = 12
		cone.cap_top = false
		cone.cap_bottom = false
		var inst: MeshInstance3D = MeshInstance3D.new()
		inst.mesh = cone
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(1.0, 0.92, 0.72, 0.045)
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		inst.material_override = mat
		inst.position = Vector3(0.0, -5.5, 0.0)
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(inst)
		_beam_pivots.append(pivot)

	_audio = CarAudio.new()
	_audio.name = "Audio"
	add_child(_audio)

	_crash_player = AudioStreamPlayer.new()
	_crash_player.name = "CrashAudio"
	_crash_player.stream = Sfx.stream("crash")
	_crash_player.volume_db = -6.0
	add_child(_crash_player)

	set_physics_process(true)


func set_spawn(transform_in: Transform3D) -> void:
	_spawn = transform_in
	respawn()


func respawn() -> void:
	global_transform = _spawn
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	gear = 1
	rpm = IDLE_RPM
	_steer_angle = 0.0
	water_time = 0.0
	flooded = false
	_flipped_time = 0.0
	_wedge_time = 0.0
	_wedge_cooldown = 0.0
	_wedge_scan = 0.0
	_last_clearance = 1.0
	_episode_time = 0.0
	_recent_lifts = 0
	_recent_lift_time = 99.0
	_settle_x = 0.0
	_settle_v = 0.0
	_hazard_t = 0.0
	_shift_timer = 0.0
	_manual_timer = 0.0
	_axle_torque = 0.0
	_tcs_cut = 0.0
	slip_amount = 0.0
	wheelspin = 0.0
	abs_active = false
	braking = false
	damage = 0.0
	_door_open = 0.0
	_door_target = 0.0
	_door_hold = 0.0
	if _door_pivot != null:
		_door_pivot.rotation.y = 0.0
	if _door_cavity != null:
		_door_cavity.visible = false
	_prev_velocity = Vector3.ZERO
	_move_velocity = Vector3.ZERO
	_frozen_shove_speed = 0.0
	_frozen_shove_dir = Vector3.ZERO
	_floor_scrape_speed = 0.0
	_floor_scrape_point = Vector3.ZERO
	_floor_scrape_normal = Vector3.UP
	_floor_scrape_timer = 0.0
	_skid_timer = 0.0
	if _skid != null:
		_skid.lift_all()
	_ground_ready = false
	_crash_cd = 0.0
	_contact_impact = 0.0
	_contact_point = Vector3.ZERO
	_contact_normal = Vector3.UP
	_smoke_timer = 0.0
	_tyre_smoke_timer = 0.0
	_clear_fx()
	_refresh_damage_state(true)
	for i in range(4):
		_compression[i] = 0.0
		_prev_compression[i] = 0.0
		_spring_force[i] = 0.0
		_arb_force[i] = 0.0
		_wheel_load[i] = 0.0
		_wheel_omega[i] = 0.0
		_abs_level[i] = 1.0
		_touching[i] = false


func _physics_process(delta: float) -> void:
	_update_damage_rebuild(delta)
	_move_velocity = linear_velocity
	_update_road_floor()
	_read_input(delta)
	_update_drivetrain(delta)
	_update_suspension(delta)
	_update_tyres(delta)
	_update_aero()
	_update_stability(delta)

	speed_mps = linear_velocity.dot(-global_transform.basis.z)
	speed_kmh = absf(speed_mps) * 3.6
	surface_label = String(WorldData.surface_at(Vector2(global_position.x, global_position.z)).get("label", "asphalt"))

	var wet: bool = WorldData.is_water(Vector2(global_position.x, global_position.z))
	if wet:
		water_time += delta
		# Water drags the car to a stop and then floods the engine. Liam has to
		# get out; the car stays broken until it is towed (reset) or recovered.
		var drag_k: float = clampf(1.0 - 2.4 * delta, 0.0, 1.0)
		linear_velocity = Vector3(linear_velocity.x * drag_k, linear_velocity.y, linear_velocity.z * drag_k)
		angular_velocity = angular_velocity * clampf(1.0 - 3.2 * delta, 0.0, 1.0)
		if water_time > 0.55 and not flooded:
			flooded = true
			water_time = 0.0
			gear = 1
			if headlights_on:
				set_headlights(false)
			sank.emit()
	else:
		water_time = 0.0

	if global_position.y < -6.0:
		respawn()
		return

	var up_dot: float = global_transform.basis.y.y
	if up_dot < 0.25:
		_flipped_time += delta
		if _flipped_time > 6.0:
			respawn()
			return
	else:
		_flipped_time = 0.0

	_update_wedge_recovery(delta)
	_update_door(delta)
	_update_wheel_visuals()
	_update_crash(delta)
	_update_crash_detail(delta)
	_apply_traffic_shove()
	_update_blob_shadow()
	_update_floor_scrape(delta)
	_update_fx(delta)
	_update_tyre_fx(delta)
	_update_spray(delta)
	_update_underglow(delta)
	_update_damage_fx(delta)
	_update_exhaust(delta)
	_update_car_dressing(delta)
	if _audio != null:
		_audio.update_audio(rpm, throttle, maxf(slip_amount, wheelspin * 0.9), speed_mps, gear)
		_audio.set_rain(road_wetness)
	if absf(road_wetness - _last_wet_paint) > 0.02:
		_last_wet_paint = road_wetness
		refresh_wet_paint()


## Read real physics contacts for crash reporting. Collision forces still run
## in the engine; here we only capture the strongest contact of this step.
func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	var count: int = state.get_contact_count()
	if count <= 0:
		return
	var inv_mass: float = 1.0 / maxf(mass, 1.0)
	var tell_other: Object = null
	var tell_closing: float = 0.5
	var tell_rel: Vector3 = Vector3.ZERO
	var tell_point: Vector3 = Vector3.ZERO
	for i in range(count):
		var other: Object = state.get_contact_collider_object(i)
		if other == null or other == self:
			continue
		var normal: Vector3 = state.get_contact_local_normal(i)
		if normal.length_squared() < 0.0001:
			normal = Vector3.UP
		else:
			normal = normal.normalized()
		# `_integrate_forces` reports state.linear_velocity after the solver has
		# already stopped the car, so the approach speed comes from the velocity
		# this car carried into the step (`_move_velocity`).
		var collider_vel: Vector3 = state.get_contact_collider_velocity_at_position(i)
		var rel_vel: Vector3 = state.linear_velocity - collider_vel
		var pre_rel: Vector3 = _move_velocity - collider_vel
		var closing: float = maxf(absf(rel_vel.dot(normal)), absf(pre_rel.dot(normal)))
		var report_rel: Vector3 = pre_rel if pre_rel.length_squared() > rel_vel.length_squared() else rel_vel
		var impulse_speed: float = state.get_contact_impulse(i).length() * inv_mass
		var severity: float = maxf(closing, impulse_speed)
		if severity > _contact_impact:
			_contact_impact = severity
			_contact_point = state.transform * state.get_contact_local_position(i)
			_contact_normal = normal
		if closing > tell_closing:
			tell_closing = closing
			tell_other = other
			tell_rel = report_rel
			tell_point = state.transform * state.get_contact_local_position(i)
		# Chassis corner or side touching the road floor: remember the slide
		# speed so `_update_floor_scrape` can throw sparks along the road.
		if _floor_body != null and other == _floor_body:
			var slide_speed: float = Vector2(_move_velocity.x, _move_velocity.z).length()
			if slide_speed > _floor_scrape_speed:
				_floor_scrape_speed = slide_speed
				_floor_scrape_point = state.transform * state.get_contact_local_position(i)
				_floor_scrape_normal = normal
		# A frozen traffic car is about to be set free by the traffic manager:
		# remember the speed Liam had before this wall-like first contact.
		if other is RigidBody3D and (other as RigidBody3D).freeze and closing > TRAFFIC_SHOVE_MIN_CLOSING:
			var old_h: Vector3 = Vector3(_move_velocity.x, 0.0, _move_velocity.z)
			var old_speed: float = old_h.length()
			if old_speed > _frozen_shove_speed and old_speed > 0.01:
				_frozen_shove_speed = old_speed
				_frozen_shove_dir = old_h / old_speed
	if tell_other != null:
		vehicle_contact.emit(tell_other, tell_closing, tell_rel, tell_point)


## Detect sudden velocity changes and real physics contacts from hitting
## buildings, fences, poles or other cars: add body damage, play a crunch and
## let the camera rig / HUD react.
func _update_crash(delta: float) -> void:
	_crash_cd = maxf(0.0, _crash_cd - delta)
	var v: Vector3 = linear_velocity
	var dv: Vector3 = Vector3(v.x - _prev_velocity.x, 0.0, v.z - _prev_velocity.z)
	var dv_impact: float = dv.length()
	_prev_velocity = v
	var contact_impact: float = _contact_impact
	var has_contact: bool = contact_impact > 0.001
	var contact_point: Vector3 = _contact_point
	var contact_normal: Vector3 = _contact_normal
	_contact_impact = 0.0
	if _crash_cd > 0.0 or not driver_inside:
		return
	var impact: float = dv_impact
	var hit_point: Vector3 = Vector3.ZERO
	var hit_normal: Vector3 = Vector3.UP
	var used_contact: bool = false
	if has_contact:
		impact = maxf(impact * 0.90, contact_impact)
		if contact_impact >= CRASH_MIN_IMPACT * 0.75:
			hit_point = contact_point
			hit_normal = contact_normal
			used_contact = true
	if impact < CRASH_MIN_IMPACT:
		return
	_crash_cd = CRASH_COOLDOWN
	if not used_contact:
		var dir: Vector3 = dv.normalized() if dv_impact > 0.001 else -global_transform.basis.z
		hit_normal = dir
		hit_point = global_position - dir * 2.0 + global_transform.basis.y * 0.55
	var strength: float = clampf(impact, CRASH_MIN_IMPACT, 28.0)
	damage = clampf(damage + strength * 0.85 * mod_factor("armor"), 0.0, 100.0)
	_refresh_damage_state()
	_spawn_crash_fx(hit_point, hit_normal, strength)
	_spawn_crash_detail(hit_point, hit_normal, strength)
	crashed.emit(strength)
	if _crash_player != null and strength > 4.5:
		_crash_player.stream = Sfx.stream("crash")
		_crash_player.volume_db = clampf(-15.0 + strength * 1.1, -14.0, -2.0)
		_crash_player.pitch_scale = randf_range(0.86, 1.12)
		_crash_player.play()


## Loose glass shards and bodywork debris: a small pooled set of
## world-space tumbling fragments with simple ballistic motion.
func _ensure_shard_pool() -> void:
	if not _shard_pool.is_empty():
		return
	var glass_mat: StandardMaterial3D = StandardMaterial3D.new()
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.albedo_color = Color(0.62, 0.82, 0.90, 0.75)
	glass_mat.roughness = 0.12
	glass_mat.metallic = 0.1
	var glass_mesh := PrismMesh.new()
	glass_mesh.size = Vector3(0.10, 0.02, 0.14)
	glass_mesh.left_to_right = 0.3
	var debris_mat: StandardMaterial3D = StandardMaterial3D.new()
	debris_mat.albedo_color = Color(0.16, 0.16, 0.18)
	debris_mat.roughness = 0.9
	var debris_mesh := BoxMesh.new()
	debris_mesh.size = Vector3(0.16, 0.09, 0.22)
	for i in range(18):
		var mi := MeshInstance3D.new()
		mi.mesh = glass_mesh if i < 12 else debris_mesh
		mi.material_override = glass_mat if i < 12 else debris_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.top_level = true
		mi.visible = false
		add_child(mi)
		var ax: Vector3 = Vector3(float(randi() % 10 - 5), float(randi() % 10 - 5), float(randi() % 10 - 5))
		if ax.length_squared() < 0.01:
			ax = Vector3.UP
		_shard_pool.append({"node": mi, "vel": Vector3.ZERO, "axis": ax.normalized(), "spin": 0.0, "life": 0.0, "max_life": 1.0, "active": false, "glass": i < 12})


## Crash detail spray: shards and debris fly, the door pops on a side
## hit, hazards blink after a hard shunt, the body settles on its
## springs, and a frontal smash vents steam and throws up dust.
func _spawn_crash_detail(point: Vector3, _normal: Vector3, strength: float) -> void:
	var local_p: Vector3 = global_transform.affine_inverse() * point
	if strength > 10.0 and local_p.x > 0.7:
		open_door(999.0)
		_door_open = 0.92
	if strength > 9.0:
		_hazard_t = 6.0
		Sfx.play(self, "alarm", -11.0, 1.0)
	_settle_v += (-1.0 if local_p.z < 0.0 else 1.0) * clampf(strength * 0.06, 0.0, 1.4)
	if strength > 12.0 and local_p.z < -1.0:
		if _steam_mat == null:
			_steam_mat = _fx_material(Color(0.90, 0.95, 1.0), 0.5)
		for si in range(5):
			var sp: Vector3 = global_transform * Vector3(randf_range(-0.5, 0.5), 0.85, -1.85)
			_spawn_smoke_puff(sp, Vector3(randf_range(-0.6, 0.6), randf_range(1.2, 2.2), randf_range(-1.2, -0.4)), randf_range(0.16, 0.24), _steam_mat, randf_range(0.8, 1.3), 2.2)
	if strength > 6.0:
		_ensure_shard_pool()
		var out_dir: Vector3 = Vector3(point.x - global_position.x, 0.0, point.z - global_position.z).normalized()
		if out_dir.length_squared() < 0.01:
			out_dir = -global_transform.basis.z
		var want: int = clampi(int(strength * 0.55), 3, 12)
		var spawned: int = 0
		for entry: Dictionary in _shard_pool:
			if spawned >= want:
				break
			if bool(entry["active"]):
				continue
			var is_glass: bool = bool(entry["glass"])
			if not is_glass and strength < 11.0:
				continue
			var node: MeshInstance3D = entry["node"] as MeshInstance3D
			node.visible = true
			node.global_position = point + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.3), randf_range(-0.25, 0.25))
			node.scale = Vector3.ONE
			entry["vel"] = out_dir * randf_range(1.8, 4.2) + Vector3.UP * randf_range(1.8, 4.2) + Vector3(randf_range(-1.0, 1.0), 0.0, randf_range(-1.0, 1.0))
			entry["spin"] = randf_range(6.0, 14.0)
			entry["life"] = 0.0
			entry["max_life"] = 0.95 if is_glass else 1.35
			entry["active"] = true
			spawned += 1
		for di in range(4):
			var dp: Vector3 = point + out_dir * randf_range(0.3, 1.0)
			dp.y = maxf(dp.y, WorldData.driving_surface_height(Vector2(dp.x, dp.z)) + 0.25)
			_spawn_smoke_puff(dp, out_dir * randf_range(0.6, 1.6) + Vector3.UP * randf_range(0.3, 0.8), 0.22, _fx_dust_mat, 0.9, 2.0)


func _update_crash_detail(delta: float) -> void:
	if _shard_pool.is_empty():
		return
	for entry: Dictionary in _shard_pool:
		if not bool(entry["active"]):
			continue
		var node: MeshInstance3D = entry["node"] as MeshInstance3D
		if node == null or not is_instance_valid(node):
			entry["active"] = false
			continue
		var life: float = float(entry["life"]) + delta
		var max_life: float = float(entry["max_life"])
		if life >= max_life:
			entry["active"] = false
			node.visible = false
			continue
		entry["life"] = life
		var vel: Vector3 = entry["vel"] as Vector3
		vel.y -= 6.5 * delta
		var pos: Vector3 = node.global_position + vel * delta
		var floor_y: float = WorldData.driving_surface_height(Vector2(pos.x, pos.z)) + 0.05
		if pos.y < floor_y:
			pos.y = floor_y
			vel.y = -vel.y * 0.35
			vel.x = vel.x * 0.6
			vel.z = vel.z * 0.6
			entry["spin"] = float(entry["spin"]) * 0.5
		entry["vel"] = vel
		node.global_position = pos
		var axis: Vector3 = entry["axis"] as Vector3
		if axis.length_squared() > 0.01:
			node.rotate_object_local(axis, float(entry["spin"]) * delta)
		var remain: float = 1.0 - life / max_life
		var sc: float = clampf(remain * 3.0, 0.15, 1.0)
		node.scale = Vector3.ONE * sc


## Place the physics road floor under the car at the surface height (road,
## footpath, grass or bridge deck) so its top sits exactly on the ground.
func _update_road_floor() -> void:
	if _floor_body == null:
		return
	var p: Vector3 = global_position
	var g: float = WorldData.driving_surface_height(Vector2(p.x, p.z))
	_floor_body.global_transform = Transform3D(Basis.IDENTITY, Vector3(p.x, g - FLOOR_SINK - FLOOR_THICKNESS * 0.5, p.z))


## Lowest corner of the chassis above the surface under it, in metres.
## Negative means the body is below the road. Used by the crash self-test.
func chassis_clearance() -> float:
	return _clearance_at(global_transform)


## Lowest body corner above the surface for a hypothetical transform.
func _clearance_at(xf: Transform3D) -> float:
	var lo: float = 999.0
	for c: Vector3 in BODY_CHECK_CORNERS:
		var w: Vector3 = xf * c
		lo = minf(lo, w.y - WorldData.driving_surface_height(Vector2(w.x, w.z)))
	return lo


## True when placing the car at xf would wedge it inside a building
## footprint (probes at the nose, centre and tail).
func _placement_blocked(xf: Transform3D) -> bool:
	var origin2: Vector2 = Vector2(xf.origin.x, xf.origin.z)
	var fwd2: Vector2 = Vector2(-xf.basis.z.x, -xf.basis.z.z).normalized()
	var probes: Array[Vector2] = [origin2 - fwd2 * 1.6, origin2, origin2 + fwd2 * 1.6]
	var base: Vector2i = WorldData.chunk_of(origin2)
	for cx in range(base.x - 1, base.x + 2):
		for cz in range(base.y - 1, base.y + 2):
			var data: Dictionary = WorldData.chunk_data(Vector2i(cx, cz))
			if data.is_empty():
				continue
			for idx: Variant in data.get("buildings", []) as Array:
				var b: BuildingData = WorldData.buildings[int(idx)]
				var grown: Rect2 = b.bounds.grow(1.15)
				for probe: Vector2 in probes:
					if grown.has_point(probe):
						return true
	return false


## Wedge recovery: a car squeezed between buildings can end up sunk
## into the ground or pinned in a bad pose with no way out under its
## own power. If the chassis sits below the surface while barely
## moving, lift it back on top; if the bad pose persists (or it keeps
## re-sinking after lifts), ask the game to reset it to the nearest
## road. Small depressions only — a car passing under a bridge deck
## must never be teleported onto it.
func _update_wedge_recovery(delta: float) -> void:
	var speed: float = linear_velocity.length()
	_wedge_cooldown = maxf(0.0, _wedge_cooldown - delta)
	_recent_lift_time += delta
	_wedge_scan -= delta
	if speed < 3.0 and _wedge_scan <= 0.0:
		_wedge_scan = 0.12
		_last_clearance = chassis_clearance()
	var sunk: float = -_last_clearance
	var bad_pose: bool = sunk > 0.45 or global_transform.basis.y.y < 0.7
	if speed < 2.0 and sunk > 0.45 and sunk < 1.6:
		_wedge_time += delta
	else:
		_wedge_time = 0.0
	if _wedge_time > 0.35 and _wedge_cooldown <= 0.0:
		_wedge_time = 0.0
		_wedge_cooldown = 2.0
		global_position.y += sunk + 0.05
		linear_velocity.y = 0.0
		angular_velocity = Vector3.ZERO
		if _recent_lift_time > 8.0:
			_recent_lifts = 0
		_recent_lifts += 1
		_recent_lift_time = 0.0
		if _recent_lifts >= 3:
			_recent_lifts = 0
			stuck_recovery_requested.emit()
	if bad_pose and speed < 2.0:
		_episode_time += delta
	else:
		_episode_time = 0.0
	if _episode_time > 6.0 and driver_inside and speed < 0.6:
		_episode_time = 0.0
		stuck_recovery_requested.emit()


## Sparks and dust where the chassis scrapes along the road after a hard
## crash, so a body slide reads as metal on asphalt rather than a silent glide.
func _update_floor_scrape(delta: float) -> void:
	_floor_scrape_timer = maxf(0.0, _floor_scrape_timer - delta)
	var speed: float = _floor_scrape_speed
	_floor_scrape_speed = 0.0
	if speed < 4.0 or not driver_inside or _floor_scrape_timer > 0.0:
		return
	_floor_scrape_timer = 0.05
	var v: Vector3 = linear_velocity
	var along: Vector3 = Vector3(v.x, 0.0, v.z)
	var back: Vector3 = -along.normalized() if along.length_squared() > 0.01 else Vector3.ZERO
	var origin: Vector3 = _floor_scrape_point + _floor_scrape_normal * 0.05
	var count: int = clampi(int(round(1.0 + speed * 0.16)), 1, 5)
	for i in range(count):
		var dir: Vector3 = (_floor_scrape_normal * randf_range(0.5, 1.1) + back * randf_range(0.4, 1.0) \
			+ Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))).normalized()
		_spawn_spark(origin, dir * randf_range(2.0, 3.5 + speed * 0.14), randf_range(0.5, 1.0), randf_range(0.16, 0.32))


## Give back the momentum lost in the first solver step against a frozen
## traffic car. The traffic manager frees that car this frame, so Liam's car
## keeps rolling and shoves it ahead instead of stopping dead.
func _apply_traffic_shove() -> void:
	if _frozen_shove_speed <= 0.0:
		return
	var keep: float = _frozen_shove_speed * TRAFFIC_SHOVE_KEEP
	var dir: Vector3 = _frozen_shove_dir
	_frozen_shove_speed = 0.0
	_frozen_shove_dir = Vector3.ZERO
	if not driver_inside or dir.length_squared() < 0.0001:
		return
	var v: Vector3 = linear_velocity
	var along: float = v.x * dir.x + v.z * dir.z
	if along < keep:
		var add: float = keep - along
		linear_velocity = Vector3(v.x + dir.x * add, v.y, v.z + dir.z * add)


func power_factor() -> float:
	if flooded:
		return 0.0
	return clampf(1.0 - damage * 0.0035, 0.62, 1.0)


## Apply damage consequences: rebuild the crumpled mesh only on coarse damage
## buckets, and repair the lights when the car is clean again.
func _refresh_damage_state(force: bool = false) -> void:
	_refresh_body_damage(force)
	if headlights_on:
		set_headlights(true)


func _refresh_body_damage(force: bool = false) -> void:
	var bucket: int = clampi(int(floor(damage / DAMAGE_BUCKET)), 0, 8)
	if force:
		_pending_damage_bucket = -1
		_damage_bucket = bucket
		if _body_instance != null and is_instance_valid(_body_instance):
			_body_instance.mesh = CarMesh.build_body(paint_color, damage, paint_style)
			refresh_wet_paint()
		return
	if bucket == _damage_bucket and _pending_damage_bucket < 0:
		return
	# Defer: a hard crash can cross several damage buckets in a burst, and
	# rebuilding the lofted body mesh synchronously in that moment caused
	# a sharp FPS dip on iPad. Coalesce into one rebuild just after.
	_pending_damage_bucket = bucket
	_damage_rebuild_t = 0.22


func _update_damage_rebuild(delta: float) -> void:
	if _pending_damage_bucket < 0:
		return
	_damage_rebuild_t -= delta
	if _damage_rebuild_t > 0.0:
		return
	_damage_bucket = _pending_damage_bucket
	_pending_damage_bucket = -1
	if _body_instance != null and is_instance_valid(_body_instance):
		_body_instance.mesh = CarMesh.build_body(paint_color, damage, paint_style)
		refresh_wet_paint()


func _steering_pull() -> float:
	if damage < 30.0:
		return 0.0
	var severity: float = clampf((damage - 30.0) / 70.0, 0.0, 1.0)
	return 0.055 * severity


# ---------------------------------------------------------------------------
# Driver door (right-hand drive, so the door is on the +X side) and repaint
# ---------------------------------------------------------------------------

func _build_door() -> void:
	if _door_pivot != null and is_instance_valid(_door_pivot):
		_door_pivot.queue_free()
	if _door_cavity != null and is_instance_valid(_door_cavity):
		_door_cavity.queue_free()
	_door_pivot = Node3D.new()
	_door_pivot.name = "DriverDoor"
	_door_pivot.position = Vector3(0.965, 0.0, -0.80)
	add_child(_door_pivot)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(0.05, 0.78, 0.92), Vector3(0.0, 0.58, 0.46), paint_color)
	kit.box(Vector3(0.035, 0.36, 0.78), Vector3(0.012, 1.13, 0.45), Color(0.10, 0.14, 0.19))
	kit.box(Vector3(0.06, 0.05, 0.20), Vector3(0.033, 0.80, 0.74), Color(0.75, 0.76, 0.78))
	kit.commit(_door_pivot, 0.35, 0.25, true, "DoorMesh")
	var cavity_kit: MeshKit = MeshKit.new()
	cavity_kit.box(Vector3(0.02, 0.62, 0.80), Vector3(0.0, 0.58, 0.46), Color(0.02, 0.02, 0.025))
	_door_cavity = cavity_kit.commit(self, 0.9, 0.0, false, "DoorCavity")
	_door_cavity.position = Vector3(0.965, 0.0, -0.80)
	_door_cavity.visible = _door_open > 0.06
	_door_pivot.rotation.y = _door_open * 1.0


## Swing the driver door open and keep it open for `hold` seconds, then close.
func open_door(hold: float = 1.4) -> void:
	_door_hold = hold
	_door_target = 1.0


func close_door() -> void:
	_door_hold = 0.0
	_door_target = 0.0


func door_open_amount() -> float:
	return _door_open


func _update_door(delta: float) -> void:
	if _door_hold > 0.0:
		_door_hold = maxf(0.0, _door_hold - delta)
		if _door_hold <= 0.0:
			_door_target = 0.0
	_door_open = move_toward(_door_open, _door_target, delta / 0.28)
	if _door_pivot != null:
		_door_pivot.rotation.y = _door_open * 1.0
	if _door_cavity != null:
		_door_cavity.visible = _door_open > 0.06


## Wet-look paint: as the road wets, the clearcoat tightens and
## the colour deepens a touch, like rain beading on fresh wax.
func refresh_wet_paint() -> void:
	if _body_instance == null or not is_instance_valid(_body_instance) or _body_instance.mesh == null:
		return
	var pm: StandardMaterial3D = _body_instance.mesh.surface_get_material(0) as StandardMaterial3D
	if pm == null:
		return
	var w: float = clampf(road_wetness, 0.0, 1.0)
	var base_r: float = _paint_base_roughness()
	pm.roughness = lerpf(base_r, base_r * 0.25, w)
	pm.albedo_color = paint_color.darkened(0.18 * w)
	pm.clearcoat_roughness = lerpf(0.08, 0.03, w)


## Current paint roughness (-1 when unavailable) — for checks/tools.
func paint_roughness() -> float:
	if _body_instance == null or not is_instance_valid(_body_instance) or _body_instance.mesh == null:
		return -1.0
	var pm: StandardMaterial3D = _body_instance.mesh.surface_get_material(0) as StandardMaterial3D
	return pm.roughness if pm != null else -1.0


func set_paint(color: Color) -> void:
	paint_color = color
	damage = 0.0
	_refresh_damage_state(true)
	_build_door()


## Base (dry) paint roughness for the current style.
func _paint_base_roughness() -> float:
	match paint_style:
		1:
			return 0.08
		2:
			return 0.92
		3:
			return 0.18
	return 0.26


## Apply a paint finish: 0 Stock, 1 Chrome, 2 Matte, 3 Pearl.
func set_paint_style(style: int) -> void:
	paint_style = clampi(style, 0, 3)
	_refresh_damage_state(true)
	_build_door()
	refresh_wet_paint()


## Advance to the next paint finish (respray fun) and name it.
func cycle_paint_style() -> String:
	set_paint_style((paint_style + 1) % 4)
	return PAINT_STYLE_NAMES[paint_style]


const MOD_MAX_LEVEL: int = 3
const MOD_ENGINE_FACTORS: Array[float] = [1.0, 1.12, 1.25, 1.40]
const MOD_GRIP_FACTORS: Array[float] = [1.0, 1.10, 1.20, 1.32]
const MOD_ARMOR_FACTORS: Array[float] = [1.0, 0.85, 0.70, 0.55]
const MOD_ENGINE_PRICES: Array[int] = [600, 1200, 2400]
const MOD_GRIP_PRICES: Array[int] = [500, 1000, 2000]
const MOD_ARMOR_PRICES: Array[int] = [500, 1100, 2200]
const MOD_NEON_PRICES: Array[int] = [400, 800, 1200]
const NEON_COLORS: Array[Color] = [Color(0.20, 0.90, 1.00), Color(1.00, 0.25, 0.85), Color(1.00, 0.75, 0.25)]


func mod_level(kind: String) -> int:
	match kind:
		"engine":
			return mod_engine
		"grip":
			return mod_grip
		"armor":
			return mod_armor
		"neon":
			return mod_neon
	return 0


## Price of the next level of `kind`, or -1 when maxed/unknown.
func mod_price(kind: String) -> int:
	var lvl: int = mod_level(kind)
	if lvl < 0 or lvl >= MOD_MAX_LEVEL:
		return -1
	match kind:
		"engine":
			return MOD_ENGINE_PRICES[lvl]
		"grip":
			return MOD_GRIP_PRICES[lvl]
		"armor":
			return MOD_ARMOR_PRICES[lvl]
		"neon":
			return MOD_NEON_PRICES[lvl]
	return -1


## Current multiplier for `kind` (1.0 at level 0).
func mod_factor(kind: String) -> float:
	match kind:
		"engine":
			return MOD_ENGINE_FACTORS[clampi(mod_engine, 0, MOD_MAX_LEVEL)]
		"grip":
			return MOD_GRIP_FACTORS[clampi(mod_grip, 0, MOD_MAX_LEVEL)]
		"armor":
			return MOD_ARMOR_FACTORS[clampi(mod_armor, 0, MOD_MAX_LEVEL)]
	return 1.0


## Install the next level of `kind`. Returns false when maxed/unknown.
## Cash is the shop's business; this only changes the car.
func apply_mod(kind: String) -> bool:
	if mod_price(kind) < 0:
		return false
	match kind:
		"engine":
			mod_engine += 1
		"grip":
			mod_grip += 1
		"armor":
			mod_armor += 1
		"neon":
			mod_neon += 1
		_:
			return false
	_refresh_underglow()
	return true


func set_mods(engine: int, grip: int, armor: int, neon: int = 0) -> void:
	mod_engine = clampi(engine, 0, MOD_MAX_LEVEL)
	mod_grip = clampi(grip, 0, MOD_MAX_LEVEL)
	mod_armor = clampi(armor, 0, MOD_MAX_LEVEL)
	mod_neon = clampi(neon, 0, MOD_MAX_LEVEL)
	_refresh_underglow()


## Take over a stolen traffic / police car: same physics car, new paint and spot.
## Handling profiles: 0 sedan (Liam's car), 1 hatchback, 2 SUV/wagon,
## 3 ute, 4 police interceptor. Power / gearing / grip / steering.
func apply_handling_profile(profile: int) -> void:
	handling_power = 1.0
	handling_ratio = 1.0
	handling_grip = 1.0
	handling_steer = 1.0
	match profile:
		1:
			handling_power = 0.95
			handling_ratio = 0.94
			handling_grip = 1.05
			handling_steer = 1.08
		2:
			handling_power = 0.93
			handling_ratio = 1.07
			handling_grip = 0.96
			handling_steer = 0.92
		3:
			handling_power = 1.03
			handling_grip = 0.90
			handling_steer = 0.95
		4:
			handling_power = 1.18
			handling_ratio = 0.94
			handling_grip = 1.08
			handling_steer = 1.05


func adopt_stolen(spawn_t: Transform3D, new_paint: Color, profile: int = 0) -> void:
	paint_color = new_paint
	_spawn = spawn_t
	respawn()
	apply_handling_profile(profile)
	global_transform = spawn_t
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO


## True when the car is broken in the water and needs to be towed back.
func needs_tow() -> bool:
	if flooded:
		return true
	return WorldData.is_water(Vector2(global_position.x, global_position.z))


func set_driver_inside(inside: bool) -> void:
	driver_inside = inside
	if not inside:
		throttle = 0.0
		brake_input = 0.0
		steer_input = 0.0
		handbrake = true
		touch_throttle = 0.0
		touch_brake = 0.0
		touch_steer_left = 0.0
		touch_steer_right = 0.0
		touch_handbrake = false


func _read_input(delta: float) -> void:
	if not driver_inside:
		throttle = 0.0
		brake_input = 0.0
		steer_input = 0.0
		handbrake = true
		_steer_angle = move_toward(_steer_angle, 0.0, 4.0 * delta)
		return
	if flooded:
		# Flooded engine: pedals still steer and brake, but there is no power.
		throttle = 0.0
		brake_input = maxf(Input.get_action_strength("brake"), touch_brake)
		steer_input = clampf(
			Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
			+ touch_steer_left - touch_steer_right, -1.0, 1.0)
		handbrake = true
		var v_fwd: float = linear_velocity.dot(-global_transform.basis.z)
		var v_max: float = clampf(
			atan(WHEELBASE * STEER_LATERAL_REF / maxf(absf(v_fwd) * absf(v_fwd), 9.0)),
			0.06, MAX_STEER * handling_steer)
		_steer_angle = move_toward(_steer_angle, v_max * steer_input, 3.0 * delta)
		return
	throttle = maxf(Input.get_action_strength("accelerate"), touch_throttle)
	brake_input = maxf(Input.get_action_strength("brake"), touch_brake)
	steer_input = clampf(
		Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")
		+ touch_steer_left - touch_steer_right, -1.0, 1.0)
	handbrake = Input.is_action_pressed("handbrake") or touch_handbrake
	_horn_cd = maxf(0.0, _horn_cd - delta)
	if _horn_cd <= 0.0 and Input.is_physical_key_pressed(KEY_G):
		_try_horn()

	var forward_speed: float = linear_velocity.dot(-global_transform.basis.z)
	var speed_abs: float = absf(forward_speed)
	# Bicycle-model steering limit: full lock when parking, only a few degrees
	# at highway speed so the tyres sit near their peak slip angle.
	var max_steer: float = clampf(
		atan(WHEELBASE * STEER_LATERAL_REF / maxf(speed_abs * speed_abs, 9.0)),
		0.06, MAX_STEER * handling_steer)
	# Ease the wheel toward the target instead of snapping to full lock, and
	# let it self-centre a little faster when the stick is released.
	var steer_rate: float = lerpf(STEER_RATE_LOW, STEER_RATE_HIGH, clampf(speed_abs / 38.0, 0.0, 1.0))
	if absf(steer_input) < 0.08:
		steer_rate *= STEER_CENTRE_BOOST
	var pull: float = _steering_pull() * clampf(speed_abs / 12.0, 0.0, 1.0)
	var target_steer: float = clampf(max_steer * steer_input + pull, -max_steer, max_steer)
	_steer_angle = lerpf(_steer_angle, target_steer, 1.0 - exp(-steer_rate * delta))


func _update_drivetrain(delta: float) -> void:
	_shift_timer = maxf(0.0, _shift_timer - delta)
	_manual_timer = maxf(0.0, _manual_timer - delta)
	if flooded:
		gear = 1
		rpm = lerpf(rpm, 0.0, 1.0 - exp(-delta * 3.0))
		_axle_torque = 0.0
		braking = false
		if _brake_material != null:
			_brake_material.emission_energy_multiplier = 0.0
		if _reverse_material != null:
			_reverse_material.emission_energy_multiplier = 0.0
		return

	var forward: Vector3 = -global_transform.basis.z
	var forward_speed: float = linear_velocity.dot(forward)

	# Automatic reverse: brake pedal from a standstill selects R. Never select
	# R while the car is still rolling backwards (a hill or a roll-back on the
	# brakes): there the brake slows the roll instead of driving backwards.
	if gear >= 1:
		if brake_input > 0.5 and throttle < 0.1 and absf(forward_speed) < 0.15 and _shift_timer <= 0.0:
			gear = -1
			_shift_timer = 0.35
			_manual_timer = 0.0
	elif gear == -1:
		if throttle > 0.2 and brake_input < 0.1 and _shift_timer <= 0.0:
			# Accelerate while rolling backwards: leave reverse at once. First
			# gear then brakes the backward roll and pulls the car forward.
			gear = 1
			_shift_timer = 0.0 if forward_speed < -0.4 else 0.30
			_manual_timer = 0.0

	# Manual override: Q/E or D-pad left/right. The automatic returns after a few seconds.
	if gear >= 1 and _shift_timer <= 0.0:
		if Input.is_action_just_pressed("shift_down") and gear > 1:
			gear -= 1
			_shift_timer = SHIFT_DOWN_TIME
			_manual_timer = 3.0
		elif Input.is_action_just_pressed("shift_up") and gear < GEAR_RATIOS.size():
			gear += 1
			_shift_timer = SHIFT_UP_TIME
			_manual_timer = 3.0

	var ratio: float = _current_ratio()
	var driven_omega: float = 0.5 * (absf(_wheel_omega[2]) + absf(_wheel_omega[3]))
	var wheel_rpm: float = driven_omega * 60.0 / TAU
	var road_wheel_rpm: float = absf(forward_speed) / WHEEL_RADIUS * 60.0 / TAU
	var road_rpm: float = road_wheel_rpm * absf(ratio) * FINAL_DRIVE

	var pedal: float = brake_input if gear == -1 else throttle
	var target_rpm: float = maxf(wheel_rpm * absf(ratio) * FINAL_DRIVE, IDLE_RPM + pedal * CONVERTER_STALL)
	if _shift_timer > 0.0:
		target_rpm = maxf(target_rpm, IDLE_RPM + 150.0)
	target_rpm = clampf(target_rpm, IDLE_RPM, REDLINE_RPM + 120.0)
	rpm = lerpf(rpm, target_rpm, 1.0 - exp(-delta * 16.0))

	# Automatic shift schedule from road speed and pedal position.
	if gear >= 1 and _manual_timer <= 0.0 and _shift_timer <= 0.0:
		var chosen: int = auto_shift(gear, clampf(throttle, 0.0, 1.0), road_wheel_rpm, rpm)
		if chosen != gear:
			gear = chosen
			_shift_timer = _auto_shift_time
			_exhaust_timer = 0.0  # pop a puff on the shift point (handled in _update_exhaust)

	var limiter: float = clampf((REDLINE_RPM + 40.0 - rpm) / 160.0, 0.0, 1.0)
	_axle_torque = 0.0
	if gear == -1:
		if _shift_timer <= 0.0:
			var reverse_torque: float = PEAK_TORQUE * _torque_curve(rpm) * brake_input * limiter * handling_power * mod_factor("engine")
			_axle_torque = -reverse_torque * REVERSE_RATIO * FINAL_DRIVE * DRIVETRAIN_EFFICIENCY
	else:
		var engine_torque: float = PEAK_TORQUE * _torque_curve(rpm) * throttle * limiter
		# Traction control trims engine torque when the rear tyres overspeed.
		engine_torque *= 1.0 - clampf(_tcs_cut, 0.0, 0.95)
		engine_torque *= power_factor()
		engine_torque *= handling_power * mod_factor("engine")
		_axle_torque = engine_torque * ratio * FINAL_DRIVE * DRIVETRAIN_EFFICIENCY
		if _shift_timer > 0.0:
			_axle_torque = 0.0
		elif throttle < 0.05 and forward_speed > 0.5:
			# Engine braking on a trailing throttle.
			var engine_brake: float = ENGINE_BRAKE_TORQUE * (0.35 + 0.65 * rpm / REDLINE_RPM)
			_axle_torque -= engine_brake * ratio * FINAL_DRIVE * DRIVETRAIN_EFFICIENCY
		# Torque-converter creep at idle in drive.
		if driver_inside and throttle < 0.03 and brake_input < 0.03 and forward_speed >= -0.2:
			var creep: float = clampf(1.0 - forward_speed / 1.0, 0.0, 1.0)
			_axle_torque += CREEP_TORQUE * creep * ratio * FINAL_DRIVE * DRIVETRAIN_EFFICIENCY

	# Brake lights also show when the accelerator is used to stop a backward roll.
	braking = (gear >= 1 and brake_input > 0.05) or (throttle > 0.05 and forward_speed < -0.3)
	_update_lamps(delta)


## Brake flare (fast attack, lazy release), reverse lamp, headlight
## ground pool and the amber indicators: steering blinks one side, a
## parked car with the handbrake set blinks both.
## Headlight beam strength: a faint cone that reads stronger in the wet.
func _beam_alpha(on: bool, wet: float) -> float:
	if not on:
		return 0.0
	return 0.045 + 0.11 * clampf(wet, 0.0, 1.0)


func _update_lamps(delta: float) -> void:
	var brake_target: float = 5.5 if braking else 0.0
	var rate: float = 26.0 if braking else 7.0
	_brake_level = move_toward(_brake_level, brake_target, rate * delta)
	if _brake_material != null:
		_brake_material.emission_energy_multiplier = _brake_level
	if _brake_pool_mat != null:
		var bpc: Color = _brake_pool_mat.albedo_color
		bpc.a = _brake_level * 0.055
		_brake_pool_mat.albedo_color = bpc
	if _reverse_material != null:
		_reverse_material.emission_energy_multiplier = 2.6 if gear == -1 else 0.0
	if _pool_mat != null:
		var pc: Color = _pool_mat.albedo_color
		pc.a = move_toward(pc.a, 0.30 if headlights_on else 0.0, delta * 2.5)
		_pool_mat.albedo_color = pc
	if _beam_mat != null:
		var bc3: Color = _beam_mat.albedo_color
		bc3.a = move_toward(bc3.a, _beam_alpha(headlights_on, road_wetness), delta * 3.0)
		_beam_mat.albedo_color = bc3
	var beams_on: bool = _beam_mat != null and _beam_mat.albedo_color.a > 0.004
	if _beam_left != null:
		_beam_left.visible = beams_on
	if _beam_right != null:
		_beam_right.visible = beams_on
	_ind_t += delta
	var blink_on: bool = fmod(_ind_t * 1.5, 1.0) < 0.55
	var left_on: bool = false
	var right_on: bool = false
	if steer_input < -0.55:
		left_on = blink_on
	elif steer_input > 0.55:
		right_on = blink_on
	if _hazard_t > 0.0:
		_hazard_t = maxf(0.0, _hazard_t - delta)
		left_on = blink_on
		right_on = blink_on
	elif handbrake and absf(speed_mps) < 0.4:
		left_on = blink_on
		right_on = blink_on
	if _ind_left_mat != null:
		_ind_left_mat.emission_energy_multiplier = 2.6 if left_on else 0.0
	if _ind_right_mat != null:
		_ind_right_mat.emission_energy_multiplier = 2.6 if right_on else 0.0
	if _body_instance != null and is_instance_valid(_body_instance):
		if damage > 35.0 and not _lamp_broken:
			_lamp_broken = true
			_cracked_mat = StandardMaterial3D.new()
			_cracked_mat.albedo_color = Color(0.15, 0.16, 0.17, 0.88)
			_cracked_mat.metallic = 0.05
			_cracked_mat.roughness = 0.3
			_cracked_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_cracked_mat.emission_enabled = true
			_cracked_mat.emission = Color(1.0, 0.92, 0.72)
			_cracked_mat.emission_energy_multiplier = 0.0
			_body_instance.set_surface_override_material(4, _cracked_mat)
		elif damage <= 35.0 and _lamp_broken:
			_lamp_broken = false
			_body_instance.set_surface_override_material(4, null)
	if _lamp_broken and _cracked_mat != null:
		var flick: float = 0.0
		if headlights_on:
			flick = 1.4 if sin(_ind_t * 23.0) * sin(_ind_t * 7.7) > 0.25 else 0.15
		_cracked_mat.emission_energy_multiplier = flick


## Next gear for the automatic from the pedal, road speed and engine rpm, or
## the gear it is in when no shift is wanted. `_auto_shift_time` is set to the
## torque-cut time of the shift. Pure, so the self-test can check the shift
## points without driving.
func auto_shift(gear_in: int, pedal: float, road_wheel_rpm: float, engine_rpm: float) -> int:
	_auto_shift_time = 0.0
	if gear_in < 1:
		return gear_in
	var ratio: float = GEAR_RATIOS[clampi(gear_in - 1, 0, GEAR_RATIOS.size() - 1)]
	var road_rpm: float = road_wheel_rpm * ratio * FINAL_DRIVE
	var up_rpm: float = lerpf(UPSHIFT_LOW_RPM, UPSHIFT_HIGH_RPM, pedal)
	var down_rpm: float = lerpf(1400.0, 3000.0, pedal)
	var next_road_rpm: float = 0.0
	if gear_in < GEAR_RATIOS.size():
		next_road_rpm = road_wheel_rpm * GEAR_RATIOS[gear_in] * FINAL_DRIVE
	var want_up: bool = road_rpm > up_rpm or (engine_rpm > REDLINE_RPM - 100.0 and road_rpm > up_rpm * 0.85)
	if want_up and gear_in < GEAR_RATIOS.size() and next_road_rpm > 1500.0:
		_auto_shift_time = SHIFT_UP_TIME
		return gear_in + 1
	var kick_gear: int = kickdown_target_gear(gear_in, pedal, road_wheel_rpm)
	if kick_gear < gear_in:
		# One torque cut covers the whole jump, a little longer for each
		# extra gear dropped.
		_auto_shift_time = KICKDOWN_TIME + 0.05 * float(gear_in - kick_gear - 1)
		return kick_gear
	if gear_in > 1 and road_rpm < down_rpm:
		var lower_ratio: float = GEAR_RATIOS[gear_in - 2]
		if road_wheel_rpm * lower_ratio * FINAL_DRIVE < REDLINE_RPM - 400.0:
			_auto_shift_time = SHIFT_DOWN_TIME
			return gear_in - 1
	return gear_in


## Gear the automatic should kick down to for this pedal and road speed, or
## `current_gear` when no downshift is wanted. The pedal must be pressed past
## KICKDOWN_PEDAL while the engine sits below its power band. The answer is the
## lowest gear whose rpm stays under KICKDOWN_CEILING_RPM, well below the
## redline and at least KICKDOWN_MARGIN_RPM under the upshift rpm for this
## pedal, so a kickdown never fights a fresh upshift.
func kickdown_target_gear(current_gear: int, pedal: float, road_wheel_rpm: float) -> int:
	if pedal < KICKDOWN_PEDAL or current_gear <= 1:
		return current_gear
	var gear_rpm: float = road_wheel_rpm * GEAR_RATIOS[current_gear - 1] * FINAL_DRIVE
	if gear_rpm >= 4400.0:
		return current_gear
	var up_rpm: float = lerpf(UPSHIFT_LOW_RPM, UPSHIFT_HIGH_RPM, clampf(pedal, 0.0, 1.0))
	var limit: float = minf(KICKDOWN_CEILING_RPM, up_rpm - KICKDOWN_MARGIN_RPM)
	var target: int = current_gear
	while target > 1:
		var lower_rpm: float = road_wheel_rpm * GEAR_RATIOS[target - 2] * FINAL_DRIVE
		if lower_rpm > limit or lower_rpm > REDLINE_RPM - 700.0:
			break
		target -= 1
	return target


func _current_ratio() -> float:
	if gear == -1:
		return -REVERSE_RATIO * handling_ratio
	return GEAR_RATIOS[clampi(gear - 1, 0, GEAR_RATIOS.size() - 1)] * handling_ratio


func _torque_curve(rpm_value: float) -> float:
	var x: float = clampf(rpm_value / REDLINE_RPM, 0.0, 1.1)
	var rise: float = smoothstep(0.08, 0.42, x)
	var torque: float = lerpf(0.66, 1.0, rise)
	var fall: float = 1.0 - 0.16 * smoothstep(0.70, 1.0, x)
	return clampf(torque * fall, 0.3, 1.0)


func _update_suspension(delta: float) -> void:
	var up: Vector3 = global_transform.basis.y
	for i in range(4):
		_prev_compression[i] = _compression[i]
		var hp: Vector3 = global_transform * WHEEL_LOCAL[i]
		var target_ground: float = WorldData.driving_surface_height(Vector2(hp.x, hp.z))
		# A kerb or footpath is a step in the ground height. Easing the wheel's
		# ground height over a few physics frames turns that step into a short
		# ramp, so the suspension absorbs it instead of catapulting the car.
		if not _ground_ready:
			_ground_y[i] = target_ground
		else:
			var gy: float = _ground_y[i]
			if target_ground > gy:
				gy = minf(target_ground, gy + GROUND_RISE_RATE * delta)
			else:
				gy = maxf(target_ground, gy - GROUND_FALL_RATE * delta)
			_ground_y[i] = gy
		var ground_y: float = _ground_y[i]
		var needed: float = (hp.y - ground_y - WHEEL_RADIUS) / maxf(up.y, 0.3)
		var spring_len: float = clampf(needed, REST_LENGTH - TRAVEL, REST_LENGTH + TRAVEL)
		var touching: bool = needed <= REST_LENGTH + TRAVEL
		_touching[i] = touching
		var compression: float = maxf(0.0, REST_LENGTH - spring_len)
		_compression[i] = compression
		var rate: float = (compression - _prev_compression[i]) / maxf(delta, 0.0001)
		var force: float = SPRING * compression
		if compression > BUMP_STOP_START:
			force += BUMP_STOP_RATE * (compression - BUMP_STOP_START)
		if touching:
			force += (DAMPER_BUMP if rate > 0.0 else DAMPER_REBOUND) * rate
		_spring_force[i] = clampf(force, 0.0, MAX_SPRING_FORCE)
		var contact: Vector3 = hp - up * (spring_len + WHEEL_RADIUS)
		_contact_offset[i] = contact - global_position

	# Anti-roll bars front and rear.
	for axle in range(2):
		var a: int = axle * 2
		var b: int = a + 1
		var stiffness: float = ANTI_ROLL_FRONT if axle == 0 else ANTI_ROLL_REAR
		var arb: float = clampf((_compression[a] - _compression[b]) * stiffness, -14000.0, 14000.0)
		_arb_force[a] = arb
		_arb_force[b] = -arb

	for i in range(4):
		var offset: Vector3 = _contact_offset[i]
		if _touching[i] and up.y > 0.25:
			apply_force(up * _spring_force[i], offset)
			_wheel_load[i] = maxf(0.0, _spring_force[i] + _arb_force[i])
		else:
			_wheel_load[i] = 0.0
		if up.y > 0.25:
			apply_force(up * _arb_force[i], offset)
	_ground_ready = true


## Keeps crashes realistic. Roll rate is damped (more when airborne or up on
## two wheels), and a tilted car is eased back onto its wheels by a righting
## torque, like a real low centre of mass. A car that is almost upside down is
## left alone and respawns as before.
func _update_stability(delta: float) -> void:
	var b: Basis = global_transform.basis
	var up: Vector3 = b.y
	var grounded: int = 0
	for i in range(4):
		if _touching[i]:
			grounded += 1
	var fwd_axis: Vector3 = b.z
	var roll_rate: float = angular_velocity.dot(fwd_axis)
	var roll_damp: float = ROLL_DAMP_GROUND if grounded >= 2 else ROLL_DAMP_AIR
	if up.y < 0.86:
		roll_damp = maxf(roll_damp, ROLL_DAMP_TILT)
	angular_velocity -= fwd_axis * roll_rate * clampf(roll_damp * delta, 0.0, 1.0)
	if up.y < 0.985 and up.y > 0.2:
		var tilt_axis: Vector3 = up.cross(Vector3.UP)
		var accel: float = RIGHTING_GROUND if grounded >= 2 else RIGHTING_AIR
		var planar_speed: float = Vector2(linear_velocity.x, linear_velocity.z).length()
		if planar_speed < 5.0:
			accel *= 1.6
		angular_velocity += tilt_axis * (accel * delta)

func _update_tyres(delta: float) -> void:
	var up: Vector3 = global_transform.basis.y
	var forward_axis: Vector3 = -global_transform.basis.z
	var steer_fl: float = _steer_angle
	var steer_fr: float = _steer_angle
	if absf(_steer_angle) > 0.0005:
		var radius: float = WHEELBASE / tan(minf(absf(_steer_angle), 1.2))
		var inner: float = atan(WHEELBASE / maxf(radius - TRACK_FRONT * 0.5, 0.45))
		var outer: float = atan(WHEELBASE / (radius + TRACK_FRONT * 0.5))
		if _steer_angle > 0.0:
			steer_fl = inner
			steer_fr = outer
		else:
			steer_fl = -outer
			steer_fr = -inner

	var ratio: float = _current_ratio()
	var reflected_inertia: float = ENGINE_INERTIA * ratio * ratio * FINAL_DRIVE * FINAL_DRIVE * DRIVETRAIN_EFFICIENCY * 0.5
	var wet: float = clampf(road_wetness, 0.0, 1.0)
	var any_abs: bool = false
	var max_slip: float = 0.0
	var max_spin: float = 0.0
	var rear_kappa: float = -2.0

	for i in range(4):
		var offset: Vector3 = _contact_offset[i]
		var wheel_angle: float = steer_fl if i == 0 else (steer_fr if i == 1 else 0.0)
		var wheel_forward: Vector3 = forward_axis.rotated(up, wheel_angle).normalized()
		var wheel_right: Vector3 = wheel_forward.cross(up).normalized()
		var velocity: Vector3 = linear_velocity + angular_velocity.cross(offset)
		var v_long: float = velocity.dot(wheel_forward)
		var v_lat: float = velocity.dot(wheel_right)
		var load: float = _wheel_load[i]
		var touching: bool = _touching[i] and load > 5.0
		var t_drive: float = _axle_torque * 0.5 if i >= 2 else 0.0
		var inertia: float = WHEEL_INERTIA + (reflected_inertia if i >= 2 else 0.0)
		var omega_old: float = _wheel_omega[i]

		var service_brake: float = 0.0
		if gear >= 1 and brake_input > 0.01:
			service_brake = (FRONT_BRAKE_TORQUE if i < 2 else REAR_BRAKE_TORQUE) * brake_input
		var park_brake: float = HANDBRAKE_TORQUE if (handbrake and i >= 2) else 0.0

		var contact_x: float = global_position.x + offset.x
		var contact_z: float = global_position.z + offset.z
		if not touching:
			_wheel_omega[i] = move_toward(omega_old + (t_drive / inertia) * delta, 0.0, (park_brake / inertia) * delta)
			_wheel_spin[i] += _wheel_omega[i] * delta
			continue

		var surface: Dictionary = WorldData.surface_at(Vector2(contact_x, contact_z))
		var label: String = String(surface.get("label", "asphalt"))
		var loose: bool = label == "grass" or label == "gravel"
		var sealed: bool = not loose
		var mu: float = float(surface.get("grip", 0.98)) * TYRE_GRIP * handling_grip * mod_factor("grip")
		var wet_grip: float = lerpf(1.0, 0.86, wet)
		if sealed:
			# Aquaplaning: standing water costs grip at high speed.
			wet_grip *= 1.0 - 0.10 * wet * smoothstep(22.0, 46.0, absf(v_long))
		mu *= wet_grip
		mu *= clampf(1.0 - LOAD_SENSITIVITY * (load / _nominal_load - 1.0), 0.80, 1.12)

		var lat_peak: float = LAT_PEAK
		var long_peak: float = LONG_PEAK
		var slide: float = SLIDE_RATIO
		var crr: float = 0.012
		if label == "grass":
			lat_peak = LOOSE_LAT_PEAK
			long_peak = LOOSE_LONG_PEAK
			slide = LOOSE_SLIDE_RATIO
			crr = 0.068
		elif label == "gravel":
			lat_peak = LOOSE_LAT_PEAK
			long_peak = LOOSE_LONG_PEAK
			slide = LOOSE_SLIDE_RATIO
			crr = 0.040
		elif label == "kerb":
			# Concrete kerb stone: less grip and more drag than smooth asphalt.
			crr = 0.030
			if wet > 0.01:
				lat_peak = lerpf(LAT_PEAK, WET_LAT_PEAK, wet)
				long_peak = lerpf(LONG_PEAK, WET_LONG_PEAK, wet)
				slide = lerpf(SLIDE_RATIO, WET_SLIDE_RATIO, wet)
		elif wet > 0.01:
			lat_peak = lerpf(LAT_PEAK, WET_LAT_PEAK, wet)
			long_peak = lerpf(LONG_PEAK, WET_LONG_PEAK, wet)
			slide = lerpf(SLIDE_RATIO, WET_SLIDE_RATIO, wet)

		var v_ref: float = maxf(absf(v_long), LOW_SPEED_REF)
		var kappa_old: float = clampf((omega_old * WHEEL_RADIUS - v_long) / v_ref, -2.0, 2.0)
		if service_brake > 0.01 and absf(v_long) > 3.0 and gear >= 1:
			if kappa_old < -long_peak * 1.5:
				_abs_level[i] = maxf(0.12, _abs_level[i] - delta * 9.0)
				any_abs = true
			elif kappa_old > -long_peak * 0.75:
				_abs_level[i] = minf(1.0, _abs_level[i] + delta * 3.0)
			else:
				any_abs = true
		else:
			_abs_level[i] = minf(1.0, _abs_level[i] + delta * 6.0)
		var t_brake: float = service_brake * _abs_level[i] + park_brake

		# Implicit Newton solve for wheel speed with the tyre reaction torque.
		var omega_n: float = omega_old
		for _iteration in range(3):
			var kappa_iter: float = clampf((omega_n * WHEEL_RADIUS - v_long) / v_ref, -2.0, 2.0)
			var curve_iter: float = _tyre_curve(kappa_iter, long_peak, slide)
			var deriv_iter: float = _tyre_curve_derivative(kappa_iter, long_peak, slide)
			var fx_iter: float = load * mu * curve_iter
			var tanh_v: float = tanh(omega_n / BRAKE_BLEND)
			var residual: float = inertia * (omega_n - omega_old) / delta + t_brake * tanh_v - t_drive + fx_iter * WHEEL_RADIUS
			var denom: float = inertia / delta + t_brake * (1.0 - tanh_v * tanh_v) / BRAKE_BLEND \
				+ WHEEL_RADIUS * WHEEL_RADIUS * load * mu * deriv_iter / v_ref
			omega_n -= residual / maxf(denom, inertia / delta * 0.25)
		omega_n = clampf(omega_n, -400.0, 400.0)
		_wheel_omega[i] = omega_n

		var kappa: float = clampf((omega_n * WHEEL_RADIUS - v_long) / v_ref, -2.0, 2.0)
		var fx_raw: float = load * mu * _tyre_curve(kappa, long_peak, slide)
		var slip_angle: float = atan2(v_lat, v_ref)
		var fy_raw: float = -load * mu * _tyre_curve(slip_angle, lat_peak, slide)
		var raw_mag: float = sqrt(fx_raw * fx_raw + fy_raw * fy_raw)
		var grip_limit: float = load * mu
		if raw_mag > grip_limit and raw_mag > 0.0001:
			var scale: float = grip_limit / raw_mag
			fx_raw *= scale
			fy_raw *= scale

		var rolling: float = clampf(v_long / 0.6, -1.0, 1.0) * crr * load
		apply_force(wheel_forward * fx_raw + wheel_right * fy_raw, offset)
		apply_force(wheel_forward * (-rolling), offset)
		_wheel_spin[i] += omega_n * delta

		var lat_severity: float = clampf((absf(slip_angle) - lat_peak) / 0.22, 0.0, 1.0)
		var long_severity: float = clampf((absf(kappa) - long_peak) / 0.55, 0.0, 1.0)
		var severity: float = clampf(maxf(lat_severity, long_severity * 0.9), 0.0, 1.0) \
			* clampf(absf(v_long) / 3.0, 0.0, 1.0)
		max_slip = maxf(max_slip, severity)
		if i >= 2:
			rear_kappa = maxf(rear_kappa, kappa)
			if kappa > 0.0:
				max_spin = maxf(max_spin, clampf((kappa - long_peak) / 0.40, 0.0, 1.0))

	slip_amount = maxf(slip_amount * 0.88, max_slip)
	wheelspin = maxf(wheelspin * 0.85, max_spin)
	abs_active = any_abs
	var tcs_target: float = 0.0
	if gear >= 1 and throttle > 0.05 and rear_kappa > LONG_PEAK + 0.045:
		tcs_target = clampf((rear_kappa - LONG_PEAK - 0.045) / 0.24, 0.0, 1.0)
	if tcs_target > _tcs_cut:
		_tcs_cut = move_toward(_tcs_cut, tcs_target, delta * 10.0)
	else:
		_tcs_cut = move_toward(_tcs_cut, tcs_target, delta * 4.0)


func _update_aero() -> void:
	var speed_sq: float = linear_velocity.length_squared()
	if speed_sq > 0.01:
		apply_central_force(-linear_velocity.normalized() * speed_sq * DRAG_COEFF)
	var forward_speed: float = linear_velocity.dot(-global_transform.basis.z)
	var speed_norm: float = clampf(absf(forward_speed) / 60.0, 0.0, 1.0)
	apply_central_force(-global_transform.basis.y * speed_norm * speed_norm * DOWNFORCE_COEFF * 3600.0)
	# Mild high-speed lateral damping keeps fast lane changes settled while
	# leaving low-speed turn-in and handbrake drifts untouched.
	var lateral_speed: float = linear_velocity.dot(global_transform.basis.x)
	if absf(lateral_speed) > 0.15 and absf(forward_speed) > 16.0:
		var lateral_damp: float = clampf((absf(forward_speed) - 16.0) / 18.0, 0.0, 1.0)
		apply_central_force(-global_transform.basis.x * lateral_speed * lateral_damp * 140.0)


static func _tyre_curve(slip: float, peak: float, slide: float) -> float:
	var x: float = absf(slip)
	if x < 0.00001:
		return 0.0
	var shape: float = 0.0
	if x <= peak:
		shape = sin((x / peak) * PI * 0.5)
	else:
		var t: float = clampf((x - peak) / (peak * 4.0), 0.0, 1.0)
		var smooth: float = t * t * (3.0 - 2.0 * t)
		shape = lerpf(1.0, slide, smooth)
	return signf(slip) * shape


static func _tyre_curve_derivative(slip: float, peak: float, slide: float) -> float:
	var x: float = absf(slip)
	if x < 0.00001:
		return (PI * 0.5) / peak
	if x <= peak:
		return cos((x / peak) * PI * 0.5) * (PI * 0.5) / peak
	var t: float = clampf((x - peak) / (peak * 4.0), 0.0, 1.0)
	var smooth_deriv: float = 6.0 * t * (1.0 - t)
	return -(1.0 - slide) * smooth_deriv / (peak * 4.0)


func _update_wheel_visuals() -> void:
	for i in range(4):
		var pivot: Node3D = _wheel_pivots[i]
		var spring_len: float = clampf(REST_LENGTH - _compression[i], REST_LENGTH - TRAVEL, REST_LENGTH + TRAVEL)
		pivot.position = WHEEL_LOCAL[i] - Vector3(0.0, spring_len, 0.0)
		if i < 2:
			var wheel_angle: float = _steer_angle
			if absf(_steer_angle) > 0.0005 and i == 0:
				wheel_angle = _steer_angle * 1.12
			elif absf(_steer_angle) > 0.0005 and i == 1:
				wheel_angle = _steer_angle * 0.88
			pivot.rotation.y = wheel_angle
		var spin: Node3D = _wheel_spins[i]
		# Positive wheel speed rolls the car toward -Z, which is a negative X rotation.
		spin.rotation.x = -_wheel_spin[i]
		var squash: float = clampf((damage - 65.0) / 35.0, 0.0, 1.0) * 0.18
		spin.scale = Vector3(1.0, 1.0 - squash, 1.0)


func set_headlights(enabled: bool) -> void:
	headlights_on = enabled
	var dim: float = lerpf(1.0, 0.45, clampf((damage - 35.0) / 65.0, 0.0, 1.0))
	for i in range(_headlights.size()):
		var light: SpotLight3D = _headlights[i]
		var broken: bool = damage >= LIGHT_DAMAGE and i == 0
		light.visible = enabled and not broken
		light.light_energy = 6.5 * dim
	if _headlight_pool != null and is_instance_valid(_headlight_pool):
		_headlight_pool.visible = enabled
	for beam: Node3D in _beam_pivots:
		beam.visible = enabled


func toggle_headlights() -> void:
	set_headlights(not headlights_on)


func reset_to_road() -> void:
	var from2: Vector2 = Vector2(global_position.x, global_position.z)
	var candidates: Array[Transform3D] = []
	var hit: Dictionary = WorldData.nearest_road(from2, 400.0)
	if not hit.is_empty():
		var road: RoadData = hit["road"] as RoadData
		var base_offset: float = float(hit["offset"])
		for along: float in [0.0, 16.0, -16.0, 34.0, -34.0]:
			var off: float = clampf(base_offset + along, 0.0, road.length)
			var point: Vector2 = road.point_at_offset(off)
			var dir: Vector2 = road.direction_at_offset(off)
			candidates.append(Transform3D(
				Basis(Vector3.UP, atan2(-dir.x, -dir.y)),
				Vector3(point.x, WorldData.driving_surface_height(point) + 0.12, point.y)))
	candidates.append(WorldData.spawn_transform())
	for cand: Transform3D in candidates:
		if _clearance_at(cand) > -0.05 and not _placement_blocked(cand):
			_spawn = cand
			respawn()
			return
	_spawn = candidates[candidates.size() - 1]
	respawn()


# ---------------------------------------------------------------------------
# Lightweight crash, damage and tyre effects (capped; no particle systems)
# ---------------------------------------------------------------------------

func _build_fx() -> void:
	_fx_spark_mat = _fx_material(Color(1.0, 0.72, 0.25), 1.0)
	_fx_smoke_mat = _fx_material(Color(0.62, 0.63, 0.64), 0.42)
	_fx_dust_mat = _fx_material(Color(0.55, 0.48, 0.36), 0.38)
	if _steam_mat == null:
		_steam_mat = _fx_material(Color(0.90, 0.95, 1.0), 0.5)
	_fx_engine_mat = _fx_material(Color(0.20, 0.20, 0.21), 0.52)
	# Neon underglow kit (mod shop): an additive ground-hugging quad,
	# parked in world space by _update_underglow. Hidden until fitted.
	_underglow_mat = StandardMaterial3D.new()
	_underglow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_underglow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_underglow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_underglow_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_underglow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_underglow_mat.albedo_color = Color(0.20, 0.90, 1.00, 0.35)
	_underglow = MeshInstance3D.new()
	var ugm := QuadMesh.new()
	ugm.size = Vector2(2.3, 4.8)
	_underglow.mesh = ugm
	_underglow.material_override = _underglow_mat
	_underglow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_underglow.top_level = true
	_underglow.visible = false
	add_child(_underglow)
	_refresh_underglow()
	_fx_spark_mesh = BoxMesh.new()
	_fx_spark_mesh.size = Vector3(0.045, 0.045, 0.17)
	# Smoke and dust are soft camera-facing quads: two triangles instead of a
	# small sphere, with a round alpha mask so the edge fades out.
	_fx_puff_mesh = QuadMesh.new()
	_fx_puff_mesh.size = Vector2(0.62, 0.62)
	# Fake headlight pool on the road ahead (additive, no light cost):
	# keeps the lit stretch readable past where the spotlights fade.
	var pool_mat: StandardMaterial3D = StandardMaterial3D.new()
	pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pool_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	pool_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	pool_mat.albedo_texture = CarMesh.beam_texture()
	pool_mat.albedo_color = Color(1.0, 0.9, 0.7, 0.34)
	var pool_st: SurfaceTool = SurfaceTool.new()
	pool_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var p_nl: Vector3 = Vector3(-1.2, 0.05, -2.1)
	var p_nr: Vector3 = Vector3(1.2, 0.05, -2.1)
	var p_fr: Vector3 = Vector3(1.2, 0.05, -10.5)
	var p_fl: Vector3 = Vector3(-1.2, 0.05, -10.5)
	pool_st.set_uv(Vector2(0.0, 1.0))
	pool_st.add_vertex(p_nl)
	pool_st.set_uv(Vector2(1.0, 1.0))
	pool_st.add_vertex(p_nr)
	pool_st.set_uv(Vector2(1.0, 0.0))
	pool_st.add_vertex(p_fr)
	pool_st.set_uv(Vector2(0.0, 1.0))
	pool_st.add_vertex(p_nl)
	pool_st.set_uv(Vector2(1.0, 0.0))
	pool_st.add_vertex(p_fr)
	pool_st.set_uv(Vector2(0.0, 0.0))
	pool_st.add_vertex(p_fl)
	_headlight_pool = MeshInstance3D.new()
	_headlight_pool.name = "HeadlightPool"
	_headlight_pool.mesh = pool_st.commit()
	_headlight_pool.material_override = pool_mat
	_headlight_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_headlight_pool.visible = false
	add_child(_headlight_pool)


## Soft oval contact shadow under the car. Low quality has no sun shadows, so
## this keeps the car planted on the road; on High it adds contact darkening.
func _build_blob_shadow() -> void:
	_blob_shadow = MeshInstance3D.new()
	_blob_shadow.name = "BlobShadow"
	var quad: QuadMesh = QuadMesh.new()
	quad.size = Vector2(2.7, 5.6)
	_blob_shadow.mesh = quad
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = CarMesh.blob_shadow_texture()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	_blob_shadow.material_override = mat
	_blob_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_blob_shadow.top_level = true
	add_child(_blob_shadow)


## Keep the contact shadow under the car, turned with the heading but not with
## the body roll. It sits on the highest bit of ground under the footprint so
## it never sinks into a ramp, and hides while the car is in the air or in the
## bay.
func _update_blob_shadow() -> void:
	if _blob_shadow == null:
		return
	var p: Vector2 = Vector2(global_position.x, global_position.z)
	var yaw: float = heading_yaw()
	var fwd: Vector2 = Vector2(-sin(yaw), -cos(yaw))
	var right: Vector2 = Vector2(-fwd.y, fwd.x)
	var h0: float = WorldData.driving_surface_height(p)
	var gy: float = h0
	for probe: Vector2 in [fwd * 2.2, -fwd * 2.2, right * 1.1, -right * 1.1]:
		gy = maxf(gy, WorldData.driving_surface_height(p + probe))
	gy += 0.035
	var basis: Basis = Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -PI * 0.5)
	_blob_shadow.global_transform = Transform3D(basis, Vector3(p.x, gy, p.y))
	_blob_shadow.visible = (not WorldData.is_water(p)) and (global_position.y - h0 < 1.6)


## Graphics checks for the self-test: soft smoke setup, contact-shadow
## placement, and the real sliding code path that lays tyre strips on the road.
## Puts the slide state back afterwards.
## True when no wheel touches the ground (jumps, big crests).
func is_airborne() -> bool:
	for t: bool in _touching:
		if t:
			return false
	return true


func fx_graphics_ok() -> bool:
	var puff_ok: bool = _fx_puff_mesh is QuadMesh and _fx_smoke_mat != null \
		and _fx_smoke_mat.billboard_mode == BaseMaterial3D.BILLBOARD_ENABLED \
		and _fx_smoke_mat.albedo_texture == CarMesh.soft_puff_texture()
	_update_blob_shadow()
	var p: Vector2 = Vector2(global_position.x, global_position.z)
	var gy: float = WorldData.driving_surface_height(p)
	var blob_ok: bool = _blob_shadow != null and _blob_shadow.mesh is QuadMesh \
		and _blob_shadow.material_override is StandardMaterial3D \
		and _blob_shadow.global_position.y >= gy + 0.03 and _blob_shadow.global_position.y <= gy + 0.45 \
		and _blob_shadow.global_basis.z.normalized().y > 0.99
	var skid_ok: bool = _skid != null
	if skid_ok:
		var saved_spin: float = wheelspin
		var saved_slip: float = slip_amount
		var saved_inside: bool = driver_inside
		var saved_label: String = surface_label
		var saved_smoke_timer: float = _tyre_smoke_timer
		var saved_skid_timer: float = _skid_timer
		var saved_touch: Array[bool] = [_touching[0], _touching[1], _touching[2], _touching[3]]
		var saved_load: PackedFloat32Array = PackedFloat32Array(_wheel_load)
		var saved_off: Array[Vector3] = [_contact_offset[0], _contact_offset[1], _contact_offset[2], _contact_offset[3]]
		var before: int = _skid.total_laid()
		var right: Vector3 = global_transform.basis.x
		var fwd: Vector3 = -global_transform.basis.z
		right.y = 0.0
		fwd.y = 0.0
		right = right.normalized()
		fwd = fwd.normalized()
		# One frame in a burnout: the first call sets the wheel anchors, the
		# second (after the tyre has rolled 1.2 m) lays a strip under each wheel.
		driver_inside = true
		surface_label = "asphalt"
		wheelspin = 0.8
		slip_amount = 0.0
		_tyre_smoke_timer = 1.0
		_touching[2] = true
		_touching[3] = true
		_wheel_load[2] = 400.0
		_wheel_load[3] = 400.0
		_contact_offset[2] = -right * 0.85 - fwd * 1.0
		_contact_offset[3] = right * 0.85 - fwd * 1.0
		_skid.lift_all()
		_skid_timer = 0.0
		_update_tyre_fx(0.016)
		_contact_offset[2] = -right * 0.85 + fwd * 0.2
		_contact_offset[3] = right * 0.85 + fwd * 0.2
		_skid_timer = 0.0
		_update_tyre_fx(0.016)
		skid_ok = _skid.total_laid() >= before + 2 and _skid.segment_count() >= 2
		_skid.clear_marks()
		wheelspin = saved_spin
		slip_amount = saved_slip
		driver_inside = saved_inside
		surface_label = saved_label
		_tyre_smoke_timer = saved_smoke_timer
		_skid_timer = saved_skid_timer
		for i in range(4):
			_touching[i] = saved_touch[i]
			_contact_offset[i] = saved_off[i]
		_wheel_load = saved_load
	var spray_ok: bool = false
	if _fx.size() < MAX_FX:
		var saved_wet: float = road_wetness
		var saved_vel: Vector3 = linear_velocity
		var saved_spray_timer: float = _spray_timer
		var spray_touch: Array[bool] = [_touching[0], _touching[1], _touching[2], _touching[3]]
		var spray_load: PackedFloat32Array = PackedFloat32Array(_wheel_load)
		var fx_before: int = _fx.size()
		road_wetness = 1.0
		_spray_timer = 0.0
		_touching[2] = true
		_touching[3] = true
		_wheel_load[2] = 400.0
		_wheel_load[3] = 400.0
		linear_velocity = -global_transform.basis.z * 15.0
		_update_spray(0.016)
		spray_ok = _fx.size() == fx_before + 1
		road_wetness = saved_wet
		linear_velocity = saved_vel
		_spray_timer = saved_spray_timer
		for i in range(4):
			_touching[i] = spray_touch[i]
		_wheel_load = spray_load
	return puff_ok and blob_ok and skid_ok and spray_ok


func _fx_material(color: Color, alpha: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 0.99 else BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.disable_receive_shadows = true
	if alpha < 0.99:
		# Smoke and dust: soft alpha texture on a camera-facing quad.
		mat.albedo_texture = CarMesh.soft_puff_texture()
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.billboard_keep_scale = true
	return mat


func _add_fx_node(node: Node3D, pos: Vector3, ttl: float, velocity: Vector3, gravity: float, grow: float, spin: Vector3, drag: float, kind: String = "puff") -> void:
	if _fx.size() >= MAX_FX:
		var oldest: Dictionary = _fx.pop_front() as Dictionary
		var old_node: Node3D = oldest.get("node") as Node3D
		if old_node != null and is_instance_valid(old_node):
			_recycle_fx(old_node, String(oldest.get("kind", "puff")))
	if node.get_parent() == null:
		var parent: Node = get_parent()
		if parent == null:
			parent = self
		parent.add_child(node)
	node.visible = true
	node.top_level = true
	node.global_position = pos
	_fx.append({
		"node": node, "ttl": ttl, "life": ttl, "vel": velocity,
		"gravity": gravity, "grow": grow, "spin": spin, "drag": drag,
		"base_scale": node.scale, "kind": kind,
	})


func _recycle_fx(node: Node3D, kind: String) -> void:
	var inst: MeshInstance3D = node as MeshInstance3D
	if inst == null or not is_instance_valid(inst):
		return
	inst.visible = false
	inst.scale = Vector3.ONE
	var pool: Array[MeshInstance3D] = _spark_pool if kind == "spark" else _puff_pool
	if pool.size() < MAX_FX_POOL:
		pool.append(inst)
	else:
		inst.queue_free()


func _take_fx(kind: String) -> MeshInstance3D:
	var pool: Array[MeshInstance3D] = _spark_pool if kind == "spark" else _puff_pool
	while not pool.is_empty():
		var inst: MeshInstance3D = pool.pop_back() as MeshInstance3D
		if inst != null and is_instance_valid(inst):
			return inst
	return null


## Prime the crash-effect shaders and pools at spawn (underground and
## unseen) so the first real crash does not hitch on shader compilation
## or node allocation. Called by Game once the car is placed at spawn.
func warmup_fx() -> void:
	var below: Vector3 = global_position + Vector3(0.0, -3.0, 0.0)
	_spawn_spark(below, Vector3.ZERO, 1.0, 0.5)
	_spawn_smoke_puff(below, Vector3.ZERO, 1.0, _fx_dust_mat, 0.5, 0.0)
	_spawn_smoke_puff(below, Vector3.ZERO, 1.0, _fx_smoke_mat, 0.5, 0.0)
	_spawn_smoke_puff(below, Vector3.ZERO, 1.0, _fx_engine_mat, 0.5, 0.0)


func _spawn_smoke_puff(pos: Vector3, velocity: Vector3, scale: float, material: StandardMaterial3D, ttl: float, grow: float) -> void:
	if _fx_puff_mesh == null:
		return
	var puff: MeshInstance3D = _take_fx("puff")
	if puff == null:
		puff = MeshInstance3D.new()
		puff.mesh = _fx_puff_mesh
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.material_override = material
	puff.scale = Vector3.ONE * scale
	puff.rotation = Vector3.ZERO
	_add_fx_node(puff, pos, ttl, velocity, -0.55, grow, Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)), 1.4, "puff")


func _spawn_spark(pos: Vector3, velocity: Vector3, scale: float, ttl: float) -> void:
	if _fx_spark_mesh == null:
		return
	fx_sparks_spawned += 1
	var spark: MeshInstance3D = _take_fx("spark")
	if spark == null:
		spark = MeshInstance3D.new()
		spark.mesh = _fx_spark_mesh
		spark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spark.material_override = _fx_spark_mat
	spark.scale = Vector3.ONE * scale
	spark.rotation = Vector3(randf_range(0.0, TAU), randf_range(0.0, TAU), randf_range(0.0, TAU))
	_add_fx_node(spark, pos, ttl, velocity, 9.0, 0.0, Vector3(randf_range(-12.0, 12.0), randf_range(-12.0, 12.0), randf_range(-12.0, 12.0)), 0.4, "spark")


func _spawn_crash_fx(point: Vector3, normal: Vector3, strength: float) -> void:
	var power: float = clampf(strength / 18.0, 0.25, 1.5)
	var sparks: int = clampi(int(round(3.0 + power * 4.0)), 3, 8)
	var origin: Vector3 = point + normal * 0.08
	for i in range(sparks):
		var spread: Vector3 = Vector3(randf_range(-1.0, 1.0), randf_range(0.15, 1.15), randf_range(-1.0, 1.0))
		var dir: Vector3 = (normal * 0.65 + spread).normalized()
		_spawn_spark(origin, dir * randf_range(2.5, 5.5 + power * 4.0), randf_range(0.65, 1.25), randf_range(0.20, 0.42))
	var puffs: int = clampi(int(round(1.0 + power * 1.6)), 1, 4)
	for i in range(puffs):
		var dust: bool = strength < 10.0 or i % 2 == 1
		var mat: StandardMaterial3D = _fx_dust_mat if dust else _fx_smoke_mat
		var vel: Vector3 = normal * randf_range(0.4, 1.3) + Vector3(randf_range(-0.7, 0.7), randf_range(0.5, 1.2), randf_range(-0.7, 0.7))
		_spawn_smoke_puff(origin + Vector3(randf_range(-0.25, 0.25), randf_range(0.0, 0.25), randf_range(-0.25, 0.25)), vel, randf_range(0.65, 1.25), mat, randf_range(0.45, 0.80), 1.8)


func _update_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var entry: Dictionary = _fx[i]
		var node: Node3D = entry["node"] as Node3D
		var ttl: float = float(entry["ttl"]) - delta
		if ttl <= 0.0 or node == null or not is_instance_valid(node):
			if node != null and is_instance_valid(node):
				_recycle_fx(node, String(entry.get("kind", "puff")))
			_fx.remove_at(i)
			continue
		entry["ttl"] = ttl
		var vel: Vector3 = entry["vel"] as Vector3
		var drag: float = float(entry["drag"])
		if drag > 0.0:
			vel *= exp(-drag * delta)
		vel.y -= float(entry["gravity"]) * delta
		node.global_position += vel * delta
		entry["vel"] = vel
		var spin: Vector3 = entry["spin"] as Vector3
		if spin != Vector3.ZERO:
			node.rotation += spin * delta
		var grow: float = float(entry["grow"])
		if grow > 0.0:
			var life: float = maxf(float(entry["life"]), 0.001)
			var base: Vector3 = entry["base_scale"] as Vector3
			node.scale = base * (1.0 + grow * (1.0 - ttl / life))
		_fx[i] = entry


func _clear_fx() -> void:
	for entry: Dictionary in _fx:
		var node: Node3D = entry.get("node") as Node3D
		if node != null and is_instance_valid(node):
			_recycle_fx(node, String(entry.get("kind", "puff")))
	_fx.clear()


func _update_tyre_fx(delta: float) -> void:
	_tyre_smoke_timer = maxf(0.0, _tyre_smoke_timer - delta)
	_skid_timer = maxf(0.0, _skid_timer - delta)
	if not driver_inside:
		if _skid != null:
			_skid.lift_all()
		return
	var sliding: bool = wheelspin > 0.32 or (slip_amount > 0.30 and absf(speed_mps) > 3.0)
	if not sliding:
		if _skid != null:
			_skid.lift_all()
		return
	var loose: bool = surface_label == "grass" or surface_label == "gravel"
	# Dark tyre strips under every sliding rear wheel that touches the road.
	if _skid != null and not loose and _skid_timer <= 0.0:
		_skid_timer = 0.035
		var hardness: float = clampf(maxf(wheelspin, slip_amount * 1.4), 0.25, 1.0)
		var mark_alpha: float = lerpf(0.30, 0.56, hardness)
		for w: int in [2, 3]:
			if _touching[w] and _wheel_load[w] > 20.0:
				var cp: Vector3 = global_position + _contact_offset[w]
				var gy: float = WorldData.driving_surface_height(Vector2(cp.x, cp.z)) + 0.032
				_skid.add_point(w, Vector3(cp.x, gy, cp.z), 0.11, mark_alpha)
			else:
				_skid.lift_wheel(w)
	if _tyre_smoke_timer > 0.0:
		return
	var wheel: int = -1
	if _touching[2] and _wheel_load[2] > 20.0:
		wheel = 2
	elif _touching[3] and _wheel_load[3] > 20.0:
		wheel = 3
	if wheel < 0:
		return
	_tyre_smoke_timer = 0.085
	var pos: Vector3 = global_position + _contact_offset[wheel] + Vector3(0.0, 0.10, 0.0)
	var dust: bool = surface_label == "grass" or surface_label == "gravel" or surface_label == "concrete"
	var mat: StandardMaterial3D = _fx_dust_mat if dust else _fx_smoke_mat
	var vel: Vector3 = linear_velocity * 0.12 + Vector3(randf_range(-0.5, 0.5), randf_range(0.35, 0.85), randf_range(-0.5, 0.5))
	_spawn_smoke_puff(pos, vel, randf_range(0.45, 0.75), mat, randf_range(0.40, 0.60), 2.0)


## Rooster-tail spray off the rear wheels on a wet road: faint mist
## thrown back and up once the surface is soaked and speed builds.
func _update_spray(delta: float) -> void:
	if flooded:
		return
	_spray_timer = maxf(0.0, _spray_timer - delta)
	if _spray_timer > 0.0 or road_wetness < 0.55:
		return
	var speed_mps: float = Vector2(linear_velocity.x, linear_velocity.z).length()
	if speed_mps < 7.0:
		return
	var wheel: int = -1
	if _touching[2] and _wheel_load[2] > 20.0:
		wheel = 2
	elif _touching[3] and _wheel_load[3] > 20.0:
		wheel = 3
	if wheel < 0:
		return
	_spray_timer = 0.05
	var pos: Vector3 = global_position + _contact_offset[wheel] + Vector3(0.0, 0.12, 0.0)
	var rear: Vector3 = global_transform.basis.z
	rear.y = 0.0
	var vel: Vector3 = rear.normalized() * speed_mps * 0.14 + linear_velocity * 0.22 \
		+ Vector3(randf_range(-0.4, 0.4), randf_range(0.5, 1.0), randf_range(-0.4, 0.4))
	_spawn_smoke_puff(pos, vel, randf_range(0.40, 0.70), _fx_dust_mat, randf_range(0.35, 0.55), 2.4)


## Neon underglow state: shown once a kit is fitted, recoloured per level
## (cyan, magenta, gold). Called on fit and at build.
func _refresh_underglow() -> void:
	if _underglow == null or _underglow_mat == null:
		return
	_underglow.visible = mod_neon > 0
	if mod_neon > 0:
		var c: Color = NEON_COLORS[clampi(mod_neon - 1, 0, NEON_COLORS.size() - 1)]
		_underglow_mat.albedo_color = Color(c.r, c.g, c.b, 0.35)


func underglow_visible() -> bool:
	return _underglow != null and _underglow.visible


## Park the glow quad under the car on the road surface, angled with it,
## breathing gently. World-space so it hugs ramps and tracks jumps.
func _update_underglow(delta: float) -> void:
	if _underglow == null or _underglow_mat == null:
		return
	_underglow.visible = mod_neon > 0
	if not _underglow.visible:
		return
	_underglow_t += delta
	var p2: Vector2 = Vector2(global_position.x, global_position.z)
	var gy: float = WorldData.driving_surface_height(p2)
	var fwd: Vector3 = -global_transform.basis.z
	_underglow.global_position = Vector3(p2.x, gy + 0.05, p2.y)
	_underglow.rotation = Vector3(-PI * 0.5, atan2(fwd.x, fwd.z), 0.0)
	var c: Color = _underglow_mat.albedo_color
	_underglow_mat.albedo_color = Color(c.r, c.g, c.b, 0.30 + 0.07 * sin(_underglow_t * 3.0))


## Subtle exhaust puffs while the engine works: gentle streaks at low
## speed revs, denser puffs when pushing hard. Shift points pop one.
func _update_exhaust(delta: float) -> void:
	if flooded:
		return
	_exhaust_timer = maxf(0.0, _exhaust_timer - delta)
	if _exhaust_timer > 0.0:
		return
	var speed_now: float = absf(Vector2(linear_velocity.x, linear_velocity.z).length())
	var load: float = clampf(throttle * 0.7 + (rpm - IDLE_RPM) / maxf(1.0, REDLINE_RPM - IDLE_RPM) * 0.3, 0.0, 1.0)
	if load < 0.12 and speed_now > 0.5:
		return
	_exhaust_timer = lerpf(0.30, 0.07, load)
	_exhaust_flip = not _exhaust_flip
	var pos: Vector3 = global_transform * Vector3(0.44 if _exhaust_flip else -0.44, 0.32, 2.18)
	var back: Vector3 = -global_transform.basis.z
	var vel: Vector3 = back * (1.6 + load * 2.4) + linear_velocity * 0.25 + Vector3.UP * 0.55 + Vector3(randf_range(-0.2, 0.2), 0.0, randf_range(-0.2, 0.2))
	_spawn_smoke_puff(pos, vel, lerpf(0.12, 0.22, load), _fx_smoke_mat, 0.55, 1.5)


## Dressing that runs with the physics step: windscreen wipers sweep
## when the road is wet (and park along the base when dry), the
## steering wheel spins with the steering, and the body pitches and
## rolls a touch under acceleration, braking and cornering.
## Small additive flame cones at both exhaust tips, lit briefly
## on backfires.
func _ensure_exhaust_flames() -> void:
	if not _flames.is_empty():
		return
	_flame_mat = StandardMaterial3D.new()
	_flame_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flame_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_flame_mat.albedo_color = Color(1.0, 0.55, 0.18, 0.55)
	_flame_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var fmesh := CylinderMesh.new()
	fmesh.top_radius = 0.015
	fmesh.bottom_radius = 0.075
	fmesh.height = 0.5
	fmesh.radial_segments = 8
	for fx5: float in [-0.44, 0.44]:
		var fl2 := MeshInstance3D.new()
		fl2.mesh = fmesh
		fl2.material_override = _flame_mat
		fl2.rotation.x = PI * 0.5
		fl2.position = Vector3(fx5, 0.32, 2.42)
		fl2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		fl2.visible = false
		add_child(fl2)
		_flames.append(fl2)


func _update_car_dressing(delta: float) -> void:
	if _wiper_pivot != null:
		if road_wetness > 0.30:
			_wiper_pivot.rotation.z = -0.35 + (0.5 + 0.5 * sin(_ind_t * 3.4)) * 1.15
		else:
			_wiper_pivot.rotation.z = lerpf(_wiper_pivot.rotation.z, -1.30, clampf(delta * 3.0, 0.0, 1.0))
	if _steer_wheel_spin != null:
		_steer_wheel_spin.rotation.z = _steer_angle * 2.1
	if _body_instance != null:
		_settle_v += (-38.0 * _settle_x - 6.0 * _settle_v) * delta
		_settle_x += _settle_v * delta
		var pitch_target: float = throttle * 0.016 - brake_input * 0.020 + _settle_x * 0.12
		var roll_target: float = clampf(-steer_input * clampf(absf(speed_mps) / 18.0, 0.0, 1.0) * 0.030, -0.035, 0.035)
		var blend: float = clampf(delta * 7.0, 0.0, 1.0)
		_body_instance.rotation.x = lerpf(_body_instance.rotation.x, pitch_target, blend)
		_body_instance.rotation.z = lerpf(_body_instance.rotation.z, roll_target, blend)
	# Tyre smoke when drifting on the handbrake or spinning up.
	_drift_smoke_t -= delta
	var spinning: bool = wheelspin > 0.35 and throttle > 0.5
	var drifting: bool = handbrake and absf(speed_mps) > 7.0
	var braking_hard: bool = brake_input > 0.75 and absf(speed_mps) > 12.0
	if (spinning or drifting or braking_hard) and _drift_smoke_t <= 0.0 and _fx_dust_mat != null:
		_drift_smoke_t = 0.07
		var wz_list: Array = [-1.35] if (braking_hard and not spinning and not drifting) else [1.35]
		for wz4: float in wz_list:
			for sx3: float in [-0.72, 0.72]:
				var wpos3: Vector3 = to_global(Vector3(sx3, 0.06, wz4))
				var wvel3: Vector3 = -global_transform.basis.z * randf_range(0.4, 1.2) + Vector3.UP * randf_range(0.3, 0.9)
				_spawn_smoke_puff(wpos3, wvel3, randf_range(0.28, 0.42), _fx_dust_mat, randf_range(0.5, 0.9), 2.2)
				_drift_puff_total += 1
	# Backfire pop on a hard upshift.
	if gear > _dress_gear and throttle > 0.6 and _steam_mat != null:
		var epos3: Vector3 = to_global(Vector3(0.44 if _exhaust_flip else -0.44, 0.32, 2.18))
		var evel3: Vector3 = global_transform.basis.z * randf_range(2.0, 3.5) + Vector3.UP * 0.4
		_spawn_smoke_puff(epos3, evel3, 0.30, _steam_mat, 0.45, 3.0)
		_backfire_total += 1
		_ensure_exhaust_flames()
		_flame_t = 0.09
	_dress_gear = maxi(gear, 0)
	# Brake discs heat up under hard braking and glow dull orange.
	var speed_ratio3: float = clampf(absf(speed_mps) / 25.0, 0.0, 1.0)
	var heat_in: float = brake_input * speed_ratio3 * 0.55
	var heat_out: float = 0.05 + speed_ratio3 * 0.30
	_brake_heat = clampf(_brake_heat + (heat_in - heat_out) * delta, 0.0, 1.0)
	if _disc_mat != null:
		_disc_mat.emission_energy_multiplier = _brake_heat * _brake_heat * 3.2
	if _flame_t > 0.0:
		_flame_t -= delta
		var fshow: bool = _flame_t > 0.0
		for fi5 in range(_flames.size()):
			var fl: MeshInstance3D = _flames[fi5]
			var active_fl: bool = fshow and ((fi5 == 1) == _exhaust_flip)
			fl.visible = active_fl
			if active_fl:
				var fs: float = randf_range(0.75, 1.3)
				fl.scale = Vector3(fs, fs, randf_range(0.8, 1.5))
	# Rev-limiter pops: hard on the limiter, the exhaust crackles.
	if throttle > 0.85 and rpm > REDLINE_RPM * 0.94 and randf() < delta * 6.0:
		_ensure_exhaust_flames()
		_flame_t = maxf(_flame_t, 0.07)
	# Lateral slide amount, fed to the drift camera.
	var lat_vel2: float = absf(linear_velocity.dot(global_transform.basis.x))
	var drift_target2: float = clampf((lat_vel2 - 2.0) / 6.0, 0.0, 1.0) * clampf(absf(speed_mps) / 10.0, 0.0, 1.0)
	if handbrake:
		drift_target2 = maxf(drift_target2, clampf(absf(speed_mps) / 18.0, 0.0, 1.0) * clampf(lat_vel2 / 5.0, 0.0, 1.0))
	_drift_amount = lerpf(_drift_amount, drift_target2, clampf(delta * 6.0, 0.0, 1.0))


## One blast of the horn (G): positional 3D, rate-limited. Returns false
## while the cooldown from the last blast is still running.
func _try_horn() -> bool:
	if _horn_cd > 0.0:
		return false
	_horn_cd = 0.85
	Sfx.play(self, "horn", -4.0, 1.0)
	return true


func _update_damage_fx(delta: float) -> void:
	if damage < 55.0 or flooded:
		return
	_smoke_timer = maxf(0.0, _smoke_timer - delta)
	if _smoke_timer > 0.0:
		return
	var severity: float = clampf((damage - 55.0) / 45.0, 0.0, 1.0)
	_smoke_timer = lerpf(0.24, 0.10, severity)
	var pos: Vector3 = global_transform * Vector3(0.0, 0.88, -1.45)
	var vel: Vector3 = global_transform.basis.y * randf_range(0.9, 1.5) + linear_velocity * 0.12 + Vector3(randf_range(-0.25, 0.25), 0.0, randf_range(-0.25, 0.25))
	_spawn_smoke_puff(pos, vel, randf_range(0.40, 0.72), _fx_engine_mat, randf_range(0.55, 0.85), 2.1)


func _exit_tree() -> void:
	_clear_fx()


## Forward heading in radians around +Y, taken from the direction the nose
## points on the road plane. Unlike rotation.y it stays steady while the body
## pitches or rolls in a crash, so the minimap never twists with the suspension.
func heading_yaw() -> float:
	var f: Vector3 = -global_transform.basis.z
	if f.x * f.x + f.z * f.z < 0.0001:
		return global_rotation.y
	return atan2(-f.x, -f.z)


func gear_label() -> String:
	if gear == -1:
		return "R"
	if gear == 0:
		return "N"
	return str(gear)


func engine_load() -> float:
	return clampf((rpm - IDLE_RPM) / (REDLINE_RPM - IDLE_RPM), 0.0, 1.0)
