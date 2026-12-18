class_name PedMesh
extends Node3D
## Procedural pedestrian or police officer: jointed arms and legs with simple
## walk, panic, fight, punch and knocked-down poses. Each body part is one
## merged vertex-coloured mesh, so a ped is only 5 draw calls.

var _root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _phase: float = 0.0
var _move_blend: float = 0.0
var _down: bool = false
var _down_blend: float = 0.0


func _make_limb(parent: Node3D, position: Vector3, kit: MeshKit, node_name: String) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = node_name
	pivot.position = position
	parent.add_child(pivot)
	kit.commit(pivot, 0.78, 0.0, false, node_name + "Mesh")
	return pivot


func setup(jacket: Color, pants: Color, skin: Color, hair: Color, is_cop: bool) -> void:
	_root = Node3D.new()
	_root.name = "Rig"
	add_child(_root)

	var shirt_col: Color = Color(0.66, 0.68, 0.72) if not is_cop else Color(0.12, 0.16, 0.26)

	# Torso, hips, neck, head and hair/cap merged into one mesh (casts shadow).
	var body: MeshKit = MeshKit.new()
	body.box(Vector3(0.36, 0.22, 0.24), Vector3(0.0, 0.94, 0.0), pants)
	body.box(Vector3(0.44, 0.58, 0.26), Vector3(0.0, 1.32, 0.0), jacket)
	body.box(Vector3(0.13, 0.48, 0.03), Vector3(0.0, 1.32, -0.135), shirt_col)
	body.box(Vector3(0.54, 0.13, 0.27), Vector3(0.0, 1.53, 0.0), jacket.darkened(0.28))
	if is_cop:
		body.box(Vector3(0.455, 0.06, 0.275), Vector3(0.0, 1.24, 0.0), Color(0.82, 0.88, 0.30))
	body.box(Vector3(0.10, 0.10, 0.11), Vector3(0.0, 1.60, 0.0), skin)
	body.sphere(0.125, Vector3(0.0, 1.73, 0.0), skin, 10, 5)
	if is_cop:
		body.box(Vector3(0.27, 0.10, 0.28), Vector3(0.0, 1.84, 0.0), hair)
		body.box(Vector3(0.25, 0.03, 0.12), Vector3(0.0, 1.80, -0.16), hair)
	else:
		body.box(Vector3(0.27, 0.10, 0.28), Vector3(0.0, 1.835, 0.012), hair)
		body.box(Vector3(0.26, 0.16, 0.07), Vector3(0.0, 1.74, 0.115), hair)
	body.commit(_root, 0.78, 0.0, true, "Body")

	# Arms: sleeve and hand merged per arm.
	var arm_l_kit: MeshKit = MeshKit.new()
	arm_l_kit.box(Vector3(0.12, 0.52, 0.13), Vector3(0.0, -0.26, 0.0), jacket)
	arm_l_kit.box(Vector3(0.10, 0.12, 0.11), Vector3(0.0, -0.58, 0.0), skin)
	_arm_l = _make_limb(_root, Vector3(-0.29, 1.52, 0.0), arm_l_kit, "ArmLeft")
	var arm_r_kit: MeshKit = MeshKit.new()
	arm_r_kit.box(Vector3(0.12, 0.52, 0.13), Vector3(0.0, -0.26, 0.0), jacket)
	arm_r_kit.box(Vector3(0.10, 0.12, 0.11), Vector3(0.0, -0.58, 0.0), skin)
	_arm_r = _make_limb(_root, Vector3(0.29, 1.52, 0.0), arm_r_kit, "ArmRight")

	# Legs: trousers and shoe merged per leg.
	var leg_l_kit: MeshKit = MeshKit.new()
	leg_l_kit.box(Vector3(0.15, 0.76, 0.17), Vector3(0.0, -0.38, 0.0), pants)
	leg_l_kit.box(Vector3(0.16, 0.10, 0.26), Vector3(0.0, -0.81, -0.04), Color(0.035, 0.035, 0.04))
	_leg_l = _make_limb(_root, Vector3(-0.11, 0.86, 0.0), leg_l_kit, "LegLeft")
	var leg_r_kit: MeshKit = MeshKit.new()
	leg_r_kit.box(Vector3(0.15, 0.76, 0.17), Vector3(0.0, -0.38, 0.0), pants)
	leg_r_kit.box(Vector3(0.16, 0.10, 0.26), Vector3(0.0, -0.81, -0.04), Color(0.035, 0.035, 0.04))
	_leg_r = _make_limb(_root, Vector3(0.11, 0.86, 0.0), leg_r_kit, "LegRight")


func knock_down() -> void:
	_down = true


func animate(delta: float, speed: float, fighting: bool, punch_t: float, down: bool, panic: bool) -> void:
	if _root == null:
		return
	_down = down
	_down_blend = lerpf(_down_blend, 1.0 if _down else 0.0, clampf(8.0 * delta, 0.0, 1.0))
	_root.rotation.x = _down_blend * 1.42
	_root.position.y = _down_blend * 0.26
	if _down:
		_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, 0.35, clampf(8.0 * delta, 0.0, 1.0))
		_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, 0.55, clampf(8.0 * delta, 0.0, 1.0))
		_leg_l.rotation.x = lerp_angle(_leg_l.rotation.x, 0.12, clampf(8.0 * delta, 0.0, 1.0))
		_leg_r.rotation.x = lerp_angle(_leg_r.rotation.x, -0.10, clampf(8.0 * delta, 0.0, 1.0))
		return

	var moving: bool = speed > 0.2
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-12.0 * delta))
	if moving:
		_phase += delta * (5.2 + minf(speed, 5.0) * 1.5)
	var amp: float = 0.82 if panic else 0.55
	var swing: float = sin(_phase) * amp * _move_blend
	_leg_l.rotation.x = lerp_angle(_leg_l.rotation.x, swing, clampf(18.0 * delta, 0.0, 1.0))
	_leg_r.rotation.x = lerp_angle(_leg_r.rotation.x, -swing, clampf(18.0 * delta, 0.0, 1.0))

	var arm_l_target: float = -swing * 0.7 - 0.05
	var arm_r_target: float = swing * 0.7 - 0.05
	if fighting:
		arm_l_target = 1.15
		arm_r_target = 1.15
		if punch_t > 0.0:
			var pp: float = clampf(1.0 - punch_t / 0.30, 0.0, 1.0)
			arm_r_target = 0.35 + sin(pp * PI) * 1.4
	elif panic:
		arm_l_target = -0.9 + swing * 0.3
		arm_r_target = -0.9 - swing * 0.3
	var blend: float = clampf(16.0 * delta, 0.0, 1.0)
	_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, arm_l_target, blend)
	_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, arm_r_target, blend)
