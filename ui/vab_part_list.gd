class_name VABPartList
extends Control
## Scrollable, grouped part picker for the VAB.
##
## The control clips its own drawing (`clip_contents`), so rows that scroll
## past the panel edge never bleed outside it. Input is forwarded by the VAB
## HUD, which owns multi-touch routing, via `handle_touch` / `handle_drag`.

signal part_selected(entry: VABCatalogEntry)

const ROW_HEIGHT := 58.0
const HEADER_HEIGHT := 28.0
const ROW_GAP := 5.0
const GROUP_GAP := 8.0

const TEXT_MAIN := Color(0.94, 0.97, 1.0, 1.0)
const TEXT_DIM := Color(0.60, 0.71, 0.82, 1.0)
const ACCENT := Color(0.38, 0.83, 1.0, 1.0)

var ui_scale: float = 1.0

var _entries: Array[VABCatalogEntry] = []
var _rows: Array[Dictionary] = []
var _content_height: float = 0.0
var _font: Font
var _row_style: StyleBoxFlat
var _active_style: StyleBoxFlat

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


func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.6, 2.0)
	_build_styles()
	_build_rows()
	queue_redraw()


func setup(entries: Array[VABCatalogEntry]) -> void:
	_entries = entries
	_build_rows()
	queue_redraw()


# --- Layout -----------------------------------------------------------------

func _build_rows() -> void:
	_rows.clear()
	var y: float = 0.0
	for group in PartCatalog.groups():
		var group_entries: Array[VABCatalogEntry] = []
		for entry in _entries:
			if entry.group == group:
				group_entries.append(entry)
		if group_entries.is_empty():
			continue
		_rows.append({"kind": "group", "text": group, "y": y, "h": HEADER_HEIGHT * ui_scale})
		y += HEADER_HEIGHT * ui_scale
		for entry in group_entries:
			_rows.append({"kind": "part", "entry": entry, "y": y, "h": ROW_HEIGHT * ui_scale})
			y += (ROW_HEIGHT + ROW_GAP) * ui_scale
		y += GROUP_GAP * ui_scale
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
	if _moved < 14.0 and _pressed_entry != null:
		part_selected.emit(_pressed_entry)
	_pressed_row = -1
	_pressed_entry = null
	queue_redraw()


func handle_drag(index: int, position: Vector2) -> void:
	if index != _touch:
		return
	_moved = maxf(_moved, position.distance_to(_press_pos))
	_target_scroll = _press_scroll - (position.y - _press_pos.y)


func _row_at(position: Vector2) -> int:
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
	if String(_rows[index]["kind"]) != "part":
		return null
	return _rows[index]["entry"] as VABCatalogEntry


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if _font == null:
		_font = ThemeDB.fallback_font
	for i in _rows.size():
		var row: Dictionary = _rows[i]
		var top: float = float(row["y"]) - scroll
		var height: float = float(row["h"])
		if top + height < -2.0 or top > size.y + 2.0:
			continue
		if String(row["kind"]) == "group":
			_text(Vector2(4.0 * ui_scale, top + 18.0 * ui_scale), String(row["text"]), int(round(12.0 * ui_scale)), ACCENT)
			var line_y: float = top + 24.0 * ui_scale
			draw_line(
				Vector2(4.0 * ui_scale, line_y),
				Vector2(size.x - 6.0 * ui_scale, line_y),
				Color(0.42, 0.76, 1.0, 0.22),
				1.0
			)
			continue

		var entry: VABCatalogEntry = row["entry"]
		var rect := Rect2(
			Vector2(0.0, top),
			Vector2(size.x - 10.0 * ui_scale, height - ROW_GAP * ui_scale * 0.5)
		)
		var active: bool = i == _pressed_row and _pressed_entry != null
		draw_style_box(_active_style if active else _row_style, rect)
		_text(
			Vector2(rect.position.x + 12.0 * ui_scale, rect.position.y + 22.0 * ui_scale),
			entry.display_name(),
			int(round(15.0 * ui_scale)),
			TEXT_MAIN
		)
		_text(
			Vector2(rect.position.x + 12.0 * ui_scale, rect.position.y + 42.0 * ui_scale),
			entry.summary(),
			int(round(11.0 * ui_scale)),
			TEXT_DIM
		)
		# Add affordance.
		var pill_center := Vector2(rect.end.x - 26.0 * ui_scale, rect.position.y + rect.size.y * 0.5)
		draw_circle(pill_center, 13.0 * ui_scale, Color(0.38, 0.83, 1.0, 0.16))
		_text(
			Vector2(pill_center.x - 5.0 * ui_scale, pill_center.y + 6.0 * ui_scale),
			"+",
			int(round(17.0 * ui_scale)),
			ACCENT
		)

	_draw_scrollbar()


func _draw_scrollbar() -> void:
	var limit: float = maxf(_content_height - size.y, 0.0)
	if limit <= 1.0:
		return
	var bar_width: float = 3.0 * ui_scale
	var track := Rect2(Vector2(size.x - bar_width - 1.0 * ui_scale, 0.0), Vector2(bar_width, size.y))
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
