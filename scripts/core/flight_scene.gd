extends Node3D
## Flight scene entry point. Builds the vehicle, places the pad on Earth and
## wires every subsystem together: multi-body gravity, the floating origin, the
## map view and the flight HUD.

const SITE_ALTITUDE_M := 2.0
## The launch-site terrain patch is hidden once it is no longer useful, which
## also lets the camera far plane grow to interplanetary distances.
const TERRAIN_VISIBLE_ALTITUDE_M := 150000.0
const FAR_PLANE_MIN := 20000000.0
const FAR_PLANE_MAX := 1.0e13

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

var system := CelestialSystem.new()


func _ready() -> void:
	system.setup()
	var planet: PlanetData = system.get_body("Earth")
	if planet == null:
		push_error("FlightScene: missing Earth resource.")
		return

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
	sky_controller.setup(vessel, world_environment, sun)
	hud.map_view = map_view
	hud.bind(vessel, staging)
	map_view.bind(vessel)


func _process(_delta: float) -> void:
	if vessel == null or vessel.planet == null:
		return
	# The launch-site patch only exists while the vessel is over the launch body.
	var over_site: bool = vessel.planet == floating_origin.surface_body
	var altitude: float = vessel.get_altitude_m()
	var terrain_visible: bool = over_site and altitude < TERRAIN_VISIBLE_ALTITUDE_M
	terrain.visible = terrain_visible
	pad.visible = terrain_visible
	_update_camera_far(terrain_visible)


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
