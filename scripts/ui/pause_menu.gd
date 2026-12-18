class_name PauseMenu
extends CanvasLayer
## Pause menu opened with the Menu / Start button, Esc or P. Runs while the
## tree is paused and is navigable with the controller, keyboard, mouse or touch.

signal resume_requested
signal camera_requested
signal time_requested
signal weather_requested
signal reset_car_requested
signal help_requested
signal quit_requested

var _buttons: Dictionary = {}
var _is_open: bool = false


func _ready() -> void:
	layer = 6
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func _style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12.0)
	return style


func _build() -> void:
	var root: Control = Control.new()
	root.name = "Root"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)

	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.01, 0.014, 0.022, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dim)

	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -230.0
	panel.offset_right = 230.0
	panel.offset_top = -300.0
	panel.offset_bottom = 300.0
	panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.042, 0.062, 0.96), Color(1.0, 1.0, 1.0, 0.14), 1))
	root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)

	var title: Label = Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.4))
	box.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "PORT MELBOURNE: DRIVE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.75))
	box.add_child(subtitle)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 4.0)
	box.add_child(spacer)

	_add_button(box, "resume", "RESUME", func() -> void: resume_requested.emit())
	_add_button(box, "camera", "CAMERA", func() -> void: camera_requested.emit())
	_add_button(box, "time", "TIME OF DAY", func() -> void: time_requested.emit())
	_add_button(box, "weather", "WEATHER", func() -> void: weather_requested.emit())
	_add_button(box, "reset", "RESET TO ROAD", func() -> void: reset_car_requested.emit())
	_add_button(box, "help", "CONTROLS", func() -> void: help_requested.emit())
	_add_button(box, "quit", "QUIT TO DESKTOP", func() -> void: quit_requested.emit())


func _add_button(parent: Node, key: String, text: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(0.0, 46.0)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", Color(0.92, 0.94, 0.97))
	button.add_theme_color_override("font_focus_color", Color(1.0, 0.97, 0.9))
	button.add_theme_color_override("font_hover_color", Color(1.0, 0.97, 0.9))
	button.add_theme_color_override("font_pressed_color", Color(1.0, 0.97, 0.9))
	var normal: StyleBoxFlat = _style(Color(0.08, 0.10, 0.14, 0.9), Color(1.0, 1.0, 1.0, 0.12), 1)
	var focus: StyleBoxFlat = _style(Color(0.24, 0.15, 0.06, 0.96), Color(1.0, 0.68, 0.26, 1.0), 2)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", focus)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_stylebox_override("pressed", focus)
	button.pressed.connect(callback)
	parent.add_child(button)
	_buttons[key] = button


func open(in_vehicle: bool) -> void:
	_is_open = true
	visible = true
	(_buttons["camera"] as Button).visible = in_vehicle
	(_buttons["reset"] as Button).visible = in_vehicle
	(_buttons["resume"] as Button).call_deferred("grab_focus")


func close() -> void:
	_is_open = false
	visible = false


func is_open() -> bool:
	return _is_open


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("pause_game") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
