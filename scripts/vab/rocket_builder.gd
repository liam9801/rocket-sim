class_name VABRocketBuilder
extends RefCounted
## The VAB assembly model.
##
## * Stack parts snap bottom-to-top. Engines drop in at the bottom, everything
##   else stacks upward, which matches how a real vehicle is assembled.
## * Stages are derived from decouplers: a part's stage is the number of
##   decouplers below it, so the decoupler itself stays with the stage it fires.
## * Radial parts (fins, strap-on boosters) mount around the lowest tank with
##   1x / 2x / 4x symmetry.
## * The staging editor can move parts between stages and swap stage order;
##   those edits survive until the next structural change.
##
## Every number shown in the readout bar is computed from the same `PartData`
## the flight model uses, so the VAB predictions match the pad.

const G0 := 9.80665

var stack: Array[VABPartEntry] = []
var radials: Array[VABPartEntry] = []
## Radial symmetry for the next radial part: 1, 2 or 4.
var symmetry: int = 1

var _history: Array[VABPartEntry] = []


# --- Structure --------------------------------------------------------------

func clear() -> void:
	stack.clear()
	radials.clear()
	_history.clear()


## Rebuilds the stock two-stage orbital rocket: Titan under 20 t of core tank,
## a 4-wide separator, then a Valiant and the crew capsule.
func load_stock() -> void:
	clear()
	var order: Array[String] = [
		"sfs_titan",
		"sfs_tank_4x8",
		"sfs_separator_4",
		"sfs_valiant",
		"sfs_tank_4x4",
		"sfs_capsule",
	]
	for scene_name in order:
		var entry: VABCatalogEntry = PartCatalog.find_by_scene(scene_name)
		if entry != null:
			add_part(entry)


## Replaces the assembly with a ready-made vehicle (see RocketBlueprints).
## Returns an empty string on success, otherwise the reason nothing was loaded.
func load_preset(preset_name: String) -> String:
	var layout: Array[String] = RocketBlueprints.stack_for(preset_name)
	if layout.is_empty():
		return "UNKNOWN BLUEPRINT"
	clear()
	var placed: int = 0
	for scene_name in layout:
		var entry: VABCatalogEntry = PartCatalog.find_by_scene(scene_name)
		if entry == null:
			continue
		# Presets are complete stacks, so parts go on in the listed order and the
		# decouplers decide the stages afterwards.
		var item := VABPartEntry.new(entry)
		stack.append(item)
		_history.append(item)
		placed += 1
	if placed == 0:
		return "BLUEPRINT PARTS ARE MISSING"
	for spec in RocketBlueprints.radials_for(preset_name):
		if stack.is_empty():
			break
		var radial_entry: VABCatalogEntry = PartCatalog.find_by_scene(str(spec.get("scene", "")))
		if radial_entry == null:
			continue
		var radial_item := VABPartEntry.new(radial_entry)
		radial_item.host_index = clampi(int(spec.get("host", 0)), 0, stack.size() - 1)
		radial_item.radial_count = maxi(int(spec.get("count", 1)), 1)
		radials.append(radial_item)
		_history.append(radial_item)
	auto_assign_stages()
	return ""


## Adds a part. Returns an empty string on success, otherwise the reason.
func add_part(entry: VABCatalogEntry) -> String:
	if entry == null:
		return "Unknown part"
	if entry.get_data() == null:
		return "Part data is missing"
	var item := VABPartEntry.new(entry)
	if item.radial:
		var host: int = radial_host_index()
		if host < 0:
			return "Add a fuel tank before radial parts"
		item.host_index = host
		item.radial_count = maxi(symmetry, 1)
		radials.append(item)
	else:
		# Engines bolt on under the tanks of the stage being built: directly
		# above the highest decoupler, or at the very bottom before one exists.
		var insert_at: int = stack.size()
		if item.is_engine():
			insert_at = _last_decoupler_index() + 1
		stack.insert(insert_at, item)
		for radial in radials:
			if radial.host_index >= insert_at:
				radial.host_index += 1
	_history.append(item)
	auto_assign_stages()
	return ""


## Removes the most recently added part.
func remove_last() -> bool:
	if _history.is_empty():
		return false
	var item: VABPartEntry = _history.pop_back()
	if radials.has(item):
		radials.erase(item)
		auto_assign_stages()
		return true
	var index: int = stack.find(item)
	if index < 0:
		return false
	_remove_stack_at(index)
	auto_assign_stages()
	return true


## Takes one part back off the vehicle. Returns false when it was not placed.
func remove_entry(entry: VABPartEntry) -> bool:
	if entry == null:
		return false
	if radials.has(entry):
		radials.erase(entry)
		_history.erase(entry)
		auto_assign_stages()
		return true
	var index: int = stack.find(entry)
	if index < 0:
		return false
	_remove_stack_at(index)
	_history.erase(entry)
	auto_assign_stages()
	return true


## Index of the lowest tank in the stack, or -1 when there is nothing to mount to.
func radial_host_index() -> int:
	for i in stack.size():
		if stack[i].data != null and stack[i].data.part_type == PartData.PartType.TANK:
			return i
	for i in stack.size():
		if not stack[i].is_engine():
			return i
	return -1


## Physical parts this blueprint instantiates, with radial copies expanded.
func total_parts() -> int:
	var total: int = stack.size()
	for entry in radials:
		total += maxi(entry.radial_count, 1)
	return total


func is_empty() -> bool:
	return stack.is_empty() and radials.is_empty()


func has_engine() -> bool:
	for entry in stack:
		if entry.is_engine():
			return true
	for entry in radials:
		if entry.is_engine():
			return true
	return false


# --- Staging ----------------------------------------------------------------

## Derives every part's stage from the decouplers below it.
func auto_assign_stages() -> void:
	var decouplers_below: int = 0
	for entry in stack:
		entry.stage = decouplers_below
		if entry.is_decoupler():
			decouplers_below += 1
	for entry in radials:
		if entry.host_index >= 0 and entry.host_index < stack.size():
			entry.stage = stack[entry.host_index].stage
		else:
			entry.stage = 0


func stage_count() -> int:
	var highest: int = 0
	for entry in stack:
		highest = maxi(highest, entry.stage)
	for entry in radials:
		highest = maxi(highest, entry.stage)
	return highest + 1


func entries_in_stage(stage_index: int) -> Array[VABPartEntry]:
	var result: Array[VABPartEntry] = []
	for entry in stack:
		if entry.stage == stage_index:
			result.append(entry)
	for entry in radials:
		if entry.stage == stage_index:
			result.append(entry)
	return result


## Moves one part into another stage (drag and drop in the staging list).
## Returns an empty string on success, otherwise the reason the drop was refused.
##
## A decoupler is the hardware that releases its stage, so dragging one takes the
## stage boundary with it: the stages it spans are merged, because a stage with
## no decoupler left in it could never separate. Dropping a second decoupler into
## a stage is refused - only one charge can be the boundary.
func move_entry_to_stage(entry: VABPartEntry, stage_index: int) -> String:
	var error: String = staging_move_error(entry, stage_index)
	if not error.is_empty() or entry.stage == stage_index:
		return error
	if entry.is_decoupler():
		_merge_stages(entry.stage, stage_index)
	else:
		entry.stage = stage_index
	return ""


## Why a chip cannot be dropped on a stage, or "" when the drop is allowed.
func staging_move_error(entry: VABPartEntry, stage_index: int) -> String:
	if entry == null:
		return "UNKNOWN PART"
	if stage_index < 0 or stage_index >= stage_count():
		return "NO SUCH STAGE"
	if stage_index == entry.stage:
		return ""
	if entry.is_decoupler() and decouplers_in_stage(stage_index) > 0:
		return "STAGE %d ALREADY HAS A DECOUPLER" % (stage_index + 1)
	return ""


## How many decouplers sit in one stage.
func decouplers_in_stage(stage_index: int) -> int:
	var count: int = 0
	for entry in stack:
		if entry.stage == stage_index and entry.is_decoupler():
			count += 1
	for entry in radials:
		if entry.stage == stage_index and entry.is_decoupler():
			count += 1
	return count


## The staging problem shown on one stage card, or "" when the stage is fine.
func stage_warning(stage_index: int) -> String:
	if stage_index < 0 or stage_index >= stage_count():
		return ""
	var decouplers: int = decouplers_in_stage(stage_index)
	var last: int = stage_count() - 1
	if decouplers > 1:
		return "%d DECOUPLERS" % decouplers
	if decouplers == 0 and stage_index < last:
		return "NO DECOUPLER"
	if decouplers > 0 and stage_index == last:
		return "DECOUPLER NEVER FIRES"
	return ""


## Collapses the stages between `a` and `b` into one, renumbering the stages above.
func _merge_stages(a: int, b: int) -> void:
	var low: int = mini(a, b)
	var high: int = maxi(a, b)
	if low == high:
		return
	for entry in stack:
		if entry.stage >= low and entry.stage <= high:
			entry.stage = low
		elif entry.stage > high:
			entry.stage -= high - low
	for entry in radials:
		if entry.stage >= low and entry.stage <= high:
			entry.stage = low
		elif entry.stage > high:
			entry.stage -= high - low


## Swaps the contents of two stages, i.e. changes their firing order.
func swap_stages(a: int, b: int) -> void:
	if a == b:
		return
	for entry in stack:
		if entry.stage == a:
			entry.stage = b
		elif entry.stage == b:
			entry.stage = a
	for entry in radials:
		if entry.stage == a:
			entry.stage = b
		elif entry.stage == b:
			entry.stage = a


# --- Readouts ---------------------------------------------------------------

func total_mass_kg() -> float:
	var total: float = 0.0
	for entry in stack:
		total += entry.mass_kg()
	for entry in radials:
		total += entry.mass_kg()
	return total


func total_fuel_kg() -> float:
	var total: float = 0.0
	for entry in stack:
		total += entry.fuel_mass_kg()
	for entry in radials:
		total += entry.fuel_mass_kg()
	return total


## Sea-level thrust of the stage that fires first, in newtons.
func first_stage_thrust_n() -> float:
	var total: float = 0.0
	for entry in stack:
		if entry.stage == 0 and entry.is_engine():
			total += entry.thrust_n()
	for entry in radials:
		if entry.stage == 0 and entry.is_engine():
			total += entry.thrust_n()
	return total


## Lift-off thrust-to-weight ratio against Earth sea-level gravity.
func sea_level_twr() -> float:
	var mass: float = total_mass_kg()
	if mass <= 0.0:
		return 0.0
	return first_stage_thrust_n() / (mass * G0)


## Mass-flow weighted vacuum specific impulse of one stage, in seconds.
func stage_isp(stage_index: int) -> float:
	var thrust: float = 0.0
	var flow: float = 0.0
	for entry in entries_in_stage(stage_index):
		if not entry.is_engine() or entry.data == null:
			continue
		var isp: float = entry.data.isp_vacuum
		if isp <= 0.0:
			isp = entry.data.isp_sea_level
		if isp <= 0.0:
			continue
		thrust += entry.thrust_n()
		flow += entry.thrust_n() / (isp * G0)
	if flow <= 0.0:
		return 0.0
	return thrust / (flow * G0)


## Mass still attached when this stage lights, i.e. every part in it or above it.
func stage_liftoff_mass_kg(stage_index: int) -> float:
	var total: float = 0.0
	for entry in stack:
		if entry.stage >= stage_index:
			total += entry.mass_kg()
	for entry in radials:
		if entry.stage >= stage_index:
			total += entry.mass_kg()
	return total


func stage_fuel_kg(stage_index: int) -> float:
	var total: float = 0.0
	for entry in entries_in_stage(stage_index):
		total += entry.fuel_mass_kg()
	return total


## Ideal delta-v of one stage from the rocket equation, in m/s.
func stage_delta_v(stage_index: int) -> float:
	var m0: float = stage_liftoff_mass_kg(stage_index)
	var fuel: float = stage_fuel_kg(stage_index)
	if fuel <= 0.0 or m0 <= fuel:
		return 0.0
	var isp: float = stage_isp(stage_index)
	if isp <= 0.0:
		return 0.0
	return isp * G0 * log(m0 / (m0 - fuel))


func total_delta_v() -> float:
	var total: float = 0.0
	for i in stage_count():
		total += stage_delta_v(i)
	return total


func stack_height_m() -> float:
	var total: float = 0.0
	for entry in stack:
		if entry.data != null:
			total += entry.data.height_m
	return total


func max_radius_m() -> float:
	var widest: float = 0.0
	for entry in stack:
		if entry.data != null:
			widest = maxf(widest, entry.data.radius_m)
	for entry in radials:
		if entry.data == null or entry.host_index < 0 or entry.host_index >= stack.size():
			continue
		var host: VABPartEntry = stack[entry.host_index]
		if host.data == null:
			continue
		widest = maxf(widest, host.data.radius_m + entry.data.radial_offset_m + entry.data.radius_m)
	return widest


# --- Serialisation ----------------------------------------------------------

## Plain-data description of the vehicle, handed to the flight scene.
func to_blueprint() -> Dictionary:
	var stack_data: Array[Dictionary] = []
	for entry in stack:
		stack_data.append({"scene": entry.scene_path, "stage": entry.stage})
	var radial_data: Array[Dictionary] = []
	for entry in radials:
		radial_data.append({
			"scene": entry.scene_path,
			"stage": entry.stage,
			"host": entry.host_index,
			"count": maxi(entry.radial_count, 1),
			"offset": entry.data.radial_offset_m if entry.data != null else 0.0,
			"mount": entry.data.radial_mount_ratio if entry.data != null else 0.05,
		})
	return {
		"version": 1,
		"stack": stack_data,
		"radials": radial_data,
	}


func _last_decoupler_index() -> int:
	var found: int = -1
	for i in stack.size():
		if stack[i].is_decoupler():
			found = i
	return found


func _remove_stack_at(index: int) -> void:
	if index < 0 or index >= stack.size():
		return
	stack.remove_at(index)
	var kept: Array[VABPartEntry] = []
	for entry in radials:
		if entry.host_index == index:
			continue
		if entry.host_index > index:
			entry.host_index -= 1
		kept.append(entry)
	radials = kept
