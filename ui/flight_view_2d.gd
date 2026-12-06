class_name FlightView2D
extends Control
## The flight seen from the side, drawn entirely with 2D canvas primitives.
##
## Nothing here uses meshes, materials, lights or a 3D camera: the vehicle is
## rebuilt from the assembled parts as shaded shapes, so it is on screen even
## when the 3D renderer draws nothing.
##
## Everything shares the part-derived scale, so the stack keeps its real
## proportions (the hull is widened, because a real rocket is a very thin needle
## on a tall screen) and the world moves the way it would in a real launch:
##
## * the ground falls away below the tail,
## * cloud layers sit at real altitudes and sweep down past the hull as the
##   stack climbs through them,
## * the sky takes the reference body's own colours, so Mars is butterscotch and
##   the Moon is black with stars,
## * the sky above shows the Sun and the other bodies, phase-lit, at their real
##   angular size (slightly enlarged so a planet is more than a pixel),
## * the hull heats up, glows and finally fails on a bad entry,
## * a crash throws debris, smoke and fire instead of silently vanishing.

## Stack height as a fraction of the screen height.
const STACK_SCREEN_FRACTION := 0.50
## Side-view widening of the hull, in multiples of the true radius. A real stack
## is a needle, so it is drawn a little wide to stay readable on a tall screen -
## just not so wide that it reads as a bottle.
const WIDTH_EXAGGERATION := 1.85
## Fraction of the real pitch that is drawn, so a level stack stays on screen.
const TILT_EXAGGERATION := 0.55
## Where the tail sits, as a fraction of the screen height.
const BASE_SCREEN_FRACTION := 0.74
## Ground recede rate relative to the vehicle scale: the first few hundred metres
## stay visible instead of the horizon leaving the screen instantly.
const GROUND_COMPRESSION := 0.35
const SKY_BANDS := 28
const STAR_COUNT := 120
## Altitude the cloud bank stops being drawn at, in metres.
const CLOUD_CEILING_M := 9000.0
## Cloud layers at their real altitudes. Each one is projected with the vehicle
## scale, so a layer passes the hull at the altitude it is drawn for.
const CLOUD_LAYERS_M: Array[float] = [900.0, 2100.0, 4200.0, 7000.0]
## Horizontal colour samples across a hull section. Every one is a vertex
## colour on a single Gouraud strip, which is what keeps the cylinder smooth.
const HULL_SHADE_STOPS := 10
## Rows used to build a nose cone's curved profile.
const NOSE_PROFILE_STEPS := 8
const PROFILE_OGIVE := 0
const PROFILE_CAPSULE := 1
## Spacing of the panel seams down a tank, in metres.
const SEAM_SPACING_M := 3.2
## Light direction in the cross-section, pointing from the hull towards the sun.
const LIGHT_DIR := Vector2(-0.55, 0.835)
## How much larger than real a body is drawn in the sky, so it reads as a world.
const BODY_SKY_EXAGGERATION := 3.0
const CRASH_FIREBALL_S := 2.6
const CRASH_DEBRIS_COUNT := 28
const CRASH_MAX_PUFFS := 46

var vessel: FlightController

var _time: float = 0.0
var _rng := RandomNumberGenerator.new()
var _crash_age: float = -1.0
var _crash_speed: float = 0.0
## Altitude at the moment of the loss: a burn-up happens in the air, not on the
## ground, so no crater is drawn there.
var _crash_altitude_m: float = 0.0
var _smoke_timer: float = 0.0
var _debris: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _font: Font
## Measured body-label widths, so the label is not re-shaped every frame.
var _label_widths: Dictionary = {}

# Scratch buffers, reused every frame so the hull does not churn allocations.
var _hull_points := PackedVector2Array()
var _hull_colors := PackedColorArray()
var _spec_points := PackedVector2Array()
var _spec_colors := PackedColorArray()
var _cone_points := PackedVector2Array()
var _cone_lit := PackedVector2Array()
var _cone_outline := PackedVector2Array()
var _bell_points := PackedVector2Array()
var _bell_inner := PackedVector2Array()
var _fin_points := PackedVector2Array()
var _fin_outline := PackedVector2Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	_rng.seed = 20260706
	_font = ThemeDB.fallback_font


## Connects the view to the vehicle whose parts it draws.
func bind(flight_controller: FlightController) -> void:
	vessel = flight_controller
	_crash_age = -1.0
	_debris.clear()
	_puffs.clear()
	_sparks.clear()
	if vessel != null and not vessel.crashed.is_connected(_on_crashed):
		vessel.crashed.connect(_on_crashed)
	queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	_advance_effects(delta)
	queue_redraw()


func _on_crashed(_body_name: String, impact_speed_mps: float) -> void:
	_crash_age = 0.0
	_crash_speed = impact_speed_mps
	_crash_altitude_m = vessel.get_altitude_m() if vessel != null else 0.0
	_spawn_crash()


# --- Frame ------------------------------------------------------------------

func _draw() -> void:
	if size.x < 1.0 or size.y < 1.0:
		return
	var altitude: float = 0.0
	var planet: PlanetData = null
	if vessel != null:
		planet = vessel.planet
		altitude = vessel.get_altitude_m()
	var has_air: bool = planet != null and planet.has_atmosphere()
	var ceiling: float = maxf(planet.atmosphere_height_m, 1000.0) if planet != null else 70000.0
	var space: float = 1.0
	if has_air:
		space = clampf(altitude / ceiling, 0.0, 1.0)

	_draw_sky(space, planet)
	_draw_stars(space, has_air)
	_draw_celestial_bodies(altitude)
	if has_air:
		_draw_cloud_bank(altitude)
		_draw_cloud_layers(altitude)
	if vessel == null or vessel.parts.is_empty():
		_draw_placeholder()
		_draw_effects()
		return
	_draw_ground(altitude, planet)
	if vessel.destroyed:
		_draw_effects()
		return
	_draw_vehicle()
	_draw_heat()
	_draw_effects()


# --- Sky --------------------------------------------------------------------

## Sky gradient from the body's own colours: blue on Earth, butterscotch on
## Mars, yellow under the Venusian cloud deck, black on an airless body. The
## whole gradient fades to space as the vehicle leaves the atmosphere.
func _draw_sky(space: float, planet: PlanetData) -> void:
	var top := Color(0.16, 0.38, 0.78)
	var bottom := Color(0.74, 0.86, 0.98)
	if planet != null:
		top = planet.sky_color
		bottom = planet.sky_horizon_color
	top = top.lerp(Color(0.004, 0.008, 0.030), space)
	bottom = bottom.lerp(Color(0.012, 0.020, 0.048), space)
	var band_height: float = size.y / float(SKY_BANDS)
	for i in SKY_BANDS:
		var t: float = float(i) / float(SKY_BANDS - 1)
		draw_rect(
			Rect2(Vector2(0.0, float(i) * band_height), Vector2(size.x, band_height + 1.0)),
			bottom.lerp(top, t)
		)


func _draw_stars(space: float, has_air: bool) -> void:
	var strength: float = 1.0 if not has_air else clampf((space - 0.30) / 0.42, 0.0, 1.0)
	if strength <= 0.02:
		return
	var scale_factor: float = _ui_scale()
	for i in STAR_COUNT:
		var hashed: float = absf(sin(float(i) * 12.9898) * 43758.5453)
		var x: float = fposmod(hashed, 1.0) * size.x
		var y: float = fposmod(hashed * 7.31, 1.0) * size.y
		var twinkle: float = 0.70 + 0.30 * sin(_time * 1.7 + float(i) * 0.7)
		var alpha: float = clampf(strength * twinkle, 0.0, 1.0) * 0.85
		var radius: float = (0.8 + fposmod(hashed * 3.17, 1.0) * 1.5) * scale_factor
		# A star is a couple of pixels wide: a square costs a fraction of a
		# tessellated circle and is indistinguishable at this size.
		draw_rect(Rect2(Vector2(x, y), Vector2(radius * 2.0, radius * 2.0)), Color(1.0, 1.0, 1.0, alpha))


## Sun and the world next to this one in the sky. Positions come from the real
## orbital state, so Earth hangs over the lunar horizon after a transfer and the
## Moon sits on Earth's horizon before it. Only the Sun, the parent body and the
## reference body's own moons are drawn: a coplanar system puts every planet on
## the same line, and a row of ten discs would read as clutter rather than sky.
## Called before the ground, which then covers anything below the horizon.
func _draw_celestial_bodies(altitude: float) -> void:
	if vessel == null or vessel.planet == null or vessel.system == null:
		return
	var planet: PlanetData = vessel.planet
	var scale_factor: float = _ui_scale()
	var up: Vector3 = vessel.get_up_direction()
	var east: Vector3 = vessel.get_east_direction()
	var ground_y: float = _base_point().y + altitude * _pixels_per_metre() * GROUND_COMPRESSION
	var sun_screen := Vector2(size.x * 0.5, -size.y)

	for body in vessel.system.bodies:
		if body == planet:
			continue
		var is_sun: bool = body.body_name == "Sol"
		var relevant: bool = is_sun or body == planet.parent_body or body.parent_body == planet
		if not relevant:
			continue
		var offset: Vector3 = vessel.system.relative_position(planet, body, vessel.system.time_s)
		var distance: float = offset.length()
		if distance <= body.radius_m * 1.5:
			continue
		var direction: Vector3 = offset / distance
		var elevation: float = asin(clampf(direction.dot(up), -1.0, 1.0))
		var screen := Vector2(
			size.x * 0.5 + direction.dot(east) * size.x * 0.42,
			ground_y - (maxf(elevation, 0.0) / (PI * 0.5)) * size.y * 0.62
		)
		var angular_radius: float = asin(clampf(body.radius_m / distance, 0.0, 1.0))
		var pixel_radius: float = angular_radius / (PI * 0.5) * size.y * 0.62
		if is_sun:
			sun_screen = screen
			pixel_radius *= 2.0
		else:
			pixel_radius *= BODY_SKY_EXAGGERATION
		pixel_radius = clampf(pixel_radius, 2.0 * scale_factor, size.y * 0.22)
		if elevation < -0.02:
			continue
		# The system is coplanar with the launch site's horizon, so a body is
		# drawn just above the horizon line instead of exactly on it.
		screen.y = minf(screen.y, ground_y - pixel_radius - 2.0 * scale_factor)
		if screen.y + pixel_radius < 0.0 or screen.x < -pixel_radius or screen.x > size.x + pixel_radius:
			continue
		if is_sun:
			draw_circle(screen, pixel_radius * 3.2, Color(1.0, 0.92, 0.70, 0.12))
			draw_circle(screen, pixel_radius * 1.9, Color(1.0, 0.88, 0.60, 0.24))
			draw_circle(screen, pixel_radius, Color(1.0, 0.96, 0.86, 0.98))
			continue

		draw_circle(screen, pixel_radius, body.surface_color)
		# Phase: shade the side away from the sun.
		var away: Vector2 = screen - sun_screen
		if away.length() > 0.001:
			draw_circle(
				screen + away.normalized() * pixel_radius * 0.75,
				pixel_radius * 0.95,
				Color(0.01, 0.012, 0.02, 0.90)
			)
		# A little atmosphere rim for the bodies that have one.
		if body.has_atmosphere():
			draw_arc(screen, pixel_radius * 1.06, 0.0, TAU, 32, Color(
				body.sky_horizon_color.r,
				body.sky_horizon_color.g,
				body.sky_horizon_color.b,
				0.45
			), maxf(1.0, 1.5 * scale_factor), true)
		if pixel_radius > 4.0 * scale_factor:
			var label: String = body.body_name.to_upper()
			var font_size: int = int(round(10.0 * scale_factor))
			var key: String = "%s:%d" % [label, font_size]
			var width: float = float(_label_widths.get(key, -1.0))
			if width < 0.0:
				width = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				_label_widths[key] = width
			draw_string(
				_font,
				Vector2(screen.x - width * 0.5, screen.y + pixel_radius + 14.0 * scale_factor),
				label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
				Color(0.90, 0.95, 1.0, 0.55)
			)


## One lit cloud puff with a shaded underside, so a bank reads as volume rather
## than a white smear.
func _draw_cloud_puff(centre: Vector2, radius: float, alpha: float) -> void:
	draw_circle(
		centre + Vector2(0.0, radius * 0.26),
		radius * 0.98,
		Color(0.56, 0.61, 0.69, alpha * 0.55)
	)
	draw_circle(centre, radius, Color(0.99, 0.99, 1.0, alpha))


## The distant cloud bank: the clouds a player sees from the pad. It slides down
## the screen as the stack climbs, which is the direction a cloud below a
## climbing rocket actually appears to move.
func _draw_cloud_bank(altitude: float) -> void:
	var fade: float = clampf(1.0 - altitude / CLOUD_CEILING_M, 0.0, 1.0)
	if fade <= 0.02:
		return
	var scale_factor: float = _ui_scale()
	var horizon: float = _base_point().y - 26.0 * scale_factor
	var drop: float = altitude * 0.055 * scale_factor
	var drift: float = _time * 6.0 * scale_factor
	for i in 8:
		var seed_value: float = float(i)
		var x: float = fposmod(seed_value * 191.0 + drift, size.x + 460.0 * scale_factor) - 230.0 * scale_factor
		var y: float = (
			horizon
			+ drop * (0.55 + 0.45 * fposmod(seed_value * 0.37, 1.0))
			+ fposmod(seed_value * 61.0, 34.0) * scale_factor
			- 18.0 * scale_factor
		)
		var radius: float = (22.0 + fposmod(seed_value * 29.0, 1.0) * 34.0) * scale_factor
		var alpha: float = fade * 0.42 * (0.65 + 0.35 * fposmod(seed_value * 0.71, 1.0))
		if alpha <= 0.01:
			continue
		for j in 3:
			_draw_cloud_puff(
				Vector2(x + (float(j) - 1.0) * radius * 0.95, y + sin(float(j) * 2.1 + seed_value) * radius * 0.14),
				radius * (0.68 + 0.10 * float(j % 2)),
				alpha
			)


## Cloud layers at real altitudes. The projection is the vehicle scale, so the
## layer at 900 m sweeps down past the hull exactly when the vehicle climbs
## through 900 m. Between layers nothing is drawn, as in the real atmosphere.
func _draw_cloud_layers(altitude: float) -> void:
	var ppm: float = _pixels_per_metre()
	var scale_factor: float = _ui_scale()
	var base: Vector2 = _base_point()
	for layer_index in CLOUD_LAYERS_M.size():
		var layer_altitude: float = CLOUD_LAYERS_M[layer_index]
		var dy: float = (altitude - layer_altitude) * ppm
		var y: float = base.y + dy
		if y < -340.0 * scale_factor or y > size.y + 340.0 * scale_factor:
			continue
		var drift: float = _time * (7.0 + 3.0 * float(layer_index)) * scale_factor
		var closeness: float = clampf(1.0 - absf(dy) / maxf(size.y, 1.0), 0.15, 1.0)
		for i in 4:
			var seed_value: float = float(i + layer_index * 5)
			var x: float = fposmod(seed_value * 263.0 + drift, size.x + 520.0 * scale_factor) - 260.0 * scale_factor
			var radius: float = (30.0 + 14.0 * fposmod(seed_value * 0.53, 1.0)) * scale_factor * closeness
			var alpha: float = 0.34 * closeness * (0.6 + 0.4 * fposmod(seed_value * 0.29, 1.0))
			var puff_y: float = y + fposmod(seed_value * 47.0, 30.0) * scale_factor - 15.0 * scale_factor
			for j in 3:
				_draw_cloud_puff(
					Vector2(x + (float(j) - 1.0) * radius * 0.95, puff_y + sin(float(j) + seed_value) * radius * 0.12),
					radius * (0.66 + 0.10 * float(j % 2)),
					alpha
				)


# --- Ground -----------------------------------------------------------------

func _draw_ground(altitude: float, planet: PlanetData) -> void:
	var scale_factor: float = _ui_scale()
	var base: Vector2 = _base_point()
	var ground_y: float = base.y + altitude * _pixels_per_metre() * GROUND_COMPRESSION
	if ground_y > size.y + 90.0 * scale_factor:
		return
	var ground := Color(0.19, 0.26, 0.17)
	var lip := Color(0.13, 0.18, 0.12)
	if planet != null:
		ground = planet.surface_color.darkened(0.56)
		lip = planet.surface_color.darkened(0.70)
	if ground_y < size.y:
		draw_rect(
			Rect2(Vector2(0.0, ground_y), Vector2(size.x, size.y - ground_y)),
			ground
		)
		draw_rect(
			Rect2(Vector2(0.0, ground_y), Vector2(size.x, 4.0 * scale_factor)),
			lip
		)
		# Ground texture: bands that also read as distance when the horizon falls.
		for i in 6:
			var band_y: float = ground_y + (float(i) + 1.0) * 30.0 * scale_factor
			draw_rect(
				Rect2(Vector2(0.0, band_y), Vector2(size.x, 11.0 * scale_factor)),
				Color(lip.r, lip.g, lip.b, 0.55)
			)
		_draw_ridges(ground_y, ground, scale_factor)
		draw_rect(
			Rect2(Vector2(0.0, ground_y), Vector2(size.x, 24.0 * scale_factor)),
			Color(planet.sky_horizon_color.r, planet.sky_horizon_color.g, planet.sky_horizon_color.b, 0.16) if planet != null else Color(0.8, 0.9, 1.0, 0.14)
		)

	var on_launch_site: bool = vessel != null and vessel.launch_planet != null and planet != null and vessel.launch_planet == planet
	if on_launch_site:
		_draw_pad(ground_y, scale_factor)
	if vessel != null and not vessel.destroyed and on_launch_site:
		_draw_pad_smoke(ground_y, scale_factor)


## Distant ridges on the horizon, in the body's own ground colour.
func _draw_ridges(ground_y: float, ground: Color, scale_factor: float) -> void:
	var ridge := ground.lightened(0.10)
	var far := ground.lightened(0.20)
	for i in 4:
		var x: float = size.x * (0.08 + 0.28 * float(i))
		var width: float = (150.0 + 70.0 * float(i % 2)) * scale_factor
		var height: float = (34.0 + 22.0 * float((i + 1) % 3)) * scale_factor
		draw_colored_polygon(
			PackedVector2Array([
				Vector2(x - width * 0.5, ground_y + 2.0),
				Vector2(x, ground_y - height),
				Vector2(x + width * 0.5, ground_y + 2.0),
			]),
			far if i % 2 == 0 else ridge
		)


func _draw_pad(ground_y: float, scale_factor: float) -> void:
	var base: Vector2 = _base_point()
	var pad_width: float = 150.0 * scale_factor
	# The apron top sits exactly on the ground line, so the tail stands on it.
	var pad_rect := Rect2(
		Vector2(base.x - pad_width * 0.5, ground_y),
		Vector2(pad_width, 18.0 * scale_factor)
	)
	draw_rect(pad_rect, Color(0.36, 0.38, 0.41))
	draw_rect(
		Rect2(pad_rect.position, Vector2(pad_rect.size.x, 3.0 * scale_factor)),
		Color(0.55, 0.57, 0.60)
	)
	# Flame trench mouth under the tail.
	draw_rect(
		Rect2(Vector2(base.x - 18.0 * scale_factor, ground_y - 6.0 * scale_factor), Vector2(36.0 * scale_factor, 8.0 * scale_factor)),
		Color(0.12, 0.12, 0.13)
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


## Steam rolling out from under the tail while the engines light.
func _draw_pad_smoke(ground_y: float, scale_factor: float) -> void:
	var throttle: float = vessel.throttle
	if throttle <= 0.04 or vessel.get_altitude_m() > 120.0:
		return
	var base: Vector2 = _base_point()
	for i in 9:
		var t: float = fposmod(_time * 0.32 + float(i) * 0.137, 1.0)
		var radius: float = (22.0 + 92.0 * t) * scale_factor
		var alpha: float = (1.0 - t) * 0.34 * throttle
		if alpha <= 0.01:
			continue
		var x: float = base.x + (float(i) - 4.0) * 26.0 * scale_factor * (0.6 + t)
		draw_circle(
			Vector2(x, ground_y - 8.0 * scale_factor - t * 34.0 * scale_factor),
			radius,
			Color(0.95, 0.95, 0.97, alpha)
		)


# --- Vehicle ----------------------------------------------------------------

func _draw_vehicle() -> void:
	var ppm: float = _pixels_per_metre()
	var base: Vector2 = _base_point() + _buffet_offset()
	_draw_ground_shadow(ppm)
	draw_set_transform(base, _tilt_radians(), Vector2.ONE)
	for part in vessel.parts:
		_draw_part(part, ppm)
	_draw_exhaust(ppm)
	_draw_plasma(ppm)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Soft contact shadow under the tail while the stack is still near the ground.
func _draw_ground_shadow(ppm: float) -> void:
	if vessel == null or vessel.planet == null:
		return
	var altitude: float = vessel.get_altitude_m()
	if altitude < 0.0 or altitude > 90.0:
		return
	var fade: float = clampf(1.0 - altitude / 90.0, 0.0, 1.0)
	if fade <= 0.02:
		return
	var base: Vector2 = _base_point()
	var centre := Vector2(base.x, base.y + altitude * ppm * GROUND_COMPRESSION)
	var width: float = maxf(vessel.get_stack_radius() * ppm * WIDTH_EXAGGERATION * 3.6, 40.0)
	draw_set_transform(centre, 0.0, Vector2(1.0, 0.30))
	draw_circle(Vector2.ZERO, width * 0.5, Color(0.0, 0.0, 0.0, 0.28 * fade))
	draw_circle(Vector2.ZERO, width * 0.30, Color(0.0, 0.0, 0.0, 0.20 * fade))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Pitch drawn in the side view, with a little buffet while the airframe is
## pushed hard, so max-Q is something you can see.
func _tilt_radians() -> float:
	var pitch: float = clampf(vessel.get_pitch_from_vertical_deg(), 0.0, 115.0)
	var buffet: float = 0.0
	if vessel.dynamic_pressure_pa > 20000.0:
		buffet = sin(_time * 61.0) * 0.004 * clampf(vessel.dynamic_pressure_pa / 60000.0, 0.0, 1.5)
	return deg_to_rad(pitch) * TILT_EXAGGERATION + buffet


func _buffet_offset() -> Vector2:
	if vessel.dynamic_pressure_pa <= 25000.0 or vessel.destroyed:
		return Vector2.ZERO
	var amount: float = clampf(vessel.dynamic_pressure_pa / 90000.0, 0.0, 1.0) * 1.8 * _ui_scale()
	return Vector2(sin(_time * 83.0) * amount, cos(_time * 71.0) * amount * 0.4)


func _draw_part(part: RocketPart, ppm: float) -> void:
	var data: PartData = part.data
	if data == null:
		return
	# Radial parts mounted directly behind or in front of the core are hidden by
	# the hull in this elevation, so drawing them would look like a second stack.
	if data.radial and absf(part.position.x) < 0.35 and not (part is LandingLegPart):
		return
	var bottom_y: float = -part.position.y * ppm
	var height: float = maxf(data.height_m * ppm, 1.0)
	var half_width: float = maxf(data.radius_m * ppm * WIDTH_EXAGGERATION, 3.0)
	var centre_x: float = part.position.x * ppm * WIDTH_EXAGGERATION
	var outward: float = -1.0 if part.position.x < 0.0 else 1.0



	if part is SideBoosterPart:
		_draw_booster(data, centre_x, bottom_y, height, half_width, outward)
	elif part is LandingLegPart:
		_draw_leg(part, centre_x, bottom_y, height, half_width, outward)
	elif part is RadialFinPart:
		_draw_fin(data, centre_x, bottom_y, height, half_width, outward)
	elif part is EnginePart:
		_draw_engine(part, centre_x, bottom_y, height, half_width)
	elif part is FairingPart:
		_draw_fairing(data, centre_x, bottom_y, height, half_width)
	elif part is CommandPodPart:
		_draw_capsule(data, centre_x, bottom_y, height, half_width)
	elif part is DecouplerPart:
		_draw_interstage(data, centre_x, bottom_y, height, half_width)
	else:
		_draw_tank(data, centre_x, bottom_y, height, half_width, ppm)


## Cylindrical shading: a surface lit by the sun from the upper left. The curve
## puts a bright face just left of centre, a clear terminator and a genuinely
## dark limb, which is what makes a flat rectangle read as a round tank.
func _shade(colour: Color, nx: float) -> Color:
	var nz: float = sqrt(maxf(1.0 - nx * nx, 0.0))
	var lambert: float = maxf(LIGHT_DIR.x * nx + LIGHT_DIR.y * nz, 0.0)
	var lit: float = pow(lambert, 0.80)
	# A little bounced light keeps the shadow side from going pure black.
	var ambient: float = 0.16 + 0.05 * (1.0 - nz)
	var shade: float = ambient + 0.92 * lit
	if shade >= 1.0:
		return colour.lightened(clampf((shade - 1.0) * 1.6, 0.0, 0.24))
	return colour.darkened(clampf((1.0 - shade) * 1.55, 0.0, 0.82))


## One Gouraud strip across a hull section: eleven colour samples, no visible
## banding, still a single draw call.
func _draw_shaded_rect(left: float, top: float, width: float, height: float, colour: Color) -> void:
	if width <= 0.0 or height <= 0.0:
		return
	var count: int = HULL_SHADE_STOPS + 1
	var total: int = count * 2
	if _hull_points.size() != total:
		_hull_points.resize(total)
		_hull_colors.resize(total)
	var bottom: float = top + height
	for i in count:
		var t: float = float(i) / float(HULL_SHADE_STOPS)
		var sample: Color = _shade(colour, -1.0 + 2.0 * t)
		_hull_points[i] = Vector2(left + width * t, top)
		_hull_colors[i] = sample
		_hull_points[total - 1 - i] = Vector2(left + width * t, bottom)
		_hull_colors[total - 1 - i] = sample
	draw_polygon(_hull_points, _hull_colors)


## A soft highlight running down the lit face, as one Gouraud hexagon.
func _specular_band(centre_x: float, half_width: float, top: float, height: float, alpha: float) -> void:
	if half_width <= 0.0 or height <= 0.0 or alpha <= 0.0:
		return
	if _spec_points.size() != 6:
		_spec_points.resize(6)
		_spec_colors.resize(6)
	var bright := Color(1.0, 1.0, 1.0, alpha)
	var clear := Color(1.0, 1.0, 1.0, 0.0)
	var bottom: float = top + height
	_spec_points[0] = Vector2(centre_x - half_width, top)
	_spec_points[1] = Vector2(centre_x, top)
	_spec_points[2] = Vector2(centre_x + half_width, top)
	_spec_points[3] = Vector2(centre_x + half_width, bottom)
	_spec_points[4] = Vector2(centre_x, bottom)
	_spec_points[5] = Vector2(centre_x - half_width, bottom)
	_spec_colors[0] = clear
	_spec_colors[1] = bright
	_spec_colors[2] = clear
	_spec_colors[3] = clear
	_spec_colors[4] = bright
	_spec_colors[5] = clear
	draw_polygon(_spec_points, _spec_colors)


## Specular sheen: a tight hot line with a wide, faint bloom behind it.
func _draw_specular(left: float, top: float, width: float, height: float, strength: float = 1.0) -> void:
	if width < 3.0 or height < 5.0:
		return
	var centre_x: float = left + width * 0.30
	var band: float = maxf(width * 0.070, 0.8)
	_specular_band(centre_x - band * 0.30, band * 2.8, top, height, 0.045 * strength)
	_specular_band(centre_x, band, top, height, 0.17 * strength)


## Crisp dark edge, so the hull separates from the sky instead of blending in.
func _outline_rect(left: float, top: float, width: float, height: float, strength: float = 1.0) -> void:
	if width <= 0.0 or height <= 0.0:
		return
	draw_rect(
		Rect2(Vector2(left, top), Vector2(width, height)),
		Color(0.02, 0.03, 0.045, 0.55 * strength),
		false,
		maxf(1.0, _ui_scale() * 0.9)
	)


## Half-width of a profiled body at `t` (0 = base, 1 = tip).
func _profile_radius(kind: int, half_width: float, t: float) -> float:
	if kind == PROFILE_CAPSULE:
		return half_width * (1.0 - 0.62 * pow(t, 1.65))
	return half_width * sqrt(maxf(1.0 - t * t, 0.0))


## Nose cone, fairing or capsule body: a curved silhouette filled with a mid
## tone, then a smaller copy pulled towards the sun, so the lit face reads round
## and both limbs stay dark. Three draw calls, no texture.
func _draw_profiled_body(
	centre_x: float,
	base_y: float,
	height: float,
	half_width: float,
	kind: int,
	colour: Color
) -> void:
	if half_width <= 0.0 or height <= 0.0:
		return
	var steps: int = NOSE_PROFILE_STEPS
	var count: int = steps * 2 + 1
	if _cone_points.size() != count:
		_cone_points.resize(count)
		_cone_lit.resize(count)
		_cone_outline.resize(count + 1)
	var index: int = 0
	for i in steps + 1:
		var t: float = float(i) / float(steps)
		_cone_points[index] = Vector2(
			centre_x - _profile_radius(kind, half_width, t),
			base_y - height * t
		)
		index += 1
	for i in range(steps - 1, -1, -1):
		var t: float = float(i) / float(steps)
		_cone_points[index] = Vector2(
			centre_x + _profile_radius(kind, half_width, t),
			base_y - height * t
		)
		index += 1
	draw_colored_polygon(_cone_points, _shade(colour, 0.30))
	for i in count:
		var point: Vector2 = _cone_points[i]
		_cone_lit[i] = Vector2(
			centre_x + (point.x - centre_x) * 0.58 - half_width * 0.10,
			base_y - (base_y - point.y) * 0.94
		)
	draw_colored_polygon(_cone_lit, _shade(colour, -0.72))
	for i in count:
		_cone_outline[i] = _cone_points[i]
	_cone_outline[count] = _cone_points[0]
	draw_polyline(_cone_outline, Color(0.02, 0.03, 0.045, 0.45), maxf(1.0, _ui_scale() * 0.9), true)


func _draw_tank(
	data: PartData,
	centre_x: float,
	bottom_y: float,
	height: float,
	half_width: float,
	ppm: float
) -> void:
	var top_y: float = bottom_y - height
	var left: float = centre_x - half_width
	var width: float = half_width * 2.0
	_draw_shaded_rect(left, top_y, width, height, data.body_color)

	# Panel seams: faint enough to sit in the paint rather than on it.
	var seam_spacing: float = SEAM_SPACING_M * ppm
	if seam_spacing > 7.0:
		var seam_thickness: float = maxf(1.0, _ui_scale())
		var y: float = bottom_y - seam_spacing
		while y > top_y + 3.0:
			draw_line(
				Vector2(left, y),
				Vector2(left + width, y),
				Color(0.0, 0.0, 0.0, 0.08),
				seam_thickness
			)
			y -= seam_spacing

	# Accent bands at both ends, then the lit face and its specular sheen.
	var band: float = maxf(height * 0.035, 2.0)
	_draw_shaded_rect(left, top_y, width, band, data.accent_color)
	_draw_shaded_rect(left, bottom_y - band, width, band, data.accent_color)
	_draw_specular(left, top_y + band, width, maxf(height - band * 2.0, 1.0))
	_outline_rect(left, top_y, width, height)

	# Weld lines where this barrel meets the ones above and below.
	var weld: float = maxf(1.0, _ui_scale() * 0.8)
	draw_line(
		Vector2(left, top_y + weld),
		Vector2(left + width, top_y + weld),
		Color(1.0, 1.0, 1.0, 0.13),
		weld
	)
	draw_line(
		Vector2(left, bottom_y - weld),
		Vector2(left + width, bottom_y - weld),
		Color(0.0, 0.0, 0.0, 0.28),
		weld
	)
	if height > 120.0 and half_width > 12.0:
		_draw_flag(centre_x, top_y + height * 0.24, half_width)


## Small national flag decal on a first-stage tank.
func _draw_flag(centre_x: float, top_y: float, half_width: float) -> void:
	var width: float = maxf(half_width * 0.62, 8.0)
	var height: float = width * 0.58
	var origin := Vector2(centre_x - half_width * 0.30, top_y)
	draw_rect(Rect2(origin, Vector2(width, height)), Color(0.86, 0.88, 0.92, 0.92))
	var stripe: float = height / 5.0
	for i in 3:
		draw_rect(
			Rect2(Vector2(origin.x, origin.y + stripe * (1.0 + float(i) * 1.6)), Vector2(width, stripe * 0.8)),
			Color(0.72, 0.16, 0.16, 0.92)
		)
	draw_rect(
		Rect2(origin, Vector2(width * 0.42, height * 0.54)),
		Color(0.16, 0.22, 0.48, 0.94)
	)


func _draw_engine(part: RocketPart, centre_x: float, bottom_y: float, height: float, half_width: float) -> void:
	var data: PartData = part.data
	if data == null:
		return
	var bell_height: float = height * 0.84
	var plate_height: float = maxf(height - bell_height, 1.5)
	var bell_top: float = bottom_y - bell_height
	_draw_shaded_rect(
		centre_x - half_width,
		bell_top - plate_height,
		half_width * 2.0,
		plate_height + 1.0,
		data.accent_color
	)
	var bells: int = clampi(data.engine_count, 1, 5)
	var offsets: Array[float] = [0.0]
	match bells:
		2:
			offsets = [-0.34, 0.34]
		3:
			offsets = [-0.58, 0.0, 0.58]
		4:
			offsets = [-0.62, -0.21, 0.21, 0.62]
		5:
			offsets = [-0.66, -0.33, 0.0, 0.33, 0.66]
	var bell_half: float = half_width * 0.62
	if bells == 2:
		bell_half = half_width * 0.32
	elif bells > 2:
		bell_half = half_width * 0.19
	for offset in offsets:
		_draw_bell(centre_x + offset * half_width, bell_top, bottom_y, bell_half)
	_outline_rect(centre_x - half_width, bell_top - plate_height, half_width * 2.0, height, 0.8)


## Curved, flared nozzle: a narrow throat opening out to a wide exit, with a
## hot throat and a dark inner cone visible through the mouth.
func _draw_bell(centre_x: float, top_y: float, bottom_y: float, half_width: float) -> void:
	if half_width <= 0.2:
		return
	var rows: int = 6
	var count: int = (rows + 1) * 2
	if _bell_points.size() != count:
		_bell_points.resize(count)
		_bell_inner.resize(4)
	var index: int = 0
	for i in rows + 1:
		var t: float = float(i) / float(rows)
		var r: float = half_width * (0.52 + 0.48 * pow(t, 1.55))
		_bell_points[index] = Vector2(centre_x - r, lerpf(top_y, bottom_y, t))
		index += 1
	for i in range(rows, -1, -1):
		var t: float = float(i) / float(rows)
		var r: float = half_width * (0.52 + 0.48 * pow(t, 1.55))
		_bell_points[index] = Vector2(centre_x + r, lerpf(top_y, bottom_y, t))
		index += 1
	draw_colored_polygon(_bell_points, Color(0.34, 0.35, 0.39))

	# Shadowed inner wall, tapering back up to the throat. It stops well short
	# of the top so the lit outer wall still shows above the mouth.
	var throat_y: float = top_y + (bottom_y - top_y) * 0.34
	_bell_inner[0] = Vector2(centre_x - half_width * 0.90, bottom_y)
	_bell_inner[1] = Vector2(centre_x + half_width * 0.90, bottom_y)
	_bell_inner[2] = Vector2(centre_x + half_width * 0.30, throat_y)
	_bell_inner[3] = Vector2(centre_x - half_width * 0.30, throat_y)
	draw_colored_polygon(_bell_inner, Color(0.10, 0.10, 0.12))

	# Throat glow while the engine is lit.
	if vessel != null and vessel.throttle > 0.02:
		draw_circle(
			Vector2(centre_x, throat_y + (bottom_y - throat_y) * 0.10),
			half_width * 0.34,
			Color(1.0, 0.58, 0.22, 0.30 * vessel.throttle)
		)

	var scale_factor: float = _ui_scale()
	# Bright exit lip and a highlight down the lit side of the bell.
	draw_line(
		Vector2(centre_x - half_width, bottom_y),
		Vector2(centre_x + half_width, bottom_y),
		Color(0.52, 0.53, 0.57, 0.95),
		maxf(1.0, scale_factor)
	)
	draw_line(
		Vector2(centre_x - half_width * 0.52, top_y),
		Vector2(centre_x - half_width, bottom_y),
		Color(0.78, 0.80, 0.85, 0.34),
		maxf(1.0, scale_factor)
	)
	# A second, softer highlight inside the lit wall keeps the nozzle from
	# reading as one flat black cone.
	draw_line(
		Vector2(centre_x - half_width * 0.44, top_y + (bottom_y - top_y) * 0.16),
		Vector2(centre_x - half_width * 0.80, bottom_y - (bottom_y - top_y) * 0.10),
		Color(0.62, 0.64, 0.70, 0.22),
		maxf(1.0, scale_factor * 1.6)
	)


## Side pod: nose cone, tank and its own bell, with struts to the core.
func _draw_booster(
	data: PartData,
	centre_x: float,
	bottom_y: float,
	height: float,
	half_width: float,
	outward: float
) -> void:
	var nose_height: float = height * 0.18
	var bell_height: float = height * 0.20
	var body_height: float = height - nose_height - bell_height
	var body_top: float = bottom_y - bell_height - body_height
	_draw_shaded_rect(centre_x - half_width, body_top, half_width * 2.0, body_height, data.body_color)
	_draw_specular(centre_x - half_width, body_top, half_width * 2.0, body_height, 0.8)
	_outline_rect(centre_x - half_width, body_top, half_width * 2.0, body_height)
	_draw_profiled_body(centre_x, body_top, nose_height, half_width, PROFILE_OGIVE, data.body_color)
	_draw_shaded_rect(
		centre_x - half_width * 1.02,
		bottom_y - bell_height - body_height * 0.16,
		half_width * 2.04,
		maxf(height * 0.03, 2.0),
		data.accent_color
	)
	_draw_bell(centre_x, bottom_y - bell_height, bottom_y, half_width * 0.92)
	var scale_factor: float = _ui_scale()
	# Struts run from the pod inboard to the core, whichever side it is on.
	var inward: float = -outward
	for ratio: float in [0.34, 0.72]:
		var y: float = bottom_y - height * ratio
		draw_line(
			Vector2(centre_x + inward * half_width * 0.2, y),
			Vector2(centre_x + inward * half_width * 2.4, y),
			Color(0.34, 0.35, 0.38),
			maxf(1.0, 1.6 * scale_factor)
		)





func _draw_fin(data: PartData, centre_x: float, bottom_y: float, height: float, half_width: float, outward: float) -> void:
	var reach: float = half_width * 2.8 * outward
	var inner: float = centre_x - half_width * 0.45 * outward
	if _fin_points.size() != 4:
		_fin_points.resize(4)
		_fin_outline.resize(5)
	_fin_points[0] = Vector2(inner, bottom_y)
	_fin_points[1] = Vector2(centre_x + reach, bottom_y - height * 0.24)
	_fin_points[2] = Vector2(centre_x + reach, bottom_y - height * 0.66)
	_fin_points[3] = Vector2(inner, bottom_y - height * 0.96)
	draw_colored_polygon(_fin_points, _shade(data.body_color, -0.30))
	# Lit leading edge, then a dark trailing edge for depth.
	draw_line(
		Vector2(inner, bottom_y - height * 0.04),
		Vector2(centre_x + reach, bottom_y - height * 0.26),
		Color(1.0, 1.0, 1.0, 0.13),
		maxf(1.0, _ui_scale())
	)
	_fin_outline[0] = _fin_points[0]
	_fin_outline[1] = _fin_points[1]
	_fin_outline[2] = _fin_points[2]
	_fin_outline[3] = _fin_points[3]
	_fin_outline[4] = _fin_points[0]
	draw_polyline(_fin_outline, Color(0.02, 0.03, 0.045, 0.45), maxf(1.0, _ui_scale() * 0.9), true)
	draw_line(
		Vector2(centre_x + reach * 0.62, bottom_y - height * 0.34),
		Vector2(centre_x + reach * 0.62, bottom_y - height * 0.62),
		Color(0.0, 0.0, 0.0, 0.18),
		maxf(1.0, _ui_scale())
	)


func _draw_fairing(data: PartData, centre_x: float, bottom_y: float, height: float, half_width: float) -> void:
	var base_height: float = maxf(height * 0.22, 2.0)
	var base_top: float = bottom_y - base_height
	_draw_shaded_rect(centre_x - half_width, base_top, half_width * 2.0, base_height, data.body_color)
	_draw_specular(centre_x - half_width, base_top, half_width * 2.0, base_height, 0.9)
	_outline_rect(centre_x - half_width, base_top, half_width * 2.0, base_height)
	_draw_profiled_body(centre_x, base_top + 0.5, height - base_height, half_width * 0.99, PROFILE_OGIVE, data.body_color)
	# Split seam down the centre of the cone.
	draw_line(
		Vector2(centre_x, base_top),
		Vector2(centre_x, bottom_y - height + 1.0),
		Color(0.0, 0.0, 0.0, 0.18),
		maxf(1.0, _ui_scale())
	)
	draw_rect(
		Rect2(Vector2(centre_x - half_width * 1.01, base_top - 2.0), Vector2(half_width * 2.02, 3.0)),
		data.accent_color
	)


## Crew capsule: trunk, blunt body, heat shield lip and nose cone.
func _draw_capsule(data: PartData, centre_x: float, bottom_y: float, height: float, half_width: float) -> void:
	var trunk_height: float = height * 0.40
	var capsule_height: float = height * 0.36
	var nose_height: float = maxf(height - trunk_height - capsule_height, 1.0)
	var trunk_top: float = bottom_y - trunk_height
	_draw_shaded_rect(
		centre_x - half_width,
		trunk_top,
		half_width * 2.0,
		trunk_height,
		Color(0.79, 0.81, 0.85)
	)
	_draw_specular(centre_x - half_width, trunk_top, half_width * 2.0, trunk_height, 0.9)
	_outline_rect(centre_x - half_width, trunk_top, half_width * 2.0, trunk_height)

	# Blunt body: wide at the heat shield, shoulders curving in to a small top.
	var capsule_top: float = trunk_top - capsule_height
	_draw_profiled_body(centre_x, trunk_top, capsule_height, half_width, PROFILE_CAPSULE, data.body_color)

	# Heat shield lip and two windows on the lit side.
	draw_rect(
		Rect2(Vector2(centre_x - half_width * 1.02, trunk_top - 3.0), Vector2(half_width * 2.04, 4.0)),
		data.accent_color
	)
	for i in 2:
		draw_rect(
			Rect2(
				Vector2(centre_x - half_width * (0.52 - 0.30 * float(i)), capsule_top + capsule_height * 0.40),
				Vector2(maxf(half_width * 0.16, 1.5), maxf(half_width * 0.22, 1.5))
			),
			Color(0.14, 0.30, 0.48, 0.92)
		)

	# Ogive nose above the capsule.
	_draw_profiled_body(
		centre_x,
		capsule_top,
		nose_height,
		half_width * 0.40,
		PROFILE_OGIVE,
		data.body_color
	)
	draw_line(
		Vector2(centre_x, capsule_top - nose_height),
		Vector2(centre_x, capsule_top - nose_height - height * 0.10),
		Color(0.70, 0.72, 0.76),
		maxf(1.0, _ui_scale() * 1.5)
	)


func _draw_interstage(data: PartData, centre_x: float, bottom_y: float, height: float, half_width: float) -> void:
	var top_y: float = bottom_y - height
	_draw_shaded_rect(centre_x - half_width, top_y, half_width * 2.0, height, Color(0.17, 0.18, 0.20))
	_draw_specular(centre_x - half_width, top_y, half_width * 2.0, height, 0.6)
	draw_rect(
		Rect2(
			Vector2(centre_x - half_width * 1.02, lerpf(top_y, bottom_y, 0.42)),
			Vector2(half_width * 2.04, maxf(height * 0.16, 2.0))
		),
		Color(0.62, 0.49, 0.20)
	)
	# Vent slots around the barrel.
	var scale_factor: float = _ui_scale()
	for i in 4:
		var x: float = centre_x - half_width * 0.70 + half_width * 0.46 * float(i)
		draw_line(
			Vector2(x, top_y + height * 0.14),
			Vector2(x, bottom_y - height * 0.20),
			Color(0.0, 0.0, 0.0, 0.30),
			maxf(1.0, scale_factor)
		)
	_outline_rect(centre_x - half_width, top_y, half_width * 2.0, height, 0.85)


func _draw_leg(part: RocketPart, centre_x: float, bottom_y: float, height: float, half_width: float, outward: float) -> void:
	var leg := part as LandingLegPart
	var deployed: bool = leg != null and leg.is_deployed()
	var top := Vector2(centre_x, bottom_y - height * 0.92)
	var foot := Vector2(centre_x - half_width * 0.4 * outward, bottom_y - height * 0.02)
	if deployed:
		foot = Vector2(centre_x + half_width * 2.9 * outward, bottom_y + height * 0.22)
	var thickness: float = maxf(1.5, 2.2 * _ui_scale())
	draw_line(top, foot, Color(0.52, 0.54, 0.58), thickness)
	draw_line(
		Vector2(centre_x, bottom_y - height * 0.55),
		foot,
		Color(0.38, 0.40, 0.43),
		maxf(1.0, 1.4 * _ui_scale())
	)
	if deployed:
		draw_line(
			foot,
			foot + Vector2(-half_width * 0.9 * outward, 0.0),
			Color(0.44, 0.46, 0.49),
			thickness
		)


# --- Exhaust ----------------------------------------------------------------

## Exhaust plume. Narrow and bright in thick air, wide and pale in vacuum, with
## shock diamonds while the nozzle is still over-expanded.
func _draw_exhaust(ppm: float) -> void:
	if vessel.destroyed or vessel.throttle <= 0.02:
		return
	var lowest: float = INF
	for part in vessel.parts:
		if part is EnginePart:
			lowest = minf(lowest, part.position.y)
	if lowest == INF:
		return
	var altitude: float = vessel.get_altitude_m()
	var pressure: float = 0.0
	if vessel.planet != null and vessel.planet.sea_level_density > 0.0:
		pressure = clampf(
			Atmosphere.density_at(maxf(altitude, 0.0), vessel.planet) / vessel.planet.sea_level_density,
			0.0,
			1.0
		)
	var throttle: float = clampf(vessel.throttle, 0.0, 1.0)
	var flicker: float = 0.88 + 0.12 * sin(_time * 47.0) * sin(_time * 13.0)
	var exit_y: float = -lowest * ppm
	var length: float = (7.0 + 13.0 * throttle) * lerpf(2.6, 1.0, pressure) * flicker * ppm
	var half_width: float = maxf(vessel.get_stack_radius() * ppm * WIDTH_EXAGGERATION * 0.72, 5.0)
	var wide: float = half_width * lerpf(1.55, 1.0, pressure)

	draw_polygon(
		PackedVector2Array([
			Vector2(-wide * 0.55, exit_y),
			Vector2(wide * 0.55, exit_y),
			Vector2(0.0, exit_y + length * 1.25),
		]),
		PackedColorArray([
			Color(1.0, 0.55, 0.16, 0.30),
			Color(1.0, 0.55, 0.16, 0.30),
			Color(1.0, 0.40, 0.10, 0.0),
		])
	)
	draw_polygon(
		PackedVector2Array([
			Vector2(-wide * 0.34, exit_y),
			Vector2(wide * 0.34, exit_y),
			Vector2(0.0, exit_y + length),
		]),
		PackedColorArray([
			Color(1.0, 0.78, 0.36, 0.72),
			Color(1.0, 0.78, 0.36, 0.72),
			Color(1.0, 0.52, 0.14, 0.0),
		])
	)
	draw_polygon(
		PackedVector2Array([
			Vector2(-wide * 0.17, exit_y),
			Vector2(wide * 0.17, exit_y),
			Vector2(0.0, exit_y + length * 0.62),
		]),
		PackedColorArray([
			Color(1.0, 0.97, 0.86, 0.92),
			Color(1.0, 0.97, 0.86, 0.92),
			Color(1.0, 0.88, 0.60, 0.0),
		])
	)
	# Shock diamonds: only while the exhaust is still denser than the air.
	if pressure > 0.22:
		var diamonds: int = 3
		for i in diamonds:
			var t: float = (float(i) + 0.8) / float(diamonds + 1)
			var radius: float = wide * 0.24 * (1.0 - t * 0.5)
			draw_circle(
				Vector2(0.0, exit_y + length * t),
				radius,
				Color(1.0, 0.98, 0.90, 0.42 * pressure)
			)
	# Glow on the ground while the plume still reaches it.
	var altitude_metres: float = vessel.get_altitude_m()
	if altitude_metres < length / maxf(ppm, 0.001):
		var ground_y: float = exit_y + altitude_metres * ppm
		draw_circle(
			Vector2(0.0, ground_y),
			wide * 2.6,
			Color(1.0, 0.62, 0.22, 0.20 * throttle)
		)


## Reentry plasma. The trail hangs behind whichever end is leading: above the
## nose when the vehicle is falling, below the tail when it is climbing.
func _draw_plasma(ppm: float) -> void:
	if vessel.planet == null or vessel.planet.sea_level_density <= 0.0:
		return
	var altitude: float = maxf(vessel.get_altitude_m(), 0.0)
	var density: float = Atmosphere.density_at(altitude, vessel.planet)
	if density <= 0.0:
		return
	var speed: float = vessel.get_surface_speed()
	if speed < 1500.0:
		return
	var strength: float = (
		clampf((speed - 1500.0) / 5000.0, 0.0, 1.0)
		* clampf(density / 0.0012, 0.0, 1.0)
	)
	if strength <= 0.06:
		return

	# The nose leads in both ascent and entry, so the shock always sits over the
	# top of the stack and the trail streams back along the hull.
	var top_y: float = 0.0
	for part in vessel.parts:
		if part.data == null:
			continue
		top_y = minf(top_y, -part.position.y * ppm - part.data.height_m * ppm)
	var anchor: float = top_y
	var direction: float = -1.0
	var half_width: float = maxf(vessel.get_stack_radius() * ppm * WIDTH_EXAGGERATION * 1.1, 6.0)
	var length: float = half_width * lerpf(2.0, 6.5, strength)
	var flicker: float = 0.85 + 0.15 * sin(_time * 53.0)
	var tip_y: float = anchor + direction * length * flicker
	var alpha: float = clampf(strength, 0.0, 1.0)

	draw_polygon(
		PackedVector2Array([
			Vector2(-half_width * 0.55, anchor),
			Vector2(half_width * 0.55, anchor),
			Vector2(0.0, tip_y),
		]),
		PackedColorArray([
			Color(1.0, 0.42, 0.12, 0.34 * alpha),
			Color(1.0, 0.42, 0.12, 0.34 * alpha),
			Color(1.0, 0.30, 0.10, 0.0),
		])
	)
	draw_polygon(
		PackedVector2Array([
			Vector2(-half_width * 0.26, anchor),
			Vector2(half_width * 0.26, anchor),
			Vector2(0.0, tip_y * 0.78 + anchor * 0.22),
		]),
		PackedColorArray([
			Color(1.0, 0.92, 0.78, 0.55 * alpha),
			Color(1.0, 0.92, 0.78, 0.55 * alpha),
			Color(1.0, 0.62, 0.30, 0.0),
		])
	)
	# Bright shock cap over the leading face.
	draw_circle(
		Vector2(0.0, anchor),
		half_width * 1.05,
		Color(1.0, 0.80, 0.52, 0.28 * alpha)
	)


## Incandescent skin. The whole hull takes the glow, and the nose, which is the
## stagnation point, runs white hot.
func _draw_heat() -> void:
	if vessel == null or vessel.heat_glow <= 0.004:
		return
	var glow: float = clampf(vessel.heat_glow, 0.0, 1.0)
	var ppm: float = _pixels_per_metre()
	var base: Vector2 = _base_point() + _buffet_offset()
	draw_set_transform(base, _tilt_radians(), Vector2.ONE)
	var tint: Color = Color(1.0, 0.28, 0.04).lerp(Color(1.0, 0.86, 0.56), glow)
	var alpha: float = 0.16 + 0.55 * glow
	var nose_top: float = INF
	var nose_x: float = 0.0
	var nose_half: float = 0.0
	var nose_height: float = 0.0
	for part in vessel.parts:
		if part.data == null or part is EnginePart or part.data.radial:
			continue
		var bottom_y: float = -part.position.y * ppm
		var height: float = part.data.height_m * ppm
		var half_width: float = maxf(part.data.radius_m * ppm * WIDTH_EXAGGERATION, 3.0)
		var centre_x: float = part.position.x * ppm * WIDTH_EXAGGERATION
		var top_y: float = bottom_y - height
		draw_rect(
			Rect2(Vector2(centre_x - half_width, top_y), Vector2(half_width * 2.0, height)),
			Color(tint.r, tint.g, tint.b, alpha)
		)
		if top_y < nose_top:
			nose_top = top_y
			nose_x = centre_x
			nose_half = half_width
			nose_height = height
	if nose_top < INF:
		var cap: float = maxf(nose_height * 0.18, 3.0)
		draw_rect(
			Rect2(Vector2(nose_x - nose_half, nose_top), Vector2(nose_half * 2.0, cap)),
			Color(1.0, 0.96, 0.84, 0.35 + 0.55 * glow)
		)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


# --- Effects ----------------------------------------------------------------

func _spawn_crash() -> void:
	var base: Vector2 = _base_point()
	var scale_factor: float = _ui_scale()
	var hull: float = maxf(_pixels_per_metre() * 2.0, 20.0 * scale_factor)
	var drama: float = clampf(_crash_speed / 220.0, 0.35, 2.4)
	_debris.clear()
	_puffs.clear()
	_sparks.clear()
	for i in CRASH_DEBRIS_COUNT:
		var angle: float = _rng.randf_range(-PI * 0.97, -PI * 0.03)
		var speed: float = _rng.randf_range(110.0, 470.0) * scale_factor * drama
		_debris.append({
			"p": base + Vector2(
				_rng.randf_range(-0.5, 0.5) * hull,
				_rng.randf_range(-1.6, -0.1) * hull * 0.3
			),
			"v": Vector2(cos(angle), sin(angle)) * speed,
			"spin": _rng.randf_range(-11.0, 11.0),
			"angle": _rng.randf_range(0.0, TAU),
			"size": _rng.randf_range(3.0, 12.0) * scale_factor,
			"colour": Color(0.60, 0.58, 0.54).darkened(_rng.randf_range(0.0, 0.5)),
			"life": _rng.randf_range(2.4, 5.5),
		})
	for i in 26:
		var angle: float = _rng.randf_range(-PI * 0.98, -PI * 0.02)
		var speed: float = _rng.randf_range(60.0, 340.0) * scale_factor * drama
		_sparks.append({
			"p": base + Vector2.ZERO,
			"v": Vector2(cos(angle), sin(angle)) * speed,
			"life": _rng.randf_range(0.35, 1.3),
		})
	for i in 12:
		_puffs.append(_make_puff(base, scale_factor))


func _make_puff(origin: Vector2, scale_factor: float) -> Dictionary:
	return {
		"p": origin + Vector2(_rng.randf_range(-30.0, 30.0), _rng.randf_range(-20.0, 8.0)) * scale_factor,
		"v": Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-60.0, -14.0)) * scale_factor,
		"r": _rng.randf_range(12.0, 30.0) * scale_factor,
		"growth": _rng.randf_range(16.0, 42.0) * scale_factor,
		"life": _rng.randf_range(2.0, 4.4),
		"max_life": 4.4,
	}


func _advance_effects(delta: float) -> void:
	var scale_factor: float = _ui_scale()
	var gravity: float = 950.0 * scale_factor
	if _crash_age >= 0.0:
		_crash_age += delta
		_smoke_timer -= delta
		if _crash_age < 3.6 and _smoke_timer <= 0.0 and _puffs.size() < CRASH_MAX_PUFFS:
			_smoke_timer = 0.07
			_puffs.append(_make_puff(_base_point(), scale_factor))

	var live_debris: Array[Dictionary] = []
	for entry in _debris:
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			continue
		var point: Vector2 = entry["p"]
		var velocity: Vector2 = entry["v"]
		velocity.y += gravity * delta
		point += velocity * delta
		if _crash_altitude_m < 250.0:
			var floor_y: float = _base_point().y
			if point.y > floor_y:
				point.y = floor_y
				velocity.y *= -0.32
				velocity.x *= 0.6
		entry["p"] = point
		entry["v"] = velocity
		entry["angle"] = float(entry["angle"]) + float(entry["spin"]) * delta
		entry["life"] = life
		live_debris.append(entry)
	_debris = live_debris

	var live_puffs: Array[Dictionary] = []
	for entry in _puffs:
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			continue
		var point: Vector2 = entry["p"]
		var velocity: Vector2 = entry["v"]
		velocity.y -= 26.0 * scale_factor * delta
		velocity.x += 6.0 * scale_factor * delta
		point += velocity * delta
		entry["p"] = point
		entry["v"] = velocity
		entry["r"] = float(entry["r"]) + float(entry["growth"]) * delta
		entry["life"] = life
		live_puffs.append(entry)
	_puffs = live_puffs

	var live_sparks: Array[Dictionary] = []
	for entry in _sparks:
		var life: float = float(entry["life"]) - delta
		if life <= 0.0:
			continue
		var point: Vector2 = entry["p"]
		var velocity: Vector2 = entry["v"]
		velocity.y += 700.0 * scale_factor * delta
		point += velocity * delta
		entry["p"] = point
		entry["v"] = velocity
		entry["life"] = life
		live_sparks.append(entry)
	_sparks = live_sparks


func _draw_effects() -> void:
	if _crash_age < 0.0:
		return
	var scale_factor: float = _ui_scale()
	var base: Vector2 = _base_point()
	var ground_y: float = base.y
	var near_ground: bool = _crash_altitude_m < 250.0

	# Scorch mark and crater rim, only when the vehicle actually reached the
	# surface rather than burning up in the air.
	var fade: float = clampf(1.0 - (_crash_age - 6.0) / 4.0, 0.0, 1.0)
	if fade > 0.01 and near_ground:
		draw_circle(Vector2(base.x, ground_y + 4.0 * scale_factor), 96.0 * scale_factor, Color(0.04, 0.035, 0.03, 0.55 * fade))
		draw_circle(Vector2(base.x, ground_y + 4.0 * scale_factor), 62.0 * scale_factor, Color(0.10, 0.08, 0.06, 0.70 * fade))
		draw_arc(
			Vector2(base.x, ground_y + 4.0 * scale_factor),
			96.0 * scale_factor,
			PI,
			TAU,
			26,
			Color(0.32, 0.29, 0.25, 0.55 * fade),
			maxf(1.0, 3.0 * scale_factor)
		)

	# Fireball and its flash.
	if _crash_age < CRASH_FIREBALL_S:
		var t: float = clampf(_crash_age / CRASH_FIREBALL_S, 0.0, 1.0)
		var alpha: float = 1.0 - t
		var radius: float = lerpf(26.0, 210.0, sqrt(t)) * scale_factor
		var centre := Vector2(base.x, ground_y - radius * 0.35)
		draw_circle(centre, radius * 1.55, Color(1.0, 0.42, 0.08, 0.18 * alpha))
		draw_circle(centre, radius, Color(1.0, 0.62, 0.18, 0.55 * alpha))
		draw_circle(centre, radius * 0.62, Color(1.0, 0.88, 0.52, 0.78 * alpha))
		draw_circle(centre, radius * 0.30, Color(1.0, 0.98, 0.90, 0.92 * alpha))
		if _crash_age < 0.20:
			draw_rect(
				Rect2(Vector2.ZERO, size),
				Color(1.0, 0.86, 0.58, 0.30 * (1.0 - _crash_age / 0.20))
			)

	# Smoke column.
	for entry in _puffs:
		var life: float = float(entry["life"])
		var max_life: float = float(entry["max_life"])
		var puff_alpha: float = clampf(life / max_life, 0.0, 1.0) * 0.34
		var colour := Color(0.28, 0.27, 0.26, puff_alpha)
		if _crash_age < 1.2:
			colour = Color(0.85, 0.52, 0.26, puff_alpha * 1.2)
		draw_circle(entry["p"], float(entry["r"]), colour)

	# Debris chunks, still tumbling.
	for entry in _debris:
		var point: Vector2 = entry["p"]
		var chunk: float = float(entry["size"])
		var angle: float = float(entry["angle"])
		var colour: Color = entry["colour"]
		var alpha_debris: float = clampf(float(entry["life"]) / 2.0, 0.0, 1.0) * 0.95
		draw_set_transform(point, angle, Vector2.ONE)
		draw_rect(Rect2(Vector2(-chunk, -chunk * 0.55), Vector2(chunk * 2.0, chunk * 1.1)), Color(colour.r, colour.g, colour.b, alpha_debris))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Sparks.
	for entry in _sparks:
		var alpha_spark: float = clampf(float(entry["life"]), 0.0, 1.0)
		draw_circle(entry["p"], maxf(1.0, 2.0 * scale_factor), Color(1.0, 0.72, 0.28, alpha_spark))

	# Impact tag, so the speed of the failure is readable on the crater.
	if _crash_age < 9.0 and near_ground:
		var label := "IMPACT %.0f M/S" % _crash_speed
		var font_size: int = int(round(12.0 * scale_factor))
		var width: float = ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		draw_string(
			ThemeDB.fallback_font,
			Vector2(base.x - width * 0.5, ground_y + 36.0 * scale_factor),
			label, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
			Color(1.0, 0.72, 0.42, 0.85 * clampf(1.0 - (_crash_age - 6.0) / 3.0, 0.0, 1.0))
		)


func _draw_placeholder() -> void:
	# The 3D world is not rendered, so paint a backdrop of our own.
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.012, 0.022, 0.045))
	var font: Font = _font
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
