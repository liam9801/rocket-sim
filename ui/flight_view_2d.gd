class_name FlightView2D
extends Control
## The flight seen from the side, drawn entirely with 2D canvas primitives.
##
## Nothing here uses meshes, materials, lights or a 3D camera: the vehicle is
## rebuilt from the assembled parts as flat shapes, so it is on screen even when
## the 3D renderer draws nothing. Sky, clouds, ground, pad and exhaust share the
## part-derived scale, so the stack keeps its real proportions (the hull is
## widened, because a real rocket is a very thin needle on a tall screen).

## Stack height as a fraction of the screen height.
const STACK_SCREEN_FRACTION := 0.56
## Side-view widening of the hull, in multiples of the true radius.
const WIDTH_EXAGGERATION := 2.4
## Fraction of the real pitch that is drawn, so a level stack stays on screen.
const TILT_EXAGGERATION := 0.5
## Where the tail sits, as a fraction of the screen height.
const BASE_SCREEN_FRACTION := 0.76
## Ground recede rate relative to the vehicle scale: the first few hundred metres
## stay visible instead of the horizon leaving the screen instantly.
const GROUND_COMPRESSION := 0.35
const SKY_BANDS := 44
const STAR_COUNT := 140
## Altitude the clouds stop being drawn at, in metres.
const CLOUD_CEILING_M := 9000.0

var vessel: FlightController

var _time: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE


## Connects the view to the vehicle whose parts it draws.
func bind(flight_controller: FlightController) -> void:
	vessel = flight_controller
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var altitude: float = 0.0
	var atmosphere: float = 70000.0
	if vessel != null:
		altitude = vessel.get_altitude_m()
		if vessel.planet != null:
			atmosphere = maxf(vessel.planet.atmosphere_height_m, 1000.0)
	var space: float = clampf(altitude / atmosphere, 0.0, 1.0)
	_draw_sky(space)
	_draw_stars(space)
	_draw_clouds(altitude)
	if vessel == null or vessel.parts.is_empty():
		_draw_placeholder()
		return
	_draw_ground(altitude)
	_draw_vehicle()


# --- Background ------------------------------------------------------------

## Day sky at sea level that darkens to space as the vehicle climbs.
func _draw_sky(space: float) -> void:
	var top: Color = Color(0.29, 0.52, 0.88).lerp(Color(0.004, 0.008, 0.030), space)
	var bottom: Color = Color(0.74, 0.86, 0.98).lerp(Color(0.015, 0.025, 0.060), space)
	var band_height: float = size.y / float(SKY_BANDS)
	for i in SKY_BANDS:
		var t: float = float(i) / float(SKY_BANDS - 1)
		draw_rect(
			Rect2(Vector2(0.0, float(i) * band_height), Vector2(size.x, band_height + 1.0)),
			bottom.lerp(top, t)
		)


func _draw_stars(space: float) -> void:
	var strength: float = clampf((space - 0.32) / 0.42, 0.0, 1.0)
	if strength <= 0.02:
		return
	var scale_factor: float = _ui_scale()
	for i in STAR_COUNT:
		var hashed: float = absf(sin(float(i) * 12.9898) * 43758.5453)
		var x: float = fposmod(hashed, 1.0) * size.x
		var y: float = fposmod(hashed * 7.31, 1.0) * size.y
		var twinkle: float = 0.70 + 0.30 * sin(_time * 1.7 + float(i) * 0.7)
		var alpha: float = clampf(strength * twinkle, 0.0, 1.0) * 0.8
		var radius: float = (0.8 + fposmod(hashed * 3.17, 1.0) * 1.4) * scale_factor
		draw_circle(Vector2(x, y), radius, Color(1.0, 1.0, 1.0, alpha))


## Cloud puffs that stream downwards as the vehicle climbs, so the climb reads
## even when the ground has already left the screen.
func _draw_clouds(altitude: float) -> void:
	var fade: float = clampf(1.0 - altitude / CLOUD_CEILING_M, 0.0, 1.0)
	if fade <= 0.02:
		return
	var span: float = 1500.0
	var phase: float = fposmod(altitude, span) / span
	var scale_factor: float = _ui_scale()
	for i in 6:
		var t: float = fposmod(phase + float(i) / 6.0, 1.0)
		var alpha: float = fade * 0.55 * sin(t * PI)
		if alpha <= 0.01:
			continue
		var y: float = lerpf(size.y * 1.15, -size.y * 0.15, t)
		var centre_x: float = fposmod(float(i) * 0.37 + 0.11, 1.0) * size.x
		var puff: float = (54.0 + float(i % 3) * 24.0) * scale_factor
		for j in 4:
			var offset := Vector2(
				(float(j) - 1.5) * puff * 0.85,
				sin(float(j) * 2.1 + float(i)) * puff * 0.16
			)
			draw_circle(
				Vector2(centre_x, y) + offset,
				puff * (0.62 + 0.10 * float(j % 2)),
				Color(1.0, 1.0, 1.0, alpha)
			)


# --- Ground ----------------------------------------------------------------

func _draw_ground(altitude: float) -> void:
	var scale_factor: float = _ui_scale()
	var base: Vector2 = _base_point()
	var ground_y: float = base.y + altitude * _pixels_per_metre() * GROUND_COMPRESSION
	if ground_y > size.y + 60.0 * scale_factor:
		return
	if ground_y < size.y:
		draw_rect(
			Rect2(Vector2(0.0, ground_y), Vector2(size.x, size.y - ground_y)),
			Color(0.19, 0.26, 0.17)
		)
		draw_rect(
			Rect2(Vector2(0.0, ground_y), Vector2(size.x, 5.0 * scale_factor)),
			Color(0.13, 0.18, 0.12)
		)
		for i in 6:
			var band_y: float = ground_y + (float(i) + 1.0) * 26.0 * scale_factor
			draw_rect(
				Rect2(Vector2(0.0, band_y), Vector2(size.x, 12.0 * scale_factor)),
				Color(0.17, 0.23, 0.15, 0.75)
			)

	# Launch pad directly under the tail.
	var pad_width: float = 150.0 * scale_factor
	var pad_rect := Rect2(
		Vector2(base.x - pad_width * 0.5, ground_y - 16.0 * scale_factor),
		Vector2(pad_width, 20.0 * scale_factor)
	)
	draw_rect(pad_rect, Color(0.36, 0.38, 0.41))
	draw_rect(
		Rect2(pad_rect.position, Vector2(pad_rect.size.x, 4.0 * scale_factor)),
		Color(0.55, 0.57, 0.60)
	)
	_draw_tower(Vector2(base.x - pad_width * 0.5 - 30.0 * scale_factor, ground_y), scale_factor)


## Service tower beside the pad, drawn in the same scale as the stack.
func _draw_tower(foot: Vector2, scale_factor: float) -> void:
	var height: float = 62.0 * _pixels_per_metre()
	var width: float = 26.0 * scale_factor
	var colour := Color(0.52, 0.55, 0.60, 0.95)
	var brace := Color(0.44, 0.47, 0.52, 0.85)
	var thickness: float = maxf(1.0, 2.0 * scale_factor)
	var top: float = foot.y - height
	draw_line(foot, Vector2(foot.x, top), colour, thickness)
	draw_line(Vector2(foot.x + width, foot.y), Vector2(foot.x + width, top), colour, thickness)
	var rungs: int = 8
	for i in rungs + 1:
		var t: float = float(i) / float(rungs)
		var y: float = lerpf(foot.y, top, t)
		draw_line(Vector2(foot.x, y), Vector2(foot.x + width, y), colour, thickness)
		if i < rungs:
			var next_y: float = lerpf(foot.y, top, float(i + 1) / float(rungs))
			draw_line(Vector2(foot.x, y), Vector2(foot.x + width, next_y), brace, thickness)
			draw_line(Vector2(foot.x + width, y), Vector2(foot.x, next_y), brace, thickness)


# --- Vehicle ---------------------------------------------------------------

func _draw_vehicle() -> void:
	var ppm: float = _pixels_per_metre()
	var base: Vector2 = _base_point()
	var tilt: float = deg_to_rad(clampf(vessel.get_pitch_from_vertical_deg(), 0.0, 90.0)) * TILT_EXAGGERATION
	# Drawing space: x is metres across, y is metres up (so drawn as negative y),
	# rotated about the tail so the gravity turn visibly leans the stack over.
	draw_set_transform(base, tilt, Vector2.ONE)
	for part in vessel.parts:
		_draw_part(part, ppm)
	_draw_flame(ppm)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_part(part: RocketPart, ppm: float) -> void:
	var data: PartData = part.data
	if data == null:
		return
	var centre_x: float = part.position.x * ppm * WIDTH_EXAGGERATION
	var bottom_y: float = -part.position.y * ppm
	var height: float = data.height_m * ppm
	var half_width: float = maxf(data.radius_m * ppm * WIDTH_EXAGGERATION, 5.0)
	var top_y: float = bottom_y - height
	if part is EnginePart:
		_draw_engine(part, centre_x, bottom_y, height, half_width)
		return

	var body: Color = data.body_color
	var accent: Color = data.accent_color
	draw_rect(
		Rect2(Vector2(centre_x - half_width, top_y), Vector2(half_width * 2.0, height)),
		body.darkened(0.16)
	)
	# A lit strip down one side reads as a cylinder instead of a flat slab.
	draw_rect(
		Rect2(Vector2(centre_x - half_width * 0.35, top_y), Vector2(half_width * 0.7, height)),
		body.lightened(0.14)
	)
	var band: float = maxf(minf(4.0, height * 0.06), 2.0)
	draw_rect(
		Rect2(Vector2(centre_x - half_width, bottom_y - band), Vector2(half_width * 2.0, band)),
		accent
	)
	draw_rect(
		Rect2(Vector2(centre_x - half_width, top_y), Vector2(half_width * 2.0, band)),
		accent
	)
	# Outline, so a dark part still reads against a dark sky.
	draw_rect(
		Rect2(Vector2(centre_x - half_width, top_y), Vector2(half_width * 2.0, height)),
		Color(0.02, 0.03, 0.05, 0.50),
		false,
		maxf(1.0, _ui_scale())
	)
	if part is CommandPodPart:
		_draw_nose(centre_x, top_y, half_width, height, body)


func _draw_engine(part: RocketPart, centre_x: float, bottom_y: float, height: float, half_width: float) -> void:
	var data: PartData = part.data
	if data == null:
		return
	var bell_height: float = height * 0.86
	var bell_top: float = bottom_y - bell_height
	var plate_height: float = maxf(height - bell_height, 2.0)
	draw_rect(
		Rect2(
			Vector2(centre_x - half_width, bell_top - plate_height),
			Vector2(half_width * 2.0, plate_height + 1.0)
		),
		data.accent_color.darkened(0.08)
	)
	var bells: int = maxi(data.engine_count, 1)
	if bells <= 1:
		_draw_bell(centre_x, bell_top, bottom_y, half_width)
		return
	var offsets: Array[float] = [-0.58, 0.0, 0.58]
	for i in mini(bells, 3):
		_draw_bell(centre_x + offsets[i] * half_width, bell_top, bottom_y, half_width * 0.55)


func _draw_bell(centre_x: float, top_y: float, bottom_y: float, half_width: float) -> void:
	var points := PackedVector2Array([
		Vector2(centre_x - half_width * 0.28, top_y),
		Vector2(centre_x + half_width * 0.28, top_y),
		Vector2(centre_x + half_width * 0.46, bottom_y),
		Vector2(centre_x - half_width * 0.46, bottom_y),
	])
	draw_colored_polygon(points, Color(0.30, 0.31, 0.34))
	draw_line(
		Vector2(centre_x - half_width * 0.28, top_y),
		Vector2(centre_x + half_width * 0.28, top_y),
		Color(0.55, 0.56, 0.60),
		maxf(1.0, _ui_scale())
	)


## Capsule and nose cone on top of a crewed part.
func _draw_nose(centre_x: float, top_y: float, half_width: float, height: float, colour: Color) -> void:
	var nose_height: float = height * 0.34
	var points := PackedVector2Array([
		Vector2(centre_x - half_width * 0.42, top_y),
		Vector2(centre_x + half_width * 0.42, top_y),
		Vector2(centre_x, top_y - nose_height),
	])
	draw_colored_polygon(points, colour.lightened(0.08))
	draw_line(
		Vector2(centre_x, top_y - nose_height),
		Vector2(centre_x, top_y - nose_height - height * 0.16),
		Color(0.68, 0.70, 0.74),
		maxf(1.0, _ui_scale())
	)


## Exhaust under the lowest engine while the vehicle is burning.
func _draw_flame(ppm: float) -> void:
	if vessel == null or vessel.destroyed:
		return
	var throttle: float = vessel.throttle
	if throttle <= 0.02:
		return
	var lowest: float = INF
	for part in vessel.parts:
		if part is EnginePart:
			lowest = minf(lowest, part.position.y)
	if lowest == INF:
		return
	var exit_y: float = -lowest * ppm
	var flicker: float = 0.84 + 0.16 * sin(_time * 44.0)
	var length: float = (5.0 + 16.0 * throttle) * flicker * ppm
	var half_width: float = maxf(vessel.get_stack_radius() * ppm * WIDTH_EXAGGERATION * 0.8, 5.0)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-half_width, exit_y),
			Vector2(half_width, exit_y),
			Vector2(0.0, exit_y + length),
		]),
		Color(1.0, 0.52, 0.14, 0.55)
	)
	draw_colored_polygon(
		PackedVector2Array([
			Vector2(-half_width * 0.45, exit_y),
			Vector2(half_width * 0.45, exit_y),
			Vector2(0.0, exit_y + length * 0.68),
		]),
		Color(1.0, 0.94, 0.74, 0.90)
	)
	draw_circle(Vector2(0.0, exit_y), half_width * 1.5, Color(1.0, 0.72, 0.32, 0.22))


func _draw_placeholder() -> void:
	var font: Font = ThemeDB.fallback_font
	var message := "NO VEHICLE"
	var font_size: int = int(round(20.0 * _ui_scale()))
	var width: float = font.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(
		font,
		Vector2(size.x * 0.5 - width * 0.5, size.y * 0.5),
		message,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1.0,
		font_size,
		Color(0.90, 0.95, 1.0, 0.90)
	)


# --- Scale helpers ---------------------------------------------------------

func _ui_scale() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 800.0), 0.55, 2.2)


func _pixels_per_metre() -> float:
	if vessel == null:
		return 1.0
	return (size.y * STACK_SCREEN_FRACTION) / maxf(vessel.get_stack_height(), 1.0)


func _base_point() -> Vector2:
	return Vector2(size.x * 0.5, size.y * BASE_SCREEN_FRACTION)
