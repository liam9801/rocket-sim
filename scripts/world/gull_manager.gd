class_name GullManager
extends Node3D
## A loose squadron of seagulls wheeling over the foreshore. The flock
## centre drifts after Liam (gulls follow the chip boats everywhere in Port
## Melbourne), wings flapping in short bursts between glides.

const GULL_COUNT: int = 6
const ORBIT_MIN_R: float = 14.0
const ORBIT_MAX_R: float = 38.0
const HEIGHT_MIN: float = 16.0
const HEIGHT_MAX: float = 26.0

var player: Player

var _gulls: Array = []
var _centre: Vector3 = Vector3.ZERO
var _ready_done: bool = false


func _build_gull() -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Gull"
	var white: Color = Color(0.94, 0.95, 0.96)
	var grey: Color = Color(0.72, 0.75, 0.78)
	var kit: MeshKit = MeshKit.new()
	# body and head
	kit.box(Vector3(0.16, 0.14, 0.52), Vector3.ZERO, white)
	kit.sphere(0.09, Vector3(0.0, 0.05, -0.30), white, 8, 6)
	kit.box(Vector3(0.16, 0.03, 0.07), Vector3(0.0, -0.05, -0.40), Color(0.92, 0.62, 0.12))
	# tail fan
	kit.box(Vector3(0.24, 0.02, 0.16), Vector3(0.0, 0.02, 0.32), grey)
	kit.commit(root, 0.85, 0.0, false, "GullMesh")
	# wings on shoulder pivots so they can flap
	for sx: float in [-1.0, 1.0]:
		var pivot: Node3D = Node3D.new()
		pivot.name = "WingL" if sx < 0.0 else "WingR"
		pivot.position = Vector3(sx * 0.07, 0.06, 0.0)
		root.add_child(pivot)
		var wkit: MeshKit = MeshKit.new()
		wkit.box(Vector3(0.88, 0.025, 0.24), Vector3(sx * 0.46, 0.0, 0.02), grey)
		wkit.box(Vector3(0.30, 0.025, 0.20), Vector3(sx * 0.98, 0.0, 0.05), white)
		wkit.commit(pivot, 0.85, 0.0, false, "WingMesh")
	return root


func _process(delta: float) -> void:
	if player == null:
		return
	if not _ready_done:
		_ready_done = true
		_centre = player.global_position
		for i in range(GULL_COUNT):
			var gull: Node3D = _build_gull()
			add_child(gull)
			_gulls.append({
				"node": gull,
				"angle": randf() * TAU,
				"radius": randf_range(ORBIT_MIN_R, ORBIT_MAX_R),
				"height": randf_range(HEIGHT_MIN, HEIGHT_MAX),
				"speed": randf_range(0.16, 0.30) * (1.0 if randf() < 0.6 else -1.0),
				"phase": randf() * TAU,
				"flap_phase": randf() * TAU,
			})
	# The flock loiters over Liam's shoulder, drifting slowly his way.
	var pp: Vector3 = player.global_position
	_centre = _centre.lerp(pp + Vector3(25.0, 0.0, -35.0), 1.0 - exp(-0.05 * delta))
	var ground_y: float = WorldData.driving_surface_height(Vector2(_centre.x, _centre.z))
	var t: float = float(Time.get_ticks_msec()) * 0.001
	for g: Dictionary in _gulls:
		var node: Node3D = g["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var ang: float = float(g["angle"]) + float(g["speed"]) * delta
		g["angle"] = ang
		var radius: float = float(g["radius"])
		var pos: Vector3 = _centre + Vector3(cos(ang) * radius, float(g["height"]) + sin(t * 0.6 + float(g["phase"])) * 2.0, sin(ang) * radius)
		pos.y = maxf(pos.y, ground_y + 10.0)
		node.global_position = pos
		var dir_sign: float = signf(float(g["speed"]))
		var dir2: Vector2 = Vector2(-sin(ang), cos(ang)) * dir_sign
		node.rotation = Vector3(0.0, atan2(-dir2.x, -dir2.y), dir_sign * 0.22)
		# flap in bursts: full wingbeats for a few seconds, then a glide
		var flap_env: float = 0.5 + 0.5 * sin(t * 0.45 + float(g["phase"]))
		var beat: float = sin(t * 9.0 + float(g["flap_phase"])) * lerpf(0.12, 0.75, flap_env * flap_env)
		var wl: Node3D = node.get_node_or_null("WingL") as Node3D
		var wr: Node3D = node.get_node_or_null("WingR") as Node3D
		if wl != null:
			wl.rotation.z = beat
		if wr != null:
			wr.rotation.z = -beat
