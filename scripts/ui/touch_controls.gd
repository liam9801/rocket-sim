class_name TouchControls
extends Control
## On-screen driving controls for touch devices (iPad / Xogot): steering pads,
## throttle and brake pedals, handbrake, plus a compact action row for camera,
## weather, reset, lights and help.

signal camera_requested
signal weather_requested
signal reset_requested
signal headlights_requested
signal help_requested

var car: Car


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var touch_available: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	visible = touch_available
	if not touch_available:
		return

	_add_button("◀", 0, 1, 26, -158, 126, -58, func(pressed: bool) -> void:
		car.touch_steer_left = 1.0 if pressed else 0.0)
	_add_button("▶", 0, 1, 136, -158, 236, -58, func(pressed: bool) -> void:
		car.touch_steer_right = 1.0 if pressed else 0.0)
	_add_button("▲", 1, 1, -126, -158, -26, -58, func(pressed: bool) -> void:
		car.touch_throttle = 1.0 if pressed else 0.0)
	_add_button("▼", 1, 1, -236, -158, -136, -58, func(pressed: bool) -> void:
		car.touch_brake = 1.0 if pressed else 0.0)
	_add_button("P", 0.5, 1, -40, -104, 40, -44, func(pressed: bool) -> void:
		car.touch_handbrake = pressed)

	_add_small_button("CAM", -222.0, -142.0, func() -> void: camera_requested.emit())
	_add_small_button("RAIN", -132.0, -52.0, func() -> void: weather_requested.emit())
	_add_small_button("RESET", -42.0, 46.0, func() -> void: reset_requested.emit())
	_add_small_button("LIGHTS", 56.0, 144.0, func() -> void: headlights_requested.emit())
	_add_small_button("HELP", 154.0, 222.0, func() -> void: help_requested.emit())


func _add_button(
	text: String, anchor_x: float, anchor_y: float,
	left: float, top: float, right: float, bottom: float, callback: Callable
) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_left = anchor_x
	button.anchor_right = anchor_x
	button.anchor_top = anchor_y
	button.anchor_bottom = anchor_y
	button.offset_left = left
	button.offset_top = top
	button.offset_right = right
	button.offset_bottom = bottom
	button.add_theme_font_size_override("font_size", 26)
	button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.06, 0.08, 0.42)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.18)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(16)
	var pressed_style: StyleBoxFlat = StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.95, 0.55, 0.2, 0.55)
	pressed_style.set_corner_radius_all(16)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.button_down.connect(callback.bind(true))
	button.button_up.connect(callback.bind(false))
	add_child(button)


func _add_small_button(text: String, left: float, right: float, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.anchor_left = 0.5
	button.anchor_right = 0.5
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.offset_left = left
	button.offset_top = 18.0
	button.offset_right = right
	button.offset_bottom = 58.0
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.9))
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.06, 0.08, 0.52)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.2)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(12)
	var pressed_style: StyleBoxFlat = StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.95, 0.55, 0.2, 0.6)
	pressed_style.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.pressed.connect(callback)
	add_child(button)
