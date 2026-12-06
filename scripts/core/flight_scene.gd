extends Node3D
## Flight scene entry point. Builds the vehicle, places the pad on Earth and
## wires every subsystem together: multi-body gravity, the floating origin, the
## map view and the flight HUD.

const SITE_ALTITUDE_M := 2.0
## The launch-site terrain patch is hidden once it is no longer useful, which
## also lets the camera far plane grow to interplanetary distances.
## 20 km: a local terrain patch stops being useful well before the top of this
## world's 30 km atmosphere, and past it the far plane is free to grow.
const TERRAIN_VISIBLE_ALTITUDE_M := 20000.0
const FAR_PLANE_MIN := 20000000.0
const FAR_PLANE_MAX := 1.0e13
## Delay before the automatic snapshot, so the first frames are already drawn.
const AUTO_SHOT_DELAY_S := 2.0

## One automatic snapshot per app run: restarts must not fill the folder.
static var _auto_shot_written: bool = false

@onready var vessel: FlightController = $Vessel
@onready var floating_origin: FloatingOrigin = $FloatingOrigin
@onready var staging: StagingController = $StagingController
@onready var chase_camera: ChaseCamera = $ChaseCamera
@onready var bodies_root: Node3D = $Bodies
@onready var surface_anchor: Node3D = $SurfaceAnchor
@onready var terrain: LocalTerrain = $SurfaceAnchor/Terrain
@onready var pad: LaunchPad = $SurfaceAnchor/LaunchPad
@onready var debris_root: Node3D = $SurfaceAnchor/DebrisRoot
@onready var sky_controller: SkyController = $SkyController
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var hud: FlightHUD = $FlightHUD/HUD
@onready var map_view: MapView = $FlightHUD/MapView
## The 2D side view the player actually sees. It is drawn from the parts, so it
## does not depend on the 3D renderer putting the hull on screen.
@onready var flight_view: FlightView2D = $FlightView/View2D

var system := CelestialSystem.new()

## The side view is opaque and covers the whole screen, so the 3D world under it
## is never visible. Leaving it off saves an entire render pass - sky shader,
## terrain, planet globes, shadows and MSAA - which is what made the iPad crawl.
var _render_3d: bool = false

# Camera input: one finger (or the mouse) orbits around the vehicle, two fingers
# pinch to zoom. The vehicle stays centred the whole time.
var _camera_touches: Dictionary = {}
var _pinch_distance: float = 0.0
var _mouse_orbiting: bool = false


func _ready() -> void:
	get_viewport().disable_3d = not _render_3d
	system.setup()
	var planet: PlanetData = system.get_body("Earth")
	if planet == null:
		push_error("FlightScene: missing Earth resource.")
		return
	_build_planet_views()

	# Launch site: on the equator, local up is world +Y for the whole physics frame.
	var site_eci := Vector3(0.0, planet.radius_m, 0.0)

	terrain.build(planet.radius_m)
	terrain.position = Vector3.ZERO
	pad.position = Vector3.ZERO

	# Build the vehicle before launch so cold mass and fuel are known. The VAB
	# hands over whatever the player assembled; a direct flight run is stock.
	var blueprint: Dictionary = {}
	var payload: Node = get_node_or_null("/root/VABPayload")
	if payload != null and payload.has_method("take_blueprint"):
		blueprint = payload.call("take_blueprint")
	vessel.system = system
	if blueprint.is_empty():
		RocketAssembly.build_stock_rocket(vessel)
	else:
		RocketAssembly.build_from_blueprint(vessel, blueprint)
	vessel.launch(planet, site_eci + Vector3.UP * SITE_ALTITUDE_M, site_eci)
	vessel.staging = staging

	staging.vessel = vessel
	staging.debris_root = debris_root

	floating_origin.bodies_root = bodies_root
	floating_origin.surface_anchor = surface_anchor
	floating_origin.surface_body = planet
	floating_origin.surface_eci = site_eci
	floating_origin.vessel = vessel
	floating_origin.update_origin()

	chase_camera.target = vessel
	chase_camera.reset_view()
	chase_camera.snap_to_target()
	sky_controller.setup(vessel, world_environment, sun)
	hud.chase_camera = chase_camera
	hud.map_view = map_view
	print("Flight ready: %d parts, %.1f m stack, camera %.1f m away" % [
		vessel.parts.size(), vessel.get_stack_height(), chase_camera.get_view_distance()
	])
	hud.bind(vessel, staging)
	flight_view.bind(vessel)
	hud.debug_capture_requested.connect(_capture_debug_shot)
	map_view.bind(vessel)
	_write_startup_snapshot()


func _exit_tree() -> void:
	# The VAB previews the stack in 3D, so hand the renderer back on the way out.
	var root: Window = get_tree().root
	if root != null:
		root.disable_3d = false


func _process(_delta: float) -> void:
	if vessel == null or vessel.planet == null:
		return
	if not _render_3d:
		# Everything below only positions 3D nodes that are not being rendered.
		return
	# The launch-site patch only exists while the vessel is over the launch body.
	var over_site: bool = vessel.planet == floating_origin.surface_body
	var altitude: float = vessel.get_altitude_m()
	var terrain_visible: bool = over_site and altitude < TERRAIN_VISIBLE_ALTITUDE_M
	terrain.visible = terrain_visible
	pad.visible = terrain_visible
	_update_camera_far(terrain_visible)
	_update_atmosphere_shells()


## Adds a globe for every body in the system that the scene does not already
## carry as a hand-authored node, so a new planet is one resource file and no
## scene edit. Earth keeps its continent shader because its node comes first.
func _build_planet_views() -> void:
	var known: Array[String] = []
	for child in bodies_root.get_children():
		var existing: PlanetBody = child as PlanetBody
		if existing != null and existing.data != null:
			known.append(existing.data.body_name)
	for body in system.bodies:
		if not body.render_mesh or known.has(body.body_name):
			continue
		var view := PlanetBody.new()
		view.name = body.body_name
		view.data = body
		bodies_root.add_child(view)


## Hides the reference body's atmosphere shell while the vessel is inside it.
## The shell is double-sided so its rim reads from orbit, but from the ground it
## would wash the whole sky with additive blue.
func _update_atmosphere_shells() -> void:
	var altitude: float = vessel.get_altitude_m()
	for child in bodies_root.get_children():
		var view: PlanetBody = child as PlanetBody
		if view == null or view.data == null:
			continue
		var inside: bool = view.data == vessel.planet and altitude < view.data.atmosphere_height_m
		view.set_atmosphere_visible(not inside)


func _unhandled_input(event: InputEvent) -> void:
	if chase_camera == null or (map_view != null and map_view.is_open()):
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_camera_touches[touch.index] = touch.position
		else:
			_camera_touches.erase(touch.index)
			if _camera_touches.size() < 2:
				_pinch_distance = 0.0
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if not _camera_touches.has(drag.index):
			return
		_camera_touches[drag.index] = drag.position
		if _camera_touches.size() >= 2:
			_pinch_to_zoom()
		else:
			chase_camera.orbit(drag.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_WHEEL_UP and mouse.pressed:
			chase_camera.zoom_by(0.9)
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN and mouse.pressed:
			chase_camera.zoom_by(1.1)
		elif mouse.button_index == MOUSE_BUTTON_LEFT:
			_mouse_orbiting = mouse.pressed
	elif event is InputEventMouseMotion and _mouse_orbiting:
		var motion := event as InputEventMouseMotion
		chase_camera.orbit(motion.relative)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return
		if key.physical_keycode == KEY_C:
			chase_camera.reset_view()
		elif key.physical_keycode == KEY_F12:
			_capture_debug_shot()
			get_viewport().set_input_as_handled()


# --- Debug snapshot --------------------------------------------------------

## Writes one snapshot without being asked, so a picture of what the game drew
## exists even if the player never finds SNAP or F12.
func _write_startup_snapshot() -> void:
	if _auto_shot_written:
		return
	_auto_shot_written = true
	await get_tree().create_timer(AUTO_SHOT_DELAY_S).timeout
	if not is_inside_tree():
		return
	await _capture_debug_shot()

## Saves a PNG of the current frame plus a text report of what the renderer is
## being asked to draw, then prints the report. F12 or the SNAP button triggers
## it, so the vehicle can be diagnosed on the iPad without a console.
func _capture_debug_shot() -> void:
	await RenderingServer.frame_post_draw
	if not is_inside_tree():
		return
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = _save_debug_shot(image, _debug_report())
	if hud != null:
		hud.flash_message("DEBUG SHOT SAVED" if not path.is_empty() else "DEBUG SHOT FAILED", not path.is_empty())


## Writes `image` and `report` next to each other and prints the report.
## Returns the PNG path, or an empty string when the image could not be saved.
func _save_debug_shot(image: Image, report: String) -> String:
	report = report + "\n" + _image_summary(image)
	print(report)
	var folder: String = _debug_shot_folder()
	var made_error: Error = DirAccess.make_dir_recursive_absolute(folder)
	if made_error != OK and not DirAccess.dir_exists_absolute(folder):
		print("Debug shot: cannot create %s (error %d)" % [folder, made_error])
		return ""
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-")
	var image_path: String = folder.path_join("shot_%s.png" % stamp)
	var report_path: String = folder.path_join("shot_%s.txt" % stamp)
	var report_file: FileAccess = FileAccess.open(report_path, FileAccess.WRITE)
	if report_file != null:
		report_file.store_string(report)
		report_file.close()
	if image == null or image.is_empty():
		print("Debug shot: no frame image available; report is in %s" % ProjectSettings.globalize_path(report_path))
		return ""
	var image_error: Error = image.save_png(image_path)
	if image_error != OK:
		print("Debug shot: could not save %s (error %d)" % [ProjectSettings.globalize_path(image_path), image_error])
		return ""
	print("Debug shot saved: %s" % ProjectSettings.globalize_path(image_path))
	return image_path


## What the captured frame actually contains. A mean brightness of 0.00 means the
## platform handed back a black image, which is a capture or renderer problem
## rather than a camera one.
func _image_summary(image: Image) -> String:
	if image == null or image.is_empty():
		return "image: EMPTY (nothing was rendered to the viewport)"
	var sample: Image = image.duplicate() as Image
	sample.resize(32, 32, Image.INTERPOLATE_BILINEAR)
	var total: float = 0.0
	var darkest: float = 1.0
	var brightest: float = 0.0
	for y in 32:
		for x in 32:
			var luminance: float = sample.get_pixel(x, y).get_luminance()
			total += luminance
			darkest = minf(darkest, luminance)
			brightest = maxf(brightest, luminance)
	return "image: %d x %d   mean brightness %.2f   range %.2f - %.2f" % [
		image.get_width(), image.get_height(), total / 1024.0, darkest, brightest
	]


## Documents folder when the platform exposes one (visible in the iPad Files
## app), otherwise the project's user data folder.
func _debug_shot_folder() -> String:
	var documents: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	if not documents.is_empty() and DirAccess.dir_exists_absolute(documents):
		return documents.path_join("rocket_sim_shots")
	return "user://debug_shots"


## Everything the snapshot reports: parts, stack size, camera geometry and the
## meshes the renderer is actually given.
func _debug_report() -> String:
	var lines: PackedStringArray = []
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	lines.append("=== ROCKET SIM FLIGHT DEBUG ===")
	lines.append("time: %s" % Time.get_datetime_string_from_system())
	lines.append("viewport: %d x %d" % [int(viewport_size.x), int(viewport_size.y)])
	lines.append("renderer: %s   method: %s" % [
		RenderingServer.get_video_adapter_name(),
		str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "?")),
	])
	if vessel == null:
		lines.append("parts: NO VEHICLE")
		return "\n".join(lines)

	lines.append("parts: %d   stack: %.1f m   radius: %.2f m" % [
		vessel.parts.size(), vessel.get_stack_height(), vessel.get_stack_radius()
	])
	lines.append("vessel: pos %s   altitude %.1f m" % [
		str(vessel.global_position), vessel.get_altitude_m()
	])
	if chase_camera != null:
		var focus: Vector3 = chase_camera.get_focus_point()
		lines.append("camera: %.1f m from stack   pos %s" % [
			chase_camera.get_view_distance(), str(chase_camera.global_position)
		])
		lines.append("camera: focus %s   %s   fov %.0f   near %.2f   current %s" % [
			str(focus),
			"IN FRUSTUM" if chase_camera.is_position_in_frustum(focus) else "OUT OF FRUSTUM",
			chase_camera.fov, chase_camera.near, str(chase_camera.current)
		])
	lines.append_array(_mesh_report())
	return "\n".join(lines)


## Mesh census: how many meshes exist, how many are visible in the tree, and how
## many of those are inside the camera frustum.
func _mesh_report() -> PackedStringArray:
	var lines: PackedStringArray = []
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(vessel, meshes)
	var visible_count: int = 0
	var in_frustum: int = 0
	for mesh_instance in meshes:
		if not mesh_instance.is_visible_in_tree():
			continue
		visible_count += 1
		if chase_camera != null and chase_camera.is_position_in_frustum(_mesh_centre(mesh_instance)):
			in_frustum += 1
	lines.append("meshes: %d total   %d visible   %d in camera frustum" % [meshes.size(), visible_count, in_frustum])
	for part in vessel.parts:
		var part_meshes: Array[MeshInstance3D] = []
		_collect_meshes(part, part_meshes)
		lines.append("  %s: %d meshes   %.1f m" % [part.name, part_meshes.size(), part.get_height()])
	return lines


func _collect_meshes(node: Node, out: Array[MeshInstance3D]) -> void:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance != null and mesh_instance.mesh != null:
		out.append(mesh_instance)
	for child in node.get_children():
		_collect_meshes(child, out)


func _mesh_centre(mesh_instance: MeshInstance3D) -> Vector3:
	return mesh_instance.global_transform * mesh_instance.get_aabb().get_center()


## Spreads or closes the two camera touches into a zoom step.
func _pinch_to_zoom() -> void:
	var points: Array[Vector2] = []
	for key in _camera_touches:
		points.append(_camera_touches[key] as Vector2)
	if points.size() < 2:
		return
	var spacing: float = points[0].distance_to(points[1])
	if _pinch_distance > 1.0 and spacing > 1.0:
		chase_camera.zoom_by(clampf(_pinch_distance / spacing, 0.8, 1.25))
	_pinch_distance = spacing


## Keeps the far plane just large enough to hold every rendered body, which is
## what makes the Moon and Mars visible from Earth without hurting close-range
## depth precision.
func _update_camera_far(terrain_visible: bool) -> void:
	if chase_camera == null:
		return
	if terrain_visible:
		chase_camera.far = FAR_PLANE_MIN
		return
	var farthest: float = FAR_PLANE_MIN
	for body in system.bodies:
		if not body.render_mesh:
			continue
		var offset: Vector3 = system.relative_position(vessel.planet, body, system.time_s)
		farthest = maxf(farthest, offset.length() + body.radius_m * 1.5)
	chase_camera.far = clampf(farthest * 1.25, FAR_PLANE_MIN, FAR_PLANE_MAX)
