class_name PauseMenu
extends CanvasLayer
## Pause menu opened with the Menu / Start button, Esc or P. Runs while the
## tree is paused and is navigable with the controller, keyboard, mouse or touch.
## It has two pages: the main button list and an internal HELP page.

signal resume_requested
signal map_requested
signal camera_requested
signal time_requested
signal weather_requested
signal quality_requested
signal touch_controls_requested
signal music_requested
signal fov_requested
signal looksens_requested
signal invertlook_requested
signal speedo_requested
signal photo_requested
signal reset_car_requested
signal mod_shop_requested
signal quit_requested

var _buttons: Dictionary = {}
var _is_open: bool = false
var _help_open: bool = false
var _main_panel: PanelContainer
var _help_panel: PanelContainer
var _help_scroll: ScrollContainer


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

	# main page
	_main_panel = PanelContainer.new()
	_main_panel.name = "MainPanel"
	_main_panel.anchor_left = 0.5
	_main_panel.anchor_right = 0.5
	_main_panel.anchor_top = 0.5
	_main_panel.anchor_bottom = 0.5
	_main_panel.offset_left = -230.0
	_main_panel.offset_right = 230.0
	_main_panel.offset_top = -366.0
	_main_panel.offset_bottom = 366.0
	_main_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.042, 0.062, 0.96), Color(1.0, 1.0, 1.0, 0.14), 1))
	root.add_child(_main_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_main_panel.add_child(box)

	var title: Label = Label.new()
	title.text = "PAUSED"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.4))
	box.add_child(title)

	var subtitle: Label = Label.new()
	subtitle.text = "LIAM · PORT MELBOURNE"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 12)
	subtitle.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.75))
	box.add_child(subtitle)

	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, 4.0)
	box.add_child(spacer)

	_add_button(box, "resume", "RESUME", func() -> void: resume_requested.emit())
	_add_button(box, "map", "MAP", func() -> void: map_requested.emit())
	_add_button(box, "camera", "CAMERA", func() -> void: camera_requested.emit())
	_add_button(box, "time", "TIME OF DAY", func() -> void: time_requested.emit())
	_add_button(box, "weather", "WEATHER", func() -> void: weather_requested.emit())
	_add_button(box, "quality", "QUALITY: HIGH", func() -> void: quality_requested.emit())
	_add_button(box, "touch", "TOUCH CONTROLS: OFF", func() -> void: touch_controls_requested.emit())
	_add_button(box, "music", "MUSIC: ON", func() -> void: music_requested.emit())
	_add_button(box, "fov", "FOV: 70", func() -> void: fov_requested.emit())
	_add_button(box, "looksens", "LOOK SENS: 1.0x", func() -> void: looksens_requested.emit())
	_add_button(box, "invertlook", "INVERT LOOK: OFF", func() -> void: invertlook_requested.emit())
	_add_button(box, "speedo", "SPEEDO: KM/H", func() -> void: speedo_requested.emit())
	_add_button(box, "photo", "PHOTO MODE", func() -> void: photo_requested.emit())
	_add_button(box, "reset", "RESET TO ROAD", func() -> void: reset_car_requested.emit())
	_add_button(box, "mods", "MOD SHOP", func() -> void: mod_shop_requested.emit())
	_add_button(box, "help", "HELP", func() -> void: show_help())
	_add_button(box, "quit", "QUIT TO DESKTOP", func() -> void: quit_requested.emit())

	# help page
	_help_panel = PanelContainer.new()
	_help_panel.name = "HelpPanel"
	_help_panel.anchor_left = 0.5
	_help_panel.anchor_right = 0.5
	_help_panel.anchor_top = 0.5
	_help_panel.anchor_bottom = 0.5
	_help_panel.offset_left = -330.0
	_help_panel.offset_right = 330.0
	_help_panel.offset_top = -336.0
	_help_panel.offset_bottom = 336.0
	_help_panel.add_theme_stylebox_override("panel", _style(Color(0.03, 0.042, 0.062, 0.97), Color(1.0, 1.0, 1.0, 0.14), 1))
	_help_panel.visible = false
	root.add_child(_help_panel)

	var help_box: VBoxContainer = VBoxContainer.new()
	help_box.add_theme_constant_override("separation", 8)
	_help_panel.add_child(help_box)

	var help_title: Label = Label.new()
	help_title.text = "HELP · CONTROLS"
	help_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_title.add_theme_font_size_override("font_size", 26)
	help_title.add_theme_color_override("font_color", Color(0.98, 0.82, 0.4))
	help_box.add_child(help_title)

	var help_sub: Label = Label.new()
	help_sub.text = "LIAM · PORT MELBOURNE · CONTROLLER, KEYBOARD, MAP, FOCUS, POLICE"
	help_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help_sub.add_theme_font_size_override("font_size", 10)
	help_sub.add_theme_color_override("font_color", Color(0.78, 0.84, 0.92, 0.75))
	help_box.add_child(help_sub)

	_help_scroll = ScrollContainer.new()
	_help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_help_scroll.focus_mode = Control.FOCUS_ALL
	help_box.add_child(_help_scroll)
	var help_body: Label = Label.new()
	help_body.name = "HelpText"
	help_body.text = GameHud.HELP_TEXT
	help_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help_body.custom_minimum_size = Vector2(600.0, 0.0)
	help_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_body.add_theme_font_size_override("font_size", 11)
	help_body.add_theme_color_override("font_color", Color(0.88, 0.91, 0.96, 0.94))
	help_body.add_theme_constant_override("line_spacing", 2)
	_help_scroll.add_child(help_body)

	_add_button(help_box, "back", "BACK", func() -> void: show_main())


func _add_button(parent: Node, key: String, text: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_ALL
	button.custom_minimum_size = Vector2(0.0, 44.0)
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


func _apply_page() -> void:
	_main_panel.visible = not _help_open
	_help_panel.visible = _help_open


## Tier: 0 = Low, 1 = Balanced, 2 = High (see Game quality tiers).
## Mod shop needs the car stopped in the Bay St spray bay.
func set_mod_shop_enabled(on: bool) -> void:
	if _buttons.has("mods"):
		var b: Button = _buttons["mods"] as Button
		b.disabled = not on
		b.text = "MOD SHOP · BAY ST SPRAY" if on else "MOD SHOP (stop in the spray bay)"


func set_quality_text(tier: int) -> void:
	if _buttons.has("quality"):
		var names: Array[String] = ["LOW", "BALANCED", "HIGH"]
		(_buttons["quality"] as Button).text = "QUALITY: %s" % names[clampi(tier, 0, 2)]


func set_touch_text(on: bool) -> void:
	if _buttons.has("touch"):
		(_buttons["touch"] as Button).text = "TOUCH CONTROLS: ON" if on else "TOUCH CONTROLS: OFF"


func set_music_text(on: bool) -> void:
	if _buttons.has("music"):
		(_buttons["music"] as Button).text = "MUSIC: ON" if on else "MUSIC: OFF"


func set_fov_text(offset: float) -> void:
	if _buttons.has("fov"):
		(_buttons["fov"] as Button).text = "FOV: %d" % int(roundf(70.0 + offset))


func set_looksens_text(v: float) -> void:
	if _buttons.has("looksens"):
		(_buttons["looksens"] as Button).text = "LOOK SENS: %.1fx" % v


func set_invertlook_text(on: bool) -> void:
	if _buttons.has("invertlook"):
		(_buttons["invertlook"] as Button).text = "INVERT LOOK: ON" if on else "INVERT LOOK: OFF"


func fov_button_text() -> String:
	if _buttons.has("fov"):
		return (_buttons["fov"] as Button).text
	return ""


func looksens_button_text() -> String:
	if _buttons.has("looksens"):
		return (_buttons["looksens"] as Button).text
	return ""


func invertlook_button_text() -> String:
	if _buttons.has("invertlook"):
		return (_buttons["invertlook"] as Button).text
	return ""


func set_speedo_text(mph_on: bool) -> void:
	if _buttons.has("speedo"):
		(_buttons["speedo"] as Button).text = "SPEEDO: MPH" if mph_on else "SPEEDO: KM/H"


func speedo_button_text() -> String:
	if _buttons.has("speedo"):
		return (_buttons["speedo"] as Button).text
	return ""


func music_button_text() -> String:
	if _buttons.has("music"):
		return (_buttons["music"] as Button).text
	return ""


func touch_button_text() -> String:
	if _buttons.has("touch"):
		return (_buttons["touch"] as Button).text
	return ""


func show_help() -> void:
	_help_open = true
	_apply_page()
	if _help_scroll != null:
		_help_scroll.scroll_vertical = 0
	(_buttons["back"] as Button).call_deferred("grab_focus")


func show_main() -> void:
	_help_open = false
	_apply_page()
	(_buttons["resume"] as Button).call_deferred("grab_focus")


func shows_help() -> bool:
	return _is_open and _help_open


func open(in_vehicle: bool, show_reset: bool = false) -> void:
	_is_open = true
	_help_open = false
	_apply_page()
	visible = true
	(_buttons["camera"] as Button).visible = in_vehicle
	(_buttons["reset"] as Button).visible = in_vehicle or show_reset
	(_buttons["resume"] as Button).call_deferred("grab_focus")


func close() -> void:
	_is_open = false
	_help_open = false
	visible = false


func is_open() -> bool:
	return _is_open


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	if event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		resume_requested.emit()
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _help_open:
			show_main()
		else:
			resume_requested.emit()
