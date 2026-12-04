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
## Both offsets are derived from the vessel's 64-bit position: subtracting two
## float32 positions at ~6.4e6 would quantise the pad to half a metre and make it
## shimmer during lift-off.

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
	world_offset = Vector3(-vessel.position_x, -vessel.position_y, -vessel.position_z)
	if world_root != null:
		world_root.position = world_offset
	if surface_anchor != null:
		# Small local offset, so the pad keeps centimetre precision at lift-off.
		surface_anchor.position = Vector3(
			surface_eci.x - vessel.position_x,
			surface_eci.y - vessel.position_y,
			surface_eci.z - vessel.position_z
		)
