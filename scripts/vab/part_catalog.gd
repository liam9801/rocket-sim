class_name PartCatalog
extends RefCounted
## The VAB part catalogue, grouped the way the left-hand picker shows it.
## Adding a part is one line here plus its `.tscn` / `.tres` pair.

const PODS := "PODS"
const TANKS := "FUEL TANKS"
const ENGINES := "ENGINES"
const DECOUPLERS := "DECOUPLERS"
const AERODYNAMICS := "AERODYNAMICS"
const LANDING := "LANDING LEGS"

const GROUP_ORDER: Array[String] = [PODS, TANKS, ENGINES, DECOUPLERS, AERODYNAMICS, LANDING]

const PART_FOLDER := "res://scenes/parts/"
const DATA_FOLDER := "res://resources/parts/"

static var _entries: Array[VABCatalogEntry] = []


## Every catalogue entry, in picker order.
static func entries() -> Array[VABCatalogEntry]:
	if _entries.is_empty():
		_build()
	return _entries


## Group names in display order.
static func groups() -> Array[String]:
	return GROUP_ORDER


static func entries_in(group: String) -> Array[VABCatalogEntry]:
	var result: Array[VABCatalogEntry] = []
	for entry in entries():
		if entry.group == group:
			result.append(entry)
	return result


## Finds an entry by its scene file base name, e.g. "booster_tank".
static func find_by_scene(scene_name: String) -> VABCatalogEntry:
	for entry in entries():
		if entry.scene_path.get_file().get_basename() == scene_name:
			return entry
	return null


static func _build() -> void:
	_entries.clear()
	_add(PODS, "crew_capsule", "Pressurised capsule with an integrated nose cone and escape mast.")
	_add(TANKS, "booster_tank", "42 m LOX/RP-1 core tank for the first stage.")
	_add(TANKS, "heavy_booster_tank", "Stretched heavy-lift tank for oversized core stages.")
	_add(TANKS, "upper_stage_tank", "Short upper-stage tank sized for vacuum burns.")
	_add(ENGINES, "merlin_cluster", "Nine sea-level bells. 7,605 kN at lift-off.")
	_add(ENGINES, "vacuum_engine", "Vacuum-optimised single bell, 348 s specific impulse.")
	_add(ENGINES, "side_booster", "Strap-on booster pod. Mounts radially in symmetry.")
	_add(DECOUPLERS, "interstage_decoupler", "Pyrotechnic interstage that releases the stage below.")
	_add(AERODYNAMICS, "fairing", "Payload fairing cone that caps the stack.")
	_add(AERODYNAMICS, "radial_fin", "Swept fin for aerodynamic stability. Mounts radially.")
	_add(LANDING, "landing_leg", "Deployable leg. Survives a 6 m/s touchdown on airless ground.")


static func _add(group: String, scene_name: String, blurb: String) -> void:
	_entries.append(VABCatalogEntry.new(
		group,
		PART_FOLDER + scene_name + ".tscn",
		DATA_FOLDER + scene_name + "_data.tres",
		blurb
	))
