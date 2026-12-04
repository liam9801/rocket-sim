class_name FloatingOrigin
extends Node
## Floating origin manager.
##
## The vessel is pinned to (0, 0, 0) and the world is moved around it:
##
## * `world_root` (Earth sphere and atmosphere shell) is translated by
##   `-vessel.orbital_position`,
## * `surface_anchor` (terrain, launchpad and debris) is translated to the
##   launch site's render position, so its geometry keeps small local
##   coordinates instead of re-quantising planet-scale ones every frame.
##
## Without the second part the pad would sit at ~6.4e6 on both sides of a float32
## subtraction and visibly shimmer by half a metre at lift-off.

var vessel: FlightController
var world_root: Node3D
var surface_anchor: Node3D
## Planet-centred position of the surface frame's origin.
var surface_eci: Vector3 = Vector3.ZERO

## World translation currently applied to the planet root.
var world_offset: Vector3 = Vector3.ZERO


func _process(_delta: float) -> void:
	update_origin()


func update_origin() -> void:
	if vessel == null:
		return
	world_offset = -vessel.orbital_position
	if world_root != null:
		world_root.position = world_offset
	if surface_anchor != null:
		surface_anchor.position = surface_eci + world_offset
