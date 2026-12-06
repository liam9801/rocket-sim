class_name FlightHUD
extends Control
## iPad / desktop flight HUD, drawn entirely in code so it scales to any screen
## and handles multi-touch reliably.
##
## Layout: telemetry top-left, vehicle status top-right, pitch/yaw joystick
## bottom-left, vertical throttle + STAGE button bottom-right.

## Raised when SNAP is tapped; the flight scene writes the screenshot and report.
signal debug_capture_requested

## Neutral charcoal panels, white type and one hot orange highlight: the same
## quiet, high-contrast HUD language the game that inspired this screen uses.
const PANEL_BG := Color(0.055, 0.06, 0.07, 0.80)
const PANEL_BG_SOFT := Color(0.08, 0.085, 0.10, 0.62)
const PANEL_EDGE := Color(1.0, 1.0, 1.0, 0.12)
const TEXT_MAIN := Color(0.96, 0.97, 0.98, 1.0)
const TEXT_DIM := Color(0.62, 0.65, 0.69, 1.0)
const ACCENT := Color(0.94, 0.96, 1.0, 1.0)
const HOT := Color(1.0, 0.58, 0.18, 1.0)
const AMBER := Color(1.0, 0.72, 0.30, 1.0)
const DANGER := Color(1.0, 0.38, 0.36, 1.0)
const GOOD := Color(0.45, 0.94, 0.62, 1.0)
## Fraction of the joystick travel that is ignored, so a resting thumb is neutral.
const JOY_DEADZONE := 0.12
## Shown in the corner of the screen and burned into every debug snapshot, so a
## stale build can be told apart from a broken one without opening any files.
const BUILD_TAG := "BUILD FLAT PARTS / 06 DEC 2026"

var vessel: FlightController
var staging: StagingController

var _font: Font
var _scale: float = 1.0
var _style_scale: float = -1.0

var _panel_style: StyleBoxFlat
var _panel_soft_style: StyleBoxFlat
var _button_style: StyleBoxFlat
var _button_locked_style: StyleBoxFlat
var _restart_style: StyleBoxFlat
var _track_style: StyleBoxFlat
var _fill_style: StyleBoxFlat

# Layout (recomputed on resize).
var _telemetry_rect: Rect2
var _status_rect: Rect2
var _lock_rect: Rect2
var _stage_rect: Rect2
var _pause_button: Rect2
var _resume_button: Rect2
var _restart_button: Rect2
var _throttle_rect: Rect2
var _throttle_hit: Rect2
var _joy_center: Vector2 = Vector2.ZERO
var _joy_radius: float = 100.0
var _joy_hit: Rect2
var _assist_rects: Array[Rect2] = []
var _guidance_rect: Rect2

# Touch state.
var _finger_roles: Dictionary = {}
var _joy_touch: int = -99
var _throttle_touch: int = -99
var _joy_vector: Vector2 = Vector2.ZERO
var _throttle: float = 0.0
var _flash_timer: float = 0.0
var _flash_text: String = ""
var _flash_color: Color = ACCENT
var _paused: bool = false
## True once the overheat warning has been shown for this heating event.
var _heat_warning: bool = false

## Orbital map overlay, owned by the flight scene.
var map_view: MapView
## Chase camera, read-only here, used by the pause menu readout.
var chase_camera: ChaseCamera
var _map_button: Rect2
var _snap_button: Rect2
var _gear_rect: Rect2
var _warp_rects: Array[Rect2] = []


func _ready() -> void:
	_font = ThemeDB.fallback_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	# The HUD keeps drawing and reading input while the tree is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process_input(true)
	_build_styles()
	_layout()


## Connects the HUD to the vehicle and its staging controller.
func bind(flight_controller: FlightController, staging_controller: StagingController) -> void:
	vessel = flight_controller
	staging = staging_controller
	if vessel != null:
		vessel.warp_changed.connect(_on_warp_changed)
		vessel.warp_refused.connect(_on_warp_refused)
		vessel.warp_dropped.connect(_on_warp_dropped)
		vessel.soi_changed.connect(_on_soi_changed)
		vessel.touchdown.connect(_on_landed)
		vessel.crashed.connect(_on_crashed)
		vessel.gear_changed.connect(_on_gear_changed)
		vessel.target_changed.connect(_on_target_changed)
	if map_view != null:
		map_view.bind(vessel)
		if not map_view.close_requested.is_connected(_on_map_closed):
			map_view.close_requested.connect(_on_map_closed)
	if staging != null:
		if not staging.staged.is_connected(_on_staged):
			staging.staged.connect(_on_staged)
		if not staging.stage_denied.is_connected(_on_stage_denied):
			staging.stage_denied.connect(_on_stage_denied)
		if not staging.stage_warning.is_connected(_on_stage_warning):
			staging.stage_warning.connect(_on_stage_warning)


func _on_staged(from_stage: int, to_stage: int) -> void:
	_flash("STAGE SEPARATION - STAGE %d IGNITION" % (to_stage + 1), ACCENT)
	_flash_timer = 2.2


func _on_stage_denied(reason: String) -> void:
	_flash(reason, DANGER)


func _on_stage_warning(message: String) -> void:
	_flash(message, AMBER)


func _on_warp_changed(value: int) -> void:
	if value > 1:
		_flash("TIME WARP %s" % TimeWarp.label(value), ACCENT)


func _on_warp_refused(reason: String) -> void:
	_flash(reason, DANGER)


func _on_warp_dropped(reason: String) -> void:
	_flash(reason, AMBER)


func _on_soi_changed(body_name: String) -> void:
	_flash("SPHERE OF INFLUENCE: %s" % body_name.to_upper(), ACCENT)


func _on_landed(body_name: String, impact_speed_mps: float) -> void:
	_flash("TOUCHDOWN ON %s - %.1f M/S" % [body_name.to_upper(), impact_speed_mps], GOOD)
	_flash_timer = 6.0


func _on_crashed(body_name: String, impact_speed_mps: float) -> void:
	var reason: String = ""
	if vessel != null and not vessel.loss_reason.is_empty():
		reason = "  -  " + vessel.loss_reason
	_flash("LOSS OF VEHICLE ON %s - %.0f M/S%s" % [body_name.to_upper(), impact_speed_mps, reason], DANGER)
	_flash_timer = 8.0


func _on_target_changed(body_name: String) -> void:
	if body_name.is_empty():
		_flash("DESTINATION CLEARED", TEXT_DIM)
	else:
		_flash("DESTINATION SET: %s" % body_name.to_upper(), GOOD)


func _on_gear_changed(deployed: bool) -> void:
	_flash("LANDING GEAR %s" % ("DEPLOYED" if deployed else "STOWED"), GOOD if deployed else TEXT_DIM)


func _on_map_closed() -> void:
	queue_redraw()


## Opens or closes the orbital map, releasing the flight controls while it is up.
func _toggle_map() -> void:
	if map_view == null:
		_flash("MAP VIEW UNAVAILABLE", DANGER)
		return
	map_view.toggle_open()
	_joy_vector = Vector2.ZERO
	_joy_touch = -99
	_finger_roles.clear()
	if vessel != null:
		vessel.touch_pitch = 0.0
		vessel.touch_yaw = 0.0
	queue_redraw()


## Shows a one-off status line, used to confirm the debug snapshot was written.
func flash_message(message: String, good: bool = true) -> void:
	_flash(message, GOOD if good else DANGER)


func _flash(message: String, color: Color) -> void:
	_flash_text = message
	_flash_color = color
	_flash_timer = 1.6


func _process(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer = maxf(_flash_timer - delta, 0.0)
	if vessel == null:
		queue_redraw()
		return
	if not _paused:
		# Warn once when the skin starts to fail, then re-arm after it cools.
		var hull_c: float = vessel.get_hull_temperature_c()
		if hull_c > 1200.0 and not _heat_warning and not vessel.destroyed and not vessel.landed:
			_heat_warning = true
			_flash("AERODYNAMIC HEATING - %.0f C" % hull_c, DANGER)
			_flash_timer = 3.0
		elif hull_c < 700.0:
			_heat_warning = false
		# Push joystick input into the vehicle.
		vessel.touch_pitch = -_joy_vector.y
		vessel.touch_yaw = _joy_vector.x
		if _throttle_touch == -99:
			# Follow keyboard throttle changes when no finger is on the slider.
			_throttle = vessel.throttle_command
		else:
			vessel.throttle_command = _throttle
	queue_redraw()


# --- Layout ----------------------------------------------------------------

func _layout() -> void:
	if size.x < 100.0 or size.y < 100.0:
		return
	_scale = clampf(minf(size.x / 1280.0, size.y / 800.0), 0.55, 2.2)
	if absf(_scale - _style_scale) > 0.001:
		_build_styles()

	var margin: float = 22.0 * _scale
	# Extra bottom inset keeps the touch controls clear of the iOS home indicator.
	var bottom_margin: float = 46.0 * _scale

	_telemetry_rect = Rect2(
		Vector2(margin, margin),
		Vector2(336.0 * _scale, 316.0 * _scale)
	)
	_status_rect = Rect2(
		Vector2(size.x - margin - 336.0 * _scale, margin),
		Vector2(336.0 * _scale, 150.0 * _scale)
	)

	_joy_radius = 112.0 * _scale
	_joy_center = Vector2(margin + _joy_radius, size.y - bottom_margin - _joy_radius)
	var joy_grab: float = _joy_radius + 34.0 * _scale
	_joy_hit = Rect2(
		_joy_center - Vector2(joy_grab, joy_grab),
		Vector2(joy_grab * 2.0, joy_grab * 2.0)
	)

	# Assist buttons sit in thumb reach directly above the joystick, so a player
	# can start the gravity turn without letting go of the stick.
	_assist_rects.clear()
	var assist_size := Vector2(106.0 * _scale, 46.0 * _scale)
	var assist_y: float = _joy_center.y - _joy_radius - 60.0 * _scale
	for i in 3:
		_assist_rects.append(Rect2(
			Vector2(margin + float(i) * (assist_size.x + 8.0 * _scale), assist_y),
			assist_size
		))

	# The director lives in the right-hand column, under the status panel and the
	# flash banner, so it never covers the vehicle in the middle of the view. It
	# carries a destination line as well as the next action.
	_guidance_rect = Rect2(
		Vector2(_status_rect.position.x, _status_rect.end.y + 62.0 * _scale),
		Vector2(_status_rect.size.x, 92.0 * _scale)
	)

	var throttle_size := Vector2(92.0 * _scale, 272.0 * _scale)
	_throttle_rect = Rect2(
		Vector2(size.x - margin - throttle_size.x, size.y - bottom_margin - throttle_size.y),
		throttle_size
	)

	var stage_size := Vector2(212.0 * _scale, 86.0 * _scale)
	_stage_rect = Rect2(
		Vector2(_throttle_rect.position.x - stage_size.x - 16.0 * _scale, size.y - bottom_margin - stage_size.y),
		stage_size
	)

	# Grab zone is wider than the slider, but must stop short of the STAGE
	# button or a tap on its right edge would move the throttle instead.
	_throttle_hit = _throttle_rect.grow(28.0 * _scale)
	_throttle_hit.position.x = maxf(_throttle_hit.position.x, _stage_rect.end.x + 2.0 * _scale)

	_lock_rect = Rect2(
		Vector2(_status_rect.position.x + 18.0 * _scale, _status_rect.position.y + 104.0 * _scale),
		Vector2(176.0 * _scale, 34.0 * _scale)
	)

	_pause_button = Rect2(
		Vector2(size.x * 0.5 - 26.0 * _scale, margin),
		Vector2(52.0 * _scale, 52.0 * _scale)
	)

	var overlay_origin: Vector2 = (size - Vector2(440.0, 292.0) * _scale) * 0.5
	_resume_button = Rect2(overlay_origin + Vector2(40.0, 138.0) * _scale, Vector2(360.0, 56.0) * _scale)
	_restart_button = Rect2(overlay_origin + Vector2(40.0, 210.0) * _scale, Vector2(360.0, 56.0) * _scale)

	_map_button = Rect2(
		Vector2(_pause_button.end.x + 12.0 * _scale, _pause_button.position.y),
		Vector2(104.0 * _scale, 52.0 * _scale)
	)

	# Debug snapshot: saves a PNG of the frame plus a text report, so what the
	# game is actually drawing can be inspected on the iPad without a console.
	_snap_button = Rect2(
		Vector2(_map_button.end.x + 8.0 * _scale, _map_button.position.y),
		Vector2(88.0 * _scale, 52.0 * _scale)
	)

	# Landing gear sits directly above the STAGE button, inside thumb reach.
	_gear_rect = Rect2(
		Vector2(_stage_rect.position.x, _stage_rect.position.y - 52.0 * _scale),
		Vector2(_stage_rect.size.x, 44.0 * _scale)
	)

	# Time warp ladder along the bottom centre, clear of the joystick and STAGE.
	# The ladder is seven steps long, so the chips are sized to the gap that is
	# actually free instead of a fixed width that would run under STAGE.
	var chip_height: float = 50.0 * _scale
	var chip_gap: float = 8.0 * _scale
	var step_count: int = TimeWarp.STEPS.size()
	var free_left: float = _joy_hit.end.x + 18.0 * _scale
	var free_right: float = _stage_rect.position.x - 18.0 * _scale
	var free_width: float = maxf(free_right - free_left, 320.0 * _scale)
	var chip_width: float = minf(96.0 * _scale, (free_width - chip_gap * float(step_count - 1)) / float(step_count))
	var row_width: float = chip_width * float(step_count) + chip_gap * float(step_count - 1)
	var row_start: float = size.x * 0.5 - row_width * 0.5
	var row_y: float = size.y - bottom_margin - chip_height - 8.0 * _scale
	_warp_rects.clear()
	for i in step_count:
		_warp_rects.append(Rect2(
			Vector2(row_start + float(i) * (chip_width + chip_gap), row_y),
			Vector2(chip_width, chip_height)
		))


func _build_styles() -> void:
	_style_scale = _scale
	var radius: int = int(round(14.0 * _scale))

	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = PANEL_BG
	_panel_style.border_color = PANEL_EDGE
	_panel_style.set_border_width_all(1)
	_panel_style.set_corner_radius_all(radius)

	_panel_soft_style = StyleBoxFlat.new()
	_panel_soft_style.bg_color = PANEL_BG_SOFT
	_panel_soft_style.border_color = Color(1.0, 1.0, 1.0, 0.08)
	_panel_soft_style.set_border_width_all(1)
	_panel_soft_style.set_corner_radius_all(radius)

	_button_style = StyleBoxFlat.new()
	_button_style.bg_color = Color(0.17, 0.18, 0.21, 0.94)
	_button_style.border_color = HOT
	_button_style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	_button_style.set_corner_radius_all(radius)

	_button_locked_style = StyleBoxFlat.new()
	_button_locked_style.bg_color = Color(0.16, 0.16, 0.18, 0.9)
	_button_locked_style.border_color = Color(0.45, 0.47, 0.5, 0.9)
	_button_locked_style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	_button_locked_style.set_corner_radius_all(radius)

	_restart_style = StyleBoxFlat.new()
	_restart_style.bg_color = Color(0.20, 0.14, 0.06, 0.95)
	_restart_style.border_color = AMBER
	_restart_style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	_restart_style.set_corner_radius_all(radius)

	_track_style = StyleBoxFlat.new()
	_track_style.bg_color = Color(0.08, 0.085, 0.10, 0.9)
	_track_style.border_color = Color(1.0, 1.0, 1.0, 0.18)
	_track_style.set_border_width_all(1)
	_track_style.set_corner_radius_all(int(round(18.0 * _scale)))

	_fill_style = StyleBoxFlat.new()
	_fill_style.bg_color = Color(HOT.r, HOT.g, HOT.b, 0.72)
	_fill_style.set_corner_radius_all(int(round(16.0 * _scale)))


# --- Drawing ---------------------------------------------------------------

func _draw() -> void:
	_layout()
	_draw_telemetry()
	_draw_status()
	_draw_pause_button()
	_draw_joystick()
	_draw_throttle()
	_draw_stage_button()
	_draw_gear_button()
	_draw_warp_bar()
	_draw_map_button()
	_draw_snap_button()
	_draw_assists()
	_draw_guidance()
	_draw_banner()
	_draw_footer()
	_draw_build_tag()
	if _paused:
		_draw_pause_overlay()


func _draw_telemetry() -> void:
	draw_style_box(_panel_style, _telemetry_rect)
	var pad: float = 18.0 * _scale
	var left: float = _telemetry_rect.position.x + pad
	var right: float = _telemetry_rect.end.x - pad
	var y: float = _telemetry_rect.position.y + pad + 14.0 * _scale

	var header: String = "FLIGHT TELEMETRY"
	if vessel != null:
		header = "TELEMETRY  %s" % vessel.get_body_name().to_upper()
	_text(Vector2(left, y), header, int(round(13.0 * _scale)), ACCENT)
	y += 26.0 * _scale

	if vessel == null:
		_text(Vector2(left, y), "NO VEHICLE", int(round(16.0 * _scale)), TEXT_DIM)
		return

	var altitude: float = vessel.get_altitude_m()
	var orbit: Dictionary = vessel.get_orbit_elements()
	var row: float = 27.0 * _scale
	var label_size: int = int(round(13.0 * _scale))
	var value_size: int = int(round(19.0 * _scale))

	_row(left, right, y, "ALTITUDE", _fmt_distance(altitude), TEXT_MAIN, label_size, value_size)
	y += row
	_row(left, right, y, "SURFACE SPEED", _fmt_speed(vessel.get_surface_speed()), TEXT_MAIN, label_size, value_size)
	y += row
	_row(left, right, y, "ORBITAL SPEED", _fmt_speed(vessel.get_orbital_speed()), TEXT_DIM, label_size, value_size)
	y += row
	var twr: float = vessel.get_twr()
	var twr_color: Color = GOOD if twr >= 1.0 else AMBER
	_row(left, right, y, "TWR", "%.2f" % twr, twr_color, label_size, value_size)
	y += row
	var hull_c: float = vessel.get_hull_temperature_c()
	var hull_color: Color = TEXT_DIM
	if hull_c > 400.0:
		hull_color = AMBER
	if hull_c > 1200.0:
		hull_color = DANGER
	_row(left, right, y, "HULL TEMP", "%.0f C" % hull_c, hull_color, label_size, int(round(16.0 * _scale)))
	y += row
	var q_pa: float = vessel.get_dynamic_pressure_pa()
	var q_color: Color = TEXT_DIM
	if q_pa > 35000.0:
		q_color = AMBER
	if q_pa > 70000.0:
		q_color = DANGER
	_row(left, right, y, "DYN PRESS", "%.1f kPa" % (q_pa / 1000.0), q_color, label_size, int(round(16.0 * _scale)))
	y += row
	var fuel: float = vessel.get_fuel_fraction()
	var fuel_color: Color = TEXT_MAIN
	if fuel < 0.25:
		fuel_color = AMBER
	if fuel < 0.08:
		fuel_color = DANGER
	_row(left, right, y, "PROPELLANT", "%d%%" % int(round(fuel * 100.0)), fuel_color, label_size, value_size)
	y += row
	_row(left, right, y, "APOAPSIS", _fmt_apsis(float(orbit["apoapsis_m"])), TEXT_DIM, label_size, int(round(16.0 * _scale)))
	y += row * 0.85
	_row(left, right, y, "PERIAPSIS", _fmt_apsis(float(orbit["periapsis_m"])), TEXT_DIM, label_size, int(round(16.0 * _scale)))


func _draw_status() -> void:
	draw_style_box(_panel_style, _status_rect)
	var pad: float = 18.0 * _scale
	var left: float = _status_rect.position.x + pad
	var right: float = _status_rect.end.x - pad
	var top: float = _status_rect.position.y + pad + 12.0 * _scale

	var clock_seconds: float = vessel.mission_time if vessel != null else 0.0
	_text(Vector2(left, top), "VEHICLE STATUS", int(round(13.0 * _scale)), ACCENT)
	_text_right(right, top, "T+ %s" % _fmt_clock(clock_seconds), int(round(13.0 * _scale)), TEXT_DIM)

	# Stage pips.
	var pip_y: float = _status_rect.position.y + 46.0 * _scale
	if vessel != null:
		var pip_width: float = (right - left) / float(maxi(vessel.stages.size(), 1))
		for i in vessel.stages.size():
			var pip_rect := Rect2(
				Vector2(left + pip_width * float(i), pip_y),
				Vector2(pip_width - 8.0 * _scale, 34.0 * _scale)
			)
			var stage_color: Color = Color(0.16, 0.22, 0.30, 0.9)
			var border: Color = Color(0.4, 0.5, 0.6, 0.35)
			var text_color: Color = TEXT_DIM
			if i == vessel.active_stage:
				stage_color = Color(0.12, 0.36, 0.52, 0.95)
				border = ACCENT
				text_color = TEXT_MAIN
			elif i < vessel.active_stage:
				stage_color = Color(0.10, 0.14, 0.18, 0.8)
				border = Color(0.35, 0.4, 0.45, 0.25)
				text_color = Color(0.40, 0.46, 0.52, 1.0)
			var style := StyleBoxFlat.new()
			style.bg_color = stage_color
			style.border_color = border
			style.set_border_width_all(1)
			style.set_corner_radius_all(int(round(8.0 * _scale)))
			draw_style_box(style, pip_rect)
			var label: String = "S%d" % (i + 1)
			if i < vessel.active_stage:
				label = "S%d X" % (i + 1)
			var text_size: int = int(round(13.0 * _scale))
			var text_width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, text_size).x
			_text(
				Vector2(pip_rect.position.x + pip_rect.size.x * 0.5 - text_width * 0.5, pip_rect.position.y + 22.0 * _scale),
				label, text_size, text_color
			)

	# Safety toggle.
	var locked: bool = staging == null or staging.safety_locked
	var label_size: int = int(round(13.0 * _scale))
	_text(
		Vector2(_lock_rect.position.x, _lock_rect.position.y + 22.0 * _scale),
		"SAFETY LOCK", label_size,
		AMBER if locked else GOOD
	)
	var switch_rect := Rect2(
		Vector2(_lock_rect.end.x - 58.0 * _scale, _lock_rect.position.y + 3.0 * _scale),
		Vector2(58.0 * _scale, 26.0 * _scale)
	)
	var switch_style := StyleBoxFlat.new()
	switch_style.bg_color = Color(0.34, 0.26, 0.10, 0.95) if locked else Color(0.10, 0.32, 0.20, 0.95)
	switch_style.border_color = AMBER if locked else GOOD
	switch_style.set_border_width_all(1)
	switch_style.set_corner_radius_all(int(round(13.0 * _scale)))
	draw_style_box(switch_style, switch_rect)
	var knob_radius: float = 9.0 * _scale
	var knob_x: float = switch_rect.position.x + (14.0 * _scale if locked else switch_rect.size.x - 14.0 * _scale)
	draw_circle(Vector2(knob_x, switch_rect.position.y + switch_rect.size.y * 0.5), knob_radius, TEXT_MAIN)


func _draw_joystick() -> void:
	draw_circle(_joy_center, _joy_radius, Color(0.05, 0.055, 0.065, 0.55))
	draw_arc(_joy_center, _joy_radius, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.26), 2.0, true)
	draw_arc(_joy_center, _joy_radius * 0.55, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.12), 1.5, true)
	draw_line(_joy_center - Vector2(_joy_radius * 0.75, 0.0), _joy_center + Vector2(_joy_radius * 0.75, 0.0), Color(1, 1, 1, 0.10), 1.0)
	draw_line(_joy_center - Vector2(0.0, _joy_radius * 0.75), _joy_center + Vector2(0.0, _joy_radius * 0.75), Color(1, 1, 1, 0.10), 1.0)

	var knob := _joy_center + _joy_vector * _joy_radius * 0.72
	draw_circle(knob, 34.0 * _scale, Color(0.22, 0.23, 0.26, 0.95))
	draw_arc(knob, 34.0 * _scale, 0.0, TAU, 48, HOT, 2.0, true)
	_text(
		_joy_center - Vector2(0.0, _joy_radius + 14.0 * _scale),
		"PITCH / YAW",
		int(round(11.0 * _scale)),
		TEXT_DIM
	)


func _draw_throttle() -> void:
	draw_style_box(_track_style, _throttle_rect)
	var value: float = _throttle
	var inner := _throttle_rect.grow(-6.0 * _scale)
	var fill_height: float = inner.size.y * clampf(value, 0.0, 1.0)
	if fill_height > 1.0:
		var fill_rect := Rect2(
			Vector2(inner.position.x, inner.end.y - fill_height),
			Vector2(inner.size.x, fill_height)
		)
		draw_style_box(_fill_style, fill_rect)

	# Tick marks at 25% intervals.
	for i in 5:
		var t: float = float(i) / 4.0
		var y: float = inner.end.y - inner.size.y * t
		var tick_width: float = 14.0 * _scale if i % 2 == 0 else 8.0 * _scale
		draw_line(
			Vector2(inner.position.x + 6.0 * _scale, y),
			Vector2(inner.position.x + 6.0 * _scale + tick_width, y),
			Color(1, 1, 1, 0.28),
			1.0
		)

	# Thumb.
	var thumb_y: float = inner.end.y - inner.size.y * clampf(value, 0.0, 1.0)
	var thumb_rect := Rect2(
		Vector2(_throttle_rect.position.x + 4.0 * _scale, thumb_y - 7.0 * _scale),
		Vector2(_throttle_rect.size.x - 8.0 * _scale, 14.0 * _scale)
	)
	var thumb_style := StyleBoxFlat.new()
	thumb_style.bg_color = Color(0.70, 0.90, 1.0, 0.95)
	thumb_style.set_corner_radius_all(int(round(6.0 * _scale)))
	draw_style_box(thumb_style, thumb_rect)

	_text(
		Vector2(_throttle_rect.position.x, _throttle_rect.position.y - 46.0 * _scale),
		"THROTTLE",
		int(round(12.0 * _scale)),
		ACCENT
	)
	var percent: String = "%d%%" % int(round(value * 100.0))
	var percent_size: int = int(round(22.0 * _scale))
	var percent_width: float = _font.get_string_size(percent, HORIZONTAL_ALIGNMENT_LEFT, -1, percent_size).x
	_text(
		Vector2(_throttle_rect.position.x + _throttle_rect.size.x * 0.5 - percent_width * 0.5, _throttle_rect.position.y - 14.0 * _scale),
		percent,
		percent_size,
		TEXT_MAIN
	)


func _draw_stage_button() -> void:
	var locked: bool = staging == null or staging.safety_locked
	var style: StyleBoxFlat = _button_locked_style if locked else _button_style
	draw_style_box(style, _stage_rect)

	var center_y: float = _stage_rect.position.y + _stage_rect.size.y * 0.5
	var title_size: int = int(round(24.0 * _scale))
	var subtitle_size: int = int(round(11.0 * _scale))
	var title: String = "STAGE"
	var subtitle: String = "SAFETY LOCKED"
	var title_color: Color = Color(0.62, 0.65, 0.68, 1.0) if locked else TEXT_MAIN
	var subtitle_color: Color = AMBER if locked else GOOD
	if vessel != null and vessel.active_stage + 1 >= vessel.stages.size():
		subtitle = "FINAL STAGE"
		subtitle_color = TEXT_DIM

	var title_width: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	_text(
		Vector2(_stage_rect.position.x + _stage_rect.size.x * 0.5 - title_width * 0.5, center_y - 4.0 * _scale),
		title, title_size, title_color
	)
	var subtitle_width: float = _font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x
	_text(
		Vector2(_stage_rect.position.x + _stage_rect.size.x * 0.5 - subtitle_width * 0.5, center_y + 20.0 * _scale),
		subtitle, subtitle_size, subtitle_color
	)


func _draw_gear_button() -> void:
	var deployed: bool = vessel != null and vessel.gear_deployed
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.30, 0.22, 0.95) if deployed else Color(0.07, 0.11, 0.16, 0.9)
	style.border_color = GOOD if deployed else Color(0.42, 0.76, 1.0, 0.28)
	style.set_border_width_all(int(maxf(1.0, 2.0 * _scale)))
	style.set_corner_radius_all(int(round(12.0 * _scale)))
	draw_style_box(style, _gear_rect)

	var title: String = "GEAR DOWN" if deployed else "GEAR UP"
	var subtitle: String = "6.0 m/s LIMIT" if deployed else "1.5 m/s LIMIT"
	var center_y: float = _gear_rect.position.y + _gear_rect.size.y * 0.5
	var title_size: int = int(round(15.0 * _scale))
	var subtitle_size: int = int(round(9.0 * _scale))
	var title_width: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	_text(
		Vector2(_gear_rect.position.x + _gear_rect.size.x * 0.5 - title_width * 0.5, center_y - 1.0 * _scale),
		title, title_size,
		GOOD if deployed else TEXT_DIM
	)
	var subtitle_width: float = _font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x
	_text(
		Vector2(_gear_rect.position.x + _gear_rect.size.x * 0.5 - subtitle_width * 0.5, center_y + 15.0 * _scale),
		subtitle, subtitle_size, Color(0.55, 0.68, 0.80, 0.85)
	)


func _draw_warp_bar() -> void:
	if _warp_rects.is_empty():
		return
	var active: int = vessel.time_warp if vessel != null else 1
	for i in _warp_rects.size():
		var rect: Rect2 = _warp_rects[i]
		var step: int = TimeWarp.STEPS[i]
		var is_active: bool = step == active
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.19, 0.20, 0.23, 0.96) if is_active else Color(0.07, 0.075, 0.085, 0.82)
		style.border_color = HOT if is_active else Color(1.0, 1.0, 1.0, 0.14)
		style.set_border_width_all(int(maxf(1.0, (2.0 if is_active else 1.0) * _scale)))
		style.set_corner_radius_all(int(round(10.0 * _scale)))
		draw_style_box(style, rect)
		var label: String = TimeWarp.label(step)
		var font_size: int = int(round(16.0 * _scale))
		var width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		_text(
			Vector2(rect.position.x + rect.size.x * 0.5 - width * 0.5, rect.position.y + rect.size.y * 0.5 + 5.0 * _scale),
			label, font_size, TEXT_MAIN if is_active else Color(0.68, 0.78, 0.88, 1.0)
		)

	var title: String = "TIME WARP"
	var title_size: int = int(round(10.0 * _scale))
	var title_width: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	var first: Rect2 = _warp_rects[0]
	_text(
		Vector2(first.position.x, first.position.y - 7.0 * _scale),
		title, title_size, Color(0.55, 0.68, 0.80, 0.75)
	)


func _draw_map_button() -> void:
	var open: bool = map_view != null and map_view.is_open()
	draw_style_box(_button_style if open else _panel_soft_style, _map_button)
	var label: String = "MAP"
	var font_size: int = int(round(15.0 * _scale))
	var width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(
		Vector2(_map_button.position.x + _map_button.size.x * 0.5 - width * 0.5, _map_button.get_center().y + 5.0 * _scale),
		label, font_size, TEXT_MAIN
	)


func _draw_snap_button() -> void:
	draw_style_box(_panel_soft_style, _snap_button)
	_centered(_snap_button, "SNAP", int(round(14.0 * _scale)), TEXT_DIM)


func _draw_build_tag() -> void:
	_text(
		Vector2(_telemetry_rect.position.x, size.y - 10.0 * _scale),
		BUILD_TAG, int(round(9.0 * _scale)), Color(0.55, 0.65, 0.75, 0.7)
	)


## Steering assist toggles: prograde, the automatic gravity turn, retrograde.
func _draw_assists() -> void:
	if _assist_rects.is_empty():
		return
	var modes: Array[int] = [FlightController.Assist.PROGRADE, FlightController.Assist.ASCENT, FlightController.Assist.RETROGRADE]
	var labels: Array[String] = ["PROGRADE", "AUTO ORBIT", "RETROGRADE"]
	var active: int = vessel.assist_mode if vessel != null else FlightController.Assist.OFF
	for i in _assist_rects.size():
		var rect: Rect2 = _assist_rects[i]
		var is_active: bool = modes[i] == active
		var style := StyleBoxFlat.new()
		if is_active:
			style.bg_color = Color(0.12, 0.42, 0.30, 0.96)
			style.border_color = GOOD
		else:
			style.bg_color = Color(0.05, 0.09, 0.13, 0.88)
			style.border_color = Color(0.42, 0.76, 1.0, 0.30)
		style.set_border_width_all(int(maxf(1.0, (2.0 if is_active else 1.0) * _scale)))
		style.set_corner_radius_all(int(round(11.0 * _scale)))
		draw_style_box(style, rect)
		_centered(rect, labels[i], int(round(12.0 * _scale)), TEXT_MAIN if is_active else TEXT_DIM)


## Big, one-line flight director: what to do next to reach orbit.
func _draw_guidance() -> void:
	draw_style_box(_panel_style, _guidance_rect)
	var centre_x: float = _guidance_rect.get_center().x
	var header: String = "FLIGHT DIRECTOR"
	var header_size: int = int(round(10.0 * _scale))
	_text(
		Vector2(centre_x - _font.get_string_size(header, HORIZONTAL_ALIGNMENT_LEFT, -1, header_size).x * 0.5, _guidance_rect.position.y + 18.0 * _scale),
		header, header_size, Color(0.55, 0.68, 0.80, 0.9)
	)
	# Destination readout: the one line that tells the player where the target is
	# and how fast the range is closing, right above the next action.
	if vessel != null and vessel.has_target():
		var state: Dictionary = vessel.get_target_state()
		if bool(state.get("valid", false)):
			var target_line: String = _target_line(state)
			var target_size: int = int(round(10.0 * _scale))
			_text(
				Vector2(centre_x - _font.get_string_size(target_line, HORIZONTAL_ALIGNMENT_LEFT, -1, target_size).x * 0.5, _guidance_rect.position.y + 36.0 * _scale),
				target_line, target_size, Color(1.0, 0.82, 0.42, 0.95)
			)

	var action: String = _guidance_action()
	var action_size: int = int(round(18.0 * _scale))
	var action_color: Color = GOOD
	if action.begins_with("TILT") or action.begins_with("BRAKE") or action.begins_with("WINDOW") or action.begins_with("ESCAPE") or action.begins_with("THROTTLE"):
		action_color = AMBER
	if action.begins_with("VEHICLE LOST"):
		action_color = DANGER
	_text(
		Vector2(centre_x - _font.get_string_size(action, HORIZONTAL_ALIGNMENT_LEFT, -1, action_size).x * 0.5, _guidance_rect.position.y + 62.0 * _scale),
		action, action_size, action_color
	)
	var detail: String = ""
	if vessel != null:
		var assist: String = _assist_label(vessel.assist_mode)
		detail = "PITCH %d   PROGRADE %d" % [int(round(vessel.get_pitch_from_vertical_deg())), int(round(vessel.get_prograde_offset_deg()))]
		if not assist.is_empty():
			detail = "%s   STICK CANCELS" % assist
	var detail_size: int = int(round(10.0 * _scale))
	_text(
		Vector2(centre_x - _font.get_string_size(detail, HORIZONTAL_ALIGNMENT_LEFT, -1, detail_size).x * 0.5, _guidance_rect.end.y - 8.0 * _scale),
		detail, detail_size, TEXT_DIM
	)


## Compact range and closing-speed line for the selected destination.
func _target_line(state: Dictionary) -> String:
	var body_name: String = str(state.get("body_name", "")).to_upper()
	var line := "TARGET %s   %s   %s" % [
		body_name,
		_fmt_distance(float(state.get("distance_m", 0.0))),
		("CLOSING " if float(state.get("closing_mps", 0.0)) >= 0.0 else "OPENING ") + _fmt_speed(absf(float(state.get("closing_mps", 0.0)))),
	]
	var encounter: float = float(state.get("encounter_time_s", -1.0))
	if encounter >= 0.0:
		line = "%s   T+ %s" % [line, _fmt_clock(encounter)]
	return line


## What the destination wants next: a transfer burn, a coast, a capture or a
## powered descent. Returns an empty string when there is nothing target-specific
## to say and the normal ascent guidance should speak instead.
func _target_action(state: Dictionary) -> String:
	var body_name: String = str(state.get("body_name", "")).to_upper()
	if bool(state.get("inside_soi", false)) and vessel.target != vessel.planet:
		if vessel.target != null and not vessel.target.landable:
			return "NO SURFACE - ORBIT ONLY"
		var altitude: float = vessel.get_altitude_m()
		var descent: Dictionary = state.get("descent", {})
		var vertical: float = float(descent.get("vertical_mps", 0.0))
		if altitude < 200000.0 and vertical < -0.5:
			if bool(descent.get("brake", false)):
				return "BRAKE NOW - THROTTLE UP"
			return "LAND %s - GEAR DOWN" % body_name if not vessel.gear_deployed else "LAND %s - HOLD RATE" % body_name
		if vessel.get_orbital_speed() > 5.0 and altitude > 50000.0:
			return "RETROGRADE TO CAPTURE"
	var encounter: float = float(state.get("encounter_time_s", -1.0))
	if encounter >= 0.0 and encounter <= 21600.0:
		return "COAST TO %s - T+ %s" % [body_name, _fmt_clock(encounter)]
	var transfer: Dictionary = state.get("transfer", {})
	if bool(transfer.get("valid", false)):
		var dv: String = _fmt_speed(float(transfer.get("delta_v_mps", 0.0))).to_upper()
		if bool(transfer.get("window_open", false)):
			# A moon is reached by burning from the current orbit; another planet
			# needs an escape burn first, then the heliocentric transfer burn.
			var moon_transfer: bool = vessel.target != null and vessel.target.parent_body == vessel.planet
			if moon_transfer or (vessel.planet != null and vessel.planet.is_root_body):
				return "BURN %s %s" % [str(transfer.get("burn", "PROGRADE")), dv]
			return "ESCAPE %s THEN BURN" % str(transfer.get("parent_name", "")).to_upper()
		return "WINDOW IN %s" % _fmt_clock(float(transfer.get("window_s", 0.0)))
	return ""


func _guidance_action() -> String:
	if vessel == null:
		return "---"
	if vessel.destroyed:
		return "VEHICLE LOST"
	if vessel.landed:
		return "LANDED - THROTTLE UP TO LIFT OFF"
	if vessel.has_target():
		var state: Dictionary = vessel.get_target_state()
		var target_action: String = _target_action(state)
		if not target_action.is_empty():
			return target_action
	var altitude: float = vessel.get_altitude_m()
	var orbit: Dictionary = vessel.get_orbit_elements()
	var apoapsis: float = float(orbit.get("apoapsis_m", -1.0))
	var periapsis: float = float(orbit.get("periapsis_m", -1.0))
	if periapsis >= 100000.0:
		return "ORBIT ACHIEVED"
	if vessel.throttle < 0.03:
		if apoapsis >= 120000.0 and altitude < apoapsis - 20000.0:
			return "COAST TO APOAPSIS"
		return "THROTTLE UP"
	var active: RocketStage = vessel.get_active_stage()
	if (
		active != null
		and active.fuel_remaining_kg <= 1.0
		and vessel.active_stage + 1 < vessel.stages.size()
	):
		return "TAP STAGE"
	if vessel.assist_mode == FlightController.Assist.ASCENT:
		if altitude < 900.0:
			return "AUTO ORBIT: LIFT OFF"
		return "AUTO ORBIT: CLIMB"
	if vessel.assist_mode == FlightController.Assist.OFF and altitude < 20000.0:
		return "TAP AUTO ORBIT"
	if altitude < 900.0:
		return "HOLD VERTICAL"
	if apoapsis < 100000.0:
		if vessel.get_pitch_from_vertical_deg() < 6.0:
			return "TILT EAST 45 DEG"
		return "KEEP BURNING"
	return "TILT EAST TO CIRCULARISE"


func _assist_label(mode: int) -> String:
	match mode:
		FlightController.Assist.PROGRADE:
			return "PROGRADE HOLD"
		FlightController.Assist.RETROGRADE:
			return "RETROGRADE HOLD"
		FlightController.Assist.ASCENT:
			return "AUTO ORBIT"
	return ""


## Centres text in a rectangle.
func _centered(rect: Rect2, message: String, font_size: int, color: Color) -> void:
	var width: float = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(
		Vector2(rect.position.x + rect.size.x * 0.5 - width * 0.5, rect.get_center().y + font_size * 0.34),
		message, font_size, color
	)


func _draw_banner() -> void:
	if _flash_timer <= 0.0 or _flash_text.is_empty():
		return
	var banner_size: int = int(round(16.0 * _scale))
	var text_width: float = _font.get_string_size(_flash_text, HORIZONTAL_ALIGNMENT_LEFT, -1, banner_size).x
	var banner_rect := Rect2(
		Vector2(size.x * 0.5 - text_width * 0.5 - 22.0 * _scale, _status_rect.position.y + _status_rect.size.y + 16.0 * _scale),
		Vector2(text_width + 44.0 * _scale, 40.0 * _scale)
	)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.05, 0.08, 0.88)
	style.border_color = Color(_flash_color.r, _flash_color.g, _flash_color.b, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(round(10.0 * _scale)))
	draw_style_box(style, banner_rect)
	_text(
		Vector2(banner_rect.position.x + 22.0 * _scale, banner_rect.position.y + 26.0 * _scale),
		_flash_text, banner_size, _flash_color
	)


func _draw_footer() -> void:
	var hint: String = "W/S pitch  A/D yaw  SHIFT/CTRL throttle  SPACE stage  R AUTO ORBIT  F prograde"
	var hint_size: int = int(round(11.0 * _scale))
	var hint_width: float = _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
	if hint_width > size.x - 40.0 * _scale:
		return
	_text(
		Vector2(size.x * 0.5 - hint_width * 0.5, size.y - 30.0 * _scale),
		hint, hint_size, Color(0.55, 0.65, 0.75, 0.55)
	)


# --- Text helpers ----------------------------------------------------------

func _text(position: Vector2, message: String, font_size: int, color: Color) -> void:
	draw_string(_font, position, message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


func _text_right(right_x: float, baseline_y: float, message: String, font_size: int, color: Color) -> void:
	var text_width: float = _font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_font, Vector2(right_x - text_width, baseline_y), message, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)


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


func _fmt_distance(meters: float) -> String:
	if absf(meters) < 1000.0:
		return "%d m" % int(round(meters))
	if absf(meters) < 100000.0:
		return "%.2f km" % (meters / 1000.0)
	if absf(meters) < 10000000.0:
		return "%.0f km" % (meters / 1000.0)
	if absf(meters) < 1.0e9:
		return "%.1f Mm" % (meters / 1000000.0)
	return "%.1f Gm" % (meters / 1000000000.0)


func _fmt_speed(mps: float) -> String:
	if absf(mps) < 1000.0:
		return "%d m/s" % int(round(mps))
	return "%.2f km/s" % (mps / 1000.0)


func _fmt_apsis(meters: float) -> String:
	if meters < 0.0:
		return "---"
	return _fmt_distance(meters)


func _fmt_clock(seconds: float) -> String:
	var total: int = int(maxf(floor(seconds), 0.0))
	if total >= 86400:
		var days: int = int(total / 86400.0)
		var hours: int = int(total % 86400 / 3600.0)
		var minutes: int = int(total % 3600 / 60.0)
		return "%dd %02d:%02d" % [days, hours, minutes]
	var minutes: int = int(total / 60.0)
	var secs: int = total % 60
	return "%02d:%02d" % [minutes, secs]


# --- Touch / mouse input ---------------------------------------------------

func _input(event: InputEvent) -> void:
	_layout()
	if map_view != null and map_view.is_open():
		# The map owns the screen; it closes itself and the HUD keeps pause.
		if event is InputEventKey:
			var map_key := event as InputEventKey
			if map_key.pressed and not map_key.echo and map_key.physical_keycode == KEY_P:
				_set_paused(not _paused)
				get_viewport().set_input_as_handled()
		return
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.pressed and not key_event.echo:
			var key: int = key_event.physical_keycode
			if key == KEY_ESCAPE or key == KEY_P:
				_set_paused(not _paused)
				get_viewport().set_input_as_handled()
			elif key == KEY_M:
				_toggle_map()
				get_viewport().set_input_as_handled()
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if _paused:
			if touch.pressed:
				_handle_paused_press(touch.position)
			return
		_handle_pointer(touch.index, touch.position, touch.pressed)
	elif event is InputEventScreenDrag:
		if _paused:
			return
		var drag := event as InputEventScreenDrag
		_handle_pointer_move(drag.index, drag.position)
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if _paused:
				if mouse.pressed:
					_handle_paused_press(mouse.position)
				return
			_handle_pointer(-1, mouse.position, mouse.pressed)
	elif event is InputEventMouseMotion:
		if _paused:
			return
		var motion := event as InputEventMouseMotion
		if (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
			_handle_pointer_move(-1, motion.position)


func _handle_pointer(index: int, position: Vector2, pressed: bool) -> void:
	if pressed:
		if _map_button.has_point(position):
			_finger_roles[index] = &"map"
			_toggle_map()
			get_viewport().set_input_as_handled()
			return
		if _snap_button.has_point(position):
			_finger_roles[index] = &"snap"
			debug_capture_requested.emit()
			get_viewport().set_input_as_handled()
			return
		for i in _warp_rects.size():
			if _warp_rects[i].has_point(position):
				_finger_roles[index] = &"warp"
				if vessel != null:
					vessel.set_time_warp(TimeWarp.STEPS[i])
				get_viewport().set_input_as_handled()
				return
		if _gear_rect.has_point(position):
			_finger_roles[index] = &"gear"
			if vessel != null and not vessel.destroyed:
				vessel.toggle_gear()
			get_viewport().set_input_as_handled()
			return
		if _pause_button.has_point(position):
			_finger_roles[index] = &"pause"
			_set_paused(true)
			get_viewport().set_input_as_handled()
			return
		for i in _assist_rects.size():
			if _assist_rects[i].has_point(position):
				_finger_roles[index] = &"assist"
				if vessel != null:
					var modes: Array[int] = [
						FlightController.Assist.PROGRADE,
						FlightController.Assist.ASCENT,
						FlightController.Assist.RETROGRADE,
					]
					vessel.toggle_assist(modes[i])
				get_viewport().set_input_as_handled()
				return
		if _joy_hit.has_point(position) and _joy_touch == -99:
			_joy_touch = index
			_finger_roles[index] = &"joystick"
			_update_joystick(position)
			get_viewport().set_input_as_handled()
		elif _throttle_hit.has_point(position) and _throttle_touch == -99:
			_throttle_touch = index
			_finger_roles[index] = &"throttle"
			_update_throttle(position)
			get_viewport().set_input_as_handled()
		elif _stage_rect.has_point(position):
			_finger_roles[index] = &"stage"
			_press_stage()
			get_viewport().set_input_as_handled()
		elif _lock_rect.grow(12.0 * _scale).has_point(position):
			_finger_roles[index] = &"safety"
			if staging != null:
				staging.toggle_safety()
			get_viewport().set_input_as_handled()
	else:
		var role: StringName = _finger_roles.get(index, &"")
		_finger_roles.erase(index)
		if not role.is_empty():
			get_viewport().set_input_as_handled()
		if role == &"joystick" and _joy_touch == index:
			_joy_touch = -99
			_joy_vector = Vector2.ZERO
			if vessel != null:
				vessel.touch_pitch = 0.0
				vessel.touch_yaw = 0.0
		elif role == &"throttle" and _throttle_touch == index:
			_throttle_touch = -99


func _handle_pointer_move(index: int, position: Vector2) -> void:
	var role: StringName = _finger_roles.get(index, &"")
	if role == &"joystick":
		_update_joystick(position)
		get_viewport().set_input_as_handled()
	elif role == &"throttle":
		_update_throttle(position)
		get_viewport().set_input_as_handled()


## Stick position, with a deadzone so a resting thumb cannot drift the vehicle.
func _update_joystick(position: Vector2) -> void:
	var offset: Vector2 = position - _joy_center
	var normalized: Vector2 = offset / maxf(_joy_radius, 1.0)
	var magnitude: float = normalized.length()
	if magnitude <= JOY_DEADZONE:
		_joy_vector = Vector2.ZERO
		return
	var scaled: float = minf((magnitude - JOY_DEADZONE) / (1.0 - JOY_DEADZONE), 1.0)
	_joy_vector = normalized.normalized() * scaled


func _update_throttle(position: Vector2) -> void:
	var t: float = 1.0 - (position.y - _throttle_rect.position.y) / maxf(_throttle_rect.size.y, 1.0)
	_throttle = clampf(t, 0.0, 1.0)
	if vessel != null:
		vessel.throttle_command = _throttle


func _press_stage() -> void:
	if staging == null:
		_flash("NO STAGING SYSTEM", DANGER)
		return
	staging.request_stage()
	if staging.safety_locked:
		_flash("SAFETY LOCK ENGAGED - TAP SAFETY", AMBER)


# --- Pause / restart -------------------------------------------------------

func _draw_pause_button() -> void:
	draw_style_box(_panel_soft_style, _pause_button)
	var center: Vector2 = _pause_button.get_center()
	var bar_width: float = 6.0 * _scale
	var bar_height: float = 20.0 * _scale
	var bar_top: float = center.y - bar_height * 0.5
	draw_rect(Rect2(Vector2(center.x - bar_width * 1.5, bar_top), Vector2(bar_width, bar_height)), TEXT_MAIN)
	draw_rect(Rect2(Vector2(center.x + bar_width * 0.5, bar_top), Vector2(bar_width, bar_height)), TEXT_MAIN)


func _draw_pause_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.02, 0.04, 0.74))

	var panel := Rect2(
		(size - Vector2(440.0, 292.0) * _scale) * 0.5,
		Vector2(440.0, 292.0) * _scale
	)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.11, 0.97)
	style.border_color = PANEL_EDGE
	style.set_border_width_all(1)
	style.set_corner_radius_all(int(round(18.0 * _scale)))
	draw_style_box(style, panel)

	var title := "PAUSED"
	var title_size := int(round(38.0 * _scale))
	var title_width: float = _font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x
	_text(
		Vector2(panel.position.x + panel.size.x * 0.5 - title_width * 0.5, panel.position.y + 66.0 * _scale),
		title, title_size, TEXT_MAIN
	)

	var subtitle := "Flight frozen"
	var subtitle_size := int(round(13.0 * _scale))
	var subtitle_width: float = _font.get_string_size(subtitle, HORIZONTAL_ALIGNMENT_LEFT, -1, subtitle_size).x
	_text(
		Vector2(panel.position.x + panel.size.x * 0.5 - subtitle_width * 0.5, panel.position.y + 94.0 * _scale),
		subtitle, subtitle_size, TEXT_DIM
	)

	_draw_action_button(_resume_button, "RESUME", _button_style, TEXT_MAIN)
	_draw_action_button(_restart_button, "RESTART FLIGHT", _restart_style, AMBER)

	# Camera and vehicle readout: the quickest way to see what the game thinks
	# it is drawing when the vehicle is hard to spot.
	var status: String = "NO VEHICLE"
	if vessel != null:
		status = "%d PARTS  %.0f m" % [vessel.parts.size(), vessel.get_stack_height()]
		if chase_camera != null:
			status += "   " + chase_camera.describe()
	var status_size: int = int(round(11.0 * _scale))
	_text(
		Vector2(panel.position.x + panel.size.x * 0.5 - _font.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, status_size).x * 0.5, panel.end.y - 40.0 * _scale),
		status, status_size, TEXT_DIM
	)

	var hint := "P / ESC"
	var hint_size := int(round(11.0 * _scale))
	var hint_width: float = _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_size).x
	_text(
		Vector2(panel.position.x + panel.size.x * 0.5 - hint_width * 0.5, panel.end.y - 20.0 * _scale),
		hint, hint_size, Color(0.55, 0.65, 0.75, 0.7)
	)


func _draw_action_button(rect: Rect2, label: String, style: StyleBoxFlat, color: Color) -> void:
	draw_style_box(style, rect)
	var font_size := int(round(18.0 * _scale))
	var text_width: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	_text(
		Vector2(rect.position.x + rect.size.x * 0.5 - text_width * 0.5, rect.position.y + rect.size.y * 0.5 + font_size * 0.35),
		label, font_size, color
	)


func _handle_paused_press(position: Vector2) -> void:
	if _resume_button.has_point(position):
		_set_paused(false)
	elif _restart_button.has_point(position):
		_restart_flight()


func _set_paused(value: bool) -> void:
	_paused = value
	_joy_vector = Vector2.ZERO
	_joy_touch = -99
	_throttle_touch = -99
	_finger_roles.clear()
	if vessel != null:
		vessel.touch_pitch = 0.0
		vessel.touch_yaw = 0.0
	get_tree().paused = value
	queue_redraw()


## Reloads the flight scene: fresh vehicle on the pad, no app restart needed.
func _restart_flight() -> void:
	_paused = false
	get_tree().paused = false
	var error: Error = get_tree().reload_current_scene()
	if error != OK:
		push_error("FlightHUD: could not reload the flight scene (error %d)." % error)
