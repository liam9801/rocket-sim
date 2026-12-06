class_name MapView
extends Control
## Orbital map overlay.
##
## Draws the live osculating orbit of the vessel around its reference body in the
## orbital plane, with the body, the apsides, the nearby celestial bodies and any
## predicted Moon / Mars encounter. Everything comes from `FlightController`, so
## the map is always the same solution the on-rails warp will fly.
##
## The map is also where a destination is chosen: tap a body in the list (or its
## dot) to target it, then the same panel shows the encounter, the Hohmann
## transfer window and the burn that starts it. Pinch, the mouse wheel or the
## zoom buttons change the scale, so the map can be pulled back from a low orbit
## to the whole transfer.

signal close_requested

const PANEL_BG := Color(0.02, 0.035, 0.055, 0.97)
const PLOT_BG := Color(0.012, 0.022, 0.038, 1.0)
const PLOT_EDGE := Color(0.25, 0.45, 0.65, 0.35)
const GRID := Color(0.30, 0.55, 0.80, 0.13)
const ORBIT := Color(0.38, 0.83, 1.0, 1.0)
const ORBIT_DIM := Color(0.38, 0.83, 1.0, 0.30)
const TEXT_MAIN := Color(0.94, 0.97, 1.0, 1.0)
const TEXT_DIM := Color(0.60, 0.71, 0.82, 1.0)
const ACCENT := Color(0.38, 0.83, 1.0, 1.0)
const AMBER := Color(1.0, 0.72, 0.30, 1.0)
const GOOD := Color(0.45, 0.94, 0.62, 1.0)
const DANGER := Color(1.0, 0.38, 0.36, 1.0)
const TARGET_COLOR := Color(1.0, 0.80, 0.36, 1.0)

const ZOOM_MIN := 0.12
const ZOOM_MAX := 8.0
## Pixels a finger may travel and still count as a tap.
const TAP_SLOP := 14.0

var vessel: FlightController

var _font: Font
var _scale: float = 1.0
var _panel: Rect2
var _plot: Rect2
var _side: Rect2
var _close_rect: Rect2
var _zoom_in_rect: Rect2
var _zoom_out_rect: Rect2
var _zoom_fit_rect: Rect2
var _panel_style: StyleBoxFlat

## Manual zoom on top of the automatic fit. 1.0 is the fit, below is pulled out.
var _zoom: float = 1.0

## Bodies the player can target, and the rows they are drawn in. Rebuilt by the
## draw pass and read by the touch handler, so a tap lands on what is on screen.
var _target_bodies: Array[PlanetData] = []
var _target_rects: Array[Rect2] = []

# Encounter prediction is expensive, so it is refreshed twice a second while the
# map is open instead of on every redraw.
var _encounters: Array[Dictionary] = []
var _encounter_timer: float = 0.0

# Projection from the last plot draw, reused by the tap handler so a tap on a
# body dot means the same thing it looks like.
var _plot_p_axis: Vector3 = Vector3.RIGHT
var _plot_q_axis: Vector3 = Vector3.BACK
var _plot_centre: Vector2 = Vector2.ZERO
var _plot_world_centre: Vector2 = Vector2.ZERO
var _plot_draw_scale: float = 1.0

# Touch state, so a pinch is never mistaken for a tap on a button.
var _touches: Dictionary = {}
var _touch_start: Dictionary = {}
var _touch_moved: Dictionary = {}
var _pinch_distance: float = 0.0
var _multi_touch: bool = false


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_NONE
	visible = false
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PANEL_BG
	_panel_style.border_color = Color(0.42, 0.76, 1.0, 0.30)
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(18)


## Connects the map to the vehicle it plots.
func bind(flight_controller: FlightController) -> void:
	vessel = flight_controller


func is_open() -> bool:
	return visible


func open() -> void:
	visible = true
	_touches.clear()
	_touch_start.clear()
	_touch_moved.clear()
	_multi_touch = false
	queue_redraw()


func close() -> void:
	visible = false
	queue_redraw()


func toggle_open() -> void:
	if visible:
		close()
	else:
		open()


func _process(delta: float) -> void:
	if not visible:
		return
	_encounter_timer -= delta
	if _encounter_timer <= 0.0:
		_encounter_timer = 0.5
		_encounters = vessel.get_encounters() if vessel != null else []
	queue_redraw()


# --- Layout -----------------------------------------------------------------

func _layout() -> void:
	if size.x < 100.0 or size.y < 100.0:
		return
	_scale = clampf(minf(size.x / 1280.0, size.y / 800.0), 0.55, 2.2)
	var panel_size := Vector2(
		minf(size.x * 0.92, 1120.0 * _scale),
		minf(size.y * 0.90, 700.0 * _scale)
	)
	_panel = Rect2((size - panel_size) * 0.5, panel_size)
	var margin: float = 18.0 * _scale
	_close_rect = Rect2(
		Vector2(_panel.end.x - margin - 64.0 * _scale, _panel.position.y + margin * 0.7),
		Vector2(64.0 * _scale, 42.0 * _scale)
	)
	var content_top: float = _panel.position.y + 76.0 * _scale
	var content_height: float = _panel.end.y - content_top - margin
	var side_width: float = 292.0 * _scale
	_plot = Rect2(
		Vector2(_panel.position.x + margin, content_top),
		Vector2(_panel.size.x - side_width - margin * 3.0, content_height)
	)
	_side = Rect2(
		Vector2(_plot.end.x + margin, content_top),
		Vector2(side_width, content_height)
	)

	# Zoom cluster, top-right of the plot, out of the way of the orbit.
	var button: float = 40.0 * _scale
	var inset: float = 10.0 * _scale
	_zoom_out_rect = Rect2(
		Vector2(_plot.end.x - inset - button, _plot.position.y + inset),
		Vector2(button, button)
	)
	_zoom_in_rect = Rect2(_zoom_out_rect.position + Vector2(button + 6.0 * _scale, 0.0), Vector2(button, button))
	_zoom_fit_rect = Rect2(_zoom_out_rect.position + Vector2(0.0, button + 6.0 * _scale), Vector2(button, button))


# --- Drawing ----------------------------------------------------------------

func _draw() -> void:
	if not visible:
		return
	_layout()
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.015, 0.025, 0.90))
	draw_style_box(_panel_style, _panel)
	_draw_header()
	draw_rect(_plot, PLOT_BG)
	draw_rect(_plot, PLOT_EDGE, false, 1.0)
	if vessel == null or vessel.planet == null:
		_center_text("NO VEHICLE", _plot, AMBER, 18)
		return
	_draw_plot()
	_draw_zoom_controls()
	_draw_side_panel()


func _draw_header() -> void:
	var left: float = _panel.position.x + 26.0 * _scale
	var baseline: float = _panel.position.y + 34.0 * _scale
	_text(Vector2(left, baseline), "ORBITAL MAP", int(round(20.0 * _scale)), ACCENT)
	var subtitle := "NO REFERENCE BODY"
	if vessel != null and vessel.planet != null:
		subtitle = "REFERENCE BODY  %s" % vessel.planet.body_name.to_upper()
	if vessel != null and vessel.planet != null and vessel.time_warp > 1:
		subtitle += "     WARP %s" % TimeWarp.label(vessel.time_warp)
	if vessel != null and vessel.has_target():
		subtitle += "     TARGET %s" % vessel.get_target_name().to_upper()
	_text(Vector2(left, baseline + 24.0 * _scale), subtitle, int(round(12.0 * _scale)), TEXT_DIM)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.16, 0.22, 0.95)
	style.border_color = Color(0.42, 0.76, 1.0, 0.30)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	draw_style_box(style, _close_rect)
	_center_text("CLOSE", _close_rect, TEXT_MAIN, 13)


func _draw_zoom_controls() -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.09, 0.14, 0.92)
	style.border_color = Color(0.42, 0.76, 1.0, 0.30)
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(round(9.0 * _scale)))
	var buttons: Array[Rect2] = [_zoom_out_rect, _zoom_in_rect, _zoom_fit_rect]
	for rect in buttons:
		draw_style_box(style, rect)
	_center_text("-", _zoom_out_rect, TEXT_MAIN, 22)
	_center_text("+", _zoom_in_rect, TEXT_MAIN, 20)
	_center_text("FIT", _zoom_fit_rect, TEXT_DIM, 11)
	var label: String = "%s" % _fmt_zoom(_zoom)
	_text(
		Vector2(_plot.position.x + 10.0 * _scale, _plot.end.y - 10.0 * _scale),
		"ZOOM  " + label, int(round(10.0 * _scale)), Color(0.55, 0.68, 0.80, 0.75)
	)


func _draw_plot() -> void:
	var solution: Dictionary = vessel.get_orbit_solution()
	if not bool(solution.get("valid", false)):
		_center_text("NO ORBIT SOLUTION", _plot, AMBER, 16)
		return

	var p_axis: Vector3 = solution["basis_p"]
	var q_axis: Vector3 = solution["basis_q"]
	var body_radius: float = vessel.planet.radius_m
	var samples: PackedVector3Array = Kepler.sample(solution, 280)
	if samples.size() < 2:
		_center_text("NO ORBIT SOLUTION", _plot, AMBER, 16)
		return

	var projected := PackedVector2Array()
	var bounds_min := Vector2.ZERO
	var bounds_max := Vector2.ZERO
	var has_bounds: bool = false
	for point in samples:
		var flat := Vector2(point.dot(p_axis), point.dot(q_axis))
		projected.append(flat)
		if has_bounds:
			bounds_min = bounds_min.min(flat)
			bounds_max = bounds_max.max(flat)
		else:
			bounds_min = flat
			bounds_max = flat
			has_bounds = true

	# Encounter markers from the same prediction the warp will fly.
	var markers: Array[Dictionary] = []
	for encounter in _encounters:
		var position: Vector3 = encounter["position"]
		var flat := Vector2(position.dot(p_axis), position.dot(q_axis))
		bounds_min = bounds_min.min(flat)
		bounds_max = bounds_max.max(flat)
		markers.append({
			"label": str(encounter["body_name"]),
			"flat": flat,
			"time_s": float(encounter["time_s"]),
			"altitude_m": float(encounter["altitude_m"]),
		})

	# Other bodies, when they sit inside a sensible frame.
	var bodies: Array[Dictionary] = []
	if vessel.system != null:
		for body in vessel.get_map_bodies():
			var offset: Vector3 = vessel.system.relative_position(
				vessel.planet, body, vessel.system.time_s
			)
			var flat := Vector2(offset.dot(p_axis), offset.dot(q_axis))
			bodies.append({"data": body, "flat": flat})
			if flat.length() <= maxf(body_radius * 40.0, _orbit_extent(bounds_min, bounds_max) * 2.5):
				bounds_min = bounds_min.min(flat - Vector2.ONE * body.radius_m)
				bounds_max = bounds_max.max(flat + Vector2.ONE * body.radius_m)

	var extent: float = maxf(_orbit_extent(bounds_min, bounds_max), body_radius * 1.15)
	var centre_world: Vector2 = (bounds_min + bounds_max) * 0.5
	var draw_scale: float = minf(_plot.size.x, _plot.size.y) * 0.455 / extent * _zoom
	var centre: Vector2 = _plot.get_center()

	# Reference body rings, one per body radius and then at wider spacing.
	var body_center: Vector2 = _to_screen(Vector2.ZERO, centre, centre_world, draw_scale)
	_plot_p_axis = p_axis
	_plot_q_axis = q_axis
	_plot_centre = centre
	_plot_world_centre = centre_world
	_plot_draw_scale = draw_scale
	var ring_radii: Array[float] = [1.0, 2.0, 5.0, 10.0, 50.0, 250.0]
	for multiple in ring_radii:
		var ring_radius: float = body_radius * multiple * draw_scale
		if ring_radius < 6.0 or ring_radius > minf(_plot.size.x, _plot.size.y) * 0.62:
			continue
		draw_arc(body_center, ring_radius, 0.0, TAU, 96, GRID, 1.0, true)
		var label := "%s km" % _fmt_km(body_radius * multiple)
		_text(
			Vector2(body_center.x + ring_radius * 0.7071, body_center.y - ring_radius * 0.7071),
			label, int(round(10.0 * _scale)), Color(0.55, 0.70, 0.85, 0.45)
		)

	# Reference body.
	var body_draw_radius: float = maxf(body_radius * draw_scale, 3.0)
	draw_circle(body_center, body_draw_radius, vessel.planet.surface_color)
	draw_arc(body_center, body_draw_radius, 0.0, TAU, 64, Color(0.42, 0.76, 1.0, 0.5), 1.0, true)
	_text(
		Vector2(body_center.x + body_draw_radius + 6.0, body_center.y + 4.0),
		vessel.planet.body_name.to_upper(), int(round(11.0 * _scale)), TEXT_DIM
	)

	# Predicted orbit.
	var screen_points := PackedVector2Array()
	for flat in projected:
		screen_points.append(_to_screen(flat, centre, centre_world, draw_scale))
	draw_polyline(screen_points, ORBIT_DIM, 1.5, true)
	# Brighter leading arc, the part the vessel is about to fly.
	var leading: int = mini(24, screen_points.size() - 1)
	if leading > 1:
		var recent := PackedVector2Array()
		for i in leading:
			recent.append(screen_points[i])
		draw_polyline(recent, ORBIT, 2.5, true)

	# Apsides.
	var apsides: Dictionary = vessel.get_apsis_points()
	if bool(apsides.get("has_apoapsis", false)):
		_draw_marker(
			_to_screen(Vector2(apsides["apoapsis"].dot(p_axis), apsides["apoapsis"].dot(q_axis)), centre, centre_world, draw_scale),
			"AP  %s" % _fmt_altitude(float(apsides["apoapsis"].length()) - body_radius),
			Color(0.70, 0.88, 1.0, 1.0)
		)
	_draw_marker(
		_to_screen(Vector2(apsides["periapsis"].dot(p_axis), apsides["periapsis"].dot(q_axis)), centre, centre_world, draw_scale),
		"PE  %s" % _fmt_altitude(float(apsides["periapsis"].length()) - body_radius),
		AMBER
	)

	# Other bodies inside the frame. Their screen positions are also the tap
	# targets for setting a destination.
	for entry in bodies:
		var flat: Vector2 = entry["flat"]
		var body: PlanetData = entry["data"]
		var screen: Vector2 = _to_screen(flat, centre, centre_world, draw_scale)
		if not _plot.grow(6.0).has_point(screen):
			continue
		var dot_radius: float = clampf(body.radius_m * draw_scale, 3.0, 10.0)
		draw_circle(screen, dot_radius, body.surface_color)
		_text(
			Vector2(screen.x + dot_radius + 4.0, screen.y + 4.0),
			body.body_name.to_upper(), int(round(10.0 * _scale)), TEXT_DIM
		)

	# Encounters.
	for marker in markers:
		var screen: Vector2 = _to_screen(marker["flat"], centre, centre_world, draw_scale)
		if not _plot.grow(10.0).has_point(screen):
			continue
		var color: Color = GOOD
		if float(marker["altitude_m"]) < 0.0:
			color = DANGER
		draw_arc(screen, 9.0 * _scale, 0.0, TAU, 32, color, 2.0, true)
		draw_line(screen - Vector2(13.0, 0.0) * _scale, screen + Vector2(13.0, 0.0) * _scale, color, 1.0)
		draw_line(screen - Vector2(0.0, 13.0) * _scale, screen + Vector2(0.0, 13.0) * _scale, color, 1.0)
		_text(
			Vector2(screen.x + 14.0 * _scale, screen.y - 4.0 * _scale),
			"%s ENCOUNTER" % str(marker["label"]).to_upper(),
			int(round(10.0 * _scale)), color
		)
		_text(
			Vector2(screen.x + 14.0 * _scale, screen.y + 10.0 * _scale),
			"T+ %s" % _fmt_clock(float(marker["time_s"])),
			int(round(10.0 * _scale)), TEXT_DIM
		)

	# Vessel.
	var vessel_point: Vector2 = _to_screen(
		Vector2(vessel.orbital_position.dot(p_axis), vessel.orbital_position.dot(q_axis)),
		centre, centre_world, draw_scale
	)
	draw_circle(vessel_point, 5.0 * _scale, ACCENT)
	draw_arc(vessel_point, 11.0 * _scale, 0.0, TAU, 32, Color(0.42, 0.76, 1.0, 0.5), 1.0, true)

	_draw_target_marker(p_axis, q_axis, centre, centre_world, draw_scale, body_center)


## Destination marker. A body inside the frame is drawn where it is; one beyond
## the frame is pinned to the edge with a chevron pointing at it and its range,
## which is what makes a 78 Mm target usable on a local-orbit map.
func _draw_target_marker(
	p_axis: Vector3,
	q_axis: Vector3,
	centre: Vector2,
	centre_world: Vector2,
	draw_scale: float,
	body_center: Vector2
) -> void:
	if not vessel.has_target() or vessel.system == null or vessel.target == null:
		return
	var body: PlanetData = vessel.target
	var offset: Vector3 = Vector3.ZERO
	if body != vessel.planet:
		offset = vessel.system.relative_position(vessel.planet, body, vessel.system.time_s)
	var flat := Vector2(offset.dot(p_axis), offset.dot(q_axis))
	var screen: Vector2 = _to_screen(flat, centre, centre_world, draw_scale)
	var inner: Rect2 = _plot.grow(-14.0 * _scale)
	var clamped: Vector2 = Vector2(clampf(screen.x, inner.position.x, inner.end.x), clampf(screen.y, inner.position.y, inner.end.y))
	var pinned: bool = clamped.distance_to(screen) > 0.5

	if pinned:
		draw_dashed_line(body_center, clamped, Color(TARGET_COLOR.r, TARGET_COLOR.g, TARGET_COLOR.b, 0.28), 1.0, 6.0)
		var outward: Vector2 = (clamped - body_center).normalized()
		var side: Vector2 = Vector2(-outward.y, outward.x)
		var tip: Vector2 = clamped + outward * 7.0 * _scale
		draw_colored_polygon(
			PackedVector2Array([
				tip,
				clamped - outward * 5.0 * _scale + side * 7.0 * _scale,
				clamped - outward * 5.0 * _scale - side * 7.0 * _scale,
			]),
			TARGET_COLOR
		)
	else:
		draw_arc(clamped, 10.0 * _scale, 0.0, TAU, 32, TARGET_COLOR, 2.0, true)
		draw_line(clamped - Vector2(15.0, 0.0) * _scale, clamped + Vector2(15.0, 0.0) * _scale, TARGET_COLOR, 1.0)

	var font_size: int = int(round(11.0 * _scale))
	var state: Dictionary = vessel.get_target_state()
	var label: String = body.body_name.to_upper()
	var detail := _fmt_distance(float(state.get("distance_m", 0.0)))
	_text(Vector2(clamped.x + 14.0 * _scale, clamped.y - 3.0 * _scale), label, font_size, TARGET_COLOR)
	_text(Vector2(clamped.x + 14.0 * _scale, clamped.y + 12.0 * _scale), detail, font_size - 1, TEXT_DIM)


func _draw_side_panel() -> void:
	var solution: Dictionary = vessel.get_orbit_solution()
	var left: float = _side.position.x
	var right: float = _side.end.x
	var baseline: float = _side.position.y + 16.0 * _scale
	var row: float = 25.0 * _scale
	var label_size: int = int(round(11.0 * _scale))
	var value_size: int = int(round(14.0 * _scale))

	_text(Vector2(left, baseline), "ORBIT", label_size, ACCENT)
	baseline += row

	var orbit: Dictionary = vessel.get_orbit_elements()
	_row(left, right, baseline, "APOAPSIS", _fmt_altitude(float(orbit["apoapsis_m"])), TEXT_MAIN, label_size, value_size)
	baseline += row
	_row(left, right, baseline, "PERIAPSIS", _fmt_altitude(float(orbit["periapsis_m"])), TEXT_MAIN, label_size, value_size)
	baseline += row
	var period: float = float(orbit["period_s"])
	var period_text: String = "ESCAPE" if period <= 0.0 else _fmt_clock(period)
	_row(left, right, baseline, "PERIOD", period_text, TEXT_DIM, label_size, value_size)
	baseline += row
	var soi: float = vessel.planet.get_soi_radius_m()
	var soi_text: String = "INFINITE" if not is_finite(soi) else _fmt_distance(soi)
	_row(left, right, baseline, "SOI RADIUS", soi_text, TEXT_DIM, label_size, value_size)
	baseline += row * 1.5

	# Destination picker.
	_text(Vector2(left, baseline), "DESTINATION", label_size, ACCENT)
	var target_name: String = vessel.get_target_name()
	if not target_name.is_empty():
		_text_right(right, baseline, target_name.to_upper(), int(round(13.0 * _scale)), TARGET_COLOR)
	baseline += row * 0.9

	_target_bodies = _candidate_bodies()
	_target_rects.clear()
	for i in mini(_target_bodies.size(), 8):
		var body: PlanetData = _target_bodies[i]
		var rect := Rect2(Vector2(left, baseline - 14.0 * _scale), Vector2(right - left, 22.0 * _scale))
		_target_rects.append(rect)
		var selected: bool = body == vessel.target
		if selected:
			var style := StyleBoxFlat.new()
			style.bg_color = Color(0.24, 0.18, 0.06, 0.9)
			style.border_color = Color(TARGET_COLOR.r, TARGET_COLOR.g, TARGET_COLOR.b, 0.55)
			style.set_border_width_all(1)
			style.set_corner_radius_all(int(round(6.0 * _scale)))
			draw_style_box(style, rect.grow(2.0 * _scale))
		_text(
			Vector2(left + 4.0 * _scale, baseline),
			body.body_name.to_upper(), int(round(12.0 * _scale)),
			TARGET_COLOR if selected else TEXT_MAIN
		)
		_text_right(
			right - 4.0 * _scale, baseline,
			_fmt_distance(_distance_to_body(body)), int(round(11.0 * _scale)),
			TEXT_DIM
		)
		baseline += 21.0 * _scale
	baseline += 8.0 * _scale

	# Transfer / encounter readout for the chosen body.
	if not target_name.is_empty():
		var state: Dictionary = vessel.get_target_state()
		var transfer: Dictionary = state.get("transfer", {})
		_text(Vector2(left, baseline), "GUIDANCE", label_size, ACCENT)
		_text_right(right, baseline, _relation_label(str(state.get("relation", ""))), int(round(10.0 * _scale)), TEXT_DIM)
		baseline += row
		_row(left, right, baseline, "RANGE", _fmt_distance(float(state.get("distance_m", 0.0))), TEXT_MAIN, label_size, value_size)
		baseline += row
		_row(
			left, right, baseline, "CLOSING",
			_fmt_speed(float(state.get("closing_mps", 0.0))), TEXT_DIM, label_size, value_size
		)
		baseline += row
		var encounter_time: float = float(state.get("encounter_time_s", -1.0))
		if encounter_time >= 0.0:
			_row(
				left, right, baseline, "ENCOUNTER",
				"T+ %s  %s" % [
					_fmt_clock(encounter_time),
					_fmt_altitude(float(state.get("encounter_altitude_m", -1.0))),
				],
				GOOD if float(state.get("encounter_altitude_m", -1.0)) >= 0.0 else DANGER,
				label_size, int(round(12.0 * _scale))
			)
			baseline += row
		if bool(transfer.get("valid", false)):
			var window_s: float = float(transfer.get("window_s", -1.0))
			var window_text: String = "OPEN" if bool(transfer.get("window_open", false)) else _fmt_clock(window_s)
			_row(left, right, baseline, "WINDOW", window_text, AMBER if not bool(transfer.get("window_open", false)) else GOOD, label_size, int(round(13.0 * _scale)))
			baseline += row
			_row(
				left, right, baseline, "%s BURN" % str(transfer.get("burn", "PROGRADE")),
				_fmt_speed(float(transfer.get("delta_v_mps", 0.0))),
				TEXT_MAIN, label_size, int(round(13.0 * _scale))
			)
			baseline += row
			_row(
				left, right, baseline, "TRANSIT",
				_fmt_clock(float(transfer.get("transfer_time_s", 0.0))),
				TEXT_DIM, label_size, int(round(11.0 * _scale))
			)
			baseline += row

	if not bool(solution.get("valid", false)):
		_text(Vector2(left, baseline + row * 0.5), "NO VALID ORBIT", label_size, AMBER)

	var hint := "Tap a body to set the destination"
	_text(
		Vector2(left, _side.end.y - 6.0 * _scale),
		hint, int(round(10.0 * _scale)), Color(0.55, 0.65, 0.75, 0.6)
	)


## Bodies worth offering as a destination from the current reference body: its
## moons, its parent and the parent's other children, nearest first.
func _candidate_bodies() -> Array[PlanetData]:
	var list: Array[PlanetData] = []
	if vessel == null or vessel.system == null or vessel.planet == null:
		return list
	var planet: PlanetData = vessel.planet
	var parent: PlanetData = planet.parent_body
	for body in vessel.system.bodies:
		if body == planet:
			continue
		if body == parent or body.parent_body == planet:
			list.append(body)
		elif parent != null and body.parent_body == parent:
			list.append(body)
	list.sort_custom(func(a: PlanetData, b: PlanetData) -> bool: return _distance_to_body(a) < _distance_to_body(b))
	return list


func _distance_to_body(body: PlanetData) -> float:
	if vessel == null or vessel.system == null or vessel.planet == null:
		return INF
	if body == vessel.planet:
		return 0.0
	return vessel.system.relative_position(vessel.planet, body, vessel.system.time_s).length()


func _relation_label(relation: String) -> String:
	match relation:
		"moon":
			return "MOON OF REFERENCE"
		"sibling":
			return "SAME PARENT"
		"parent":
			return "PARENT BODY"
		"reference":
			return "REFERENCE BODY"
	return ""


func _draw_marker(position: Vector2, label: String, color: Color) -> void:
	draw_arc(position, 6.0 * _scale, 0.0, TAU, 24, color, 1.5, true)
	_text(
		Vector2(position.x + 9.0 * _scale, position.y + 4.0 * _scale),
		label, int(round(10.0 * _scale)), color
	)


func _to_screen(flat: Vector2, centre: Vector2, world_centre: Vector2, draw_scale: float) -> Vector2:
	var offset: Vector2 = (flat - world_centre) * draw_scale
	return Vector2(centre.x + offset.x, centre.y - offset.y)


func _orbit_extent(bounds_min: Vector2, bounds_max: Vector2) -> float:
	var span: Vector2 = bounds_max - bounds_min
	return maxf(span.x, span.y) * 0.5


# --- Input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var key: int = key_event.physical_keycode
			if key == KEY_M or key == KEY_ESCAPE:
				close()
				close_requested.emit()
				get_viewport().set_input_as_handled()
			elif key == KEY_EQUAL or key == KEY_KP_ADD:
				_zoom_by(1.35)
				get_viewport().set_input_as_handled()
			elif key == KEY_MINUS or key == KEY_KP_SUBTRACT:
				_zoom_by(1.0 / 1.35)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touches[touch.index] = touch.position
			_touch_start[touch.index] = touch.position
			_touch_moved[touch.index] = false
			if _touches.size() >= 2:
				_multi_touch = true
				_pinch_distance = 0.0
		else:
			var moved: bool = bool(_touch_moved.get(touch.index, false))
			_touches.erase(touch.index)
			_touch_start.erase(touch.index)
			_touch_moved.erase(touch.index)
			if not moved and not _multi_touch:
				_handle_press(touch.position)
			if _touches.size() < 2:
				_pinch_distance = 0.0
			if _touches.is_empty():
				_multi_touch = false
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _touches.has(drag.index):
			return
		_touches[drag.index] = drag.position
		var start: Vector2 = _touch_start.get(drag.index, drag.position)
		if start.distance_to(drag.position) > TAP_SLOP:
			_touch_moved[drag.index] = true
		if _touches.size() >= 2:
			_pinch()
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP and mouse.pressed:
			_zoom_by(1.15)
			get_viewport().set_input_as_handled()
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse.pressed:
			_zoom_by(1.0 / 1.15)
			get_viewport().set_input_as_handled()
		elif mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed:
			_handle_press(mouse.position)
			get_viewport().set_input_as_handled()


## Two-finger pinch changes the plot scale, the same gesture as the flight camera.
func _pinch() -> void:
	var points: Array[Vector2] = []
	for key in _touches:
		points.append(_touches[key] as Vector2)
	if points.size() < 2:
		return
	var spacing: float = points[0].distance_to(points[1])
	if _pinch_distance > 1.0 and spacing > 1.0:
		_zoom_by(clampf(spacing / _pinch_distance, 0.6, 1.7))
	_pinch_distance = spacing


func _zoom_by(factor: float) -> void:
	_zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	queue_redraw()


func _handle_press(position: Vector2) -> void:
	if _zoom_out_rect.has_point(position):
		_zoom_by(1.0 / 1.3)
		return
	if _zoom_in_rect.has_point(position):
		_zoom_by(1.3)
		return
	if _zoom_fit_rect.has_point(position):
		_zoom = 1.0
		queue_redraw()
		return
	for i in _target_rects.size():
		if _target_rects[i].has_point(position):
			if i < _target_bodies.size() and vessel != null:
				vessel.set_target(_target_bodies[i])
				queue_redraw()
			return
	if _close_rect.has_point(position) or not _panel.has_point(position):
		close()
		close_requested.emit()
		return
	# A tap on a body's dot in the plot is the same selection.
	if _plot.has_point(position) and vessel != null and vessel.system != null:
		var best: PlanetData = null
		var best_distance: float = 44.0 * _scale
		for body in _candidate_bodies():
			var offset: Vector3 = vessel.system.relative_position(vessel.planet, body, vessel.system.time_s)
			var flat := Vector2(offset.dot(_plot_p_axis), offset.dot(_plot_q_axis))
			var screen: Vector2 = _to_screen(flat, _plot_centre, _plot_world_centre, _plot_draw_scale)
			var distance: float = screen.distance_to(position)
			if distance < best_distance:
				best_distance = distance
				best = body
		if best != null:
			vessel.set_target(best)
			queue_redraw()


# --- Text helpers -----------------------------------------------------------

func _fmt_zoom(value: float) -> String:
	if value >= 1.0:
		return "%.1fx" % value
	return "%.2fx" % value


func _text(position: Vector2, message: String, font_size: int, color: Color) -> void:
	draw_string(_font, position, message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _text_right(right_x: float, baseline_y: float, message: String, font_size: int, color: Color) -> void:
	var width: float = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, Vector2(right_x - width, baseline_y), message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _center_text(message: String, rect: Rect2, color: Color, font_size: int) -> void:
	var size_px: int = int(round(float(font_size) * _scale))
	var width: float = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
	_text(
		Vector2(rect.get_center().x - width * 0.5, rect.get_center().y + float(size_px) * 0.35),
		message, size_px, color
	)


func _row(
	left: float,
	right: float,
	baseline_y: float,
	label: String,
	value: String,
	value_color: Color,
	label_size: int,
	value_size: int
) -> void:
	_text(Vector2(left, baseline_y), label, label_size, TEXT_DIM)
	_text_right(right, baseline_y, value, value_size, value_color)


func _fmt_km(meters: float) -> String:
	var km: float = meters / 1000.0
	if km >= 1000000.0:
		return "%.2fM" % (km / 1000000.0)
	if km >= 10000.0:
		return "%.0f" % km
	if km >= 100.0:
		return "%.0f" % km
	return "%.1f" % km


func _fmt_distance(meters: float) -> String:
	if not is_finite(meters):
		return "---"
	var magnitude: float = absf(meters)
	if magnitude < 1000.0:
		return "%d m" % int(round(magnitude))
	if magnitude < 100000.0:
		return "%.1f km" % (magnitude / 1000.0)
	if magnitude < 10000000.0:
		return "%.0f km" % (magnitude / 1000.0)
	if magnitude < 1.0e9:
		return "%.1f Mm" % (magnitude / 1000000.0)
	return "%.1f Gm" % (magnitude / 1000000000.0)


func _fmt_altitude(meters: float) -> String:
	if meters < 0.0:
		return "IMPACT"
	return _fmt_distance(meters)


func _fmt_speed(mps: float) -> String:
	var magnitude: float = absf(mps)
	if magnitude < 1000.0:
		return "%.0f m/s" % magnitude
	return "%.2f km/s" % (magnitude / 1000.0)


func _fmt_clock(seconds: float) -> String:
	var total: int = int(maxf(seconds, 0.0))
	var days: int = int(total / 86400.0)
	var hours: int = int(total % 86400 / 3600.0)
	var minutes: int = int(total % 3600 / 60.0)
	if days > 0:
		return "%dd %02d:%02d" % [days, hours, minutes]
	return "%02d:%02d" % [hours, minutes]
