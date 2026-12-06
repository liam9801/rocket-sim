class_name VABHUD
extends Control
## Touch HUD for the Vehicle Assembly Building.
##
## Drawn entirely in code, like the flight HUD. The two scrollable panels are
## child Controls so their contents clip; this control owns multi-touch routing
## and forwards to them, and drives the orbit camera in the middle of the screen.

signal part_requested(entry: VABCatalogEntry)
signal undo_requested
signal clear_requested
signal symmetry_changed(value: int)
signal part_moved(entry: VABPartEntry, stage_index: int)
signal stage_swapped(stage_index: int, direction: int)
signal part_removed(entry: VABPartEntry)
signal launch_requested
## Load a ready-made vehicle from RocketBlueprints.
signal blueprint_load_requested(blueprint_name: String)
## Switch the assembly camera between the 3D orbit and the 2D elevation.
signal view_mode_changed(is_2d: bool)

const PANEL_BG := Color(0.035, 0.055, 0.085, 0.88)
const PANEL_EDGE := Color(0.42, 0.76, 1.0, 0.26)
const TEXT_MAIN := Color(0.94, 0.97, 1.0, 1.0)
const TEXT_DIM := Color(0.60, 0.71, 0.82, 1.0)
const ACCENT := Color(0.38, 0.83, 1.0, 1.0)
const AMBER := Color(1.0, 0.72, 0.30, 1.0)
const DANGER := Color(1.0, 0.38, 0.36, 1.0)
const GOOD := Color(0.45, 0.94, 0.62, 1.0)

var camera_rig: VABCamera = null
var builder: VABRocketBuilder = null

@onready var part_list: VABPartList = $PartList
@onready var stage_list: VABStageList = $StageList

var _font: Font
var _scale: float = 1.0
var _style_scale: float = -1.0

var _panel_style: StyleBoxFlat
var _tile_style: StyleBoxFlat
var _launch_style: StyleBoxFlat
var _button_style: StyleBoxFlat
var _toggle_style: StyleBoxFlat
var _toggle_active_style: StyleBoxFlat
var _menu_style: StyleBoxFlat

var _left_panel: Rect2
var _right_panel: Rect2
var _launch_rect: Rect2
var _undo_rect: Rect2
var _clear_rect: Rect2
var _load_rect: Rect2
var _view_rect: Rect2
var _blueprint_menu: Rect2
var _blueprint_rects: Array[Rect2] = []
var _blueprint_open: bool = false
var _readout_rects: Array[Rect2] = []
var _symmetry_rects: Array[Rect2] = []

var _panel_owner: Dictionary = {}
var _camera_touches: Dictionary = {}
var _camera_last: Dictionary = {}
var _pinch_distance: float = 0.0
var _pinch_mid: Vector2 = Vector2.ZERO

var _toast_text: String = ""
var _toast_color: Color = ACCENT
var _toast_timer: float = 0.0


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(true)
	_build_styles()
	_layout()


func bind(rocket_builder: VABRocketBuilder) -> void:
	builder = rocket_builder
	part_list.set_ui_scale(_scale)
	part_list.setup(PartCatalog.entries())
	stage_list.builder = builder
	stage_list.set_ui_scale(_scale)
	part_list.part_selected.connect(_on_part_selected)
	stage_list.part_moved.connect(_on_stage_part_moved)
	stage_list.stage_swapped.connect(_on_stage_swapped)
	stage_list.part_removed.connect(_on_stage_part_removed)
	refresh()


func refresh() -> void:
	stage_list.builder = builder
	queue_redraw()
	part_list.queue_redraw()
	stage_list.rebuild()


## Shows a transient message above the bottom hint.
func flash(message: String, danger: bool = false) -> void:
	_toast_text = message
	_toast_color = DANGER if danger else ACCENT
	_toast_timer = 2.6
	queue_redraw()


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer = maxf(_toast_timer - delta, 0.0)
		queue_redraw()


func _on_part_selected(entry: VABCatalogEntry) -> void:
	part_requested.emit(entry)


func _on_stage_part_moved(entry: VABPartEntry, stage_index: int) -> void:
	part_moved.emit(entry, stage_index)


func _on_stage_swapped(stage_index: int, direction: int) -> void:
	stage_swapped.emit(stage_index, direction)


func _on_stage_part_removed(entry: VABPartEntry) -> void:
	part_removed.emit(entry)


# --- Layout -----------------------------------------------------------------

func _layout() -> void:
	if size.x < 300.0 or size.y < 300.0:
		return
	_scale = clampf(minf(size.x / 1280.0, size.y / 800.0), 0.6, 2.0)
	if absf(_scale - _style_scale) > 0.001:
		_build_styles()
		part_list.set_ui_scale(_scale)
		stage_list.set_ui_scale(_scale)

	var margin: float = 16.0 * _scale
	var top: float = 88.0 * _scale

	_left_panel = Rect2(margin, top + 10.0 * _scale, 292.0 * _scale, size.y - top - 26.0 * _scale)
	_right_panel = Rect2(
		size.x - margin - 300.0 * _scale,
		top + 10.0 * _scale,
		300.0 * _scale,
		size.y - top - 26.0 * _scale
	)

	# The part picker owns its own category tabs, so the header only carries the
	# title, one line of build advice and the radial symmetry switch.
	var list_header: float = 58.0 * _scale
	part_list.position = _left_panel.position + Vector2(10.0 * _scale, list_header)
	part_list.size = Vector2(_left_panel.size.x - 20.0 * _scale, _left_panel.size.y - list_header - 10.0 * _scale)
	stage_list.position = _right_panel.position + Vector2(10.0 * _scale, 44.0 * _scale)
	stage_list.size = Vector2(_right_panel.size.x - 20.0 * _scale, _right_panel.size.y - 54.0 * _scale)

	_launch_rect = Rect2(Vector2(size.x - 172.0 * _scale, 15.0 * _scale), Vector2(156.0, 58.0) * _scale)
	_clear_rect = Rect2(
		Vector2(_launch_rect.position.x - 82.0 * _scale, 15.0 * _scale),
		Vector2(74.0, 58.0) * _scale
	)
	_undo_rect = Rect2(
		Vector2(_clear_rect.position.x - 82.0 * _scale, 15.0 * _scale),
		Vector2(74.0, 58.0) * _scale
	)
	_load_rect = Rect2(
		Vector2(_undo_rect.position.x - 156.0 * _scale, 15.0 * _scale),
		Vector2(148.0, 58.0) * _scale
	)
	_view_rect = Rect2(
		Vector2(_load_rect.position.x - 70.0 * _scale, 15.0 * _scale),
		Vector2(62.0, 58.0) * _scale
	)

	_readout_rects.clear()
	var tile := Vector2(112.0, 58.0) * _scale
	for i in 3:
		_readout_rects.append(Rect2(
			Vector2(356.0 * _scale + float(i) * (tile.x + 6.0 * _scale), 15.0 * _scale),
			tile
		))

	# Drop-down blueprint chooser, anchored to the LOAD button and opening back
	# across the top bar so it never covers the part picker.
	var blueprint_names: Array[String] = RocketBlueprints.names()
	var menu_width: float = 246.0 * _scale
	var row_height: float = 52.0 * _scale
	_blueprint_menu = Rect2(
		Vector2(maxf(16.0 * _scale, _load_rect.end.x - menu_width), _load_rect.end.y + 6.0 * _scale),
		Vector2(menu_width, 34.0 * _scale + row_height * float(blueprint_names.size()) + 6.0 * _scale)
	)
	_blueprint_rects.clear()
	for i in blueprint_names.size():
		_blueprint_rects.append(Rect2(
			Vector2(
				_blueprint_menu.position.x + 8.0 * _scale,
				_blueprint_menu.position.y + 30.0 * _scale + float(i) * row_height
			),
			Vector2(menu_width - 16.0 * _scale, row_height - 4.0 * _scale)
		))

	_symmetry_rects.clear()
	var sym_size := Vector2(32.0, 26.0) * _scale
	var sym_gap: float = 4.0 * _scale
	var sym_right: float = _left_panel.end.x - 10.0 * _scale
	var sym_start: float = sym_right - sym_size.x * 3.0 - sym_gap * 2.0
	for i in 3:
		_symmetry_rects.append(Rect2(
			Vector2(sym_start + float(i) * (sym_size.x + sym_gap), _left_panel.position.y + 10.0 * _scale),
			sym_size
		))


func _build_styles() -> void:
	_style_scale = _scale
	var radius: int = int(round(12.0 * _scale))

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PANEL_BG
	_panel_style.border_color = PANEL_EDGE
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(radius)

	_tile_style = StyleBoxFlat.new()
	_tile_style.bg_color = Color(0.05, 0.08, 0.115, 0.9)
	_tile_style.border_color = Color(0.42, 0.76, 1.0, 0.16)
	_tile_style.set_border_width_all(1)
	_tile_style.set_corner_radius_all(int(round(10.0 * _scale)))

	_launch_style = StyleBoxFlat.new()
	_launch_style.bg_color = Color(0.10, 0.36, 0.24, 0.96)
	_launch_style.border_color = GOOD
	_launch_style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	_launch_style.set_corner_radius_all(radius)

	_button_style = StyleBoxFlat.new()
	_button_style.bg_color = Color(0.09, 0.13, 0.19, 0.96)
	_button_style.border_color = Color(0.42, 0.76, 1.0, 0.4)
	_button_style.set_border_width_all(1)
	_button_style.set_corner_radius_all(radius)

	_toggle_style = StyleBoxFlat.new()
	_toggle_style.bg_color = Color(0.06, 0.09, 0.13, 0.95)
	_toggle_style.border_color = Color(0.42, 0.76, 1.0, 0.22)
	_toggle_style.set_border_width_all(1)
	_toggle_style.set_corner_radius_all(int(round(9.0 * _scale)))

	_toggle_active_style = StyleBoxFlat.new()
	_toggle_active_style.bg_color = Color(0.12, 0.34, 0.48, 0.98)
	_toggle_active_style.border_color = ACCENT
	_toggle_active_style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	_toggle_active_style.set_corner_radius_all(int(round(9.0 * _scale)))

	# Panel style for the blueprint drop-down, built once so opening the menu does
	# not allocate a style box on every frame it is on screen.
	_menu_style = StyleBoxFlat.new()
	_menu_style.bg_color = Color(0.025, 0.045, 0.07, 0.98)
	_menu_style.border_color = ACCENT
	_menu_style.set_border_width_all(int(maxf(1.0, 1.0 * _scale)))
	_menu_style.set_corner_radius_all(int(round(12.0 * _scale)))


# --- Input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	_layout()
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.physical_keycode == KEY_TAB:
			view_mode_changed.emit(camera_rig == null or not camera_rig.is_2d)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		_handle_press(touch.index, touch.position, touch.pressed)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_drag(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_handle_press(-1, mouse.position, mouse.pressed)
		elif mouse.pressed and mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
			if camera_rig != null:
				camera_rig.zoom(0.9)
		elif mouse.pressed and mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if camera_rig != null:
				camera_rig.zoom(1.1)
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_handle_drag(-1, motion.position)


func _handle_press(index: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		# The blueprint menu is modal: a tap either loads a vehicle or closes it.
		if _blueprint_open:
			var names: Array[String] = RocketBlueprints.names()
			for i in _blueprint_rects.size():
				if _blueprint_rects[i].has_point(position) and i < names.size():
					_blueprint_open = false
					queue_redraw()
					blueprint_load_requested.emit(names[i])
					return
			_blueprint_open = false
			queue_redraw()
			return
		if _load_rect.has_point(position):
			_blueprint_open = true
			# This control only repaints on refresh, so ask for the frame that shows
			# the menu; without it the button looks dead.
			queue_redraw()
			return
		if _launch_rect.has_point(position):
			launch_requested.emit()
			return
		if _undo_rect.has_point(position):
			undo_requested.emit()
			return
		if _clear_rect.has_point(position):
			clear_requested.emit()
			return
		if _view_rect.has_point(position):
			view_mode_changed.emit(camera_rig == null or not camera_rig.is_2d)
			return
		for i in _symmetry_rects.size():
			if _symmetry_rects[i].has_point(position):
				symmetry_changed.emit([1, 2, 4][i])
				return
		if _part_list_rect().has_point(position):
			_panel_owner[index] = "parts"
			part_list.handle_touch(index, position - part_list.position, true)
			return
		if _stage_list_rect().has_point(position):
			_panel_owner[index] = "stages"
			stage_list.handle_touch(index, position - stage_list.position, true)
			return
		_camera_touches[index] = position
		_camera_last[index] = position
		return

	var owner_panel: String = String(_panel_owner.get(index, ""))
	_panel_owner.erase(index)
	if owner_panel == "parts":
		part_list.handle_touch(index, position - part_list.position, false)
	elif owner_panel == "stages":
		stage_list.handle_touch(index, position - stage_list.position, false)
	if _camera_touches.has(index):
		_camera_touches.erase(index)
		_camera_last.erase(index)
		_pinch_distance = 0.0


func _handle_drag(index: int, position: Vector2) -> void:
	var owner_panel: String = String(_panel_owner.get(index, ""))
	if owner_panel == "parts":
		part_list.handle_drag(index, position - part_list.position)
		return
	if owner_panel == "stages":
		stage_list.handle_drag(index, position - stage_list.position)
		return
	if not _camera_touches.has(index):
		return

	var previous: Vector2 = _camera_last.get(index, position)
	var delta: Vector2 = position - previous
	_camera_last[index] = position

	if _camera_touches.size() >= 2:
		_pinch_update()
		return
	if camera_rig != null:
		camera_rig.orbit(delta)


func _pinch_update() -> void:
	var points: Array[Vector2] = []
	for key in _camera_last.keys():
		points.append(_camera_last[key] as Vector2)
	if points.size() < 2:
		return
	var distance: float = points[0].distance_to(points[1])
	var midpoint: Vector2 = (points[0] + points[1]) * 0.5
	if _pinch_distance > 1.0 and camera_rig != null:
		camera_rig.zoom(clampf(_pinch_distance / maxf(distance, 1.0), 0.85, 1.18))
		camera_rig.pan(-(midpoint.y - _pinch_mid.y) * camera_rig.distance * 0.0022)
	_pinch_distance = distance
	_pinch_mid = midpoint


func _part_list_rect() -> Rect2:
	return Rect2(part_list.position, part_list.size)


func _stage_list_rect() -> Rect2:
	return Rect2(stage_list.position, stage_list.size)


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	_layout()
	_draw_top_bar()
	_draw_panels()
	_draw_blueprint_menu()
	_draw_toast()
	_draw_hint()


## Drop-down list of the ready-made vehicles.
func _draw_blueprint_menu() -> void:
	if not _blueprint_open:
		return
	draw_style_box(_menu_style, _blueprint_menu)
	_text(
		Vector2(_blueprint_menu.position.x + 12.0 * _scale, _blueprint_menu.position.y + 21.0 * _scale),
		"LOAD A BLUEPRINT", int(round(10.0 * _scale)), TEXT_DIM
	)
	var names: Array[String] = RocketBlueprints.names()
	for i in mini(names.size(), _blueprint_rects.size()):
		var rect: Rect2 = _blueprint_rects[i]
		draw_style_box(_tile_style, rect)
		_text(
			Vector2(rect.position.x + 10.0 * _scale, rect.position.y + 21.0 * _scale),
			names[i], int(round(13.0 * _scale)), TEXT_MAIN
		)
		_text(
			Vector2(rect.position.x + 10.0 * _scale, rect.position.y + 37.0 * _scale),
			RocketBlueprints.summary_for(names[i]), int(round(9.0 * _scale)), TEXT_DIM
		)


func _draw_top_bar() -> void:
	var bar := Rect2(Vector2.ZERO, Vector2(size.x, 88.0 * _scale))
	draw_rect(bar, Color(0.02, 0.035, 0.055, 0.92))
	draw_line(
		Vector2(0.0, bar.size.y),
		Vector2(size.x, bar.size.y),
		Color(0.42, 0.76, 1.0, 0.22),
		1.0
	)

	_text(Vector2(22.0 * _scale, 38.0 * _scale), "VEHICLE ASSEMBLY BUILDING", int(round(20.0 * _scale)), TEXT_MAIN)
	_text(
		Vector2(22.0 * _scale, 62.0 * _scale),
		"Orbital Ascent  -  Earth  -  Vertical stack",
		int(round(12.0 * _scale)),
		TEXT_DIM
	)

	var mass: float = builder.total_mass_kg() if builder != null else 0.0
	var twr: float = builder.sea_level_twr() if builder != null else 0.0
	var delta_v: float = builder.total_delta_v() if builder != null else 0.0

	_draw_readout(0, "TOTAL MASS", _fmt_mass(mass), TEXT_MAIN)
	_draw_readout(1, "TWR (SEA LEVEL)", "%.2f" % twr, _twr_color(twr))
	_draw_readout(2, "TOTAL dV", _fmt_delta_v(delta_v), ACCENT)

	# Blueprint menu and the 2D / 3D camera switch.
	draw_style_box(_toggle_active_style if _blueprint_open else _button_style, _load_rect)
	_centered(_load_rect, "BLUEPRINTS", int(round(13.0 * _scale)), ACCENT)
	var is_2d: bool = camera_rig != null and camera_rig.is_2d
	draw_style_box(_toggle_active_style if is_2d else _button_style, _view_rect)
	_centered(_view_rect, "2D" if is_2d else "3D", int(round(18.0 * _scale)), TEXT_MAIN)

	# Launch and edit buttons.
	draw_style_box(_launch_style, _launch_rect)
	_centered(_launch_rect, "LAUNCH", int(round(20.0 * _scale)), Color(0.86, 1.0, 0.92, 1.0))
	draw_style_box(_button_style, _undo_rect)
	_centered(_undo_rect, "UNDO", int(round(15.0 * _scale)), TEXT_MAIN)
	draw_style_box(_button_style, _clear_rect)
	_centered(_clear_rect, "CLEAR", int(round(15.0 * _scale)), AMBER)


func _draw_readout(index: int, label: String, value: String, color: Color) -> void:
	if index >= _readout_rects.size():
		return
	var rect: Rect2 = _readout_rects[index]
	draw_style_box(_tile_style, rect)
	_text(
		Vector2(rect.position.x + 12.0 * _scale, rect.position.y + 20.0 * _scale),
		label,
		int(round(10.0 * _scale)),
		TEXT_DIM
	)
	_text(
		Vector2(rect.position.x + 12.0 * _scale, rect.position.y + 45.0 * _scale),
		value,
		int(round(20.0 * _scale)),
		color
	)


func _draw_panels() -> void:
	draw_style_box(_panel_style, _left_panel)
	_text(
		Vector2(_left_panel.position.x + 14.0 * _scale, _left_panel.position.y + 26.0 * _scale),
		"PARTS",
		int(round(15.0 * _scale)),
		ACCENT
	)
	_text(
		Vector2(_left_panel.position.x + 14.0 * _scale, _left_panel.position.y + 46.0 * _scale),
		_builder_hint(),
		int(round(10.0 * _scale)),
		TEXT_DIM
	)
	if not _symmetry_rects.is_empty():
		var sym_label_y: float = _left_panel.position.y + 27.0 * _scale
		_text(
			Vector2(_symmetry_rects[0].position.x - 34.0 * _scale, sym_label_y),
			"SYM",
			int(round(10.0 * _scale)),
			TEXT_DIM
		)

	var symmetry: int = 1
	if builder != null:
		symmetry = builder.symmetry
	var options: Array[int] = [1, 2, 4]
	for i in _symmetry_rects.size():
		var rect: Rect2 = _symmetry_rects[i]
		var active: bool = options[i] == symmetry
		draw_style_box(_toggle_active_style if active else _toggle_style, rect)
		var label: String = "%dx" % options[i]
		_centered(rect, label, int(round(14.0 * _scale)), TEXT_MAIN if active else TEXT_DIM)

	draw_style_box(_panel_style, _right_panel)
	_text(
		Vector2(_right_panel.position.x + 16.0 * _scale, _right_panel.position.y + 28.0 * _scale),
		"STAGING",
		int(round(15.0 * _scale)),
		ACCENT
	)
	var stage_count: int = builder.stage_count() if builder != null else 0
	_text(
		Vector2(_right_panel.position.x + 16.0 * _scale, _right_panel.position.y + 40.0 * _scale + 2.0 * _scale),
		"%d stage%s  -  drag a part onto a stage" % [stage_count, "" if stage_count == 1 else "s"],
		int(round(10.0 * _scale)),
		TEXT_DIM
	)


func _draw_toast() -> void:
	if _toast_timer <= 0.0 or _toast_text.is_empty():
		return
	var font_size: int = int(round(15.0 * _scale))
	var width: float = _font.get_string_size(_toast_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var rect := Rect2(
		Vector2(size.x * 0.5 - width * 0.5 - 22.0 * _scale, size.y - 108.0 * _scale),
		Vector2(width + 44.0 * _scale, 40.0 * _scale)
	)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.08, 0.94)
	style.border_color = Color(_toast_color.r, _toast_color.g, _toast_color.b, 0.75)
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(round(10.0 * _scale)))
	draw_style_box(style, rect)
	_text(
		Vector2(rect.position.x + 22.0 * _scale, rect.position.y + 26.0 * _scale),
		_toast_text,
		font_size,
		_toast_color
	)


## One line of build advice, so the next piece to add is never a guess.
func _builder_hint() -> String:
	if builder == null or builder.is_empty():
		return "START: TANK THEN ENGINE"
	if not builder.has_engine():
		return "ADD AN ENGINE TO LIFT"
	return "%d PIECES - TAP TO ADD" % builder.total_parts()


func _draw_hint() -> void:
	var hint: String = "tap a part to add it  |  x on a stage chip removes it  |  1 finger orbits  |  TAB 2D / 3D"
	var font_size: int = int(round(11.0 * _scale))
	var width: float = _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var left_edge: float = _left_panel.end.x + 12.0 * _scale
	var right_edge: float = _right_panel.position.x - 12.0 * _scale
	if width > right_edge - left_edge:
		return
	_text(
		Vector2((left_edge + right_edge) * 0.5 - width * 0.5, size.y - 30.0 * _scale),
		hint,
		font_size,
		Color(0.55, 0.65, 0.75, 0.6)
	)


# --- Helpers ----------------------------------------------------------------

func _text(position: Vector2, message: String, font_size: int, color: Color) -> void:
	draw_string(_font, position, message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _centered(rect: Rect2, message: String, font_size: int, color: Color) -> void:
	var width: float = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(
		Vector2(rect.position.x + rect.size.x * 0.5 - width * 0.5, rect.get_center().y + font_size * 0.34),
		message,
		font_size,
		color
	)


func _twr_color(twr: float) -> Color:
	if twr >= 1.3:
		return GOOD
	if twr >= 1.0:
		return AMBER
	return DANGER


func _fmt_mass(kilograms: float) -> String:
	if kilograms >= 1000.0:
		return "%.1f t" % (kilograms / 1000.0)
	return "%d kg" % int(round(kilograms))


func _fmt_delta_v(meters_per_second: float) -> String:
	if meters_per_second >= 1000.0:
		return "%.2f km/s" % (meters_per_second / 1000.0)
	return "%d m/s" % int(round(meters_per_second))
