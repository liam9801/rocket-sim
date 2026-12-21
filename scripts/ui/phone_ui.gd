class_name PhoneUI
extends Control
## Liam's in-game phone shown with D-pad up (or M). Shows the time, weather,
## the street you are on, his cash and short messages.

var player: Player
var sky: SkyController
var mission: MissionManager
## True when the on-screen touch buttons are on: adds a touch close hint.
var touch_hint: bool = false

var _street: String = "Port Melbourne"
var _timer: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	set_process(true)


func _process(delta: float) -> void:
	if not visible:
		return
	_timer -= delta
	if _timer <= 0.0:
		_timer = 0.4
		if player != null:
			var hit: Dictionary = WorldData.nearest_road(Vector2(player.global_position.x, player.global_position.z), 80.0)
			if not hit.is_empty():
				var road: RoadData = hit["road"] as RoadData
				_street = road.road_name if not road.road_name.is_empty() else road.display_class()
			else:
				_street = WorldData.world_name
	queue_redraw()


func _style(bg: Color, border: Color, radius: int, border_width: int) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	return style


## Top-left corner of the phone body. With the touch buttons on, the right
## side belongs to the on-screen buttons, so the phone moves to the top centre
## and PHONE (and USE) stay visible.
func _panel_origin() -> Vector2:
	var w: float = 310.0
	var h: float = 560.0
	var x: float = size.x - w - 30.0
	var y: float = maxf(22.0, (size.y - h) * 0.5 - 34.0)
	if touch_hint:
		x = maxf(16.0, (size.x - w) * 0.5)
		y = 74.0
	return Vector2(x, y)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	var w: float = 310.0
	var h: float = 560.0
	var origin: Vector2 = _panel_origin()
	var x: float = origin.x
	var y: float = origin.y
	draw_style_box(_style(Color(0.035, 0.04, 0.05, 0.96), Color(1.0, 1.0, 1.0, 0.2), 30, 2), Rect2(x, y, w, h))
	var sx: float = x + 14.0
	var sy: float = y + 14.0
	var sw: float = w - 28.0
	var sh: float = h - 28.0
	draw_style_box(_style(Color(0.055, 0.085, 0.125, 0.98), Color(0.4, 0.6, 0.82, 0.22), 22, 1), Rect2(sx, sy, sw, sh))

	# status bar
	var hours: int = 0
	var minutes: int = 0
	var weather: String = "CLEAR"
	var night: bool = false
	if sky != null:
		hours = int(floor(sky.time_of_day))
		minutes = int(floor((sky.time_of_day - float(hours)) * 60.0))
		weather = sky.weather_name()
		night = sky.is_night()
	draw_string(font, Vector2(sx + 22.0, sy + 34.0), "LIAM'S PHONE · PORT MELBOURNE", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.98, 0.82, 0.4, 0.95))
	draw_string(font, Vector2(sx + sw - 92.0, sy + 34.0), "LTE  ▮▮▮", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.8, 0.88, 0.95, 0.7))

	# clock
	draw_string(font, Vector2(sx + 22.0, sy + 108.0), "%02d:%02d" % [hours, minutes], HORIZONTAL_ALIGNMENT_LEFT, -1.0, 56, Color(0.96, 0.97, 0.99))
	draw_string(font, Vector2(sx + 24.0, sy + 136.0), ("NIGHT" if night else "DAY") + "  ·  " + weather, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 14, Color(0.68, 0.82, 0.95, 0.9))

	# cards
	var card_x: float = sx + 18.0
	var card_w: float = sw - 36.0
	var card_y: float = sy + 166.0
	draw_style_box(_style(Color(0.09, 0.13, 0.18, 0.95), Color(1.0, 1.0, 1.0, 0.08), 14, 1), Rect2(card_x, card_y, card_w, 78.0))
	draw_string(font, Vector2(card_x + 16.0, card_y + 26.0), "LOCATION", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.6, 0.72, 0.85, 0.8))
	draw_string(font, Vector2(card_x + 16.0, card_y + 56.0), _street, HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 20, Color(0.95, 0.96, 0.98))

	card_y += 92.0
	draw_style_box(_style(Color(0.09, 0.13, 0.18, 0.95), Color(1.0, 1.0, 1.0, 0.08), 14, 1), Rect2(card_x, card_y, card_w, 78.0))
	draw_string(font, Vector2(card_x + 16.0, card_y + 26.0), "CASH", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.6, 0.72, 0.85, 0.8))
	var cash: int = player.cash if player != null else 0
	draw_string(font, Vector2(card_x + 16.0, card_y + 56.0), "$%d" % cash, HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 22, Color(0.62, 0.92, 0.68))

	card_y += 92.0
	draw_style_box(_style(Color(0.09, 0.13, 0.18, 0.95), Color(1.0, 1.0, 1.0, 0.08), 14, 1), Rect2(card_x, card_y, card_w, 128.0))
	draw_string(font, Vector2(card_x + 16.0, card_y + 24.0), "MESSAGES", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, Color(0.6, 0.72, 0.85, 0.8))
	if mission != null and mission.step != MissionManager.STEP_NONE:
		draw_string(font, Vector2(card_x + 16.0, card_y + 44.0), mission.mission_title(), HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 12, Color(0.98, 0.82, 0.4, 0.95))
		draw_multiline_string(font, Vector2(card_x + 16.0, card_y + 63.0), mission.mission_text(), HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 13, 3, Color(0.93, 0.95, 0.97))
		var contact: String = "Finn & Oscar: GYG, Bay Street"
		if mission.step >= MissionManager.STEP_ISHAAN_MEET:
			contact = "Ishaan: Station Pier"
		draw_string(font, Vector2(card_x + 16.0, card_y + 116.0), contact, HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 11, Color(0.7, 0.76, 0.84, 0.75))
	else:
		draw_string(font, Vector2(card_x + 16.0, card_y + 52.0), "Liam, you are in Port Melbourne.", HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 14, Color(0.93, 0.95, 0.97))
		draw_string(font, Vector2(card_x + 16.0, card_y + 76.0), "Rob the $ shops for quick cash.", HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 13, Color(0.7, 0.76, 0.84, 0.85))
		draw_string(font, Vector2(card_x + 16.0, card_y + 96.0), "Lose the cops to clear stars.", HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 13, Color(0.7, 0.76, 0.84, 0.85))
		draw_string(font, Vector2(card_x + 16.0, card_y + 116.0), "View opens the map on your minimap.", HORIZONTAL_ALIGNMENT_LEFT, card_w - 32.0, 11, Color(0.7, 0.76, 0.84, 0.7))

	if touch_hint:
		draw_string(font, Vector2(sx, sy + sh - 32.0), "D-pad up / M opens  ·  B or Y closes", HORIZONTAL_ALIGNMENT_CENTER, sw, 11, Color(0.75, 0.82, 0.9, 0.62))
		draw_string(font, Vector2(sx, sy + sh - 14.0), "Touch: tap PHONE again to close", HORIZONTAL_ALIGNMENT_CENTER, sw, 11, Color(0.98, 0.82, 0.4, 0.88))
	else:
		draw_string(font, Vector2(sx, sy + sh - 14.0), "D-pad up / M opens  ·  B or Y closes", HORIZONTAL_ALIGNMENT_CENTER, sw, 11, Color(0.75, 0.82, 0.9, 0.55))
