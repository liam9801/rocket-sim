class_name PlayerMesh
extends Node3D
## Procedural on-foot character: jointed arms and legs, walk / sprint / crouch /
## aim / reload / punch poses, and animated pistol, SMG, shotgun and rifle.
## Weapons have movable slides, bolts, pumps and magazines driven by recoil and
## reload progress.

const PUNCH_TIME: float = 0.32
const PISTOL_SLIDE_REST: Vector3 = Vector3(0.0, -0.77, -0.045)
const PISTOL_MAG_REST: Vector3 = Vector3(0.0, -0.55, 0.045)
const SMG_BOLT_REST: Vector3 = Vector3(0.034, -0.88, -0.04)
const SMG_MAG_REST: Vector3 = Vector3(0.0, -0.66, 0.065)
const SHOTGUN_PUMP_REST: Vector3 = Vector3(0.0, -0.84, -0.045)
const RIFLE_BOLT_REST: Vector3 = Vector3(0.033, -0.84, -0.045)
const RIFLE_MAG_REST: Vector3 = Vector3(0.0, -0.72, 0.045)
const PUMP_TIME: float = 0.42

var _root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _pistol: Node3D
var _bat: Node3D
var _smg: Node3D
var _shotgun: Node3D
var _rifle: Node3D
var _pistol_tip: Node3D
var _smg_tip: Node3D
var _shotgun_tip: Node3D
var _rifle_tip: Node3D
var _pistol_slide: Node3D
var _pistol_mag: Node3D
var _smg_bolt: Node3D
var _smg_mag: Node3D
var _shotgun_pump: Node3D
var _rifle_bolt: Node3D
var _rifle_mag: Node3D
var _weapon_id: String = ""

var _phase: float = 0.0
var _move_blend: float = 0.0
var _idle_t: float = 0.0
var _crouch_blend: float = 0.0

var _recoil: float = 0.0
var _recoil_vel: float = 0.0
var _bolt_timer: float = 0.0
var _bolt_duration: float = 0.13
var _pump_timer: float = 0.0


func _ready() -> void:
	_build()


func _mat(color: Color, roughness: float = 0.8, metallic: float = 0.0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(instance)
	return instance


func _part(root: Node3D, part_name: String, rest: Vector3) -> Node3D:
	var node: Node3D = Node3D.new()
	node.name = part_name
	node.position = rest
	root.add_child(node)
	return node


func _build() -> void:
	_root = Node3D.new()
	_root.name = "Rig"
	add_child(_root)

	var jacket: StandardMaterial3D = _mat(Color(0.10, 0.16, 0.23), 0.72)
	var jacket_dark: StandardMaterial3D = _mat(Color(0.07, 0.11, 0.16), 0.78)
	var pants: StandardMaterial3D = _mat(Color(0.07, 0.08, 0.10), 0.88)
	var shirt: StandardMaterial3D = _mat(Color(0.62, 0.65, 0.68), 0.8)
	var skin: StandardMaterial3D = _mat(Color(0.78, 0.58, 0.46), 0.68)
	var hair: StandardMaterial3D = _mat(Color(0.09, 0.07, 0.05), 0.92)
	var shoes: StandardMaterial3D = _mat(Color(0.035, 0.035, 0.04), 0.62)
	var gun_metal: StandardMaterial3D = _mat(Color(0.09, 0.09, 0.11), 0.34, 0.82)
	var gun_grip: StandardMaterial3D = _mat(Color(0.025, 0.025, 0.03), 0.9)
	var gun_wood: StandardMaterial3D = _mat(Color(0.42, 0.25, 0.12), 0.62)

	# torso, hips, head
	_box(_root, Vector3(0.38, 0.22, 0.25), Vector3(0.0, 0.94, 0.0), pants)
	_box(_root, Vector3(0.46, 0.58, 0.27), Vector3(0.0, 1.32, 0.0), jacket)
	_box(_root, Vector3(0.14, 0.50, 0.03), Vector3(0.0, 1.32, -0.14), shirt)
	_box(_root, Vector3(0.56, 0.14, 0.28), Vector3(0.0, 1.535, 0.0), jacket_dark)
	_box(_root, Vector3(0.11, 0.10, 0.11), Vector3(0.0, 1.60, 0.0), skin)

	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.135
	head_mesh.height = 0.27
	head_mesh.radial_segments = 14
	head_mesh.rings = 7
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.74, 0.0)
	head.material_override = skin
	_root.add_child(head)
	_box(_root, Vector3(0.29, 0.11, 0.30), Vector3(0.0, 1.845, 0.015), hair)
	_box(_root, Vector3(0.28, 0.18, 0.08), Vector3(0.0, 1.75, 0.125), hair)

	# arms with pivots at the shoulders
	_arm_l = Node3D.new()
	_arm_l.name = "ArmLeft"
	_arm_l.position = Vector3(-0.31, 1.53, 0.0)
	_root.add_child(_arm_l)
	_arm_r = Node3D.new()
	_arm_r.name = "ArmRight"
	_arm_r.position = Vector3(0.31, 1.53, 0.0)
	_root.add_child(_arm_r)
	for arm: Node3D in [_arm_l, _arm_r]:
		_box(arm, Vector3(0.13, 0.54, 0.14), Vector3(0.0, -0.27, 0.0), jacket)
		_box(arm, Vector3(0.11, 0.13, 0.12), Vector3(0.0, -0.60, 0.0), skin)

	# legs with pivots at the hips
	_leg_l = Node3D.new()
	_leg_l.name = "LegLeft"
	_leg_l.position = Vector3(-0.115, 0.88, 0.0)
	_root.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.name = "LegRight"
	_leg_r.position = Vector3(0.115, 0.88, 0.0)
	_root.add_child(_leg_r)
	for leg: Node3D in [_leg_l, _leg_r]:
		_box(leg, Vector3(0.16, 0.76, 0.18), Vector3(0.0, -0.38, 0.0), pants)
		_box(leg, Vector3(0.17, 0.12, 0.28), Vector3(0.0, -0.82, -0.05), shoes)

	# Weapons are built along the arm axis (-Y) so they point forward when the
	# arm is raised to aim. Movable action parts are separate child nodes.

	# Pistol: frame, grip, sliding top end, magazine and sights.
	_pistol = Node3D.new()
	_pistol.name = "Pistol"
	_arm_r.add_child(_pistol)
	_box(_pistol, Vector3(0.045, 0.12, 0.07), Vector3(0.0, -0.60, 0.03), gun_grip)
	_box(_pistol, Vector3(0.048, 0.08, 0.072), Vector3(0.0, -0.675, -0.035), gun_metal)
	_box(_pistol, Vector3(0.032, 0.014, 0.052), Vector3(0.0, -0.632, -0.002), gun_grip)
	_pistol_slide = _part(_pistol, "Slide", PISTOL_SLIDE_REST)
	_box(_pistol_slide, Vector3(0.050, 0.24, 0.078), Vector3.ZERO, gun_metal)
	_box(_pistol_slide, Vector3(0.012, 0.060, 0.028), Vector3(0.027, -0.01, -0.012), gun_grip)
	_box(_pistol_slide, Vector3(0.016, 0.020, 0.014), Vector3(0.0, -0.105, -0.090), gun_metal)
	_box(_pistol_slide, Vector3(0.022, 0.018, 0.014), Vector3(0.0, 0.095, -0.090), gun_metal)
	_pistol_mag = _part(_pistol, "Magazine", PISTOL_MAG_REST)
	_box(_pistol_mag, Vector3(0.036, 0.09, 0.050), Vector3.ZERO, gun_grip)
	_pistol_tip = Node3D.new()
	_pistol_tip.position = Vector3(0.0, -0.90, -0.045)
	_pistol.add_child(_pistol_tip)

	# SMG: body, barrel, stock, foregrip, charging bolt and stick magazine.
	_smg = Node3D.new()
	_smg.name = "Smg"
	_arm_r.add_child(_smg)
	_box(_smg, Vector3(0.055, 0.34, 0.10), Vector3(0.0, -0.80, -0.04), gun_metal)
	_box(_smg, Vector3(0.030, 0.22, 0.03), Vector3(0.0, -1.08, -0.04), gun_metal)
	_box(_smg, Vector3(0.040, 0.18, 0.06), Vector3(0.0, -0.80, 0.07), gun_grip)
	_box(_smg, Vector3(0.035, 0.07, 0.10), Vector3(0.0, -0.55, 0.04), gun_grip)
	_box(_smg, Vector3(0.035, 0.12, 0.045), Vector3(0.0, -0.98, 0.025), gun_grip)
	_box(_smg, Vector3(0.016, 0.014, 0.050), Vector3(0.0, -1.045, -0.095), gun_metal)
	_smg_bolt = _part(_smg, "Bolt", SMG_BOLT_REST)
	_box(_smg_bolt, Vector3(0.018, 0.10, 0.036), Vector3.ZERO, gun_grip)
	_box(_smg_bolt, Vector3(0.045, 0.024, 0.024), Vector3(0.022, 0.01, 0.0), gun_metal)
	_smg_mag = _part(_smg, "Magazine", SMG_MAG_REST)
	_box(_smg_mag, Vector3(0.040, 0.20, 0.060), Vector3(0.0, -0.07, 0.0), gun_grip)
	_smg_tip = Node3D.new()
	_smg_tip.position = Vector3(0.0, -1.20, -0.04)
	_smg.add_child(_smg_tip)

	# Pump shotgun: long barrel, timber pump and stock, bead sight.
	_shotgun = Node3D.new()
	_shotgun.name = "Shotgun"
	_arm_r.add_child(_shotgun)
	_box(_shotgun, Vector3(0.062, 0.62, 0.085), Vector3(0.0, -0.92, -0.045), gun_metal)
	_box(_shotgun, Vector3(0.045, 0.46, 0.045), Vector3(0.0, -0.93, 0.015), gun_metal)
	_box(_shotgun, Vector3(0.060, 0.20, 0.09), Vector3(0.0, -0.56, -0.01), gun_wood)
	_box(_shotgun, Vector3(0.050, 0.14, 0.08), Vector3(0.0, -0.62, 0.05), gun_wood)
	_box(_shotgun, Vector3(0.015, 0.018, 0.014), Vector3(0.0, -1.20, -0.095), gun_metal)
	_shotgun_pump = _part(_shotgun, "Pump", SHOTGUN_PUMP_REST)
	_box(_shotgun_pump, Vector3(0.085, 0.21, 0.115), Vector3.ZERO, gun_wood)
	_box(_shotgun_pump, Vector3(0.087, 0.022, 0.117), Vector3(0.0, -0.045, 0.0), gun_grip)
	_box(_shotgun_pump, Vector3(0.087, 0.022, 0.117), Vector3(0.0, 0.045, 0.0), gun_grip)
	_shotgun_tip = Node3D.new()
	_shotgun_tip.position = Vector3(0.0, -1.25, -0.045)
	_shotgun.add_child(_shotgun_tip)

	# Sporting rifle: longer barrel, receiver, scope, bolt handle and magazine.
	_rifle = Node3D.new()
	_rifle.name = "Rifle"
	_arm_r.add_child(_rifle)
	_box(_rifle, Vector3(0.055, 0.58, 0.08), Vector3(0.0, -0.90, -0.045), gun_metal)
	_box(_rifle, Vector3(0.050, 0.20, 0.085), Vector3(0.0, -0.68, -0.02), gun_metal)
	_box(_rifle, Vector3(0.060, 0.24, 0.09), Vector3(0.0, -0.54, 0.04), gun_grip)
	_box(_rifle, Vector3(0.035, 0.24, 0.045), Vector3(0.0, -0.86, -0.105), gun_grip)
	_box(_rifle, Vector3(0.020, 0.025, 0.035), Vector3(0.0, -0.78, -0.085), gun_metal)
	_box(_rifle, Vector3(0.020, 0.025, 0.035), Vector3(0.0, -0.94, -0.085), gun_metal)
	_rifle_bolt = _part(_rifle, "Bolt", RIFLE_BOLT_REST)
	_box(_rifle_bolt, Vector3(0.020, 0.08, 0.030), Vector3.ZERO, gun_metal)
	_box(_rifle_bolt, Vector3(0.045, 0.020, 0.020), Vector3(0.025, 0.01, 0.0), gun_metal)
	_rifle_mag = _part(_rifle, "Magazine", RIFLE_MAG_REST)
	_box(_rifle_mag, Vector3(0.040, 0.16, 0.065), Vector3(0.0, -0.06, 0.0), gun_grip)
	_rifle_tip = Node3D.new()
	_rifle_tip.position = Vector3(0.0, -1.21, -0.045)
	_rifle.add_child(_rifle_tip)

	# Baseball bat: tapered timber along the arm axis, gripped at the
	# hand and held up ready to swing when the arm raises.
	_bat = Node3D.new()
	_bat.name = "Bat"
	_arm_r.add_child(_bat)
	_box(_bat, Vector3(0.038, 0.72, 0.038), Vector3(0.0, -0.92, 0.0), gun_wood)
	_box(_bat, Vector3(0.054, 0.30, 0.054), Vector3(0.0, -1.22, 0.0), gun_wood)
	_box(_bat, Vector3(0.060, 0.045, 0.060), Vector3(0.0, -0.545, 0.0), gun_grip)

	show_weapon("pistol")


func _reset_action_parts() -> void:
	_recoil = 0.0
	_recoil_vel = 0.0
	_bolt_timer = 0.0
	_pump_timer = 0.0
	if _pistol_slide != null:
		_pistol_slide.position = PISTOL_SLIDE_REST
	if _pistol_mag != null:
		_pistol_mag.position = PISTOL_MAG_REST
		_pistol_mag.rotation = Vector3.ZERO
	if _smg_bolt != null:
		_smg_bolt.position = SMG_BOLT_REST
	if _smg_mag != null:
		_smg_mag.position = SMG_MAG_REST
		_smg_mag.rotation = Vector3.ZERO
	if _shotgun_pump != null:
		_shotgun_pump.position = SHOTGUN_PUMP_REST
	if _rifle_bolt != null:
		_rifle_bolt.position = RIFLE_BOLT_REST
	if _rifle_mag != null:
		_rifle_mag.position = RIFLE_MAG_REST
		_rifle_mag.rotation = Vector3.ZERO
	for node: Node3D in [_pistol, _smg, _shotgun, _rifle, _bat]:
		if node != null:
			node.position = Vector3.ZERO
			node.rotation = Vector3.ZERO


func _active_weapon_node() -> Node3D:
	match _weapon_id:
		"pistol":
			return _pistol
		"smg":
			return _smg
		"shotgun":
			return _shotgun
		"rifle":
			return _rifle
		"melee":
			return _bat
	return null


func show_weapon(id: String) -> void:
	if id == _weapon_id:
		return
	_weapon_id = id
	_reset_action_parts()
	if _pistol != null:
		_pistol.visible = id == "pistol"
	if _smg != null:
		_smg.visible = id == "smg"
	if _shotgun != null:
		_shotgun.visible = id == "shotgun"
	if _rifle != null:
		_rifle.visible = id == "rifle"
	if _bat != null:
		_bat.visible = id == "melee"


## Called by Player on every shot: kicks the arm/weapon and starts the action.
func on_fire(id: String, strength: float = 1.0) -> void:
	if id.is_empty() or id != _weapon_id:
		return
	var s: float = clampf(strength, 0.35, 2.0)
	_recoil = minf(_recoil + 0.62 * s, 2.0)
	_recoil_vel += 2.4 * s
	if id == "shotgun":
		_pump_timer = PUMP_TIME
	elif id == "smg":
		_bolt_duration = 0.10
		_bolt_timer = _bolt_duration
	elif id == "rifle":
		_bolt_duration = 0.15
		_bolt_timer = _bolt_duration
	else:
		_bolt_duration = 0.13
		_bolt_timer = _bolt_duration


func muzzle_global_position() -> Vector3:
	if _weapon_id == "smg" and _smg_tip != null:
		return _smg_tip.global_position
	if _weapon_id == "shotgun" and _shotgun_tip != null:
		return _shotgun_tip.global_position
	if _weapon_id == "rifle" and _rifle_tip != null:
		return _rifle_tip.global_position
	if _weapon_id == "pistol" and _pistol_tip != null:
		return _pistol_tip.global_position
	if _arm_r != null:
		return _arm_r.to_global(Vector3(0.0, -0.62, -0.05))
	return global_position + Vector3(0.0, 1.4, 0.0)


func animate(
	delta: float, speed: float, grounded: bool, armed_pose: bool,
	sprinting: bool, cover: bool, punch_t: float, reloading: bool,
	reload_progress: float = 0.0
) -> void:
	if _root == null:
		return
	var dt: float = minf(delta, 0.05)
	# Spring-damped recoil recovery.
	_recoil_vel += (-_recoil * 190.0 - _recoil_vel * 24.0) * dt
	_recoil += _recoil_vel * dt
	_recoil = clampf(_recoil, -0.35, 2.2)
	if absf(_recoil) < 0.0005 and absf(_recoil_vel) < 0.001:
		_recoil = 0.0
		_recoil_vel = 0.0
	_bolt_timer = maxf(0.0, _bolt_timer - delta)
	_pump_timer = maxf(0.0, _pump_timer - delta)

	var moving: bool = grounded and speed > 0.15
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-12.0 * delta))
	if moving:
		_phase += delta * (5.5 + minf(speed, 6.2) * 1.25)
	var swing_amp: float = 0.85 if sprinting else 0.60
	var swing: float = sin(_phase) * swing_amp * _move_blend

	_crouch_blend = lerpf(_crouch_blend, 1.0 if cover else 0.0, 1.0 - exp(-14.0 * delta))
	_idle_t += delta
	_root.position.y = -0.34 * _crouch_blend + sin(_idle_t * 1.7) * 0.012 * (1.0 - _move_blend)
	var lean: float = 0.0
	if sprinting and moving:
		lean = -0.16
	elif cover:
		lean = -0.10
	_root.rotation.x = lerp_angle(_root.rotation.x, lean, 1.0 - exp(-10.0 * delta))

	var bend: float = 0.50 * _crouch_blend
	_leg_l.rotation.x = swing + bend
	_leg_r.rotation.x = -swing + bend

	var rp: float = clampf(reload_progress, 0.0, 1.0)
	var reload_env: float = 0.0
	if reloading:
		reload_env = smoothstep(0.0, 0.16, rp) * (1.0 - smoothstep(0.82, 1.0, rp))
	var pump_back: float = 0.0
	if _pump_timer > 0.0:
		var pp: float = 1.0 - clampf(_pump_timer / PUMP_TIME, 0.0, 1.0)
		pump_back = clampf(sin(clampf((pp - 0.08) / 0.74, 0.0, 1.0) * PI), 0.0, 1.0)

	var arm_l_target: float = -swing * 0.65 - 0.05
	var arm_r_target: float = swing * 0.65 - 0.20
	if reloading:
		arm_r_target = lerpf(0.55, 0.72, reload_env)
		arm_l_target = lerpf(1.05, 1.22, reload_env) + sin(rp * TAU) * 0.10
	elif punch_t > 0.0:
		var pp2: float = clampf(1.0 - punch_t / PUNCH_TIME, 0.0, 1.0)
		arm_r_target = 0.15 + sin(pp2 * PI) * 1.65
		arm_l_target = -0.40
	elif armed_pose:
		arm_r_target = 1.42
		arm_l_target = 1.02
	elif not grounded:
		arm_l_target = -0.50
		arm_r_target = -0.35
	if _weapon_id == "shotgun" and pump_back > 0.0 and not reloading:
		arm_l_target -= pump_back * 0.16

	# Idle breathing sway when standing still and unarmed.
	if grounded and not armed_pose and punch_t <= 0.0 and not reloading:
		var idle_amt: float = 1.0 - _move_blend
		var sway: float = sin(_idle_t * 1.7) * 0.045 * idle_amt
		arm_l_target += sway
		arm_r_target -= sway * 0.7
	var two_hand: float = 0.0
	if _weapon_id != "" and punch_t <= 0.0 and grounded:
		if armed_pose:
			two_hand = 1.0
		two_hand = maxf(two_hand, reload_env)
	var arm_blend: float = clampf(18.0 * delta, 0.0, 1.0)
	_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, arm_l_target, arm_blend)
	_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, arm_r_target, arm_blend)
	var z_blend: float = clampf(12.0 * delta, 0.0, 1.0)
	_arm_l.rotation.z = lerp_angle(_arm_l.rotation.z, 0.42 * two_hand, z_blend)
	_arm_r.rotation.z = lerp_angle(_arm_r.rotation.z, -0.08 * two_hand, z_blend)
	var kick: float = clampf(_recoil, 0.0, 2.0)
	if kick > 0.001 and not reloading:
		_arm_r.rotation.x += kick * 0.11
		_arm_l.rotation.x += kick * 0.055 * two_hand
	_update_weapon_pose(reloading, rp, reload_env, pump_back)


func _update_weapon_pose(reloading: bool, reload_progress: float, reload_env: float, pump_back: float) -> void:
	var slide_back: float = 0.0
	if _bolt_timer > 0.0 and _bolt_duration > 0.0:
		var bp: float = 1.0 - clampf(_bolt_timer / _bolt_duration, 0.0, 1.0)
		if bp < 0.32:
			slide_back = bp / 0.32
		else:
			slide_back = 1.0 - (bp - 0.32) / 0.68
		slide_back = clampf(slide_back, 0.0, 1.0)
	var mag_out: float = 0.0
	if reloading:
		mag_out = smoothstep(0.08, 0.28, reload_progress) * (1.0 - smoothstep(0.58, 0.82, reload_progress))
	if _pistol_slide != null:
		_pistol_slide.position = PISTOL_SLIDE_REST + Vector3(0.0, slide_back * 0.060, 0.0)
	if _smg_bolt != null:
		_smg_bolt.position = SMG_BOLT_REST + Vector3(0.0, slide_back * 0.060, 0.0)
	if _rifle_bolt != null:
		_rifle_bolt.position = RIFLE_BOLT_REST + Vector3(0.0, slide_back * 0.065, 0.0)
	if _shotgun_pump != null:
		_shotgun_pump.position = SHOTGUN_PUMP_REST + Vector3(0.0, pump_back * 0.110 + reload_env * 0.025, 0.0)
	if _pistol_mag != null:
		_pistol_mag.position = PISTOL_MAG_REST + Vector3(0.0, 0.025, 0.22) * mag_out
		_pistol_mag.rotation.x = -0.25 * mag_out
	if _smg_mag != null:
		_smg_mag.position = SMG_MAG_REST + Vector3(0.0, 0.020, 0.20) * mag_out
		_smg_mag.rotation.x = -0.28 * mag_out
	if _rifle_mag != null:
		_rifle_mag.position = RIFLE_MAG_REST + Vector3(0.0, 0.020, 0.21) * mag_out
		_rifle_mag.rotation.x = -0.25 * mag_out
	var active: Node3D = _active_weapon_node()
	if active != null:
		var kick: float = clampf(_recoil, -0.20, 2.0)
		active.position = Vector3(0.0, kick * 0.040, kick * 0.018 + reload_env * 0.06)
		active.rotation = Vector3(kick * 0.10 + reload_env * 0.42, 0.0, reload_env * 0.32)


## Getting out of a car: t = 1 just stepped out (ducked, arms forward),
## t = 0 standing upright. Feet stay on the ground.
func animate_exit(t: float) -> void:
	if _root == null:
		return
	_reset_action_parts()
	var k: float = clampf(t, 0.0, 1.0)
	_root.position.y = -0.28 * k
	_root.rotation.x = -0.36 * k
	_root.rotation.z = 0.12 * k
	_leg_l.rotation.x = 0.60 * k
	_leg_r.rotation.x = -0.30 * k
	_arm_l.rotation.x = 0.85 * k
	_arm_r.rotation.x = 0.55 * k
	_arm_l.rotation.z = 0.0
	_arm_r.rotation.z = 0.0
	_move_blend = 0.0


func animate_death(delta: float, t: float) -> void:
	if _root == null:
		return
	var k: float = clampf(t / 0.8, 0.0, 1.0)
	var eased: float = k * k * (3.0 - 2.0 * k)
	# buckle, then fall backwards onto the ground
	var blend: float = clampf(11.0 * delta, 0.0, 1.0)
	_root.rotation.x = lerpf(_root.rotation.x, -1.46 * eased, blend)
	_root.rotation.z = lerpf(_root.rotation.z, 0.16 * eased, blend)
	_root.position.y = -0.02 * eased
	var arm_blend: float = clampf(7.0 * delta, 0.0, 1.0)
	_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.60 * eased, arm_blend)
	_arm_r.rotation.x = lerpf(_arm_r.rotation.x, 0.70 * eased, arm_blend)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, 0.35 * eased, arm_blend)
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.35 * eased, arm_blend)
	_leg_l.rotation.x = lerpf(_leg_l.rotation.x, 0.22 * eased, arm_blend)
	_leg_r.rotation.x = lerpf(_leg_r.rotation.x, -0.10 * eased, arm_blend)
	_move_blend = 0.0


func reset_death() -> void:
	if _root == null:
		return
	_root.rotation = Vector3.ZERO
	_root.position.y = 0.0
	for limb: Node3D in [_arm_l, _arm_r, _leg_l, _leg_r]:
		if limb != null:
			limb.rotation = Vector3.ZERO
	_reset_action_parts()
	_move_blend = 0.0
