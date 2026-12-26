class_name ChunkManager
extends Node3D
## Streams the city in and out around the player. Geometry is built per 256 m
## chunk from the baked OSM data; nearby chunks also get building colliders.
## Only chunks close to the player cast sun shadows, so the shadow pass stays
## small on mobile GPUs.
##
## Streaming smoothness (30 FPS on iPad): chunk builds run under a per-frame
## time budget instead of a fixed count, the build queue is ordered toward
## where the player is heading, collider/shadow bookkeeping runs at ~7 Hz
## rather than every frame, and unloaded chunks are kept in a small cache so
## driving back over a recently visited area re-adds meshes instantly instead
## of rebuilding them on the main thread.

const BUILD_RADIUS: float = 800.0
const UNLOAD_RADIUS: float = 1100.0
const COLLIDER_RADIUS: float = 320.0
const LOW_BUILD_RADIUS: float = 470.0
const LOW_UNLOAD_RADIUS: float = 700.0
const LOW_COLLIDER_RADIUS: float = 190.0
const BALANCED_BUILD_RADIUS: float = 620.0
const BALANCED_UNLOAD_RADIUS: float = 900.0
const BALANCED_COLLIDER_RADIUS: float = 250.0
const SHADOW_RADIUS: float = 230.0
const BALANCED_SHADOW_RADIUS: float = 180.0
const MAX_BUILDS_PER_FRAME: int = 2
## Main-thread time allowed for chunk building per frame, in microseconds.
## One chunk may exceed this alone; the budget stops *further* chunks in the
## same frame so a build never chains into a long hitch.
const BUILD_BUDGET_USEC: int = 7000
## Recently unloaded chunk meshes kept for instant re-entry.
const MAX_CACHED_CHUNKS: int = 20
## Collider/shadow bookkeeping interval in seconds.
const AMBIENT_INTERVAL: float = 0.15
## Queue-order bonus (metres of distance) for chunks lying ahead of travel.
const PREDICT_BONUS: float = 180.0
## Governor trim steps per tier: [0] is that tier's default, [3] the lightest.
## Rows are [LOW, BALANCED, HIGH]; High repeats its radius (trim is unused).
const TRIM_BUILD_BY_TIER: Array = [
	[470.0, 400.0, 330.0, 260.0],
	[620.0, 540.0, 470.0, 400.0],
	[800.0, 800.0, 800.0, 800.0],
]
const TRIM_UNLOAD_BY_TIER: Array = [
	[700.0, 600.0, 490.0, 390.0],
	[900.0, 800.0, 700.0, 600.0],
	[1100.0, 1100.0, 1100.0, 1100.0],
]
const TRIM_COLLIDER_BY_TIER: Array = [
	[190.0, 150.0, 115.0, 95.0],
	[250.0, 210.0, 170.0, 135.0],
	[320.0, 320.0, 320.0, 320.0],
]
const TIER_SHADOW_RADIUS: Array[float] = [0.0, BALANCED_SHADOW_RADIUS, SHADOW_RADIUS]
const TRIM_COUNT: int = 4

var target: Node3D

var built_triangles: int = 0
## Street lamps in the loaded chunks (self-test reads it).
var built_lamps: int = 0
var built_props: int = 0
## Cat's-eye reflector studs in the loaded chunks (self-test reads it).
var built_cateyes: int = 0
## Traffic cones at roadworks sites in the loaded chunks (self-test).
var built_cones: int = 0

var build_radius: float = BUILD_RADIUS
var unload_radius: float = UNLOAD_RADIUS
var collider_radius: float = COLLIDER_RADIUS
var shadow_radius: float = SHADOW_RADIUS
var max_builds_per_frame: int = MAX_BUILDS_PER_FRAME
## Per-frame chunk-build budget; the self-test raises this so chunks
## complete promptly (correctness over pacing) -- gameplay keeps 7 ms.
var build_budget_usec: int = BUILD_BUDGET_USEC
var trim_level: int = 0
var build_interval: int = 1
## Startup ramp: the streamed radius grows from 35% to full over ~26 s
## so the game is playable within seconds instead of hitching through
## every nearby chunk build back to back. The self-test disables it.
var stream_ramp_enabled: bool = true
var _radius_scale: float = 0.35
var _stream_time: float = 0.0
var _ramp_t: float = 0.0
var _ramp_last_scale: float = 0.35

var _chunks: Dictionary = {}
var _cache: Dictionary = {}
var _queue: Array[Vector2i] = []
var _wip: ChunkBuilder = null
var _wip_key: Vector2i = Vector2i(999999, 999999)
var _center: Vector2i = Vector2i(999999, 999999)
var _quality_tier: int = 2
var _frame: int = 0
var _ambient_t: float = 0.0
var _vel: Vector2 = Vector2.ZERO
var _last_pos: Vector2 = Vector2.ZERO
var _has_last_pos: bool = false


func _ready() -> void:
	process_priority = 10


## Quality tier: 0 = Low, 1 = Balanced, 2 = High (see Game quality tiers).
## Lower tiers shorten how far the city streams in and keep fewer colliders;
## Low also turns off per-chunk sun shadows.
func set_quality_tier(tier: int) -> void:
	_quality_tier = clampi(tier, 0, 2)
	_apply_radii()


## Legacy two-level entry point: true is Low, false is High.
func set_quality_low(low: bool) -> void:
	set_quality_tier(0 if low else 2)


## Extra trim set by the 30 FPS governor (0 = tier default, 3 = lightest).
func set_trim(level: int) -> void:
	var clamped: int = clampi(level, 0, TRIM_COUNT - 1)
	if clamped == trim_level:
		return
	trim_level = clamped
	_apply_radii()


func _apply_radii() -> void:
	var build_row: Array = TRIM_BUILD_BY_TIER[_quality_tier] as Array
	var unload_row: Array = TRIM_UNLOAD_BY_TIER[_quality_tier] as Array
	var collider_row: Array = TRIM_COLLIDER_BY_TIER[_quality_tier] as Array
	build_radius = float(build_row[trim_level])
	unload_radius = float(unload_row[trim_level])
	collider_radius = float(collider_row[trim_level])
	shadow_radius = TIER_SHADOW_RADIUS[_quality_tier]
	if _quality_tier >= 2:
		build_interval = 1
		max_builds_per_frame = MAX_BUILDS_PER_FRAME
	else:
		# Spread chunk builds over two frames, one at a time, so streaming
		# never starves rendering on weaker devices.
		build_interval = 2
		max_builds_per_frame = 1
	_center = Vector2i(999999, 999999)


func _process(delta: float) -> void:
	if target == null or not WorldData.loaded:
		return
	var p: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	_track_velocity(p, delta)
	var center: Vector2i = WorldData.chunk_of(p)
	if center != _center:
		_center = center
		_refresh(p)
	_stream_time += delta
	_radius_scale = clampf(0.35 + _stream_time / 40.0, 0.35, 1.0) if stream_ramp_enabled else 1.0
	if _radius_scale < 1.0:
		_ramp_t -= delta
		if _ramp_t <= 0.0:
			_ramp_t = 0.5
			if absf(_radius_scale - _ramp_last_scale) > 0.01:
				_ramp_last_scale = _radius_scale
				_refresh(p)
	_frame += 1
	if _frame % maxi(build_interval, 1) == 0:
		_build_step()
	_ambient_t -= delta
	if _ambient_t <= 0.0:
		_ambient_t = AMBIENT_INTERVAL
		_update_colliders(p)
		_update_shadows(p)


## Smoothed travel velocity for predictive queue ordering. Teleports (respawn,
## interiors) reset it rather than briefly streaming the wrong way.
func _track_velocity(p: Vector2, delta: float) -> void:
	if _has_last_pos and delta > 0.001:
		var moved: Vector2 = p - _last_pos
		if moved.length() > 80.0:
			_vel = Vector2.ZERO
		else:
			var inst: Vector2 = moved / delta
			if inst.length() > 45.0:
				inst = inst.normalized() * 45.0
			_vel = _vel.lerp(inst, 0.2)
	_last_pos = p
	_has_last_pos = true


func _refresh(p: Vector2) -> void:
	var eff_radius: float = build_radius * _radius_scale
	# Unload far chunks into the mesh cache (or free them when it is full).
	for key_v: Variant in _chunks.keys():
		var key: Vector2i = key_v
		if WorldData.chunk_rect(key).get_center().distance_to(p) > unload_radius:
			var entry: Dictionary = _chunks[key]
			built_triangles = maxi(0, built_triangles - int(entry.get("tris", 0)))
			built_lamps = maxi(0, built_lamps - int(entry.get("lamps", 0)))
			built_props = maxi(0, built_props - int(entry.get("props", 0)))
			built_cateyes = maxi(0, built_cateyes - int(entry.get("cateyes", 0)))
			built_cones = maxi(0, built_cones - int(entry.get("cones", 0)))
			_chunks.erase(key)
			_store_cached(key, entry, p)

	# Abandon a half-built chunk that has fallen out of range.
	if _wip != null and WorldData.chunk_rect(_wip_key).get_center().distance_to(p) > unload_radius:
		_wip = null
		_wip_key = Vector2i(999999, 999999)

	# Instantly re-add cached chunks that are back in range.
	for key_v: Variant in _cache.keys():
		var key: Vector2i = key_v
		if WorldData.chunk_rect(key).get_center().distance_to(p) <= eff_radius:
			_restore_cached(key)

	_queue.clear()
	var reach: int = int(ceilf(eff_radius / WorldData.CHUNK_SIZE))
	for cx in range(_center.x - reach, _center.x + reach + 1):
		for cz in range(_center.y - reach, _center.y + reach + 1):
			var key: Vector2i = Vector2i(cx, cz)
			if _chunks.has(key) or _cache.has(key) or key == _wip_key or not WorldData.chunks.has(key):
				continue
			if WorldData.chunk_rect(key).get_center().distance_to(p) > eff_radius:
				continue
			_queue.append(key)
	var origin: Vector2 = p
	var vel_dir: Vector2 = _vel.normalized() if _vel.length_squared() > 4.0 else Vector2.ZERO
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		var ca: Vector2 = WorldData.chunk_rect(a).get_center()
		var cb: Vector2 = WorldData.chunk_rect(b).get_center()
		var sa: float = ca.distance_to(origin)
		var sb: float = cb.distance_to(origin)
		if vel_dir != Vector2.ZERO:
			sa -= (ca - origin).normalized().dot(vel_dir) * PREDICT_BONUS
			sb -= (cb - origin).normalized().dot(vel_dir) * PREDICT_BONUS
		return sa < sb
	)


func _build_step() -> void:
	var started: int = Time.get_ticks_usec()
	var built: int = 0
	# Chunk builds are sliced: a half-built chunk (builder in _wip) keeps
	# stepping within this frame's budget instead of one chunk's whole
	# build landing in a single frame as a hitch.
	while (_wip != null or not _queue.is_empty()) and built < max_builds_per_frame:
		if _wip == null:
			var key: Vector2i = _queue.pop_front()
			if _chunks.has(key):
				continue
			if _cache.has(key):
				_restore_cached(key)
				continue
			_wip = ChunkBuilder.new(WorldData)
			_wip_key = key
			if not _wip.begin_chunk(key):
				_wip = null
				_wip_key = Vector2i(999999, 999999)
				built += 1
				continue
		var remaining: int = build_budget_usec - int(Time.get_ticks_usec() - started)
		if _wip.step_chunk(maxi(remaining, 1)):
			_install_chunk(_wip_key, _wip.finish_chunk())
			_wip = null
			_wip_key = Vector2i(999999, 999999)
			built += 1
		if Time.get_ticks_usec() - started >= build_budget_usec:
			break


func _store_cached(key: Vector2i, entry: Dictionary, p: Vector2) -> void:
	var node: Node3D = entry["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return
	# Colliders are cheap to rebuild on re-entry and would otherwise sit in
	# physics space (detached) for no reason while cached.
	var body: Variant = entry.get("body")
	if body != null and is_instance_valid(body):
		(body as Node).queue_free()
		entry["body"] = null
	if _cache.size() >= MAX_CACHED_CHUNKS:
		_evict_farthest_cached(p)
	if node.get_parent() == self:
		remove_child(node)
	node.visible = false
	_cache[key] = entry


func _evict_farthest_cached(p: Vector2) -> void:
	var worst_key: Vector2i = Vector2i(999999, 999999)
	var worst_dist: float = -1.0
	for key_v: Variant in _cache.keys():
		var key: Vector2i = key_v
		var d: float = WorldData.chunk_rect(key).get_center().distance_to(p)
		if d > worst_dist:
			worst_dist = d
			worst_key = key
	if worst_key.x != 999999:
		var entry: Dictionary = _cache[worst_key]
		(entry["node"] as Node3D).queue_free()
		_cache.erase(worst_key)


func _restore_cached(key: Vector2i) -> bool:
	if not _cache.has(key):
		return false
	var entry: Dictionary = _cache[key]
	_cache.erase(key)
	var node: Node3D = entry["node"] as Node3D
	if node == null or not is_instance_valid(node):
		return false
	add_child(node)
	node.visible = true
	# Shadow casting is re-decided by the periodic shadow update; start off so
	# a chunk cached while near cannot cast from far away for a frame.
	var inst: Variant = entry.get("instance")
	if inst != null and is_instance_valid(inst):
		(inst as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chunks[key] = entry
	built_triangles += int(entry.get("tris", 0))
	built_lamps += int(entry.get("lamps", 0))
	built_props += int(entry.get("props", 0))
	built_cateyes += int(entry.get("cateyes", 0))
	built_cones += int(entry.get("cones", 0))
	return true


func _build_chunk(key: Vector2i) -> void:
	var builder: ChunkBuilder = ChunkBuilder.new(WorldData)
	var result: Dictionary = builder.build_chunk(key)
	_install_chunk(key, result)


func _install_chunk(key: Vector2i, result: Dictionary) -> void:
	if result.is_empty():
		return
	var node: Node3D = Node3D.new()
	node.name = "Chunk_%d_%d" % [key.x, key.y]
	var mesh: ArrayMesh = result["mesh"] as ArrayMesh
	var instance: MeshInstance3D = null
	var tri_count: int = 0
	if mesh != null and mesh.get_surface_count() > 0:
		instance = MeshInstance3D.new()
		instance.mesh = mesh
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(instance)
		# The builder counted its own triangles as it went; reading them
		# back off the mesh would copy every vertex array on install.
		if result.has("tris"):
			tri_count = int(result["tris"])
		else:
			for surface in range(mesh.get_surface_count()):
				var arrays: Array = mesh.surface_get_arrays(surface)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
				tri_count += verts.size() / 3
	# Count only chunks that are loaded right now (unloaded ones subtract again).
	built_triangles += tri_count
	var lamps: int = int(result.get("lamps", 0))
	built_lamps += lamps
	var props: int = int(result.get("props", 0))
	built_props += props
	var cateyes: int = int(result.get("cateyes", 0))
	built_cateyes += cateyes
	var cones: int = int(result.get("cones", 0))
	built_cones += cones
	add_child(node)
	_chunks[key] = {
		"node": node,
		"instance": instance,
		"tris": tri_count,
		"lamps": lamps,
		"props": props,
		"cateyes": cateyes,
		"cones": cones,
		"colliders": result["colliders"],
		"body": null,
	}


func _update_colliders(p: Vector2) -> void:
	# Creating/freeing a body with hundreds of shape nodes costs a frame
	# spike; spread boundary crossings over ambient ticks, one each way.
	var made_body: bool = false
	var freed_body: bool = false
	for key_v: Variant in _chunks.keys():
		var key: Vector2i = key_v
		var entry: Dictionary = _chunks[key]
		var distance: float = WorldData.chunk_rect(key).get_center().distance_to(p)
		var body: Variant = entry["body"]
		if distance < collider_radius and body == null and not made_body:
			entry["body"] = _make_body(entry)
			made_body = true
		elif distance > collider_radius + 140.0 and body != null and not freed_body:
			(body as StaticBody3D).queue_free()
			entry["body"] = null
			freed_body = true


## Near chunks cast sun shadows; far chunks skip the shadow pass.
func _update_shadows(p: Vector2) -> void:
	for key_v: Variant in _chunks.keys():
		var key: Vector2i = key_v
		var entry: Dictionary = _chunks[key]
		var instance: MeshInstance3D = entry["instance"] as MeshInstance3D
		if instance == null:
			continue
		var distance: float = WorldData.chunk_rect(key).get_center().distance_to(p)
		var want: bool = shadow_radius > 0.0 and distance <= shadow_radius
		var mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if want else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if instance.cast_shadow != mode:
			instance.cast_shadow = mode


func _make_body(entry: Dictionary) -> StaticBody3D:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "Collision"
	var colliders: Array = entry["colliders"] as Array
	for c_v: Variant in colliders:
		var c: Dictionary = c_v as Dictionary
		var shape: BoxShape3D = BoxShape3D.new()
		shape.size = c["size"] as Vector3
		var cs: CollisionShape3D = CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(Basis(Vector3.UP, float(c["yaw"])), c["center"] as Vector3)
		body.add_child(cs)
	(entry["node"] as Node3D).add_child(body)
	return body


func loaded_chunk_count() -> int:
	return _chunks.size()


func cached_chunk_count() -> int:
	return _cache.size()


func pending_chunk_count() -> int:
	return _queue.size()


func clear_all() -> void:
	for key_v: Variant in _chunks.keys():
		var entry: Dictionary = _chunks[key_v]
		(entry["node"] as Node3D).queue_free()
	for key_v: Variant in _cache.keys():
		var entry: Dictionary = _cache[key_v]
		(entry["node"] as Node3D).queue_free()
	_chunks.clear()
	_cache.clear()
	_queue.clear()
	_wip = null
	_wip_key = Vector2i(999999, 999999)
	built_triangles = 0
	built_lamps = 0
	built_props = 0
	_center = Vector2i(999999, 999999)
