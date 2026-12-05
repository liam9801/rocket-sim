extends Node3D
## Vehicle Assembly Building entry point.
##
## The scene keeps one `FlightController` as the live preview of the assembly:
## it is rebuilt from the blueprint after every edit, so the 3D model, the mass
## readout and what flies are always the same vehicle.

const FLIGHT_SCENE := "res://scenes/main/flight_scene.tscn"

@onready var assembly_root: Node3D = $AssemblyRoot
@onready var camera_rig: VABCamera = $CameraRig
@onready var hud: VABHUD = $VABUI/HUD

var builder := VABRocketBuilder.new()
var vessel: FlightController = null


func _ready() -> void:
	hud.camera_rig = camera_rig
	hud.bind(builder)
	hud.part_requested.connect(_on_part_requested)
	hud.undo_requested.connect(_on_undo_requested)
	hud.clear_requested.connect(_on_clear_requested)
	hud.symmetry_changed.connect(_on_symmetry_changed)
	hud.part_moved.connect(_on_part_moved)
	hud.stage_swapped.connect(_on_stage_swapped)
	hud.part_removed.connect(_on_part_removed)
	hud.launch_requested.connect(_on_launch_requested)
	hud.blueprint_load_requested.connect(_on_blueprint_load_requested)
	hud.view_mode_changed.connect(_on_view_mode_changed)
	builder.load_stock()
	_rebuild()


# --- Builder edits ----------------------------------------------------------

func _on_part_requested(entry: VABCatalogEntry) -> void:
	var error: String = builder.add_part(entry)
	if error.is_empty():
		_rebuild()
	else:
		hud.flash(error, true)


func _on_undo_requested() -> void:
	if builder.remove_last():
		_rebuild()


func _on_clear_requested() -> void:
	builder.clear()
	_rebuild()


func _on_symmetry_changed(value: int) -> void:
	builder.symmetry = clampi(value, 1, 4)
	hud.refresh()


func _on_part_moved(entry: VABPartEntry, stage_index: int) -> void:
	var error: String = builder.move_entry_to_stage(entry, stage_index)
	if not error.is_empty():
		hud.flash(error, true)
		hud.refresh()
		return
	_rebuild()


func _on_part_removed(entry: VABPartEntry) -> void:
	if builder.remove_entry(entry):
		_rebuild()
		hud.flash("REMOVED %s" % entry.display_name().to_upper())


func _on_stage_swapped(stage_index: int, direction: int) -> void:
	var other: int = stage_index + direction
	if other < 0 or other >= builder.stage_count():
		return
	builder.swap_stages(stage_index, other)
	_rebuild()


func _on_blueprint_load_requested(blueprint_name: String) -> void:
	var error: String = builder.load_preset(blueprint_name)
	if not error.is_empty():
		hud.flash(error, true)
		return
	_rebuild()
	hud.flash("%s LOADED - %d PARTS" % [blueprint_name, builder.total_parts()])


## Switches the assembly camera between the orbiting 3D view and the 2D side
## elevation. The framing is refreshed so the stack stays fully in view.
func _on_view_mode_changed(is_2d: bool) -> void:
	camera_rig.set_2d(is_2d)
	camera_rig.frame(builder.stack_height_m(), builder.max_radius_m())
	hud.refresh()


# --- Launch handoff ---------------------------------------------------------

func _on_launch_requested() -> void:
	if builder.is_empty():
		hud.flash("THE ASSEMBLY IS EMPTY", true)
		return
	if not builder.has_engine():
		hud.flash("NO ENGINE - ADD ONE TO FLY", true)
		return
	if builder.sea_level_twr() < 1.0:
		hud.flash("TWR BELOW 1.0 - THE ROCKET WILL NOT LIFT", true)
	var payload: Node = get_node_or_null("/root/VABPayload")
	if payload == null or not payload.has_method("set_blueprint"):
		hud.flash("LAUNCH PAYLOAD IS MISSING", true)
		return
	payload.call("set_blueprint", builder.to_blueprint())
	var error: Error = get_tree().change_scene_to_file(FLIGHT_SCENE)
	if error != OK:
		hud.flash("COULD NOT LOAD THE FLIGHT SCENE", true)


# --- Preview ----------------------------------------------------------------

func _rebuild() -> void:
	if vessel != null:
		vessel.free()
		vessel = null
	if builder.stack.is_empty():
		hud.refresh()
		camera_rig.frame(12.0, 2.0)
		return
	vessel = FlightController.new()
	vessel.name = "VABVessel"
	assembly_root.add_child(vessel)
	RocketAssembly.build_from_blueprint(vessel, builder.to_blueprint())
	camera_rig.frame(builder.stack_height_m(), builder.max_radius_m())
	hud.refresh()
