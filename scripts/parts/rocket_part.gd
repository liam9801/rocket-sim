class_name RocketPart
extends Node3D
## Base class for every stackable part.
##
## A part owns a `PartData` resource, two `Marker3D` attachment points (bottom at
## the part origin, top at `height_m`) and its procedural hull geometry. Parts are
## stacked by aligning their bottom marker with the previous part's top marker,
## which is what builds the stage tree on the vessel.

## Physical definition of the part. Assigned by each part scene.
@export var data: PartData

## Stage this part ends up in (copied from `data.stage_index`).
var stage_index: int = 0
## Remaining propellant stored in this part, in kilograms.
var fuel_remaining_kg: float = 0.0

var top_marker: Marker3D
var bottom_marker: Marker3D

static var _soft_texture: ImageTexture


func _ready() -> void:
	_ensure_markers()
	_apply_data()
	_build_visuals()


# --- Attachment ------------------------------------------------------------

## Top attachment point (stack upward from here).
func get_top_attachment() -> Marker3D:
	_ensure_markers()
	return top_marker


## Bottom attachment point (sits on the part below).
func get_bottom_attachment() -> Marker3D:
	_ensure_markers()
	return bottom_marker


## Stacks this part directly on top of `part_below`, using the marker anchors.
func attach_above(part_below: RocketPart) -> void:
	if part_below == null:
		return
	var anchor: Vector3 = part_below.position + part_below.get_top_attachment().position
	position = anchor
	rotation = Vector3.ZERO


# --- Measurements ----------------------------------------------------------

func get_height() -> float:
	if data == null:
		return 1.0
	return data.height_m


func get_radius() -> float:
	if data == null:
		return 1.0
	return data.radius_m


func get_dry_mass() -> float:
	if data == null:
		return 0.0
	return data.dry_mass_kg


func get_current_mass() -> float:
	return get_dry_mass() + fuel_remaining_kg


## Offset of the part's geometric centre in its own local space.
func get_center_offset() -> Vector3:
	return Vector3(0.0, get_height() * 0.5, 0.0)


## Effective drag area (Cd * A) contributed by this part.
func get_drag_area() -> float:
	if data == null:
		return 0.0
	return data.get_drag_area()


# --- Internals -------------------------------------------------------------

func _ensure_markers() -> void:
	if bottom_marker == null:
		bottom_marker = get_node_or_null("BottomMarker") as Marker3D
		if bottom_marker == null:
			bottom_marker = Marker3D.new()
			bottom_marker.name = "BottomMarker"
			add_child(bottom_marker)
	if top_marker == null:
		top_marker = get_node_or_null("TopMarker") as Marker3D
		if top_marker == null:
			top_marker = Marker3D.new()
			top_marker.name = "TopMarker"
			add_child(top_marker)


func _apply_data() -> void:
	if data == null:
		push_warning("RocketPart '%s' has no PartData assigned." % name)
		return
	stage_index = data.stage_index
	fuel_remaining_kg = data.fuel_mass_kg
	bottom_marker.position = Vector3.ZERO
	top_marker.position = Vector3(0.0, data.height_m, 0.0)


## Builds hull geometry. Subclasses extend this with engines, cones or rings.
func _build_visuals() -> void:
	if data == null:
		return
	_add_cylinder(
		"Hull",
		data.height_m,
		data.radius_m,
		data.radius_m,
		Vector3(0.0, data.height_m * 0.5, 0.0),
		data.body_color,
		0.55,
		0.5
	)
	var band_height: float = minf(0.45, data.height_m * 0.06)
	_add_cylinder(
		"BandBottom",
		band_height,
		data.radius_m * 1.012,
		data.radius_m * 1.012,
		Vector3(0.0, band_height * 0.5, 0.0),
		data.accent_color,
		0.85,
		0.35
	)
	_add_cylinder(
		"BandTop",
		band_height,
		data.radius_m * 1.012,
		data.radius_m * 1.012,
		Vector3(0.0, data.height_m - band_height * 0.5, 0.0),
		data.accent_color,
		0.85,
		0.35
	)


# --- Visual helpers shared by subclasses -----------------------------------

func _add_cylinder(
	node_name: String,
	height: float,
	top_radius: float,
	bottom_radius: float,
	center: Vector3,
	color: Color,
	metallic: float = 0.4,
	roughness: float = 0.5
) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.height = maxf(height, 0.01)
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.radial_segments = 24
	mesh.rings = 1
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = center
	instance.material_override = make_material(color, metallic, roughness)
	add_child(instance)
	return instance


func _add_box(node_name: String, box_size: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = box_size
	var instance := MeshInstance3D.new()
	instance.name = node_name
	instance.mesh = mesh
	instance.position = center
	instance.material_override = make_material(color, 0.6, 0.4)
	add_child(instance)
	return instance


## Shared standard material factory for hull parts.
##
## A touch of self-illumination keeps the hull readable in every lighting case:
## on the night side of a planet, against a black sky in orbit and while the
## vehicle is still inside the launch tower's shadow, the rocket can no longer
## turn into an invisible black silhouette.
static func make_material(color: Color, metallic: float = 0.4, roughness: float = 0.5) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.metallic = metallic
	material.roughness = roughness
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.22
	return material


## Soft round sprite used by exhaust particles (no external textures needed).
static func make_soft_disc_texture() -> ImageTexture:
	if _soft_texture != null:
		return _soft_texture
	var tex_size := 64
	var image := Image.create(tex_size, tex_size, false, Image.FORMAT_RGBA8)
	for y in tex_size:
		for x in tex_size:
			var uv := (Vector2(float(x), float(y)) + Vector2(0.5, 0.5)) / float(tex_size)
			var distance := (uv - Vector2(0.5, 0.5)).length() * 2.0
			var alpha := clampf(1.0 - distance, 0.0, 1.0)
			alpha = alpha * alpha
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	_soft_texture = ImageTexture.create_from_image(image)
	return _soft_texture
