class_name GameHud
extends CanvasLayer
## Game HUD: dials, minimap, street name, clock, weapon and ammo, prompts,
## crosshair, help card and toasts.

const DRIVE_HINT: String = "RT/LT drive · A handbrake · Y exit · LB wheel · RB shoot · View MAP · Hold L3+R3 FOCUS · MENU pause"
const WALK_HINT: String = "Stick move · LT aim/talk · Y talk/use · RT shoot/fight · RB wheel · View MAP · B closes map · MENU pause"

const HELP_TEXT: String = "DRIVING - CONTROLLER
LT brake · RT go · Stick steer · A handbrake · Y exit · X reload
LB wheel (hold) · RB shoot · B camera · D-pad: shift/time/lights
View MAP · Hold L3 + R3 FOCUS (slow motion) · Menu pause

DRIVING - KEYBOARD
W/S go/brake · A/D steer · Space handbrake · Q/E shift · F exit
Tab wheel · Mouse shoot · V reload · C camera · R reset
T time · Y weather · L lights · N map · H help · P/Esc pause

ON FOOT - CONTROLLER
Stick move · L3 sprint · R3 cover · A jump · Right stick look
Hold LT near someone to get their attention, then Y to talk
LT aim · RT shoot (or punch if unarmed) · RB wheel (hold)
B reload · X combat · Y use / rob / shop / enter home
D-pad up phone · D-pad left/right weapon · D-pad down: drink Zombik
View MAP (B or Backspace closes the map) · Hold L3 + R3 FOCUS · Menu pause

ON FOOT - KEYBOARD / MOUSE
WASD move · Shift sprint · Space jump · C cover · Mouse look
Right mouse aim · Left mouse shoot · Tab wheel · V reload
X combat · F use / talk / shop / get in · Z/B weapon · G drink Zombik
M phone · N map · Esc pause

WEAPON WHEEL (GTA-STYLE)
Hold LB (driving) or RB (on foot). Push the right stick toward one of the
8 slots (or D-pad left/right), release to equip. Slots: unarmed, melee,
pistol, SMG, shotgun, rifle, heavy, thrown. Pick UNARMED to carry no gun.
The wheel shows Liam's health bar, cash and Zombik cans.

MAP (View or N)
Tap / click or A: set waypoint · Left stick or drag: pan
Right stick: move cursor (scrolls the map at the edges) · Wheel / LB / RB: zoom
X: clear · Y: centre on Liam · B / View / Backspace: close
H = 139 Cruikshank St (home) · Z = supermarket · G = gun shop · $ = robbery

SHOPS, TALKING, HOME
Supermarkets sell Zombik energy drinks (+35 HP and a 14 s energy boost).
Gun shops sell a shotgun, a rifle and ammo. Hold LT near a pedestrian and
press Y to talk. Your house at 139 Cruikshank St is enterable: press Y at
the front door; press Y inside to leave. It is free healing, and you wake
up there after being wasted (with a medical bill).

FOCUS MODE
Hold both sticks down (L3 + R3) or the FOCUS touch button.
Time and movement slow down while held. Let go to go back to normal.

PEOPLE, POLICE, ROBBERIES
People stay on footpaths and dodge your car. Shot people may fight back.
Robbery shops are marked with $ signs. Crimes build heat slowly, so one
crime rarely brings police straight away. Police arrive after a delay and
only chase directly when they can see you. Break line of sight and wait to
lose stars. Boats cruise on the bay.

LIAM, CARS AND WATER
You play as Liam. Your health is top left and slowly recovers, and it is
also shown in the weapon wheel. If it reaches zero, Liam falls down, the
screen shows WASTED, and he wakes up at 139 Cruikshank St.
Drive into the sea or the lake and water drags the car to a stop, then the
engine floods and breaks. Press Y to get out (the driver door swings open).
Once you are clear, press R or Pause > RESET TO ROAD to tow the car back.
On foot, stand beside any traffic car or stopped police car and press Y to
steal it. The driver door opens when you get out.

GRAPHICS AND FPS
The top left shows the frame rate and the quality level. Pause menu >
QUALITY (or the GFX button on touch) switches HIGH and LOW. LOW turns
shadows and glow off, shortens the view and uses 8 traffic cars instead
of 14. The choice is saved for next time."

var car: Car
var camera_rig: CarCamera
var sky: SkyController
var player: Player
var map_screen: MapScreen
var wanted_stars: int = 0
var quality_label: String = "HIGH"

var _speedo: Speedometer
var _map: Minimap
var _status: PlayerStatus
var _wanted: WantedStars
var _waypoint_label: Label
var _fps_label: Label
var _crosshair: Crosshair
var _street: Label
var _suburb: Label
var _clock: Label
var _camera_label: Label
var _hint: Label
var _prompt: Label
var _weapon: Label
var _weapon_sub: Label
var _toast: Label
var _help: PanelContainer
var _dialogue: PanelContainer
var _dialogue_name: Label
var _dialogue_text: Label

var _location_timer: float = 0.0
var _toast_timer: float = 0.0
var _help_timer: float = 0.0
var _fps_timer: float = 0.0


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
	_help.offset_left = -350.0
	_help.offset_top = -312.0
	_help.offset_right = 350.0
	_help.offset_bottom = 312.0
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
	var help_body: Label = _make_label(help_box, 11, Color(0.88, 0.91, 0.96, 0.9))
	help_body.text = HELP_TEXT
	help_body.modulate = Color(1.0, 1.0, 1.0, 0.92)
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
	_map.car = car
	_map.player = player
	_map.map_screen = map_screen
	_crosshair.player = player
	_status.player = player
	_wanted.stars = wanted_stars
	if map_screen != null and map_screen.has_waypoint():
		var here: Vector3 = player.global_position if on_foot else car.global_position
		var wp: Vector2 = map_screen.waypoint_world()
		var wp_dist: float = Vector2(here.x, here.z).distance_to(wp)
		var dist_txt: String = ("%.1f km" % (wp_dist / 1000.0)) if wp_dist >= 1000.0 else ("%d m" % int(round(wp_dist)))
		_waypoint_label.text = "◆ WAYPOINT  %s  ·  %s" % [map_screen.waypoint_street(), dist_txt]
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
		else:
			_weapon.text = "UNARMED  ·  FISTS"
		var status: Array[String] = []
		if player.focus_active:
			status.append("FOCUS")
		if player.energy_boost > 0.0:
			status.append("ZOMBIK BOOST")
		if on_foot:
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
		var hit: Dictionary = WorldData.nearest_road(Vector2(pos.x, pos.z), 60.0)
		if not hit.is_empty():
			var road: RoadData = hit["road"] as RoadData
			_street.text = road.road_name if not road.road_name.is_empty() else road.display_class()
		else:
			_street.text = WorldData.world_name

	if _help_timer > 0.0:
		_help_timer -= delta
		if _help_timer <= 0.0:
			_help.visible = false

	if _toast_timer > 0.0:
		_toast_timer -= delta
		_toast.modulate.a = clampf(_toast_timer * 1.6, 0.0, 1.0)

	# On-screen FPS counter, refreshed 4 times a second.
	_fps_timer -= delta
	if _fps_timer <= 0.0:
		_fps_timer = 0.25
		var fps_now: int = int(round(Engine.get_frames_per_second()))
		_fps_label.text = "FPS %d · %s" % [fps_now, quality_label]
		var fps_col: Color = Color(0.72, 0.95, 0.78, 0.92)
		if fps_now < 28:
			fps_col = Color(1.0, 0.42, 0.34, 0.96)
		elif fps_now < 50:
			fps_col = Color(1.0, 0.82, 0.45, 0.95)
		_fps_label.add_theme_color_override("font_color", fps_col)


func show_toast(text: String, duration: float = 2.6) -> void:
	_toast.text = text
	_toast_timer = duration
	_toast.modulate.a = 1.0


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


func set_dialogue(speaker: String, text: String) -> void:
	_dialogue_name.text = speaker.to_upper()
	_dialogue_text.text = text
	_dialogue.visible = true


func clear_dialogue() -> void:
	_dialogue.visible = false
	_dialogue_name.text = ""
	_dialogue_text.text = ""
