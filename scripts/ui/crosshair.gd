class_name Crosshair
extends Control
## On-foot aiming reticle: a faint dot when relaxed, full cross when aiming
## or just after a shot.

var player: Player
var _redraw_acc: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_redraw_acc += delta
	if _redraw_acc >= 0.05:
		_redraw_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if player == null or not player.active_on_foot or player.wheel_open:
		return
	var c: Vector2 = size * 0.5
	if player.is_showing_crosshair():
		var gap: float = 8.0
		var length: float = 10.0
		var col: Color = Color(1.0, 1.0, 1.0, 0.9)
		var shadow: Color = Color(0.0, 0.0, 0.0, 0.55)
		var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
		for d: Vector2 in dirs:
			draw_line(c + d * gap, c + d * (gap + length + 1.0), shadow, 4.0, true)
		for d: Vector2 in dirs:
			draw_line(c + d * gap, c + d * (gap + length), col, 2.0, true)
		draw_circle(c, 2.2, col)
	else:
		draw_circle(c, 3.0, Color(0.0, 0.0, 0.0, 0.35))
		draw_circle(c, 1.8, Color(1.0, 1.0, 1.0, 0.55))
