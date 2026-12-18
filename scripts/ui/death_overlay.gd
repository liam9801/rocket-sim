class_name DeathOverlay
extends Control
## Full-screen "WASTED" overlay shown while Liam's dying animation plays and
## until he wakes up at home.

var _active: bool = false
var _timer: float = 0.0
var _bill: int = 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(true)


func show_death(bill: int) -> void:
	_bill = bill
	_timer = 0.0
	_active = true
	visible = true
	queue_redraw()


func hide_death() -> void:
	_active = false
	visible = false


func is_showing() -> bool:
	return _active


func _process(delta: float) -> void:
	if not _active:
		return
	_timer += delta
	queue_redraw()


func _draw() -> void:
	var a: float = clampf(_timer / 0.7, 0.0, 1.0)
	var font: Font = ThemeDB.fallback_font
	# dark red wash + darkening edges
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.01, 0.01, 0.55 * a), true)
	var edge: float = 110.0
	draw_rect(Rect2(0.0, 0.0, size.x, edge), Color(0.0, 0.0, 0.0, 0.55 * a), true)
	draw_rect(Rect2(0.0, size.y - edge, size.x, edge), Color(0.0, 0.0, 0.0, 0.65 * a), true)
	draw_rect(Rect2(0.0, edge, edge * 0.7, size.y - edge * 2.0), Color(0.0, 0.0, 0.0, 0.45 * a), true)
	draw_rect(Rect2(size.x - edge * 0.7, edge, edge * 0.7, size.y - edge * 2.0), Color(0.0, 0.0, 0.0, 0.45 * a), true)

	var c: Vector2 = size * 0.5
	var wasted_a: float = clampf((_timer - 0.25) / 0.6, 0.0, 1.0) * a
	draw_string(font, Vector2(0.0, c.y - 14.0), "WASTED", HORIZONTAL_ALIGNMENT_CENTER, size.x, 78, Color(0.94, 0.18, 0.13, wasted_a))
	draw_string(font, Vector2(0.0, c.y + 34.0), "Liam is down", HORIZONTAL_ALIGNMENT_CENTER, size.x, 24, Color(0.96, 0.94, 0.90, wasted_a))
	draw_string(font, Vector2(0.0, c.y + 70.0), "Medical bill  $%d   ·   Waking up at 139 Cruikshank St" % _bill,
		HORIZONTAL_ALIGNMENT_CENTER, size.x, 17, Color(0.92, 0.82, 0.70, wasted_a))
