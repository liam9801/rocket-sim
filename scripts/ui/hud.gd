class_name GameHud
extends CanvasLayer
## Game HUD: dials, minimap, street name, clock, weapon and ammo, prompts,
## crosshair, help card and toasts.

const DRIVE_HINT: String = "RT/LT drive · A handbrake · Y exit · LB wheel · RB shoot · View MAP · Hold L3+R3 FOCUS · Guide reset · MENU pause"
const WALK_HINT: String = "Stick move · LT aim/talk · Y talk/use · RT shoot/fight · LB wheel · View MAP · B closes map · Guide reset · MENU pause"

const HELP_TEXT: String = "DRIVING - CONTROLLER\nLT brake · RT go · Stick steer · A handbrake · Y exit · X reload\nLB wheel (hold) · RB shoot · B camera · D-pad: shift/time/lights\nGuide reset · View map · Hold L3 + R3 FOCUS · Menu pause\n\nDRIVING - KEYBOARD\nW/S go/brake · A/D steer · Space handbrake · Q/E shift · F exit\nTab wheel · Click shoot · V reload · C camera · G horn · R reset\nT time · Y weather · L lights · N map · H help · P pause\n\nON FOOT - CONTROLLER\nStick move · L3 sprint · R3 cover · A jump · Right stick look (eases back)\nLT aim · RT shoot/fight · LB wheel (hold) · B reload · X melee\nY use / talk / enter / open register · Hold LT + Y to talk to people\nD-pad: up phone, left/right weapon, down Zombik · Menu pause\n\nON FOOT - KEYBOARD / MOUSE\nWASD move · Shift sprint · Space jump · C cover · Mouse look\nRMB aim · LMB shoot/fight · Tab wheel · V reload · X melee\nF use/talk/enter · Z/B weapon · G Zombik · M phone · N map · Esc pause\n\nWEAPON WHEEL\nHold LB (car or foot). Right stick or D-pad picks a slot; let go.\nUnarmed, melee, pistol, SMG, shotgun, rifle, heavy, thrown.\n\nMAP (View or N)\nStick / drag pans the map under the reticle circle in the middle.\nA or click/tap: drop the pin (locks on to places, gold ring).\nLT / RT zoom · LB / RB step · pinch zoom · X clear · Y centre\nB / View / Backspace closes. Cyan line = the roads to follow.\nThe corner map turns with Liam so the way ahead is always up; N shows north.\n\nMISSIONS\nFIRST DAY: Finn and Oscar wait outside Guzman y Gomez (GYG), Bay Street.\nPress Y to talk, hold up a $ store, lose the cops, bring the cash back.\nMEET ISHAAN: after First Day, drive to Station Pier\nand talk to Ishaan.\n\nSHOPS, HOME, ROBBERIES, PHONE\nY at a shop door enters; Y at the counter shops; Y at the inside door leaves.\nRobbery ($): aim your gun (LT) at the cashier until they hand over the\ncash, or shoot them and press Y at the register. Robbing calls the police.\nCash you gain or spend shows as +$N or -$N on the right of the screen.\nYour home is 139 Cruikshank St: Y at the door enters, Y inside leaves.\nInside: Y at the stairs goes up or down; Y at Mum, Dad or Zara talks.\nIt heals you; you start there and wake up there after WASTED.\nPhone: D-pad up opens and closes it, B puts it away, Y also closes it.\nPause > TOUCH CONTROLS switches the on-screen buttons ON or OFF.\n\nPOLICE AND RADIO\nCrimes add heat; stars appear after enough heat and police take time to\narrive. Break line of sight and wait to lose stars. Police call out on\nthe radio. Stop a car beside police for 2.6 s and you are BUSTED.\n\nGRAPHICS AND FPS\nPause > QUALITY cycles LOW, BALANCED and HIGH. Top left shows FPS and quality.\nLOW turns shadows and glow off, shortens the view and uses fewer cars.\nBALANCED (the iPad default) locks a steady 30 FPS with shadows on.\nIf FPS drops, the game lowers resolution/view/cars itself to hold 30."

var car: Car
var camera_rig: CarCamera
var sky: SkyController
var player: Player
var map_screen: MapScreen
var touch_controls: TouchControls
var wanted_stars: int = 0
var wanted_spotted: bool = true:
	set(value):
		wanted_spotted = value
		if _wanted != null:
			_wanted.spotted = value
var quality_label: String = "HIGH"

var _speedo: Speedometer
var _map: Minimap
var _status: PlayerStatus
var _wanted: WantedStars
var _waypoint_label: Label
var _fps_label: Label
var _mission_title: Label
var _mission_body: Label
var _radio_label: Label
var _crosshair: Crosshair
var _street: Label
var _suburb: Label
var _clock: Label
var _camera_label: Label
var _hint: Label
var _prompt: Label
var _weapon: Label
var _weapon_sub: Label
var _money: MoneyPopup
var _toast: Label
var _help: PanelContainer
var _dialogue: PanelContainer
var _dialogue_name: Label
var _dialogue_text: Label

var _location_timer: float = 0.0
var _street_shown: String = ""
var _street_pulse: float = 0.0
var _toast_timer: float = 0.0
var _radio_timer: float = 0.0
var _help_timer: float = 0.0
var _fps_timer: float = 0.0
var _text_timer: float = 0.0
var _speedo_shifted: bool = false


func _ready() -> void:
	layer = 3
	_build()
	set_process(true)


func _build() -> void:
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_speedo = Speedometer.new()
	_speedo.name = "Speedometer"
	_speedo.anchor_left = 0.0
	_speedo.anchor_top = 1.0
	_speedo.anchor_right = 0.0
	_speedo.anchor_bottom = 1.0
	_speedo.offset_left = 18.0
	_speedo.offset_top = -334.0
	_speedo.offset_right = 338.0
	_speedo.offset_bottom = -14.0
	root.add_child(_speedo)

	_map = Minimap.new()
	_map.name = "Minimap"
	_map.anchor_left = 1.0
	_map.anchor_top = 0.0
	_map.anchor_right = 1.0
	_map.anchor_bottom = 0.0
	_map.offset_left = -262.0
	_map.offset_top = 18.0
	_map.offset_right = -22.0
	_map.offset_bottom = 258.0
	root.add_child(_map)

	_crosshair = Crosshair.new()
	_crosshair.name = "Crosshair"
	root.add_child(_crosshair)

	_street = _make_label(root, 26, Color(0.96, 0.96, 0.98, 0.96))
	_street.position = Vector2(26.0, 18.0)
	_street.text = "Port Melbourne"

	_suburb = _make_label(root, 12, Color(0.95, 0.79, 0.38, 0.92))
	_suburb.position = Vector2(28.0, 50.0)
	_suburb.text = "PORT MELBOURNE · VICTORIA · LIAM"

	_status = PlayerStatus.new()
	_status.name = "PlayerStatus"
	_status.anchor_left = 0.0
	_status.anchor_top = 0.0
	_status.anchor_right = 0.0
	_status.anchor_bottom = 0.0
	_status.offset_left = 24.0
	_status.offset_top = 78.0
	_status.offset_right = 292.0
	_status.offset_bottom = 134.0
	root.add_child(_status)

	_waypoint_label = _make_label(root, 13, Color(1.0, 0.9, 0.7, 0.95))
	_waypoint_label.position = Vector2(28.0, 141.0)
	_waypoint_label.text = ""

	_fps_label = _make_label(root, 13, Color(0.72, 0.95, 0.78, 0.92))
	_fps_label.position = Vector2(28.0, 164.0)
	_fps_label.text = "FPS -- · HIGH"

	# Mission card under the FPS line.
	_mission_title = _make_label(root, 12, Color(0.98, 0.82, 0.40, 0.96))
	_mission_title.position = Vector2(28.0, 190.0)
	_mission_title.text = ""
	_mission_body = _make_label(root, 14, Color(0.95, 0.96, 0.98, 0.95))
	_mission_body.position = Vector2(28.0, 208.0)
	_mission_body.size = Vector2(360.0, 62.0)
	_mission_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_mission_body.text = ""

	# Police radio subtitle above the interaction prompt.
	_radio_label = _make_label(root, 14, Color(0.78, 0.92, 1.0, 0.98))
	_radio_label.anchor_left = 0.5
	_radio_label.anchor_right = 0.5
	_radio_label.anchor_top = 1.0
	_radio_label.anchor_bottom = 1.0
	_radio_label.offset_left = -430.0
	_radio_label.offset_top = -168.0
	_radio_label.offset_right = 430.0
	_radio_label.offset_bottom = -134.0
	_radio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_radio_label.modulate.a = 0.0
	_radio_label.text = ""

	_wanted = WantedStars.new()
	_wanted.name = "WantedStars"
	_wanted.anchor_left = 1.0
	_wanted.anchor_top = 0.0
	_wanted.anchor_right = 1.0
	_wanted.anchor_bottom = 0.0
	_wanted.offset_left = -362.0
	_wanted.offset_top = 372.0
	_wanted.offset_right = -24.0
	_wanted.offset_bottom = 408.0
	root.add_child(_wanted)

	_clock = _make_label(root, 15, Color(0.92, 0.94, 0.98, 0.85))
	_clock.anchor_left = 1.0
	_clock.anchor_right = 1.0
	_clock.offset_left = -320.0
	_clock.offset_top = 268.0
	_clock.offset_right = -22.0
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_clock.text = "09:24"

	_camera_label = _make_label(root, 11, Color(0.85, 0.88, 0.92, 0.7))
	_camera_label.anchor_left = 1.0
	_camera_label.anchor_right = 1.0
	_camera_label.offset_left = -190.0
	_camera_label.offset_top = 288.0
	_camera_label.offset_right = -22.0
	_camera_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camera_label.text = "CHASE CAMERA"

	_weapon = _make_label(root, 20, Color(0.96, 0.97, 0.99, 0.95))
	_weapon.anchor_left = 1.0
	_weapon.anchor_right = 1.0
	_weapon.offset_left = -340.0
	_weapon.offset_top = 312.0
	_weapon.offset_right = -22.0
	_weapon.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon.text = "PISTOL  12 / 48"

	_weapon_sub = _make_label(root, 12, Color(0.95, 0.79, 0.38, 0.9))
	_weapon_sub.anchor_left = 1.0
	_weapon_sub.anchor_right = 1.0
	_weapon_sub.offset_left = -340.0
	_weapon_sub.offset_top = 348.0
	_weapon_sub.offset_right = -22.0
	_weapon_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_weapon_sub.text = "CASH $0"

	# Cash notes ("+$450") float on the right edge under the cash line. They
	# sit on their own top layer so a shop purchase shows above the shop menu
	# and still animates while the game is paused there.
	var money_layer: CanvasLayer = CanvasLayer.new()
	money_layer.name = "MoneyLayer"
	money_layer.layer = 9
	money_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(money_layer)
	var money_root: Control = Control.new()
	money_root.name = "MoneyRoot"
	money_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	money_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_root.process_mode = Node.PROCESS_MODE_ALWAYS
	money_layer.add_child(money_root)
	_money = MoneyPopup.new()
	_money.name = "MoneyPopup"
	_money.anchor_left = 1.0
	_money.anchor_right = 1.0
	_money.offset_left = -420.0
	_money.offset_top = 412.0
	_money.offset_right = -20.0
	_money.offset_bottom = 612.0
	money_root.add_child(_money)

	_hint = _make_label(root, 12, Color(0.85, 0.88, 0.92, 0.62))
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -470.0
	_hint.offset_top = -30.0
	_hint.offset_right = 470.0
	_hint.offset_bottom = -10.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = DRIVE_HINT

	_prompt = _make_label(root, 18, Color(1.0, 0.9, 0.62, 0.97))
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -360.0
	_prompt.offset_top = -118.0
	_prompt.offset_right = 360.0
	_prompt.offset_bottom = -80.0
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.text = ""

	_toast = _make_label(root, 20, Color(1.0, 0.92, 0.72, 0.98))
	_toast.anchor_left = 0.5
	_toast.anchor_right = 0.5
	_toast.anchor_top = 0.0
	_toast.anchor_bottom = 0.0
	_toast.offset_left = -360.0
	_toast.offset_top = 96.0
	_toast.offset_right = 360.0
	_toast.offset_bottom = 130.0
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0

	_help = PanelContainer.new()
	_help.name = "Help"
	_help.anchor_left = 0.5
	_help.anchor_right = 0.5
	_help.anchor_top = 0.5
	_help.anchor_bottom = 0.5
	_help.offset_left = -430.0
	_help.offset_top = -384.0
	_help.offset_right = 430.0
	_help.offset_bottom = 384.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.045, 0.9)
	style.border_color = Color(1.0, 1.0, 1.0, 0.12)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(20.0)
	_help.add_theme_stylebox_override("panel", style)
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_help)

	var help_box: VBoxContainer = VBoxContainer.new()
	help_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	help_box.add_theme_constant_override("separation", 6)
	_help.add_child(help_box)
	var help_title: Label = _make_label(help_box, 20, Color(0.98, 0.82, 0.4))
	help_title.text = "LIAM · PORT MELBOURNE - HELP"
	var help_body: Label = _make_label(help_box, 10, Color(0.88, 0.91, 0.96, 0.9))
	help_body.text = HELP_TEXT
	help_body.modulate = Color(1.0, 1.0, 1.0, 0.92)
	help_body.add_theme_constant_override("line_spacing", -2)
	# Help starts hidden: press H or open the pause menu > HELP when needed.
	_help.visible = false

	# Talk / dialogue panel (LT + Y near a pedestrian)
	_dialogue = PanelContainer.new()
	_dialogue.name = "Dialogue"
	_dialogue.anchor_left = 0.5
	_dialogue.anchor_right = 0.5
	_dialogue.anchor_top = 1.0
	_dialogue.anchor_bottom = 1.0
	_dialogue.offset_left = -430.0
	_dialogue.offset_right = 430.0
	_dialogue.offset_top = -214.0
	_dialogue.offset_bottom = -126.0
	var dstyle: StyleBoxFlat = StyleBoxFlat.new()
	dstyle.bg_color = Color(0.02, 0.03, 0.045, 0.88)
	dstyle.border_color = Color(1.0, 0.82, 0.42, 0.35)
	dstyle.set_border_width_all(1)
	dstyle.set_corner_radius_all(10)
	dstyle.set_content_margin_all(12.0)
	_dialogue.add_theme_stylebox_override("panel", dstyle)
	_dialogue.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dialogue.visible = false
	root.add_child(_dialogue)
	var dbox: VBoxContainer = VBoxContainer.new()
	dbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dbox.add_theme_constant_override("separation", 2)
	_dialogue.add_child(dbox)
	_dialogue_name = _make_label(dbox, 13, Color(1.0, 0.82, 0.42))
	_dialogue_name.text = ""
	_dialogue_text = _make_label(dbox, 16, Color(0.95, 0.96, 0.98))
	_dialogue_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_dialogue_text.text = ""


func _make_label(parent: Node, font_size: int, color: Color) -> Label:
	var label: Label = Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	label.add_theme_constant_override("shadow_offset_x", 2)
	label.add_theme_constant_override("shadow_offset_y", 2)
	parent.add_child(label)
	return label


func _process(delta: float) -> void:
	if car == null:
		return
	var on_foot: bool = player != null and player.active_on_foot
	_speedo.car = car
	_speedo.visible = not on_foot
	# With the on-screen driving buttons the bottom-left corner belongs to the
	# steering pad, so lift the dial above it.
	var shift_speedo: bool = touch_controls != null and touch_controls.shows_drive_layout()
	if shift_speedo != _speedo_shifted:
		_speedo_shifted = shift_speedo
		_speedo.offset_top = -520.0 if shift_speedo else -334.0
		_speedo.offset_bottom = -200.0 if shift_speedo else -14.0
	_map.car = car
	_map.player = player
	_map.map_screen = map_screen
	_crosshair.player = player
	_status.player = player
	_wanted.stars = wanted_stars
	_wanted.spotted = wanted_spotted

	# Text labels refresh 10 times a second; building them every frame makes
	# garbage and costs iPad CPU time for no visible gain.
	_text_timer -= delta
	if _text_timer <= 0.0:
		_text_timer = 0.1
		var here: Vector3 = player.global_position if on_foot else car.global_position
		if map_screen != null and map_screen.has_player_override():
			# Indoors: measure from the building door, not the hidden interior room.
			var ov: Vector2 = map_screen.player_override_world()
			here = Vector3(ov.x, here.y, ov.y)
		if map_screen != null and map_screen.has_waypoint():
			var wp: Vector2 = map_screen.waypoint_world()
			var wp_dist: float = Vector2(here.x, here.z).distance_to(wp)
			var dist_txt: String = ("%.1f km" % (wp_dist / 1000.0)) if wp_dist >= 1000.0 else ("%d m" % int(round(wp_dist)))
			_waypoint_label.text = "◆ WAYPOINT  %s  ·  %s" % [map_screen.waypoint_street(), dist_txt]
		elif map_screen != null and map_screen.has_objective():
			var op: Vector2 = map_screen.objective_world()
			var op_dist: float = Vector2(here.x, here.z).distance_to(op)
			var odist_txt: String = ("%.1f km" % (op_dist / 1000.0)) if op_dist >= 1000.0 else ("%d m" % int(round(op_dist)))
			_waypoint_label.text = "◆ GOAL  %s  ·  %s" % [map_screen.objective_label(), odist_txt]
		else:
			_waypoint_label.text = ""

		if camera_rig != null:
			_camera_label.text = "ON FOOT" if on_foot else camera_rig.mode_name() + " CAMERA"
		if sky != null:
			var hours: int = int(floor(sky.time_of_day))
			var minutes: int = int(floor((sky.time_of_day - float(hours)) * 60.0))
			_clock.text = "%02d:%02d · %s · %s" % [hours, minutes, "NIGHT" if sky.is_night() else "DAY", sky.weather_name()]

		if player != null:
			var w: WeaponDef = player.active_weapon()
			if w != null:
				var reload_txt: String = "  RELOADING" if player.reloading else ""
				_weapon.text = "%s  %d / %d%s" % [w.display_name, w.mag, w.reserve, reload_txt]
			elif player.equipped_id == "melee" and player.has_bat:
				_weapon.text = "BASEBALL BAT"
			else:
				_weapon.text = "UNARMED  ·  FISTS"
			var status: Array[String] = []
			if player.focus_active:
				status.append("FOCUS")
			if player.energy_boost > 0.0:
				status.append("ZOMBIK BOOST")
			if on_foot:
				if player.swimming:
					status.append("SWIM")
				if player.sprinting:
					status.append("SPRINT")
				if player.in_cover:
					status.append("COVER")
				if player.aiming:
					status.append("AIM")
			var status_txt: String = (" · " + " · ".join(status)) if not status.is_empty() else ""
			_weapon_sub.text = "CASH $%d · ZOMBIK ×%d%s" % [player.cash, player.zombiks, status_txt]
			_hint.text = WALK_HINT if on_foot else DRIVE_HINT
			_prompt.text = player.interaction_hint() if on_foot else ""

	_location_timer -= delta
	if _location_timer <= 0.0:
		_location_timer = 0.45
		var pos: Vector3 = player.global_position if on_foot else car.global_position
		var loc: Vector2 = Vector2(pos.x, pos.z)
		if map_screen != null and map_screen.has_player_override():
			loc = map_screen.player_override_world()
		if _map != null and _map.home != null and _map.home.at_home:
			_street.text = "Home · 139 Cruikshank St"
		else:
			var hit: Dictionary = WorldData.nearest_road(loc, 60.0)
			if not hit.is_empty():
				var road: RoadData = hit["road"] as RoadData
				_street.text = road.road_name if not road.road_name.is_empty() else road.display_class()
			else:
				_street.text = WorldData.world_name
		if _street.text != _street_shown:
			_street_shown = _street.text
			notify_street_changed()

	if _help_timer > 0.0:
		_help_timer -= delta
		if _help_timer <= 0.0:
			_help.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast.modulate.a = clampf(_toast_timer * 1.6, 0.0, 1.0)

	if _street_pulse > 0.0:
		_street_pulse = maxf(0.0, _street_pulse - delta * 1.3)
		_street.modulate = Color(1.0, 1.0, 1.0).lerp(Color(1.0, 0.82, 0.42), _street_pulse)

	if _radio_timer > 0.0:
		_radio_timer -= delta
		_radio_label.modulate.a = clampf(_radio_timer * 2.5, 0.0, 1.0)

	# On-screen FPS counter, refreshed 4 times a second.
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.25
		var fps_now: int = int(round(Engine.get_frames_per_second()))
		_fps_label.text = "FPS %d · %s" % [fps_now, quality_label]
		var fps_col: Color = Color(0.72, 0.95, 0.78, 0.92)
		if fps_now < 24:
			fps_col = Color(1.0, 0.42, 0.34, 0.96)
		elif fps_now < 29:
			fps_col = Color(1.0, 0.82, 0.45, 0.95)
		_fps_label.add_theme_color_override("font_color", fps_col)


func show_toast(text: String, duration: float = 2.6) -> void:
	_toast.text = text
	_toast_timer = duration
	_toast.modulate.a = 1.0


## Flash the street label gold when the current street changes.
func notify_street_changed() -> void:
	_street_pulse = 1.0


func street_pulse_value() -> float:
	return _street_pulse


## Show a cash change as a note such as "+$450" on the right of the screen.
func show_money(amount: int) -> void:
	if _money != null:
		_money.pop(amount)


## Text of the newest cash note ("" when none is showing).
func money_popup_text() -> String:
	return _money.active_text() if _money != null else ""


func toggle_help() -> void:
	_help.visible = not _help.visible
	_help_timer = 0.0


func is_help_visible() -> bool:
	return _help.visible


func fps_text() -> String:
	return _fps_label.text if _fps_label != null else ""


func set_world_markers(home_ref: HomeManager, shops_ref: ShopManager) -> void:
	if _map != null:
		_map.home = home_ref
		_map.shops = shops_ref


func set_respray_marker(p: Vector2) -> void:
	if _map != null:
		_map.respray_pos = p
		_map.show_respray = true
	if map_screen != null:
		map_screen.respray_pos = p
		map_screen.show_respray = true


func set_cop_markers(pts: PackedVector2Array) -> void:
	if _map != null:
		_map.cop_positions = pts


func cop_marker_count() -> int:
	return _map.cop_positions.size() if _map != null else 0


func respray_marker_shown() -> bool:
	return _map != null and _map.show_respray and map_screen != null and map_screen.show_respray


func respray_marker_pos() -> Vector2:
	return _map.respray_pos if _map != null else Vector2.ZERO


func set_speedo_mph(on: bool) -> void:
	if _speedo != null:
		_speedo.mph = on


func speedo_mph() -> bool:
	return _speedo != null and _speedo.mph


func set_dialogue(speaker: String, text: String) -> void:
	_dialogue_name.text = speaker.to_upper()
	_dialogue_text.text = text
	_dialogue.visible = true


func clear_dialogue() -> void:
	_dialogue.visible = false
	_dialogue_name.text = ""
	_dialogue_text.text = ""


func set_mission(title: String, text: String) -> void:
	_mission_title.text = title
	_mission_body.text = text
	_mission_title.visible = not title.is_empty()
	_mission_body.visible = not text.is_empty()


func mission_title_text() -> String:
	return _mission_title.text if _mission_title != null else ""


func mission_text() -> String:
	return _mission_body.text if _mission_body != null else ""


func show_radio_line(text: String, duration: float = 4.6) -> void:
	_radio_label.text = "POLICE RADIO  ·  " + text
	_radio_timer = duration
	_radio_label.modulate.a = 1.0


func radio_text() -> String:
	return _radio_label.text if _radio_label != null else ""


func dialogue_visible() -> bool:
	return _dialogue.visible if _dialogue != null else false
