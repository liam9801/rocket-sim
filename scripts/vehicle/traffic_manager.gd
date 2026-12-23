class_name TrafficManager
extends Node3D
## Ambient traffic: cars cruise the real street graph near the player, turning at
## junctions, keeping left (Australian rules) and following each other. Each car
## is one merged mesh (one draw call) with a visible driver (and often a
## passenger). Cars are frozen rigid bodies while they drive, so they cost
## nothing; a real hit with Liam's car sets the hit car free as a dynamic body
## that slides, spins and can be pushed again before it rejoins the road or
## stays as a wreck.

signal crashed(strength: float)

const LOW_CARS: int = 10
const HIGH_CARS: int = 16
const MAX_CARS: int = HIGH_CARS
## Kerbside parked cars: permanent set dressing that Liam can also steal.
const PARKED_COUNT: int = 12
const CULL_DISTANCE: float = 900.0
## Cars farther than this from the player are replaced by fresh ones ahead, so
## the same cars stay around Liam instead of drifting off across the map.
const RECYCLE_DISTANCE: float = 330.0
const SPAWN_RADIUS: float = 420.0
## Roads are collected in a radius around the player, then a weighted pick
## chooses where a car appears: mostly on the road ahead when Liam is driving.
const SPAWN_SCAN_RADIUS: float = 300.0
const SPAWN_MIN_DIST: float = 34.0
const SPAWN_MAX_DIST: float = 270.0
const SPAWN_AHEAD_MIN: float = 55.0
const SPAWN_AHEAD_MAX: float = 215.0
## Never spawn a car closer than this to another traffic car.
const SPAWN_CLEARANCE: float = 11.5
## Evade/follow decisions run every Nth physics tick per car (20 Hz at 60 Hz
## physics), staggered by phase; movement integration still runs every tick.
const THINK_TICKS: int = 3
## Same-lane following: look this far ahead (metres) and keep this gap.
const FOLLOW_GAP: float = 8.5
const FOLLOW_LANE_WIDTH: float = 1.7
# ---- hit cars (dynamic rigid bodies) ----
const TRAFFIC_MASS: float = 1250.0
## A hit car settles and rejoins the road below this speed for this long.
const FREE_SETTLE_SPEED: float = 0.55
const FREE_SETTLE_TIME: float = 0.45
const FREE_MAX_TIME: float = 6.0
## Wrecks that cannot rejoin the road stay this long, then the spawner
## replaces them.
const WRECK_LIFETIME: float = 40.0

const SHIRTS: Array[Color] = [
	Color(0.16, 0.20, 0.28), Color(0.38, 0.12, 0.12), Color(0.14, 0.28, 0.20),
	Color(0.48, 0.44, 0.36), Color(0.20, 0.20, 0.22), Color(0.56, 0.34, 0.12),
]
const SKIN_TONES: Array[Color] = [
	Color(0.78, 0.58, 0.46), Color(0.66, 0.46, 0.34), Color(0.88, 0.69, 0.56),
	Color(0.52, 0.35, 0.25),
]

const PAINTS: Array[Color] = [
	Color(0.82, 0.82, 0.84),
	Color(0.10, 0.11, 0.13),
	Color(0.55, 0.57, 0.60),
	Color(0.42, 0.08, 0.10),
	Color(0.10, 0.22, 0.42),
	Color(0.72, 0.70, 0.64),
	Color(0.85, 0.72, 0.12),
	Color(0.92, 0.92, 0.90),
	Color(0.16, 0.30, 0.22),
	Color(0.60, 0.32, 0.12),
	Color(0.24, 0.25, 0.28),
	Color(0.48, 0.66, 0.78),
]

var target: Node3D
var player_car: Car
## Set by Game; drives lamp-glow brightness at night.
var sky: SkyController
var max_cars: int = MAX_CARS

var _cars: Array[Dictionary] = []
var _parked_built: bool = false
var _signalled_car: Car = null
var _spawn_timer: float = 0.0
var _debug: bool = false
var _debug_timer: float = 0.0
var _spawn_attempts: int = 0
var _spawn_fails: int = 0
var _recycled: int = 0
var _junction_turns: int = 0
var _u_turns: int = 0
var _tick_frame: int = 0
## Shared lamp-glow materials for every traffic car (one draw call each).
var _lamp_head_mat: StandardMaterial3D = null
var _lamp_tail_mat: StandardMaterial3D = null
var _lamp_pool_mat: StandardMaterial3D = null
var _lamp_ind_mat: StandardMaterial3D = null
var _lamp_t: float = 0.0
var _horn_cd_global: float = 0.0
var _shard_pool: Array[Dictionary] = []
var _puff_pool: Array[Dictionary] = []
var _fx_ready: bool = false
var _fx_glass_mesh: PrismMesh = null
var _fx_debris_mesh: BoxMesh = null
var _fx_puff_mesh: SphereMesh = null
var _fx_glass_mat: StandardMaterial3D = null
var _fx_debris_mat: StandardMaterial3D = null
var _fx_smoke_mat: StandardMaterial3D = null
var _fx_dust_mat: StandardMaterial3D = null


func _ready() -> void:
	_debug = "--trafficdebug" in OS.get_cmdline_user_args() or "--trafficdebug" in OS.get_cmdline_args()


## Cheap snapshot of the ambient traffic, used by probes and tests.
func debug_stats() -> Dictionary:
	var origin_pos: Vector3 = target.global_position if target != null and is_instance_valid(target) else Vector3.ZERO
	var origin: Vector2 = Vector2(origin_pos.x, origin_pos.z)
	var moving: int = 0
	var near_30: int = 0
	var near_120: int = 0
	var on_road: int = 0
	var oneway_bad: int = 0
	var speed_sum: float = 0.0
	var max_stuck: float = 0.0
	var max_dist: float = 0.0
	for entry: Dictionary in _cars:
		var body: RigidBody3D = entry["body"] as RigidBody3D
		if not is_instance_valid(body):
			continue
		var p: Vector2 = Vector2(body.global_position.x, body.global_position.z)
		var d: float = p.distance_to(origin)
		var sp: float = float(entry.get("cur_speed", 0.0))
		if sp > 1.0 and not bool(entry.get("wreck", false)) and not bool(entry.get("free", false)):
			moving += 1
		if d <= 30.0:
			near_30 += 1
		if d <= 120.0:
			near_120 += 1
		max_dist = maxf(max_dist, d)
		max_stuck = maxf(max_stuck, float(entry.get("stuck_time", 0.0)))
		speed_sum += sp
		var road: RoadData = entry["road"] as RoadData
		var cp: Dictionary = road.closest_point(p)
		if float(cp["distance"]) <= maxf(road.width * 0.5 + 2.5, 5.0):
			on_road += 1
		if road.oneway and float(entry["dir"]) < 0.0:
			oneway_bad += 1
	return {
		"cars": _cars.size(),
		"parked": _cars.size() - _driving_count(),
		"moving": moving,
		"near_30m": near_30,
		"near_120m": near_120,
		"avg_speed": speed_sum / float(maxi(_cars.size(), 1)),
		"max_stuck_time": max_stuck,
		"max_dist": max_dist,
		"valid_on_road": on_road,
		"oneway_bad": oneway_bad,
		"spawn_attempts": _spawn_attempts,
		"spawn_fails": _spawn_fails,
		"recycled": _recycled,
		"junction_turns": _junction_turns,
		"u_turns": _u_turns,
	}


## World position of a traffic car. A frozen rigid body moves only when its
## transform is set on a physics step, so keep the placed point ourselves for
## logic.
func _entry_pos(entry: Dictionary) -> Vector2:
	if entry.has("world_pos"):
		return entry["world_pos"] as Vector2
	var body: RigidBody3D = entry["body"] as RigidBody3D
	if is_instance_valid(body):
		return Vector2(body.global_position.x, body.global_position.z)
	return Vector2.INF


## Contact reported by Liam's car. Remember the hit; it is applied at the start
## of the next physics step, outside the solver callback.
func _on_player_contact(other: Object, closing: float, rel_velocity: Vector3, point: Vector3) -> void:
	if other == null or closing < 0.8:
		return
	var index: int = _entry_index_for_body(other)
	if index < 0:
		return
	var entry: Dictionary = _cars[index]
	if bool(entry.get("free", false)) or bool(entry.get("wreck", false)) or bool(entry.get("dead", false)):
		return
	if float(entry.get("hit_cd", 0.0)) > 0.0:
		return
	var body: RigidBody3D = entry["body"] as RigidBody3D
	var tpos: Vector2 = _entry_pos(entry)
	var ppos: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z) if player_car != null else tpos - Vector2(rel_velocity.x, rel_velocity.z)
	var away: Vector2 = tpos - ppos
	if away.length_squared() < 0.01:
		away = Vector2(rel_velocity.x, rel_velocity.z)
	if away.length_squared() < 0.01:
		away = Vector2(1.0, 0.0)
	away = away.normalized()
	var old: Dictionary = entry.get("pending", {}) as Dictionary
	if not old.is_empty() and float(old.get("closing", 0.0)) >= closing:
		return
	entry["pending"] = {"closing": closing, "rel": rel_velocity, "away": away, "point": point}


func _entry_index_for_body(other: Object) -> int:
	for i in range(_cars.size()):
		if _cars[i].get("body") == other:
			return i
	return -1


## Yaw rate (rad/s, signed) for a freed traffic car hit at `hit_point` with
## Liam's relative velocity `rel` at `closing` m/s. The torque comes from where
## the contact was, so a corner clip turns the car and a square rear-end shunts
## it mostly straight ahead. The fallback sign uses the push direction when the
## contact point is not known. Pure, so the self-test can check both cases.
static func hit_spin_rate(body_xf: Transform3D, hit_point: Vector3, rel: Vector3, away: Vector2, closing: float) -> float:
	var rel2: Vector2 = Vector2(rel.x, rel.z)
	var spin_sign: float = 1.0 if rel2.cross(away) > 0.0 else -1.0
	var spin_mag: float = clampf(0.30 + closing * 0.09, 0.3, 2.2)
	if hit_point != Vector3.ZERO:
		var inv: Transform3D = body_xf.affine_inverse()
		var local_hit: Vector3 = inv * hit_point
		var local_rel: Vector3 = inv.basis * rel
		var torque: float = local_hit.z * local_rel.x - local_hit.x * local_rel.z
		if absf(torque) > 0.05:
			spin_sign = 1.0 if torque > 0.0 else -1.0
		spin_mag = clampf(spin_mag + absf(local_hit.x) * closing * 0.05, 0.3, 2.8)
	return spin_sign * spin_mag


## Set the hit car free: it becomes a dynamic rigid body with the shove from
## the crash, so it slides, spins and gets pushed again on later hits.
## Pooled crash debris and smoke for NPC cars: the same
## language as the player car's crash detail, shared fleet-wide.
func _ensure_traffic_fx() -> void:
	if _fx_ready:
		return
	_fx_ready = true
	_fx_glass_mesh = PrismMesh.new()
	_fx_glass_mesh.size = Vector3(0.10, 0.02, 0.14)
	_fx_debris_mesh = BoxMesh.new()
	_fx_debris_mesh.size = Vector3(0.16, 0.05, 0.20)
	_fx_puff_mesh = SphereMesh.new()
	_fx_puff_mesh.radius = 0.5
	_fx_puff_mesh.height = 1.0
	_fx_puff_mesh.radial_segments = 8
	_fx_puff_mesh.rings = 5
	_fx_glass_mat = StandardMaterial3D.new()
	_fx_glass_mat.albedo_color = Color(0.65, 0.82, 0.95, 0.75)
	_fx_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fx_glass_mat.roughness = 0.15
	_fx_glass_mat.metallic = 0.4
	_fx_debris_mat = StandardMaterial3D.new()
	_fx_debris_mat.albedo_color = Color(0.16, 0.16, 0.18)
	_fx_debris_mat.roughness = 0.7
	_fx_smoke_mat = StandardMaterial3D.new()
	_fx_smoke_mat.albedo_color = Color(0.25, 0.25, 0.27, 0.42)
	_fx_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fx_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fx_smoke_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_fx_dust_mat = StandardMaterial3D.new()
	_fx_dust_mat.albedo_color = Color(0.55, 0.48, 0.36, 0.38)
	_fx_dust_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_fx_dust_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_fx_dust_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for i in range(22):
		var sh := MeshInstance3D.new()
		sh.mesh = _fx_glass_mesh if i < 14 else _fx_debris_mesh
		sh.material_override = _fx_glass_mat if i < 14 else _fx_debris_mat
		sh.top_level = true
		sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sh.visible = false
		add_child(sh)
		_shard_pool.append({"node": sh, "vel": Vector3.ZERO, "axis": Vector3.UP, "spin": 0.0, "life": 0.0, "max_life": 1.0, "size": 1.0})
	for j in range(26):
		var pf := MeshInstance3D.new()
		pf.mesh = _fx_puff_mesh
		pf.material_override = _fx_smoke_mat
		pf.top_level = true
		pf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pf.visible = false
		add_child(pf)
		_puff_pool.append({"node": pf, "vel": Vector3.ZERO, "life": 0.0, "max_life": 1.0, "size": 1.0, "grow": 2.0})


## Shards and dust at an NPC impact, plus lasting damage lean.
func _traffic_hit_fx(entry: Dictionary, point: Vector3, closing: float) -> void:
	_ensure_traffic_fx()
	var strength: float = clampf(closing, 1.0, 28.0)
	entry["dmg"] = clampf(float(entry.get("dmg", 0.0)) + strength * 0.055, 0.0, 1.0)
	var side_sign: float = 1.0 if randf() < 0.5 else -1.0
	entry["dmg_lean"] = clampf(float(entry.get("dmg_lean", 0.0)) + side_sign * strength * 0.004, -0.13, 0.13)
	var n: int = clampi(int(strength * 0.5), 3, 10)
	var spawned: int = 0
	for shv: Dictionary in _shard_pool:
		if spawned >= n:
			break
		var sn: MeshInstance3D = shv["node"] as MeshInstance3D
		if sn == null or not is_instance_valid(sn) or sn.visible:
			continue
		var debris: bool = sn.mesh == _fx_debris_mesh
		if debris and strength < 10.0:
			continue
		var ang: float = randf() * TAU
		var outv: Vector3 = Vector3(cos(ang), 0.0, sin(ang)) * randf_range(1.0, 3.2)
		shv["vel"] = outv + Vector3.UP * randf_range(1.8, 3.6)
		shv["axis"] = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized()
		shv["spin"] = randf_range(4.0, 11.0)
		shv["life"] = 0.0
		shv["max_life"] = randf_range(0.9, 1.6)
		shv["size"] = randf_range(0.7, 1.5)
		sn.global_position = point
		sn.scale = Vector3.ONE * float(shv["size"])
		sn.visible = true
		spawned += 1
	for ci in range(3):
		_traffic_puff(point + Vector3(randf_range(-0.4, 0.4), 0.15, randf_range(-0.4, 0.4)), Vector3(randf_range(-0.7, 0.7), randf_range(0.4, 1.0), randf_range(-0.7, 0.7)), randf_range(0.35, 0.55), _fx_dust_mat, randf_range(0.5, 0.9), 2.2)


## One pooled puff (smoke or dust) at a world position.
func _traffic_puff(pos: Vector3, vel: Vector3, size: float, mat: Material, ttl: float, grow: float) -> void:
	_ensure_traffic_fx()
	for pv: Dictionary in _puff_pool:
		var pn: MeshInstance3D = pv["node"] as MeshInstance3D
		if pn == null or not is_instance_valid(pn) or pn.visible:
			continue
		pn.material_override = mat
		pn.global_position = pos
		pn.scale = Vector3.ONE * size
		pn.visible = true
		pv["vel"] = vel
		pv["life"] = 0.0
		pv["max_life"] = ttl
		pv["size"] = size
		pv["grow"] = grow
		return


## Integrate pooled NPC crash FX; damaged cars trail engine smoke.
func _update_traffic_fx(delta: float) -> void:
	if not _fx_ready:
		return
	for shv: Dictionary in _shard_pool:
		var sn2: Node3D = shv["node"] as Node3D
		if sn2 == null or not is_instance_valid(sn2) or not sn2.visible:
			continue
		var life2: float = float(shv["life"]) + delta
		shv["life"] = life2
		var vel2: Vector3 = shv["vel"] as Vector3
		vel2.y -= 6.5 * delta
		var gp: Vector3 = sn2.global_position + vel2 * delta
		var floor_y: float = WorldData.driving_surface_height(Vector2(gp.x, gp.z)) + 0.05
		if gp.y < floor_y and vel2.y < 0.0:
			gp.y = floor_y
			vel2.y *= -0.35
			vel2.x *= 0.7
			vel2.z *= 0.7
		shv["vel"] = vel2
		sn2.global_position = gp
		sn2.rotate_object_local(shv["axis"] as Vector3, float(shv["spin"]) * delta)
		var remain2: float = float(shv["max_life"]) - life2
		if remain2 <= 0.0:
			sn2.visible = false
		elif remain2 < 0.25:
			sn2.scale = Vector3.ONE * float(shv["size"]) * (remain2 / 0.25)
	for pv2: Dictionary in _puff_pool:
		var pn2: Node3D = pv2["node"] as Node3D
		if pn2 == null or not is_instance_valid(pn2) or not pn2.visible:
			continue
		var plife: float = float(pv2["life"]) + delta
		pv2["life"] = plife
		var pvel: Vector3 = pv2["vel"] as Vector3
		pvel.y += 0.55 * delta
		pvel *= maxf(0.0, 1.0 - 1.6 * delta)
		pv2["vel"] = pvel
		pn2.global_position += pvel * delta
		var prem: float = float(pv2["max_life"]) - plife
		if prem <= 0.0:
			pn2.visible = false
			continue
		var psize: float = float(pv2["size"]) * (1.0 + float(pv2["grow"]) * (plife / maxf(float(pv2["max_life"]), 0.01)))
		if prem < 0.3:
			psize *= prem / 0.3
		pn2.scale = Vector3.ONE * psize
	for entry2: Dictionary in _cars:
		var dmg2: float = float(entry2.get("dmg", 0.0))
		if dmg2 < 0.4:
			continue
		var active2: bool = bool(entry2.get("free", false)) or bool(entry2.get("wreck", false)) or dmg2 > 0.75
		if not active2:
			continue
		var st2: float = float(entry2.get("smoke_t", 0.0)) - delta
		if st2 > 0.0:
			entry2["smoke_t"] = st2
			continue
		entry2["smoke_t"] = randf_range(0.18, 0.4)
		var bd2: RigidBody3D = entry2["body"] as RigidBody3D
		if bd2 != null and is_instance_valid(bd2):
			var hood2: Vector3 = bd2.global_position + Vector3(0.0, 0.95, 0.0) - bd2.global_transform.basis.z * 0.9
			_traffic_puff(hood2, Vector3(randf_range(-0.2, 0.2), randf_range(0.7, 1.2), randf_range(-0.2, 0.2)), randf_range(0.3, 0.45), _fx_smoke_mat, randf_range(0.9, 1.4), 1.6)


func _release_hit(entry: Dictionary) -> void:
	var pend: Dictionary = entry.get("pending", {}) as Dictionary
	entry.erase("pending")
	if pend.is_empty() or bool(entry.get("free", false)) or bool(entry.get("wreck", false)):
		return
	var body: RigidBody3D = entry["body"] as RigidBody3D
	if not is_instance_valid(body):
		return
	var closing: float = clampf(float(pend.get("closing", 0.0)), 1.0, 30.0)
	var rel: Vector3 = pend.get("rel") as Vector3
	var away: Vector2 = pend.get("away") as Vector2
	var rel2: Vector2 = Vector2(rel.x, rel.z)
	var road: RoadData = entry["road"] as RoadData
	var dir_now: Vector2 = road.direction_at_offset(clampf(float(entry["offset"]), 0.0, road.length)) * signf(float(entry["dir"]))
	var cruise: Vector2 = dir_now * float(entry.get("cur_speed", 0.0))
	# Push from the impact plus part of Liam's own velocity: a rammed car leaps
	# ahead of his car instead of stopping it dead.
	var push: Vector2 = rel2 * 0.50 + away * closing * 0.35 + cruise * 0.4
	if push.length() > 24.0:
		push = push.normalized() * 24.0
	var spin: float = hit_spin_rate(body.global_transform, pend.get("point", Vector3.ZERO) as Vector3, rel, away, closing)
	# Separate the bodies before freeing: releasing while deeply overlapped
	# makes the solver kill both velocities (a dead stop instead of a shove).
	body.global_position += Vector3(away.x, 0.0, away.y) * 0.55
	body.freeze = false
	body.linear_velocity = Vector3(push.x, 0.0, push.y)
	body.angular_velocity = Vector3(0.0, spin, 0.0)
	entry["free"] = true
	entry["free_time"] = 0.0
	entry["settle_time"] = 0.0
	entry["cur_speed"] = 0.0
	entry["hit_cd"] = 0.9
	entry["stuck_time"] = 0.0
	entry["world_pos"] = Vector2(body.global_position.x, body.global_position.z)
	crashed.emit(clampf(closing, 2.0, 22.0))
	_traffic_hit_fx(entry, pend.get("point", Vector3.ZERO) as Vector3, closing)


## A hit car coasts as a rigid body. When it slows down it either rejoins the
## nearest road lane (if it is still upright and on a street) or stays as a
## parked wreck.
func _drive_free(entry: Dictionary, delta: float) -> void:
	var body: RigidBody3D = entry["body"] as RigidBody3D
	if not is_instance_valid(body):
		entry["dead"] = true
		return
	var pos: Vector3 = body.global_position
	var p2: Vector2 = Vector2(pos.x, pos.z)
	entry["world_pos"] = p2
	if pos.y < -4.0 or WorldData.is_water(p2):
		entry["dead"] = true
		return
	var speed: float = Vector2(body.linear_velocity.x, body.linear_velocity.z).length()
	entry["free_time"] = float(entry["free_time"]) + delta
	var prev_spd: float = float(entry.get("free_prev_speed", speed))
	if prev_spd - speed > 5.0 and float(entry.get("hit_cd", 0.0)) <= 0.0:
		entry["hit_cd"] = 0.7
		_traffic_hit_fx(entry, pos + Vector3.UP * 0.6, prev_spd - speed)
	entry["free_prev_speed"] = speed
	if speed < FREE_SETTLE_SPEED:
		entry["settle_time"] = float(entry["settle_time"]) + delta
	else:
		entry["settle_time"] = 0.0
	if float(entry["settle_time"]) < FREE_SETTLE_TIME and float(entry["free_time"]) < FREE_MAX_TIME:
		return
	var hit: Dictionary = WorldData.nearest_road(p2, 10.0)
	if not hit.is_empty() and not WorldData.is_water(p2):
		var r: RoadData = hit["road"] as RoadData
		var dist: float = float(hit["distance"])
		if r.is_drivable() and not r.is_bridge and r.length > 16.0 and dist <= r.width * 0.5 + 1.0:
			var ri: int = WorldData.roads.find(r)
			if ri >= 0:
				var off: float = clampf(float(hit["offset"]), 2.0, maxf(2.0, r.length - 2.0))
				var base: Vector2 = r.point_at_offset(off)
				var dir_v: Vector2 = r.direction_at_offset(off)
				var right: Vector2 = Vector2(-dir_v.y, dir_v.x)
				var lat: float = (p2 - base).dot(right)
				var facing: Vector3 = -body.global_transform.basis.z
				var direction: float = 1.0 if (facing.x * dir_v.x + facing.z * dir_v.y) >= 0.0 else -1.0
				if r.oneway:
					direction = 1.0
				var lim: float = maxf(r.width * 0.5 - 1.0, 0.45)
				var lane: float = _lane_for(r)
				entry["road"] = r
				entry["index"] = ri
				entry["offset"] = off
				entry["dir"] = direction
				entry["lane"] = lane
				entry["lateral"] = clampf(lat, -lim, lim)
				entry["lateral_target"] = clampf(lane, -lim, lim)
				entry["evade_hold"] = 0.0
				entry["cur_speed"] = minf(speed, 2.0)
				entry["yaw"] = atan2(-dir_v.x * direction, -dir_v.y * direction)
				entry["free"] = false
				entry["settle_time"] = 0.0
				entry["stuck_time"] = 0.0
				body.freeze = true
				body.linear_velocity = Vector3.ZERO
				body.angular_velocity = Vector3.ZERO
				_place(entry, delta, true)
				return
	# Stay where physics left it as a wreck until it is recycled.
	entry["free"] = false
	entry["wreck"] = true
	entry["wreck_time"] = 0.0
	entry["cur_speed"] = 0.0
	entry["stuck_time"] = 0.0
	body.freeze = true
	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO


func _process(delta: float) -> void:
	_lamp_t -= delta
	if _lamp_t > 0.0 or _lamp_head_mat == null:
		return
	_lamp_t = 0.25
	var night: float = sky.night_factor if sky != null and is_instance_valid(sky) else 0.0
	_lamp_head_mat.albedo_color.a = lerpf(0.10, 0.85, night)
	_lamp_tail_mat.albedo_color.a = lerpf(0.08, 0.70, night)
	_lamp_pool_mat.albedo_color.a = lerpf(0.0, 0.36, night)
	for entry: Dictionary in _cars:
		var car_body: RigidBody3D = entry.get("body", null) as RigidBody3D
		if car_body != null and is_instance_valid(car_body) and car_body.has_meta("tail_mat"):
			var tmat: StandardMaterial3D = car_body.get_meta("tail_mat") as StandardMaterial3D
			if tmat != null:
				tmat.albedo_color.a = _tail_alpha(night, bool(entry.get("braking", false)))
			if car_body.has_meta("taxi_sign_mat"):
				var sgn_mat: StandardMaterial3D = car_body.get_meta("taxi_sign_mat") as StandardMaterial3D
				if sgn_mat != null:
					sgn_mat.albedo_color.a = lerpf(0.30, 0.95, night)
			var ind_on: float = 0.0
			if bool(entry.get("hazards", false)) and fmod(float(Time.get_ticks_msec()) * 0.001 * 1.4, 1.0) < 0.55:
				ind_on = 0.95
			if bool(entry.get("turning", false)) and fmod(float(Time.get_ticks_msec()) * 0.001 * 1.4, 1.0) < 0.55:
				ind_on = 0.95
			var tsign: float = float(entry.get("turn_sign", 0.0))
			if car_body.has_meta("ind_l_mat"):
				var lmat: StandardMaterial3D = car_body.get_meta("ind_l_mat") as StandardMaterial3D
				if lmat != null:
					lmat.albedo_color.a = ind_on if (tsign > 0.0 or bool(entry.get("hazards", false))) else 0.0
			if car_body.has_meta("ind_r_mat"):
				var rmat: StandardMaterial3D = car_body.get_meta("ind_r_mat") as StandardMaterial3D
				if rmat != null:
					rmat.albedo_color.a = ind_on if (tsign < 0.0 or bool(entry.get("hazards", false))) else 0.0
			if car_body.has_meta("beacon_l_mat"):
				var bph: float = fmod(float(Time.get_ticks_msec()) * 0.001 * 2.6, 1.0)
				var blm: StandardMaterial3D = car_body.get_meta("beacon_l_mat") as StandardMaterial3D
				var brm: StandardMaterial3D = car_body.get_meta("beacon_r_mat") as StandardMaterial3D
				if blm != null:
					blm.albedo_color.a = 0.95 if bph < 0.5 else 0.12
				if brm != null:
					brm.albedo_color.a = 0.95 if bph >= 0.5 else 0.12
			if car_body.has_meta("jingle") and target != null and is_instance_valid(target):
				var jp2: AudioStreamPlayer3D = car_body.get_meta("jingle") as AudioStreamPlayer3D
				if jp2 != null and not jp2.playing and car_body.global_position.distance_to(target.global_position) < 78.0:
					jp2.play()


## Occasional, distance-attenuated honk when a car is held up. Globally
## rate-limited so a jam does not become a chorus.
func _try_honk(body: RigidBody3D, dist: float, hot: bool = false) -> void:
	var chance: float = 0.85 if hot else 0.45
	if _horn_cd_global > 0.0 or randf() > chance:
		return
	_horn_cd_global = randf_range(2.5, 5.0)
	var vol: float = clampf(-8.0 - dist * 0.12, -26.0, -8.0) + (2.0 if hot else 0.0)
	var pitch: float = randf_range(1.12, 1.24) if hot else randf_range(0.94, 1.06)
	Sfx.play(body, "horn", vol, pitch)


func _physics_process(delta: float) -> void:
	_horn_cd_global = maxf(0.0, _horn_cd_global - delta)
	if target == null or not WorldData.loaded:
		return
	if not _parked_built:
		_build_parked()
	_tick_frame += 1
	if player_car != _signalled_car:
		if _signalled_car != null and is_instance_valid(_signalled_car) and _signalled_car.vehicle_contact.is_connected(_on_player_contact):
			_signalled_car.vehicle_contact.disconnect(_on_player_contact)
		_signalled_car = player_car
		if _signalled_car != null and not _signalled_car.vehicle_contact.is_connected(_on_player_contact):
			_signalled_car.vehicle_contact.connect(_on_player_contact)
	if _debug:
		_debug_timer -= delta
		if _debug_timer <= 0.0:
			_debug_timer = 3.0
			print("TRAFFICDBG %s" % str(debug_stats()))
			for entry: Dictionary in _cars:
				var body_dbg: RigidBody3D = entry["body"] as RigidBody3D
				if is_instance_valid(body_dbg):
					print("  car pos=%s cur=%.1f nom=%.1f road=%s off=%.1f len=%.1f dir=%.0f lat=%.1f stuck=%.1f free=%s wreck=%s" % [
						body_dbg.global_position, float(entry.get("cur_speed", 0.0)), float(entry["speed"]),
						(entry["road"] as RoadData).road_name, float(entry["offset"]), (entry["road"] as RoadData).length,
						float(entry["dir"]), float(entry.get("lateral", 0.0)), float(entry.get("stuck_time", 0.0)),
						str(entry.get("free", false)), str(entry.get("wreck", false))
					])
	# Apply real contacts reported by Liam's car during the last physics step.
	for entry: Dictionary in _cars:
		if entry.has("pending"):
			_release_hit(entry)
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var keep: Array[Dictionary] = []
	for entry: Dictionary in _cars:
		var body: RigidBody3D = entry["body"] as RigidBody3D
		if not is_instance_valid(body):
			continue
		if bool(entry.get("parked", false)) and not bool(entry.get("free", false)):
			keep.append(entry)
			continue
		if _entry_pos(entry).distance_to(origin) > CULL_DISTANCE:
			body.queue_free()
			continue
		_drive(entry, delta, _tick_frame)
		if int(entry.get("style", 0)) == 11 and not bool(entry.get("parked", false)):
			var bbody: RigidBody3D = entry["body"] as RigidBody3D
			if bbody != null and is_instance_valid(bbody):
				var brush3: MeshInstance3D = bbody.get_node_or_null("Brush") as MeshInstance3D
				if brush3 != null:
					brush3.rotate_object_local(Vector3.UP, delta * 9.0)
					if float(entry.get("cur_speed", 0.0)) > 1.0 and randf() < delta * 2.5:
						_ensure_traffic_fx()
						_traffic_puff(brush3.global_position + Vector3(0.0, 0.15, 0.0), Vector3(randf_range(-0.4, 0.4), randf_range(0.3, 0.7), randf_range(-0.4, 0.4)), randf_range(0.25, 0.4), _fx_dust_mat, randf_range(0.4, 0.7), 1.8)
		if bool(entry.get("dead", false)):
			# A one-way dead end or a car lost to the water: retire it.
			body.queue_free()
			_recycled += 1
			continue
		if _entry_pos(entry).distance_to(origin) > RECYCLE_DISTANCE:
			# Too far to matter (usually it drove off behind Liam). Replace it.
			body.queue_free()
			_recycled += 1
			continue
		keep.append(entry)
	_cars = keep
	_update_traffic_fx(delta)
	# The quality setting or the 30 FPS governor can lower max_cars at runtime.
	# At night the streets quieten a little, GTA-style (never fully empty).
	var night_now: float = sky.night_factor if sky != null and is_instance_valid(sky) else 0.0
	var cap_now: int = maxi(3, int(round(float(max_cars) * lerpf(1.0, 0.78, night_now) * _rush_factor(sky.time_of_day if sky != null and is_instance_valid(sky) else 12.0))))
	while _driving_count() > cap_now:
		var drop_idx: int = _last_driving_index()
		if drop_idx < 0:
			break
		var drop: Dictionary = _cars[drop_idx]
		_cars.remove_at(drop_idx)
		var drop_body: RigidBody3D = drop["body"] as RigidBody3D
		if is_instance_valid(drop_body):
			drop_body.queue_free()
	# Cars are placed in _physics_process, so new cars are already in the right
	# spot when the next drive pass checks them for culling.
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = 0.20
		if _driving_count() < cap_now:
			_spawn_car()


## Index of a road end with traffic leaving it, not counting road `except_index`.
func _has_other_link(node: Vector2i, except_index: int) -> bool:
	var links: Array = WorldData.road_links.get(node, []) as Array
	for link: Variant in links:
		if int(link) != except_index:
			return true
	return false


## A road cars can spawn on: drivable, not a bridge, long enough to drive along
## and connected to at least one other road (skips car parks and driveways).
func _spawnable(road: RoadData, road_index: int) -> bool:
	if not road.is_drivable() or road.is_bridge:
		return false
	if road.length < 28.0:
		return false
	if road.oneway:
		# One-way traffic always runs node_start -> node_end, so the far end
		# must continue or the car would be retired right away.
		return _has_other_link(road.node_end, road_index)
	return _has_other_link(road.node_start, road_index) or _has_other_link(road.node_end, road_index)


## Lateral offset for normal driving: keep left of the centre line
## (Australia drives on the left). Positive lateral is to the right of travel.
func _lane_for(road: RoadData) -> float:
	var amount: float = clampf(road.width * 0.22, 0.8, 2.5)
	amount = minf(amount, maxf(road.width * 0.5 - 1.05, 0.45))
	return -amount


## Pick a direction of travel that heads toward a connected end when only one
## end continues. One-way roads only ever run from node_start to node_end.
func _pick_spawn_direction(road: RoadData, offset: float) -> float:
	if road.oneway:
		return 1.0
	var start_linked: bool = _has_other_link(road.node_start, -1)
	var end_linked: bool = _has_other_link(road.node_end, -1)
	if start_linked and not end_linked:
		return -1.0
	if end_linked and not start_linked:
		return 1.0
	if start_linked and end_linked:
		return 1.0 if randf() < 0.5 else -1.0
	return 1.0 if offset <= road.length * 0.5 else -1.0


func _clear_of_cars(p: Vector2) -> bool:
	for other: Dictionary in _cars:
		if _entry_pos(other).distance_to(p) < SPAWN_CLEARANCE:
			return false
	return true



## Number of cars actually driving (parked cars do not eat the traffic quota).
func _driving_count() -> int:
	var n: int = 0
	for entry: Dictionary in _cars:
		if not bool(entry.get("parked", false)):
			n += 1
	return n


func _last_driving_index() -> int:
	for i in range(_cars.size() - 1, -1, -1):
		if not bool(_cars[i].get("parked", false)):
			return i
	return -1


## Place a fixed set of kerbside parked cars around the port's streets.
## They sit in _cars with "parked": true: skipped by the drive/cull logic,
## but fully stealable, and a hard ram frees them into the traffic system.
func _build_parked() -> void:
	_parked_built = true
	if not WorldData.loaded:
		return
	var candidates: Array[int] = []
	for i in range(WorldData.roads.size()):
		var r: RoadData = WorldData.roads[i]
		if r.is_drivable() and not r.is_bridge and r.length >= 30.0 and r.width >= 5.5 and r.road_class <= 6:
			candidates.append(i)
	if candidates.is_empty():
		return
	var placed: int = 0
	var guard: int = 0
	while placed < PARKED_COUNT and guard < PARKED_COUNT * 6:
		guard += 1
		var pick: int = candidates[(placed * 37 + guard * 11) % candidates.size()]
		var road: RoadData = WorldData.roads[pick]
		var frac: float = 0.18 + 0.64 * fposmod(float(placed) * 0.6180339887 + float(guard) * 0.13, 1.0)
		var offset: float = clampf(road.length * frac, 6.0, road.length - 6.0)
		var lane_mag: float = absf(_lane_for(road))
		var lat_mag: float = clampf(maxf(lane_mag + 1.55, road.width * 0.5 - 1.15), 1.2, road.width * 0.5 - 0.85)
		var side_sign: float = 1.0 if placed % 2 == 0 else -1.0
		var base: Vector2 = road.point_at_offset(offset)
		var dirv: Vector2 = road.direction_at_offset(offset)
		var point: Vector2 = base + Vector2(-dirv.y, dirv.x) * (lat_mag * side_sign)
		if not _clear_of_cars(point):
			continue
		var paint: Color = PAINTS[(placed * 3 + 1) % PAINTS.size()]
		var style: int = [0, 1, 2, 3, 4, 7][(placed * 7) % 6]
		if placed % 6 == 5:
			style = 4  # delivery panel van, hazards on below
			paint = Color(0.88, 0.88, 0.86)
		var body: RigidBody3D = _build_car(paint, style)
		add_child(body)
		var direction: float = _pick_spawn_direction(road, offset)
		var entry: Dictionary = {
			"body": body,
			"road": road,
			"index": pick,
			"offset": offset,
			"dir": direction,
			"speed": 9.0,
			"cur_speed": 0.0,
			"yaw": 0.0,
			"lane": _lane_for(road),
			"lateral": lat_mag * side_sign,
			"lateral_target": lat_mag * side_sign,
			"evade_hold": 0.0,
			"evading": false,
			"follow_cap": 9.0,
			"think_phase": 0,
			"hit_cd": 0.0,
			"free": false,
			"free_time": 0.0,
			"settle_time": 0.0,
			"wreck": false,
			"wreck_time": 0.0,
			"paint": paint,
			"style": style,
			"stuck_time": 0.0,
			"world_pos": Vector2.ZERO,
			"parked": true,
			"hazards": placed % 6 == 5,
		}
		_cars.append(entry)
		_place(entry, 0.016, true)
		placed += 1


func _spawn_car() -> void:
	if target == null:
		return
	var origin: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var driving: bool = player_car != null and is_instance_valid(player_car) and player_car.driver_inside
	var fwd: Vector2 = Vector2.ZERO
	if driving:
		var f3: Vector3 = -player_car.global_transform.basis.z
		fwd = Vector2(f3.x, f3.z)
		if fwd.length_squared() > 0.0001:
			fwd = fwd.normalized()
		else:
			driving = false
	var candidates: Array[int] = WorldData.roads_in_radius(origin, SPAWN_SCAN_RADIUS, 400)
	if candidates.is_empty():
		candidates = WorldData.roads_in_radius(origin, SPAWN_RADIUS + 150.0, 400)
	if candidates.is_empty():
		_spawn_fails += 1
		return
	# Mostly try to put the car ahead of Liam when he is driving, so traffic is
	# seen often; then fall back to anywhere near the player.
	var spawned: bool = false
	for attempt in range(9):
		var ahead: bool = driving and attempt < 6
		var want_point: Vector2 = origin
		if ahead:
			var ahead_dist: float = randf_range(SPAWN_AHEAD_MIN, SPAWN_AHEAD_MAX)
			var side: float = randf_range(-24.0, 24.0)
			want_point = origin + fwd * ahead_dist + Vector2(-fwd.y, fwd.x) * side
		else:
			var ang: float = randf() * TAU
			var any_dist: float = randf_range(SPAWN_MIN_DIST, 210.0)
			want_point = origin + Vector2(cos(ang), sin(ang)) * any_dist
		if _try_spawn_near(origin, want_point, candidates, fwd, ahead):
			spawned = true
			break
	if not spawned:
		_spawn_fails += 1


## Weighted pick of one valid spawn point on a road close to `want_point`.
func _try_spawn_near(origin: Vector2, want_point: Vector2, candidates: Array[int], fwd: Vector2, ahead_only: bool) -> bool:
	var best_index: int = -1
	var best_road: RoadData = null
	var best_offset: float = 0.0
	var total_weight: float = 0.0
	var max_road_gap: float = 34.0 if ahead_only else 48.0
	for _attempt in range(44):
		var pick: int = candidates[randi() % candidates.size()]
		var candidate: RoadData = WorldData.roads[pick]
		if not _spawnable(candidate, pick):
			continue
		var near: Dictionary = candidate.closest_point(want_point)
		var near_d: float = float(near["distance"])
		if near_d > max_road_gap:
			continue
		var offset: float = float(near["offset"]) + randf_range(-10.0, 10.0)
		offset = clampf(offset, 4.0, maxf(4.5, candidate.length - 4.0))
		var sp: Vector2 = candidate.point_at_offset(offset)
		var d_origin: float = sp.distance_to(origin)
		if d_origin < SPAWN_MIN_DIST or d_origin > SPAWN_MAX_DIST:
			continue
		if ahead_only and (sp - origin).dot(fwd) < 38.0:
			continue
		if not _clear_of_cars(sp):
			continue
		# Prefer proper streets over service lanes and laneways, and roads
		# close to where we wanted the car.
		var weight: float = 1.0
		if candidate.road_class <= 5:
			weight *= 1.6
		elif candidate.road_class == 6:
			weight *= 0.55
		elif candidate.road_class >= 7:
			weight *= 0.35
		weight *= 1.0 / (1.0 + near_d * 0.035)
		total_weight += weight
		# Weighted reservoir sampling.
		if randf() * total_weight <= weight:
			best_index = pick
			best_road = candidate
			best_offset = offset
	if best_road == null:
		return false

	var direction: float = _pick_spawn_direction(best_road, best_offset)
	var paint: Color = PAINTS[randi() % PAINTS.size()]
	var style_roll: int = randi() % 100
	var style: int = 5 if style_roll < 10 else (4 if style_roll < 22 else (7 if style_roll < 32 else randi() % 4))
	if style_roll >= 88 and best_road.width >= 6.5:
		style = 6
	if style_roll >= 93 and best_road.width >= 6.5:
		style = 8  # rigid truck: cab + box trailer
	if best_road.width >= 6.5 and randf() < 0.035:
		style = 9  # ice-cream van
	elif best_road.width >= 6.5 and randf() < 0.02:
		style = 10  # fire truck
	elif best_road.width >= 6.5 and randf() < 0.015:
		style = 11  # street sweeper
	elif randf() < 0.05:
		style = 12  # ute with a loaded tray
	var body: RigidBody3D = _build_car(paint, style)
	add_child(body)
	var speed: float = randf_range(8.5, 13.8) - minf(float(best_road.road_class), 4.0) * 0.35
	speed = clampf(speed, 6.5, 13.8)
	if style == 6:
		speed *= 0.8  # buses amble
	elif style == 7:
		speed *= 0.92  # taxis cruise a touch slower
	elif style == 8:
		speed *= 0.85  # trucks take it steady
	elif style == 9:
		speed *= 0.85  # ice-cream vans amble to the jingle
	elif style == 10:
		speed *= 0.92
	elif style == 11:
		speed *= 0.42  # sweepers crawl along the gutter
	var temper: int = _temper_pick(randf())
	speed *= _temper_speed(temper)
	var lane: float = _lane_for(best_road)
	var entry: Dictionary = {
		"body": body,
		"road": best_road,
		"index": best_index,
		"offset": best_offset,
		"dir": direction,
		"speed": speed,
		"cur_speed": speed * 0.65,
		"yaw": 0.0,
		"lane": lane,
		"lateral": lane,
		"lateral_target": lane,
		"evade_hold": 0.0,
		"evading": false,
		"follow_cap": speed,
		"think_phase": randi() % THINK_TICKS,
		"temper": temper,
		"overtake_hold": 0.0,
		"overtake_lat": 0.0,
		"overtake_cd": 0.0,
		"hit_cd": 0.0,
		"free": false,
		"free_time": 0.0,
		"settle_time": 0.0,
		"wreck": false,
		"wreck_time": 0.0,
		"paint": paint,
		"style": style,
		"stuck_time": 0.0,
		"dmg": 0.0,
		"dmg_lean": 0.0,
		"smoke_t": 0.0,
		"world_pos": Vector2.ZERO,
	}
	_cars.append(entry)
	_spawn_attempts += 1
	_place(entry, 0.016, true)
	return true


## Index of the traffic car Liam is standing next to, or -1.
func steal_candidate(pos: Vector3) -> int:
	var best: int = -1
	var best_score: float = 999.0
	for i in range(_cars.size()):
		var entry: Dictionary = _cars[i]
		var body: RigidBody3D = entry["body"] as RigidBody3D
		if not is_instance_valid(body):
			continue
		if int(entry.get("style", 0)) == 5:
			continue  # motorcycles cannot be stolen (no driving seat to adopt)
		var local: Vector3 = body.global_transform.affine_inverse() * pos
		if absf(local.x) <= 1.85 and absf(local.z) <= 3.5:
			var score: float = Vector2(maxf(absf(local.x) - 0.95, 0.0), maxf(absf(local.z) - 2.1, 0.0)).length()
			if score < best_score:
				best_score = score
				best = i
	return best


func steal_hint_at(pos: Vector3) -> String:
	if steal_candidate(pos) >= 0:
		return "Y  Steal car"
	return ""


## Remove a traffic car from the road and hand Liam its pose and paint.
func steal_car(index: int) -> Dictionary:
	if index < 0 or index >= _cars.size():
		return {}
	var entry: Dictionary = _cars[index]
	var body: RigidBody3D = entry["body"] as RigidBody3D
	if not is_instance_valid(body):
		_cars.remove_at(index)
		return {}
	var tf: Transform3D = body.global_transform
	tf.origin.y += 0.10
	var paint: Color = entry["paint"] as Color
	_cars.remove_at(index)
	body.queue_free()
	var sty: int = int(entry.get("style", 0))
	return {"transform": tf, "paint": paint, "handling_profile": 0 if sty == 7 else (2 if sty == 4 or sty == 6 or sty == 8 else sty)}


## Choose the next road at a junction. One-way roads are only entered at their
## start; straight-through and proper streets are preferred over sharp turns
## into service lanes or dead-end stubs.
func _pick_next_road(junction: Vector2i, current_index: int, incoming_dir: Vector2) -> int:
	var links: Array = WorldData.road_links.get(junction, []) as Array
	var options: Array[int] = []
	var weights: Array[float] = []
	var total: float = 0.0
	for link: Variant in links:
		var idx: int = int(link)
		if idx == current_index or idx < 0 or idx >= WorldData.roads.size():
			continue
		var r: RoadData = WorldData.roads[idx]
		if not r.is_drivable() or r.is_bridge:
			continue
		if r.length < 12.0:
			continue
		var forward_through: bool = r.node_start == junction
		if r.oneway and not forward_through:
			# One-way only travels node_start -> node_end, so it cannot be
			# entered from the node_end side.
			continue
		var dir_out: float = 1.0 if forward_through else -1.0
		var off: float = 2.0 if forward_through else maxf(2.0, r.length - 2.0)
		var out_vec: Vector2 = r.direction_at_offset(off) * dir_out
		var straight: float = incoming_dir.dot(out_vec)
		var w: float = 0.18
		if straight > 0.55:
			w = 3.2
		elif straight > 0.0:
			w = 1.5
		elif straight > -0.5:
			w = 0.6
		if r.road_class <= 5:
			w *= 1.25
		elif r.road_class == 6:
			w *= 0.55
		elif r.road_class >= 7:
			w *= 0.35
		var far_node: Vector2i = r.node_end if forward_through else r.node_start
		if not _has_other_link(far_node, idx):
			w *= 0.25
		options.append(idx)
		weights.append(w)
		total += w
	if options.is_empty():
		return -1
	var roll: float = randf() * total
	for i in range(options.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return options[i]
	return options[options.size() - 1]


func _drive(entry: Dictionary, delta: float, tick: int = 0) -> void:
	entry["hit_cd"] = maxf(0.0, float(entry.get("hit_cd", 0.0)) - delta)
	# A wreck stays where physics left it until it is recycled.
	if bool(entry.get("wreck", false)):
		entry["wreck_time"] = float(entry.get("wreck_time", 0.0)) + delta
		if float(entry["wreck_time"]) > WRECK_LIFETIME:
			entry["dead"] = true
		return
	# A car that was hit is a real rigid body for a few seconds: it slides,
	# spins and can be pushed again. Then it rejoins the road or stays a wreck.
	if bool(entry.get("free", false)):
		_drive_free(entry, delta)
		return
	var road: RoadData = entry["road"] as RoadData
	var offset: float = float(entry["offset"])
	var direction: float = float(entry["dir"])
	var speed: float = float(entry["speed"])
	var lateral: float = float(entry["lateral"])
	var prev_pos: Vector2 = _entry_pos(entry)

	# Brake/swerve decisions and same-lane following are the costly scans;
	# they run at ~20 Hz on each car's own tick phase and cache their result
	# (entry["evading"] / entry["follow_cap"]) for the ticks in between.
	# Movement integration below still runs every physics tick.
	var lane_limit: float = maxf(road.width * 0.5 - 1.15, 0.5)
	var think_now: bool = (tick + int(entry.get("think_phase", 0))) % THINK_TICKS == 0
	var evade_active: bool = bool(entry.get("evading", false))
	if think_now:
		evade_active = false
	# brake and swerve to dodge Liam's car when he is about to hit this car
	if think_now and player_car != null and is_instance_valid(player_car) and player_car.driver_inside:
		var base_point: Vector2 = road.point_at_offset(clampf(offset, 0.0, road.length))
		var dir_now: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
		var right_now: Vector2 = Vector2(-dir_now.y, dir_now.x)
		var my_pos: Vector2 = base_point + right_now * lateral
		var pcar: Vector2 = Vector2(player_car.global_position.x, player_car.global_position.z)
		var pvel2: Vector2 = Vector2(player_car.linear_velocity.x, player_car.linear_velocity.z)
		var rel: Vector2 = my_pos - pcar
		var rel_dist: float = rel.length()
		var p_speed: float = pvel2.length()
		if rel_dist < 42.0 and p_speed > 2.0:
			var p_speed_sq: float = maxf(pvel2.length_squared(), 1.0)
			var t: float = clampf(rel.dot(pvel2) / p_speed_sq, 0.0, 2.2)
			var miss: Vector2 = my_pos - (pcar + pvel2 * t)
			var closing_p: float = pvel2.dot(rel)
			if t > 0.05 and closing_p > 0.5 and miss.length() < 4.2:
				var player_lat: float = (pcar - base_point).dot(right_now)
				var away2: float = -1.0 if player_lat > 0.0 else 1.0
				entry["lateral_target"] = away2 * lane_limit
				entry["evade_hold"] = 1.15
				evade_active = true
				speed *= 0.55
			# stopped or crawling in front of Liam's car: brake and pull aside
			var ahead: float = (pcar - my_pos).dot(dir_now)
			var side: float = absf((pcar - my_pos).dot(right_now))
			if ahead > 2.0 and ahead < 16.0 and side < 2.1:
				if p_speed < 1.5:
					_try_honk(entry["body"] as RigidBody3D, ahead, int(entry.get("temper", 1)) == 2)
				speed = minf(speed, maxf(2.0, float(entry["speed"]) * 0.25))
				evade_active = true
				entry["evade_hold"] = maxf(float(entry["evade_hold"]), 0.7)
				if absf(float(entry["lateral_target"]) - float(entry.get("lane", 0.0))) < 0.1:
					var plat: float = (pcar - base_point).dot(right_now)
					entry["lateral_target"] = (-1.0 if plat > 0.0 else 1.0) * lane_limit
	entry["evading"] = evade_active
	entry["evade_hold"] = maxf(0.0, float(entry.get("evade_hold", 0.0)) - delta)
	entry["overtake_hold"] = maxf(0.0, float(entry.get("overtake_hold", 0.0)) - delta)
	entry["overtake_cd"] = maxf(0.0, float(entry.get("overtake_cd", 0.0)) - delta)
	if float(entry["evade_hold"]) <= 0.0 and float(entry.get("overtake_hold", 0.0)) <= 0.0:
		entry["lateral_target"] = float(entry.get("lane", 0.0))
		entry["evading"] = false
		evade_active = false
	elif not think_now and evade_active:
		# Between thinks, keep the cached braking of the think tick.
		speed *= 0.55

	# keep a gap behind the car in front in the same lane and direction
	var follow_cap: float = speed if think_now else float(entry.get("follow_cap", speed))
	var held_up_dist: float = -1.0
	var lane_sign: float = signf(float(entry.get("lane", -1.0)))
	if lane_sign == 0.0:
		lane_sign = -1.0
	var overtake_lat: float = -lane_sign * lane_limit * 0.85
	var lead_gap: float = -1.0
	var lead_speed_now: float = 0.0
	var lead_lat: float = 0.0
	var oncoming_block: bool = false
	for other: Dictionary in _cars:
		if not think_now:
			break
		if other.get("body") == entry.get("body"):
			continue
		if other["road"] != road:
			continue
		if bool(other.get("free", false)) or bool(other.get("wreck", false)) or bool(other.get("dead", false)) or bool(other.get("parked", false)):
			continue
		if signf(float(other["dir"])) != signf(direction):
			var ogap: float = (float(other["offset"]) - offset) * direction
			if ogap > -5.0 and ogap < 26.0 and absf(float(other["lateral"]) - overtake_lat) < 2.4:
				oncoming_block = true
			continue
		var gap: float = (float(other["offset"]) - offset) * direction
		if gap > 0.0 and gap < FOLLOW_GAP and absf(float(other["lateral"]) - lateral) < FOLLOW_LANE_WIDTH:
			var lead_speed: float = float(other.get("cur_speed", 0.0))
			var cap: float = lead_speed + maxf(0.0, gap - 6.0) * 1.6
			follow_cap = minf(follow_cap, cap)
			if lead_gap < 0.0 or gap < lead_gap:
				lead_gap = gap
				lead_speed_now = lead_speed
				lead_lat = float(other["lateral"])
			if lead_speed < 2.0 and gap < 6.5 and float(entry.get("cur_speed", 0.0)) > 2.5:
				held_up_dist = gap
	if float(entry.get("overtake_hold", 0.0)) > 0.0:
		entry["lateral_target"] = float(entry.get("overtake_lat", overtake_lat))
		if absf(lateral - float(entry.get("overtake_lead_lat", lateral))) > 2.2:
			follow_cap = maxf(follow_cap, speed)
	elif think_now and _overtake_wanted(int(entry.get("temper", 1)), speed, lead_speed_now, lead_gap, oncoming_block, evade_active, float(entry.get("overtake_cd", 0.0))):
		entry["overtake_lat"] = overtake_lat
		entry["overtake_lead_lat"] = lead_lat
		entry["overtake_hold"] = clampf((lead_gap + 9.0) / maxf(speed, 1.0), 1.4, 4.0)
		entry["overtake_cd"] = 5.0
		entry["lateral_target"] = overtake_lat
	entry["follow_cap"] = follow_cap
	if held_up_dist > 0.0:
		_try_honk(entry["body"] as RigidBody3D, held_up_dist, int(entry.get("temper", 1)) == 2)
	speed = maxf(0.0, minf(speed, follow_cap)) * _wet_speed_factor(sky.rain_amount if sky != null and is_instance_valid(sky) else 0.0)

	var target_lat: float = clampf(float(entry["lateral_target"]), -lane_limit, lane_limit)
	lateral = move_toward(lateral, target_lat, (5.5 if evade_active else (3.6 if float(entry.get("overtake_hold", 0.0)) > 0.0 else 2.6)) * delta)
	entry["lateral"] = lateral
	var prev_speed: float = float(entry.get("cur_speed", speed))
	var cur_speed: float = move_toward(prev_speed, speed, (3.2 if speed > prev_speed else 9.0) * delta)
	entry["braking"] = speed < prev_speed - 0.05 and prev_speed > 0.5
	offset += direction * cur_speed * delta

	if offset > road.length + 0.5 or offset < -0.5:
		var at_end: bool = direction > 0.0
		var junction: Vector2i = road.node_end if at_end else road.node_start
		var incoming: Vector2 = road.direction_at_offset(clampf(offset, 0.0, road.length)) * signf(direction)
		var next_index: int = _pick_next_road(junction, int(entry["index"]), incoming)
		if next_index >= 0:
			var next_road: RoadData = WorldData.roads[next_index]
			var forward_through: bool = next_road.node_start == junction
			if next_road.oneway:
				forward_through = next_road.node_start == junction
			entry["road"] = next_road
			entry["index"] = next_index
			entry["dir"] = 1.0 if forward_through else -1.0
			offset = 2.0 if forward_through else maxf(2.0, next_road.length - 2.0)
			entry["offset"] = offset
			var next_lane: float = _lane_for(next_road)
			entry["lane"] = next_lane
			entry["lateral"] = next_lane
			entry["lateral_target"] = next_lane
			entry["evade_hold"] = 0.0
			entry["cur_speed"] = minf(cur_speed, float(entry["speed"]) * 0.72)
			entry["stuck_time"] = 0.0
			_junction_turns += 1
			_place(entry, delta)
			return
		if road.oneway:
			# Cannot legally U-turn on a one-way road: let the spawner replace it.
			entry["dead"] = true
			entry["cur_speed"] = 0.0
			return
		# Dead end: turn around, keep left for the new direction and drive back.
		direction = -direction
		entry["dir"] = direction
		offset = clampf(offset, 2.0, maxf(2.0, road.length - 2.0))
		entry["offset"] = offset
		var back_lane: float = _lane_for(road)
		entry["lane"] = back_lane
		entry["lateral"] = back_lane
		entry["lateral_target"] = back_lane
		entry["evade_hold"] = 0.0
		entry["cur_speed"] = minf(cur_speed, 3.5)
		entry["stuck_time"] = 0.0
		_u_turns += 1
		_place(entry, delta)
		return

	entry["offset"] = offset
	entry["cur_speed"] = cur_speed
	_place(entry, delta)
	var moved: float = _entry_pos(entry).distance_to(prev_pos)
	# "Stuck" means it should be moving at cur_speed but its position did not
	# change. Cars waiting behind another car are not counted as stuck.
	if cur_speed > 1.0 and moved < cur_speed * delta * 0.3:
		entry["stuck_time"] = float(entry.get("stuck_time", 0.0)) + delta
	else:
		entry["stuck_time"] = 0.0


func _place(entry: Dictionary, delta: float = 0.016, snap_yaw: bool = false) -> void:
	var road: RoadData = entry["road"] as RoadData
	var offset: float = clampf(float(entry["offset"]), 0.0, road.length)
	var direction: float = float(entry["dir"])
	var dir: Vector2 = road.direction_at_offset(offset) * signf(direction)
	var lateral: float = float(entry["lateral"])
	var base: Vector2 = road.point_at_offset(offset)
	var point: Vector2 = base + Vector2(-dir.y, dir.x) * lateral
	# Traffic only drives on flat roads, so the deck height comes straight from
	# the road data instead of a full spatial query every frame.
	var y: float = WorldData.ROAD_SURFACE_Y + road.height_at_offset(offset)
	var target_yaw: float = atan2(-dir.x, -dir.y)
	var body: RigidBody3D = entry["body"] as RigidBody3D
	var yaw: float = float(entry["yaw"])
	var delta_yaw: float = wrapf(target_yaw - yaw, -PI, PI)
	if snap_yaw:
		entry["yaw"] = target_yaw
	else:
		# Frame-rate independent smoothing so turns look the same at any FPS.
		var blend: float = clampf(1.0 - exp(-16.0 * delta), 0.0, 1.0)
		entry["yaw"] = wrapf(yaw + delta_yaw * blend, -PI, PI)
	entry["world_pos"] = point
	# Body roll into turns: motorbikes lean hard, cars barely stir.
	var lean: float = float(entry.get("lean", 0.0))
	var lean_target: float = 0.0
	if int(entry.get("style", 0)) == 5:
		lean_target = clampf(delta_yaw * 2.6, -0.45, 0.45)
	else:
		lean_target = clampf(delta_yaw * 0.35, -0.07, 0.07)
	lean = lerpf(lean, lean_target, clampf(1.0 - exp(-8.0 * delta), 0.0, 1.0))
	entry["lean"] = lean
	lean += float(entry.get("dmg_lean", 0.0))
	entry["turning"] = absf(delta_yaw) > 0.30
	entry["turn_sign"] = signf(delta_yaw)
	var basis: Basis = Basis(Vector3.UP, float(entry["yaw"]))
	if absf(lean) > 0.001:
		basis = basis * Basis(Vector3.BACK, lean)
	body.global_transform = Transform3D(basis, Vector3(point.x, y, point.y))



## Motorcycle traffic (style 5): slim frame, two wheels and a boxy rider,
## all in the same single vertex-coloured mesh as the cars.
## Rigid truck: separate cab over a long box trailer, tandem rear axles
## and a vertical exhaust stack — the heavy end of Port Melbourne traffic.
func _build_truck(body: RigidBody3D, kit: MeshKit, paint: Color, dark: Color, hub: Color, head_c: Color, tail_c: Color, plate_c: Color, glass: Color) -> RigidBody3D:
	var trailer_col: Color = Color(0.80, 0.81, 0.82)
	# chassis and tanks
	kit.box(Vector3(2.20, 0.50, 9.40), Vector3(0.0, 0.78, 0.0), dark)
	kit.cylinder(0.30, 1.50, Vector3(-1.02, 0.82, -2.55), hub, 10, Vector3(PI * 0.5, 0.0, 0.0))
	# cab: lower block, upper block, glass
	kit.box(Vector3(2.30, 0.98, 2.50), Vector3(0.0, 1.47, -3.55), paint)
	kit.box(Vector3(2.26, 0.86, 2.30), Vector3(0.0, 2.33, -3.50), paint)
	kit.box(Vector3(2.02, 0.64, 0.06), Vector3(0.0, 2.36, -4.67), glass)
	for sx: float in [-1.15, 1.15]:
		kit.box(Vector3(0.05, 0.56, 1.70), Vector3(sx, 2.36, -3.52), glass)
		kit.box(Vector3(0.08, 0.32, 0.20), Vector3(sx + signf(sx) * 0.14, 2.42, -4.42), dark)
	# grille, bumper, headlights, exhaust stack
	kit.box(Vector3(1.80, 0.52, 0.08), Vector3(0.0, 1.38, -4.83), dark)
	kit.box(Vector3(2.34, 0.30, 0.12), Vector3(0.0, 0.88, -4.86), dark)
	for sx: float in [-0.85, 0.85]:
		kit.box(Vector3(0.44, 0.24, 0.05), Vector3(sx, 1.48, -4.84), head_c)
	kit.cylinder(0.07, 2.30, Vector3(1.08, 2.25, -2.18), dark, 8)
	kit.cylinder(0.09, 0.30, Vector3(1.08, 3.45, -2.18), hub, 8)
	# box trailer with a paint-coloured stripe and rear door seam
	kit.box(Vector3(2.42, 2.30, 6.60), Vector3(0.0, 2.02, 1.45), trailer_col)
	kit.box(Vector3(2.46, 0.34, 6.60), Vector3(0.0, 1.52, 1.45), paint)
	kit.box(Vector3(2.42, 0.18, 6.62), Vector3(0.0, 3.22, 1.45), trailer_col.darkened(0.18))
	kit.box(Vector3(2.24, 2.05, 0.04), Vector3(0.0, 2.02, 4.77), trailer_col.darkened(0.10))
	kit.box(Vector3(0.05, 2.05, 0.05), Vector3(0.0, 2.02, 4.80), dark)
	# rear under-run bar, tail lights and plate
	kit.box(Vector3(2.30, 0.26, 0.10), Vector3(0.0, 0.72, 4.83), dark)
	for sx: float in [-0.95, 0.95]:
		kit.box(Vector3(0.38, 0.20, 0.05), Vector3(sx, 1.18, 4.80), tail_c)
	kit.box(Vector3(0.52, 0.13, 0.03), Vector3(0.0, 0.98, 4.86), plate_c)
	# wheels: steer axle + tandem drive axles
	for sx: float in [-0.98, 0.98]:
		for sz: float in [-3.70, 2.70, 4.05]:
			kit.cylinder(0.48, 0.34, Vector3(sx, 0.48, sz), dark, 12, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(0.24, 0.04, Vector3(sx + signf(sx) * 0.19, 0.48, sz), hub, 10, Vector3(0.0, 0.0, PI * 0.5))
	kit.commit(body, 0.42, 0.18, true, "TruckMesh")
	_add_lamp_glow(body, 4.80, 1.62, 0.85)
	return body


func _build_motorcycle(body: RigidBody3D, kit: MeshKit, paint: Color, dark: Color, hub: Color, head_c: Color, tail_c: Color) -> RigidBody3D:
	for wz: float in [-0.88, 0.88]:
		kit.cylinder(0.33, 0.13, Vector3(0.0, 0.33, wz), dark, 12, Vector3(0.0, 0.0, PI * 0.5))
		kit.cylinder(0.15, 0.15, Vector3(0.0, 0.33, wz), hub, 8, Vector3(0.0, 0.0, PI * 0.5))
	kit.box(Vector3(0.26, 0.34, 1.75), Vector3(0.0, 0.52, 0.0), paint)
	kit.box(Vector3(0.34, 0.26, 0.72), Vector3(0.0, 0.74, -0.28), paint)
	kit.box(Vector3(0.30, 0.12, 0.80), Vector3(0.0, 0.76, 0.42), dark)
	kit.box(Vector3(0.09, 0.85, 0.09), Vector3(0.0, 0.55, -0.82), hub, Vector3(0.35, 0.0, 0.0))
	kit.box(Vector3(0.52, 0.07, 0.07), Vector3(0.0, 0.98, -0.62), dark)
	kit.box(Vector3(0.20, 0.16, 0.06), Vector3(0.0, 0.78, -1.0), head_c)
	kit.box(Vector3(0.18, 0.12, 0.05), Vector3(0.0, 0.72, 0.98), tail_c)
	kit.box(Vector3(0.22, 0.16, 0.03), Vector3(0.0, 0.55, 1.04), Color(0.88, 0.89, 0.90))
	var jacket: Color = SHIRTS[randi() % SHIRTS.size()]
	var skin: Color = SKIN_TONES[randi() % SKIN_TONES.size()]
	kit.box(Vector3(0.44, 0.62, 0.26), Vector3(0.0, 1.22, 0.18), jacket, Vector3(-0.18, 0.0, 0.0))
	kit.box(Vector3(0.25, 0.27, 0.25), Vector3(0.0, 1.66, 0.10), skin)
	kit.box(Vector3(0.31, 0.16, 0.31), Vector3(0.0, 1.79, 0.10), paint)
	for sx: float in [-0.27, 0.27]:
		kit.box(Vector3(0.13, 0.55, 0.13), Vector3(sx, 1.12, -0.18), jacket, Vector3(0.5, 0.0, 0.0))
		kit.box(Vector3(0.15, 0.55, 0.17), Vector3(sx * 0.74, 0.66, 0.30), dark, Vector3(-0.3, 0.0, 0.0))
	kit.commit(body, 0.42, 0.18, true, "Motorcycle")
	return body


func _build_car(paint: Color, style: int = 0, force_open: bool = false) -> RigidBody3D:
	# Frozen rigid body while it drives. A hit makes it dynamic, but only in
	# the ground plane: it slides and spins, it never tips over or flies.
	var body: RigidBody3D = RigidBody3D.new()
	body.mass = TRAFFIC_MASS
	body.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	body.center_of_mass = Vector3(0.0, 0.45, 0.0)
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
	var physics_material: PhysicsMaterial = PhysicsMaterial.new()
	physics_material.friction = 0.55
	physics_material.bounce = 0.04
	body.physics_material_override = physics_material
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = Vector3(1.78, 1.05, 4.2)
	var collision: CollisionShape3D = CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0.0, 0.86, 0.0)
	body.add_child(collision)

	# One vertex-coloured mesh for the whole car, occupants and wheels.
	var kit: MeshKit = MeshKit.new()
	var glass: Color = Color(0.09, 0.13, 0.18)
	var dark: Color = Color(0.05, 0.05, 0.055)
	var hub: Color = Color(0.58, 0.60, 0.64)
	var head_c: Color = Color(0.96, 0.95, 0.86)
	var tail_c: Color = Color(0.80, 0.08, 0.06)
	var plate_c: Color = Color(0.88, 0.89, 0.90)
	if style == 5:
		shape.size = Vector3(0.55, 1.15, 2.15)
		collision.position = Vector3(0.0, 0.80, 0.0)
		return _build_motorcycle(body, kit, paint, dark, hub, head_c, tail_c)
	if style == 8:
		shape.size = Vector3(2.42, 2.50, 9.70)
		collision.position = Vector3(0.0, 1.55, 0.0)
		return _build_truck(body, kit, paint, dark, hub, head_c, tail_c, plate_c, glass)
	if style == 7:
		paint = Color(0.93, 0.72, 0.14)  # taxi yellow over any rolled paint
	if style == 9:
		paint = Color(0.96, 0.76, 0.80)  # pastel pink ice-cream van
	if style == 10:
		paint = Color(0.78, 0.13, 0.10)  # fire-engine red
	if style == 11:
		paint = Color(0.30, 0.55, 0.28)  # council green

	# Body styles: 0 sedan, 1 hatchback, 2 SUV / wagon, 3 ute, 4 panel van, 5 motorcycle, 6 bus, 7 taxi (sedan base), 8 rigid truck, 9 ice-cream van, 10 fire truck.
	var length: float = 4.2
	var body_h: float = 0.58
	var body_y: float = 0.68
	var cabin_len: float = 2.05
	var cabin_h: float = 0.50
	var cabin_y: float = 1.20
	var cabin_z: float = 0.20
	var wheel_r: float = 0.33
	var wheel_base: float = 1.35
	match style:
		1:
			length = 4.05
			body_h = 0.62
			body_y = 0.70
			cabin_len = 2.45
			cabin_h = 0.56
			cabin_y = 1.25
			cabin_z = 0.40
			wheel_r = 0.32
			if randf() < 0.35:
				# coupe: long bonnet, cabin pushed back and shortened
				cabin_len = 1.85
				cabin_z = 0.74
		2:
			length = 4.35
			body_h = 0.78
			body_y = 0.76
			cabin_len = 2.75
			cabin_h = 0.62
			cabin_y = 1.42
			cabin_z = 0.28
			wheel_r = 0.37
		3:
			length = 4.30
			body_h = 0.60
			body_y = 0.70
			cabin_len = 1.55
			cabin_h = 0.56
			cabin_y = 1.26
			cabin_z = -0.60
			wheel_r = 0.34
		4:
			length = 4.90
			body_h = 0.95
			body_y = 0.85
			cabin_len = 3.90
			cabin_h = 0.95
			cabin_y = 1.55
			cabin_z = 0.15
			wheel_r = 0.36
		9:
			length = 4.90
			body_h = 1.15
			body_y = 0.95
			cabin_len = 4.30
			cabin_h = 1.05
			cabin_y = 1.65
			cabin_z = 0.10
			wheel_r = 0.36
			wheel_base = 1.60
		10:
			length = 7.60
			body_h = 1.45
			body_y = 1.10
			cabin_len = 2.30
			cabin_h = 1.00
			cabin_y = 1.55
			cabin_z = -2.45
			wheel_r = 0.42
			wheel_base = 2.55
		6:
			length = 9.20
			body_h = 1.55
			body_y = 1.15
			cabin_len = 8.20
			cabin_h = 1.10
			cabin_y = 1.95
			cabin_z = -1.20
			wheel_r = 0.46
		11:
			length = 4.90
			body_h = 0.95
			body_y = 0.85
			cabin_len = 3.90
			cabin_h = 0.95
			cabin_y = 1.55
			cabin_z = 0.15
			wheel_r = 0.36
			wheel_base = 1.60
			wheel_base = 3.40
		12:
			length = 5.10
			body_h = 0.72
			body_y = 0.72
			cabin_len = 1.70
			cabin_h = 0.62
			cabin_y = 1.32
			cabin_z = -0.95
			wheel_r = 0.35
			wheel_base = 1.55
	# Collision follows the body length/height (vans are longer and taller).
	shape.size = Vector3(1.78, maxf(1.05, body_h + 0.55), length + 0.15)
	var half_len: float = length * 0.5
	var top_y: float = body_y + body_h * 0.5
	var roof_top: float = cabin_y + cabin_h * 0.5

	# Some sedans run as convertibles: open cockpit instead of a cabin.
	var convertible: bool = style == 0 and (force_open or randf() < 0.16)
	# lower body and roof shell
	kit.box(Vector3(1.78, body_h, length), Vector3(0.0, body_y, 0.0), paint)
	if convertible:
		# open cockpit: dark tub, raked windscreen, seats, folded roof stack
		kit.box(Vector3(1.60, 0.26, cabin_len - 0.30), Vector3(0.0, top_y - 0.02, cabin_z), Color(0.10, 0.10, 0.11))
		kit.box(Vector3(1.52, 0.44, 0.05), Vector3(0.0, top_y + 0.30, cabin_z - cabin_len * 0.5 + 0.16), glass, Vector3(-0.30, 0.0, 0.0))
		var seat_c: Color = Color(0.30, 0.10, 0.10)
		for sx: float in [-0.38, 0.38]:
			kit.box(Vector3(0.56, 0.13, 0.52), Vector3(sx, top_y + 0.06, cabin_z + 0.22), seat_c)
			kit.box(Vector3(0.56, 0.58, 0.14), Vector3(sx, top_y + 0.32, cabin_z + 0.38), seat_c)
		kit.box(Vector3(1.52, 0.14, 0.46), Vector3(0.0, top_y + 0.05, cabin_z + cabin_len * 0.5 - 0.42), seat_c)
		kit.box(Vector3(1.52, 0.52, 0.14), Vector3(0.0, top_y + 0.28, cabin_z + cabin_len * 0.5 - 0.18), seat_c)
		kit.box(Vector3(1.56, 0.15, 0.52), Vector3(0.0, top_y + 0.10, cabin_z + cabin_len * 0.5 + 0.02), Color(0.09, 0.09, 0.10))
	else:
		kit.box(Vector3(1.58, cabin_h, cabin_len), Vector3(0.0, cabin_y, cabin_z), paint)
		# side glass band, windscreen and rear screen sit just proud of the shell
		kit.box(Vector3(1.615, cabin_h * 0.66, cabin_len - 0.62), Vector3(0.0, cabin_y + 0.01, cabin_z), glass)
		kit.box(Vector3(1.44, cabin_h * 0.64, 0.08), Vector3(0.0, cabin_y + 0.01, cabin_z - cabin_len * 0.5 + 0.02), glass)
		kit.box(Vector3(1.44, cabin_h * 0.64, 0.08), Vector3(0.0, cabin_y + 0.01, cabin_z + cabin_len * 0.5 - 0.02), glass)
		var roof_col: Color = paint
		if (style == 0 or style == 1 or style == 2 or style == 3 or style == 7) and randf() < 0.55:
			roof_col = Color(0.07, 0.07, 0.08)  # contrast black roof
		kit.box(Vector3(1.50, 0.07, cabin_len - 0.36), Vector3(0.0, roof_top + 0.02, cabin_z), roof_col)
		# B pillar
		kit.box(Vector3(1.63, cabin_h * 0.68, 0.07), Vector3(0.0, cabin_y + 0.01, cabin_z + 0.12), paint)
	if style == 2:
		kit.box(Vector3(1.63, cabin_h * 0.68, 0.07), Vector3(0.0, cabin_y + 0.01, cabin_z - 0.62), paint)
		# roof rails
		for sx: float in [-0.62, 0.62]:
			kit.box(Vector3(0.06, 0.05, cabin_len - 0.7), Vector3(sx, roof_top + 0.09, cabin_z), dark)
	elif style == 1:
		# small rear spoiler
		kit.box(Vector3(1.40, 0.05, 0.16), Vector3(0.0, roof_top + 0.06, cabin_z + cabin_len * 0.5 - 0.14), paint)
	elif style == 3:
		# tray walls, headboard, tailgate and bed mat
		for sx: float in [-0.86, 0.86]:
			kit.box(Vector3(0.06, 0.34, 1.68), Vector3(sx, top_y + 0.17, 1.10), paint)
		kit.box(Vector3(1.72, 0.34, 0.06), Vector3(0.0, top_y + 0.17, 0.30), paint)
		kit.box(Vector3(1.72, 0.34, 0.06), Vector3(0.0, top_y + 0.17, 1.92), paint)
		kit.box(Vector3(1.66, 0.03, 1.58), Vector3(0.0, top_y + 0.02, 1.11), dark)
	elif style == 7:
		# taxi: dark checker stripe along both flanks and a lit roof sign
		for sx: float in [-0.895, 0.895]:
			kit.box(Vector3(0.03, 0.13, length - 1.1), Vector3(sx, body_y + 0.08, 0.0), dark)
		kit.box(Vector3(0.34, 0.05, 0.30), Vector3(0.0, roof_top + 0.07, cabin_z), dark)
		kit.box(Vector3(0.30, 0.13, 0.26), Vector3(0.0, roof_top + 0.16, cabin_z), Color(1.0, 0.84, 0.25))
	elif style == 9:
		# ice-cream van: white service band and a roof cone sign
		kit.box(Vector3(1.86, 0.42, length - 1.6), Vector3(0.0, body_y + 0.42, 0.2), Color(0.97, 0.95, 0.92))
		kit.box(Vector3(1.70, 0.30, 0.05), Vector3(0.0, body_y + 0.55, cabin_z - cabin_len * 0.5 - 0.02), Color(0.35, 0.30, 0.32))
		kit.cylinder(0.34, 0.62, Vector3(0.0, roof_top + 0.38, cabin_z), Color(0.85, 0.62, 0.35), 9, Vector3(PI, 0.0, 0.0), 0.03)
		kit.sphere(0.34, Vector3(0.0, roof_top + 0.82, cabin_z), Color(0.97, 0.55, 0.62), 9, 6)
	elif style == 10:
		# fire truck: white flank stripe and a roof ladder
		kit.box(Vector3(1.86, 0.34, length - 0.7), Vector3(0.0, body_y + 0.30, 0.15), Color(0.94, 0.93, 0.90))
		kit.box(Vector3(0.78, 0.09, length * 0.52), Vector3(0.0, roof_top + 0.10, 1.35), Color(0.72, 0.73, 0.76))
		kit.box(Vector3(0.10, 0.16, length * 0.52), Vector3(-0.34, roof_top + 0.10, 1.35), Color(0.60, 0.61, 0.65))
		kit.box(Vector3(0.10, 0.16, length * 0.52), Vector3(0.34, roof_top + 0.10, 1.35), Color(0.60, 0.61, 0.65))

	# bumpers, grille and plates
	for sz: float in [-1.0, 1.0]:
		kit.box(Vector3(1.82, 0.17, 0.16), Vector3(0.0, body_y - body_h * 0.5 + 0.05, sz * (half_len + 0.06)), dark)
		kit.box(Vector3(0.44, 0.07, 0.02), Vector3(0.0, body_y - body_h * 0.5 + 0.07, sz * (half_len + 0.15)), plate_c)
	kit.box(Vector3(0.62, 0.14, 0.06), Vector3(0.0, top_y - 0.20, -half_len - 0.02), dark)
	# headlights and tail lights
	for sx: float in [-0.58, 0.58]:
		kit.box(Vector3(0.36, 0.15, 0.05), Vector3(sx, top_y - 0.17, -half_len - 0.045), head_c)
		kit.box(Vector3(0.36, 0.14, 0.05), Vector3(sx, top_y - 0.17, half_len + 0.045), tail_c)
	# mirrors
	var mirror_z: float = cabin_z - cabin_len * 0.5 + 0.24
	for sx: float in [-0.94, 0.94]:
		kit.box(Vector3(0.15, 0.07, 0.10), Vector3(sx, cabin_y - cabin_h * 0.10, mirror_z), dark)
	# driver (right-hand drive) and an occasional passenger
	var occ_top: float = top_y + 0.40 if convertible else roof_top
	var occ_z: float = cabin_z + 0.15 if convertible else cabin_z
	_add_occupant_kit(kit, 0.36, true, occ_z, occ_top)
	if randf() < 0.55:
		_add_occupant_kit(kit, -0.36, false, occ_z + 0.08, occ_top)
	# wheels with hub caps
	for sx: float in [-0.82, 0.82]:
		for sz: float in [-wheel_base, wheel_base]:
			kit.cylinder(wheel_r, 0.22, Vector3(sx, wheel_r, sz), dark, 10, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(wheel_r * 0.52, 0.03, Vector3(sx + signf(sx) * 0.115, wheel_r, sz), hub, 8, Vector3(0.0, 0.0, PI * 0.5))
	if style == 11:
		# Sweeper gear: rear hopper tank, side skirts, beacon bar base.
		kit.box(Vector3(1.9, 0.9, 2.2), Vector3(0.0, body_y + body_h * 0.5 + 0.55, length * 0.28), paint.darkened(0.15))
		kit.box(Vector3(0.12, 0.5, 3.4), Vector3(-1.0, 0.42, 0.2), dark)
		kit.box(Vector3(0.12, 0.5, 3.4), Vector3(1.0, 0.42, 0.2), dark)
		kit.box(Vector3(1.2, 0.07, 0.3), Vector3(0.0, cabin_y + cabin_h + 0.04, cabin_z - cabin_len * 0.28), dark)
	if style == 12:
		# Ute tray: open load bed behind the single cab with
		# timber crates and a barrel riding in it.
		var tray_z: float = length * 0.26
		kit.box(Vector3(1.70, 0.08, 2.15), Vector3(0.0, top_y + 0.02, tray_z), dark)
		kit.box(Vector3(0.06, 0.42, 2.15), Vector3(-0.86, top_y + 0.25, tray_z), paint)
		kit.box(Vector3(0.06, 0.42, 2.15), Vector3(0.86, top_y + 0.25, tray_z), paint)
		kit.box(Vector3(1.78, 0.42, 0.06), Vector3(0.0, top_y + 0.25, tray_z + 1.08), paint.darkened(0.08))
		kit.box(Vector3(0.62, 0.55, 0.62), Vector3(-0.42, top_y + 0.34, tray_z - 0.45), Color(0.62, 0.48, 0.30))
		kit.box(Vector3(0.55, 0.48, 0.55), Vector3(0.45, top_y + 0.30, tray_z - 0.20), Color(0.55, 0.42, 0.26))
		kit.box(Vector3(0.58, 0.50, 0.58), Vector3(-0.38, top_y + 0.88, tray_z - 0.42), Color(0.58, 0.45, 0.28))
		kit.cylinder(0.21, 0.72, Vector3(0.48, top_y + 0.42, tray_z + 0.55), Color(0.25, 0.42, 0.72), 10)
		if randf() < 0.4:
			# Canopy model: colour-coded shell over the tray with a
			# dark glass band, the tradie-spec ute.
			kit.box(Vector3(1.70, 0.72, 2.05), Vector3(0.0, top_y + 0.52, tray_z - 0.05), paint.darkened(0.05))
			kit.box(Vector3(1.74, 0.30, 1.20), Vector3(0.0, top_y + 0.62, tray_z + 0.45), Color(0.12, 0.16, 0.20))
			body.set_meta("ute_canopy", true)
		if randf() < 0.45:
			# Steel bull bar across the front: three uprights with
			# two cross rails, very ute.
			for bx_b: float in [-0.62, 0.0, 0.62]:
				kit.box(Vector3(0.09, 0.55, 0.09), Vector3(bx_b, top_y - 0.28, -half_len - 0.16), dark)
			kit.box(Vector3(1.66, 0.09, 0.09), Vector3(0.0, top_y - 0.02, -half_len - 0.16), dark)
			kit.box(Vector3(1.66, 0.08, 0.08), Vector3(0.0, top_y - 0.52, -half_len - 0.16), dark)
			if randf() < 0.6:
				for sx_sp: float in [-0.45, 0.45]:
					kit.cylinder(0.095, 0.09, Vector3(sx_sp, top_y + 0.10, -half_len - 0.18), dark, 10, Vector3(PI * 0.5, 0.0, 0.0))
					kit.cylinder(0.075, 0.02, Vector3(sx_sp, top_y + 0.10, -half_len - 0.24), Color(0.92, 0.88, 0.70), 10, Vector3(PI * 0.5, 0.0, 0.0))
				body.set_meta("spotlights", true)
			body.set_meta("bullbar", true)
		if randf() < 0.4:
			kit.box(Vector3(0.50, 0.055, 2.0), Vector3(0.28, top_y + 0.66, tray_z + 0.15), Color(0.16, 0.62, 0.72), Vector3(0.0, 0.18, 0.0))
			body.set_meta("tray_board", true)
		if randf() < 0.5:
			for hx_h: float in [-0.78, 0.78]:
				kit.box(Vector3(0.07, 1.05, 0.07), Vector3(hx_h, top_y + 0.55, tray_z - 0.98), dark)
			kit.box(Vector3(1.66, 0.08, 0.08), Vector3(0.0, top_y + 1.06, tray_z - 0.98), dark)
			for hx2_h: float in [-0.39, 0.39]:
				kit.box(Vector3(0.05, 0.95, 0.05), Vector3(hx2_h, top_y + 0.55, tray_z - 0.98), dark)
			body.set_meta("headache_rack", true)
		if not body.has_meta("ute_canopy") and randf() < 0.5:
			for tb_x: float in [-0.68, 0.68]:
				kit.box(Vector3(0.30, 0.48, 1.70), Vector3(tb_x, top_y + 0.28, tray_z), Color(0.72, 0.73, 0.74))
				kit.box(Vector3(0.32, 0.08, 1.72), Vector3(tb_x, top_y + 0.55, tray_z), Color(0.50, 0.51, 0.53))
			body.set_meta("toolboxes", true)
		body.set_meta("ute_tray", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.14:
		# Roof load heading to the beach or the highway: surfboards on
		# bars, or a cargo box strapped down.
		var rl_pick: int = randi() % 3
		if rl_pick == 0:
			kit.box(Vector3(1.25, 0.05, 0.16), Vector3(0.0, roof_top + 0.07, cabin_z - 0.55), dark)
			kit.box(Vector3(1.25, 0.05, 0.16), Vector3(0.0, roof_top + 0.07, cabin_z + 0.55), dark)
			var board_cols: Array[Color] = [Color(0.15, 0.65, 0.75), Color(0.92, 0.40, 0.25), Color(0.95, 0.80, 0.20)]
			var bc_roof: Color = board_cols[randi() % board_cols.size()]
			for bx_s: float in [-0.28, 0.28]:
				kit.box(Vector3(0.50, 0.055, 2.30), Vector3(bx_s, roof_top + 0.14, cabin_z), bc_roof)
				kit.box(Vector3(0.38, 0.05, 0.34), Vector3(bx_s, roof_top + 0.14, cabin_z - 1.28), bc_roof.darkened(0.1))
		elif rl_pick == 1:
			kit.box(Vector3(1.50, 0.42, 2.00), Vector3(0.0, roof_top + 0.28, cabin_z), Color(0.45, 0.46, 0.48))
			kit.box(Vector3(1.54, 0.09, 2.04), Vector3(0.0, roof_top + 0.47, cabin_z), Color(0.70, 0.16, 0.12))
		else:
			kit.box(Vector3(1.25, 0.05, 0.16), Vector3(0.0, roof_top + 0.07, cabin_z - 0.9), dark)
			kit.box(Vector3(1.25, 0.05, 0.16), Vector3(0.0, roof_top + 0.07, cabin_z + 0.9), dark)
			var kayak_cols: Array[Color] = [Color(0.85, 0.45, 0.15), Color(0.15, 0.55, 0.65), Color(0.80, 0.20, 0.20)]
			kit.box(Vector3(0.62, 0.26, 3.30), Vector3(0.0, roof_top + 0.24, cabin_z), kayak_cols[randi() % 3])
			kit.box(Vector3(0.40, 0.10, 0.85), Vector3(0.0, roof_top + 0.40, cabin_z - 0.15), Color(0.12, 0.12, 0.13))
			body.set_meta("kayak_load", true)
		body.set_meta("roof_load", true)
	if (style == 7 or style == 9 or style == 10) and randf() < 0.35:
		# Amber roof beacon on service vehicles: dark base with a
		# glowing amber dome.
		kit.box(Vector3(0.40, 0.07, 0.26), Vector3(0.0, roof_top + 0.10, cabin_z), dark)
		kit.box(Vector3(0.34, 0.13, 0.20), Vector3(0.0, roof_top + 0.20, cabin_z), Color(0.95, 0.55, 0.10))
		body.set_meta("beacon", true)
	if style == 2 and randf() < 0.30:
		# Extension ladder strapped to the roof rails, tradie wagon.
		for lx_l: float in [-0.28, 0.28]:
			kit.box(Vector3(0.05, 0.05, cabin_len - 0.5), Vector3(lx_l, roof_top + 0.17, cabin_z), Color(0.62, 0.63, 0.65))
		var n_rung: int = int((cabin_len - 0.8) / 0.45)
		for ri_l in range(n_rung):
			var rz_l: float = cabin_z - (cabin_len * 0.5 - 0.4) + 0.45 * float(ri_l)
			kit.box(Vector3(0.56, 0.04, 0.07), Vector3(0.0, roof_top + 0.17, rz_l), Color(0.45, 0.46, 0.48))
		body.set_meta("roof_ladder", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.20:
		# Green P plate showing in the rear window.
		kit.box(Vector3(0.24, 0.30, 0.025), Vector3(-0.42, cabin_y + cabin_h * 0.12, cabin_z + cabin_len * 0.5 + 0.045), Color(0.75, 0.90, 0.55))
		body.set_meta("p_plate", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.10:
		# Bike on a trunk rack: two wheels and a frame across the rear.
		for wx_r: float in [-0.35, 0.35]:
			kit.cylinder(0.32, 0.045, Vector3(wx_r, top_y + 0.05, half_len + 0.30), dark, 12, Vector3(0.0, 0.0, PI * 0.5))
		kit.box(Vector3(0.85, 0.05, 0.05), Vector3(0.0, top_y + 0.30, half_len + 0.30), paint.darkened(0.2))
		kit.box(Vector3(0.05, 0.30, 0.05), Vector3(0.0, top_y + 0.18, half_len + 0.28), dark)
		body.set_meta("bike_rack", true)
	if style == 3 and not convertible and randf() < 0.30:
		for sx_sp2: float in [-0.55, 0.55]:
			kit.box(Vector3(0.07, 0.24, 0.07), Vector3(sx_sp2, top_y + 0.10, half_len - 0.30), dark)
		kit.box(Vector3(1.45, 0.06, 0.35), Vector3(0.0, top_y + 0.24, half_len - 0.32), paint.darkened(0.15), Vector3(0.18, 0.0, 0.0))
		body.set_meta("spoiler", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.35:
		kit.box(Vector3(1.46, 0.20, 0.10), Vector3(0.0, cabin_y + cabin_h * 0.40, cabin_z - cabin_len * 0.5 - 0.01), Color(0.08, 0.09, 0.11))
		body.set_meta("tint_strip", true)
	if style == 0 and randf() < 0.30:
		kit.box(Vector3(1.82, 0.16, 0.12), Vector3(0.0, body_y - 0.12, -half_len - 0.05), Color(0.78, 0.79, 0.81))
		kit.box(Vector3(1.82, 0.16, 0.12), Vector3(0.0, body_y - 0.12, half_len + 0.05), Color(0.78, 0.79, 0.81))
		body.set_meta("chrome_bumpers", true)
	if style == 2 and not convertible and randf() < 0.45:
		for rx_r2: float in [-0.62, 0.62]:
			kit.box(Vector3(0.06, 0.06, cabin_len - 0.6), Vector3(rx_r2, roof_top + 0.11, cabin_z), Color(0.70, 0.71, 0.73))
		for rz_r2: float in [-0.8, 0.8]:
			kit.box(Vector3(1.30, 0.045, 0.07), Vector3(0.0, roof_top + 0.11, cabin_z + rz_r2 * (cabin_len * 0.5 - 0.3)), Color(0.55, 0.56, 0.58))
		body.set_meta("roof_rails", true)
	if (style == 2 or style == 12) and randf() < 0.35:
		kit.box(Vector3(0.34, 0.09, 0.38), Vector3(0.0, body_y - 0.18, half_len + 0.14), dark)
		kit.cylinder(0.045, 0.10, Vector3(0.0, body_y - 0.08, half_len + 0.22), Color(0.60, 0.61, 0.63), 8)
		body.set_meta("towbar", true)
	if style == 4 and randf() < 0.40:
		for nx_n2: float in [-0.55, 0.55]:
			kit.box(Vector3(0.07, 0.58, 0.07), Vector3(nx_n2, body_y - 0.02, -half_len - 0.20), dark)
		kit.box(Vector3(1.24, 0.07, 0.07), Vector3(0.0, body_y + 0.24, -half_len - 0.20), dark)
		kit.box(Vector3(1.24, 0.07, 0.07), Vector3(0.0, body_y - 0.28, -half_len - 0.20), dark)
		body.set_meta("nudge_bar", true)
	if style == 4 and randf() < 0.30:
		kit.cylinder(0.055, 1.20, Vector3(0.82, roof_top - 0.02, cabin_z - cabin_len * 0.5 + 0.22), dark, 8)
		kit.box(Vector3(0.13, 0.13, 0.26), Vector3(0.82, roof_top + 0.56, cabin_z - cabin_len * 0.5 + 0.24), dark, Vector3(0.15, 0.0, 0.0))
		kit.box(Vector3(0.09, 0.35, 0.09), Vector3(0.82, body_y + 0.45, cabin_z - cabin_len * 0.5 + 0.30), dark)
		body.set_meta("snorkel", true)
	if (style == 4 or style == 12) and randf() < 0.35:
		for sx_ss2: float in [-0.98, 0.98]:
			kit.box(Vector3(0.16, 0.055, cabin_len - 0.7), Vector3(sx_ss2, body_y - body_h * 0.30, cabin_z), dark)
		body.set_meta("side_steps", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.40:
		kit.box(Vector3(0.07, 0.13, 0.30), Vector3(0.0, roof_top + 0.10, cabin_z + cabin_len * 0.32), paint.darkened(0.15), Vector3(-0.22, 0.0, 0.0))
		body.set_meta("fin_antenna", true)
	if style == 3 and not convertible and randf() < 0.45:
		kit.box(Vector3(0.05, 0.05, 0.42), Vector3(0.0, cabin_y + cabin_h * 0.18, cabin_z + cabin_len * 0.5 + 0.10), dark, Vector3(-0.35, 0.0, 0.0))
		kit.box(Vector3(0.34, 0.045, 0.045), Vector3(0.08, cabin_y + cabin_h * 0.26, cabin_z + cabin_len * 0.5 + 0.16), dark, Vector3(-0.35, 0.0, 0.12))
		body.set_meta("rear_wiper", true)
	if (style == 4 or style == 12) and randf() < 0.35:
		kit.box(Vector3(1.62, 0.20, 0.06), Vector3(0.0, top_y + 0.04, -half_len + 0.10), Color(0.35, 0.36, 0.38), Vector3(-0.30, 0.0, 0.0))
		body.set_meta("bonnet_protector", true)
	if style == 4 and randf() < 0.30:
		kit.box(Vector3(1.30, 0.09, 0.10), Vector3(0.0, roof_top + 0.10, cabin_z - cabin_len * 0.5 + 0.10), dark)
		kit.box(Vector3(1.22, 0.05, 0.03), Vector3(0.0, roof_top + 0.10, cabin_z - cabin_len * 0.5 + 0.04), Color(0.92, 0.94, 0.96))
		body.set_meta("light_bar", true)
	if style == 9 and randf() < 0.35:
		kit.cylinder(0.065, cabin_len - 0.9, Vector3(0.93, roof_top - 0.28, cabin_z), Color(0.78, 0.79, 0.80), 10, Vector3(PI * 0.5, 0.0, 0.0))
		kit.box(Vector3(0.03, 0.16, cabin_len - 1.0), Vector3(0.97, roof_top - 0.42, cabin_z), Color(0.60, 0.62, 0.65))
		body.set_meta("side_awning", true)
	if (style == 4 or style == 12) and randf() < 0.40:
		for mx_m2: float in [-0.78, 0.78]:
			kit.box(Vector3(0.34, 0.30, 0.04), Vector3(mx_m2, wheel_r + 0.02, half_len - 0.55), dark)
		body.set_meta("mud_flaps", true)
	if (style == 4 or style == 12) and randf() < 0.35:
		kit.cylinder(0.016, 1.55, Vector3(0.84, top_y + 0.78, -half_len + 0.55), dark, 6, Vector3(0.06, 0.0, -0.10))
		kit.sphere(0.035, Vector3(0.89, top_y + 1.54, -half_len + 0.50), Color(0.85, 0.25, 0.20), 6, 5)
		body.set_meta("whip_aerial", true)
	if (style == 4 or style == 12) and randf() < 0.35:
		for lx_lc2: float in [-0.58, 0.58]:
			kit.box(Vector3(0.44, 0.20, 0.05), Vector3(lx_lc2, body_y + 0.06, -half_len - 0.04), Color(0.16, 0.17, 0.19))
		body.set_meta("lamp_covers", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.35:
		for vx_v2: float in [-0.76, 0.76]:
			kit.box(Vector3(0.05, 0.11, cabin_len - 0.55), Vector3(vx_v2, cabin_y + cabin_h * 0.30, cabin_z), Color(0.10, 0.11, 0.12), Vector3(0.0, 0.0, 0.35 * signf(vx_v2)))
		body.set_meta("window_visors", true)
	if (style == 1 or style == 3) and randf() < 0.30:
		kit.cylinder(0.075, 0.28, Vector3(0.45, body_y - body_h * 0.28, half_len + 0.10), Color(0.72, 0.73, 0.75), 10, Vector3(PI * 0.5, 0.0, 0.0))
		kit.cylinder(0.055, 0.03, Vector3(0.45, body_y - body_h * 0.28, half_len + 0.24), Color(0.12, 0.12, 0.13), 10, Vector3(PI * 0.5, 0.0, 0.0))
		body.set_meta("sports_exhaust", true)
	if style == 4 and randf() < 0.30:
		kit.cylinder(0.34, 0.22, Vector3(0.0, body_y + 0.12, half_len + 0.24), dark, 14, Vector3(PI * 0.5, 0.0, 0.0))
		kit.cylinder(0.15, 0.24, Vector3(0.0, body_y + 0.12, half_len + 0.24), Color(0.62, 0.63, 0.65), 10, Vector3(PI * 0.5, 0.0, 0.0))
		body.set_meta("rear_spare", true)
	if style == 1 and randf() < 0.30:
		kit.box(Vector3(0.55, 0.13, 0.85), Vector3(0.0, top_y + 0.12, -half_len + 1.15), paint.darkened(0.25), Vector3(0.06, 0.0, 0.0))
		kit.box(Vector3(0.45, 0.04, 0.10), Vector3(0.0, top_y + 0.16, -half_len + 0.78), dark, Vector3(0.06, 0.0, 0.0))
		body.set_meta("bonnet_scoop", true)
	if style == 12 and not body.has_meta("ute_canopy") and randf() < 0.40:
		kit.box(Vector3(0.34, 0.42, 0.17), Vector3(0.0, top_y + 0.22, half_len - 0.38), Color(0.38, 0.42, 0.28))
		kit.box(Vector3(0.26, 0.07, 0.05), Vector3(0.0, top_y + 0.47, half_len - 0.38), Color(0.30, 0.34, 0.22))
		kit.cylinder(0.04, 0.07, Vector3(-0.12, top_y + 0.46, half_len - 0.38), Color(0.22, 0.24, 0.18), 8)
		body.set_meta("jerry_can", true)
	if (style == 1 or style == 3) and randf() < 0.30:
		kit.box(Vector3(1.35, 0.16, 0.30), Vector3(0.0, body_y - body_h * 0.42, half_len - 0.05), dark, Vector3(0.25, 0.0, 0.0))
		for fx_d2: float in [-0.45, -0.15, 0.15, 0.45]:
			kit.box(Vector3(0.04, 0.14, 0.26), Vector3(fx_d2, body_y - body_h * 0.44, half_len - 0.02), dark, Vector3(0.25, 0.0, 0.0))
		body.set_meta("diffuser", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.25:
		kit.box(Vector3(0.85, 0.035, 0.75), Vector3(0.0, roof_top + 0.045, cabin_z - 0.15), Color(0.09, 0.10, 0.12))
		body.set_meta("sunroof", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.35:
		kit.box(Vector3(1.30, 0.34, 0.04), Vector3(0.0, cabin_y + cabin_h * 0.10, cabin_z + cabin_len * 0.5 + 0.03), Color(0.08, 0.09, 0.11), Vector3(0.22, 0.0, 0.0))
		body.set_meta("rear_tint", true)
	if (style == 1 or style == 3) and randf() < 0.20:
		for stx_s2: float in [-0.22, 0.22]:
			kit.box(Vector3(0.16, 0.03, half_len - 0.55), Vector3(stx_s2, top_y + 0.03, -half_len * 0.42), Color(0.92, 0.92, 0.94))
			kit.box(Vector3(0.16, 0.03, cabin_len - 0.4), Vector3(stx_s2, roof_top + 0.045, cabin_z), Color(0.92, 0.92, 0.94))
		body.set_meta("racing_stripes", true)
	if (style == 0 or style == 1 or style == 2 or style == 3) and not convertible and randf() < 0.25:
		for sx_st3: float in [-0.90, 0.90]:
			kit.box(Vector3(0.03, 0.15, length - 1.1), Vector3(sx_st3, body_y + 0.04, 0.0), paint.lightened(0.35))
		body.set_meta("side_stripe", true)
	kit.commit(body, 0.42, 0.18, true, "CarMesh")
	_add_lamp_glow(body, half_len, top_y)
	if style == 11:
		var brush_n2 := MeshInstance3D.new()
		brush_n2.name = "Brush"
		var brm2 := CylinderMesh.new()
		brm2.top_radius = 0.26
		brm2.bottom_radius = 0.26
		brm2.height = 1.7
		brm2.radial_segments = 10
		brush_n2.mesh = brm2
		var brmat: StandardMaterial3D = StandardMaterial3D.new()
		brmat.albedo_color = Color(0.22, 0.20, 0.16)
		brmat.roughness = 0.9
		brush_n2.material_override = brmat
		brush_n2.rotation.z = PI * 0.5
		brush_n2.position = Vector3(0.0, 0.27, -half_len - 0.25)
		body.add_child(brush_n2)
	if style == 9:
		var jp: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		jp.stream = Sfx.stream("jingle")
		jp.volume_db = -13.0
		jp.max_distance = 85.0
		jp.unit_size = 6.0
		body.add_child(jp)
		body.set_meta("jingle", jp)
	if style == 7:
		var sign_mat: StandardMaterial3D = StandardMaterial3D.new()
		sign_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sign_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sign_mat.albedo_color = Color(1.0, 0.85, 0.45, 0.25)
		var sign_i := MeshInstance3D.new()
		sign_i.name = "TaxiSign"
		var sgn_m := BoxMesh.new()
		sgn_m.size = Vector3(0.62, 0.16, 0.20)
		sign_i.mesh = sgn_m
		sign_i.material_override = sign_mat
		sign_i.position = Vector3(0.0, roof_top + 0.10, cabin_z)
		sign_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(sign_i)
		body.set_meta("taxi_sign_mat", sign_mat)
	if style == 10 or style == 11:
		for sideb: float in [-1.0, 1.0]:
			var bmat: StandardMaterial3D = StandardMaterial3D.new()
			bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bmat.albedo_color = Color(1.0, 0.62, 0.10, 0.9) if style == 11 else (Color(1.0, 0.16, 0.10, 0.9) if sideb < 0.0 else Color(0.15, 0.35, 1.0, 0.9))
			var binst: MeshInstance3D = MeshInstance3D.new()
			var bm2: BoxMesh = BoxMesh.new()
			bm2.size = Vector3(0.36, 0.17, 0.26)
			binst.mesh = bm2
			binst.material_override = bmat
			binst.position = Vector3(0.48 * sideb, roof_top + 0.10, cabin_z - cabin_len * 0.28)
			binst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			body.add_child(binst)
			body.set_meta("beacon_l_mat" if sideb < 0.0 else "beacon_r_mat", bmat)
	return body


## Additive lamp glows + headlight pool for one traffic car. The vertex
## -coloured body mesh above has no emission, so at night traffic was
## nearly invisible; these shared-material quads fix that for 1 draw call.
func _add_lamp_glow(body: RigidBody3D, half_len: float, top_y: float, lamp_x: float = 0.58) -> void:
	if _lamp_head_mat == null:
		_make_lamp_materials()
	var mesh: ArrayMesh = ArrayMesh.new()
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-lamp_x, lamp_x]:
		_add_glow_quad(st, Vector3(sx, top_y - 0.17, -half_len - 0.10), Vector3.RIGHT, Vector3.UP, 0.34, 0.19, Vector3(0.0, 0.0, -1.0))
	st.commit(mesh)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sx: float in [-lamp_x, lamp_x]:
		_add_glow_quad(st, Vector3(sx, top_y - 0.17, half_len + 0.10), Vector3.RIGHT, Vector3.UP, 0.32, 0.17, Vector3(0.0, 0.0, 1.0))
	st.commit(mesh)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_glow_quad(st, Vector3(0.0, 0.04, -half_len - 3.6), Vector3.RIGHT, Vector3(0.0, 0.0, 1.0), 1.15, 3.6, Vector3.UP)
	st.commit(mesh)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_glow_quad(st, Vector3(-lamp_x, top_y - 0.17, -half_len - 0.10), Vector3.RIGHT, Vector3.UP, 0.20, 0.12, Vector3(0.0, 0.0, -1.0))
	_add_glow_quad(st, Vector3(-lamp_x, top_y - 0.17, half_len + 0.10), Vector3.RIGHT, Vector3.UP, 0.20, 0.12, Vector3(0.0, 0.0, 1.0))
	st.commit(mesh)
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_glow_quad(st, Vector3(lamp_x, top_y - 0.17, -half_len - 0.10), Vector3.RIGHT, Vector3.UP, 0.20, 0.12, Vector3(0.0, 0.0, -1.0))
	_add_glow_quad(st, Vector3(lamp_x, top_y - 0.17, half_len + 0.10), Vector3.RIGHT, Vector3.UP, 0.20, 0.12, Vector3(0.0, 0.0, 1.0))
	st.commit(mesh)
	mesh.surface_set_material(0, _lamp_head_mat)
	var tail_mat: StandardMaterial3D = _lamp_tail_mat.duplicate() as StandardMaterial3D
	mesh.surface_set_material(1, tail_mat)
	mesh.surface_set_material(2, _lamp_pool_mat)
	body.set_meta("tail_mat", tail_mat)
	var ind_l_mat: StandardMaterial3D = _lamp_ind_mat.duplicate() as StandardMaterial3D
	mesh.surface_set_material(3, ind_l_mat)
	body.set_meta("ind_l_mat", ind_l_mat)
	var ind_r_mat: StandardMaterial3D = _lamp_ind_mat.duplicate() as StandardMaterial3D
	mesh.surface_set_material(4, ind_r_mat)
	body.set_meta("ind_r_mat", ind_r_mat)
	var glow: MeshInstance3D = MeshInstance3D.new()
	glow.name = "LampGlow"
	glow.mesh = mesh
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(glow)


func _add_glow_quad(st: SurfaceTool, center: Vector3, axis_u: Vector3, axis_v: Vector3, hu: float, hv: float, normal: Vector3) -> void:
	var c00: Vector3 = center - axis_u * hu - axis_v * hv
	var c10: Vector3 = center + axis_u * hu - axis_v * hv
	var c11: Vector3 = center + axis_u * hu + axis_v * hv
	var c01: Vector3 = center - axis_u * hu + axis_v * hv
	st.set_normal(normal)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(c00)
	st.set_uv(Vector2(1.0, 0.0))
	st.add_vertex(c10)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c11)
	st.set_uv(Vector2(0.0, 0.0))
	st.add_vertex(c00)
	st.set_uv(Vector2(1.0, 1.0))
	st.add_vertex(c11)
	st.set_uv(Vector2(0.0, 1.0))
	st.add_vertex(c01)


## Tail-light glow strength: dim running lights, bright when braking.
func _tail_alpha(night: float, braking: bool) -> float:
	var base: float = lerpf(0.08, 0.62, night)
	return clampf(base * (3.0 if braking else 1.0), 0.0, 1.0)


## Traffic eases off in the wet: drizzle a touch, rain more so.
## Driver temperaments: 0 chill, 1 normal, 2 hot-headed.
func _temper_pick(roll: float) -> int:
	if roll < 0.30:
		return 0
	if roll < 0.80:
		return 1
	return 2


func _temper_speed(temper: int) -> float:
	match temper:
		0:
			return 0.85
		2:
			return 1.15
	return 1.0


## Rush hour: the morning and evening peaks swell the traffic cap.
func _rush_factor(hour: float) -> float:
	if (hour >= 7.0 and hour < 9.5) or (hour >= 16.0 and hour < 19.0):
		return 1.30
	return 1.0


## Live wet-road slowdown for AI cars, from the falling rain.
func _wet_speed_factor(rain: float) -> float:
	return clampf(1.0 - 0.20 * rain, 0.80, 1.0)


## Decide a lane-change overtake: only the impatient, only with a
## clear opposite lane, only when genuinely held up.
func _overtake_wanted(temper: int, speed: float, lead_speed: float, lead_gap: float, oncoming_block: bool, evading: bool, cd: float) -> bool:
	if evading or oncoming_block or cd > 0.0:
		return false
	if lead_gap <= 0.5 or lead_gap > 8.5 or speed < 6.0:
		return false
	if temper <= 0:
		return false
	if temper == 1 and lead_speed > 3.5:
		return false
	return lead_speed < speed * 0.75


func _weather_speed_factor() -> float:
	if sky == null or not is_instance_valid(sky):
		return 1.0
	match sky.weather:
		SkyController.Weather.RAIN:
			return 0.86
		SkyController.Weather.DRIZZLE:
			return 0.94
	return 1.0


func _make_lamp_materials() -> void:
	_lamp_head_mat = _make_glow_material(CarMesh.glow_texture(), Color(1.0, 0.93, 0.78, 0.10))
	_lamp_tail_mat = _make_glow_material(CarMesh.glow_texture(), Color(1.0, 0.16, 0.10, 0.08))
	_lamp_pool_mat = _make_glow_material(CarMesh.beam_texture(), Color(1.0, 0.86, 0.62, 0.0))
	_lamp_ind_mat = _make_glow_material(CarMesh.glow_texture(), Color(1.0, 0.55, 0.08, 0.0))


func _make_glow_material(tex: Texture2D, col: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_texture = tex
	mat.albedo_color = col
	return mat


func _add_occupant_kit(kit: MeshKit, x: float, is_driver: bool, cab_z: float, roof_top: float) -> void:
	var shirt: Color = SHIRTS[randi() % SHIRTS.size()]
	var skin: Color = SKIN_TONES[randi() % SKIN_TONES.size()]
	var hair: Color = Color(0.08, 0.07, 0.06) if randf() < 0.7 else Color(0.42, 0.30, 0.16)
	kit.box(Vector3(0.34, 0.36, 0.20), Vector3(x, roof_top - 0.44, cab_z), shirt)
	kit.sphere(0.105, Vector3(x, roof_top - 0.20, cab_z), skin, 8, 4)
	kit.box(Vector3(0.22, 0.08, 0.22), Vector3(x, roof_top - 0.115, cab_z), hair)
	if is_driver:
		kit.box(Vector3(0.30, 0.05, 0.05), Vector3(x, roof_top - 0.40, cab_z - 0.22), Color(0.04, 0.04, 0.045))
