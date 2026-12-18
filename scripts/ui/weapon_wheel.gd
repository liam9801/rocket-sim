class_name WeaponWheel
extends Control
## GTA-style radial weapon wheel: 8 fixed slots around a ring, hold the wheel
## button and push the stick toward a slot (or use D-pad left/right / click),
## release to equip. Shows the selected weapon and ammo in the centre and
## Liam's health bar underneath. Includes an UNARMED slot.

const SLOT_COUNT: int = 8
const SEGMENT: float = TAU / 8.0

var player: Player


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(true)


func _process(_delta: float) -> void:
	if player == null:
		return
	var open: bool = player.wheel_open and not player.dying
	if visible != open:
		visible = open
		mouse_filter = Control.MOUSE_FILTER_STOP if open else Control.MOUSE_FILTER_IGNORE
	if open:
		queue_redraw()


func _wheel_metrics() -> Dictionary:
	var c: Vector2 = size * 0.5
	var r_out: float = clampf(minf(size.x, size.y) * 0.29, 165.0, 272.0)
	return {"c": c, "r_out": r_out, "r_in": r_out * 0.55}


func _slot_angle(slot: int) -> float:
	# slot 0 at the top, then clockwise
	return -PI * 0.5 + float(slot) * SEGMENT


func _gui_input(event: InputEvent) -> void:
	if player == null or not player.wheel_open:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb == null or not mb.pressed or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var m: Dictionary = _wheel_metrics()
	var c: Vector2 = m["c"] as Vector2
	var r_out: float = float(m["r_out"])
	var v: Vector2 = mb.position - c
	if v.length() < r_out * 0.42 or v.length() > r_out + 34.0:
		return
	var rx: float = v.x
	var ry: float = v.y
	var angle: float = atan2(rx, -ry)
	if angle < 0.0:
		angle += TAU
	var slot: int = int(round(angle / SEGMENT)) % SLOT_COUNT
	player.wheel_index = slot
	player.close_wheel(true)
	accept_event()


func _sector_points(c: Vector2, inner: float, outer: float, a0: float, a1: float, steps: int = 10) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array()
	for s in range(steps + 1):
		var a: float = lerpf(a0, a1, float(s) / float(steps))
		pts.append(c + Vector2(cos(a), sin(a)) * outer)
	for s in range(steps, -1, -1):
		var a2: float = lerpf(a0, a1, float(s) / float(steps))
		pts.append(c + Vector2(cos(a2), sin(a2)) * inner)
	return pts


func _draw() -> void:
	if player == null:
		return
	var font: Font = ThemeDB.fallback_font
	var m: Dictionary = _wheel_metrics()
	var c: Vector2 = m["c"] as Vector2
	var r_out: float = float(m["r_out"])
	var r_in: float = float(m["r_in"])

	# dark backdrop with a soft vignette
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.008, 0.010, 0.016, 0.62), true)
	draw_circle(c, r_out + 26.0, Color(0.02, 0.024, 0.032, 0.78))
	draw_arc(c, r_out + 26.0, 0.0, TAU, 96, Color(1.0, 1.0, 1.0, 0.12), 2.0, true)

	# slot wedges
	for i in range(SLOT_COUNT):
		var center_ang: float = _slot_angle(i)
		var selected: bool = i == player.wheel_index
		var available: bool = player.slot_available(i)
		var equipped: bool = player.wheel_slot_id(i) == player.equipped_id
		var gap: float = 0.022
		var outer: float = r_out + 14.0 if selected else r_out
		var inner: float = r_in - (8.0 if selected else 0.0)
		var pts: PackedVector2Array = _sector_points(c, inner, outer, center_ang - SEGMENT * 0.5 + gap, center_ang + SEGMENT * 0.5 - gap)
		var fill: Color
		if selected:
			fill = Color(0.96, 0.95, 0.92, 0.97)
		elif available:
			fill = Color(0.10, 0.11, 0.14, 0.92)
		else:
			fill = Color(0.065, 0.07, 0.085, 0.70)
		draw_colored_polygon(pts, fill)
		if selected:
			draw_arc(c, outer + 1.0, center_ang - SEGMENT * 0.5 + gap, center_ang + SEGMENT * 0.5 - gap, 16, Color(1.0, 0.86, 0.52, 0.95), 2.5, true)
		elif available and equipped:
			draw_arc(c, outer - 1.0, center_ang - SEGMENT * 0.5 + gap, center_ang + SEGMENT * 0.5 - gap, 16, Color(0.96, 0.90, 0.74, 0.55), 1.6, true)

		var icon_pos: Vector2 = c + Vector2(cos(center_ang), sin(center_ang)) * ((r_in + outer) * 0.5)
		var ink: Color
		if selected:
			ink = Color(0.07, 0.07, 0.08, 0.97) if available else Color(0.35, 0.36, 0.38, 0.85)
		elif available:
			ink = Color(0.93, 0.94, 0.96, 0.95)
		else:
			ink = Color(0.52, 0.55, 0.60, 0.42)
		_draw_icon(i, icon_pos, ink, 1.05 if selected else 0.86)
		if equipped and not selected:
			draw_circle(icon_pos + Vector2(23.0, -23.0), 4.6, Color(0.96, 0.86, 0.52, 0.95))

	# hub
	draw_circle(c, r_in - 2.0, Color(0.030, 0.034, 0.043, 0.95))
	draw_arc(c, r_in - 2.0, 0.0, TAU, 72, Color(1.0, 1.0, 1.0, 0.16), 1.5, true)
	var sel: int = player.wheel_index
	var avail: bool = player.slot_available(sel)
	var title: String = player.slot_display_name(sel)
	var title_col: Color = Color(0.98, 0.97, 0.93, 0.98) if avail else Color(0.66, 0.68, 0.72, 0.7)
	draw_string(font, Vector2(c.x - 150.0, c.y - 2.0), title, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 30, title_col)
	var sub: String = player.slot_ammo_text(sel) if avail else "EMPTY SLOT"
	var sub_col: Color = Color(0.98, 0.82, 0.44, 0.95) if avail else Color(0.62, 0.64, 0.68, 0.6)
	draw_string(font, Vector2(c.x - 150.0, c.y + 26.0), sub, HORIZONTAL_ALIGNMENT_CENTER, 300.0, 16, sub_col)
	if sel == 0 and avail:
		draw_string(font, Vector2(c.x - 150.0, c.y + 48.0), "No gun equipped", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 12, Color(0.84, 0.88, 0.94, 0.7))
	elif avail and not player.wheel_slot_id(sel) in ["melee", "heavy", "thrown"] and player.wheel_slot_id(sel) != "unarmed":
		draw_string(font, Vector2(c.x - 150.0, c.y + 48.0), "Equipped" if player.equipped_id == player.wheel_slot_id(sel) else "Release to equip", HORIZONTAL_ALIGNMENT_CENTER, 300.0, 12, Color(0.84, 0.88, 0.94, 0.62))

	# health panel under the wheel
	var bar_w: float = 330.0
	var bar_h: float = 14.0
	var bar_x: float = c.x - bar_w * 0.5
	var bar_y: float = minf(size.y - 94.0, c.y + r_out + 54.0)
	var hp: float = clampf(player.health, 0.0, Player.MAX_HEALTH)
	var ratio: float = hp / Player.MAX_HEALTH
	var hp_col: Color = Color(0.34, 0.82, 0.44)
	if ratio < 0.25:
		hp_col = Color(0.94, 0.24, 0.20)
	elif ratio < 0.5:
		hp_col = Color(0.96, 0.68, 0.22)
	draw_string(font, Vector2(bar_x, bar_y - 9.0), "LIAM'S HEALTH", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, Color(0.92, 0.94, 0.97, 0.92))
	var hp_text: String = "%d / %d" % [int(round(hp)), int(Player.MAX_HEALTH)]
	draw_string(font, Vector2(bar_x + bar_w - 90.0, bar_y - 9.0), hp_text, HORIZONTAL_ALIGNMENT_RIGHT, 90.0, 13, Color(0.96, 0.97, 0.99, 0.95))
	draw_style_box(_bar_style(Color(0.02, 0.025, 0.03, 0.88), Color(1.0, 1.0, 1.0, 0.28)), Rect2(bar_x - 2.0, bar_y - 2.0, bar_w + 4.0, bar_h + 4.0))
	if ratio > 0.002:
		draw_rect(Rect2(bar_x, bar_y, bar_w * ratio, bar_h), hp_col, true)
		draw_rect(Rect2(bar_x, bar_y, bar_w * ratio, bar_h * 0.36), Color(1.0, 1.0, 1.0, 0.18), true)
	var info: String = "CASH $%d   ·   ZOMBIK ×%d" % [player.cash, player.zombiks]
	if player.energy_boost > 0.0:
		info += "   ·   ENERGY %ds" % int(ceilf(player.energy_boost))
	draw_string(font, Vector2(bar_x, bar_y + 32.0), info, HORIZONTAL_ALIGNMENT_CENTER, bar_w, 13, Color(0.92, 0.88, 0.74, 0.88))
	# controls hint
	var hint_y: float = minf(size.y - 14.0, bar_y + 58.0)
	draw_string(font, Vector2(0.0, hint_y), "Right stick / D-pad choose   ·   release to equip   ·   click a slot to pick", HORIZONTAL_ALIGNMENT_CENTER, size.x, 12, Color(0.86, 0.89, 0.93, 0.58))


func _bar_style(bg: Color, border: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	return style


func _draw_icon(slot: int, p: Vector2, ink: Color, s: float) -> void:
	match slot:
		0:
			_draw_fist(p, ink, s)
		1:
			_draw_bat(p, ink, s)
		2:
			_draw_pistol(p, ink, s)
		3:
			_draw_smg(p, ink, s)
		4:
			_draw_shotgun(p, ink, s)
		5:
			_draw_rifle(p, ink, s)
		6:
			_draw_rpg(p, ink, s)
		7:
			_draw_grenade(p, ink, s)


func _draw_fist(p: Vector2, col: Color, s: float) -> void:
	# knuckles and folded fingers
	for i in range(4):
		draw_rect(Rect2(p + Vector2((-21.0 + float(i) * 10.5) * s, -18.0 * s), Vector2(10.0 * s, 13.0 * s)), col, true)
	draw_rect(Rect2(p + Vector2(-23.0 * s, -7.0 * s), Vector2(43.0 * s, 20.0 * s)), col, true)
	draw_rect(Rect2(p + Vector2(-26.0 * s, 4.0 * s), Vector2(13.0 * s, 15.0 * s)), col, true)  # thumb
	draw_rect(Rect2(p + Vector2(-13.0 * s, 12.0 * s), Vector2(28.0 * s, 8.0 * s)), col, true)  # wrist


func _draw_bat(p: Vector2, col: Color, s: float) -> void:
	draw_line(p + Vector2(-21.0 * s, 21.0 * s), p + Vector2(10.0 * s, -8.0 * s), col, 6.5 * s, true)
	draw_line(p + Vector2(8.0 * s, -6.0 * s), p + Vector2(24.0 * s, -22.0 * s), col, 12.5 * s, true)
	draw_circle(p + Vector2(24.0 * s, -22.0 * s), 6.0 * s, col)
	draw_line(p + Vector2(-25.0 * s, 25.0 * s), p + Vector2(-17.0 * s, 17.0 * s), col, 9.0 * s, true)


func _draw_pistol(center: Vector2, color: Color, s: float) -> void:
	draw_rect(Rect2(center + Vector2(-27.0, -11.0) * s, Vector2(46.0, 11.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(19.0, -9.0) * s, Vector2(9.0, 5.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-21.0, 0.0) * s, Vector2(12.0, 22.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-7.0, 0.0) * s, Vector2(4.0, 10.0) * s), Color(color.r, color.g, color.b, color.a * 0.7), true)
	draw_rect(Rect2(center + Vector2(-15.0, -17.0) * s, Vector2(6.0, 4.0) * s), color, true)


func _draw_smg(center: Vector2, color: Color, s: float) -> void:
	draw_rect(Rect2(center + Vector2(-36.0, -11.0) * s, Vector2(58.0, 13.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(22.0, -8.0) * s, Vector2(13.0, 5.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-31.0, 2.0) * s, Vector2(12.0, 18.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-8.0, 2.0) * s, Vector2(9.0, 22.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-30.0, -17.0) * s, Vector2(19.0, 4.5) * s), color, true)
	draw_rect(Rect2(center + Vector2(2.0, -17.0) * s, Vector2(23.0, 3.5) * s), color, true)


func _draw_shotgun(center: Vector2, color: Color, s: float) -> void:
	draw_line(center + Vector2(-8.0, -2.0) * s, center + Vector2(36.0, -2.0) * s, color, 5.0 * s, true)
	draw_line(center + Vector2(-8.0, -8.0) * s, center + Vector2(36.0, -8.0) * s, color, 5.0 * s, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-14.0, -5.0) * s, center + Vector2(-38.0, 10.0) * s,
		center + Vector2(-38.0, 20.0) * s, center + Vector2(-12.0, 6.0) * s,
	]), color)
	draw_rect(Rect2(center + Vector2(-2.0, -2.0) * s, Vector2(18.0, 11.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(-20.0, 6.0) * s, Vector2(6.0, 9.0) * s), color, true)


func _draw_rifle(center: Vector2, color: Color, s: float) -> void:
	draw_rect(Rect2(center + Vector2(-34.0, -7.0) * s, Vector2(60.0, 8.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(26.0, -5.0) * s, Vector2(14.0, 4.0) * s), color, true)
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(-30.0, -7.0) * s, center + Vector2(-42.0, 6.0) * s,
		center + Vector2(-40.0, 16.0) * s, center + Vector2(-24.0, 2.0) * s,
	]), color)
	draw_rect(Rect2(center + Vector2(-8.0, 1.0) * s, Vector2(8.0, 16.0) * s), color, true)   # magazine
	draw_rect(Rect2(center + Vector2(-16.0, 1.0) * s, Vector2(7.0, 10.0) * s), color, true)  # grip
	draw_rect(Rect2(center + Vector2(-6.0, -16.0) * s, Vector2(24.0, 6.0) * s), color, true)  # scope
	draw_rect(Rect2(center + Vector2(2.0, -11.0) * s, Vector2(4.0, 5.0) * s), color, true)
	draw_rect(Rect2(center + Vector2(14.0, -11.0) * s, Vector2(4.0, 5.0) * s), color, true)


func _draw_rpg(p: Vector2, col: Color, s: float) -> void:
	draw_line(p + Vector2(-34.0, 12.0) * s, p + Vector2(30.0, -10.0) * s, col, 8.0 * s, true)
	draw_colored_polygon(PackedVector2Array([
		p + Vector2(28.0, -6.0) * s, p + Vector2(42.0, -10.0) * s, p + Vector2(46.0, 0.0) * s,
		p + Vector2(40.0, 8.0) * s, p + Vector2(28.0, 1.0) * s,
	]), col)
	draw_rect(Rect2(p + Vector2(-10.0, 0.0) * s, Vector2(7.0, 16.0) * s), col, true)
	draw_rect(Rect2(p + Vector2(4.0, -1.0) * s, Vector2(6.0, 13.0) * s), col, true)
	draw_rect(Rect2(p + Vector2(-8.0, -22.0) * s, Vector2(14.0, 6.0) * s), col, true)


func _draw_grenade(p: Vector2, col: Color, s: float) -> void:
	draw_circle(p + Vector2(0.0, 8.0) * s, 17.0 * s, col)
	draw_rect(Rect2(p + Vector2(-6.0, -17.0) * s, Vector2(12.0, 10.0) * s), col, true)
	draw_rect(Rect2(p + Vector2(4.0, -15.0) * s, Vector2(14.0, 4.0) * s), col, true)
	draw_arc(p + Vector2(-14.0, -10.0) * s, 8.0 * s, PI * 0.2, PI * 1.35, 10, col, 2.6 * s, true)
