class_name ModShopUI
extends CanvasLayer
## Bay St Spray mod shop: respray plus engine / grip / armour upgrades for
## the car Liam is sitting in. Opened from the pause menu while stopped in
## the spray bay. Works with mouse/touch; B / Esc leaves.

signal close_requested
signal purchased(message: String, ok: bool)

var game: Node
var player: Player
var _root: Control
var _title: Label
var _cash: Label
var _status: Label
var _rows_box: VBoxContainer
var _first_button: Button


func _ready() -> void:
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_build()


func _style(bg: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.4)
	style.shadow_size = 12
	return style


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)
	var dim: ColorRect = ColorRect.new()
	dim.color = Color(0.01, 0.015, 0.02, 0.62)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	_panel_build()


func _panel_build() -> void:
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_right = 0.5
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -390.0
	panel.offset_right = 390.0
	panel.offset_top = -270.0
	panel.offset_bottom = 270.0
	panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.06, 0.97), Color(0.95, 0.45, 0.72, 0.55), 1, 14))
	_root.add_child(panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)

	_title = Label.new()
	_title.text = "BAY ST SPRAY · MOD SHOP"
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(1.0, 0.62, 0.82))
	box.add_child(_title)

	var subtitle: Label = Label.new()
	subtitle.text = "Upgrades fit to the car you're sitting in · Y at the bay for a quick respray"
	subtitle.add_theme_font_size_override("font_size", 13)
	subtitle.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.85))
	box.add_child(subtitle)

	_cash = Label.new()
	_cash.add_theme_font_size_override("font_size", 17)
	_cash.add_theme_color_override("font_color", Color(0.58, 0.92, 0.64))
	box.add_child(_cash)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	box.add_child(_rows_box)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 14)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var footer: Label = Label.new()
	footer.text = "D-pad / stick: choose  ·  A / Enter / tap: buy  ·  B / Esc: back out"
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.8, 0.84, 0.9, 0.7))
	box.add_child(footer)

	var close_button: Button = Button.new()
	close_button.text = "LEAVE MOD SHOP  (B)"
	close_button.add_theme_font_size_override("font_size", 15)
	close_button.add_theme_stylebox_override("normal", _style(Color(0.10, 0.11, 0.13, 0.95), Color(1.0, 0.76, 0.36, 0.9), 1, 10))
	close_button.add_theme_stylebox_override("hover", _style(Color(0.20, 0.16, 0.10, 0.95), Color(1.0, 0.76, 0.36, 0.95), 1, 10))
	close_button.add_theme_stylebox_override("focus", _style(Color(0.20, 0.16, 0.10, 0.95), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
	close_button.pressed.connect(func() -> void: close_requested.emit())
	box.add_child(close_button)


func is_open() -> bool:
	return visible


func open_mod_shop(game_ref: Node, player_ref: Player) -> void:
	game = game_ref
	player = player_ref
	if game == null or player == null:
		return
	visible = true
	_status.text = ""
	_rebuild()
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.call_deferred("grab_focus")


func close() -> void:
	visible = false


func _rebuild() -> void:
	for child: Node in _rows_box.get_children():
		child.queue_free()
	_first_button = null
	if game == null or player == null:
		return
	_cash.text = "LIAM'S CASH  $%d" % player.cash
	var rows: Array = game.call("mod_rows") as Array
	for row_v: Variant in rows:
		var row: Dictionary = row_v as Dictionary
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 58.0)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_color", Color(0.94, 0.96, 0.99))
		button.add_theme_color_override("font_focus_color", Color(1.0, 0.97, 0.88))
		button.add_theme_stylebox_override("normal", _style(Color(0.07, 0.085, 0.11, 0.92), Color(1.0, 1.0, 1.0, 0.10), 1, 10))
		button.add_theme_stylebox_override("hover", _style(Color(0.13, 0.12, 0.09, 0.96), Color(1.0, 0.76, 0.36, 0.6), 1, 10))
		button.add_theme_stylebox_override("pressed", _style(Color(0.24, 0.18, 0.08, 0.96), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
		button.add_theme_stylebox_override("focus", _style(Color(0.15, 0.13, 0.09, 0.96), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
		button.text = _row_text(row)
		button.disabled = int(row.get("price", -1)) < 0
		button.pressed.connect(_on_buy.bind(String(row.get("id", ""))))
		_rows_box.add_child(button)
		if _first_button == null and not button.disabled:
			_first_button = button


func _row_text(row: Dictionary) -> String:
	var price: int = int(row.get("price", -1))
	var state: String = String(row.get("state", ""))
	var right: String = ("$%d" % price) if price >= 0 else "—"
	if not state.is_empty():
		right += "   [%s]" % state
	return "%s   —   %s        %s" % [String(row.get("name", "")), String(row.get("desc", "")), right]


func _on_buy(kind: String) -> void:
	if game == null or player == null:
		return
	var result: Dictionary = game.call("buy_car_mod", kind) as Dictionary
	var ok: bool = bool(result.get("ok", false))
	var message: String = String(result.get("message", ""))
	_status.text = message
	_status.add_theme_color_override("font_color", Color(0.68, 0.95, 0.68) if ok else Color(1.0, 0.62, 0.52))
	_cash.text = "LIAM'S CASH  $%d" % player.cash
	_rebuild()
	purchased.emit(message, ok)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_close") or event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
