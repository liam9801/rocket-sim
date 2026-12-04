class_name VABCatalogEntry
extends RefCounted
## One entry in the VAB part catalogue. Everything shown in the picker comes
## from the part's `PartData` resource, so new `.tres` files appear with correct
## names, masses and radial flags without touching UI code.

var group: String = ""
var scene_path: String = ""
var data_path: String = ""
var blurb: String = ""

var _data: PartData = null


func _init(p_group: String, p_scene: String, p_data: String, p_blurb: String) -> void:
	group = p_group
	scene_path = p_scene
	data_path = p_data
	blurb = p_blurb


## Part definition, loaded once and cached.
func get_data() -> PartData:
	if _data == null:
		_data = load(data_path) as PartData
	return _data


func is_radial() -> bool:
	var value: PartData = get_data()
	return value != null and value.radial


func display_name() -> String:
	var value: PartData = get_data()
	if value == null:
		return scene_path.get_file().get_basename()
	return value.part_name


## Short mass/thrust summary shown under the part name.
func summary() -> String:
	var value: PartData = get_data()
	if value == null:
		return ""
	var parts: PackedStringArray = PackedStringArray()
	parts.append(_fmt_mass(value.dry_mass_kg + value.fuel_mass_kg))
	if value.fuel_mass_kg > 0.0:
		parts.append("%s prop" % _fmt_mass(value.fuel_mass_kg))
	if value.max_thrust_kn > 0.0:
		parts.append("%s kN" % _fmt_number(value.max_thrust_kn))
	if value.radial:
		parts.append("radial")
	return "  ".join(parts)


func _fmt_mass(kilograms: float) -> String:
	if kilograms >= 1000.0:
		return "%.1f t" % (kilograms / 1000.0)
	return "%d kg" % int(round(kilograms))


func _fmt_number(value: float) -> String:
	if value >= 1000.0:
		return "%.1f" % (value / 1000.0) + "k"
	return "%.0f" % value
