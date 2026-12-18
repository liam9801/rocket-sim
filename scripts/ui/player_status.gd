class_name PlayerStatus
extends Control
## Top-left identity card: Liam's badge, health bar and current state
## (DRIVING / ON FOOT, FOCUS when both sticks are held down, HURT when low).

var player: Player
var _t: float = 0.0
var _redraw_acc: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_t += delta
	_redraw_acc += delta
	if _redraw_acc >= 0.07:
		_redraw_acc = 0.0
		queue_redraw()


func _panel_style(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(14)
	return style


func _draw() -> void:
	if player == null:
		return
	var font: Font = ThemeDB.fallback_font
	var h: float = size.y
	draw_style_box(_panel_style(Color(0.03, 0.045, 0.065, 0.72), Color(1.0, 1.0, 1.0, 0.12), 1), Rect2(0.0, 0.0, size.x, h))

	var hp: float = clampf(player.health / Player.MAX_HEALTH, 0.0, 1.0)
	var hurt: bool = hp < 0.3
	# avatar badge
	var badge: Vector2 = Vector2(28.0, h * 0.5)
	draw_circle(badge, 19.0, Color(0.11, 0.18, 0.30))
	var ring_color: Color = Color(0.98, 0.82, 0.4, 0.9)
	if player.focus_active:
		ring_color = Color(0.45, 0.82, 1.0, 0.95)
	elif hurt:
		ring_color = Color(1.0, 0.3, 0.26, 0.7 + 0.3 * sin(_t * 9.0))
	draw_arc(badge, 19.0, 0.0, TAU, 32, ring_color, 2.2, true)
	draw_string(font, badge + Vector2(-7.0, 7.0), "L", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.98, 0.86, 0.52))

	# name and state
	draw_string(font, Vector2(56.0, 23.0), "LIAM", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.97, 0.97, 0.99))
	var state_txt: String = "DRIVING" if player.in_vehicle else "ON FOOT"
	var state_col: Color = Color(0.72, 0.80, 0.9, 0.85)
	if player.focus_active:
		state_txt += " · FOCUS"
		state_col = Color(0.5, 0.84, 1.0, 0.98)
	elif hurt:
		state_txt += " · HURT"
		state_col = Color(1.0, 0.52, 0.46, 0.95)
	draw_string(font, Vector2(56.0, h - 10.0), state_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, state_col)

	# health bar
	var bar_w: float = 112.0
	var bar_x: float = size.x - bar_w - 14.0
	var bar_y: float = 14.0
	draw_style_box(_panel_style(Color(0.0, 0.0, 0.0, 0.55), Color(1.0, 1.0, 1.0, 0.12), 1), Rect2(bar_x, bar_y, bar_w, 11.0))
	var fill_col: Color = Color(0.92, 0.27, 0.24).lerp(Color(0.34, 0.82, 0.5), hp)
	if hp > 0.001:
		draw_style_box(_panel_style(fill_col, Color(0.0, 0.0, 0.0, 0.0), 0), Rect2(bar_x + 1.0, bar_y + 1.0, maxf(2.0, (bar_w - 2.0) * hp), 9.0))
	draw_string(font, Vector2(bar_x, h - 10.0), "HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.66, 0.74, 0.84, 0.8))
	draw_string(font, Vector2(size.x - 76.0, h - 10.0), "%d" % int(ceil(player.health)), HORIZONTAL_ALIGNMENT_RIGHT, 62.0, 11, fill_col.lightened(0.2))
