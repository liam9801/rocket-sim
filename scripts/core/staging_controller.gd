class_name StagingController
extends Node
## Runs the staging sequence: fire the decoupler, release the spent stage as a
## rigid body with a separation impulse, then ignite the next stage.

signal staged(from_stage: int, to_stage: int)
signal stage_denied(reason: String)

@export var vessel: FlightController
@export var debris_root: Node3D
## When enabled the stage button is ignored until the safety is disengaged.
@export var safety_locked: bool = true


func request_stage() -> bool:
	if vessel == null:
		return false
	if safety_locked:
		stage_denied.emit("Safety lock engaged - tap SAFETY")
		return false
	if vessel.active_stage + 1 >= vessel.stages.size():
		stage_denied.emit("No further stages")
		return false

	var from_stage: int = vessel.active_stage
	var stage: RocketStage = vessel.stages[from_stage]
	if stage.decoupler != null:
		stage.decoupler.fire()

	vessel.separate_stage(from_stage, debris_root)
	vessel.activate_stage(from_stage + 1)
	staged.emit(from_stage, from_stage + 1)
	return true


func toggle_safety() -> void:
	safety_locked = not safety_locked
