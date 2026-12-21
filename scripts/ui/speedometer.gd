class_name Speedometer
extends Control
## Analogue speedo with an inner rev counter, digital speed readout, gear badge
## and status lamps.

const MAX_SPEED: float = 280.0
const START_ANGLE: float = 150.0
const SWEEP: float = 240.0

var car: Car
## Pause-menu SPEEDO setting: display mph instead of km/h.
var mph: bool = false

var _pulse: float = 0.0
var _redraw_acc: float = 0.0


func display_speed(kmh: float) -> float:
	return kmh * 0.621371 if mph else kmh


func _ready() -> void:
	custom_minimum_size = Vector2(320.0, 320.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)


func _process(delta: float) -> void:
	_pulse = maxf(0.0, _pulse - delta * 3.0)
	_redraw_acc += delta
	if _redraw_acc >= 0.04:
		_redraw_acc = 0.0
		queue_redraw()


func _draw() -> void:
	if car == null:
		return
	var font: Font = ThemeDB.fallback_font
	var centre: Vector2 = Vector2(size.x * 0.5, size.y * 0.52)
	var radius: float = minf(size.x, size.y) * 0.44

	# dial face
	draw_circle(centre, radius * 1.06, Color(0.02, 0.03, 0.04, 0.62))
	draw_arc(centre, radius * 1.06, 0.0, TAU, 64, Color(1.0, 1.0, 1.0, 0.10), 2.0, true)

	# speed sweep track
	draw_arc(centre, radius, deg_to_rad(START_ANGLE), deg_to_rad(START_ANGLE + SWEEP), 96,
		Color(1.0, 1.0, 1.0, 0.10), 8.0, true)

	var speed_fraction: float = clampf(car.speed_kmh / MAX_SPEED, 0.0, 1.0)
	var hot: bool = speed_fraction > 0.72
	var speed_color: Color = Color(0.98, 0.55, 0.18).lerp(Color(0.98, 0.20, 0.18), clampf((speed_fraction - 0.72) / 0.28, 0.0, 1.0))
	if not hot:
		speed_color = Color(0.92, 0.93, 0.95)
	draw_arc(centre, radius, deg_to_rad(START_ANGLE), deg_to_rad(START_ANGLE + SWEEP * speed_fraction), 96, speed_color, 8.0, true)

	# ticks
	for i in range(15):
		var t: float = float(i) / 14.0
		var angle: float = deg_to_rad(START_ANGLE + SWEEP * t)
		var dir: Vector2 = Vector2(cos(angle), sin(angle))
		var inner: Vector2 = centre + dir * (radius - 16.0)
		var outer: Vector2 = centre + dir * (radius - 6.0)
		draw_line(inner, outer, Color(1.0, 1.0, 1.0, 0.35), 2.0, true)
		var label_pos: Vector2 = centre + dir * (radius - 34.0) - Vector2(12.0, -5.0)
		draw_string(font, label_pos, str(int(roundf(display_speed(t * MAX_SPEED)))), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 11,
			Color(1.0, 1.0, 1.0, 0.45))

	# rev counter ring
	var rev_fraction: float = clampf(car.rpm / Car.REDLINE_RPM, 0.0, 1.0)
	var rev_color: Color = Color(0.55, 0.78, 1.0).lerp(Color(1.0, 0.25, 0.15), clampf((rev_fraction - 0.72) / 0.28, 0.0, 1.0))
	draw_arc(centre, radius * 0.86, deg_to_rad(START_ANGLE), deg_to_rad(START_ANGLE + SWEEP * rev_fraction), 80, rev_color, 3.5, true)

	# needle
	var needle_angle: float = deg_to_rad(START_ANGLE + SWEEP * speed_fraction)
	var needle_dir: Vector2 = Vector2(cos(needle_angle), sin(needle_angle))
	draw_line(centre - needle_dir * 12.0, centre + needle_dir * (radius * 0.9), Color(1.0, 0.35, 0.22), 4.0, true)
	draw_circle(centre, 7.0, Color(0.95, 0.35, 0.22))

	# digital speed
	var speed_text: String = str(int(roundf(display_speed(car.speed_kmh))))
	draw_string(font, centre + Vector2(-90.0, 34.0), speed_text, HORIZONTAL_ALIGNMENT_CENTER, 180.0, 56, Color(1.0, 1.0, 1.0, 0.95))
	draw_string(font, centre + Vector2(-60.0, 56.0), "mph" if mph else "km/h", HORIZONTAL_ALIGNMENT_CENTER, 120.0, 13, Color(1.0, 1.0, 1.0, 0.5))

	# gear badge
	var gear_rect: Rect2 = Rect2(centre + Vector2(44.0, 44.0), Vector2(34.0, 30.0))
	draw_rect(gear_rect, Color(0.05, 0.06, 0.08, 0.85), true)
	draw_rect(gear_rect, Color(1.0, 1.0, 1.0, 0.18), false, 1.0)
	draw_string(font, gear_rect.position + Vector2(0.0, 22.0), car.gear_label(), HORIZONTAL_ALIGNMENT_CENTER, gear_rect.size.x, 18,
		Color(0.98, 0.82, 0.35))

	# surface + handbrake lamps
	var surface_text: String = car.surface_label.to_upper()
	var surface_color: Color = Color(0.75, 0.85, 0.95) if car.surface_label == "asphalt" else Color(0.95, 0.78, 0.4)
	draw_string(font, centre + Vector2(-70.0, radius * 0.72), surface_text, HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, surface_color)
	if car.handbrake:
		draw_string(font, centre + Vector2(-70.0, radius * 0.74 + 16.0), "HANDBRAKE", HORIZONTAL_ALIGNMENT_CENTER, 140.0, 11, Color(1.0, 0.35, 0.25))
	if car.headlights_on:
		draw_string(font, centre + Vector2(-90.0, radius * 0.52), "LIGHTS", HORIZONTAL_ALIGNMENT_CENTER, 60.0, 10, Color(0.6, 0.85, 1.0))
