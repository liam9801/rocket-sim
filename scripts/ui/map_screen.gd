class_name MapScreen
extends Control
## Full-screen map opened with the View / Back button or N. Shows the street
## graph, water, parks, Liam, police, shops, landmarks and real named places
## from OpenStreetMap. A reticle circle sits in the middle of the map: pan the
## map under it (left / right stick, drag or WASD) and press A to drop the pin
## there; it locks onto near points of interest. Tap or click anywhere to set
## the waypoint on that spot, drag with one finger to pan and pinch with two
## fingers to zoom on a touch screen. LT / RT zoom, LB / RB step zoom, X
## clears, Y centres on Liam, B / View / Esc closes, and a GPS route line
## follows the streets to the waypoint (or the active mission objective).

signal close_requested

const MIN_RADIUS: float = 110.0
const MAX_RADIUS: float = 1600.0
const DEFAULT_RADIUS: float = 520.0
const ROAD_LIMIT: int = 2400
const PAN_STICK_SPEED: float = 1.0
const RIGHT_PAN_SPEED: float = 0.72
const ZOOM_AXIS_RATE: float = 2.2
const POI_SNAP_PX: float = 54.0
const TOUCH_SNAP_PX: float = 40.0
const RETICLE_RADIUS: float = 15.0
## Big soft area names shown when zoomed out, so the part of the map in view
## is easy to name at a glance. World XZ positions.
const AREA_LABELS: Array = [
	["PORT MELBOURNE", Vector2(1280.0, -80.0)],
	["ALBERT PARK", Vector2(3820.0, 420.0)],
	["FISHERMANS BEND", Vector2(-2250.0, -1360.0)],
	["SOUTH MELBOURNE", Vector2(2650.0, -1400.0)],
	["GARDEN CITY", Vector2(-420.0, -620.0)],
	["BEACON COVE", Vector2(560.0, -140.0)],
]
const SCALE_STEPS: Array[float] = [10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0, 2000.0]

var player: Player
var car: Car
var police: PoliceManager
var robberies: RobberyManager
var home: HomeManager
var shops: ShopManager
var respray_pos: Vector2 = Vector2.ZERO
var show_respray: bool = false

var _center: Vector2 = Vector2.ZERO
var _radius: float = DEFAULT_RADIUS
var _has_waypoint: bool = false
var _waypoint: Vector2 = Vector2.ZERO
var _has_objective: bool = false
var _objective: Vector2 = Vector2.ZERO
var _objective_label: String = ""
var _planner: RoutePlanner = RoutePlanner.new()
var _route: PackedVector2Array = PackedVector2Array()
var _press_active: bool = false
var _press_moved: bool = false
var _press_pos: Vector2 = Vector2.ZERO
var _press_center: Vector2 = Vector2.ZERO
var _dirty: bool = true
var _buttons: Array[Button] = []
var _pois: Array[Dictionary] = []
var _pois_built: bool = false
var _poi_lock: int = -1
var _player_override: Vector2 = Vector2.ZERO
var _has_player_override: bool = false
## Active screen touches during a two-finger pinch / drag on a touch screen.
var _touches: Dictionary = {}
var _pinch_active: bool = false
var _pinch_dist: float = 1.0
var _pinch_mid: Vector2 = Vector2.ZERO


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
	_make_button("ZOOM  +  (RT)", 148.0, func() -> void: _zoom(0.75))
	_make_button("ZOOM  -  (LT)", 200.0, func() -> void: _zoom(1.33))
	_make_button("CLEAR WAYPOINT", 252.0, func() -> void: clear_waypoint())
	_make_button("CENTRE ON LIAM", 304.0, func() -> void: centre_on_player())


func open() -> void:
	_build_pois()
	var p: Vector2 = _player_world()
	_center = _clamp_center(p)
	_radius = DEFAULT_RADIUS
	_poi_lock = -1
	_press_active = false
	_press_moved = false
	_touches.clear()
	_pinch_active = false
	visible = true
	_update_poi_lock()
	_planner.clear()
	_route = PackedVector2Array()
	_update_route()
	_dirty = true
	queue_redraw()


func close() -> void:
	visible = false
	_press_active = false
	_touches.clear()
	_pinch_active = false


func is_open() -> bool:
	return visible


func has_waypoint() -> bool:
	return _has_waypoint


func waypoint_world() -> Vector2:
	return _waypoint


func waypoint_street() -> String:
	if not _has_waypoint:
		return ""
	# A waypoint set on a point of interest is named after it.
	for poi: Dictionary in _pois:
		if (_poi_pos(poi) as Vector2).distance_to(_waypoint) < 1.0:
			return String(poi["name"])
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


## The reticle sits at the map centre, so the cursor is the map centre.
func cursor_world() -> Vector2:
	return _center


func has_cursor() -> bool:
	return visible


## Indoors: show Liam at this world point on the map (his building's door).
func set_player_override(world: Vector2) -> void:
	_player_override = world
	_has_player_override = true


func clear_player_override() -> void:
	_has_player_override = false


func has_player_override() -> bool:
	return _has_player_override


func player_override_world() -> Vector2:
	return _player_override


## The drivable road Liam is on or beside (empty when he is off road).
func _player_road() -> Dictionary:
	var p: Vector2 = _player_world()
	var hit: Dictionary = WorldData.nearest_road(p, 30.0)
	if hit.is_empty():
		return {}
	var road: RoadData = hit["road"] as RoadData
	if float(hit["distance"]) > road.width * 0.5 + 8.0:
		return {}
	return hit


## Name of the nearest big area (suburb) for the header, or "".
func _area_name(p: Vector2) -> String:
	var best: String = ""
	var best_d: float = 1500.0
	for entry: Variant in AREA_LABELS:
		var arr: Array = entry as Array
		var wp: Vector2 = arr[1] as Vector2
		var d: float = wp.distance_to(p)
		if d < best_d:
			best_d = d
			best = String(arr[0])
	return best


## "YOU ARE ON" line for the map header: street (or home) and area.
func _player_location_text() -> String:
	if _has_player_override and home != null and _player_override.distance_to(home.house_center()) < 30.0:
		return "HOME · 139 CRUIKSHANK ST"
	var road_txt: String = "OFF ROAD"
	var hit: Dictionary = _player_road()
	if not hit.is_empty():
		var road: RoadData = hit["road"] as RoadData
		road_txt = road.road_name if not road.road_name.is_empty() else road.display_class()
	var area: String = _area_name(_player_world())
	if area.is_empty():
		return road_txt.to_upper()
	return road_txt.to_upper() + "  ·  " + area


## Centre the map on `world`; the reticle then locks onto a POI there.
func move_cursor_to(world: Vector2) -> void:
	_center = _clamp_center(world)
	_update_poi_lock()
	_dirty = true


func radius_now() -> float:
	return _radius


func has_poi_lock() -> bool:
	return _poi_lock >= 0 and _poi_lock < _pois.size()


## Where A / click would put the waypoint: the locked POI, or the reticle.
func aim_world() -> Vector2:
	return _locked_world()


func locked_poi_name() -> String:
	if not has_poi_lock():
		return ""
	return String(_pois[_poi_lock]["name"])


func poi_count() -> int:
	_build_pois()
	return _pois.size()


## Mission objective shown on the map and used for the GPS route when no
## waypoint is set. `pos` is world XZ (x = world x, y = world z).
func set_objective(pos: Vector2, label: String) -> void:
	_has_objective = true
	_objective = pos
	_objective_label = label
	_planner.clear()
	_route = PackedVector2Array()
	if visible:
		_update_route()
	_dirty = true
	queue_redraw()


func clear_objective() -> void:
	if not _has_objective:
		return
	_has_objective = false
	_objective = Vector2.ZERO
	_objective_label = ""
	_planner.clear()
	_route = PackedVector2Array()
	if visible:
		_update_route()
	_dirty = true
	queue_redraw()


func has_objective() -> bool:
	return _has_objective


func objective_world() -> Vector2:
	return _objective


func objective_label() -> String:
	return _objective_label


## Route destination: the waypoint wins, otherwise the mission objective.
func has_route_destination() -> bool:
	return _has_waypoint or _has_objective


func route_destination() -> Vector2:
	if _has_waypoint:
		return _waypoint
	if _has_objective:
		return _objective
	return Vector2.ZERO


## The cached GPS route (world XZ points) from Liam to the destination.
func route_points() -> PackedVector2Array:
	return _route


## Move the map view by a world-space offset; the reticle stays in the middle.
func pan_by_world(offset: Vector2) -> void:
	if offset == Vector2.ZERO:
		return
	var before: Vector2 = _center
	_center = _clamp_center(_center + offset)
	if not _center.is_equal_approx(before):
		_update_poi_lock()
		_dirty = true


## Put a waypoint where the centre reticle is (A on a controller). When the
## reticle is locked onto a point of interest the waypoint lands exactly on it.
func confirm_cursor_waypoint() -> void:
	_update_poi_lock()
	set_waypoint_at(_locked_world())


func _locked_world() -> Vector2:
	if _poi_lock >= 0 and _poi_lock < _pois.size():
		return _poi_pos(_pois[_poi_lock])
	return _center


## Recompute the GPS route when the planner says it is stale.
func _update_route() -> void:
	if not _has_waypoint and not _has_objective:
		if _route.size() > 0:
			_route = PackedVector2Array()
			_planner.clear()
			_dirty = true
		return
	var dest: Vector2 = _waypoint if _has_waypoint else _objective
	var before_size: int = _route.size()
	var now: float = float(Time.get_ticks_msec()) * 0.001
	_route = _planner.update(_player_world(), dest, now)
	if _route.size() != before_size:
		_dirty = true


func _stick_vector(x: float, y: float) -> Vector2:
	var v: Vector2 = Vector2(x, y)
	if v.length() < 0.2:
		return Vector2.ZERO
	return v.limit_length(1.0)


func _player_world() -> Vector2:
	if _has_player_override:
		return _player_override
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
	_update_poi_lock()
	_dirty = true
	queue_redraw()


func _set_waypoint_from_screen(screen_pos: Vector2) -> void:
	if screen_pos.y < 86.0:
		return
	var world: Vector2 = _to_world(screen_pos)
	# tap / click close to a point of interest snaps the waypoint onto it
	var best_d: float = TOUCH_SNAP_PX
	var best: Vector2 = world
	for poi: Dictionary in _pois:
		var pp: Vector2 = _poi_pos(poi)
		var d: float = pp.distance_to(world) * _px_per_m()
		if d < best_d:
			best_d = d
			best = pp
	set_waypoint_at(best)


func _process(delta: float) -> void:
	if not visible:
		return
	# Left stick (or WASD / arrow keys): pan the map freely.
	var pan_in: Vector2 = _stick_vector(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_back") - Input.get_action_strength("move_forward"))
	if pan_in != Vector2.ZERO:
		pan_by_world(pan_in * _radius * PAN_STICK_SPEED * delta)
	# Right stick also pans the map (a little slower), so the reticle in the
	# middle can be moved onto any street or place.
	var pan_in2: Vector2 = _stick_vector(
		Input.get_action_strength("look_right") - Input.get_action_strength("look_left"),
		Input.get_action_strength("look_down") - Input.get_action_strength("look_up"))
	if pan_in2 != Vector2.ZERO:
		pan_by_world(pan_in2 * _radius * RIGHT_PAN_SPEED * delta)
	# LT / RT (analog triggers): continuous zoom out / in. LB / RB step zoom.
	var zoom_axis: float = Input.get_action_strength("map_zoom_in") - Input.get_action_strength("map_zoom_out")
	if absf(zoom_axis) > 0.05:
		var old_radius: float = _radius
		_radius = clampf(_radius * exp(-ZOOM_AXIS_RATE * zoom_axis * delta), MIN_RADIUS, MAX_RADIUS)
		if not is_equal_approx(old_radius, _radius):
			_update_poi_lock()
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
	_update_route()
	# Redraw only when something changed. The reticle and the police dots do not
	# animate, because a full map redraw is too costly to run every frame.
	if _dirty:
		_dirty = false
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not visible:
		return
	# Touch screens: two fingers pinch to zoom and drag together to pan. One
	# finger uses the emulated mouse path below (drag = pan, tap = pin).
	var st: InputEventScreenTouch = event as InputEventScreenTouch
	if st != null:
		if st.pressed:
			if st.position.y >= 86.0:
				_touches[st.index] = st.position
		else:
			_touches.erase(st.index)
		if _touches.size() >= 2:
			_pinch_active = true
			_press_active = false
			_begin_pinch()
		elif _touches.is_empty():
			_pinch_active = false
		accept_event()
		return
	var sd: InputEventScreenDrag = event as InputEventScreenDrag
	if sd != null:
		if _touches.has(sd.index):
			_touches[sd.index] = sd.position
		if _touches.size() >= 2:
			if not _pinch_active:
				_pinch_active = true
				_press_active = false
				_begin_pinch()
			_apply_pinch()
			accept_event()
		elif _pinch_active and _touches.size() == 1:
			# One finger left after a pinch keeps panning the map.
			pan_by_world(-sd.relative / _px_per_m())
			accept_event()
		return
	if _pinch_active:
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
			_center = _clamp_center(_press_center - total / _px_per_m())
			_update_poi_lock()
			_dirty = true
		accept_event()


## The two tracked touch points (empty or one point when fewer fingers are down).
func _two_touches() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for idx: Variant in _touches.keys():
		out.append(_touches[idx] as Vector2)
		if out.size() == 2:
			break
	return out


func _begin_pinch() -> void:
	var pts: Array[Vector2] = _two_touches()
	if pts.size() < 2:
		return
	_pinch_dist = maxf(pts[0].distance_to(pts[1]), 1.0)
	_pinch_mid = (pts[0] + pts[1]) * 0.5


## Spread two fingers apart to zoom in, pinch them together to zoom out, and
## slide both fingers to pan the map under the reticle.
func _apply_pinch() -> void:
	var pts: Array[Vector2] = _two_touches()
	if pts.size() < 2:
		return
	var dist: float = maxf(pts[0].distance_to(pts[1]), 1.0)
	var mid: Vector2 = (pts[0] + pts[1]) * 0.5
	if _pinch_dist > 1.0:
		var factor: float = _pinch_dist / dist
		if absf(factor - 1.0) > 0.0004:
			_radius = clampf(_radius * factor, MIN_RADIUS, MAX_RADIUS)
	var move_mid: Vector2 = mid - _pinch_mid
	_pinch_mid = mid
	if move_mid.length() > 0.01:
		pan_by_world(-move_mid / _px_per_m())
	_pinch_dist = dist
	_update_poi_lock()
	_dirty = true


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


# ---------------------------------------------------------------------------
# Points of interest and cursor lock-on
# ---------------------------------------------------------------------------

func _poi_pos(poi: Dictionary) -> Vector2:
	return poi["pos"] as Vector2


func _add_poi(pos: Vector2, poi_name: String, kind: String, glyph: String, color: Color, cat: int = -1) -> void:
	_pois.append({"pos": pos, "name": poi_name, "kind": kind, "glyph": glyph, "color": color, "cat": cat})


func _build_pois() -> void:
	if _pois_built:
		return
	_pois_built = true
	_pois.clear()
	if home != null:
		_add_poi(home.house_center(), "139 Cruikshank St", "home", "H", Color(0.98, 0.82, 0.38))
	if shops != null:
		for spot: Dictionary in shops.spots():
			var is_super: bool = String(spot["kind"]) == "supermarket"
			_add_poi(spot["pos"] as Vector2, String(spot["name"]), String(spot["kind"]), "Z" if is_super else "G", Color(0.30, 0.82, 0.46) if is_super else Color(0.98, 0.58, 0.20))
	if show_respray:
		_add_poi(respray_pos, "Pay'n'Spray", "respray", "S", Color(0.95, 0.35, 0.72))
	if robberies != null:
		for spot: Dictionary in robberies.spots():
			_add_poi(spot["pos"] as Vector2, String(spot["name"]), "robbery", "$", Color(1.0, 0.82, 0.22))
	_add_landmarks()
	_add_real_places()


## Real named places from OpenStreetMap (pubs, cafes, shops, schools, tram
## stops, parks, piers...). They can be locked onto and get named on the map.
func _add_real_places() -> void:
	# Special places (home, shops, robberies, landmarks) win over a real place
	# with the same name beside them. The converter already de-duplicated the
	# real places, so this only needs to check the few special ones.
	var special: Dictionary = {}
	for existing_v: Variant in _pois:
		var existing: Dictionary = existing_v as Dictionary
		var skey: String = String(existing["name"]).to_lower()
		var slist: Array = special.get(skey, []) as Array
		slist.append(_poi_pos(existing))
		special[skey] = slist
	for entry_v: Variant in WorldData.pois:
		var entry: Dictionary = entry_v as Dictionary
		var rp: Vector2 = entry["pos"] as Vector2
		var rname: String = String(entry["name"])
		var dup: bool = false
		for sp_v: Variant in special.get(rname.to_lower(), []) as Array:
			if (sp_v as Vector2).distance_to(rp) < 50.0:
				dup = true
				break
		if dup:
			continue
		var cat: int = int(entry["cat"])
		_add_poi(rp, rname, "place", "", WorldData.poi_color(cat), cat)


func _add_landmarks() -> void:
	var sky_col: Color = Color(0.45, 0.86, 0.96)
	var spawn: Vector3 = WorldData.spawn_transform().origin
	var spawn2: Vector2 = Vector2(spawn.x, spawn.z)
	_add_poi(spawn2, "Beach Street · Station Pier", "landmark", "*", sky_col)
	# nearest large pier to the spawn point
	var best_pier: Vector2 = Vector2.ZERO
	var best_pier_score: float = 2600.0
	for pier: PackedVector2Array in WorldData.piers:
		if pier.size() < 4:
			continue
		var c: Vector2 = Vector2.ZERO
		var area: float = 0.0
		for i in range(pier.size()):
			var a: Vector2 = pier[i]
			var b: Vector2 = pier[(i + 1) % pier.size()]
			c += a
			area += a.x * b.y - b.x * a.y
		c /= float(pier.size())
		area = absf(area) * 0.5
		if area < 300.0:
			continue
		var d: float = c.distance_to(spawn2)
		if d < 700.0 and d < best_pier_score:
			best_pier_score = d
			best_pier = c
	if best_pier != Vector2.ZERO and best_pier.distance_to(spawn2) > 90.0:
		_add_poi(best_pier, "Station Pier", "landmark", "*", sky_col)
	# longest Lakeside Drive piece = Grand Prix circuit, longest named bridge = West Gate Bridge
	var best_lakeside: Vector2 = Vector2.ZERO
	var best_lakeside_len: float = 0.0
	var best_bridge: Vector2 = Vector2.ZERO
	var best_bridge_len: float = 0.0
	for road: RoadData in WorldData.roads:
		if String(road.road_name) == "Lakeside Drive" and road.length > best_lakeside_len:
			best_lakeside_len = road.length
			best_lakeside = road.point_at_offset(road.length * 0.5)
		if road.is_bridge and road.road_class <= 1 and road.length > best_bridge_len and (String(road.road_name).contains("West Gate") or String(road.road_name).is_empty()):
			best_bridge_len = road.length
			best_bridge = road.point_at_offset(road.length * 0.5)
	if best_lakeside != Vector2.ZERO:
		_add_poi(best_lakeside, "Lakeside Drive · Grand Prix Circuit", "landmark", "*", sky_col)
	if best_bridge != Vector2.ZERO:
		_add_poi(best_bridge, "West Gate Bridge", "landmark", "*", sky_col)
	_add_poi(Vector2(3820.0, 420.0), "Albert Park Lake", "landmark", "*", sky_col)


func _update_poi_lock() -> void:
	_poi_lock = -1
	if _pois.is_empty():
		return
	var snap_world: float = POI_SNAP_PX / maxf(_px_per_m(), 0.0001)
	var best_sq: float = snap_world * snap_world
	for i in range(_pois.size()):
		var d_sq: float = _poi_pos(_pois[i]).distance_squared_to(_center)
		if d_sq < best_sq:
			best_sq = d_sq
			_poi_lock = i


## B, View / Back, Esc or Menu closes the map. Runs in _input so the pause
## (process_mode ALWAYS) does not swallow it. `_unhandled_input` is a backup
## for events the GUI focus did not consume.
func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_close") or event.is_action_pressed("open_map"):
		get_viewport().set_input_as_handled()
		close_requested.emit()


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

	# water, piers, parks and reserves: a quick bounds test first, so only the
	# polygons that touch the view are clipped and drawn.
	var water_list: Array[PackedVector2Array] = WorldData.water_polygons
	var water_bounds: Array[Rect2] = WorldData.water_bounds
	for wi in range(water_list.size()):
		if wi < water_bounds.size() and not water_bounds[wi].intersects(view_world):
			continue
		var poly: PackedVector2Array = water_list[wi]
		if poly.size() < 3:
			continue
		var clipped: PackedVector2Array = _clip_to_view(poly, view_world)
		if clipped.size() < 3:
			continue
		var pts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped:
			pts.append(_to_screen(point))
		draw_colored_polygon(pts, Color(0.085, 0.23, 0.38))

	var pier_list: Array[PackedVector2Array] = WorldData.piers
	var pier_bounds: Array[Rect2] = WorldData.pier_bounds
	for pi in range(pier_list.size()):
		if pi < pier_bounds.size() and not pier_bounds[pi].intersects(view_world):
			continue
		var pier: PackedVector2Array = pier_list[pi]
		if pier.size() < 3:
			continue
		var clipped_p: PackedVector2Array = _clip_to_view(pier, view_world)
		if clipped_p.size() < 3:
			continue
		var ppts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in clipped_p:
			ppts.append(_to_screen(point))
		draw_colored_polygon(ppts, Color(0.22, 0.25, 0.29))

	var green_list: Array[Dictionary] = WorldData.green
	var green_bounds: Array[Rect2] = WorldData.green_bounds
	for gi in range(green_list.size()):
		if gi < green_bounds.size() and not green_bounds[gi].intersects(view_world):
			continue
		var entry: Dictionary = green_list[gi]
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

	# roads: collect visible ones, then draw casings and fills. When zoomed far
	# out, tiny minor-road pieces shorter than a few pixels are skipped.
	var road_indices: Array[int] = WorldData.roads_in_radius(_center, _radius * 1.35 + 20.0, ROAD_LIMIT)
	var parts: Array[Dictionary] = []
	var minor_min_px: float = 0.0
	if _radius > 520.0:
		minor_min_px = 3.0
	if _radius > 900.0:
		minor_min_px = 6.0
	for road_index: int in road_indices:
		var road: RoadData = WorldData.roads[road_index]
		if road.road_class > 6 or road.points.size() < 2:
			continue
		if not road.bounds.intersects(view_world):
			continue
		if minor_min_px > 0.0 and road.road_class >= 4 and road.bounds.size.length() * ppm < minor_min_px:
			continue
		if _radius > 900.0 and road.road_class >= 6:
			continue
		var pts2: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in road.points:
			pts2.append(_to_screen(point))
		parts.append({"pts": pts2, "class": road.road_class, "road": road})
	for part: Dictionary in parts:
		draw_polyline(part["pts"] as PackedVector2Array, Color(0.030, 0.040, 0.055), _road_width(int(part["class"])) + 2.8, true)
	for part: Dictionary in parts:
		draw_polyline(part["pts"] as PackedVector2Array, _road_color(int(part["class"])), _road_width(int(part["class"])), true)

	# The street Liam is on is painted bright blue on top, so his position on
	# the network is obvious at a glance.
	var mine: Dictionary = _player_road()
	var my_road: RoadData = null
	if not mine.is_empty():
		my_road = mine["road"] as RoadData
		var hpts: PackedVector2Array = PackedVector2Array()
		for point: Vector2 in my_road.points:
			hpts.append(_to_screen(point))
		if hpts.size() >= 2:
			var hw: float = _road_width(my_road.road_class)
			draw_polyline(hpts, Color(0.02, 0.10, 0.22, 0.92), hw + 4.4, true)
			draw_polyline(hpts, Color(0.30, 0.68, 1.0, 0.98), hw + 1.8, true)

	# soft area names when zoomed out
	if _radius > 420.0:
		for entry: Variant in AREA_LABELS:
			var arr: Array = entry as Array
			var aname: String = String(arr[0])
			var ap: Vector2 = _to_screen(arr[1] as Vector2)
			if ap.x < 70.0 or ap.x > size.x - 230.0 or ap.y < 120.0 or ap.y > size.y - 110.0:
				continue
			var aw: float = font.get_string_size(aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
			draw_string_outline(font, ap + Vector2(-aw * 0.5, 0.0), aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, 5, Color(0.03, 0.045, 0.07, 0.55))
			draw_string(font, ap + Vector2(-aw * 0.5, 0.0), aname, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0.72, 0.80, 0.92, 0.40))

	# road names: Liam's street first, then main roads, then the longest side
	# streets. Labels that would overlap one another are skipped.
	var occupied: Array[Rect2] = []
	var name_parts: Array[Dictionary] = []
	for part: Dictionary in parts:
		var r: RoadData = part["road"] as RoadData
		if int(part["class"]) > 5 or r.road_name.is_empty():
			continue
		name_parts.append(part)
	name_parts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ra: RoadData = a["road"] as RoadData
		var rb: RoadData = b["road"] as RoadData
		var ma: int = 0 if ra == my_road else 1
		var mb: int = 0 if rb == my_road else 1
		if ma != mb:
			return ma < mb
		if ra.road_class != rb.road_class:
			return ra.road_class < rb.road_class
		return ra.length > rb.length
	)
	var labels: int = 0
	for part: Dictionary in name_parts:
		if labels >= 20:
			break
		var road: RoadData = part["road"] as RoadData
		var is_mine: bool = road == my_road
		if not is_mine and road.road_class >= 5 and _radius > 700.0:
			continue
		var mid_world: Vector2 = road.point_at_offset(road.length * 0.5)
		var mp: Vector2 = _to_screen(mid_world)
		if mp.x < 40.0 or mp.x > size.x - 190.0 or mp.y < 108.0 or mp.y > size.y - 70.0:
			continue
		var fsize: int = 12 if is_mine else 11
		var tw: float = font.get_string_size(road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x
		var rect: Rect2 = Rect2(mp.x - tw * 0.5 - 3.0, mp.y - float(fsize) - 5.0, tw + 6.0, float(fsize) + 7.0)
		var overlap: bool = false
		for other: Rect2 in occupied:
			if other.intersects(rect):
				overlap = true
				break
		if overlap and not is_mine:
			continue
		occupied.append(rect)
		labels += 1
		var lpos: Vector2 = mp + Vector2(-tw * 0.5, -5.0)
		draw_string_outline(font, lpos, road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, 3, Color(0.02, 0.03, 0.05, 0.92))
		if is_mine:
			draw_string(font, lpos, road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.82, 0.94, 1.0, 1.0))
		else:
			draw_string(font, lpos, road.road_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(0.93, 0.86, 0.68, 0.92))

	# real named places (small coloured dots + labels; nearest labels win)
	_draw_real_places(font, view_world, occupied)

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

	if show_respray:
		var rp2: Vector2 = _to_screen(respray_pos)
		if rp2.x > 12.0 and rp2.x < size.x - 170.0 and rp2.y > 96.0 and rp2.y < size.y - 46.0:
			draw_circle(rp2, 13.0, Color(0.03, 0.04, 0.05, 0.9))
			draw_circle(rp2, 10.5, Color(0.95, 0.35, 0.72))
			var sgw: float = font.get_string_size("S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
			draw_string(font, rp2 + Vector2(-sgw * 0.5, 4.6), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0.08, 0.03, 0.06))
			var rlabel: String = "PAY'N'SPRAY · $250"
			var rlw: float = font.get_string_size(rlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			draw_string(font, rp2 + Vector2(-rlw * 0.5, 27.0), rlabel, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1.0, 0.85, 0.94, 0.95))
	
	# landmark points of interest (diamonds)
	for poi_v: Dictionary in _pois:
		if String(poi_v["kind"]) != "landmark":
			continue
		var lp: Vector2 = _to_screen(poi_v["pos"] as Vector2)
		if lp.x < 24.0 or lp.x > size.x - 176.0 or lp.y < 108.0 or lp.y > size.y - 56.0:
			continue
		var lcol: Color = poi_v["color"] as Color
		draw_colored_polygon(PackedVector2Array([
			lp + Vector2(0.0, -15.0), lp + Vector2(13.0, 0.0), lp + Vector2(0.0, 15.0), lp + Vector2(-13.0, 0.0),
		]), Color(0.03, 0.05, 0.07, 0.92))
		draw_colored_polygon(PackedVector2Array([
			lp + Vector2(0.0, -10.0), lp + Vector2(8.6, 0.0), lp + Vector2(0.0, 10.0), lp + Vector2(-8.6, 0.0),
		]), lcol)
		var ltxt: String = String(poi_v["name"])
		var ltw: float = font.get_string_size(ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(font, lp + Vector2(-ltw * 0.5, 29.0), ltxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.86, 0.94, 1.0, 0.92))

	# police cars (red and blue light bar dots)
	if police != null and police.active_count() > 0:
		for cp: Vector2 in police.car_positions():
			var cps: Vector2 = _to_screen(cp)
			if cps.x < 10.0 or cps.x > size.x - 10.0 or cps.y < 86.0 or cps.y > size.y - 10.0:
				continue
			draw_circle(cps, 7.5, Color(0.02, 0.03, 0.04, 0.9))
			draw_circle(cps + Vector2(-2.6, 0.0), 4.2, Color(1.0, 0.18, 0.2))
			draw_circle(cps + Vector2(2.6, 0.0), 4.2, Color(0.2, 0.45, 1.0))

	# player position: a big ringed arrow with a YOU tag so it is easy to spot
	var pworld: Vector2 = _player_world()
	var pscreen: Vector2 = _to_screen(pworld)
	if pscreen.x > 0.0 and pscreen.x < size.x and pscreen.y > 86.0 and pscreen.y < size.y and player != null and car != null:
		draw_circle(pscreen, 30.0, Color(0.26, 0.52, 0.95, 0.14))
		draw_circle(pscreen, 21.0, Color(0.03, 0.05, 0.09, 0.86))
		draw_arc(pscreen, 21.0, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.92), 2.4, true)
		# Liam's look yaw and the car's forward yaw share one convention: the
		# forward direction on the map plane is (-sin yaw, -cos yaw).
		var rot_y: float = player.look_yaw if player.active_on_foot else car.heading_yaw()
		var fwd: Vector2 = Vector2(-sin(rot_y), -cos(rot_y))
		var tip: Vector2 = pscreen + fwd * 17.0
		var left_v: Vector2 = pscreen + fwd.rotated(-2.55) * 12.0
		var right_v: Vector2 = pscreen + fwd.rotated(2.55) * 12.0
		draw_colored_polygon(PackedVector2Array([tip, left_v, right_v]), Color(0.34, 0.68, 1.0, 1.0))
		draw_circle(pscreen, 6.4, Color(1.0, 1.0, 1.0))
		draw_circle(pscreen, 4.2, Color(0.26, 0.52, 0.95))
		var you_w: float = font.get_string_size("YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var you_pos: Vector2 = Vector2(clampf(pscreen.x - you_w * 0.5, 20.0, size.x - 176.0 - you_w), clampf(pscreen.y + 40.0, 100.0, size.y - 74.0))
		draw_style_box(_style(Color(0.05, 0.14, 0.28, 0.95), Color(0.45, 0.74, 1.0, 0.9), 1, 7), Rect2(you_pos - Vector2(8.0, 12.0), Vector2(you_w + 16.0, 17.0)))
		draw_string(font, you_pos, "YOU", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.88, 0.96, 1.0))

	# GPS route line along the real streets, then the destination markers.
	_draw_route_line()
	if _has_waypoint:
		_draw_destination_marker(font, pworld, _waypoint, Color(0.93, 0.26, 0.2), "WAYPOINT", waypoint_street(), false, 1.0)
	if _has_objective:
		var obj_col: Color = Color(0.99, 0.79, 0.22, 1.0) if not _has_waypoint else Color(0.95, 0.74, 0.26, 0.78)
		_draw_destination_marker(font, pworld, _objective, obj_col, "OBJECTIVE", _objective_label, true, 1.0 if not _has_waypoint else 0.85)

	# centre reticle: pan the map under it and press A to drop the pin there
	_draw_reticle(font)

	# header: title, "YOU ARE ON" location line, and the destination info
	draw_style_box(_style(Color(0.035, 0.05, 0.075, 0.94), Color(1.0, 1.0, 1.0, 0.12), 1, 14), Rect2(24.0, 12.0, size.x - 48.0, 70.0))
	draw_string(font, Vector2(44.0, 37.0), "LIAM'S MAP  ·  " + WorldData.world_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.98, 0.82, 0.4))
	draw_string(font, Vector2(44.0, 64.0), "YOU ARE ON  ·  " + _player_location_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(0.58, 0.88, 1.0, 0.98))
	var scale_txt: String = "VIEW " + _dist_text(_radius * 2.0) + " ACROSS"
	var scw: float = font.get_string_size(scale_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(font, Vector2(size.x - 44.0 - scw, 64.0), scale_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.72, 0.80, 0.90, 0.75))
	if _has_waypoint:
		var street: String = waypoint_street()
		var dist: String = _dist_text(pworld.distance_to(_waypoint))
		var info: String = "WAYPOINT: %s  ·  %s" % [street, dist]
		var iw: float = font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(size.x - 44.0 - iw, 37.0), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.9, 0.72))
	elif _has_objective:
		var oinfo: String = "OBJECTIVE: %s  ·  %s" % [_objective_label, _dist_text(pworld.distance_to(_objective))]
		var ow: float = font.get_string_size(oinfo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(font, Vector2(size.x - 44.0 - ow, 37.0), oinfo, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.86, 0.5))

	# compass and scale bar
	_draw_compass(font)
	_draw_scale_bar(font, ppm)

	# footer: controls and legend
	draw_style_box(_style(Color(0.035, 0.05, 0.075, 0.92), Color(1.0, 1.0, 1.0, 0.1), 1, 12), Rect2(24.0, size.y - 62.0, size.x - 48.0, 48.0))
	var hint: String = "Stick / drag: pan   ·   A: pin at the circle   ·   Tap / click: pin there   ·   LT / RT, LB / RB or pinch: zoom   ·   X: clear   ·   Y: centre on Liam   ·   B / View: close"
	draw_string(font, Vector2(24.0, size.y - 40.0), hint, HORIZONTAL_ALIGNMENT_CENTER, size.x - 48.0, 12, Color(0.82, 0.87, 0.94, 0.9))
	var legend: String = "BLUE STREET = YOUR STREET   ·   ● REAL PLACES   ·   $ ROBBERY   ·   H HOME   ·   Z SUPERMARKET   ·   G GUN SHOP   ·   ◆ LANDMARK"
	draw_string(font, Vector2(24.0, size.y - 23.0), legend, HORIZONTAL_ALIGNMENT_CENTER, size.x - 48.0, 11, Color(0.70, 0.78, 0.88, 0.8))


## GPS route: thick cyan line with a dark casing and a light core, on top of
## the streets, from Liam to the destination.
func _draw_route_line() -> void:
	if _route.size() < 2:
		return
	var pts: PackedVector2Array = PackedVector2Array()
	pts.resize(_route.size())
	for i in range(_route.size()):
		pts[i] = _to_screen(_route[i])
	draw_polyline(pts, Color(0.01, 0.07, 0.14, 0.88), 10.0, true)
	draw_polyline(pts, Color(0.16, 0.68, 0.98, 0.96), 5.8, true)
	draw_polyline(pts, Color(0.62, 0.90, 1.0, 0.62), 1.8, true)


## Destination pin (red, waypoint) or gold star (objective), clamped to the
## screen edge when far away, with a distance label and optional dashed line.
func _draw_destination_marker(
	font: Font, pworld: Vector2, world: Vector2, color: Color,
	title: String, label: String, star: bool, alpha: float
) -> void:
	var ws: Vector2 = _to_screen(world)
	var pin_screen: Vector2 = ws
	var off_screen: bool = ws.x < 22.0 or ws.x > size.x - 170.0 or ws.y < 108.0 or ws.y > size.y - 34.0
	if off_screen:
		pin_screen = Vector2(clampf(ws.x, 26.0, size.x - 172.0), clampf(ws.y, 112.0, size.y - 38.0))
		if _route.size() < 2:
			_draw_dashed(_to_screen(pworld), pin_screen, Color(0.95, 0.97, 1.0, 0.55), 2.6)
	var shown: Color = Color(color.r, color.g, color.b, alpha)
	if star:
		_draw_objective_star(pin_screen, shown)
	else:
		_draw_pin(pin_screen, shown)
	var metres: float = pworld.distance_to(world)
	var txt: String = title + " · " + _dist_text(metres)
	if not label.is_empty():
		txt += "  ·  " + label
	var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	if tw > 420.0:
		txt = title + " · " + _dist_text(metres) + "  ·  " + label.left(28) + "..."
		tw = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var label_pos: Vector2 = Vector2(clampf(pin_screen.x - tw * 0.5, 16.0, maxf(16.0, size.x - 172.0 - tw)), pin_screen.y + 31.0)
	var box: Rect2 = Rect2(label_pos - Vector2(8.0, 14.0), Vector2(tw + 16.0, 21.0))
	draw_style_box(_style(Color(0.04, 0.055, 0.08, 0.82 * alpha), Color(color.r, color.g, color.b, 0.55 * alpha), 1, 8), box)
	draw_string(font, label_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.94, 0.8, alpha))


func _draw_objective_star(center: Vector2, color: Color) -> void:
	var outer: PackedVector2Array = PackedVector2Array()
	var inner: PackedVector2Array = PackedVector2Array()
	for i in range(8):
		var ang: float = -PI * 0.5 + float(i) * PI * 0.25
		var dir: Vector2 = Vector2(cos(ang), sin(ang))
		outer.append(center + dir * (16.0 if i % 2 == 0 else 6.8))
		inner.append(center + dir * (12.8 if i % 2 == 0 else 5.2))
	draw_colored_polygon(outer, Color(0.04, 0.035, 0.03, 0.88))
	draw_colored_polygon(inner, color)
	draw_circle(center, 3.0, Color(0.16, 0.10, 0.02, 0.92))


## Reticle circle fixed at the centre of the map. It turns gold and shows the
## name when it is locked onto a point of interest.
func _draw_reticle(font: Font) -> void:
	var cs: Vector2 = _map_origin()
	var locked: bool = _poi_lock >= 0 and _poi_lock < _pois.size()
	var ring: Color = Color(1.0, 0.84, 0.42, 0.98) if locked else Color(1.0, 1.0, 1.0, 0.96)
	var dark: Color = Color(0.02, 0.03, 0.05, 0.78)
	draw_arc(cs, RETICLE_RADIUS, 0.0, TAU, 40, dark, 6.4, true)
	draw_arc(cs, RETICLE_RADIUS, 0.0, TAU, 40, ring, 2.6, true)
	draw_circle(cs, 2.8, dark)
	draw_circle(cs, 1.5, Color(1.0, 1.0, 1.0, 0.98))
	for i in range(4):
		var d: Vector2 = Vector2.RIGHT.rotated(float(i) * PI * 0.5)
		if locked:
			draw_line(cs + d * (RETICLE_RADIUS - 4.0), cs + d * (RETICLE_RADIUS + 3.0), dark, 4.6, true)
			draw_line(cs + d * (RETICLE_RADIUS - 4.0), cs + d * (RETICLE_RADIUS + 3.0), ring, 2.0, true)
		else:
			draw_line(cs + d * (RETICLE_RADIUS + 3.0), cs + d * (RETICLE_RADIUS + 8.0), dark, 4.4, true)
			draw_line(cs + d * (RETICLE_RADIUS + 3.0), cs + d * (RETICLE_RADIUS + 8.0), ring, 1.9, true)
	if locked:
		var lock_poi: Dictionary = _pois[_poi_lock]
		draw_arc(cs, RETICLE_RADIUS + 9.0, 0.0, TAU, 36, Color(1.0, 0.86, 0.45, 0.9), 2.6, true)
		draw_arc(cs, RETICLE_RADIUS + 16.0, 0.0, TAU, 36, Color(1.0, 0.78, 0.30, 0.42), 1.6, true)
		var lock_txt: String = "LOCKED · " + String(lock_poi["name"])
		var ltw: float = font.get_string_size(lock_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var lpos: Vector2 = Vector2(clampf(cs.x - ltw * 0.5, 20.0, maxf(20.0, size.x - 176.0 - ltw)), cs.y + 52.0)
		if lpos.y > size.y - 60.0:
			lpos.y = cs.y - 42.0
		draw_style_box(_style(Color(0.05, 0.07, 0.10, 0.94), Color(1.0, 0.82, 0.4, 0.88), 1, 8), Rect2(lpos - Vector2(10.0, 17.0), Vector2(ltw + 20.0, 26.0)))
		draw_string(font, lpos, lock_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.9, 0.66))
	else:
		var tip: String = "A · PLACE PIN HERE"
		var tw: float = font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var tpos: Vector2 = Vector2(clampf(cs.x - tw * 0.5, 20.0, maxf(20.0, size.x - 176.0 - tw)), cs.y + 46.0)
		if tpos.y > size.y - 60.0:
			tpos.y = cs.y - 36.0
		draw_style_box(_style(Color(0.05, 0.07, 0.10, 0.78), Color(1.0, 1.0, 1.0, 0.22), 1, 8), Rect2(tpos - Vector2(10.0, 16.0), Vector2(tw + 20.0, 24.0)))
		draw_string(font, tpos, tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.94, 0.96, 0.99, 0.92))


## Real places: coloured dots for every visible venue and up to 26 readable
## name labels, nearest to the map centre first. Labels skip overlaps with
## road names, special labels and each other.
func _draw_real_places(font: Font, view_world: Rect2, reserved: Array[Rect2]) -> void:
	if WorldData.pois.is_empty():
		return
	var visible: Array[Dictionary] = []
	for entry_v: Variant in WorldData.pois:
		var entry: Dictionary = entry_v as Dictionary
		var wp: Vector2 = entry["pos"] as Vector2
		if not view_world.has_point(wp):
			continue
		var sp: Vector2 = _to_screen(wp)
		if sp.x < 22.0 or sp.x > size.x - 174.0 or sp.y < 102.0 or sp.y > size.y - 50.0:
			continue
		visible.append({"entry": entry, "screen": sp, "d2": wp.distance_squared_to(_center)})
	if visible.is_empty():
		return
	visible.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["d2"]) < float(b["d2"])
	)
	# Zoomed far out, only the nearest places are dotted so the map stays clean.
	var cap: int = 200
	if _radius > 700.0:
		cap = 64
	elif _radius > 380.0:
		cap = 120
	var dot_count: int = mini(visible.size(), cap)
	for i in range(dot_count):
		var item: Dictionary = visible[i]
		var entry: Dictionary = item["entry"] as Dictionary
		var sp: Vector2 = item["screen"] as Vector2
		var col: Color = WorldData.poi_color(int(entry["cat"]))
		draw_circle(sp, 3.8, Color(0.03, 0.04, 0.06, 0.85))
		draw_circle(sp, 2.6, col)
	var label_rects: Array[Rect2] = []
	label_rects.append_array(reserved)
	_add_special_label_rects(font, label_rects)
	var max_labels: int = 18 if _radius > 600.0 else 26
	var placed: int = 0
	for i in range(dot_count):
		if placed >= max_labels:
			break
		var item: Dictionary = visible[i]
		var entry: Dictionary = item["entry"] as Dictionary
		var sp: Vector2 = item["screen"] as Vector2
		var txt: String = String(entry["name"])
		var tw: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		var lpos: Vector2 = sp + Vector2(7.0, 3.5)
		if lpos.x + tw > size.x - 172.0:
			lpos.x = sp.x - 7.0 - tw
		if lpos.x < 24.0:
			continue
		var rect: Rect2 = Rect2(lpos.x - 2.0, lpos.y - 10.0, tw + 4.0, 14.0)
		var overlap: bool = false
		for other: Rect2 in label_rects:
			if other.intersects(rect):
				overlap = true
				break
		if overlap:
			continue
		label_rects.append(rect)
		placed += 1
		var col: Color = WorldData.poi_color(int(entry["cat"]))
		draw_string_outline(font, lpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 3, Color(0.03, 0.04, 0.06, 0.9))
		draw_string(font, lpos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col.lightened(0.42))


## Reserve the label boxes of home, shops, robberies and landmarks so real-place
## labels do not draw over them.
func _add_special_label_rects(font: Font, rects: Array[Rect2]) -> void:
	if home != null:
		var hs: Vector2 = _to_screen(home.house_center())
		if hs.x > 12.0 and hs.x < size.x - 170.0 and hs.y > 96.0 and hs.y < size.y - 46.0:
			rects.append(_centered_label_rect(font, "HOME · 139 Cruikshank St", hs.x, hs.y + 29.0))
	if shops != null:
		for spot: Dictionary in shops.spots():
			var sw: Vector2 = _to_screen(spot["pos"] as Vector2)
			if sw.x > 12.0 and sw.x < size.x - 170.0 and sw.y > 96.0 and sw.y < size.y - 46.0:
				rects.append(_centered_label_rect(font, String(spot["name"]), sw.x, sw.y + 27.0))
	if robberies != null:
		for spot: Dictionary in robberies.spots():
			var sp: Vector2 = _to_screen(spot["pos"] as Vector2)
			if sp.x > 12.0 and sp.x < size.x - 170.0 and sp.y > 96.0 and sp.y < size.y - 46.0:
				var txt: String = String(spot["name"]) + ("" if bool(spot["robbed"]) else "  $" + str(int(spot["amount"])))
				rects.append(_centered_label_rect(font, txt, sp.x, sp.y + 27.0))
	for poi_v: Dictionary in _pois:
		if String(poi_v["kind"]) != "landmark":
			continue
		var lp: Vector2 = _to_screen(poi_v["pos"] as Vector2)
		if lp.x > 24.0 and lp.x < size.x - 176.0 and lp.y > 108.0 and lp.y < size.y - 56.0:
			rects.append(_centered_label_rect(font, String(poi_v["name"]), lp.x, lp.y + 29.0))


func _centered_label_rect(font: Font, txt: String, center_x: float, baseline_y: float) -> Rect2:
	var w: float = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
	return Rect2(center_x - w * 0.5 - 2.0, baseline_y - 10.5, w + 4.0, 14.0)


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


## Small north compass in the top-left corner of the map area.
func _draw_compass(font: Font) -> void:
	var c: Vector2 = Vector2(64.0, 132.0)
	draw_circle(c, 23.0, Color(0.04, 0.055, 0.08, 0.86))
	draw_arc(c, 23.0, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.3), 1.6, true)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0.0, -16.0), c + Vector2(6.5, 4.0), c + Vector2(0.0, 0.5), c + Vector2(-6.5, 4.0),
	]), Color(1.0, 0.36, 0.30, 0.98))
	var nw: float = font.get_string_size("N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_string(font, c + Vector2(-nw * 0.5, 20.0), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 1.0, 1.0, 0.95))


## Distance scale bar in the bottom-left corner of the map area.
func _draw_scale_bar(font: Font, ppm: float) -> void:
	if ppm <= 0.0001:
		return
	var target_m: float = 96.0 / ppm
	var metres: float = SCALE_STEPS[0]
	for step: float in SCALE_STEPS:
		if step <= target_m:
			metres = step
	var px: float = metres * ppm
	if px > 150.0:
		px = 150.0
	var x0: float = 48.0
	var y0: float = size.y - 84.0
	draw_style_box(_style(Color(0.04, 0.055, 0.08, 0.78), Color(1.0, 1.0, 1.0, 0.16), 1, 8), Rect2(x0 - 12.0, y0 - 26.0, 138.0, 42.0))
	draw_line(Vector2(x0, y0), Vector2(x0 + px, y0), Color(1.0, 1.0, 1.0, 0.92), 2.6, true)
	draw_line(Vector2(x0, y0 - 5.0), Vector2(x0, y0 + 5.0), Color(1.0, 1.0, 1.0, 0.92), 2.6, true)
	draw_line(Vector2(x0 + px, y0 - 5.0), Vector2(x0 + px, y0 + 5.0), Color(1.0, 1.0, 1.0, 0.92), 2.6, true)
	var txt: String = _dist_text(metres)
	draw_string(font, Vector2(x0, y0 - 9.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.94, 0.96, 0.99, 0.95))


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
