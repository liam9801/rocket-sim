class_name TramManager
extends Node3D
## Trams gliding along the real rail polylines: the Bay Street corridor and
## the long freight lines run end to end, ping-ponging with a short dwell at
## each terminus. Bodies are frozen rigids moved by hand (the traffic trick),
## so a tram is a single draw call glued to its rails.

const TRAM_COUNT: int = 2
const TRAM_SPEED: float = 8.5
const TRAM_RECYCLE_DIST: float = 1500.0
const MIN_ROUTE_LEN: float = 1200.0
const DWELL_TIME: float = 5.0

var player: Player

var _routes: Array = []
var _trams: Array = []
var _lamp_head_mat: StandardMaterial3D = null
var _lamp_tail_mat: StandardMaterial3D = null
var _ready_done: bool = false


## Pick the longest rail polylines as tram routes (the up/down pair of the
## main corridor wins, which is exactly right: one tram each way).
func _ensure_routes() -> void:
	if _ready_done:
		return
	_ready_done = true
	var cands: Array = []
	for pts: PackedVector2Array in WorldData.rails:
		if pts.size() < 2:
			continue
		var cum: PackedFloat32Array = PackedFloat32Array()
		cum.append(0.0)
		var total: float = 0.0
		for i in range(1, pts.size()):
			total += pts[i - 1].distance_to(pts[i])
			cum.append(total)
		if total >= MIN_ROUTE_LEN:
			cands.append([total, pts, cum])
	cands.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for i in range(mini(TRAM_COUNT, cands.size())):
		var c: Array = cands[i] as Array
		_routes.append({"pts": c[1], "cum": c[2], "total": float(c[0])})


## Position/direction at arc length s along a route.
func _sample(route: Dictionary, s: float) -> Array:
	var pts: PackedVector2Array = route["pts"] as PackedVector2Array
	var cum: PackedFloat32Array = route["cum"] as PackedFloat32Array
	var total: float = float(route["total"])
	var sc: float = clampf(s, 0.0, total)
	var lo: int = 0
	var hi: int = cum.size() - 1
	while lo < hi - 1:
		var mid: int = (lo + hi) / 2
		if cum[mid] <= sc:
			lo = mid
		else:
			hi = mid
	var seg_len: float = maxf(0.001, cum[hi] - cum[lo])
	var f: float = (sc - cum[lo]) / seg_len
	var pos: Vector2 = pts[lo].lerp(pts[hi], f)
	var dirv: Vector2 = (pts[hi] - pts[lo]).normalized()
	if dirv == Vector2.ZERO:
		dirv = Vector2(0.0, -1.0)
	return [pos, dirv]


## Coarse nearest-point search along a route (20 m steps is plenty here).
func _nearest_s(route: Dictionary, target: Vector2) -> float:
	var total: float = float(route["total"])
	var best_s: float = 0.0
	var best_d: float = INF
	var s: float = 0.0
	while s <= total:
		var smp: Array = _sample(route, s)
		var p: Vector2 = smp[0] as Vector2
		var d: float = p.distance_squared_to(target)
		if d < best_d:
			best_d = d
			best_s = s
		s += 20.0
	return best_s


func _build_tram() -> RigidBody3D:
	var body: RigidBody3D = RigidBody3D.new()
	body.mass = 25.0
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0.0, 1.2, 0.0)
	body.freeze = true
	body.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	body.axis_lock_linear_y = true
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	body.gravity_scale = 0.0
	body.can_sleep = false
	body.linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.angular_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	body.linear_damp = 1.0
	body.angular_damp = 1.7
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(2.50, 3.00, 14.20)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 1.85, 0.0)
	body.add_child(collision)

	var kit: MeshKit = MeshKit.new()
	var green: Color = Color(0.06, 0.42, 0.24)
	var green_dark: Color = Color(0.04, 0.28, 0.16)
	var cream: Color = Color(0.92, 0.88, 0.74)
	var glass: Color = Color(0.08, 0.12, 0.16)
	var dark: Color = Color(0.05, 0.05, 0.055)
	var roof_c: Color = Color(0.72, 0.73, 0.74)
	var head_c: Color = Color(0.96, 0.95, 0.86)
	var tail_c: Color = Color(0.80, 0.08, 0.06)
	# skirt and bogies
	kit.box(Vector3(2.45, 0.70, 13.80), Vector3(0.0, 0.62, 0.0), dark)
	for sz: float in [-4.60, 4.60]:
		kit.box(Vector3(2.00, 0.55, 2.30), Vector3(0.0, 0.38, sz), dark)
		for sx: float in [-0.95, 0.95]:
			kit.cylinder(0.34, 0.20, Vector3(sx, 0.34, sz - 0.75), dark, 10, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(0.34, 0.20, Vector3(sx, 0.34, sz + 0.75), dark, 10, Vector3(0.0, 0.0, PI * 0.5))
	# main body, cream band, window strip and roof
	kit.box(Vector3(2.50, 1.55, 14.00), Vector3(0.0, 1.78, 0.0), green)
	kit.box(Vector3(2.54, 0.30, 14.00), Vector3(0.0, 2.62, 0.0), cream)
	kit.box(Vector3(2.56, 0.88, 13.30), Vector3(0.0, 2.08, 0.0), glass)
	kit.box(Vector3(2.20, 0.24, 13.40), Vector3(0.0, 2.88, 0.0), roof_c)
	# door panels (pair of leaves each side)
	for sx: float in [-1.27, 1.27]:
		for sz: float in [-4.90, 3.60]:
			kit.box(Vector3(0.04, 1.80, 1.25), Vector3(sx, 1.55, sz), green_dark)
			kit.box(Vector3(0.05, 0.70, 1.05), Vector3(sx, 2.05, sz), glass)
	# cab front: windscreen, destination box, headlights; rear: window + tail lights
	kit.box(Vector3(2.24, 1.05, 0.06), Vector3(0.0, 2.05, -7.03), glass)
	kit.box(Vector3(1.30, 0.28, 0.05), Vector3(0.0, 2.72, -7.03), Color(0.95, 0.85, 0.55))
	for sx: float in [-0.82, 0.82]:
		kit.box(Vector3(0.34, 0.24, 0.05), Vector3(sx, 1.32, -7.03), head_c)
	kit.box(Vector3(2.24, 0.90, 0.06), Vector3(0.0, 2.05, 7.03), glass)
	for sx: float in [-0.95, 0.95]:
		kit.box(Vector3(0.30, 0.20, 0.05), Vector3(sx, 1.25, 7.03), tail_c)
	# pantograph
	kit.box(Vector3(1.45, 0.05, 0.32), Vector3(0.0, 3.42, 0.0), dark)
	kit.box(Vector3(0.07, 0.85, 0.07), Vector3(-0.45, 3.10, 0.0), dark, Vector3(0.0, 0.0, 0.55))
	kit.box(Vector3(0.07, 0.85, 0.07), Vector3(0.45, 3.10, 0.0), dark, Vector3(0.0, 0.0, -0.55))
	kit.box(Vector3(0.07, 0.85, 0.07), Vector3(-0.45, 3.10, 0.0), dark, Vector3(0.55, 0.0, 0.0))
	kit.box(Vector3(0.07, 0.85, 0.07), Vector3(0.45, 3.10, 0.55), dark, Vector3(-0.55, 0.0, 0.0))
	kit.box(Vector3(0.50, 0.18, 0.60), Vector3(0.0, 3.02, 0.0), roof_c)
	kit.commit(body, 0.42, 0.18, true, "TramMesh")
	# Glowing end lamps (separate so the lit end can swap with direction).
	if _lamp_head_mat == null:
		_lamp_head_mat = StandardMaterial3D.new()
		_lamp_head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamp_head_mat.albedo_color = Color(2.1, 2.0, 1.7)
		_lamp_tail_mat = StandardMaterial3D.new()
		_lamp_tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_lamp_tail_mat.albedo_color = Color(2.2, 0.25, 0.2)
	var lamp_specs: Array = [
		["HeadLampFront", Vector3(0.0, 1.32, -7.06), _lamp_head_mat],
		["TailLampFront", Vector3(0.0, 0.98, -7.06), _lamp_tail_mat],
		["HeadLampRear", Vector3(0.0, 1.32, 7.06), _lamp_head_mat],
		["TailLampRear", Vector3(0.0, 0.98, 7.06), _lamp_tail_mat],
	]
	for spec_l: Array in lamp_specs:
		var lamp_i := MeshInstance3D.new()
		lamp_i.name = String(spec_l[0])
		var lm := BoxMesh.new()
		lm.size = Vector3(1.9, 0.26, 0.05)
		lamp_i.mesh = lm
		lamp_i.material_override = spec_l[2] as Material
		lamp_i.position = spec_l[1] as Vector3
		lamp_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(lamp_i)
	return body


func _place(t: Dictionary) -> void:
	var body: RigidBody3D = t["body"] as RigidBody3D
	if body == null or not is_instance_valid(body):
		return
	var smp: Array = _sample(t["route"] as Dictionary, float(t["s"]))
	var pos: Vector2 = smp[0] as Vector2
	var dirv: Vector2 = smp[1] as Vector2
	body.global_position = Vector3(pos.x, WorldData.driving_surface_height(pos) + 0.05, pos.y)
	body.rotation.y = atan2(-dirv.x, -dirv.y)


func _physics_process(delta: float) -> void:
	if not WorldData.loaded or player == null:
		return
	_ensure_routes()
	if _routes.is_empty():
		return
	var ppos: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	if _trams.is_empty():
		for i in range(mini(TRAM_COUNT, _routes.size())):
			var route: Dictionary = _routes[i] as Dictionary
			var body: RigidBody3D = _build_tram()
			add_child(body)
			var s0: float = _nearest_s(route, ppos)
			var total: float = float(route["total"])
			var start_s: float = clampf(s0 + randf_range(-500.0, 500.0), 10.0, total - 10.0)
			var t: Dictionary = {
				"body": body, "route": route, "s": start_s,
				"dir": 1.0 if randf() < 0.5 else -1.0, "dwell": 0.0,
			}
			_trams.append(t)
			_place(t)
		return
	for t: Dictionary in _trams:
		var body: RigidBody3D = t["body"] as RigidBody3D
		if body == null or not is_instance_valid(body):
			continue
		if float(t["dwell"]) > 0.0:
			t["dwell"] = float(t["dwell"]) - delta
		else:
			var route: Dictionary = t["route"] as Dictionary
			var total: float = float(route["total"])
			var ns: float = float(t["s"]) + float(t["dir"]) * TRAM_SPEED * delta
			if ns >= total:
				ns = total
				t["dir"] = -1.0
				t["dwell"] = DWELL_TIME
			elif ns <= 0.0:
				ns = 0.0
				t["dir"] = 1.0
				t["dwell"] = DWELL_TIME
			t["s"] = ns
			_place(t)
		# A tram left far behind the player jumps back onto the part of its
		# route nearest them, so the corridor stays alive wherever you are.
		var tp: Vector3 = body.global_position
		var fwd_t: bool = float(t["dir"]) > 0.0
		var hl_f: MeshInstance3D = body.get_node_or_null("HeadLampFront") as MeshInstance3D
		if hl_f != null:
			hl_f.visible = fwd_t
		var tl_f: MeshInstance3D = body.get_node_or_null("TailLampFront") as MeshInstance3D
		if tl_f != null:
			tl_f.visible = not fwd_t
		var hl_r: MeshInstance3D = body.get_node_or_null("HeadLampRear") as MeshInstance3D
		if hl_r != null:
			hl_r.visible = not fwd_t
		var tl_r: MeshInstance3D = body.get_node_or_null("TailLampRear") as MeshInstance3D
		if tl_r != null:
			tl_r.visible = fwd_t
		var bell_cd: float = float(t.get("bell_t", 0.0)) - delta
		t["bell_t"] = bell_cd
		if bell_cd <= 0.0:
			var pdist: float = Vector2(tp.x, tp.z).distance_to(ppos)
			if pdist < 45.0:
				Sfx.play(body, "tram_bell", clampf(-6.0 - pdist * 0.15, -24.0, -6.0), 1.0)
				t["bell_t"] = 6.0
		if Vector2(tp.x, tp.z).distance_to(ppos) > TRAM_RECYCLE_DIST:
			var route2: Dictionary = t["route"] as Dictionary
			var ns2: float = _nearest_s(route2, ppos)
			var smp2: Array = _sample(route2, ns2)
			if (smp2[0] as Vector2).distance_to(ppos) < 1000.0:
				t["s"] = clampf(ns2 + 250.0 * float(t["dir"]), 5.0, float(route2["total"]) - 5.0)
				t["dwell"] = 0.0
				_place(t)
