class_name WantedStars
extends Control
## GTA-style five-star wanted display. Empty slots are faint; earned stars
## glow gold and pulse.

var stars: int = 0
## True while a police officer can see Liam: stars burn steady gold.
## While the police are searching, GTA-style, the stars flash grey.
var spotted: bool = true
var _t: float = 0.0
var _redraw_acc: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_redraw_acc += delta
	if _redraw_acc >= 0.09:
		_redraw_acc = 0.0
		queue_redraw()


func _draw() -> void:
	var slot: float = 38.0
	var cy: float = size.y * 0.5
	for i in range(5):
		var cx: float = size.x - 18.0 - float(4 - i) * slot
		var center: Vector2 = Vector2(cx, cy)
		if i < stars and not spotted:
			var flash: float = 0.5 + 0.5 * sin(_t * 9.0 + float(i) * 0.4)
			var scol: Color = Color(1.0, 0.84, 0.28).lerp(Color(0.72, 0.76, 0.84), flash)
			draw_colored_polygon(_star_points(center, 14.5, 6.2), scol)
			draw_polyline(_star_outline(center, 14.5, 6.2), Color(1.0, 1.0, 1.0, 0.55), 1.5, true)
		elif i < stars:
			var pulse: float = 0.84 + 0.16 * sin(_t * 5.0 + float(i) * 0.5)
			var glow: Color = Color(1.0, 0.78, 0.2, 0.22 * pulse)
			draw_circle(center, 17.0, glow)
			draw_colored_polygon(_star_points(center, 14.5, 6.2), Color(1.0, 0.84, 0.28, pulse))
			draw_polyline(_star_outline(center, 14.5, 6.2), Color(1.0, 0.96, 0.78, 0.9), 1.5, true)
		else:
			draw_colored_polygon(_star_points(center, 13.5, 5.8), Color(1.0, 1.0, 1.0, 0.09))
			draw_polyline(_star_outline(center, 13.5, 5.8), Color(1.0, 1.0, 1.0, 0.22), 1.3, true)


func _star_points(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(10):
		var radius: float = outer if i % 2 == 0 else inner
		var ang: float = -PI * 0.5 + float(i) * PI / 5.0
		pts.append(center + Vector2(cos(ang), sin(ang)) * radius)
	return pts


func _star_outline(center: Vector2, outer: float, inner: float) -> PackedVector2Array:
	var pts: PackedVector2Array = _star_points(center, outer, inner)
	var out: PackedVector2Array = PackedVector2Array()
	for p: Vector2 in pts:
		out.append(p)
	out.append(pts[0])
	return out
