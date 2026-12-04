class_name RocketAssembly
extends RefCounted
## Builds a rocket from pre-configured part scenes and registers the stage tree.
##
## Adding a new rocket is just a new array of `.tscn` paths in stacking order
## (bottom to top), optionally with swapped `PartData` resources.

const STOCK_PART_SCENES: Array[String] = [
	"res://scenes/parts/merlin_cluster.tscn",
	"res://scenes/parts/booster_tank.tscn",
	"res://scenes/parts/interstage_decoupler.tscn",
	"res://scenes/parts/vacuum_engine.tscn",
	"res://scenes/parts/upper_stage_tank.tscn",
	"res://scenes/parts/crew_capsule.tscn",
]


## Instantiates the stock two-stage orbital rocket inside `vessel`.
static func build_stock_rocket(vessel: FlightController) -> void:
	build_from_scenes(vessel, STOCK_PART_SCENES)


## Stacks any list of part scenes bottom-to-top using their attachment markers.
static func build_from_scenes(vessel: FlightController, scene_paths: Array[String]) -> void:
	if vessel == null:
		return
	var previous: RocketPart = null
	for path in scene_paths:
		var packed: PackedScene = load(path) as PackedScene
		if packed == null:
			push_error("RocketAssembly: could not load part scene '%s'" % path)
			continue
		var part: RocketPart = packed.instantiate() as RocketPart
		if part == null:
			push_error("RocketAssembly: '%s' does not extend RocketPart" % path)
			continue
		vessel.add_part(part)
		# _ready() has run on add_child(), so the markers are already sized.
		if previous == null:
			part.position = Vector3.ZERO
		else:
			part.attach_above(previous)
		previous = part
	vessel.finalise_assembly()
