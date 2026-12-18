class_name GameHud
extends CanvasLayer
## Game HUD: dials, minimap, street name, clock, help card and toasts.

var car: Car
var camera_rig: CarCamera
var sky: SkyController

var _speedo: Speedometer
var _map: Minimap
var _street: Label
var _suburb: Label
var _clock: Label
var _camera_label: Label
var _hint: Label
var _toast: Label
var _help: PanelContainer

var _location_timer: float = 0.0
var _toast_timer: float = 0.0
var _help_timer: float = 9.0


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

	_street = _make_label(root, 26, Color(0.96, 0.96, 0.98, 0.96))
	_street.position = Vector2(26.0, 18.0)
	_street.text = "Port Melbourne"

	_suburb = _make_label(root, 12, Color(0.95, 0.79, 0.38, 0.92))
	_suburb.position = Vector2(28.0, 50.0)
	_suburb.text = "PORT MELBOURNE · VICTORIA"

	_clock = _make_label(root, 15, Color(0.92, 0.94, 0.98, 0.85))
	_clock.anchor_left = 1.0
	_clock.anchor_right = 1.0
	_clock.offset_left = -300.0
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

	_hint = _make_label(root, 12, Color(0.85, 0.88, 0.92, 0.6))
	_hint.anchor_left = 0.5
	_hint.anchor_right = 0.5
	_hint.anchor_top = 1.0
	_hint.anchor_bottom = 1.0
	_hint.offset_left = -300.0
	_hint.offset_top = -30.0
	_hint.offset_right = 300.0
	_hint.offset_bottom = -10.0
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.text = "WASD / RT·LT drive · C / B camera · R / X reset · T time · Y weather · H / View help"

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
	_help.offset_left = -260.0
	_help.offset_top = -250.0
	_help.offset_right = 260.0
	_help.offset_bottom = 250.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.02, 0.03, 0.045, 0.86)
	style.border_color = Color(1.0, 1.0, 1.0, 0.12)
	style.set_border_width_all(1)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(22.0)
	_help.add_theme_stylebox_override("panel", style)
	root.add_child(_help)

	var help_box: VBoxContainer = VBoxContainer.new()
	help_box.add_theme_constant_override("separation", 8)
	_help.add_child(help_box)
	var help_title: Label = _make_label(help_box, 20, Color(0.98, 0.82, 0.4))
	help_title.text = "PORT MELBOURNE: DRIVE"
	var help_body: Label = _make_label(help_box, 13, Color(0.88, 0.91, 0.96, 0.9))
	help_body.text = "KEYBOARD\nW / S        throttle and brake (reverse when stopped)\nA / D        steer\nSPACE        handbrake\nQ / E        shift down / up\nC            camera (chase, bonnet, cinematic)\nR            reset onto the nearest road\nT            advance time of day\nY            cycle weather (rain, clear, overcast, drizzle)\nL            headlights\nH            hide this panel\n\nCONTROLLER\nRT / LT      throttle and brake\nLeft stick   steer\nA            handbrake\nB            camera\nX            reset\nY            weather\nD-pad up     time of day\nD-pad down   headlights\nLB / RB      shift down / up\nView         help"
	help_body.modulate = Color(1.0, 1.0, 1.0, 0.92)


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
	_speedo.car = car
	_map.car = car
	if camera_rig != null:
		_camera_label.text = camera_rig.mode_name() + " CAMERA"
	if sky != null:
		var hours: int = int(floor(sky.time_of_day))
		var minutes: int = int(floor((sky.time_of_day - float(hours)) * 60.0))
		_clock.text = "%02d:%02d · %s · %s" % [hours, minutes, "NIGHT" if sky.is_night() else "DAY", sky.weather_name()]

	_location_timer -= delta
	if _location_timer <= 0.0 and car != null:
		_location_timer = 0.45
		var hit: Dictionary = WorldData.nearest_road(Vector2(car.global_position.x, car.global_position.z), 60.0)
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


func show_toast(text: String, duration: float = 2.6) -> void:
	_toast.text = text
	_toast_timer = duration
	_toast.modulate.a = 1.0


func toggle_help() -> void:
	_help.visible = not _help.visible
	_help_timer = 0.0
