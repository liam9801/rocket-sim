class_name PlayerMesh
extends Node3D
## Procedural on-foot character: jointed arms and legs, simple walk / sprint /
## crouch / aim / reload / punch poses, and a pistol or SMG held in the right hand.

const PUNCH_TIME: float = 0.32

var _root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _pistol: Node3D
var _smg: Node3D
var _shotgun: Node3D
var _rifle: Node3D
var _pistol_tip: Node3D
var _smg_tip: Node3D
var _shotgun_tip: Node3D
var _rifle_tip: Node3D
var _weapon_id: String = "pistol"

var _phase: float = 0.0
var _move_blend: float = 0.0
var _crouch_blend: float = 0.0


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

	# weapons are built along the arm axis (-Y) so they point forward when the
	# arm is raised to aim.
	_pistol = Node3D.new()
	_pistol.name = "Pistol"
	_arm_r.add_child(_pistol)
	_box(_pistol, Vector3(0.045, 0.12, 0.07), Vector3(0.0, -0.60, 0.03), gun_grip)
	_box(_pistol, Vector3(0.05, 0.24, 0.078), Vector3(0.0, -0.77, -0.045), gun_metal)
	_pistol_tip = Node3D.new()
	_pistol_tip.position = Vector3(0.0, -0.90, -0.045)
	_pistol.add_child(_pistol_tip)

	_smg = Node3D.new()
	_smg.name = "Smg"
	_arm_r.add_child(_smg)
	_box(_smg, Vector3(0.055, 0.34, 0.10), Vector3(0.0, -0.80, -0.04), gun_metal)
	_box(_smg, Vector3(0.03, 0.22, 0.03), Vector3(0.0, -1.08, -0.04), gun_metal)
	_box(_smg, Vector3(0.04, 0.18, 0.06), Vector3(0.0, -0.80, 0.07), gun_grip)
	_box(_smg, Vector3(0.035, 0.07, 0.10), Vector3(0.0, -0.55, 0.04), gun_grip)
	_smg_tip = Node3D.new()
	_smg_tip.position = Vector3(0.0, -1.20, -0.04)
	_smg.add_child(_smg_tip)

	# pump shotgun: long barrel, timber pump and stock
	var gun_wood: StandardMaterial3D = _mat(Color(0.42, 0.25, 0.12), 0.62)
	_shotgun = Node3D.new()
	_shotgun.name = "Shotgun"
	_arm_r.add_child(_shotgun)
	_box(_shotgun, Vector3(0.062, 0.62, 0.085), Vector3(0.0, -0.92, -0.045), gun_metal)
	_box(_shotgun, Vector3(0.08, 0.20, 0.11), Vector3(0.0, -0.84, -0.045), gun_wood)
	_box(_shotgun, Vector3(0.06, 0.20, 0.09), Vector3(0.0, -0.56, -0.01), gun_wood)
	_box(_shotgun, Vector3(0.05, 0.14, 0.08), Vector3(0.0, -0.62, 0.05), gun_wood)
	_shotgun_tip = Node3D.new()
	_shotgun_tip.position = Vector3(0.0, -1.25, -0.045)
	_shotgun.add_child(_shotgun_tip)

	# sporting rifle: longer barrel, magazine and stock
	_rifle = Node3D.new()
	_rifle.name = "Rifle"
	_arm_r.add_child(_rifle)
	_box(_rifle, Vector3(0.055, 0.58, 0.08), Vector3(0.0, -0.90, -0.045), gun_metal)
	_box(_rifle, Vector3(0.05, 0.20, 0.085), Vector3(0.0, -0.68, -0.02), gun_metal)
	_box(_rifle, Vector3(0.06, 0.24, 0.09), Vector3(0.0, -0.54, 0.04), gun_grip)
	_box(_rifle, Vector3(0.035, 0.06, 0.16), Vector3(0.0, -0.86, -0.10), gun_grip)
	_rifle_tip = Node3D.new()
	_rifle_tip.position = Vector3(0.0, -1.21, -0.045)
	_rifle.add_child(_rifle_tip)

	show_weapon("pistol")


func show_weapon(id: String) -> void:
	_weapon_id = id
	if _pistol != null:
		_pistol.visible = id == "pistol"
	if _smg != null:
		_smg.visible = id == "smg"
	if _shotgun != null:
		_shotgun.visible = id == "shotgun"
	if _rifle != null:
		_rifle.visible = id == "rifle"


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
	sprinting: bool, cover: bool, punch_t: float, reloading: bool
) -> void:
	if _root == null:
		return
	var moving: bool = grounded and speed > 0.15
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-12.0 * delta))
	if moving:
		_phase += delta * (5.5 + minf(speed, 6.2) * 1.25)
	var swing_amp: float = 0.85 if sprinting else 0.60
	var swing: float = sin(_phase) * swing_amp * _move_blend

	_crouch_blend = lerpf(_crouch_blend, 1.0 if cover else 0.0, 1.0 - exp(-14.0 * delta))
	_root.position.y = -0.34 * _crouch_blend
	var lean: float = 0.0
	if sprinting and moving:
		lean = -0.16
	elif cover:
		lean = -0.10
	_root.rotation.x = lerp_angle(_root.rotation.x, lean, 1.0 - exp(-10.0 * delta))

	var bend: float = 0.50 * _crouch_blend
	_leg_l.rotation.x = swing + bend
	_leg_r.rotation.x = -swing + bend

	var arm_l_target: float = -swing * 0.65 - 0.05
	var arm_r_target: float = swing * 0.65 - 0.20
	if reloading:
		arm_r_target = 0.55
		arm_l_target = 1.05
	elif punch_t > 0.0:
		var pp: float = clampf(1.0 - punch_t / PUNCH_TIME, 0.0, 1.0)
		arm_r_target = 0.15 + sin(pp * PI) * 1.65
		arm_l_target = -0.40
	elif armed_pose:
		arm_r_target = 1.42
		arm_l_target = 1.02
	elif not grounded:
		arm_l_target = -0.50
		arm_r_target = -0.35
	var arm_blend: float = clampf(18.0 * delta, 0.0, 1.0)
	_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, arm_l_target, arm_blend)
	_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, arm_r_target, arm_blend)


## Getting out of a car: t = 1 just stepped out (ducked, arms forward),
## t = 0 standing upright. Feet stay on the ground.
func animate_exit(t: float) -> void:
	if _root == null:
		return
	var k: float = clampf(t, 0.0, 1.0)
	_root.position.y = -0.28 * k
	_root.rotation.x = -0.36 * k
	_root.rotation.z = 0.12 * k
	_leg_l.rotation.x = 0.60 * k
	_leg_r.rotation.x = -0.30 * k
	_arm_l.rotation.x = 0.85 * k
	_arm_r.rotation.x = 0.55 * k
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
	_move_blend = 0.0
