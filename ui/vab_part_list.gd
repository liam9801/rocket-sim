class_name VABPartList
extends Control
## Category-tabbed part picker for the VAB.
##
## Parts are grouped into tabs across the top (pods, tanks, engines, ...), and
## every row carries a small drawn silhouette of the part built from its
## `PartData` colours and shape, so it is obvious what each piece is before it is
## added. The control clips its own drawing (`clip_contents`), so rows that
## scroll past the panel edge never bleed outside it. Input is forwarded by the
## VAB HUD, which owns multi-touch routing, via `handle_touch` / `handle_drag`.

signal part_selected(entry: VABCatalogEntry)

const ROW_HEIGHT := 64.0
const ROW_GAP := 5.0
const TAB_HEIGHT := 30.0
const TAB_GAP := 4.0
const TAB_COLUMNS := 3
const TAB_ROWS := 2
const THUMB_SIZE := 46.0

const TEXT_MAIN := Color(0.94, 0.97, 1.0, 1.0)
const TEXT_DIM := Color(0.60, 0.71, 0.82, 1.0)
const ACCENT := Color(0.38, 0.83, 1.0, 1.0)

var ui_scale: float = 1.0
## Category currently shown. Starts on fuel tanks, the first piece of a build.
var category: String = PartCatalog.TANKS

var _entries: Array[VABCatalogEntry] = []
var _rows: Array[Dictionary] = []
var _tabs: Array[Dictionary] = []
var _content_height: float = 0.0
var _font: Font
var _row_style: StyleBoxFlat
var _active_style: StyleBoxFlat
var _tab_style: StyleBoxFlat
var _tab_active_style: StyleBoxFlat

var scroll: float = 0.0
var _target_scroll: float = 0.0

var _touch: int = -99
var _press_pos: Vector2 = Vector2.ZERO
var _press_scroll: float = 0.0
var _moved: float = 0.0
var _pressed_row: int = -1
var _pressed_entry: VABCatalogEntry = null


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_process(true)
	_build_styles()


func _notification(what: int) -> void:
	# Tabs are laid out from this control's width, so a resize must rebuild them.
	if what == NOTIFICATION_RESIZED:
		_build_tabs()
		_build_rows()
		queue_redraw()


func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.6, 2.0)
	_build_styles()
	_build_tabs()
	_build_rows()
	queue_redraw()


func setup(entries: Array[VABCatalogEntry]) -> void:
	_entries = entries
	_build_tabs()
	if not _has_parts(category):
		for group in PartCatalog.groups():
			if _has_parts(group):
				category = group
				break
	_build_rows()
	queue_redraw()


func _has_parts(group: String) -> bool:
	for entry in _entries:
		if entry.group == group:
			return true
	return false


# --- Layout -----------------------------------------------------------------

## Height of the fixed tab strip, in control units.
func tab_strip_height() -> float:
	return (TAB_HEIGHT * float(TAB_ROWS) + TAB_GAP * float(TAB_ROWS - 1)) * ui_scale


func _build_tabs() -> void:
	_tabs.clear()
	var groups: Array[String] = PartCatalog.groups()
	var pad: float = 3.0 * ui_scale
	var gap: float = TAB_GAP * ui_scale
	var tab_width: float = (size.x - pad * 2.0 - gap * float(TAB_COLUMNS - 1)) / float(TAB_COLUMNS)
	if tab_width <= 1.0:
		tab_width = 80.0 * ui_scale
	for i in groups.size():
		var column: int = i % TAB_COLUMNS
		var row: int = i / TAB_COLUMNS
		_tabs.append({
			"group": groups[i],
			"rect": Rect2(
				Vector2(pad + float(column) * (tab_width + gap), float(row) * (TAB_HEIGHT * ui_scale + gap)),
				Vector2(tab_width, TAB_HEIGHT * ui_scale)
			),
		})


func _build_rows() -> void:
	_rows.clear()
	var y: float = tab_strip_height() + 6.0 * ui_scale
	for entry in _entries:
		if entry.group != category:
			continue
		_rows.append({"entry": entry, "y": y, "h": ROW_HEIGHT * ui_scale})
		y += (ROW_HEIGHT + ROW_GAP) * ui_scale
	_content_height = y
	_clamp_scroll()


func _build_styles() -> void:
	var radius: int = int(round(10.0 * ui_scale))
	_row_style = StyleBoxFlat.new()
	_row_style.bg_color = Color(0.05, 0.075, 0.11, 0.92)
	_row_style.border_color = Color(0.42, 0.76, 1.0, 0.14)
	_row_style.set_border_width_all(1)
	_row_style.set_corner_radius_all(radius)

	_active_style = StyleBoxFlat.new()
	_active_style.bg_color = Color(0.10, 0.26, 0.38, 0.98)
	_active_style.border_color = ACCENT
	_active_style.set_border_width_all(int(maxf(1.0, 2.0 * ui_scale)))
	_active_style.set_corner_radius_all(radius)

	_tab_style = StyleBoxFlat.new()
	_tab_style.bg_color = Color(0.06, 0.09, 0.13, 0.95)
	_tab_style.border_color = Color(0.42, 0.76, 1.0, 0.20)
	_tab_style.set_border_width_all(1)
	_tab_style.set_corner_radius_all(int(round(8.0 * ui_scale)))

	_tab_active_style = StyleBoxFlat.new()
	_tab_active_style.bg_color = Color(0.12, 0.34, 0.48, 0.98)
	_tab_active_style.border_color = ACCENT
	_tab_active_style.set_border_width_all(int(maxf(1.0, 2.0 * ui_scale)))
	_tab_active_style.set_corner_radius_all(int(round(8.0 * ui_scale)))


func _clamp_scroll() -> void:
	var limit: float = maxf(_content_height - size.y, 0.0)
	_target_scroll = clampf(_target_scroll, 0.0, limit)
	scroll = clampf(scroll, 0.0, limit)


func _process(delta: float) -> void:
	_clamp_scroll()
	if absf(scroll - _target_scroll) > 0.25:
		scroll = lerpf(scroll, _target_scroll, clampf(delta * 16.0, 0.0, 1.0))
		queue_redraw()
	elif not is_equal_approx(scroll, _target_scroll):
		scroll = _target_scroll
		queue_redraw()


# --- Input (forwarded by the HUD) ------------------------------------------

func handle_touch(index: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		if _touch != -99:
			return
		var tab: int = _tab_at(position)
		if tab >= 0:
			category = String(_tabs[tab]["group"])
			_target_scroll = 0.0
			scroll = 0.0
			_build_rows()
			queue_redraw()
			return
		_touch = index
		_press_pos = position
		_press_scroll = _target_scroll
		_moved = 0.0
		_pressed_row = _row_at(position)
		_pressed_entry = _entry_of_row(_pressed_row)
		queue_redraw()
		return
	if index != _touch:
		return
	_touch = -99
	if _moved < 16.0 and _pressed_entry != null:
		part_selected.emit(_pressed_entry)
	_pressed_row = -1
	_pressed_entry = null
	queue_redraw()


func handle_drag(index: int, position: Vector2) -> void:
	if index != _touch:
		return
	_moved = maxf(_moved, position.distance_to(_press_pos))
	_target_scroll = _press_scroll - (position.y - _press_pos.y)


func _tab_at(position: Vector2) -> int:
	for i in _tabs.size():
		if (_tabs[i]["rect"] as Rect2).has_point(position):
			return i
	return -1


func _row_at(position: Vector2) -> int:
	if position.y < tab_strip_height():
		return -1
	var content_y: float = position.y + scroll
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var top: float = float(row["y"])
		if content_y >= top and content_y < top + float(row["h"]):
			return i
	return -1


func _entry_of_row(index: int) -> VABCatalogEntry:
	if index < 0 or index >= _rows.size():
		return null
	return _rows[index]["entry"] as VABCatalogEntry


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if _font == null:
		_font = ThemeDB.fallback_font
	if _tabs.is_empty():
		_build_tabs()
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var top: float = float(row["y"]) - scroll
		var height: float = float(row["h"])
		if top + height < tab_strip_height() - 2.0 or top > size.y + 2.0:
			continue
		var rect := Rect2(Vector2(0.0, top), Vector2(size.x - 8.0 * ui_scale, height))
		var active: bool = i == _pressed_row and _pressed_entry != null
		draw_style_box(_active_style if active else _row_style, rect)

		var entry: VABCatalogEntry = row["entry"]
		var thumb := Rect2(
			rect.position + Vector2(8.0, 8.0) * ui_scale,
			Vector2(THUMB_SIZE, THUMB_SIZE - 16.0) * ui_scale
		)
		_draw_thumb(thumb, entry.get_data())
		var text_x: float = thumb.end.x + 10.0 * ui_scale
		_text(
			Vector2(text_x, rect.position.y + 26.0 * ui_scale),
			entry.display_name(),
			int(round(14.0 * ui_scale)),
			TEXT_MAIN
		)
		_text(
			Vector2(text_x, rect.position.y + 46.0 * ui_scale),
			entry.summary(),
			int(round(10.0 * ui_scale)),
			TEXT_DIM
		)
		var pill_center := Vector2(rect.end.x - 18.0 * ui_scale, rect.get_center().y)
		draw_circle(pill_center, 12.0 * ui_scale, Color(0.38, 0.83, 1.0, 0.18))
		_text(
			Vector2(pill_center.x - 4.5 * ui_scale, pill_center.y + 6.0 * ui_scale),
			"+",
			int(round(16.0 * ui_scale)),
			ACCENT
		)

	if _rows.is_empty():
		var empty := "PICK A CATEGORY ABOVE"
		_text(
			Vector2(6.0 * ui_scale, tab_strip_height() + 28.0 * ui_scale),
			empty,
			int(round(11.0 * ui_scale)),
			TEXT_DIM
		)

	_draw_tabs()
	_draw_scrollbar()


## Opaque strip on top of the rows so scrolled content never shows through.
func _draw_tabs() -> void:
	var strip := Rect2(Vector2.ZERO, Vector2(size.x, tab_strip_height()))
	draw_rect(strip, Color(0.035, 0.055, 0.085, 1.0))
	for tab in _tabs:
		var rect: Rect2 = tab["rect"]
		var group: String = String(tab["group"])
		var is_active: bool = group == category
		draw_style_box(_tab_active_style if is_active else _tab_style, rect)
		var label: String = _tab_label(group)
		var font_size: int = int(round(10.0 * ui_scale))
		var width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_text(
			Vector2(rect.position.x + rect.size.x * 0.5 - width * 0.5, rect.get_center().y + 3.5 * ui_scale),
			label,
			font_size,
			TEXT_MAIN if is_active else TEXT_DIM
		)


func _tab_label(group: String) -> String:
	match group:
		PartCatalog.PODS:
			return "PODS"
		PartCatalog.TANKS:
			return "TANKS"
		PartCatalog.ENGINES:
			return "ENGINES"
		PartCatalog.DECOUPLERS:
			return "COUPLERS"
		PartCatalog.AERODYNAMICS:
			return "AERO"
		PartCatalog.LANDING:
			return "LEGS"
	return group


## Small drawn silhouette of the part, so its role and livery read at a glance.
func _draw_thumb(rect: Rect2, data: PartData) -> void:
	if data == null:
		return
	draw_rect(rect, Color(0.02, 0.03, 0.05, 0.85))
	var body: Color = data.body_color
	var accent: Color = data.accent_color
	var centre_x: float = rect.get_center().x
	var top: float = rect.position.y + 4.0 * ui_scale
	var bottom: float = rect.end.y - 4.0 * ui_scale
	var half: float = rect.size.x * 0.26
	var mid: float = (top + bottom) * 0.5

	match data.part_type:
		PartData.PartType.ENGINE:
			var throat: float = top + (bottom - top) * 0.30
			draw_rect(Rect2(Vector2(centre_x - half * 0.6, top), Vector2(half * 1.2, throat - top)), body)
			draw_colored_polygon(
				PackedVector2Array([
					Vector2(centre_x - half * 0.6, throat),
					Vector2(centre_x + half * 0.6, throat),
					Vector2(centre_x + half, bottom),
					Vector2(centre_x - half, bottom),
				]),
				accent
			)
			if data.engine_count > 1:
				draw_line(Vector2(centre_x, throat), Vector2(centre_x, bottom), Color(0, 0, 0, 0.5), 1.0 * ui_scale)
		PartData.PartType.COMMAND_POD:
			var shoulder: float = top + (bottom - top) * 0.42
			draw_colored_polygon(
				PackedVector2Array([
					Vector2(centre_x - half * 0.35, top),
					Vector2(centre_x + half * 0.35, top),
					Vector2(centre_x + half, bottom),
					Vector2(centre_x - half, bottom),
				]),
				body
			)
			draw_rect(Rect2(Vector2(centre_x - half * 0.35, shoulder - 2.0 * ui_scale), Vector2(half * 0.7, 3.0 * ui_scale)), accent)
		PartData.PartType.DECOUPLER:
			draw_rect(Rect2(Vector2(centre_x - half, top), Vector2(half * 2.0, bottom - top)), body)
			draw_rect(Rect2(Vector2(centre_x - half, mid - 4.0 * ui_scale), Vector2(half * 2.0, 8.0 * ui_scale)), accent)
		PartData.PartType.AERODYNAMIC:
			if data.radial:
				draw_colored_polygon(
					PackedVector2Array([
						Vector2(centre_x - half, top),
						Vector2(centre_x - half, bottom),
						Vector2(centre_x + half * 1.1, bottom),
					]),
					body
				)
			else:
				draw_colored_polygon(
					PackedVector2Array([
						Vector2(centre_x, top),
						Vector2(centre_x + half, bottom),
						Vector2(centre_x - half, bottom),
					]),
					body
				)
		PartData.PartType.LANDING_LEG:
			draw_line(Vector2(centre_x - half * 0.6, top), Vector2(centre_x + half * 0.4, bottom), accent, 3.0 * ui_scale)
			draw_line(
				Vector2(centre_x + half * 0.4, bottom),
				Vector2(centre_x + half, bottom),
				accent,
				3.0 * ui_scale
			)
		_:
			var inset: float = half * 0.15
			draw_rect(Rect2(Vector2(centre_x - half, top), Vector2(half * 2.0, bottom - top)), body)
			draw_rect(Rect2(Vector2(centre_x - half, top), Vector2(half * 2.0, 3.0 * ui_scale + inset)), accent)
			draw_rect(
				Rect2(Vector2(centre_x - half, bottom - 3.0 * ui_scale - inset), Vector2(half * 2.0, 3.0 * ui_scale + inset)),
				accent
			)


func _draw_scrollbar() -> void:
	var limit: float = maxf(_content_height - size.y, 0.0)
	if limit <= 1.0:
		return
	var bar_width: float = 3.0 * ui_scale
	var track := Rect2(Vector2(size.x - bar_width - 1.0 * ui_scale, tab_strip_height()), Vector2(bar_width, size.y - tab_strip_height()))
	draw_rect(track, Color(1.0, 1.0, 1.0, 0.08))
	var ratio: float = clampf(size.y / maxf(_content_height, 1.0), 0.05, 1.0)
	var thumb_height: float = size.y * ratio
	var thumb_y: float = (scroll / limit) * (size.y - thumb_height)
	draw_rect(
		Rect2(Vector2(track.position.x, thumb_y), Vector2(bar_width, thumb_height)),
		Color(0.42, 0.76, 1.0, 0.45)
	)


func _text(position: Vector2, message: String, font_size: int, color: Color) -> void:
	draw_string(_font, position, message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
