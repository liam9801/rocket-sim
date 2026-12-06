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


## The part set of Spaceflight Simulator at its published values: 4 / 6 / 8
## metre tanks whose dry mass is a tenth of the full tank, five engines with
## their real mass, thrust and specific impulse, and the capsule, separators,
## nose cones, heat shield, thruster and leg that go with them.
static func _build() -> void:
	_entries.clear()
	_add(PODS, "sfs_capsule", "SFS Capsule. 4 t, 3 m tall, three crew.")
	_add(TANKS, "sfs_tank_4x2", "4 m wide, 2 m tall. 5 t full, 4.5 t of fuel.")
	_add(TANKS, "sfs_tank_4x4", "4 m wide, 4 m tall. 10 t full, 9 t of fuel.")
	_add(TANKS, "sfs_tank_4x6", "4 m wide, 6 m tall. 15 t full, 13.5 t of fuel.")
	_add(TANKS, "sfs_tank_4x8", "4 m wide, 8 m tall. 20 t full, 18 t of fuel.")
	_add(TANKS, "sfs_tank_6x2", "6 m wide, 2 m tall. 7.5 t full, 6.75 t of fuel.")
	_add(TANKS, "sfs_tank_6x4", "6 m wide, 4 m tall. 15 t full, 13.5 t of fuel.")
	_add(TANKS, "sfs_tank_6x6", "6 m wide, 6 m tall. 22.5 t full, 20.25 t of fuel.")
	_add(TANKS, "sfs_tank_6x8", "6 m wide, 8 m tall. 30 t full, 27 t of fuel.")
	_add(TANKS, "sfs_tank_8x2", "8 m wide, 2 m tall. 10 t full, 9 t of fuel.")
	_add(TANKS, "sfs_tank_8x4", "8 m wide, 4 m tall. 20 t full, 18 t of fuel.")
	_add(TANKS, "sfs_tank_8x6", "8 m wide, 6 m tall. 30 t full, 27 t of fuel.")
	_add(TANKS, "sfs_tank_8x8", "8 m wide, 8 m tall. 40 t full, 36 t of fuel.")
	_add(ENGINES, "sfs_kolibri", "Kolibri. 0.5 t, 15 t thrust, 260 s. Lander bell.")
	_add(ENGINES, "sfs_valiant", "Valiant. 2 t, 40 t thrust, 280 s. Efficient upper stage.")
	_add(ENGINES, "sfs_peregrine", "Peregrine. 2 t, 75 t thrust, 240 s.")
	_add(ENGINES, "sfs_hawk", "Hawk. 3.5 t, 120 t thrust, 240 s. First-stage bell.")
	_add(ENGINES, "sfs_titan", "Titan. 12 t, 400 t thrust, 240 s. Biggest bell in the set.")
	_add(ENGINES, "sfs_rcs", "RCS thruster. 0.05 t, 1.5 t thrust. Mounts radially.")
	_add(DECOUPLERS, "sfs_separator_4", "4-wide separator. 0.4 t, 40 kN charge.")
	_add(DECOUPLERS, "sfs_separator_6", "6-wide separator. 0.6 t, 60 kN charge.")
	_add(AERODYNAMICS, "sfs_nose_4", "4-wide nose cone. 0.25 t.")
	_add(AERODYNAMICS, "sfs_nose_6", "6-wide nose cone. 0.15 t.")
	_add(AERODYNAMICS, "sfs_heatshield_4", "4-wide heat shield. 0.5 t, 6,000 C.")
	_add(LANDING, "sfs_leg", "Small landing leg. 0.5 t, mounts radially.")


static func _add(group: String, scene_name: String, blurb: String) -> void:
	_entries.append(VABCatalogEntry.new(
		group,
		PART_FOLDER + scene_name + ".tscn",
		DATA_FOLDER + scene_name + "_data.tres",
		blurb
	))
