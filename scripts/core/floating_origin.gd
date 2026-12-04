class_name FloatingOrigin
extends Node
## Floating origin manager for the multi-body system.
##
## The vessel is pinned to (0, 0, 0) and the world is moved around it:
##
## * every celestial body is drawn at `body_position - vessel_position`, computed
##   by subtracting 64-bit system positions so the body under the vehicle keeps
##   metre precision while distant bodies are only approximate to the pixel,
## * `surface_anchor` (terrain, launchpad and debris) is placed at the launch
##   site's render position, so its geometry keeps small local coordinates.
##
## Both offsets are derived from the vessel's 64-bit position: subtracting two
## float32 positions at ~6.4e6 would quantise the pad to half a metre and make it
## shimmer during lift-off.

var vessel: FlightController
## Parent of the `PlanetBody` nodes, one per rendered body.
var bodies_root: Node3D
var surface_anchor: Node3D
## Body the surface frame belongs to (the launch body).
var surface_body: PlanetData
## Planet-centred position of the surface frame's origin.
var surface_eci: Vector3 = Vector3.ZERO

## World translation currently applied to the reference body.
var world_offset: Vector3 = Vector3.ZERO


func _process(_delta: float) -> void:
	update_origin()


func update_origin() -> void:
	if vessel == null or vessel.planet == null:
		return
	world_offset = -vessel.orbital_position
	_update_bodies()
	_update_surface()


func _update_bodies() -> void:
	if bodies_root == null or vessel.system == null:
		return
	for child in bodies_root.get_children():
		var view: PlanetBody = child as PlanetBody
		if view == null or view.data == null:
			continue
		view.visible = view.data.render_mesh
		if not view.visible:
			continue
		# Subtraction happens in 64-bit floats inside relative_position(), so the
		# result stays exact next to the reference body.
		var relative: Vector3 = vessel.system.relative_position(
			vessel.planet, view.data, vessel.system.time_s
		)
		view.position = relative - vessel.orbital_position


func _update_surface() -> void:
	if surface_anchor == null:
		return
	var on_launch_body: bool = surface_body != null and vessel.planet == surface_body
	surface_anchor.visible = on_launch_body
	if not on_launch_body:
		return
	var site: Vector3 = surface_eci
	if vessel.system != null and surface_body != null:
		site += vessel.system.relative_position(vessel.planet, surface_body, vessel.system.time_s)
	surface_anchor.position = Vector3(
		site.x - vessel.position_x,
		site.y - vessel.position_y,
		site.z - vessel.position_z
	)
