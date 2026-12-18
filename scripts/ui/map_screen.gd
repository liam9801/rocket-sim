class_name MapScreen
extends Control
## Full-screen map opened with the View / Back button or N. Shows the street
## graph, water, parks, Liam, police and robbery spots. Tap or click anywhere
## (or move the right-stick cursor and press A) to set a waypoint. Drag or push
## the left stick to pan, move the right stick to steer the cursor (it scrolls
## the map at the edges), mouse wheel or LB / RB to zoom. View / B / Esc closes.

signal close_requested

const MIN_RADIUS: float = 110.0
const MAX_RADIUS: float = 1600.0
const DEFAULT_RADIUS: float = 520.0
const ROAD_LIMIT: int = 2400
const PAN_STICK_SPEED: float = 1.0
const CURSOR_STICK_SPEED: float = 0.85
const CURSOR_INSET: float = 26.0

var player: Player
var car: Car
var police: PoliceManager
var robberies: RobberyManager
var home: HomeManager
var shops: ShopManager

var _center: Vector2 = Vector2.ZERO
var _radius: float = DEFAULT_RADIUS
var _cursor: Vector2 = Vector2.ZERO
var _has_cursor: bool = false
var _has_waypoint: bool = false
var _waypoint: Vector2 = Vector2.ZERO
var _press_active: bool = false
var _press_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _press_center: Vector2 = Vector2.ZERO
var _dirty: bool = true
var _buttons: Array[Button] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_build_buttons()
	set_process(true)


func _style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


func _make_button(text: String, top: float, callback: Callable) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.anchor_left = 1.0
	button.anchor_right = 1.0
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.offset_left = -156.0
	button.offset_right = -24.0
	button.offset_top = top
	button.offset_bottom = top + 44.0
	button.add_theme_font_size_override("font_size", 14)
	button.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.95, 0.85))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.9, 0.7))
	button.add_theme_stylebox_override("normal", _style(Color(0.06, 0.08, 0.11, 0.88), Color(1.0, 1.0, 1.0, 0.18), 1, 12))
	button.add_theme_stylebox_override("hover", _style(Color(0.16, 0.13, 0.09, 0.94), Color(1.0, 0.72, 0.32, 0.9), 1, 12))
	button.add_theme_stylebox_override("pressed", _style(Color(0.26, 0.18, 0.08, 0.96), Color(1.0, 0.72, 0.32, 1.0), 1, 12))
	button.pressed.connect(callback)
	add_child(button)
	_buttons.append(button)
	return button


func _build_buttons() -> void:
	_make_button("CLOSE  (View / B)", 96.0, func() -> void: close_requested.emit())
	_make_button("ZOOM  +", 148.0, func() -> void: _zoom(0.75))
	_make_button("ZOOM  -", 200.0, func() -> void: _zoom(1.33))
	_make_button("CLEAR WAYPOINT", 252.0, func() -> void: clear_waypoint())
	_make_button("CENTRE ON LIAM", 304.0, func() -> void: centre_on_player())


func open() -> void:
	var p: Vector2 = _player_world()
	_center = p
	_radius = DEFAULT_RADIUS
	_cursor = p
	_has_cursor = false
	_press_active = false
	_press_moved = false
	visible = true
	_dirty = true
	queue_redraw()


func close() -> void:
	visible = false
	_press_active = false


func is_open() -> bool:
	return visible


func has_waypoint() -> bool:
	return _has_waypoint


func waypoint_world() -> Vector2:
	return _waypoint


func waypoint_street() -> String:
	if not _has_waypoint:
		return ""
	var hit: Dictionary = WorldData.nearest_road(_waypoint, 140.0)
	if hit.is_empty():
		return "Off road"
	var road: RoadData = hit["road"] as RoadData
	return road.road_name if not road.road_name.is_empty() else road.display_class()


func set_waypoint_at(world: Vector2) -> void:
	_waypoint = world
	_has_waypoint = true
	_dirty = true
	queue_redraw()


func clear_waypoint() -> void:
	_has_waypoint = false
	_dirty = true
	queue_redraw()


func centre_on_player() -> void:
	_center = _player_world()
	_dirty = true
	queue_redraw()


func center_world() -> Vector2:
	return _center


func cursor_world() -> Vector2:
	return _cursor


func has_cursor() -> bool:
	return _has_cursor


## Move the map view by a world-space offset; the cursor stays put on screen.
func pan_by_world(offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	var before: Vector2 = _center
	_center = _clamp_center(_center + offset)
	var moved: Vector2 = _center - before
	if _has_cursor:
		_cursor += moved
	if moved != Vector2.ZERO:
		_dirty = true


## Put a waypoint where the map cursor is (A on a controller).
func confirm_cursor_waypoint() -> void:
	if _has_cursor:
		set_waypoint_at(_cursor)
	else:
		set_waypoint_at(_center)


func _stick_vector(x: float, y: float) -> Vector2:
	var v: Vector2 = Vector2(x, y)
	if v.length() < 0.2:
		return Vector2.ZERO
	return v.limit_length(1.0)


func _player_world() -> Vector2:
	if player != null and player.active_on_foot:
		return Vector2(player.global_position.x, player.global_position.z)
	if car != null:
		return Vector2(car.global_position.x, car.global_position.z)
	if player != null:
		return Vector2(player.global_position.x, player.global_position.z)
	return Vector2.ZERO


func _map_origin() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.5 + 6.0)


func _px_per_m() -> float:
	var r_px: float = maxf(minf(size.x, size.y) * 0.5 - 62.0, 80.0)
	return r_px / _radius


func _to_screen(world: Vector2) -> Vector2:
	return _map_origin() + (world - _center) * _px_per_m()


func _to_world(screen_pos: Vector2) -> Vector2:
	return _center + (screen_pos - _map_origin()) / _px_per_m()


func _clamp_to_view(world: Vector2, inset: float = 30.0) -> Vector2:
	var s: Vector2 = _to_screen(world)
	s.x = clampf(s.x, inset, size.x - inset)
	s.y = clampf(s.y, 96.0 + inset, size.y - inset)
	return _to_world(s)


func _zoom(factor: float) -> void:
	_radius = clampf(_radius * factor, MIN_RADIUS, MAX_RADIUS)
	_dirty = true
	queue_redraw()


func _set_waypoint_from_screen(screen_pos: Vector2) -> void:
	if screen_pos.y < 86.0:
		return
	var world: Vector2 = _to_world(screen_pos)
	world.x = clampf(world.x, _center.x - 2400.0, _center.x + 2400.0)
	world.y = clampf(world.y, _center.y - 2400.0, _center.y + 2400.0)
	set_waypoint_at(world)


func _process(delta: float) -> void:
	if not visible:
		return
	# Left stick (or WASD / arrow keys): pan the map freely.
	var pan_in: Vector2 = _stick_vector(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	if pan_in != Vector2.ZERO:
		pan_by_world(pan_in * _radius * PAN_STICK_SPEED * delta)
	# Right stick: move the cursor; pushing the view edge scrolls the map too.
	var cursor_in: Vector2 = _stick_vector(
		Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up"))
	if cursor_in != Vector2.ZERO:
		if not _has_cursor:
			_cursor = _to_world(_map_origin())
			_has_cursor = true
		var ppm: float = _px_per_m()
		var want_screen: Vector2 = _to_screen(_cursor + cursor_in * _radius * CURSOR_STICK_SPEED * delta)
		var clamped: Vector2 = Vector2(
			clampf(want_screen.x, CURSOR_INSET, maxf(CURSOR_INSET, size.x - CURSOR_INSET)),
			clampf(want_screen.y, 86.0 + CURSOR_INSET, maxf(86.0 + CURSOR_INSET, size.y - CURSOR_INSET)))
		var overshoot: Vector2 = want_screen - clamped
		if overshoot.length() > 0.001:
			pan_by_world(overshoot / ppm)
		_cursor = _to_world(clamped)
		_has_cursor = true
		_dirty = true
	if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("jump"):
		confirm_cursor_waypoint()
	if Input.is_action_just_pressed("combat"):
		clear_waypoint()
	if Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("reset_car"):
		centre_on_player()
	if Input.is_action_just_pressed("wheel_drive"):
		_zoom(1.33)
	if Input.is_action_just_pressed("wheel_foot"):
		_zoom(0.75)
	if _dirty:
		_dirty = false
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	var mb: InputEventMouseButton = event as InputEventMouseButton
	if mb != null:
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_zoom(0.8)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_zoom(1.25)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if mb.position.y >= 86.0:
					_press_active = true
					_press_moved = false
					_press_pos = mb.position
					_press_center = _center
			elif _press_active:
				_press_active = false
				if not _press_moved:
					_set_waypoint_from_screen(mb.position)
			accept_event()
		return
	var mm: InputEventMouseMotion = event as InputEventMouseMotion
	if mm != null and _press_active and (mm.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		var total: Vector2 = mm.position - _press_pos
		if not _press_moved and total.length() > 8.0:
			_press_moved = true
		if _press_moved:
			_center = _press_center - total / _px_per_m()
			_center = _clamp_center(_center)
			_dirty = true
		accept_event()


func _clamp_center(c: Vector2) -> Vector2:
	# Let the view roam over the whole baked world (Port Melbourne to Albert
	# Park), with a small margin past the outer roads.
	var b: Rect2 = WorldData.bounds
	if b.size.x > 100.0 and b.size.y > 100.0:
		var lo: Vector2 = b.position - Vector2(150.0, 150.0)
		var hi: Vector2 = b.end + Vector2(150.0, 150.0)
		return Vector2(clampf(c.x, lo.x, hi.x), clampf(c.y, lo.y, hi.y))
	var p: Vector2 = _player_world()
	return Vector2(clampf(c.x, p.x - 2600.0, p.x + 2600.0), clampf(c.y, p.y - 2600.0, p.y + 2600.0))


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("open_map") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause_game") or event.is_action_pressed("map_close"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


func _dist_text(metres: float) -> String:
	if metres >= 1000.0:
		return "%.1f km" % (metres / 1000.0)
	return "%d m" % int(round(metres))


func _draw() -> void:
	if not visible:
		return
	var font: Font = ThemeDB.fallback_font
	var ppm: float = _px_per_m()
	var view_world: Rect2 = Rect2(
		_center - Vector2(size.x * 0.5 / ppm, size.y * 0.5 / ppm),
		Vector2(size.x / ppm, size.y / ppm)
	)

	# land background
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.075, 0.095, 0.125))

	# water
	for poly: PackedVector2Array in WorldData.water_polygons:
		if poly.size() < 3:
			continue
		var clipped: PackedVector2Array = _clip_to_view(poly, view_world)
		if clipped.size() < 3:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped:
			pts.append(_to_screen(point))
		draw_colored_polygon(pts, Color(0.085, 0.23, 0.38))

	# piers
	for pier: PackedVector2Array in WorldData.piers:
		if pier.size() < 3:
			continue
		var clipped_p: PackedVector2Array = _clip_to_view(pier, view_world)
		if clipped_p.size() < 3:
			continue
		var ppts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped_p:
			ppts.append(_to_screen(point))
		draw_colored_polygon(ppts, Color(0.22, 0.25, 0.29))

	# parks and reserves
	for entry: Dictionary in WorldData.green:
		var poly: PackedVector2Array = entry["poly"] as PackedVector2Array
		if poly.size() < 3:
			continue
		var clipped_g: PackedVector2Array = _clip_to_view(poly, view_world)
		if clipped_g.size() < 3:
			continue
		var gpts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped_g:
			gpts.append(_to_screen(point))
		draw_colored_polygon(gpts, Color(0.11, 0.27, 0.19))

	# roads: collect visible ones, then draw casings and fills
	var road_indices: Array[int] = WorldData.roads_in_radius(_center, _radius * 1.35 + 20.0, ROAD_LIMIT)
	var parts: Array[Dictionary] = []
	for road_index: int in road_indices:
		var road: RoadData = WorldData.roads[road_index]
		if road.road_class > 6 or road.points.size() < 2:
			continue
		if not road.bounds.intersects(view_world):
			continue
		var pts2: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in road.points:
			pts2.append(_to_screen(point))
		parts.append({"pts": pts2, "class": road.road_class, "road": road})
	for part: Dictionary in parts:
		draw_polyline(part["pts"] as PackedVector2Array, Color(0.035, 0.045, 0.06), _road_width(int(part["class"])) + 2.6, true)
	for part: Dictionary in parts:
		draw_polyline(part["pts"] as PackedVector2Array, _road_color(int(part["class"])), _road_width(int(part["class"])), true)

	# major road names
	var labels: int = 0
	for part: Dictionary in parts:
		if labels >= 24:
			break
		var cls: int = int(part["class"])
		var road: RoadData = part["road"] as RoadData
		if cls > 3 or road.road_name.is_empty():
			continue
		var mid_world: Vector2 = road.point_at_offset(road.length * 0.5)
		var mp: Vector2 = _to_screen(mid_world)
		if mp.x < 30.0 or mp.x > size.x - 170.0 or mp.y < 100.0 or mp.y > size.y - 50.0:
			continue
		var tw: float = font.get_string_size(road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		draw_string(font, mp + Vector2(-tw * 0.5, -6.0), road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.93, 0.86, 0.68, 0.92))
		labels += 1

	# robbery spots
	if robberies != null:
		for spot: Dictionary in robberies.spots():
			var wp: Vector2 = spot["pos"] as Vector2
			var sp: Vector2 = _to_screen(wp)
			if sp.x < 12.0 or sp.x > size.x - 170.0 or sp.y < 96.0 or sp.y > size.y - 46.0:
				continue
			var robbed: bool = bool(spot["robbed"])
			var fill: Color = Color(0.42, 0.45, 0.5, 0.9) if robbed else Color(1.0, 0.82, 0.22, 0.96)
			draw_circle(sp, 13.0, Color(0.03, 0.04, 0.05, 0.9))
			draw_circle(sp, 11.0, fill)
			var dollar: String = "x" if robbed else "$"
			var dw: float = font.get_string_size(dollar, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(font, sp + Vector2(-dw * 0.5, 5.0), dollar, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.08, 0.07, 0.04) if not robbed else Color(0.85, 0.88, 0.92))
			var name_txt: String = String(spot["name"]) + ("" if robbed else "  $" + str(int(spot["amount"])))
			var nw: float = font.get_string_size(name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, sp + Vector2(-nw * 0.5, 27.0), name_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.95, 0.92, 0.82, 0.9))

	# home and shop markers
	if home != null:
		var hs: Vector2 = _to_screen(home.house_center())
		if hs.x > 12.0 and hs.x < size.x - 170.0 and hs.y > 96.0 and hs.y < size.y - 46.0:
			draw_circle(hs, 15.0, Color(0.03, 0.04, 0.05, 0.92))
			draw_circle(hs, 12.5, Color(0.98, 0.82, 0.38))
			var hw: float = font.get_string_size("H", HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			draw_string(font, hs + Vector2(-hw * 0.5, 5.0), "H", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.14, 0.09, 0.03))
			var ht: String = "HOME · 139 Cruikshank St"
			var htw: float = font.get_string_size(ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, hs + Vector2(-htw * 0.5, 29.0), ht, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.92, 0.7, 0.95))
	if shops != null:
		for spot: Dictionary in shops.spots():
			var sw: Vector2 = _to_screen(spot["pos"] as Vector2)
			if sw.x < 12.0 or sw.x > size.x - 170.0 or sw.y < 96.0 or sw.y > size.y - 46.0:
				continue
			var is_super: bool = String(spot["kind"]) == "supermarket"
			var scol: Color = Color(0.30, 0.82, 0.46) if is_super else Color(0.98, 0.58, 0.20)
			draw_circle(sw, 13.0, Color(0.03, 0.04, 0.05, 0.9))
			draw_circle(sw, 10.5, scol)
			var glyph: String = "Z" if is_super else "G"
			var gw: float = font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, sw + Vector2(-gw * 0.5, 4.6), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.05, 0.07, 0.05))
			var label_txt: String = String(spot["name"])
			var lw: float = font.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, sw + Vector2(-lw * 0.5, 27.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.93, 0.95, 0.9, 0.92))

	# police cars (flashing red / blue dots)
	if police != null and police.active_count() > 0:
		var flash: bool = int(Time.get_ticks_msec() / 220) % 2 == 0
		for cp: Vector2 in police.car_positions():
			var cps: Vector2 = _to_screen(cp)
			if cps.x < 10.0 or cps.x > size.x - 10.0 or cps.y < 86.0 or cps.y > size.y - 10.0:
				continue
			draw_circle(cps, 7.5, Color(0.02, 0.03, 0.04, 0.9))
			draw_circle(cps, 5.5, Color(1.0, 0.18, 0.2) if flash else Color(0.2, 0.45, 1.0))

	# player position
	var pworld: Vector2 = _player_world()
	var pscreen: Vector2 = _to_screen(pworld)
	if pscreen.x > 0.0 and pscreen.x < size.x and pscreen.y > 86.0 and pscreen.y < size.y:
		draw_circle(pscreen, 20.0, Color(0.26, 0.52, 0.95, 0.20))
		var rot_y: float = -player.look_yaw if player.active_on_foot else car.global_rotation.y
		var fwd: Vector2 = Vector2(-sin(rot_y), -cos(rot_y))
		var tip: Vector2 = pscreen + fwd * 17.0
		var left_v: Vector2 = pscreen + fwd.rotated(-2.6) * 11.0
		var right_v: Vector2 = pscreen + fwd.rotated(2.6) * 11.0
		draw_colored_polygon(PackedVector2Array([tip, left_v, right_v]), Color(0.3, 0.58, 1.0, 0.95))
		draw_circle(pscreen, 8.0, Color(1.0, 1.0, 1.0))
		draw_circle(pscreen, 5.6, Color(0.26, 0.52, 0.95))

	# waypoint pin and route line
	if _has_waypoint:
		var wscreen: Vector2 = _to_screen(_waypoint)
		var pin_screen: Vector2 = wscreen
		var off_screen: bool = wscreen.x < 22.0 or wscreen.x > size.x - 170.0 or wscreen.y < 108.0 or wscreen.y > size.y - 34.0
		if off_screen:
			pin_screen = Vector2(clampf(wscreen.x, 26.0, size.x - 172.0), clampf(wscreen.y, 112.0, size.y - 38.0))
		else:
			_draw_dashed(pscreen, Vector2(wscreen.x, wscreen.y - 10.0), Color(0.95, 0.97, 1.0, 0.72), 3.0)
		_draw_pin(pin_screen, Color(0.93, 0.26, 0.2))
		var metres: float = pworld.distance_to(_waypoint)
		var wtxt: String = "WAYPOINT · " + _dist_text(metres)
		var wtw: float = font.get_string_size(wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var label_pos: Vector2 = Vector2(clampf(pin_screen.x - wtw * 0.5, 16.0, size.x - 170.0 - wtw), pin_screen.y + 28.0)
		draw_string(font, label_pos, wtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.92, 0.78))

	# free cursor
	if _has_cursor:
		var cs: Vector2 = _to_screen(_cursor)
		draw_arc(cs, 13.0, 0.0, TAU, 28, Color(0.03, 0.04, 0.05, 0.85), 5.0, true)
		draw_arc(cs, 13.0, 0.0, TAU, 28, Color(1.0, 1.0, 1.0, 0.95), 2.2, true)
		draw_line(cs - Vector2(19.0, 0.0), cs + Vector2(19.0, 0.0), Color(1.0, 1.0, 1.0, 0.9), 1.6)
		draw_line(cs - Vector2(0.0, 19.0), cs + Vector2(0.0, 19.0), Color(1.0, 1.0, 1.0, 0.9), 1.6)

	# header
	draw_style_box(_style(Color(0.035, 0.05, 0.075, 0.93), Color(1.0, 1.0, 1.0, 0.12), 1, 14), Rect2(24.0, 16.0, size.x - 48.0, 62.0))
	draw_string(font, Vector2(44.0, 46.0), "LIAM'S MAP  ·  " + WorldData.world_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(0.98, 0.82, 0.4))
	draw_string(font, Vector2(46.0, 67.0), "ZONE: " + _dist_text(_radius) + " ACROSS   ·   $ ROBBERY   ·   H HOME   ·   Z SUPERMARKET   ·   G GUN SHOP   ·   RED / BLUE POLICE", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.76, 0.83, 0.92, 0.85))
	if _has_waypoint:
		var street: String = waypoint_street()
		var dist: String = _dist_text(pworld.distance_to(_waypoint))
		var info: String = "WAYPOINT: %s  ·  %s" % [street, dist]
		var iw: float = font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(size.x - 44.0 - iw, 68.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.9, 0.72))

	# footer hint
	draw_style_box(_style(Color(0.035, 0.05, 0.075, 0.9), Color(1.0, 1.0, 1.0, 0.1), 1, 12), Rect2(24.0, size.y - 46.0, size.x - 48.0, 32.0))
	var hint: String = "Left stick / drag: pan   ·   Right stick: cursor   ·   A / click / tap: waypoint   ·   LB / RB: zoom   ·   X: clear   ·   Y: centre   ·   B / View: close"
	draw_string(font, Vector2(24.0, size.y - 25.0), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 48.0, 12, Color(0.82, 0.87, 0.94, 0.9))


func _road_width(cls: int) -> float:
	if cls <= 1:
		return 7.0
	if cls == 2:
		return 5.8
	if cls == 3:
		return 4.4
	if cls == 4:
		return 3.4
	if cls == 5:
		return 2.5
	return 1.7


func _road_color(cls: int) -> Color:
	if cls <= 1:
		return Color(0.94, 0.77, 0.38)
	if cls == 2:
		return Color(0.88, 0.70, 0.34)
	if cls == 3:
		return Color(0.80, 0.80, 0.78)
	if cls == 4:
		return Color(0.62, 0.67, 0.74)
	if cls == 5:
		return Color(0.50, 0.55, 0.63)
	return Color(0.40, 0.45, 0.53)


func _draw_pin(tip: Vector2, color: Color) -> void:
	var head: Vector2 = tip + Vector2(0.0, -22.0)
	draw_colored_polygon(PackedVector2Array([
		tip, head + Vector2(-8.5, 5.0), head + Vector2(8.5, 5.0),
	]), color)
	draw_circle(head, 11.0, Color(0.04, 0.04, 0.05, 0.55))
	draw_circle(head, 9.0, color)
	draw_circle(head, 3.6, Color(1.0, 1.0, 1.0, 0.95))


func _draw_dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var total: float = a.distance_to(b)
	if total < 1.0:
		return
	var dir: Vector2 = (b - a) / total
	var dash: float = 11.0
	var gap: float = 8.0
	var pos: float = 0.0
	while pos < total:
		var seg_end: float = minf(pos + dash, total)
		draw_line(a + dir * pos, a + dir * seg_end, color, width, true)
		pos += dash + gap


func _clip_to_view(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var out: PackedVector2Array = poly
	out = _clip_axis(out, 0, rect.position.x, true)
	out = _clip_axis(out, 0, rect.end.x, false)
	out = _clip_axis(out, 1, rect.position.y, true)
	out = _clip_axis(out, 1, rect.end.y, false)
	return out


func _clip_axis(points: PackedVector2Array, axis: int, value: float, keep_greater: bool) -> PackedVector2Array:
	var out: PackedVector2Array = PackedVector2Array()
	var n: int = points.size()
	if n == 0:
		return out
	for i in range(n):
		var cur: Vector2 = points[i]
		var prv: Vector2 = points[(i - 1 + n) % n]
		var cur_v: float = cur.x if axis == 0 else cur.y
		var prv_v: float = prv.x if axis == 0 else prv.y
		var cur_in: bool = cur_v >= value if keep_greater else cur_v <= value
		var prv_in: bool = prv_v >= value if keep_greater else prv_v <= value
		if cur_in:
			if not prv_in:
				out.append(_intersect_axis(prv, cur, axis, value))
			out.append(cur)
		elif prv_in:
			out.append(_intersect_axis(prv, cur, axis, value))
	return out


func _intersect_axis(a: Vector2, b: Vector2, axis: int, value: float) -> Vector2:
	if axis == 0:
		if absf(b.x - a.x) < 0.000001:
			return Vector2(value, a.y)
		var t: float = (value - a.x) / (b.x - a.x)
		return Vector2(value, a.y + (b.y - a.y) * t)
	if absf(b.y - a.y) < 0.000001:
		return Vector2(a.x, value)
	var tz: float = (value - a.y) / (b.y - a.y)
	return Vector2(a.x + (b.x - a.x) * tz, value)
