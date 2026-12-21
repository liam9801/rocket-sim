class_name ChunkManager
extends Node3D
## Streams the city in and out around the player. Geometry is built per 256 m
## chunk from the baked OSM data; nearby chunks also get building colliders.
## Only chunks close to the player cast sun shadows, so the shadow pass stays
## small on mobile GPUs.

const BUILD_RADIUS: float = 800.0
const UNLOAD_RADIUS: float = 1100.0
const COLLIDER_RADIUS: float = 320.0
const LOW_BUILD_RADIUS: float = 470.0
const LOW_UNLOAD_RADIUS: float = 700.0
const LOW_COLLIDER_RADIUS: float = 190.0
const SHADOW_RADIUS: float = 230.0
const MAX_BUILDS_PER_FRAME: int = 1
## Low trim steps from the 30 FPS governor: [0] is the Low default, [3] is the
## lightest city (short view, few colliders, one chunk built every other frame).
const TRIM_BUILD: Array[float] = [470.0, 400.0, 330.0, 260.0]
const TRIM_UNLOAD: Array[float] = [700.0, 600.0, 490.0, 390.0]
const TRIM_COLLIDER: Array[float] = [190.0, 150.0, 115.0, 95.0]
const TRIM_COUNT: int = 4

var target: Node3D

var built_triangles: int = 0
## Street lamps in the loaded chunks (self-test reads it).
var built_lamps: int = 0

var build_radius: float = BUILD_RADIUS
var unload_radius: float = UNLOAD_RADIUS
var collider_radius: float = COLLIDER_RADIUS
var shadow_radius: float = SHADOW_RADIUS
var max_builds_per_frame: int = MAX_BUILDS_PER_FRAME
var trim_level: int = 0
var build_interval: int = 1

var _chunks: Dictionary = {}
var _queue: Array[Vector2i] = []
var _center: Vector2i = Vector2i(999999, 999999)
var _low: bool = false
var _frame: int = 0


func _ready() -> void:
	process_priority = 10


## Low quality shortens how far the city streams in, keeps fewer colliders and
## turns off per-chunk sun shadows.
func set_quality_low(low: bool) -> void:
	_low = low
	_apply_radii()


## Extra Low trim set by the 30 FPS governor (0 = Low default, 3 = lightest).
func set_trim(level: int) -> void:
	var clamped: int = clampi(level, 0, TRIM_COUNT - 1)
	if clamped == trim_level:
		return
	trim_level = clamped
	_apply_radii()


func _apply_radii() -> void:
	if _low:
		build_radius = TRIM_BUILD[trim_level]
		unload_radius = TRIM_UNLOAD[trim_level]
		collider_radius = TRIM_COLLIDER[trim_level]
		shadow_radius = 0.0
		# Spread chunk builds over two frames so streams do not hitch the iPad.
		build_interval = 2
	else:
		build_radius = BUILD_RADIUS
		unload_radius = UNLOAD_RADIUS
		collider_radius = COLLIDER_RADIUS
		shadow_radius = SHADOW_RADIUS
		build_interval = 1
	max_builds_per_frame = MAX_BUILDS_PER_FRAME
	_center = Vector2i(999999, 999999)


func _process(_delta: float) -> void:
	if target == null or not WorldData.loaded:
		return
	var p: Vector2 = Vector2(target.global_position.x, target.global_position.z)
	var center: Vector2i = WorldData.chunk_of(p)
	if center != _center:
		_center = center
		_refresh(p)
	_frame += 1
	if _frame % maxi(build_interval, 1) == 0:
		_build_step()
	_update_colliders(p)
	_update_shadows(p)


func _refresh(p: Vector2) -> void:
	# unload far chunks
	for key_v: Variant in _chunks.keys():
		var key: Vector2i = key_v
		if WorldData.chunk_rect(key).get_center().distance_to(p) > unload_radius:
			var entry: Dictionary = _chunks[key]
			built_triangles = maxi(0, built_triangles - int(entry.get("tris", 0)))
			built_lamps = maxi(0, built_lamps - int(entry.get("lamps", 0)))
			(entry["node"] as Node3D).queue_free()
			_chunks.erase(key)

	_queue.clear()
	var reach: int = int(ceilf(build_radius / WorldData.CHUNK_SIZE))
	for cx in range(_center.x - reach, _center.x + reach + 1):
		for cz in range(_center.y - reach, _center.y + reach + 1):
			var key: Vector2i = Vector2i(cx, cz)
			if _chunks.has(key) or not WorldData.chunks.has(key):
				continue
			if WorldData.chunk_rect(key).get_center().distance_to(p) > build_radius:
				continue
			_queue.append(key)
	var origin: Vector2 = p
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return WorldData.chunk_rect(a).get_center().distance_squared_to(origin) < WorldData.chunk_rect(b).get_center().distance_squared_to(origin)
	)


func _build_step() -> void:
	var built: int = 0
	while built < max_builds_per_frame and not _queue.is_empty():
		var key: Vector2i = _queue.pop_front()
		if _chunks.has(key):
			continue
		_build_chunk(key)
		built += 1


func _build_chunk(key: Vector2i) -> void:
	var builder: ChunkBuilder = ChunkBuilder.new(WorldData)
	var result: Dictionary = builder.build_chunk(key)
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
		for surface in range(mesh.get_surface_count()):
			var arrays: Array = mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			tri_count += verts.size() / 3
	# Count only chunks that are loaded right now (unloaded ones subtract again).
	built_triangles += tri_count
	var lamps: int = int(result.get("lamps", 0))
	built_lamps += lamps
	add_child(node)
	_chunks[key] = {
		"node": node,
		"instance": instance,
		"tris": tri_count,
		"lamps": lamps,
		"colliders": result["colliders"],
		"body": null,
	}


func _update_colliders(p: Vector2) -> void:
	for key_v: Variant in _chunks.keys():
		var key: Vector2i = key_v
		var entry: Dictionary = _chunks[key]
		var distance: float = WorldData.chunk_rect(key).get_center().distance_to(p)
		var body: Variant = entry["body"]
		if distance < collider_radius and body == null:
			entry["body"] = _make_body(entry)
		elif distance > collider_radius + 140.0 and body != null:
			(body as StaticBody3D).queue_free()
			entry["body"] = null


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


func pending_chunk_count() -> int:
	return _queue.size()


func clear_all() -> void:
	for key_v: Variant in _chunks.keys():
		var entry: Dictionary = _chunks[key_v]
		(entry["node"] as Node3D).queue_free()
	_chunks.clear()
	_queue.clear()
	built_triangles = 0
	built_lamps = 0
	_center = Vector2i(999999, 999999)
