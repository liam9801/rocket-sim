class_name EnginePart
extends RocketPart
## Engine (or engine cluster) part.
##
## The thrust model lives in `PartData`; this node adds the visual bell cluster,
## GPU exhaust particles and a dynamic engine light driven by throttle and
## ambient pressure.

var _flame_core: GPUParticles3D
var _flame_plume: GPUParticles3D
var _smoke: GPUParticles3D
var _light: OmniLight3D


func _build_visuals() -> void:
	if data == null:
		return
	var radius: float = data.radius_m
	var bell_height: float = data.height_m * 0.86
	# Structural thrust plate at the top of the engine section.
	_add_cylinder(
		"ThrustPlate",
		maxf(data.height_m - bell_height, 0.3),
		radius,
		radius,
		Vector3(0.0, bell_height + maxf(data.height_m - bell_height, 0.3) * 0.5, 0.0),
		data.accent_color,
		0.75,
		0.35
	)
	var bell_color := Color(0.30, 0.31, 0.34, 1.0)
	var engine_count: int = maxi(data.engine_count, 1)
	if engine_count == 1:
		_add_cylinder("Bell", bell_height, radius * 0.28, radius * 0.46, Vector3(0.0, bell_height * 0.5, 0.0), bell_color, 0.9, 0.28)
	else:
		var ring_count: int = engine_count - 1
		for i in ring_count:
			var angle := TAU * float(i) / float(ring_count)
			var offset := Vector3(cos(angle), 0.0, sin(angle)) * radius * 0.60
			_add_cylinder(
				"Bell%d" % i,
				bell_height,
				radius * 0.24,
				radius * 0.40,
				Vector3(offset.x, bell_height * 0.5, offset.z),
				bell_color,
				0.9,
				0.28
			)
		_add_cylinder(
			"BellCenter",
			bell_height,
			radius * 0.24,
			radius * 0.40,
			Vector3(0.0, bell_height * 0.5, 0.0),
			bell_color,
			0.9,
			0.28
		)
	_build_effects(radius)


func _build_effects(radius: float) -> void:
	_flame_core = _make_flame(radius * 0.85, 0.42, 70.0, 0.05, Color(1.0, 0.96, 0.82, 1.0), "FlameCore")
	_flame_core.position = Vector3(0.0, -0.6, 0.0)
	_flame_plume = _make_flame(radius * 1.5, 0.75, 45.0, 0.02, Color(1.0, 0.62, 0.22, 1.0), "FlamePlume")
	_flame_plume.position = Vector3(0.0, -1.4, 0.0)
	_flame_plume.amount = 72
	_smoke = _make_smoke(radius * 2.4)
	_smoke.position = Vector3(0.0, -6.0, 0.0)

	_light = OmniLight3D.new()
	_light.name = "EngineLight"
	_light.position = Vector3(0.0, -4.0, 0.0)
	_light.light_color = Color(1.0, 0.72, 0.42, 1.0)
	_light.omni_range = 90.0
	_light.light_energy = 0.0
	_light.visible = false
	_light.shadow_enabled = false
	add_child(_light)


func _make_flame(
	size: float,
	lifetime: float,
	speed: float,
	inner_scale: float,
	tint: Color,
	node_name: String
) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = node_name
	particles.amount = 96
	particles.lifetime = lifetime
	particles.local_coords = false
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-90.0, -260.0, -90.0), Vector3(180.0, 320.0, 180.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = maxf(size * 0.85, 0.2)
	process.direction = Vector3(0.0, -1.0, 0.0)
	process.spread = 7.0
	process.initial_velocity_min = speed * 0.75
	process.initial_velocity_max = speed * 1.4
	process.gravity = Vector3.ZERO
	process.damping_min = 6.0
	process.damping_max = 18.0
	process.scale_min = maxf(size * 0.35, 0.5)
	process.scale_max = maxf(size * 0.7, 1.0)

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.6, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		tint,
		Color(tint.r * 0.85, tint.g * 0.42, 0.10, 0.45),
		Color(0.10, 0.08, 0.07, 0.0),
	])
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, maxf(inner_scale, 0.05)))
	scale_curve.add_point(Vector2(0.25, 1.0))
	scale_curve.add_point(Vector2(1.0, 0.18))
	var curve_texture := CurveTexture.new()
	curve_texture.curve = scale_curve
	process.scale_curve = curve_texture
	particles.process_material = process

	var quad := QuadMesh.new()
	quad.size = Vector2(size * 2.2, size * 3.4)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	material.albedo_texture = make_soft_disc_texture()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	quad.material = material
	particles.draw_pass_1 = quad
	add_child(particles)
	return particles


func _make_smoke(size: float) -> GPUParticles3D:
	var particles := GPUParticles3D.new()
	particles.name = "ExhaustSmoke"
	particles.amount = 64
	particles.lifetime = 3.4
	particles.local_coords = false
	particles.emitting = false
	particles.visibility_aabb = AABB(Vector3(-140.0, -260.0, -140.0), Vector3(280.0, 360.0, 280.0))

	var process := ParticleProcessMaterial.new()
	process.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	process.emission_sphere_radius = maxf(size * 0.4, 0.5)
	process.direction = Vector3(0.0, -1.0, 0.0)
	process.spread = 26.0
	process.initial_velocity_min = 12.0
	process.initial_velocity_max = 32.0
	process.gravity = Vector3(0.0, 1.2, 0.0)
	process.damping_min = 3.0
	process.damping_max = 8.0
	process.scale_min = maxf(size * 0.5, 1.0)
	process.scale_max = maxf(size * 0.9, 1.6)
	process.angle_min = 0.0
	process.angle_max = 360.0

	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.4, 1.0])
	ramp.colors = PackedColorArray([
		Color(1.0, 0.86, 0.68, 0.55),
		Color(0.78, 0.79, 0.81, 0.32),
		Color(0.66, 0.68, 0.72, 0.0),
	])
	var ramp_texture := GradientTexture1D.new()
	ramp_texture.gradient = ramp
	process.color_ramp = ramp_texture

	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.25))
	scale_curve.add_point(Vector2(0.4, 0.85))
	scale_curve.add_point(Vector2(1.0, 1.7))
	var curve_texture := CurveTexture.new()
	curve_texture.curve = scale_curve
	process.scale_curve = curve_texture
	particles.process_material = process

	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	material.albedo_texture = make_soft_disc_texture()
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	quad.material = material
	particles.draw_pass_1 = quad
	add_child(particles)
	return particles


## Drives the flame, smoke and light from the current engine state.
func set_engine_state(burning: bool, throttle_value: float, pressure_ratio: float) -> void:
	var active: bool = burning and throttle_value > 0.01
	if _flame_core != null:
		_flame_core.emitting = active
		_flame_core.speed_scale = lerpf(0.55, 1.6, throttle_value)
	if _flame_plume != null:
		_flame_plume.emitting = active
		_flame_plume.speed_scale = lerpf(0.6, 1.5, throttle_value)
	if _smoke != null:
		# Smoke only exists where there is air to be entrained.
		_smoke.emitting = active and pressure_ratio > 0.06
	if _light != null:
		_light.visible = active
		_light.light_energy = throttle_value * (3.0 + pressure_ratio * 2.0)
		_light.omni_range = 40.0 + throttle_value * 90.0


## Thrust produced by this part at the given ambient pressure ratio (1 = sea level).
func get_thrust_n(pressure_ratio: float) -> float:
	if data == null:
		return 0.0
	var clamped: float = clampf(pressure_ratio, 0.0, 1.0)
	return lerpf(data.get_max_thrust_n(), data.get_vacuum_thrust_n(), 1.0 - clamped)


## Specific impulse at the given ambient pressure ratio, in seconds.
func get_isp(pressure_ratio: float) -> float:
	if data == null or data.isp_sea_level <= 0.0:
		return 0.0
	if data.isp_vacuum <= 0.0:
		return data.isp_sea_level
	return lerpf(data.isp_sea_level, data.isp_vacuum, 1.0 - clampf(pressure_ratio, 0.0, 1.0))
