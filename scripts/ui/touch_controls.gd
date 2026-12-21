class_name TouchControls
extends Control
## On-screen controls for touch devices (iPad / Xogot). The driving layout has
## steering, GAS (RT), BRAKE (LT), HANDBRAKE (A), WHEEL (LB), FIRE (RB),
## RELOAD (X) and EXIT (Y). The walking layout has a move pad, AIM (LT),
## FIRE (RT), JUMP (A), SPRINT (L3), COVER (R3), WHEEL (LB), RELOAD (B),
## COMBAT (X), USE (Y), PHONE (D-pad up), FOCUS (hold, slow motion) and a
## drag-anywhere area to look. Top row: MENU, MAP (View), plus CAM / RAIN /
## RESET / LIGHTS while driving, and HELP while walking.

signal camera_requested
signal weather_requested
signal reset_requested
signal headlights_requested
signal help_requested
signal map_requested
signal pause_requested
signal interact_requested
signal quality_requested

var car: Car
var player: Player
var _drive_root: Control
var _walk_root: Control
var _mini_button: Button
var _gfx_buttons: Array[Button] = []
var _enabled: bool = false
var _in_vehicle: bool = true


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_drive_root = _make_root("DriveControls")
	_walk_root = _make_root("WalkControls")
	_build_drive()
	_build_walk()
	_walk_root.visible = false
	# With touch controls switched off, a single small MENU button stays on
	# touch screens so the pause menu (and this setting) always stays reachable.
	_mini_button = Button.new()
	_mini_button.name = "MiniMenu"
	_mini_button.text = "MENU"
	_style_button(_mini_button, 13)
	# Bottom right corner: the top right belongs to the minimap and stars.
	_mini_button.anchor_left = 1.0
	_mini_button.anchor_right = 1.0
	_mini_button.anchor_top = 1.0
	_mini_button.anchor_bottom = 1.0
	_mini_button.offset_left = -108.0
	_mini_button.offset_top = -70.0
	_mini_button.offset_right = -18.0
	_mini_button.offset_bottom = -30.0
	_mini_button.pressed.connect(func() -> void: pause_requested.emit())
	add_child(_mini_button)
	set_enabled(false)


func _is_touch_device() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")


## Turns the full on-screen controls on or off (saved setting). Off shows only
## the tiny MENU button on touch screens and nothing at all on desktop.
func set_enabled(on: bool) -> void:
	_enabled = on
	var touch_device: bool = _is_touch_device()
	visible = touch_device
	if _drive_root == null or _walk_root == null:
		return
	if not touch_device:
		_drive_root.visible = false
		_walk_root.visible = false
		if _mini_button != null:
			_mini_button.visible = false
		return
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_drive_root.visible = on and _in_vehicle
	_walk_root.visible = on and not _in_vehicle
	if _mini_button != null:
		_mini_button.visible = not on
	if not on:
		reset_inputs()


func is_enabled() -> bool:
	return _enabled


func _make_root(root_name: String) -> Control:
	var root: Control = Control.new()
	root.name = root_name
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	return root


func _style_button(button: Button, font_size: int) -> void:
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 0.92))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 0.98))
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.05, 0.06, 0.08, 0.42)
	normal.border_color = Color(1.0, 1.0, 1.0, 0.18)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(16)
	var pressed_style: StyleBoxFlat = StyleBoxFlat.new()
	pressed_style.bg_color = Color(0.95, 0.55, 0.2, 0.58)
	pressed_style.border_color = Color(1.0, 0.85, 0.6, 0.6)
	pressed_style.set_border_width_all(1)
	pressed_style.set_corner_radius_all(16)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", normal)
	button.add_theme_stylebox_override("pressed", pressed_style)


func _make_button(parent: Control, text: String, font_size: int) -> Button:
	var button: Button = Button.new()
	button.text = text
	_style_button(button, font_size)
	parent.add_child(button)
	return button


func _place(button: Button, anchor_x: float, anchor_y: float, left: float, top: float, right: float, bottom: float) -> void:
	button.anchor_left = anchor_x
	button.anchor_right = anchor_x
	button.anchor_top = anchor_y
	button.anchor_bottom = anchor_y
	button.offset_left = left
	button.offset_top = top
	button.offset_right = right
	button.offset_bottom = bottom


func _add_hold(
	parent: Control, text: String, anchor_x: float, anchor_y: float,
	left: float, top: float, right: float, bottom: float,
	callback: Callable, font_size: int = 16
) -> void:
	var button: Button = _make_button(parent, text, font_size)
	_place(button, anchor_x, anchor_y, left, top, right, bottom)
	button.button_down.connect(callback.bind(true))
	button.button_up.connect(callback.bind(false))


func _add_tap(
	parent: Control, text: String, anchor_x: float, anchor_y: float,
	left: float, top: float, right: float, bottom: float,
	callback: Callable, font_size: int = 16
) -> void:
	var button: Button = _make_button(parent, text, font_size)
	_place(button, anchor_x, anchor_y, left, top, right, bottom)
	button.pressed.connect(callback)


func _add_top_button(parent: Control, text: String, left: float, right: float, callback: Callable) -> Button:
	var button: Button = _make_button(parent, text, 12)
	button.anchor_left = 0.5
	button.anchor_right = 0.5
	button.anchor_top = 0.0
	button.anchor_bottom = 0.0
	button.offset_left = left
	button.offset_top = 18.0
	button.offset_right = right
	button.offset_bottom = 58.0
	var normal: StyleBoxFlat = button.get_theme_stylebox("normal") as StyleBoxFlat
	var pressed_style: StyleBoxFlat = button.get_theme_stylebox("pressed") as StyleBoxFlat
	if normal != null:
		normal.bg_color = Color(0.05, 0.06, 0.08, 0.54)
		normal.set_corner_radius_all(12)
	if pressed_style != null:
		pressed_style.set_corner_radius_all(12)
	button.pressed.connect(callback)
	return button


func _add_gfx_button(parent: Control, left: float, right: float) -> void:
	var button: Button = _add_top_button(parent, "GFX HIGH", left, right, func() -> void: quality_requested.emit())
	button.add_theme_font_size_override("font_size", 11)
	_gfx_buttons.append(button)


## Tier: 0 = Low, 1 = Balanced, 2 = High (see Game quality tiers).
func set_quality_text(tier: int) -> void:
	var names: Array[String] = ["LOW", "BAL", "HIGH"]
	for button: Button in _gfx_buttons:
		if button != null and is_instance_valid(button):
			button.text = "GFX %s" % names[clampi(tier, 0, 2)]


func _build_drive() -> void:
	var root: Control = _drive_root
	# steering
	_add_hold(root, "◀", 0.0, 1.0, 24.0, -158.0, 142.0, -58.0, func(pressed: bool) -> void:
		if car != null:
			car.touch_steer_left = 1.0 if pressed else 0.0, 28)
	_add_hold(root, "▶", 0.0, 1.0, 150.0, -158.0, 268.0, -58.0, func(pressed: bool) -> void:
		if car != null:
			car.touch_steer_right = 1.0 if pressed else 0.0, 28)
	# handbrake and focus (hold to slow time)
	_add_hold(root, "HANDBRAKE\nA", 0.5, 1.0, -84.0, -108.0, 46.0, -38.0, func(pressed: bool) -> void:
		if car != null:
			car.touch_handbrake = pressed, 13)
	_add_hold(root, "FOCUS\nHOLD", 0.5, 1.0, 54.0, -108.0, 176.0, -38.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_focus(pressed), 12)
	# pedals
	_add_hold(root, "GAS\nRT", 1.0, 1.0, -126.0, -158.0, -26.0, -58.0, func(pressed: bool) -> void:
		if car != null:
			car.touch_throttle = 1.0 if pressed else 0.0, 17)
	_add_hold(root, "BRAKE\nLT", 1.0, 1.0, -236.0, -158.0, -136.0, -58.0, func(pressed: bool) -> void:
		if car != null:
			car.touch_brake = 1.0 if pressed else 0.0, 16)
	# weapon and exit cluster above the pedals
	_add_hold(root, "WHEEL\nLB", 1.0, 1.0, -236.0, -224.0, -136.0, -166.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_wheel(pressed), 13)
	_add_hold(root, "FIRE\nRB", 1.0, 1.0, -126.0, -224.0, -26.0, -166.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_fire(pressed), 14)
	_add_tap(root, "EXIT\nY", 1.0, 1.0, -236.0, -290.0, -136.0, -232.0, func() -> void:
		interact_requested.emit(), 13)
	_add_tap(root, "RELOAD\nX", 1.0, 1.0, -126.0, -290.0, -26.0, -232.0, func() -> void:
		if player != null:
			player.request_reload(), 13)
	# top row
	_add_top_button(root, "MENU", -250.0, -174.0, func() -> void: pause_requested.emit())
	_add_top_button(root, "MAP", -166.0, -90.0, func() -> void: map_requested.emit())
	_add_top_button(root, "CAM\nB", -82.0, -6.0, func() -> void: camera_requested.emit())
	_add_top_button(root, "RAIN", 2.0, 78.0, func() -> void: weather_requested.emit())
	_add_top_button(root, "RESET", 86.0, 162.0, func() -> void: reset_requested.emit())
	_add_top_button(root, "LIGHTS", 170.0, 246.0, func() -> void: headlights_requested.emit())
	_add_gfx_button(root, 254.0, 330.0)


func _build_walk() -> void:
	var root: Control = _walk_root
	# move pad
	_add_hold(root, "▲", 0.0, 1.0, 78.0, -256.0, 148.0, -188.0, func(pressed: bool) -> void:
		if player != null:
			player.touch_fwd = pressed, 24)
	_add_hold(root, "◀", 0.0, 1.0, 4.0, -184.0, 74.0, -116.0, func(pressed: bool) -> void:
		if player != null:
			player.touch_left = pressed, 24)
	_add_hold(root, "▶", 0.0, 1.0, 152.0, -184.0, 222.0, -116.0, func(pressed: bool) -> void:
		if player != null:
			player.touch_right = pressed, 24)
	_add_hold(root, "▼", 0.0, 1.0, 78.0, -112.0, 148.0, -42.0, func(pressed: bool) -> void:
		if player != null:
			player.touch_back = pressed, 24)
	# focus (hold to slow time)
	_add_hold(root, "FOCUS\nHOLD", 1.0, 1.0, -344.0, -370.0, -268.0, -314.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_focus(pressed), 11)
	# action row 1
	_add_tap(root, "PHONE\nUP", 1.0, 1.0, -344.0, -250.0, -268.0, -196.0, func() -> void:
		if player != null:
			player.request_phone(), 12)
	_add_tap(root, "SPRINT\nL3", 1.0, 1.0, -264.0, -250.0, -188.0, -196.0, func() -> void:
		if player != null:
			player.toggle_sprint(), 12)
	_add_tap(root, "COVER\nR3", 1.0, 1.0, -184.0, -250.0, -108.0, -196.0, func() -> void:
		if player != null:
			player.toggle_cover(), 12)
	_add_tap(root, "JUMP\nA", 1.0, 1.0, -104.0, -250.0, -28.0, -196.0, func() -> void:
		if player != null:
			player.request_jump(), 12)
	# action row 2
	_add_hold(root, "WHEEL\nLB", 1.0, 1.0, -344.0, -190.0, -268.0, -136.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_wheel(pressed), 12)
	_add_tap(root, "RELOAD\nB", 1.0, 1.0, -264.0, -190.0, -188.0, -136.0, func() -> void:
		if player != null:
			player.request_reload(), 12)
	_add_tap(root, "COMBAT\nX", 1.0, 1.0, -184.0, -190.0, -108.0, -136.0, func() -> void:
		if player != null:
			player.request_combat(), 12)
	_add_tap(root, "USE\nY", 1.0, 1.0, -104.0, -190.0, -28.0, -136.0, func() -> void:
		interact_requested.emit(), 12)
	_add_tap(root, "ZOMBIK\nG", 1.0, 1.0, -344.0, -130.0, -248.0, -38.0, func() -> void:
		if player != null:
			player.drink_zombik(), 12)
	# aim and fire
	_add_hold(root, "AIM\nLT", 1.0, 1.0, -238.0, -130.0, -134.0, -38.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_aim(pressed), 16)
	_add_hold(root, "FIRE\nRT", 1.0, 1.0, -128.0, -130.0, -28.0, -38.0, func(pressed: bool) -> void:
		if player != null:
			player.set_touch_fire(pressed), 18)
	# top row
	_add_top_button(root, "MENU", -126.0, -50.0, func() -> void: pause_requested.emit())
	_add_top_button(root, "MAP", -42.0, 34.0, func() -> void: map_requested.emit())
	_add_top_button(root, "HELP", 42.0, 118.0, func() -> void: help_requested.emit())
	_add_gfx_button(root, 126.0, 202.0)


func _gui_input(event: InputEvent) -> void:
	if player == null or _walk_root == null or not _walk_root.visible:
		return
	var drag: InputEventScreenDrag = event as InputEventScreenDrag
	if drag != null:
		player.add_touch_look(drag.relative)
		accept_event()
		return
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion != null and (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		player.add_touch_look(motion.relative)
		accept_event()


func set_mode(in_vehicle: bool) -> void:
	_in_vehicle = in_vehicle
	reset_inputs()
	if _drive_root != null:
		_drive_root.visible = _enabled and in_vehicle
	if _walk_root != null:
		_walk_root.visible = _enabled and not in_vehicle


func shows_walk_layout() -> bool:
	return _walk_root != null and _walk_root.visible


## True when the on-screen driving buttons are on screen (touch device and
## touch controls switched on).
func shows_drive_layout() -> bool:
	return _drive_root != null and _drive_root.visible


func reset_inputs() -> void:
	if car != null:
		car.touch_throttle = 0.0
		car.touch_brake = 0.0
		car.touch_steer_left = 0.0
		car.touch_steer_right = 0.0
		car.touch_handbrake = false
	if player != null:
		player.reset_touch_inputs()
