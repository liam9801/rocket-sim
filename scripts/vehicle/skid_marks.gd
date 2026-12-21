class_name SkidMarks
extends MeshInstance3D
## Dark tyre strips left on the road while Liam's rear tyres slide. A small
## ring buffer of flat quads (two triangles each, unshaded, vertex alpha) is
## rebuilt into one ImmediateMesh; the oldest strip drops off when the buffer
## is full, so the cost stays fixed no matter how long the slide.

const MAX_SEGMENTS: int = 240
## Shortest move between two points of the same strip, metres.
const MIN_STEP: float = 0.24
## Longer gaps (a reset, a jump) start a new strip instead of a long streak.
const MAX_STEP: float = 7.0
const MARK_COLOR: Color = Color(0.025, 0.025, 0.03)

## Each entry: {"a": Vector3, "b": Vector3, "c": Vector3, "d": Vector3, "alpha": float}.
var _segments: Array[Dictionary] = []
## Last contact point per wheel since the wheel started sliding.
var _last: Dictionary = {}
var _im: ImmediateMesh = null
var _mat: ShaderMaterial = null
var _total: int = 0


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# World-space vertices: keep the draw always visible to the frustum check.
	custom_aabb = AABB(Vector3(-200000.0, -2000.0, -200000.0), Vector3(400000.0, 4000.0, 400000.0))
	_im = ImmediateMesh.new()
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/skid.gdshader") as Shader
	mesh = _im


## Add the next point of `wheel`'s strip. The first point only sets the anchor.
## Returns true when a new strip segment was laid down.
func add_point(wheel: int, pos: Vector3, half_width: float, alpha: float) -> bool:
	if _im == null or alpha <= 0.0:
		return false
	if not _last.has(wheel):
		_last[wheel] = pos
		return false
	var from: Vector3 = _last[wheel] as Vector3
	var d: Vector3 = pos - from
	var flat: float = Vector2(d.x, d.z).length()
	if flat < MIN_STEP:
		return false
	if flat > MAX_STEP:
		_last[wheel] = pos
		return false
	var dir: Vector2 = Vector2(d.x, d.z) / flat
	var side: Vector3 = Vector3(-dir.y, 0.0, dir.x) * half_width
	_segments.append({
		"a": from - side, "b": from + side, "c": pos + side, "d": pos - side,
		"alpha": alpha,
	})
	while _segments.size() > MAX_SEGMENTS:
		_segments.pop_front()
	_last[wheel] = pos
	_total += 1
	_rebuild()
	return true


## Stop the strip for one wheel: the next point starts a fresh strip.
func lift_wheel(wheel: int) -> void:
	_last.erase(wheel)


## Stop every strip (the car stopped sliding or left the road).
func lift_all() -> void:
	_last.clear()


## Remove every mark on the road (new game, respawn cleanup, self-test).
func clear_marks() -> void:
	_segments.clear()
	_last.clear()
	_rebuild()


## Strips on the road right now (not the running total).
func segment_count() -> int:
	return _segments.size()


## Strips laid down since the marks were last cleared. Used by the self-test.
func total_laid() -> int:
	return _total


func _rebuild() -> void:
	if _im == null:
		return
	_im.clear_surfaces()
	if _segments.is_empty():
		return
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat)
	for seg: Dictionary in _segments:
		var col: Color = Color(MARK_COLOR.r, MARK_COLOR.g, MARK_COLOR.b, float(seg["alpha"]))
		var a: Vector3 = seg["a"] as Vector3
		var b: Vector3 = seg["b"] as Vector3
		var c: Vector3 = seg["c"] as Vector3
		var d: Vector3 = seg["d"] as Vector3
		for v: Vector3 in [a, b, c, a, c, d]:
			_im.surface_set_color(col)
			_im.surface_set_normal(Vector3.UP)
			_im.surface_add_vertex(v)
	_im.surface_end()
