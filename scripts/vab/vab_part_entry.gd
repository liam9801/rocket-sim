class_name VABPartEntry
extends RefCounted
## One placed part in the assembly. Radial entries stand for `radial_count`
## copies arranged symmetrically around `host_index` in the stack.

var catalog: VABCatalogEntry = null
var data: PartData = null
var scene_path: String = ""
var stage: int = 0
var radial: bool = false
var radial_count: int = 1
var host_index: int = -1


func _init(entry: VABCatalogEntry) -> void:
	catalog = entry
	if entry != null:
		scene_path = entry.scene_path
		data = entry.get_data()
	if data != null:
		radial = data.radial


## How many physical parts this entry puts on the vehicle.
func copies() -> int:
	return maxi(radial_count, 1) if radial else 1


func display_name() -> String:
	if data == null:
		return "Unknown Part"
	if radial and radial_count > 1:
		return "%s x%d" % [data.part_name, radial_count]
	return data.part_name


func dry_mass_kg() -> float:
	if data == null:
		return 0.0
	return data.dry_mass_kg * float(copies())


func fuel_mass_kg() -> float:
	if data == null:
		return 0.0
	return data.fuel_mass_kg * float(copies())


func mass_kg() -> float:
	return dry_mass_kg() + fuel_mass_kg()


func is_engine() -> bool:
	return data != null and data.max_thrust_kn > 0.0


func thrust_n() -> float:
	if data == null:
		return 0.0
	return data.max_thrust_kn * 1000.0 * float(copies())


func is_decoupler() -> bool:
	return data != null and data.part_type == PartData.PartType.DECOUPLER
