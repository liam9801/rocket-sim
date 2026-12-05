class_name VABStageList
extends Control
## Right-hand staging editor.
##
## Each card is one stage in firing order (stage 1 at the top). The arrows swap
## a stage with its neighbour, and part chips can be dragged onto another card
## to move an engine, decoupler or tank between stages.

signal part_moved(entry: VABPartEntry, stage_index: int)
signal stage_swapped(stage_index: int, direction: int)
## The × on a chip removes that part from the vehicle.
signal part_removed(entry: VABPartEntry)

const CARD_HEADER := 48.0
const CHIP_HEIGHT := 38.0
const CARD_PAD := 10.0
const CARD_GAP := 12.0

const TEXT_MAIN := Color(0.94, 0.97, 1.0, 1.0)
const TEXT_DIM := Color(0.60, 0.71, 0.82, 1.0)
const ACCENT := Color(0.38, 0.83, 1.0, 1.0)
const AMBER := Color(1.0, 0.72, 0.30, 1.0)
const DANGER := Color(1.0, 0.38, 0.36, 1.0)

var builder: VABRocketBuilder = null
var ui_scale: float = 1.0

var _cards: Array[Dictionary] = []
var _content_height: float = 0.0
var _font: Font
var _card_style: StyleBoxFlat
var _chip_style: StyleBoxFlat
var _drop_style: StyleBoxFlat

var scroll: float = 0.0
var _target_scroll: float = 0.0
var _last_drag: Vector2 = Vector2.ZERO

var _touch: int = -99
var _press_pos: Vector2 = Vector2.ZERO
var _moved: float = 0.0
var _press_stage: int = -1
var _press_direction: int = 0
var _drag_entry: VABPartEntry = null
var _delete_entry: VABPartEntry = null
var _drag_position: Vector2 = Vector2.ZERO


func _ready() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	set_process(true)
	_build_styles()


func _notification(what: int) -> void:
	# Cards are laid out from this control's width, so a resize must rebuild them.
	if what == NOTIFICATION_RESIZED:
		_relayout()
		queue_redraw()


func set_ui_scale(value: float) -> void:
	ui_scale = clampf(value, 0.6, 2.0)
	_build_styles()
	_relayout()
	queue_redraw()


func _build_styles() -> void:
	var radius: int = int(round(12.0 * ui_scale))
	_card_style = StyleBoxFlat.new()
	_card_style.bg_color = Color(0.045, 0.07, 0.10, 0.94)
	_card_style.border_color = Color(0.42, 0.76, 1.0, 0.18)
	_card_style.set_border_width_all(1)
	_card_style.set_corner_radius_all(radius)

	_chip_style = StyleBoxFlat.new()
	_chip_style.bg_color = Color(0.10, 0.16, 0.22, 0.95)
	_chip_style.border_color = Color(0.42, 0.76, 1.0, 0.16)
	_chip_style.set_border_width_all(1)
	_chip_style.set_corner_radius_all(int(round(8.0 * ui_scale)))

	_drop_style = StyleBoxFlat.new()
	_drop_style.bg_color = Color(0.10, 0.32, 0.44, 0.55)
	_drop_style.border_color = ACCENT
	_drop_style.set_border_width_all(int(maxf(1.0, 2.0 * ui_scale)))
	_drop_style.set_corner_radius_all(int(round(8.0 * ui_scale)))


# --- Layout -----------------------------------------------------------------

func _relayout() -> void:
	_cards.clear()
	if builder == null:
		_content_height = 0.0
		return
	var y: float = 0.0
	for stage in builder.stage_count():
		var entries: Array[VABPartEntry] = builder.entries_in_stage(stage)
		var height: float = (CARD_HEADER + CARD_PAD * 2.0 + float(entries.size()) * (CHIP_HEIGHT + 4.0)) * ui_scale
		var card := {
			"stage": stage,
			"rect": Rect2(Vector2(0.0, y), Vector2(size.x, height)),
			"chips": [],
			"up": Rect2(),
			"down": Rect2(),
			"warning": builder.stage_warning(stage),
		}
		var chip_y: float = y + (CARD_HEADER + CARD_PAD) * ui_scale
		var chips: Array[Dictionary] = []
		for entry in entries:
			chips.append({
				"entry": entry,
				"rect": Rect2(
					Vector2(8.0 * ui_scale, chip_y),
					Vector2(size.x - 16.0 * ui_scale, CHIP_HEIGHT * ui_scale)
				),
				"remove": Rect2(
					Vector2(size.x - 44.0 * ui_scale, chip_y + 5.0 * ui_scale),
					Vector2(28.0 * ui_scale, CHIP_HEIGHT * ui_scale - 10.0 * ui_scale)
				),
			})
			chip_y += (CHIP_HEIGHT + 4.0) * ui_scale
		card["chips"] = chips
		var arrow_size: float = 26.0 * ui_scale
		card["up"] = Rect2(
			Vector2(size.x - arrow_size * 2.0 - 12.0 * ui_scale, y + 10.0 * ui_scale),
			Vector2(arrow_size, arrow_size)
		)
		card["down"] = Rect2(
			Vector2(size.x - arrow_size - 8.0 * ui_scale, y + 10.0 * ui_scale),
			Vector2(arrow_size, arrow_size)
		)
		_cards.append(card)
		y += height + CARD_GAP * ui_scale
	_content_height = y
	_clamp_scroll()


## Rebuilds the cards after the assembly or the staging changed.
func rebuild() -> void:
	_relayout()
	queue_redraw()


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
	_relayout()
	if pressed:
		if _touch != -99:
			return
		_touch = index
		_press_pos = position
		_last_drag = position
		_moved = 0.0
		_press_stage = -1
		_press_direction = 0
		_drag_entry = null
		_delete_entry = null
		var content: Vector2 = position + Vector2(0.0, scroll)
		for card in _cards:
			if (card["up"] as Rect2).has_point(content):
				_press_stage = int(card["stage"])
				_press_direction = -1
				return
			if (card["down"] as Rect2).has_point(content):
				_press_stage = int(card["stage"])
				_press_direction = 1
				return
		for card in _cards:
			for chip in card["chips"]:
				if (chip["remove"] as Rect2).has_point(content):
					_delete_entry = chip["entry"] as VABPartEntry
					queue_redraw()
					return
		for card in _cards:
			for chip in card["chips"]:
				if (chip["rect"] as Rect2).has_point(content):
					_drag_entry = chip["entry"] as VABPartEntry
					_drag_position = position
					queue_redraw()
					return
		return

	if index != _touch:
		return
	_touch = -99
	if _delete_entry != null:
		if _moved < 16.0:
			part_removed.emit(_delete_entry)
		_delete_entry = null
	elif _press_stage >= 0 and _moved < 16.0:
		stage_swapped.emit(_press_stage, _press_direction)
	elif _drag_entry != null:
		var target: int = _stage_at(position)
		if target >= 0 and target != _drag_entry.stage:
			part_moved.emit(_drag_entry, target)
		_drag_entry = null
	_press_stage = -1
	_press_direction = 0
	queue_redraw()


func handle_drag(index: int, position: Vector2) -> void:
	if index != _touch:
		return
	_moved = maxf(_moved, position.distance_to(_press_pos))
	if _drag_entry != null:
		_drag_position = position
		queue_redraw()
		return
	_target_scroll -= position.y - _last_drag.y
	_last_drag = position


func _stage_at(position: Vector2) -> int:
	var content: Vector2 = position + Vector2(0.0, scroll)
	for card in _cards:
		if (card["rect"] as Rect2).has_point(content):
			return int(card["stage"])
	return -1


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if _font == null:
		_font = ThemeDB.fallback_font
	if builder == null:
		return
	if _cards.is_empty():
		_relayout()
	for card in _cards:
		var rect: Rect2 = card["rect"]
		var top: float = rect.position.y - scroll
		if top + rect.size.y < -4.0 or top > size.y + 4.0:
			continue
		var card_rect := Rect2(Vector2(0.0, top), rect.size)
		draw_style_box(_card_style, card_rect)

		var stage: int = int(card["stage"])
		# While dragging a decoupler, outline the cards that would refuse it.
		if _drag_entry != null and not builder.staging_move_error(_drag_entry, stage).is_empty():
			draw_rect(card_rect.grow(-1.0), DANGER, false, maxf(1.0, 2.0 * ui_scale))
		var label: String = "STAGE %d" % (stage + 1)
		var label_color: Color = ACCENT if stage == 0 else TEXT_MAIN
		_text(
			Vector2(12.0 * ui_scale, top + 26.0 * ui_scale),
			label,
			int(round(15.0 * ui_scale)),
			label_color
		)
		var delta_v: float = builder.stage_delta_v(stage)
		var fuel: float = builder.stage_fuel_kg(stage)
		var detail: String = "%s m/s" % _fmt_int(delta_v)
		var detail_color: Color = TEXT_DIM
		if fuel <= 0.0:
			detail = "no propellant"
			detail_color = DANGER
		# A staging problem matters more than the delta-v figure.
		var warning: String = str(card.get("warning", ""))
		if not warning.is_empty():
			detail = warning
			detail_color = AMBER if warning.begins_with("DECOUPLER") else DANGER
		_text(
			Vector2(12.0 * ui_scale, top + 42.0 * ui_scale),
			detail,
			int(round(11.0 * ui_scale)),
			detail_color
		)

		_draw_arrow(card["up"] as Rect2, -1, top)
		_draw_arrow(card["down"] as Rect2, 1, top)

		for chip in card["chips"]:
			var chip_rect: Rect2 = chip["rect"]
			var chip_top: float = chip_rect.position.y - scroll
			var drawn := Rect2(Vector2(chip_rect.position.x, chip_top), chip_rect.size)
			draw_style_box(_chip_style, drawn)
			var entry: VABPartEntry = chip["entry"]
			_text(
				Vector2(drawn.position.x + 10.0 * ui_scale, drawn.position.y + 19.0 * ui_scale),
				entry.display_name(),
				int(round(12.0 * ui_scale)),
				TEXT_MAIN
			)
			_text(
				Vector2(drawn.position.x + 10.0 * ui_scale, drawn.position.y + 32.0 * ui_scale),
				_chip_detail(entry),
				int(round(10.0 * ui_scale)),
				TEXT_DIM
			)
			# Remove affordance: tap the × to take this piece back off.
			var remove_rect: Rect2 = chip["remove"]
			var remove_drawn := Rect2(
				Vector2(remove_rect.position.x, remove_rect.position.y - scroll),
				remove_rect.size
			)
			var hot: bool = _delete_entry == entry
			draw_rect(remove_drawn, Color(0.55, 0.16, 0.16, 0.55) if hot else Color(1.0, 1.0, 1.0, 0.07))
			var cross_size: float = 4.0 * ui_scale
			var cross_centre: Vector2 = remove_drawn.get_center()
			draw_line(cross_centre + Vector2(-cross_size, -cross_size), cross_centre + Vector2(cross_size, cross_size), DANGER, maxf(1.5, 2.0 * ui_scale))
			draw_line(cross_centre + Vector2(cross_size, -cross_size), cross_centre + Vector2(-cross_size, cross_size), DANGER, maxf(1.5, 2.0 * ui_scale))

	# Floating chip while dragging between stages.
	if _drag_entry != null:
		var float_size := Vector2(size.x - 16.0 * ui_scale, CHIP_HEIGHT * ui_scale)
		var float_rect := Rect2(_drag_position - Vector2(0.0, float_size.y * 0.5), float_size)
		draw_style_box(_drop_style, float_rect)
		_text(
			Vector2(float_rect.position.x + 10.0 * ui_scale, float_rect.position.y + 24.0 * ui_scale),
			_drag_entry.display_name(),
			int(round(12.0 * ui_scale)),
			Color(1.0, 1.0, 1.0, 1.0)
		)


func _draw_arrow(rect: Rect2, direction: int, card_top: float) -> void:
	var drawn := Rect2(Vector2(rect.position.x, card_top + 10.0 * ui_scale), rect.size)
	draw_rect(drawn, Color(0.42, 0.76, 1.0, 0.12))
	var centre: Vector2 = drawn.get_center()
	var half: float = drawn.size.y * 0.22
	if direction < 0:
		draw_colored_polygon(
			PackedVector2Array([centre + Vector2(0.0, -half), centre + Vector2(-half, half), centre + Vector2(half, half)]),
			TEXT_MAIN
		)
	else:
		draw_colored_polygon(
			PackedVector2Array([centre + Vector2(0.0, half), centre + Vector2(-half, -half), centre + Vector2(half, -half)]),
			TEXT_MAIN
		)


func _chip_detail(entry: VABPartEntry) -> String:
	if entry.data == null:
		return ""
	if entry.is_engine():
		return "%s kN" % _fmt_int(entry.thrust_n() / 1000.0)
	if entry.fuel_mass_kg() > 0.0:
		return "%s t propellant" % ("%.1f" % (entry.fuel_mass_kg() / 1000.0))
	return "%s t dry" % ("%.1f" % (entry.dry_mass_kg() / 1000.0))


func _fmt_int(value: float) -> String:
	if absf(value) >= 1000.0:
		return "%.1f k" % (value / 1000.0)
	return "%d" % int(round(value))


func _text(position: Vector2, message: String, font_size: int, color: Color) -> void:
	draw_string(_font, position, message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)
