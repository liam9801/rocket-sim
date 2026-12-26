class_name PedestrianManager
extends Node3D
## Pedestrians and police officers on foot. Civilians spawn on footpaths beside
## local streets, walk the road graph, dodge a car that is about to hit them,
## flee from gunfire and fight back when shot. Officers dismount from police
## cars and chase or shoot at Liam.

signal crime(stars: int, reason: String)
signal notice(text: String)

const MAX_CIVILIANS: int = 16
const MAX_COPS: int = 6
const SPAWN_INTERVAL: float = 0.4
const DESPAWN_DISTANCE: float = 125.0
const FOOTPATH_LATERAL: float = 1.5
const SIDEWALK_MIN_CLASS: int = 4
const SIDEWALK_MAX_CLASS: int = 6
## How often a walking ped re-checks that its footpath side is dry and clear
## of the carriageway. The check rescans road polylines, so it runs at ~5 Hz
## per ped; plain footpath points are used between checks.
const FOOT_CHECK_INTERVAL: float = 0.18

const JACKETS: Array[Color] = [
	Color(0.10, 0.16, 0.23), Color(0.30, 0.10, 0.10), Color(0.12, 0.24, 0.18),
	Color(0.34, 0.30, 0.22), Color(0.16, 0.16, 0.19), Color(0.42, 0.22, 0.10),
	Color(0.16, 0.22, 0.36), Color(0.55, 0.52, 0.46),
]
const PANTS: Array[Color] = [
	Color(0.07, 0.08, 0.10), Color(0.12, 0.14, 0.18), Color(0.18, 0.17, 0.15),
	Color(0.09, 0.10, 0.12), Color(0.22, 0.24, 0.27),
]
## Bright running kit for the bay-path joggers.
const JOG_KIT: Array[Color] = [
	Color(0.92, 0.45, 0.10), Color(0.15, 0.75, 0.85), Color(0.95, 0.82, 0.15),
	Color(0.85, 0.20, 0.45), Color(0.30, 0.85, 0.45), Color(0.95, 0.95, 0.95),
]
const SKINS: Array[Color] = [
	Color(0.78, 0.58, 0.46), Color(0.66, 0.46, 0.34), Color(0.88, 0.69, 0.56),
	Color(0.52, 0.35, 0.25), Color(0.74, 0.55, 0.42),
]
const HAIRS: Array[Color] = [
	Color(0.09, 0.07, 0.05), Color(0.22, 0.14, 0.08), Color(0.42, 0.30, 0.16),
	Color(0.10, 0.10, 0.11), Color(0.55, 0.48, 0.38),
]
const NAMES: Array[String] = ["Mick", "Sarah", "Davo", "Chloe", "Thanh", "Marco", "Jules", "Sam", "Bec", "Noah", "Priya", "Dec"]
const DOG_COLORS: Array[Color] = [
	Color(0.45, 0.32, 0.20), Color(0.16, 0.13, 0.11), Color(0.85, 0.78, 0.62),
	Color(0.55, 0.53, 0.50), Color(0.62, 0.42, 0.24),
]
const TALK_LINES: Array[String] = [
	"That supermarket on the corner sells Zombik. Keeps you going.",
	"Police take their time getting here, but once they've seen you it's hard to shake them.",
	"Nice brick townhouse, 139 Cruikshank. You live there?",
	"Cruikshank Firearms does a decent pump shotgun if you've got the cash.",
	"Hold LT near someone to get their attention, then press Y to talk.",
	"If you get knocked out you wake up at home. Costs you a medical bill though.",
	"Watch the trams and the traffic round Garden City. Everyone drives like a local.",
	"You can leave the gun in the wheel, mate. Fists work fine.",
]

var player: Player
var car: Car
var sky: SkyController
## Cap on walking civilians. The 30 FPS governor lowers it on weak devices.
var max_civilians: int = MAX_CIVILIANS

var _peds: Array[Dictionary] = []
var _rain_umbrellas: bool = false
var _umbrellas_up: int = 0
## Named mission actors (Finn, Oscar...) live apart from _peds so they never
## count toward the civilian cap, despawn, or answer talk/raycast queries.
var _actors: Dictionary = {}
var _spawn_timer: float = 0.0
var _gunfire_crime_cd: float = 0.0
var _fx: Array[Dictionary] = []
var _tracer_material: StandardMaterial3D


func _ready() -> void:
	_tracer_material = StandardMaterial3D.new()
	_tracer_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_material.albedo_color = Color(1.0, 0.86, 0.5)
	_tracer_material.emission_enabled = true
	_tracer_material.emission = Color(1.0, 0.8, 0.4)
	_tracer_material.emission_energy_multiplier = 3.0
	set_physics_process(true)


func prewarm(origin: Vector2, count: int = 4) -> void:
	for i in range(count):
		_spawn_civilian(origin, 14.0, 65.0)


func _origin() -> Vector2:
	if player != null and player.active_on_foot:
		return Vector2(player.global_position.x, player.global_position.z)
	if car != null:
		return Vector2(car.global_position.x, car.global_position.z)
	return Vector2.ZERO


func _footpath_point(road: RoadData, offset: float, side: float) -> Vector2:
	var off: float = clampf(offset, 0.0, road.length)
	var point: Vector2 = road.point_at_offset(off)
	var dir: Vector2 = road.direction_at_offset(off)
	var right: Vector2 = Vector2(-dir.y, dir.x)
	return point + right * side * (road.width * 0.5 + FOOTPATH_LATERAL)


## True when a footpath point is at least `margin` metres off its own road's
## carriageway. On tight bends the inside offset curve cuts across the road,
## so walkers on that side can end up in the traffic lane without this check.
func _foot_clear(road: RoadData, fp: Vector2, margin: float = 0.45) -> bool:
	var hit: Dictionary = road.closest_point(fp)
	return float(hit["distance"]) > road.width * 0.5 + margin


## Footpath point for a walker: picks the side of the road that is on dry land
## and clear of the carriageway, keeping the walker's current side if it is fine.
func _safe_foot_point(road: RoadData, offset: float, side: float) -> Vector2:
	var fp: Vector2 = _footpath_point(road, offset, side)
	if not WorldData.is_water(fp) and _foot_clear(road, fp):
		return fp
	var alt: Vector2 = _footpath_point(road, offset, -side)
	if not WorldData.is_water(alt) and _foot_clear(road, alt):
		return alt
	if WorldData.is_water(fp) and not WorldData.is_water(alt):
		return alt
	return fp


## Footpath point for a moving ped: full safe-side check at FOOT_CHECK_INTERVAL,
## plain offset point between checks. Flips p["side"] when the safe point is
## on the other side, exactly as the old every-tick comparison did.
func _foot_point_staggered(p: Dictionary, road: RoadData, off: float, side: float, delta: float) -> Vector2:
	var t: float = float(p.get("foot_t", 0.0)) - delta
	if t > 0.0:
		p["foot_t"] = t
		return _footpath_point(road, off, side)
	p["foot_t"] = FOOT_CHECK_INTERVAL
	var fp: Vector2 = _safe_foot_point(road, off, side)
	if not fp.is_equal_approx(_footpath_point(road, off, side)):
		p["side"] = -side
	return fp


## True when a point lies on (or right beside) any drivable carriageway.
func _near_carriageway(p: Vector2, margin: float = 0.5) -> bool:
	var nearby: Array[int] = WorldData.roads_in_radius(p, 14.0, 36)
	for idx: int in nearby:
		var r: RoadData = WorldData.roads[idx]
		if not r.is_drivable():
			continue
		var hit: Dictionary = r.closest_point(p)
		if float(hit["distance"]) <= r.width * 0.5 + margin:
			return true
	return false


func _pick_sidewalk(origin: Vector2, min_dist: float, max_dist: float) -> Dictionary:
	var candidates: Array[int] = WorldData.roads_in_radius(origin, max_dist + 30.0, 280)
	if candidates.is_empty():
		return {}
	for _attempt in range(44):
		var idx: int = candidates[randi() % candidates.size()]
		var road: RoadData = WorldData.roads[idx]
		if not road.is_drivable() or road.is_bridge:
			continue
		if road.road_class < SIDEWALK_MIN_CLASS or road.road_class > SIDEWALK_MAX_CLASS:
			continue
		if road.length < 16.0:
			continue
		var offset: float = randf_range(1.0, road.length - 1.0)
		var point: Vector2 = road.point_at_offset(offset)
		var dist: float = point.distance_to(origin)
		if dist < min_dist or dist > max_dist:
			continue
		var side: float = 1.0 if randf() < 0.5 else -1.0
		var foot: Vector2 = _footpath_point(road, offset, side)
		if WorldData.is_water(foot) or WorldData.is_water(point) or _near_carriageway(foot, 0.35):
			side = -side
			foot = _footpath_point(road, offset, side)
			if WorldData.is_water(foot) or _near_carriageway(foot, 0.35):
				continue
		# make sure the spawn is at the right distance too (curves can bend in)
		var foot_dist: float = foot.distance_to(origin)
		if foot_dist < min_dist * 0.8 or foot_dist > max_dist + 15.0:
			continue
		return {
			"road": road, "index": idx, "offset": offset, "side": side,
			"pos": foot, "dir": 1.0 if randf() < 0.5 else -1.0,
		}
	return {}


## A small dog on a loose wander beside its owner: merged body mesh plus a
## wagging tail pivot. Forward is local -Z, like the pedestrians.
func _make_dog(col: Color) -> Node3D:
	var root: Node3D = Node3D.new()
	root.name = "Dog"
	var dark_c: Color = col.darkened(0.35)
	var kit: MeshKit = MeshKit.new()
	kit.box(Vector3(0.20, 0.24, 0.52), Vector3(0.0, 0.34, 0.0), col)
	kit.box(Vector3(0.19, 0.19, 0.20), Vector3(0.0, 0.44, -0.33), col)
	kit.box(Vector3(0.11, 0.11, 0.15), Vector3(0.0, 0.39, -0.48), col.lightened(0.08))
	kit.box(Vector3(0.05, 0.12, 0.06), Vector3(-0.10, 0.52, -0.33), dark_c)
	kit.box(Vector3(0.05, 0.12, 0.06), Vector3(0.10, 0.52, -0.33), dark_c)
	for sx: float in [-0.07, 0.07]:
		for sz: float in [-0.17, 0.17]:
			kit.box(Vector3(0.06, 0.30, 0.06), Vector3(sx, 0.15, sz), dark_c)
	kit.commit(root, 0.85, 0.0, false, "DogMesh")
	var tail: Node3D = Node3D.new()
	tail.name = "Tail"
	tail.position = Vector3(0.0, 0.44, 0.27)
	root.add_child(tail)
	var tkit: MeshKit = MeshKit.new()
	tkit.box(Vector3(0.05, 0.05, 0.27), Vector3(0.0, 0.03, 0.12), col)
	tkit.commit(tail, 0.85, 0.0, false, "TailMesh")
	return root


func _spawn_civilian(origin: Vector2, min_dist: float = 30.0, max_dist: float = 95.0) -> bool:
	if civilian_count() >= max_civilians:
		return false
	var spot: Dictionary = _pick_sidewalk(origin, min_dist, max_dist)
	if spot.is_empty():
		return false
	var node: PedMesh = PedMesh.new()
	var is_jogger: bool = randf() < 0.10
	var jacket_col: Color = JOG_KIT[randi() % JOG_KIT.size()] if is_jogger else JACKETS[randi() % JACKETS.size()]
	var pants_col: Color = Color(0.10, 0.10, 0.12) if is_jogger else PANTS[randi() % PANTS.size()]
	node.setup(
		jacket_col, pants_col,
		SKINS[randi() % SKINS.size()], HAIRS[randi() % HAIRS.size()], false,
		randi() % 4, randi()
	)
	# everyone is a little different in height and build
	var tall: float = randf_range(0.93, 1.07)
	node.scale = Vector3(randf_range(0.95, 1.04), tall, randf_range(0.95, 1.04))
	add_child(node)
	var pos: Vector2 = spot["pos"] as Vector2
	var road: RoadData = spot["road"] as RoadData
	var dir_vec: Vector2 = road.direction_at_offset(float(spot["offset"])) * signf(float(spot["dir"]))
	var yaw: float = atan2(-dir_vec.x, -dir_vec.y)
	node.position = Vector3(pos.x, WorldData.driving_surface_height(pos), pos.y)
	node.rotation.y = yaw
	var dog: Node3D = null
	var dog_phase: float = randf() * TAU
	if randf() < 0.16:
		# one walker in six has a dog trotting alongside
		dog = _make_dog(DOG_COLORS[randi() % DOG_COLORS.size()])
		dog.position = Vector3(0.62, 0.0, -0.10)
		dog.rotation.y = randf_range(-0.25, 0.25)
		node.add_child(dog)
	var walk_speed: float = randf_range(2.5, 3.2) if is_jogger else randf_range(1.15, 1.65)
	_peds.append({
		"node": node, "kind": "civilian", "road": road, "road_index": int(spot["index"]),
		"offset": float(spot["offset"]), "dir": float(spot["dir"]), "side": float(spot["side"]),
		"pos": pos, "walk_speed": walk_speed, "state": "walk", "dog": dog, "dog_phase": dog_phase,
		"timer": 0.0, "dodge_dir": Vector2.ZERO, "dodge_speed": 4.6, "dive": false, "flee_dir": Vector2.ZERO,
		"yaw": yaw, "health": 100.0, "attack_cd": 0.0, "punch_t": 0.0, "reported": false,
		"name": NAMES[randi() % NAMES.size()], "line_seed": randi() % TALK_LINES.size(),
	})
	if _rain_umbrellas and node.set_umbrella(true):
		_umbrellas_up += 1
	return true


func spawn_cop(pos: Vector3, _stars: int) -> bool:
	if cop_count() >= MAX_COPS:
		return false
	var flat: Vector2 = Vector2(pos.x, pos.z)
	var hit: Dictionary = WorldData.nearest_road(flat, 60.0)
	if hit.is_empty():
		return false
	var road: RoadData = hit["road"] as RoadData
	if road.is_bridge:
		return false
	var offset: float = float(hit["offset"])
	var point: Vector2 = road.point_at_offset(offset)
	var dir: Vector2 = road.direction_at_offset(offset)
	var right: Vector2 = Vector2(-dir.y, dir.x)
	var side: float = 1.0 if (flat - point).dot(right) >= 0.0 else -1.0
	var node: PedMesh = PedMesh.new()
	node.setup(Color(0.08, 0.12, 0.24), Color(0.06, 0.07, 0.10), SKINS[randi() % SKINS.size()], Color(0.05, 0.07, 0.14), true, 0, randi())
	add_child(node)
	node.position = Vector3(flat.x, WorldData.driving_surface_height(flat), flat.y)
	_peds.append({
		"node": node, "kind": "cop", "road": road, "road_index": -1,
		"offset": offset, "dir": 1.0, "side": side,
		"pos": flat, "walk_speed": 3.4, "state": "fight",
		"timer": 0.0, "dodge_dir": Vector2.ZERO, "dodge_speed": 4.6, "dive": false, "flee_dir": Vector2.ZERO,
		"yaw": 0.0, "health": 150.0, "attack_cd": 0.7, "punch_t": 0.0, "reported": false,
		"name": "Officer", "line_seed": 0,
	})
	return true


func _advance_junction(ped: Dictionary, offset: float) -> void:
	var road: RoadData = ped["road"] as RoadData
	var direction: float = float(ped["dir"])
	var junction: Vector2i = road.node_end if direction > 0.0 else road.node_start
	var links: Array = WorldData.road_links.get(junction, []) as Array
	var options: Array[int] = []
	for link: Variant in links:
		var idx: int = int(link)
		if idx == int(ped["road_index"]):
			continue
		var nr: RoadData = WorldData.roads[idx]
		if not nr.is_drivable() or nr.is_bridge:
			continue
		if nr.road_class < SIDEWALK_MIN_CLASS or nr.road_class > SIDEWALK_MAX_CLASS:
			continue
		options.append(idx)
	if options.is_empty():
		ped["dir"] = -direction
		ped["offset"] = clampf(offset, 0.0, road.length)
		return
	var next_index: int = options[randi() % options.size()]
	var next_road: RoadData = WorldData.roads[next_index]
	var forward_through: bool = next_road.node_start == junction
	ped["road"] = next_road
	ped["road_index"] = next_index
	ped["dir"] = 1.0 if forward_through else -1.0
	ped["offset"] = 0.0 if forward_through else next_road.length
	# stay on a footpath point that is not in the water
	var side: float = float(ped["side"])
	if WorldData.is_water(_footpath_point(next_road, float(ped["offset"]), side)) \
			or _near_carriageway(_footpath_point(next_road, float(ped["offset"]), side), 0.25):
		side = -side
		ped["side"] = side
	# Sometimes stop at the corner for a moment before carrying on.
	if randf() < 0.16:
		ped["state"] = "linger"
		ped["timer"] = randf_range(1.0, 2.6)


func _physics_process(delta: float) -> void:
	_update_actors(delta)
	if player == null or car == null:
		return
	_gunfire_crime_cd = maxf(0.0, _gunfire_crime_cd - delta)
	var origin: Vector2 = _origin()
	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = SPAWN_INTERVAL
		var night_now: float = sky.night_factor if sky != null and is_instance_valid(sky) else 0.0
		var cap_now: int = maxi(2, int(round(float(max_civilians) * lerpf(1.0, 0.30, night_now))))
		if civilian_count() < cap_now:
			_spawn_civilian(origin, 30.0, 92.0)
	_update_fx(delta)

	var player_pos2: Vector2 = Vector2(player.global_position.x, player.global_position.z)
	var car_pos2: Vector2 = Vector2(car.global_position.x, car.global_position.z)
	var car_vel2: Vector2 = Vector2(car.linear_velocity.x, car.linear_velocity.z)
	var car_speed: float = car_vel2.length()
	var car_active: bool = car.driver_inside and car_speed > 2.0

	for i in range(_peds.size() - 1, -1, -1):
		var p: Dictionary = _peds[i]
		var node: PedMesh = p["node"] as PedMesh
		if not is_instance_valid(node):
			_peds.remove_at(i)
			continue
		var pos: Vector2 = p["pos"] as Vector2
		var state: String = String(p["state"])
		if state != "down" and pos.distance_to(origin) > DESPAWN_DISTANCE:
			node.queue_free()
			_peds.remove_at(i)
			continue
		p["attack_cd"] = maxf(0.0, float(p["attack_cd"]) - delta)
		p["punch_t"] = maxf(0.0, float(p["punch_t"]) - delta)
		var speed_now: float = 0.0
		var fighting: bool = false

		match state:
			"down":
				p["timer"] = float(p["timer"]) - delta
				if float(p["timer"]) <= 0.0:
					node.queue_free()
					_peds.remove_at(i)
					continue
			"fight":
				fighting = true
				speed_now = _update_fight(p, delta, player_pos2)
				state = String(p["state"])
			"handsup":
				speed_now = 0.0
				p["timer"] = float(p["timer"]) - delta
				if float(p["timer"]) <= 0.0:
					var fd3: Vector2 = p.get("flee_dir", Vector2(1.0, 0.0)) as Vector2
					p["state"] = "dodge"
					p["dodge_dir"] = fd3
					p["dodge_speed"] = randf_range(4.6, 5.4)
					p["timer"] = randf_range(1.8, 2.6)
					p["dive"] = randf() < 0.3
			"talk":
				# paused to talk to Liam, facing him
				var to_p: Vector2 = player_pos2 - pos
				if to_p.length_squared() > 0.04:
					p["yaw"] = atan2(-to_p.x, -to_p.y)
				speed_now = 0.0
				if to_p.length() > 5.5 or player.in_vehicle:
					p["state"] = "return"
			"linger":
				# paused at a corner for a moment, looking down the street
				speed_now = 0.0
				var lroad: RoadData = p["road"] as RoadData
				var ldir: Vector2 = lroad.direction_at_offset(float(p["offset"])) * signf(float(p["dir"]))
				var lyaw: float = atan2(-ldir.x, -ldir.y)
				p["yaw"] = lerp_angle(float(p["yaw"]), lyaw, clampf(6.0 * delta, 0.0, 1.0))
				p["timer"] = float(p["timer"]) - delta
				if float(p["timer"]) <= 0.0:
					# Walk back onto the new road's footpath point first: the old
					# corner point can sit on the new road at a sharp turn.
					p["state"] = "return"
			"dodge":
				var dd: Vector2 = p["dodge_dir"] as Vector2
				var dodge_speed: float = float(p["dodge_speed"])
				var next: Vector2 = pos + dd * dodge_speed * delta
				if WorldData.is_water(next):
					dd = -dd
					p["dodge_dir"] = dd
					next = pos
				pos = next
				speed_now = dodge_speed
				p["yaw"] = atan2(-dd.x, -dd.y)
				var dnode: PedMesh = p["node"] as PedMesh
				if dnode != null:
					var tilt_t: float = -0.55 if bool(p.get("dive", false)) else 0.0
					dnode.rotation.x = lerpf(dnode.rotation.x, tilt_t, clampf(delta * 9.0, 0.0, 1.0))
				p["timer"] = float(p["timer"]) - delta
				if float(p["timer"]) <= 0.0:
					p["state"] = "return"
			"return":
				var rroad: RoadData = p["road"] as RoadData
				var rside: float = float(p["side"])
				var fp: Vector2 = _foot_point_staggered(p, rroad, float(p["offset"]), rside, delta)
				var to_fp: Vector2 = fp - pos
				var d_fp: float = to_fp.length()
				if d_fp < 0.45:
					p["state"] = "walk"
				else:
					var mv: Vector2 = to_fp / d_fp * 2.2 * delta
					var np: Vector2 = pos + mv
					if not WorldData.is_water(np):
						pos = np
					speed_now = 2.2
					p["yaw"] = atan2(-mv.x, -mv.y)
			_:
				var road: RoadData = p["road"] as RoadData
				var off: float = float(p["offset"]) + float(p["dir"]) * float(p["walk_speed"]) * delta
				if off > road.length or off < 0.0:
					_advance_junction(p, off)
					road = p["road"] as RoadData
					off = clampf(float(p["offset"]), 0.0, road.length)
				p["offset"] = off
				var fside: float = float(p["side"])
				var fp2: Vector2 = _foot_point_staggered(p, road, off, fside, delta)
				pos = fp2
				var travel_dir: Vector2 = road.direction_at_offset(off) * signf(float(p["dir"]))
				var walk_yaw: float = atan2(-travel_dir.x, -travel_dir.y)
				p["yaw"] = lerp_angle(float(p["yaw"]), walk_yaw, clampf(10.0 * delta, 0.0, 1.0))
				speed_now = float(p["walk_speed"])
				p["pos"] = pos

		# fighting / chasing updates the ped's own position; pick it up here
		pos = p["pos"] as Vector2
		# react to the player's car
		if String(p["state"]) != "down" and car.driver_inside and car_speed > 0.6:
			if car_speed > 2.0 and pos.distance_to(car_pos2) < 1.35:
				_knock_down(i, true, "Hit a pedestrian with a car")
				state = "down"
				fighting = false
				speed_now = 0.0
			elif car_active and (String(p["state"]) == "walk" or String(p["state"]) == "linger"):
				_check_car_threat(p, pos, car_pos2, car_vel2)

		# on foot, step aside if Liam walks straight into someone
		if (String(p["state"]) == "walk" or String(p["state"]) == "linger") and not player.in_vehicle and pos.distance_to(player_pos2) < 0.95:
			var away_p: Vector2 = pos - player_pos2
			if away_p.length_squared() < 0.01:
				away_p = Vector2(1.0, 0.0)
			p["state"] = "dodge"
			p["dodge_dir"] = away_p.normalized()
			p["dodge_speed"] = 2.6
			p["timer"] = 0.45

		p["pos"] = pos
		# Ground height only changes at kerb/road edges: reuse the last
		# query while the ped stays within 0.6 m of where it was taken.
		var gy: float = float(p.get("gy", -9999.0))
		var gy_dx: float = pos.x - float(p.get("gy_x", 1.0e9))
		var gy_dy: float = pos.y - float(p.get("gy_y", 1.0e9))
		if gy < -9000.0 or gy_dx * gy_dx + gy_dy * gy_dy > 0.36:
			gy = WorldData.driving_surface_height(pos)
			p["gy"] = gy
			p["gy_x"] = pos.x
			p["gy_y"] = pos.y
		node.global_position = Vector3(pos.x, gy, pos.y)
		node.rotation.y = float(p["yaw"])
		if String(p["state"]) != "dodge":
			node.rotation.x = lerpf(node.rotation.x, 0.0, clampf(delta * 6.0, 0.0, 1.0))
		node.animate(
			delta, speed_now, fighting, float(p["punch_t"]),
			String(p["state"]) == "down", String(p["state"]) == "dodge",
			String(p["state"]) == "handsup"
		)
		_update_ped_umbrella(p, node, delta)
		var dog: Node3D = p.get("dog", null) as Node3D
		if dog != null and is_instance_valid(dog):
			var dph: float = float(p.get("dog_phase", 0.0))
			var dog_moving: bool = speed_now > 0.3 and String(p["state"]) != "down"
			dog.position.y = absf(sin(dph)) * 0.035 if dog_moving else 0.0
			var tail: Node3D = dog.get_node_or_null("Tail") as Node3D
			if tail != null:
				tail.rotation.y = sin(dph * 1.7) * 0.55
			p["dog_phase"] = dph + delta * (11.0 if dog_moving else 5.0)
		_peds[i] = p


func _check_car_threat(p: Dictionary, pos: Vector2, car_pos2: Vector2, car_vel2: Vector2) -> void:
	var rel: Vector2 = pos - car_pos2
	var dist: float = rel.length()
	if dist > 26.0 or dist < 0.1:
		return
	var speed_sq: float = maxf(car_vel2.length_squared(), 1.0)
	var t: float = clampf(rel.dot(car_vel2) / speed_sq, 0.0, 2.2)
	if t <= 0.02:
		return
	if car_vel2.dot(rel) <= 0.4:
		return
	var future_car: Vector2 = car_pos2 + car_vel2 * t
	var miss: Vector2 = pos - future_car
	if miss.length() > 3.4:
		return
	var dd: Vector2 = miss.normalized() if miss.length_squared() > 0.01 else rel.normalized()
	var road: RoadData = p["road"] as RoadData
	var road_dir: Vector2 = road.direction_at_offset(float(p["offset"]))
	var right: Vector2 = Vector2(-road_dir.y, road_dir.x)
	# bias away from the carriageway so the dodge moves further onto the footpath
	dd = (dd + right * signf(float(p["side"])) * 0.9).normalized()
	if WorldData.is_water(pos + dd * 2.5):
		dd = -dd
	if dd.length_squared() < 0.01:
		return
	var car_speed: float = car_vel2.length()
	var diving: bool = miss.length() < 1.7 and car_speed > 13.0
	p["state"] = "dodge"
	p["dodge_dir"] = dd
	p["dodge_speed"] = 7.4 if diving else 4.9
	p["timer"] = 1.35 if diving else 1.15
	p["dive"] = diving


## Umbrellas get a playful twirl every so often in the rain.
func _update_ped_umbrella(p: Dictionary, node: PedMesh, delta: float) -> void:
	if node == null or node._umbrella == null or not node._umbrella.visible:
		return
	var tw: float = float(p.get("twirl_t", 0.0)) + delta
	if tw > 9.0:
		tw = 0.0
	p["twirl_t"] = tw
	if tw < 1.1:
		node._umbrella.rotation.y += (1.1 - tw) * 14.0 * delta


func _update_fight(p: Dictionary, delta: float, player_pos2: Vector2) -> float:
	var pos: Vector2 = p["pos"] as Vector2
	var is_cop: bool = String(p["kind"]) == "cop"
	var to_player: Vector2 = player_pos2 - pos
	var d: float = to_player.length()
	if player.in_vehicle:
		if is_cop:
			return 0.0
		p["state"] = "return"
		return 0.0
	if d > (40.0 if is_cop else 32.0):
		p["state"] = "return"
		return 0.0
	var dir2: Vector2 = to_player / maxf(d, 0.001)
	p["yaw"] = atan2(-dir2.x, -dir2.y)
	if is_cop:
		if d > 9.5:
			var np: Vector2 = pos + dir2 * 3.4 * delta
			if not WorldData.is_water(np):
				p["pos"] = np
			return 3.4
		if float(p["attack_cd"]) <= 0.0:
			p["attack_cd"] = randf_range(0.9, 1.4)
			p["punch_t"] = 0.2
			var muzzle: Vector3 = Vector3(pos.x, WorldData.driving_surface_height(pos) + 1.35, pos.y)
			var target: Vector3 = player.global_position + Vector3(0.0, 1.25, 0.0)
			var aim: Vector3 = target + Vector3(randf_range(-1.1, 1.1), randf_range(-0.3, 0.7), randf_range(-1.1, 1.1))
			_spawn_tracer(muzzle, aim)
			if randf() < 0.55:
				player.take_damage(randf_range(5.0, 9.0), muzzle)
		return 0.0
	if d > 1.55:
		var np2: Vector2 = pos + dir2 * 3.7 * delta
		if not WorldData.is_water(np2):
			p["pos"] = np2
		return 3.7
	if float(p["attack_cd"]) <= 0.0:
		p["attack_cd"] = 0.95
		p["punch_t"] = 0.30
		player.take_damage(randf_range(7.0, 11.0), Vector3(pos.x, 1.2, pos.y))
	return 0.0


func _knock_down(index: int, by_player: bool, reason: String) -> void:
	if index < 0 or index >= _peds.size():
		return
	var p: Dictionary = _peds[index]
	if String(p["state"]) == "down":
		return
	p["state"] = "down"
	p["timer"] = 9.0
	p["health"] = 0.0
	var node: PedMesh = p["node"] as PedMesh
	if is_instance_valid(node):
		node.knock_down()
	if by_player:
		var stars: int = 3 if String(p["kind"]) == "cop" else 2
		crime.emit(stars, reason)


func _set_down_from_shot(index: int) -> void:
	var p: Dictionary = _peds[index]
	p["state"] = "down"
	p["timer"] = 9.0
	p["health"] = 0.0
	var node: PedMesh = p["node"] as PedMesh
	if is_instance_valid(node):
		node.knock_down()


func apply_shot(index: int, from_pos: Vector3, damage: float) -> void:
	if index < 0 or index >= _peds.size():
		return
	var p: Dictionary = _peds[index]
	if String(p["state"]) == "down":
		return
	p["health"] = float(p["health"]) - damage
	p["punch_t"] = 0.25
	var is_cop: bool = String(p["kind"]) == "cop"
	var reported: bool = bool(p["reported"])
	if float(p["health"]) <= 0.0:
		if not reported:
			p["reported"] = true
			if is_cop:
				crime.emit(3, "Killed a police officer")
			else:
				crime.emit(2, "Shot a civilian")
		_set_down_from_shot(index)
		return
	if is_cop or randf() < 0.7 or float(p["health"]) < 45.0:
		p["state"] = "fight"
		p["attack_cd"] = 0.4
		p["timer"] = 0.0
	else:
		var pos: Vector2 = p["pos"] as Vector2
		var away: Vector2 = pos - Vector2(from_pos.x, from_pos.z)
		if away.length_squared() < 0.01:
			away = Vector2(1.0, 0.0)
		p["state"] = "dodge"
		p["dodge_dir"] = away.normalized()
		p["dodge_speed"] = 4.7
		p["timer"] = 3.4
	if not reported:
		p["reported"] = true
		if is_cop:
			crime.emit(2, "Shot a police officer")
		else:
			crime.emit(1, "Shot a civilian")


func apply_melee(index: int, from_pos: Vector3, damage: float) -> void:
	if index < 0 or index >= _peds.size():
		return
	var p: Dictionary = _peds[index]
	if String(p["state"]) == "down":
		return
	p["health"] = float(p["health"]) - damage
	p["punch_t"] = 0.25
	var is_cop: bool = String(p["kind"]) == "cop"
	if float(p["health"]) <= 0.0:
		if not bool(p["reported"]):
			p["reported"] = true
			crime.emit(3 if is_cop else 2, "Killed a police officer" if is_cop else "Shot a civilian")
		_set_down_from_shot(index)
		return
	p["state"] = "fight"
	p["attack_cd"] = 0.5
	if not bool(p["reported"]):
		p["reported"] = true
		crime.emit(2 if is_cop else 1, "Assault")


## Best ped centre near a shot direction within `radius_m` of the line,
## returned as a 3D aim point (or empty). Used for aim assist.
func snap_target(from: Vector3, dir: Vector3, max_dist: float, radius_m: float) -> Dictionary:
	var best: Dictionary = {}
	var best_t: float = max_dist
	var best_err: float = radius_m
	for i in range(_peds.size()):
		var p: Dictionary = _peds[i]
		if String(p["state"]) == "down":
			continue
		var pos: Vector2 = p["pos"] as Vector2
		var center: Vector3 = Vector3(pos.x, WorldData.driving_surface_height(pos) + 1.1, pos.y)
		var oc: Vector3 = center - from
		var t: float = oc.dot(dir)
		if t < 0.0 or t > max_dist:
			continue
		var err: float = (from + dir * t).distance_to(center)
		if err <= best_err and t < best_t:
			best_err = err
			best_t = t
			best = {"index": i, "center": center, "distance": t}
	return best


func raycast_hit(from: Vector3, dir: Vector3, max_dist: float) -> Dictionary:
	var best: Dictionary = {}
	var best_t: float = max_dist
	for i in range(_peds.size()):
		var p: Dictionary = _peds[i]
		if String(p["state"]) == "down":
			continue
		var pos: Vector2 = p["pos"] as Vector2
		var center: Vector3 = Vector3(pos.x, WorldData.driving_surface_height(pos) + 1.1, pos.y)
		var oc: Vector3 = center - from
		var t: float = oc.dot(dir)
		if t < 0.0 or t > best_t:
			continue
		var closest: Vector3 = from + dir * t
		if closest.distance_to(center) <= 0.6:
			best_t = t
			best = {"index": i, "distance": t, "point": closest}
	return best


func alert_gunfire(pos: Vector3, radius: float, report_crime: bool = true) -> void:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	var witnesses: int = 0
	for p: Dictionary in _peds:
		if String(p["state"]) == "down":
			continue
		var pp: Vector2 = p["pos"] as Vector2
		var dist_g: float = pp.distance_to(p2)
		var is_cop_g: bool = String(p["kind"]) == "cop"
		if is_cop_g:
			# Officers don't run from gunfire: they move on the shooter.
			if dist_g <= radius * 1.5 and String(p["state"]) != "fight":
				witnesses += 1
				p["state"] = "fight"
				p["attack_cd"] = 0.3
				p["timer"] = 0.0
			continue
		if dist_g > radius:
			continue
		witnesses += 1
		var st_g: String = String(p["state"])
		if st_g == "walk" or st_g == "return" or st_g == "linger" or st_g == "dodge":
			var away: Vector2 = pp - p2
			if away.length_squared() < 0.01:
				away = Vector2(1.0, 0.0)
			away = away.normalized()
			p["flee_dir"] = away
			var roll_g: float = randf()
			if dist_g < 9.0 and roll_g < 0.35 and st_g != "dodge":
				# Very close: hands up first, then run.
				p["state"] = "handsup"
				p["timer"] = randf_range(0.9, 1.4)
				p["dive"] = false
			elif dist_g < 12.0 and roll_g < 0.45:
				# Close: dive for cover as they scatter.
				p["state"] = "dodge"
				p["dodge_dir"] = away
				p["dodge_speed"] = 6.4
				p["timer"] = 1.3
				p["dive"] = true
			else:
				p["state"] = "dodge"
				p["dodge_dir"] = away
				p["dodge_speed"] = randf_range(4.2, 5.2)
				p["timer"] = randf_range(2.2, 3.4)
				p["dive"] = false
	if witnesses > 0 and report_crime and _gunfire_crime_cd <= 0.0:
		_gunfire_crime_cd = 5.0
		crime.emit(1, "Gunfire in public")


func alert_robbery(pos: Vector3, radius: float) -> void:
	var p2: Vector2 = Vector2(pos.x, pos.z)
	for p: Dictionary in _peds:
		if String(p["state"]) == "down" or String(p["kind"]) == "cop":
			continue
		var pp: Vector2 = p["pos"] as Vector2
		if pp.distance_to(p2) <= radius and (String(p["state"]) == "walk" or String(p["state"]) == "return" or String(p["state"]) == "linger"):
			var away: Vector2 = pp - p2
			if away.length_squared() < 0.01:
				away = Vector2(1.0, 0.0)
			p["state"] = "dodge"
			p["dodge_dir"] = away.normalized()
			p["dodge_speed"] = 4.6
			p["timer"] = 4.0


func clear_cops() -> void:
	for i in range(_peds.size() - 1, -1, -1):
		if String(_peds[i]["kind"]) == "cop":
			var node: PedMesh = _peds[i]["node"] as PedMesh
			if is_instance_valid(node):
				node.queue_free()
			_peds.remove_at(i)


func calm_all() -> void:
	for p: Dictionary in _peds:
		if String(p["kind"]) == "cop":
			continue
		if String(p["state"]) == "fight":
			p["state"] = "return"
		elif String(p["state"]) == "dodge" and float(p["timer"]) > 1.5:
			p["timer"] = 0.3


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
	add_child(instance)
	instance.global_position = (from + to) * 0.5
	var dir: Vector3 = (to - from).normalized()
	var up: Vector3 = Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	instance.look_at(instance.global_position + dir, up)
	_fx.append({"node": instance, "ttl": 0.06})


func _update_fx(delta: float) -> void:
	for i in range(_fx.size() - 1, -1, -1):
		var entry: Dictionary = _fx[i]
		var ttl: float = float(entry["ttl"]) - delta
		var node: Node3D = entry["node"] as Node3D
		if ttl <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_fx.remove_at(i)
		else:
			entry["ttl"] = ttl
			_fx[i] = entry


## Rainy weather: walking civilians raise their umbrellas, cops and
## anyone with an umbrella mesh missing keep their hands free.
func set_rain_umbrellas(on: bool) -> void:
	_rain_umbrellas = on
	_umbrellas_up = 0
	for ped: Dictionary in _peds:
		if str(ped.get("kind", "")) != "civilian":
			continue
		var node: PedMesh = ped.get("node", null) as PedMesh
		if on and node != null and node.set_umbrella(on):
			_umbrellas_up += 1


func umbrellas_up() -> int:
	return _umbrellas_up


func ped_count() -> int:
	return _peds.size()


func civilian_count() -> int:
	var count: int = 0
	for p: Dictionary in _peds:
		if String(p["kind"]) == "civilian":
			count += 1
	return count


func cop_count() -> int:
	var count: int = 0
	for p: Dictionary in _peds:
		if String(p["kind"]) == "cop":
			count += 1
	return count


func fighting_count() -> int:
	var count: int = 0
	for p: Dictionary in _peds:
		if String(p["state"]) == "fight" and String(p["kind"]) != "cop":
			count += 1
	return count


func dodging_count() -> int:
	var count: int = 0
	for p: Dictionary in _peds:
		if String(p["state"]) == "dodge":
			count += 1
	return count


## True when there is at least one walker and every walking pedestrian is clear
## of the carriageway (further than half the road width from the centreline).
func all_walkers_on_footpath() -> bool:
	var walkers: int = 0
	for p: Dictionary in _peds:
		if String(p["state"]) != "walk":
			continue
		walkers += 1
		var road: RoadData = p["road"] as RoadData
		var pos: Vector2 = p["pos"] as Vector2
		var hit: Dictionary = road.closest_point(pos)
		if float(hit["distance"]) <= road.width * 0.5 + 0.2:
			print("WALKER OFF FOOTPATH dist=%.2f half=%.2f lateral=%.2f side=%.0f off=%.1f len=%.1f class=%d state=%s timer=%.2f" % [
				float(hit["distance"]), road.width * 0.5, float(hit["distance"]) - road.width * 0.5, float(p["side"]),
				float(p["offset"]), road.length, road.road_class, String(p["state"]), float(p["timer"])
			])
			return false
	return walkers > 0


## Best pedestrian Liam could talk to while holding LT (aim).
func talk_candidate(player_pos: Vector3, look_yaw: float, aiming: bool) -> int:
	if not aiming:
		return -1
	var flat: Vector2 = Vector2(player_pos.x, player_pos.z)
	var fwd: Vector2 = Vector2(-sin(look_yaw), -cos(look_yaw))
	var best: int = -1
	var best_score: float = 999.0
	for i in range(_peds.size()):
		var p: Dictionary = _peds[i]
		var st: String = String(p["state"])
		if st == "down" or st == "fight":
			continue
		var pp: Vector2 = p["pos"] as Vector2
		var to: Vector2 = pp - flat
		var d: float = to.length()
		if d > 4.4 or d < 0.2:
			continue
		var dot: float = fwd.dot(to / d)
		if dot < 0.2:
			continue
		var score: float = d - dot * 1.6
		if score < best_score:
			best_score = score
			best = i
	return best


func start_talk(index: int, player_pos: Vector3) -> Dictionary:
	if index < 0 or index >= _peds.size():
		return {}
	var p: Dictionary = _peds[index]
	var st: String = String(p["state"])
	if st == "down" or st == "fight":
		return {}
	p["state"] = "talk"
	p["timer"] = 0.0
	var pp: Vector2 = p["pos"] as Vector2
	var to: Vector2 = Vector2(player_pos.x, player_pos.z) - pp
	if to.length_squared() > 0.001:
		p["yaw"] = atan2(-to.x, -to.y)
	var is_cop: bool = String(p["kind"]) == "cop"
	var ped_name: String = "Officer" if is_cop else String(p.get("name", "Local"))
	var lines: Array[String] = []
	if is_cop:
		lines = ["Keep walking, Liam.", "I've got my eye on you tonight.", "Don't start anything and we won't have a problem."]
	else:
		var seed_i: int = int(p.get("line_seed", 0))
		lines = [
			"G'day, I'm %s. Lovely night in Port Melbourne." % ped_name,
			TALK_LINES[seed_i % TALK_LINES.size()],
			"Catch you round - I'm off.",
		]
	_peds[index] = p
	return {"name": ped_name, "lines": lines, "index": index}


func end_talk(index: int) -> void:
	if index < 0 or index >= _peds.size():
		return
	var p: Dictionary = _peds[index]
	if String(p["state"]) == "talk":
		p["state"] = "return"


func talk_state(index: int) -> String:
	if index < 0 or index >= _peds.size():
		return ""
	return String(_peds[index]["state"])


func ped_display_name(index: int) -> String:
	if index < 0 or index >= _peds.size():
		return "Local"
	var p: Dictionary = _peds[index]
	if String(p["kind"]) == "cop":
		return "Officer"
	return String(p.get("name", "Local"))


func nearest_ped_index(pos: Vector3) -> int:
	var best: int = -1
	var best_d: float = 9999.0
	var p2: Vector2 = Vector2(pos.x, pos.z)
	for i in range(_peds.size()):
		if String(_peds[i]["state"]) == "down":
			continue
		var pp: Vector2 = _peds[i]["pos"] as Vector2
		var d: float = pp.distance_to(p2)
		if d < best_d:
			best_d = d
			best = i
	return best


# ---------------------------------------------------------------------------
# Named mission actors (persistent, never counted as civilians)
# ---------------------------------------------------------------------------

## Place a persistent, named character at a fixed spot (for example Finn and
## Oscar outside Guzman y Gomez). look keys: jacket, pants, skin, hair (Color),
## style (int), is_cop (bool), look_seed (int).
func spawn_actor(id: String, display_name: String, pos: Vector3, yaw: float, look: Dictionary = {}) -> bool:
	if id.is_empty() or _actors.has(id):
		return false
	var jacket: Color = look.get("jacket", Color(0.18, 0.20, 0.24)) as Color
	var pants: Color = look.get("pants", Color(0.09, 0.10, 0.12)) as Color
	var skin: Color = look.get("skin", SKINS[randi() % SKINS.size()]) as Color
	var hair: Color = look.get("hair", HAIRS[randi() % HAIRS.size()]) as Color
	var style: int = int(look.get("style", randi() % 4))
	var is_cop: bool = bool(look.get("is_cop", false))
	var look_seed: int = int(look.get("look_seed", randi()))
	var node: PedMesh = PedMesh.new()
	node.name = "Actor_" + id
	node.setup(jacket, pants, skin, hair, is_cop, style, look_seed)
	add_child(node)
	var gy: float = WorldData.driving_surface_height(Vector2(pos.x, pos.z))
	node.position = Vector3(pos.x, gy, pos.z)
	node.rotation.y = yaw
	_actors[id] = {
		"node": node, "name": display_name, "pos": Vector2(pos.x, pos.z), "gy": gy,
		"yaw": yaw, "base_yaw": yaw, "hands_up": false, "talking": false,
		"face_timer": 0.0,
	}
	return true


func actor_set_hands_up(id: String, on: bool) -> void:
	if not _actors.has(id):
		return
	var a: Dictionary = _actors[id] as Dictionary
	a["hands_up"] = on
	var node: PedMesh = a["node"] as PedMesh
	if is_instance_valid(node):
		node.set_hands_up(on)
	_actors[id] = a


func actor_set_talking(id: String, on: bool) -> void:
	if not _actors.has(id):
		return
	var a: Dictionary = _actors[id] as Dictionary
	a["talking"] = on
	var node: PedMesh = a["node"] as PedMesh
	if is_instance_valid(node):
		node.set_talking(on)
	_actors[id] = a


## Turn an actor to face a world point and keep that heading as their new post yaw.
func actor_face(id: String, target: Vector3) -> void:
	if not _actors.has(id):
		return
	var a: Dictionary = _actors[id] as Dictionary
	var pos: Vector2 = a["pos"] as Vector2
	var to: Vector2 = Vector2(target.x, target.z) - pos
	if to.length_squared() < 0.0001:
		return
	var yaw: float = atan2(-to.x, -to.y)
	a["yaw"] = yaw
	a["base_yaw"] = yaw
	a["face_timer"] = 2.5
	var node: PedMesh = a["node"] as PedMesh
	if is_instance_valid(node):
		node.rotation.y = yaw
	_actors[id] = a


func actor_position(id: String) -> Vector3:
	if not _actors.has(id):
		return Vector3.ZERO
	var a: Dictionary = _actors[id] as Dictionary
	var pos: Vector2 = a["pos"] as Vector2
	return Vector3(pos.x, float(a["gy"]), pos.y)


func actor_yaw(id: String) -> float:
	if not _actors.has(id):
		return 0.0
	return float((_actors[id] as Dictionary)["base_yaw"])


func actor_teleport(id: String, pos: Vector3, yaw: float) -> void:
	if not _actors.has(id):
		return
	var a: Dictionary = _actors[id] as Dictionary
	var gy: float = WorldData.driving_surface_height(Vector2(pos.x, pos.z))
	a["pos"] = Vector2(pos.x, pos.z)
	a["gy"] = gy
	a["yaw"] = yaw
	a["base_yaw"] = yaw
	a["face_timer"] = 0.0
	var node: PedMesh = a["node"] as PedMesh
	if is_instance_valid(node):
		node.position = Vector3(pos.x, gy, pos.z)
		node.rotation.y = yaw
	_actors[id] = a


func actor_set_visible(id: String, on: bool) -> void:
	if not _actors.has(id):
		return
	var node: PedMesh = (_actors[id] as Dictionary)["node"] as PedMesh
	if is_instance_valid(node):
		node.visible = on


func actor_exists(id: String) -> bool:
	return _actors.has(id)


func actor_display_name(id: String) -> String:
	if not _actors.has(id):
		return ""
	return String((_actors[id] as Dictionary)["name"])


func remove_actor(id: String) -> void:
	if not _actors.has(id):
		return
	var a: Dictionary = _actors[id] as Dictionary
	var node: PedMesh = a["node"] as PedMesh
	if is_instance_valid(node):
		node.queue_free()
	_actors.erase(id)


func actor_count() -> int:
	return _actors.size()


## Actors idle at their post, breathe, and turn to face Liam when he is close.
func _update_actors(delta: float) -> void:
	if _actors.is_empty():
		return
	var have_player: bool = player != null and player.active_on_foot and not player.in_vehicle
	var ppos: Vector2 = Vector2(player.global_position.x, player.global_position.z) if have_player else Vector2.ZERO
	for key: Variant in _actors.keys():
		var id: String = String(key)
		var a: Dictionary = _actors[id] as Dictionary
		var node: PedMesh = a["node"] as PedMesh
		if not is_instance_valid(node):
			_actors.erase(id)
			continue
		var pos: Vector2 = a["pos"] as Vector2
		var cur_yaw: float = float(a["yaw"])
		var base_yaw: float = float(a["base_yaw"])
		var face_timer: float = maxf(0.0, float(a["face_timer"]) - delta)
		a["face_timer"] = face_timer
		var target_yaw: float = base_yaw
		if face_timer <= 0.0 and have_player:
			var to_p: Vector2 = ppos - pos
			var d: float = to_p.length()
			if d > 0.25 and d < 9.0:
				target_yaw = atan2(-to_p.x, -to_p.y)
		cur_yaw = lerp_angle(cur_yaw, target_yaw, clampf(5.0 * delta, 0.0, 1.0))
		a["yaw"] = cur_yaw
		node.global_position = Vector3(pos.x, float(a["gy"]), pos.y)
		node.rotation.y = cur_yaw
		node.animate(delta, 0.0, false, 0.0, false, false, bool(a["hands_up"]))
		_actors[id] = a
