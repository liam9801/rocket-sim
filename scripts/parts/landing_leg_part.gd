class_name LandingLegPart
extends RocketPart
## Deployable radial landing leg.
##
## The leg hangs from a pivot at the top of the part. Stowed, the strut folds up
## alongside the hull; deployed, it swings down and out so the foot pad sits below
## the engine plane. The flight controller only reads `is_deployed()` for the
## touchdown tolerance, so an undeployed leg means a much slower contact speed.

## Folded-up angle, measured so the strut lies along the hull.
const STOWED_ANGLE := 2.70
## Deployed angle: the foot swings out and down.
const DEPLOYED_ANGLE := 0.35
const DEPLOY_TIME := 0.55

var _pivot: Node3D
var _deployed: bool = false
var _tween: Tween


func _build_visuals() -> void:
	if data == null:
		return
	var height: float = data.height_m

	# Mounting bracket bolted to the tank skin.
	_add_box(
		"Mount",
		Vector3(0.44, 0.44, 0.52),
		Vector3(0.05, height * 0.95, 0.0),
		data.accent_color
	)

	_pivot = Node3D.new()
	_pivot.name = "LegPivot"
	_pivot.position = Vector3(0.10, height * 0.94, 0.0)
	add_child(_pivot)

	# Main strut, hydraulic piston and foot pad all live under the pivot.
	_add_pivot_box(
		"Strut",
		Vector3(0.24, height * 0.84, 0.24),
		Vector3(0.0, -height * 0.42, 0.0),
		data.body_color
	)
	_add_pivot_box(
		"Piston",
		Vector3(0.16, height * 0.36, 0.16),
		Vector3(0.02, -height * 0.28, 0.09),
		data.accent_color
	)
	_add_pivot_box(
		"Foot",
		Vector3(0.64, 0.14, 0.74),
		Vector3(0.0, -height * 0.86, 0.0),
		data.accent_color
	)
	_add_pivot_box(
		"Brace",
		Vector3(0.10, height * 0.34, 0.10),
		Vector3(0.02, -height * 0.60, -0.10),
		data.body_color
	)
	_pivot.rotation.z = STOWED_ANGLE


## Swings the leg between stowed and deployed, animating the pivot.
func set_deployed(value: bool) -> void:
	_deployed = value
	if _pivot == null:
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	var target: float = DEPLOYED_ANGLE if value else STOWED_ANGLE
	if not is_inside_tree():
		_pivot.rotation.z = target
		return
	_tween = create_tween()
	_tween.tween_property(_pivot, "rotation:z", target, DEPLOY_TIME) \
		.set_trans(Tween.TRANS_CUBIC) \
		.set_ease(Tween.EASE_OUT)


func is_deployed() -> bool:
	return _deployed


func _add_pivot_box(
	node_name: String,
	box_size: Vector3,
	center: Vector3,
	color: Color
) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = center
	instance.material_override = make_material(color, 0.75, 0.35)
	_pivot.add_child(instance)
	return instance
