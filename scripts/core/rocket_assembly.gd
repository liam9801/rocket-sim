class_name RocketAssembly
extends RefCounted
## Builds a rocket from pre-configured part scenes and registers the stage tree.
##
## Two entry points:
## * `build_stock_rocket` for the default two-stage orbital vehicle,
## * `build_from_blueprint` for anything the VAB serialised.

## Instantiates the stock two-stage orbital rocket inside `vessel`.
##
## Spaceflight Simulator's own two-stage stack: a Titan under a 4x8 tank, a
## 4-wide separator, a Valiant on a 4x4 tank and the capsule. The stage numbers
## are stated here rather than read from the part data, so the same parts can
## sit in any stage when a VAB blueprint places them.
static func build_stock_rocket(vessel: FlightController) -> void:
	build_from_blueprint(vessel, {
		"stack": [
			{"scene": "res://scenes/parts/sfs_titan.tscn", "stage": 0},
			{"scene": "res://scenes/parts/sfs_tank_4x8.tscn", "stage": 0},
			{"scene": "res://scenes/parts/sfs_separator_4.tscn", "stage": 0},
			{"scene": "res://scenes/parts/sfs_valiant.tscn", "stage": 1},
			{"scene": "res://scenes/parts/sfs_tank_4x4.tscn", "stage": 1},
			{"scene": "res://scenes/parts/sfs_capsule.tscn", "stage": 1},
		],
		"radials": [],
	})


## Stacks any list of part scenes bottom-to-top using their attachment markers.
static func build_from_scenes(vessel: FlightController, scene_paths: Array[String]) -> void:
	if vessel == null:
		return
	var previous: RocketPart = null
	for path in scene_paths:
		var part: RocketPart = _instantiate_part(path)
		if part == null:
			continue
		vessel.add_part(part)
		# _ready() has run on add_child(), so the markers are already sized.
		if previous == null:
			part.position = Vector3.ZERO
		else:
			part.attach_above(previous)
		previous = part
	vessel.finalise_assembly()


## Builds a VAB blueprint: a bottom-to-top stack plus radial parts mounted
## around a host stack index with 1x / 2x / 4x symmetry.
##
## The blueprint layout is:
## `{"stack": [{"scene", "stage"}], "radials": [{"scene", "stage", "host",
## "count", "offset", "mount"}]}`.
static func build_from_blueprint(vessel: FlightController, blueprint: Dictionary) -> void:
	if vessel == null or blueprint.is_empty():
		return

	var placed: Array[RocketPart] = []
	var previous: RocketPart = null
	for item in blueprint.get("stack", []):
		var entry: Dictionary = item
		var part: RocketPart = _instantiate_part(str(entry.get("scene", "")))
		if part == null:
			continue
		vessel.add_part(part)
		if previous == null:
			part.position = Vector3.ZERO
		else:
			part.attach_above(previous)
		# _ready() has already copied data.stage_index, so override it afterwards.
		part.stage_index = int(entry.get("stage", 0))
		placed.append(part)
		previous = part

	var radial_index: int = 0
	for item in blueprint.get("radials", []):
		var entry: Dictionary = item
		var host_index: int = int(entry.get("host", -1))
		if host_index < 0 or host_index >= placed.size():
			continue
		var host: RocketPart = placed[host_index]
		var count: int = maxi(int(entry.get("count", 1)), 1)
		var offset: float = float(entry.get("offset", 0.0))
		var mount: float = clampf(float(entry.get("mount", 0.05)), 0.0, 1.0)
		var scene_path: String = str(entry.get("scene", ""))
		var ring_radius: float = maxf(host.get_radius() + offset, 0.1)
		var ring_height: float = host.position.y + host.get_height() * mount
		for i in count:
			var radial: RocketPart = _instantiate_part(scene_path)
			if radial == null:
				continue
			radial.name = "Radial%d_%d" % [radial_index, i]
			vessel.add_part(radial)
			var angle: float = TAU * float(i) / float(count)
			radial.position = Vector3(cos(angle) * ring_radius, ring_height, sin(angle) * ring_radius)
			# Local +X points away from the stack, so fins and struts face outward.
			radial.rotation = Vector3(0.0, -angle, 0.0)
			radial.stage_index = int(entry.get("stage", 0))
		radial_index += 1

	vessel.finalise_assembly()


static func _instantiate_part(path: String) -> RocketPart:
	if path.is_empty():
		return null
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		push_error("RocketAssembly: could not load part scene '%s'" % path)
		return null
	var part: RocketPart = packed.instantiate() as RocketPart
	if part == null:
		push_error("RocketAssembly: '%s' does not extend RocketPart" % path)
	return part
