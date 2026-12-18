class_name PedMesh
extends Node3D
## Procedural pedestrian or police officer: jointed arms and legs with simple
## walk, panic, fight, punch and knocked-down poses.

var _root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _phase: float = 0.0
var _move_blend: float = 0.0
var _down: bool = false
var _down_blend: float = 0.0


func _mat(color: Color, roughness: float = 0.85, metallic: float = 0.0) -> StandardMaterial3D:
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
	parent.add_child(instance)
	return instance


func setup(jacket: Color, pants: Color, skin: Color, hair: Color, is_cop: bool) -> void:
	_root = Node3D.new()
	_root.name = "Rig"
	add_child(_root)

	var jacket_mat: StandardMaterial3D = _mat(jacket, 0.76)
	var jacket_dark: StandardMaterial3D = _mat(jacket.darkened(0.28), 0.8)
	var pants_mat: StandardMaterial3D = _mat(pants, 0.88)
	var skin_mat: StandardMaterial3D = _mat(skin, 0.7)
	var hair_mat: StandardMaterial3D = _mat(hair, 0.92)
	var shoes_mat: StandardMaterial3D = _mat(Color(0.035, 0.035, 0.04), 0.62)
	var shirt_mat: StandardMaterial3D = _mat(Color(0.66, 0.68, 0.72), 0.8) if not is_cop else _mat(Color(0.12, 0.16, 0.26), 0.8)

	_box(_root, Vector3(0.36, 0.22, 0.24), Vector3(0.0, 0.94, 0.0), pants_mat)
	_box(_root, Vector3(0.44, 0.58, 0.26), Vector3(0.0, 1.32, 0.0), jacket_mat)
	_box(_root, Vector3(0.13, 0.48, 0.03), Vector3(0.0, 1.32, -0.135), shirt_mat)
	_box(_root, Vector3(0.54, 0.13, 0.27), Vector3(0.0, 1.53, 0.0), jacket_dark)
	if is_cop:
		# high-visibility police stripe across the vest
		var hi_vis: StandardMaterial3D = _mat(Color(0.82, 0.88, 0.30), 0.6)
		_box(_root, Vector3(0.455, 0.06, 0.275), Vector3(0.0, 1.24, 0.0), hi_vis)
	_box(_root, Vector3(0.10, 0.10, 0.11), Vector3(0.0, 1.60, 0.0), skin_mat)

	var head: MeshInstance3D = MeshInstance3D.new()
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.125
	head_mesh.height = 0.25
	head_mesh.radial_segments = 12
	head_mesh.rings = 6
	head.mesh = head_mesh
	head.position = Vector3(0.0, 1.73, 0.0)
	head.material_override = skin_mat
	_root.add_child(head)
	if is_cop:
		# police cap with brim
		_box(_root, Vector3(0.27, 0.10, 0.28), Vector3(0.0, 1.84, 0.0), hair_mat)
		_box(_root, Vector3(0.25, 0.03, 0.12), Vector3(0.0, 1.80, -0.16), hair_mat)
	else:
		_box(_root, Vector3(0.27, 0.10, 0.28), Vector3(0.0, 1.835, 0.012), hair_mat)
		_box(_root, Vector3(0.26, 0.16, 0.07), Vector3(0.0, 1.74, 0.115), hair_mat)

	_arm_l = Node3D.new()
	_arm_l.position = Vector3(-0.29, 1.52, 0.0)
	_root.add_child(_arm_l)
	_arm_r = Node3D.new()
	_arm_r.position = Vector3(0.29, 1.52, 0.0)
	_root.add_child(_arm_r)
	for arm: Node3D in [_arm_l, _arm_r]:
		_box(arm, Vector3(0.12, 0.52, 0.13), Vector3(0.0, -0.26, 0.0), jacket_mat)
		_box(arm, Vector3(0.10, 0.12, 0.11), Vector3(0.0, -0.58, 0.0), skin_mat)

	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.11, 0.86, 0.0)
	_root.add_child(_leg_l)
	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.11, 0.86, 0.0)
	_root.add_child(_leg_r)
	for leg: Node3D in [_leg_l, _leg_r]:
		_box(leg, Vector3(0.15, 0.76, 0.17), Vector3(0.0, -0.38, 0.0), pants_mat)
		_box(leg, Vector3(0.16, 0.10, 0.26), Vector3(0.0, -0.81, -0.04), shoes_mat)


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
