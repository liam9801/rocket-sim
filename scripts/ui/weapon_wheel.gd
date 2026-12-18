class_name WeaponWheel
extends Control
## Weapon wheel overlay: hold the wheel button, highlight with the right stick
## or D-pad, release to equip. Slots can also be tapped or clicked.

const SLOT_W: float = 250.0
const SLOT_H: float = 210.0
const SLOT_GAP: float = 28.0

var player: Player


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(true)


func _process(_delta: float) -> void:
	if player == null:
		return
	var open: bool = player.wheel_open
	if visible != open:
		visible = open
		mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	if open:
		queue_redraw()


func _slot_rects() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if player == null or player.weapons.is_empty():
		return out
	var count: int = player.weapons.size()
	var total: float = float(count) * SLOT_W + float(count - 1) * SLOT_GAP
	var c: Vector2 = size * 0.5
	var start_x: float = c.x - total * 0.5
	var top: float = c.y - SLOT_H * 0.5 - 8.0
	for i in range(count):
		out.append(Rect2(start_x + float(i) * (SLOT_W + SLOT_GAP), top, SLOT_W, SLOT_H))
	return out


func _panel_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 10
	return style


func _gui_input(event: InputEvent) -> void:
	if player == null or not player.wheel_open:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var rects: Array[Rect2] = _slot_rects()
	for i in range(rects.size()):
		if rects[i].has_point(mb.position):
			player.select_weapon(i)
			accept_event()
			return


func _draw() -> void:
	if player == null or player.weapons.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var c: Vector2 = size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.014, 0.024, 0.58), true)
	draw_string(font, Vector2(0.0, c.y - 182.0), "WEAPON WHEEL", HORIZONTAL_ALIGNMENT_CENTER, size.x, 28, Color(0.98, 0.82, 0.4))
	draw_string(font, Vector2(0.0, c.y - 154.0), "Right stick or D-pad left / right to choose - release to equip", HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Color(0.9, 0.92, 0.96, 0.72))

	var rects: Array[Rect2] = _slot_rects()
	for i in range(rects.size()):
		var w: WeaponDef = player.weapons[i]
		var rect: Rect2 = rects[i]
		var highlighted: bool = i == player.wheel_index
		var equipped: bool = i == player.weapon_index
		var bg: Color = Color(0.16, 0.11, 0.055, 0.95) if highlighted else Color(0.05, 0.07, 0.10, 0.92)
		var border: Color = Color(1.0, 0.68, 0.26, 1.0) if highlighted else Color(1.0, 1.0, 1.0, 0.18)
		draw_style_box(_panel_style(bg, border, 3 if highlighted else 1), rect)

		var icon_center: Vector2 = Vector2(rect.position.x + rect.size.x * 0.5, rect.position.y + 88.0)
		var ink: Color = Color(0.96, 0.95, 0.92) if highlighted else Color(0.82, 0.84, 0.88, 0.85)
		if w.id == "pistol":
			_draw_pistol(icon_center, ink)
		else:
			_draw_smg(icon_center, ink)

		draw_string(font, Vector2(rect.position.x, rect.position.y + 162.0), w.display_name, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 21, ink)
		draw_string(font, Vector2(rect.position.x, rect.position.y + 188.0), "%d / %d" % [w.mag, w.reserve], HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 15, Color(0.98, 0.82, 0.4) if highlighted else Color(0.85, 0.87, 0.9, 0.75))
		if equipped:
			draw_string(font, Vector2(rect.position.x + 14.0, rect.position.y + 24.0), "EQUIPPED", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.55, 0.9, 0.62, 0.95))
		elif w.automatic:
			draw_string(font, Vector2(rect.position.x + 14.0, rect.position.y + 24.0), "AUTO", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.7, 0.8, 0.9, 0.6))

	draw_string(font, Vector2(0.0, c.y + 150.0), "The wheel works in the car too - hold LB while driving", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.86, 0.89, 0.93, 0.55))


func _draw_pistol(center: Vector2, color: Color) -> void:
	draw_rect(Rect2(center + Vector2(-54.0, -22.0), Vector2(92.0, 22.0)), color, true)
	draw_rect(Rect2(center + Vector2(38.0, -18.0), Vector2(18.0, 10.0)), color, true)
	draw_rect(Rect2(center + Vector2(-42.0, 0.0), Vector2(24.0, 44.0)), color, true)
	draw_rect(Rect2(center + Vector2(-14.0, 0.0), Vector2(8.0, 20.0)), Color(color.r, color.g, color.b, 0.75), true)
	draw_rect(Rect2(center + Vector2(-30.0, -34.0), Vector2(12.0, 8.0)), color, true)


func _draw_smg(center: Vector2, color: Color) -> void:
	draw_rect(Rect2(center + Vector2(-72.0, -22.0), Vector2(116.0, 26.0)), color, true)
	draw_rect(Rect2(center + Vector2(44.0, -16.0), Vector2(26.0, 10.0)), color, true)
	draw_rect(Rect2(center + Vector2(-62.0, 4.0), Vector2(24.0, 36.0)), color, true)
	draw_rect(Rect2(center + Vector2(-16.0, 4.0), Vector2(18.0, 44.0)), color, true)
	draw_rect(Rect2(center + Vector2(-60.0, -34.0), Vector2(38.0, 9.0)), color, true)
	draw_rect(Rect2(center + Vector2(4.0, -34.0), Vector2(46.0, 7.0)), color, true)
