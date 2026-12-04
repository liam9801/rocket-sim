class_name DecouplerPart
extends RocketPart
## Interstage decoupler. `fire()` runs the pyrotechnic separation charge; the
## actual stage split is performed by the StagingController.

var is_fired: bool = false

var _burst: GPUParticles3D


func _build_visuals() -> void:
	super._build_visuals()
	if data == null:
		return
	# Dark interstage barrel with a visible separation ring.
	_add_cylinder(
		"Interstage",
		data.height_m * 0.9,
		data.radius_m * 0.98,
		data.radius_m * 0.98,
		Vector3(0.0, data.height_m * 0.5, 0.0),
		Color(0.16, 0.17, 0.19, 1.0),
		0.7,
		0.45
	)
	_add_cylinder(
		"SeparationRing",
		0.5,
		data.radius_m * 1.02,
		data.radius_m * 1.02,
		Vector3(0.0, data.height_m * 0.5, 0.0),
		Color(0.55, 0.42, 0.18, 1.0),
		0.9,
		0.3
	)
	_build_burst()


func _build_burst() -> void:
	_burst = GPUParticles3D.new()
	_burst.name = "SeparationBurst"
	_burst.amount = 48
	_burst.lifetime = 1.4
	_burst.one_shot = true
	_burst.explosiveness = 1.0
	_burst.emitting = false
	_burst.local_coords = false
	_burst.visibility_aabb = AABB(Vector3(-80.0, -80.0, -80.0), Vector3(160.0, 160.0, 160.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = data.radius_m * 1.1
	process.direction = Vector3(0.0, 1.0, 0.0)
	process.spread = 180.0
	process.initial_velocity_min = 12.0
	process.initial_velocity_max = 34.0
	process.gravity = Vector3(0.0, -2.0, 0.0)
	process.damping_min = 4.0
	process.damping_max = 10.0
	process.scale_min = 0.5
	process.scale_max = 1.4

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.95, 0.8, 0.9),
		Color(0.85, 0.85, 0.86, 0.5),
		Color(0.7, 0.72, 0.76, 0.0),
	])
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture
	_burst.process_material = process

	var quad := QuadMesh.new()
	quad.size = Vector2(3.0, 3.0)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_texture = make_soft_disc_texture()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	quad.material = material
	_burst.draw_pass_1 = quad
	_burst.position = Vector3(0.0, data.height_m * 0.5, 0.0)
	add_child(_burst)


## Fires the separation charge. Safe to call more than once.
func fire() -> void:
	if is_fired:
		return
	is_fired = true
	if _burst != null:
		_burst.restart()
		_burst.emitting = true
