extends Node
## Autoload (`VABPayload`). Holds the vehicle the player built until the flight
## scene takes it, so the two scenes stay independent of each other.

var _blueprint: Dictionary = {}


func set_blueprint(blueprint: Dictionary) -> void:
	_blueprint = blueprint.duplicate(true)


func has_blueprint() -> bool:
	return not _blueprint.is_empty()


## Returns the stored vehicle. The blueprint is kept, so RESTART FLIGHT rebuilds
## the same rocket instead of dropping back to the stock one; launching a new
## vehicle from the VAB simply replaces it.
func take_blueprint() -> Dictionary:
	return _blueprint.duplicate(true)


func clear() -> void:
	_blueprint = {}
