class_name ShopUI
extends CanvasLayer
## Shop / supermarket interface. Navigate with D-pad or stick, press A/Enter to
## buy, B/Esc/Backspace or the CLOSE button to leave. Works with mouse/touch.

signal close_requested
signal purchased(message: String, ok: bool)

var shop: ShopManager
var player: Player
var _shop_index: int = -1
var _root: Control
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
var _cash: Label
var _status: Label
var _rows_box: VBoxContainer
var _close_button: Button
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

	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -390.0
	_panel.offset_right = 390.0
	_panel.offset_top = -300.0
	_panel.offset_bottom = 300.0
	_panel.add_theme_stylebox_override("panel", _style(Color(0.035, 0.045, 0.06, 0.97), Color(0.95, 0.78, 0.36, 0.5), 1, 14))
	_root.add_child(_panel)

	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_panel.add_child(box)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.48))
	box.add_child(_title)

	_subtitle = Label.new()
	_subtitle.add_theme_font_size_override("font_size", 13)
	_subtitle.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94, 0.85))
	box.add_child(_subtitle)

	_cash = Label.new()
	_cash.add_theme_font_size_override("font_size", 17)
	_cash.add_theme_color_override("font_color", Color(0.58, 0.92, 0.64))
	box.add_child(_cash)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_rows_box)

	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 14)
	_status.add_theme_color_override("font_color", Color(0.96, 0.92, 0.74))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)

	var footer: Label = Label.new()
	footer.text = "D-pad / stick: choose  ·  A / Enter / tap: buy  ·  B / Esc: leave"
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.8, 0.84, 0.9, 0.7))
	box.add_child(footer)

	_close_button = Button.new()
	_close_button.text = "LEAVE SHOP  (B)"
	_close_button.add_theme_font_size_override("font_size", 15)
	_close_button.add_theme_stylebox_override("normal", _style(Color(0.10, 0.11, 0.13, 0.95), Color(1.0, 1.0, 1.0, 0.2), 1, 10))
	_close_button.add_theme_stylebox_override("hover", _style(Color(0.20, 0.16, 0.10, 0.95), Color(1.0, 0.76, 0.36, 0.9), 1, 10))
	_close_button.add_theme_stylebox_override("focus", _style(Color(0.20, 0.16, 0.10, 0.95), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
	_close_button.pressed.connect(func() -> void: close_requested.emit())
	box.add_child(_close_button)


func is_open() -> bool:
	return visible


func open_shop(index: int, shop_ref: ShopManager, player_ref: Player) -> void:
	shop = shop_ref
	player = player_ref
	_shop_index = index
	if shop == null or player == null or index < 0 or index >= shop.shop_count():
		return
	visible = true
	_status.text = ""
	_rebuild()
	if _first_button != null and is_instance_valid(_first_button):
		_first_button.call_deferred("grab_focus")


func close() -> void:
	visible = false
	_shop_index = -1


func _rebuild() -> void:
	for child: Node in _rows_box.get_children():
		child.queue_free()
	_first_button = null
	if shop == null or player == null or _shop_index < 0:
		return
	var kind: String = shop.spot_kind(_shop_index)
	var supermarket: bool = kind == "supermarket"
	_title.text = shop.spot_name(_shop_index).to_upper()
	_title.add_theme_color_override("font_color", Color(0.62, 0.95, 0.5) if supermarket else Color(1.0, 0.72, 0.34))
	_subtitle.text = ("SUPERMARKET  ·  Cold drinks, hot snacks" if supermarket else "GUN SHOP  ·  Firearms and ammunition") + "  ·  139 Cruikshank St is your home"
	_cash.text = "LIAM'S CASH  $%d" % player.cash
	var stock: Array[Dictionary] = shop.items(_shop_index)
	for item: Dictionary in stock:
		var button: Button = Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size = Vector2(0.0, 54.0)
		button.add_theme_font_size_override("font_size", 16)
		button.add_theme_color_override("font_color", Color(0.94, 0.96, 0.99))
		button.add_theme_color_override("font_focus_color", Color(1.0, 0.97, 0.88))
		button.add_theme_stylebox_override("normal", _style(Color(0.07, 0.085, 0.11, 0.92), Color(1.0, 1.0, 1.0, 0.10), 1, 10))
		button.add_theme_stylebox_override("hover", _style(Color(0.13, 0.12, 0.09, 0.96), Color(1.0, 0.76, 0.36, 0.6), 1, 10))
		button.add_theme_stylebox_override("pressed", _style(Color(0.24, 0.18, 0.08, 0.96), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
		button.add_theme_stylebox_override("focus", _style(Color(0.15, 0.13, 0.09, 0.96), Color(1.0, 0.76, 0.36, 0.95), 2, 10))
		button.pressed.connect(_on_buy.bind(String(item["id"])))
		_rows_box.add_child(button)
		_update_row(button, item)
		if _first_button == null:
			_first_button = button


func _item_text(item: Dictionary) -> String:
	var item_id: String = String(item["id"])
	var state: String = shop.item_state(_shop_index, item_id, player)
	var right: String = "$%d" % int(item["price"])
	if not state.is_empty():
		right += "   [%s]" % state
	return "%s   —   %s        %s" % [String(item["name"]), String(item["desc"]), right]


func _update_row(button: Button, item: Dictionary) -> void:
	button.text = _item_text(item)


func _on_buy(item_id: String) -> void:
	if shop == null or player == null or _shop_index < 0:
		return
	var result: Dictionary = shop.buy(_shop_index, item_id, player)
	var ok: bool = bool(result["ok"])
	var message: String = String(result["message"])
	_status.text = message
	_status.add_theme_color_override("font_color", Color(0.68, 0.95, 0.68) if ok else Color(1.0, 0.62, 0.52))
	_cash.text = "LIAM'S CASH  $%d" % player.cash
	# Refresh every row so ownership, reserve counts and Zombik count update.
	var stock: Array[Dictionary] = shop.items(_shop_index)
	for i in range(mini(stock.size(), _rows_box.get_child_count())):
		var child: Node = _rows_box.get_child(i)
		var button: Button = child as Button
		if button != null:
			_update_row(button, stock[i])
	purchased.emit(message, ok)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("map_close") or event.is_action_pressed("pause_game"):
		get_viewport().set_input_as_handled()
		close_requested.emit()
