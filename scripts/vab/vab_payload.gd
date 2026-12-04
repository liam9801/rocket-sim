extends Node
## Autoload (`VABPayload`). Holds the vehicle the player built until the flight
## scene takes it, so the two scenes stay independent of each other.

var _blueprint: Dictionary = {}


func set_blueprint(blueprint: Dictionary) -> void:
	_blueprint = blueprint.duplicate(true)


func has_blueprint() -> bool:
	return not _blueprint.is_empty()


## Returns the stored blueprint and clears it, so a later flight starts stock.
func take_blueprint() -> Dictionary:
	var result: Dictionary = _blueprint
	_blueprint = {}
	return result


func clear() -> void:
	_blueprint = {}
