class_name PlanetBody
extends Node3D
## Visible globe for one `PlanetData`.
##
## The mesh is sized from the resource so a body added as a `.tres` file shows up
## at the right scale without hand-editing a scene. An optional atmosphere shell
## is added whenever the body has one, and a scene may supply its own material
## (Earth uses the procedural continent shader).

@export var data: PlanetData
## When true the surface gets a plain material in the body's `surface_color`.
@export var use_data_color: bool = true
## Strength of the atmospheric limb, if the body has an atmosphere.
@export_range(0.0, 4.0, 0.05) var atmosphere_intensity: float = 1.1

var _surface: MeshInstance3D
var _atmosphere: MeshInstance3D


func _ready() -> void:
	build()


## (Re)builds the globe. Safe to call again after changing `data`.
func build() -> void:
	if data == null:
		push_warning("PlanetBody '%s' has no PlanetData." % name)
		return

	_surface = _ensure_child("Surface")
	var sphere := SphereMesh.new()
	sphere.radius = data.radius_m
	sphere.height = data.radius_m * 2.0
	sphere.radial_segments = 96
	sphere.rings = 64
	_surface.mesh = sphere
	_surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _surface.material_override == null and use_data_color:
		var material := StandardMaterial3D.new()
		material.albedo_color = data.surface_color
		material.metallic = 0.0
		material.roughness = 0.96
		_surface.material_override = material
	_surface.visible = data.render_mesh

	_build_atmosphere()


func _build_atmosphere() -> void:
	_atmosphere = _ensure_child("Atmosphere")
	var has_atmosphere: bool = data.atmosphere_height_m > 0.0 and data.render_mesh
	_atmosphere.visible = has_atmosphere
	if not has_atmosphere:
		return

	var shell := SphereMesh.new()
	shell.radius = data.radius_m + data.atmosphere_height_m
	shell.height = shell.radius * 2.0
	shell.radial_segments = 72
	shell.rings = 48
	_atmosphere.mesh = shell
	_atmosphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _atmosphere.material_override == null:
		var shader: Shader = load("res://shaders/atmosphere_shell.gdshader") as Shader
		if shader == null:
			return
		var material := ShaderMaterial.new()
		material.shader = shader
		material.set_shader_parameter("atmosphere_color", data.surface_color.lightened(0.45))
		material.set_shader_parameter("intensity", atmosphere_intensity)
		_atmosphere.material_override = material


## Shows or hides the atmospheric limb.
##
## The shell is drawn double-sided so the blue rim reads from orbit. Seen from
## inside it, the same surface adds a blue wash over the whole sky, so the
## flight scene hides it while the vessel is under the atmosphere ceiling.
func set_atmosphere_visible(value: bool) -> void:
	if _atmosphere == null or data == null:
		return
	_atmosphere.visible = value and data.atmosphere_height_m > 0.0 and data.render_mesh


func _ensure_child(child_name: String) -> MeshInstance3D:
	var existing: MeshInstance3D = get_node_or_null(child_name) as MeshInstance3D
	if existing != null:
		return existing
	var created := MeshInstance3D.new()
	created.name = child_name
	add_child(created)
	return created
