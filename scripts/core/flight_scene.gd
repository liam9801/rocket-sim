extends Node3D
## Flight scene entry point. Builds the vehicle, places the pad on the planet
## surface and wires every subsystem together.

const SITE_ALTITUDE_M := 2.0

@onready var vessel: FlightController = $Vessel
@onready var floating_origin: FloatingOrigin = $FloatingOrigin
@onready var staging: StagingController = $StagingController
@onready var chase_camera: ChaseCamera = $ChaseCamera
@onready var world_root: Node3D = $WorldRoot
@onready var surface_anchor: Node3D = $SurfaceAnchor
@onready var terrain: LocalTerrain = $SurfaceAnchor/Terrain
@onready var pad: LaunchPad = $SurfaceAnchor/LaunchPad
@onready var debris_root: Node3D = $SurfaceAnchor/DebrisRoot
@onready var sky_controller: SkyController = $SkyController
@onready var world_environment: WorldEnvironment = $WorldEnvironment
@onready var sun: DirectionalLight3D = $Sun
@onready var hud: FlightHUD = $FlightHUD/HUD


func _ready() -> void:
	var planet: PlanetData = load("res://resources/planets/earth.tres") as PlanetData
	if planet == null:
		push_error("FlightScene: missing planet resource.")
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
	if blueprint.is_empty():
		RocketAssembly.build_stock_rocket(vessel)
	else:
		RocketAssembly.build_from_blueprint(vessel, blueprint)
	vessel.launch(planet, site_eci + Vector3.UP * SITE_ALTITUDE_M, site_eci)
	vessel.staging = staging

	staging.vessel = vessel
	staging.debris_root = debris_root

	floating_origin.world_root = world_root
	floating_origin.surface_anchor = surface_anchor
	floating_origin.surface_eci = site_eci
	floating_origin.vessel = vessel
	floating_origin.update_origin()

	chase_camera.target = vessel
	sky_controller.setup(vessel, world_environment, sun)
	hud.bind(vessel, staging)
