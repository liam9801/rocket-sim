class_name CarMesh
extends RefCounted
## Procedurally built hero car: a lofted coupe body in ground coordinates, glazed
## cabin with a painted roof and pillars, wheel-arch flares, lamps and four
## detailed wheels with tyres, rims, spokes and brakes. No external assets.

const RING_COUNT: int = 20

## Longitudinal stations, front (-Z) to rear (+Z), in metres above the ground.
const STATIONS: Array = [
	{"z": -2.16, "w": 0.66, "y0": 0.26, "y1": 0.62},
	{"z": -1.94, "w": 0.84, "y0": 0.21, "y1": 0.76},
	{"z": -1.45, "w": 0.93, "y0": 0.17, "y1": 0.88},
	{"z": -0.85, "w": 0.96, "y0": 0.15, "y1": 0.94},
	{"z": -0.15, "w": 0.97, "y0": 0.15, "y1": 0.96},
	{"z": 0.55, "w": 0.96, "y0": 0.16, "y1": 0.95},
	{"z": 1.20, "w": 0.94, "y0": 0.18, "y1": 0.90},
	{"z": 1.76, "w": 0.89, "y0": 0.21, "y1": 0.84},
	{"z": 2.14, "w": 0.80, "y0": 0.25, "y1": 0.76},
]

const CABIN_STATIONS: Array = [
	{"z": -0.95, "w": 0.72, "y0": 0.86, "y1": 1.06},
	{"z": -0.45, "w": 0.80, "y0": 0.88, "y1": 1.28},
	{"z": 0.10, "w": 0.81, "y0": 0.90, "y1": 1.34},
	{"z": 0.62, "w": 0.78, "y0": 0.90, "y1": 1.30},
	{"z": 1.05, "w": 0.68, "y0": 0.88, "y1": 1.06},
]

## Painted roof cap that sits just outside the glass canopy.
const ROOF_STATIONS: Array = [
	{"z": -0.47, "w": 0.70, "y0": 1.02, "y1": 1.30},
	{"z": 0.08, "w": 0.76, "y0": 1.00, "y1": 1.36},
	{"z": 0.62, "w": 0.72, "y0": 1.00, "y1": 1.32},
]

const WHEEL_ARCH_Z: Array[float] = [-1.30, 1.32]
const WHEEL_ARCH_COUNT: int = 18

## Wheel geometry is authored for a 0.35 m radius, 0.26 m wide wheel.
const TYRE_PROFILE: Array[Vector2] = [
	Vector2(-0.128, 0.250), Vector2(-0.132, 0.292), Vector2(-0.124, 0.322),
	Vector2(-0.104, 0.343), Vector2(-0.074, 0.350), Vector2(-0.050, 0.350),
	Vector2(-0.042, 0.342), Vector2(-0.034, 0.342), Vector2(-0.026, 0.350),
	Vector2(0.026, 0.350), Vector2(0.034, 0.342), Vector2(0.042, 0.342),
	Vector2(0.050, 0.350), Vector2(0.074, 0.350), Vector2(0.104, 0.343),
	Vector2(0.124, 0.322), Vector2(0.132, 0.292), Vector2(0.128, 0.250),
]
const BARREL_PROFILE: Array[Vector2] = [Vector2(-0.112, 0.249), Vector2(0.108, 0.249)]
const BARREL_BACK_PROFILE: Array[Vector2] = [Vector2(-0.090, 0.249), Vector2(-0.090, 0.004)]
const DISC_PROFILE: Array[Vector2] = [
	Vector2(0.012, 0.080), Vector2(0.012, 0.188), Vector2(0.040, 0.188),
	Vector2(0.040, 0.080), Vector2(0.012, 0.080),
]
const HUB_PROFILE: Array[Vector2] = [
	Vector2(-0.118, 0.006), Vector2(-0.118, 0.060), Vector2(-0.094, 0.070),
	Vector2(0.094, 0.070), Vector2(0.118, 0.060), Vector2(0.118, 0.006),
]
const LIP_OUT_PROFILE: Array[Vector2] = [
	Vector2(0.098, 0.246), Vector2(0.110, 0.254), Vector2(0.124, 0.254), Vector2(0.134, 0.246),
]
const LIP_IN_PROFILE: Array[Vector2] = [
	Vector2(-0.134, 0.246), Vector2(-0.124, 0.254), Vector2(-0.110, 0.254), Vector2(-0.098, 0.246),
]


static func paint_material(paint: Color, style: int = 0) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = paint
	match style:
		1:  # chrome
			mat.metallic = 1.0
			mat.roughness = 0.08
			mat.clearcoat_enabled = false
			mat.rim_enabled = true
			mat.rim = 0.3
			mat.rim_tint = 0.4
			return mat
		2:  # matte stealth
			mat.metallic = 0.15
			mat.roughness = 0.92
			mat.clearcoat_enabled = false
			mat.rim_enabled = true
			mat.rim = 0.15
			mat.rim_tint = 0.2
			return mat
		3:  # pearl
			mat.metallic = 0.75
			mat.roughness = 0.18
			mat.clearcoat_enabled = true
			mat.clearcoat = 1.0
			mat.clearcoat_roughness = 0.05
			mat.emission_enabled = true
			mat.emission = paint
			mat.emission_energy_multiplier = 0.10
			mat.rim_enabled = true
			mat.rim = 0.7
			mat.rim_tint = 0.6
			return mat
	mat.metallic = 0.55
	mat.roughness = 0.26
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.08
	# Fresnel rim: the paint catches a little light on curved edges, so the
	# body reads as shaped metal at every angle (cheap, no extra pass).
	mat.rim_enabled = true
	mat.rim = 0.5
	mat.rim_tint = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func glass_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.05, 0.07, 0.09)
	mat.metallic = 0.4
	mat.roughness = 0.05
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func trim_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.055, 0.055, 0.06)
	mat.metallic = 0.2
	mat.roughness = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func headlight_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.9, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.93, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func taillight_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.5, 0.03, 0.03)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.06, 0.04)
	mat.emission_energy_multiplier = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func lamp_material(albedo: Color, emission: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.emission_enabled = true
	mat.emission = emission
	mat.emission_energy_multiplier = 0.0
	mat.roughness = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func plate_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.86, 0.87, 0.88)
	mat.roughness = 0.5
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func chrome_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.72, 0.74, 0.78)
	mat.metallic = 0.95
	mat.roughness = 0.18
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func rubber_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.035, 0.035, 0.04)
	mat.roughness = 0.92
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func alloy_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.66, 0.68, 0.72)
	mat.metallic = 0.9
	mat.roughness = 0.22
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func barrel_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.09, 0.09, 0.10)
	mat.metallic = 0.7
	mat.roughness = 0.45
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func disc_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.34, 0.34, 0.36)
	mat.metallic = 0.85
	mat.roughness = 0.38
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func caliper_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.75, 0.10, 0.06)
	mat.metallic = 0.3
	mat.roughness = 0.35
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


const SOFT_MASK_SIZE: int = 64
static var _soft_puff: ImageTexture = null
static var _blob_shadow: ImageTexture = null
static var _glow_tex: ImageTexture = null
static var _beam_tex: ImageTexture = null


## Round white puff with alpha falling smoothly to zero at the edge. Used on
## camera-facing smoke quads instead of smoke spheres: two triangles, soft edge.
static func soft_puff_texture() -> ImageTexture:
	if _soft_puff == null:
		_soft_puff = _radial_mask(SOFT_MASK_SIZE, Color(1.0, 1.0, 1.0), 1.0)
	return _soft_puff


## Soft white radial falloff for additive lamp glows (head/tail lights).
static func glow_texture() -> ImageTexture:
	if _glow_tex == null:
		_glow_tex = _radial_mask(SOFT_MASK_SIZE, Color(1.0, 1.0, 1.0), 1.0)
	return _glow_tex


## Headlight beam pool for the road ahead: brightest at the bottom of the
## texture (v=1, nearest the car) fading forward, soft side falloff.
static func beam_texture() -> ImageTexture:
	if _beam_tex != null:
		return _beam_tex
	var size: int = SOFT_MASK_SIZE
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size * size * 4)
	for y in range(size):
		var v: float = float(y) / float(size - 1)
		var along: float = pow(v, 1.7)
		for x in range(size):
			var u: float = float(x) / float(size - 1)
			var side: float = pow(sin(u * PI), 0.8)
			var a: float = clampf(along * side, 0.0, 1.0)
			var idx: int = (y * size + x) * 4
			bytes[idx] = 255
			bytes[idx + 1] = 255
			bytes[idx + 2] = 255
			bytes[idx + 3] = int(round(a * 255.0))
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	_beam_tex = ImageTexture.create_from_image(image)
	return _beam_tex


## Dark oval contact shadow for under the car: near-black with a soft alpha
## falloff toward the edge.
static func blob_shadow_texture() -> ImageTexture:
	if _blob_shadow == null:
		_blob_shadow = _radial_mask(SOFT_MASK_SIZE, Color(5.0 / 255.0, 6.0 / 255.0, 8.0 / 255.0), 0.85)
	return _blob_shadow


static func _radial_mask(size: int, color: Color, gain: float) -> ImageTexture:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(size * size * 4)
	var cr: int = clampi(int(round(color.r * 255.0)), 0, 255)
	var cg: int = clampi(int(round(color.g * 255.0)), 0, 255)
	var cb: int = clampi(int(round(color.b * 255.0)), 0, 255)
	for y in range(size):
		for x in range(size):
			var dx: float = (float(x) + 0.5) / float(size) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(size) * 2.0 - 1.0
			var d: float = clampf(1.0 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var soft: float = d * d * (3.0 - 2.0 * d) * gain
			var idx: int = (y * size + x) * 4
			bytes[idx] = cr
			bytes[idx + 1] = cg
			bytes[idx + 2] = cb
			bytes[idx + 3] = clampi(int(round(clampf(soft, 0.0, 1.0) * 255.0)), 0, 255)
	var image: Image = Image.create_from_data(size, size, false, Image.FORMAT_RGBA8, bytes)
	return ImageTexture.create_from_image(image)


static func build_body(paint: Color, damage: float = 0.0, style: int = 0) -> ArrayMesh:
	var paint_st: SurfaceTool = SurfaceTool.new()
	var glass_st: SurfaceTool = SurfaceTool.new()
	var trim_st: SurfaceTool = SurfaceTool.new()
	var chrome_st: SurfaceTool = SurfaceTool.new()
	var head_st: SurfaceTool = SurfaceTool.new()
	var tail_st: SurfaceTool = SurfaceTool.new()
	var plate_st: SurfaceTool = SurfaceTool.new()
	for st: SurfaceTool in [paint_st, glass_st, trim_st, chrome_st, head_st, tail_st, plate_st]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_loft(paint_st, STATIONS, 3.4, 2.2)
	_loft(glass_st, CABIN_STATIONS, 2.8, 2.4)
	_loft(paint_st, ROOF_STATIONS, 2.6, 2.2)

	# A and C pillars
	for side: float in [-1.0, 1.0]:
		_beam(paint_st, Vector3(0.72 * side, 0.92, -0.93), Vector3(0.60 * side, 1.275, -0.47), Vector2(0.055, 0.07), paint)
		_beam(paint_st, Vector3(0.60 * side, 1.275, 0.60), Vector3(0.70 * side, 0.90, 1.02), Vector2(0.065, 0.085), paint)

	# wheel arches and dark wheel wells
	for wheel_z: float in WHEEL_ARCH_Z:
		for side: float in [-1.0, 1.0]:
			_wheel_arch(paint_st, side, wheel_z)
			_disc_x(trim_st, side * 0.905, 0.35, wheel_z, 0.398, side, Color(0.04, 0.04, 0.045))

	# front splitter, rear diffuser, side skirts
	_box(trim_st, Vector3(0.0, 0.155, -2.19), Vector3(1.66, 0.07, 0.30), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(0.0, 0.22, 2.12), Vector3(1.40, 0.12, 0.24), Color(0.06, 0.06, 0.07))
	for fin: float in [-0.42, -0.14, 0.14, 0.42]:
		_box(trim_st, Vector3(fin, 0.19, 2.21), Vector3(0.035, 0.14, 0.16), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(0.94, 0.14, 0.01), Vector3(0.09, 0.08, 1.78), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(-0.94, 0.14, 0.01), Vector3(0.09, 0.08, 1.78), Color(0.06, 0.06, 0.07))

	# grille, intakes, mirrors, wing
	_box(trim_st, Vector3(0.0, 0.40, -2.165), Vector3(0.64, 0.15, 0.05), Color(0.06, 0.06, 0.07))
	for side: float in [-1.0, 1.0]:
		_box(trim_st, Vector3(0.43 * side, 0.34, -2.155), Vector3(0.24, 0.11, 0.05), Color(0.06, 0.06, 0.07))
		_box(trim_st, Vector3(0.93 * side, 0.93, -0.62), Vector3(0.12, 0.04, 0.06), Color(0.06, 0.06, 0.07))
		_box(paint_st, Vector3(0.99 * side, 0.96, -0.62), Vector3(0.20, 0.09, 0.12), paint)
	_box(trim_st, Vector3(0.0, 1.03, 1.93), Vector3(1.56, 0.05, 0.28), Color(0.07, 0.07, 0.08))
	_box(trim_st, Vector3(0.60, 0.92, 1.93), Vector3(0.06, 0.22, 0.10), Color(0.07, 0.07, 0.08))
	_box(trim_st, Vector3(-0.60, 0.92, 1.93), Vector3(0.06, 0.22, 0.10), Color(0.07, 0.07, 0.08))
	# hood vents
	_box(trim_st, Vector3(0.34, 0.845, -1.32), Vector3(0.20, 0.02, 0.34), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(-0.34, 0.845, -1.32), Vector3(0.20, 0.02, 0.34), Color(0.06, 0.06, 0.07))

	# cabin interior silhouettes: dash, front seats, rear bench
	_box(trim_st, Vector3(0.0, 0.84, -0.58), Vector3(1.34, 0.20, 0.34), Color(0.10, 0.10, 0.12))
	for side: float in [-1.0, 1.0]:
		_box(trim_st, Vector3(0.34 * side, 0.66, 0.02), Vector3(0.52, 0.16, 0.46), Color(0.16, 0.14, 0.18))
		_box(trim_st, Vector3(0.34 * side, 0.92, 0.22), Vector3(0.52, 0.52, 0.14), Color(0.16, 0.14, 0.18))
	_box(trim_st, Vector3(0.0, 0.68, 0.78), Vector3(1.30, 0.18, 0.42), Color(0.15, 0.13, 0.17))
	_box(trim_st, Vector3(0.0, 0.94, 0.95), Vector3(1.30, 0.50, 0.14), Color(0.15, 0.13, 0.17))
	# door handles and the fuel flap
	for side: float in [-1.0, 1.0]:
		_box(trim_st, Vector3(0.935 * side, 0.80, -0.08), Vector3(0.03, 0.045, 0.22), Color(0.55, 0.56, 0.58))
		_box(trim_st, Vector3(0.935 * side, 0.80, 0.78), Vector3(0.03, 0.045, 0.22), Color(0.55, 0.56, 0.58))
	_box(trim_st, Vector3(0.935, 0.72, 1.55), Vector3(0.03, 0.16, 0.16), Color(0.45, 0.46, 0.48))
	# shark-fin aerial
	_box(trim_st, Vector3(0.0, 1.40, 0.62), Vector3(0.05, 0.16, 0.30), Color(0.08, 0.08, 0.09))

	# headlights (front faces -Z)
	_box(head_st, Vector3(0.47, 0.565, -2.17), Vector3(0.36, 0.10, 0.05), Color.WHITE)
	_box(head_st, Vector3(-0.47, 0.565, -2.17), Vector3(0.36, 0.10, 0.05), Color.WHITE)
	# running tail lamps
	_box(tail_st, Vector3(0.48, 0.665, 2.145), Vector3(0.46, 0.095, 0.02), Color(0.8, 0.05, 0.05))
	_box(tail_st, Vector3(-0.48, 0.665, 2.145), Vector3(0.46, 0.095, 0.02), Color(0.8, 0.05, 0.05))
	_box(tail_st, Vector3(0.0, 0.665, 2.145), Vector3(0.50, 0.028, 0.02), Color(0.8, 0.05, 0.05))

	# exhaust tips
	_box(chrome_st, Vector3(0.44, 0.265, 2.17), Vector3(0.12, 0.10, 0.14), Color(0.7, 0.7, 0.72))
	_box(chrome_st, Vector3(-0.44, 0.265, 2.17), Vector3(0.12, 0.10, 0.14), Color(0.7, 0.7, 0.72))

	# number plates
	_box(plate_st, Vector3(0.0, 0.44, 2.155), Vector3(0.44, 0.10, 0.02), Color(0.86, 0.87, 0.88))
	_box(plate_st, Vector3(0.0, 0.31, -2.17), Vector3(0.42, 0.09, 0.02), Color(0.86, 0.87, 0.88))

	var mesh: ArrayMesh = ArrayMesh.new()
	var dmg: float = clampf(damage, 0.0, 100.0) / 100.0
	var layers: Array = [
		[paint_st, paint_material(paint, style)],
		[glass_st, glass_material()],
		[trim_st, trim_material()],
		[chrome_st, chrome_material()],
		[head_st, headlight_material()],
		[tail_st, taillight_material()],
		[plate_st, plate_material()],
	]
	for layer: Variant in layers:
		var st: SurfaceTool = layer[0] as SurfaceTool
		var mat: Material = layer[1] as Material
		var tmp: ArrayMesh = ArrayMesh.new()
		st.commit(tmp)
		var arrays: Array = tmp.surface_get_arrays(0) as Array
		if dmg > 0.001:
			_apply_crumple(arrays, dmg)
		_apply_ao(arrays)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_material(mesh.get_surface_count() - 1, mat)
	return mesh


## Bend the body vertices in place: the nose and tail fold inward, the sides
## pinch in and the corners dent. Every layer uses the same deformation so
## glass, trim and lamps stay aligned with the paint.
static func _apply_crumple(arrays: Array, dmg: float) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	for i in range(verts.size()):
		verts[i] = _crumple_point(verts[i], dmg)
	arrays[Mesh.ARRAY_VERTEX] = verts


## Baked ambient occlusion as vertex colours: darker low on the body,
## under the arches and near the ground, so panels ground into the car
## with no extra draw calls or texture memory. The body materials use
## vertex colour as albedo multiply, so the paint still tints through.
static func _apply_ao(arrays: Array) -> void:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var colors: PackedColorArray = PackedColorArray()
	colors.resize(verts.size())
	for i in range(verts.size()):
		var a: float = _ao_for_point(verts[i])
		colors[i] = Color(a, a, a)
	arrays[Mesh.ARRAY_COLOR] = colors


static func _ao_for_point(v: Vector3) -> float:
	var ao: float = lerpf(0.72, 1.0, smoothstep(0.05, 0.85, v.y))
	if v.y < 0.22:
		ao *= 0.86
	for wz: float in WHEEL_ARCH_Z:
		var dz: float = absf(v.z - wz)
		if dz < 0.62 and absf(v.x) > 0.45:
			ao *= lerpf(0.80, 1.0, dz / 0.62)
	var under_cabin: float = clampf(1.0 - absf(v.z - 0.1) / 1.5, 0.0, 1.0)
	if v.y > 0.80 and v.y < 1.0:
		ao *= 1.0 - 0.08 * under_cabin
	return clampf(ao, 0.60, 1.0)


static func _crumple_point(v: Vector3, dmg: float) -> Vector3:
	var d: float = clampf(dmg, 0.0, 1.0)
	var front: float = clampf((-v.z - 1.30) / 0.90, 0.0, 1.0)
	var rear: float = clampf((v.z - 1.35) / 0.85, 0.0, 1.0)
	var f: float = front * front * (3.0 - 2.0 * front)
	var r: float = rear * rear * (3.0 - 2.0 * rear)
	var wob: float = sin(v.x * 11.7 + v.y * 7.3 + v.z * 5.1) * 0.55 \
		+ sin(v.x * 4.3 - v.y * 13.1 + v.z * 9.7) * 0.45
	# Nose folds back toward the cabin; tail folds forward a little less.
	v.z += f * 0.34 * d * (0.78 + 0.22 * wob)
	v.z -= r * 0.22 * d * (0.78 + 0.22 * wob)
	v.y += (f * 0.06 - r * 0.02) * d * (0.70 + 0.30 * wob)
	v.x *= 1.0 - (f * 0.06 + r * 0.02) * d
	# Side impacts pull the flanks and corners inward.
	var side: float = clampf((absf(v.x) - 0.50) / 0.47, 0.0, 1.0)
	var s: float = side * side * (3.0 - 2.0 * side)
	v.x -= signf(v.x) * s * 0.06 * d * (0.65 + 0.35 * wob)
	var corner: float = f * clampf(absf(v.x) / 0.95, 0.0, 1.0)
	v.y -= corner * 0.04 * d * (0.5 + 0.5 * sin(v.x * 8.0 + 1.3))
	return v


## Brake lamps (true) or reverse lamps (false) as a separate mesh so their
## emissive material can be switched at runtime.
static func build_lamp_mesh(brake: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if brake:
		_box(st, Vector3(0.48, 0.665, 2.16), Vector3(0.44, 0.085, 0.03), Color.WHITE)
		_box(st, Vector3(-0.48, 0.665, 2.16), Vector3(0.44, 0.085, 0.03), Color.WHITE)
		_box(st, Vector3(0.0, 1.16, 0.98), Vector3(0.46, 0.035, 0.03), Color.WHITE)
	else:
		_box(st, Vector3(0.17, 0.595, 2.16), Vector3(0.16, 0.075, 0.03), Color.WHITE)
		_box(st, Vector3(-0.17, 0.595, 2.16), Vector3(0.16, 0.075, 0.03), Color.WHITE)
	var mesh: ArrayMesh = ArrayMesh.new()
	st.commit(mesh)
	return mesh


static func create_wheel(parent: Node3D, radius: float, width: float) -> Node3D:
	var radius_scale: float = radius / 0.35
	var width_scale: float = width / 0.26

	var pivot: Node3D = Node3D.new()
	pivot.name = "WheelPivot"
	var spin: Node3D = Node3D.new()
	spin.name = "Spin"
	pivot.add_child(spin)

	var tyre: MeshInstance3D = MeshInstance3D.new()
	tyre.mesh = _revolve_mesh(TYRE_PROFILE, 28, radius_scale, width_scale)
	tyre.material_override = rubber_material()
	spin.add_child(tyre)

	var barrel: MeshInstance3D = MeshInstance3D.new()
	barrel.mesh = _revolve_mesh(BARREL_PROFILE, 24, radius_scale, width_scale)
	barrel.material_override = barrel_material()
	spin.add_child(barrel)

	var back: MeshInstance3D = MeshInstance3D.new()
	back.mesh = _revolve_mesh(BARREL_BACK_PROFILE, 24, radius_scale, width_scale)
	back.material_override = barrel_material()
	spin.add_child(back)

	var brake_disc: MeshInstance3D = MeshInstance3D.new()
	brake_disc.mesh = _revolve_mesh(DISC_PROFILE, 24, radius_scale, width_scale)
	brake_disc.material_override = disc_material()
	spin.add_child(brake_disc)

	var hub: MeshInstance3D = MeshInstance3D.new()
	hub.mesh = _revolve_mesh(HUB_PROFILE, 20, radius_scale, width_scale)
	hub.material_override = alloy_material()
	spin.add_child(hub)

	var lip_out: MeshInstance3D = MeshInstance3D.new()
	lip_out.mesh = _revolve_mesh(LIP_OUT_PROFILE, 28, radius_scale, width_scale)
	lip_out.material_override = alloy_material()
	spin.add_child(lip_out)

	var lip_in: MeshInstance3D = MeshInstance3D.new()
	lip_in.mesh = _revolve_mesh(LIP_IN_PROFILE, 28, radius_scale, width_scale)
	lip_in.material_override = alloy_material()
	spin.add_child(lip_in)

	var spokes: MeshInstance3D = MeshInstance3D.new()
	spokes.mesh = _spokes_mesh(radius_scale, width_scale)
	spokes.material_override = alloy_material()
	spin.add_child(spokes)

	var caliper: MeshInstance3D = MeshInstance3D.new()
	caliper.mesh = _caliper_mesh(radius_scale, width_scale)
	caliper.material_override = caliper_material()
	pivot.add_child(caliper)

	parent.add_child(pivot)
	return pivot


static func _scaled(profile: Array[Vector2], radius_scale: float, width_scale: float) -> Array[Vector2]:
	var out: Array[Vector2] = []
	for p: Vector2 in profile:
		out.append(Vector2(p.x * width_scale, p.y * radius_scale))
	return out


static func _revolve_mesh(profile: Array[Vector2], segments: int, radius_scale: float, width_scale: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_revolve(st, _scaled(profile, radius_scale, width_scale), segments)
	var mesh: ArrayMesh = ArrayMesh.new()
	st.commit(mesh)
	return mesh


## Revolve a profile of (x along the axle, radius) around the X axis. Profile
## normals are (-dr, dx) so the outside of the tyre faces outward.
static func _revolve(st: SurfaceTool, profile: Array[Vector2], segments: int) -> void:
	var n: int = profile.size()
	if n < 2:
		return
	var normals: Array[Vector2] = []
	for j in range(n):
		var a: Vector2 = profile[maxi(j - 1, 0)]
		var b: Vector2 = profile[mini(j + 1, n - 1)]
		var tangent: Vector2 = b - a
		if tangent.length_squared() < 0.0000001:
			tangent = Vector2(0.0, 1.0)
		normals.append(Vector2(-tangent.y, tangent.x).normalized())
	for j in range(n - 1):
		var p0: Vector2 = profile[j]
		var p1: Vector2 = profile[j + 1]
		var n0: Vector2 = normals[j]
		var n1: Vector2 = normals[j + 1]
		for k in range(segments):
			var a0: float = TAU * float(k) / float(segments)
			var a1: float = TAU * float(k + 1) / float(segments)
			var c0: float = cos(a0)
			var s0: float = sin(a0)
			var c1: float = cos(a1)
			var s1: float = sin(a1)
			var v00: Vector3 = Vector3(p0.x, p0.y * c0, p0.y * s0)
			var v01: Vector3 = Vector3(p0.x, p0.y * c1, p0.y * s1)
			var v10: Vector3 = Vector3(p1.x, p1.y * c0, p1.y * s0)
			var v11: Vector3 = Vector3(p1.x, p1.y * c1, p1.y * s1)
			var n00: Vector3 = Vector3(n0.x, n0.y * c0, n0.y * s0).normalized()
			var n01: Vector3 = Vector3(n0.x, n0.y * c1, n0.y * s1).normalized()
			var n10: Vector3 = Vector3(n1.x, n1.y * c0, n1.y * s0).normalized()
			var n11: Vector3 = Vector3(n1.x, n1.y * c1, n1.y * s1).normalized()
			_tri_n(st, v00, v10, v11, n00, n10, n11)
			_tri_n(st, v00, v11, v01, n00, n11, n01)


static func _spokes_mesh(radius_scale: float, width_scale: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var spoke_count: int = 10
	for side_x: float in [-0.092, 0.092]:
		for k in range(spoke_count):
			var angle: float = TAU * float(k) / float(spoke_count) + 0.15
			var radial: Vector3 = Vector3(0.0, cos(angle), sin(angle))
			var tangent: Vector3 = Vector3(0.0, -sin(angle), cos(angle))
			var basis: Basis = Basis(Vector3(1.0, 0.0, 0.0), radial, tangent)
			var centre: Vector3 = Vector3(side_x * width_scale, 0.0, 0.0) + radial * 0.148 * radius_scale
			var size: Vector3 = Vector3(0.036 * width_scale, 0.178 * radius_scale, 0.030)
			_box_xform(st, Transform3D(basis, centre), size, Color(0.7, 0.72, 0.76))
	var mesh: ArrayMesh = ArrayMesh.new()
	st.commit(mesh)
	return mesh


static func _caliper_mesh(radius_scale: float, width_scale: float) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var angle: float = 2.15
	var radial: Vector3 = Vector3(0.0, cos(angle), sin(angle))
	var tangent: Vector3 = Vector3(0.0, -sin(angle), cos(angle))
	var basis: Basis = Basis(Vector3(1.0, 0.0, 0.0), radial, tangent)
	var centre: Vector3 = Vector3(0.040 * width_scale, 0.0, 0.0) + radial * 0.150 * radius_scale
	_box_xform(st, Transform3D(basis, centre), Vector3(0.070 * width_scale, 0.072 * radius_scale, 0.125), Color(0.75, 0.1, 0.06))
	var mesh: ArrayMesh = ArrayMesh.new()
	st.commit(mesh)
	return mesh


static func _ring(station: Dictionary, bottom_exp: float, top_exp: float, count: int) -> PackedVector3Array:
	var out: PackedVector3Array = PackedVector3Array()
	var half_w: float = float(station["w"])
	var y0: float = float(station["y0"])
	var y1: float = float(station["y1"])
	var center_y: float = (y0 + y1) * 0.5
	var half_h: float = maxf((y1 - y0) * 0.5, 0.015)
	var z: float = float(station["z"])
	for i in range(count):
		var a: float = TAU * float(i) / float(count)
		var c: float = cos(a)
		var s: float = sin(a)
		var exp: float = bottom_exp if s < 0.0 else top_exp
		var px: float = signf(c) * pow(absf(c), 2.0 / exp) * half_w
		var py: float = signf(s) * pow(absf(s), 2.0 / exp) * half_h
		out.append(Vector3(px, center_y + py, z))
	return out


static func _loft(st: SurfaceTool, stations: Array, bottom_exp: float, top_exp: float) -> void:
	var rings: Array[PackedVector3Array] = []
	for station: Dictionary in stations:
		rings.append(_ring(station, bottom_exp, top_exp, RING_COUNT))
	if rings.size() < 2:
		return
	var normals: Array[PackedVector3Array] = []
	for i in range(rings.size()):
		var arr: PackedVector3Array = PackedVector3Array()
		arr.resize(RING_COUNT)
		normals.append(arr)

	for i in range(rings.size() - 1):
		var a_ring: PackedVector3Array = rings[i]
		var b_ring: PackedVector3Array = rings[i + 1]
		var axis_a: Vector3 = _ring_center(a_ring)
		var axis_b: Vector3 = _ring_center(b_ring)
		for k in range(RING_COUNT):
			var k2: int = (k + 1) % RING_COUNT
			var p0: Vector3 = a_ring[k]
			var p1: Vector3 = a_ring[k2]
			var p2: Vector3 = b_ring[k2]
			var p3: Vector3 = b_ring[k]
			var n: Vector3 = (p1 - p0).cross(p3 - p0).normalized()
			var mid: Vector3 = (p0 + p1 + p2 + p3) * 0.25
			var outward: Vector3 = (mid - (axis_a + axis_b) * 0.5)
			outward.y *= 0.9
			if n.dot(outward) < 0.0:
				n = -n
			normals[i][k] = normals[i][k] + n
			normals[i][k2] = normals[i][k2] + n
			normals[i + 1][k2] = normals[i + 1][k2] + n
			normals[i + 1][k] = normals[i + 1][k] + n

	for i in range(rings.size() - 1):
		var a_ring: PackedVector3Array = rings[i]
		var b_ring: PackedVector3Array = rings[i + 1]
		for k in range(RING_COUNT):
			var k2: int = (k + 1) % RING_COUNT
			var n0: Vector3 = _safe_normal(normals[i][k])
			var n1: Vector3 = _safe_normal(normals[i][k2])
			var n2: Vector3 = _safe_normal(normals[i + 1][k2])
			var n3: Vector3 = _safe_normal(normals[i + 1][k])
			_tri_n(st, a_ring[k], a_ring[k2], b_ring[k2], n0, n1, n2)
			_tri_n(st, a_ring[k], b_ring[k2], b_ring[k], n0, n2, n3)

	# caps
	var front: PackedVector3Array = rings[0]
	var rear: PackedVector3Array = rings[rings.size() - 1]
	var front_center: Vector3 = _ring_center(front)
	var rear_center: Vector3 = _ring_center(rear)
	var front_z: float = float((stations[0] as Dictionary)["z"])
	var rear_z: float = float((stations[stations.size() - 1] as Dictionary)["z"])
	var front_n: Vector3 = Vector3(0.0, 0.0, -1.0 if front_z < rear_z else 1.0)
	var rear_n: Vector3 = -front_n
	for k in range(RING_COUNT):
		var k2: int = (k + 1) % RING_COUNT
		_tri_n(st, front_center, front[k2], front[k], front_n, front_n, front_n)
		_tri_n(st, rear_center, rear[k], rear[k2], rear_n, rear_n, rear_n)


static func _ring_center(ring: PackedVector3Array) -> Vector3:
	var total: Vector3 = Vector3.ZERO
	for p: Vector3 in ring:
		total += p
	return total / float(ring.size())


static func _safe_normal(v: Vector3) -> Vector3:
	if v.length_squared() < 0.000001:
		return Vector3.UP
	return v.normalized()


static func _tri_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	st.set_normal(na)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(a)
	st.set_normal(nb)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(b)
	st.set_normal(nc)
	st.set_uv(Vector2.ZERO)
	st.add_vertex(c)


static func _wheel_arch(st: SurfaceTool, side: float, wheel_z: float) -> void:
	# (outboard distance, radius) rings of the flare, from the body side outward
	var rings: Array[Vector2] = [
		Vector2(0.80, 0.372),
		Vector2(0.94, 0.425),
		Vector2(1.002, 0.428),
		Vector2(1.002, 0.392),
	]
	var a0: float = -0.22
	var a1: float = PI + 0.22
	for s in range(WHEEL_ARCH_COUNT):
		var t0: float = lerpf(a0, a1, float(s) / float(WHEEL_ARCH_COUNT))
		var t1: float = lerpf(a0, a1, float(s + 1) / float(WHEEL_ARCH_COUNT))
		for r in range(rings.size() - 1):
			var p00: Vector3 = _arch_point(side, wheel_z, t0, rings[r])
			var p10: Vector3 = _arch_point(side, wheel_z, t1, rings[r])
			var p01: Vector3 = _arch_point(side, wheel_z, t0, rings[r + 1])
			var p11: Vector3 = _arch_point(side, wheel_z, t1, rings[r + 1])
			var n: Vector3 = (p10 - p00).cross(p01 - p00)
			var centre: Vector3 = Vector3(side * 0.95, 0.35, wheel_z)
			var mid: Vector3 = (p00 + p10 + p01 + p11) * 0.25
			if n.dot(mid - centre) < 0.0:
				n = -n
			n = _safe_normal(n)
			_colored_tri(st, p00, p10, p11, n, Color.WHITE)
			_colored_tri(st, p00, p11, p01, n, Color.WHITE)


static func _arch_point(side: float, wheel_z: float, angle: float, ring: Vector2) -> Vector3:
	return Vector3(
		side * ring.x,
		0.35 + sin(angle) * ring.y,
		wheel_z - cos(angle) * ring.y
	)


static func _disc_x(st: SurfaceTool, x: float, cy: float, cz: float, radius: float, facing: float, color: Color) -> void:
	var segments: int = 20
	var normal: Vector3 = Vector3(facing, 0.0, 0.0)
	var centre: Vector3 = Vector3(x, cy, cz)
	for k in range(segments):
		var a0: float = TAU * float(k) / float(segments)
		var a1: float = TAU * float(k + 1) / float(segments)
		var p0: Vector3 = centre + Vector3(0.0, cos(a0) * radius, sin(a0) * radius)
		var p1: Vector3 = centre + Vector3(0.0, cos(a1) * radius, sin(a1) * radius)
		_colored_tri(st, centre, p0, p1, normal, color)


static func _beam(st: SurfaceTool, a: Vector3, b: Vector3, thickness: Vector2, color: Color) -> void:
	var dir: Vector3 = b - a
	var length: float = dir.length()
	if length < 0.001:
		return
	var y_axis: Vector3 = dir / length
	var ref: Vector3 = Vector3.FORWARD if absf(y_axis.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x_axis: Vector3 = y_axis.cross(ref).normalized()
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	var basis: Basis = Basis(x_axis, y_axis, z_axis)
	_box_xform(st, Transform3D(basis, (a + b) * 0.5), Vector3(thickness.x, length, thickness.y), color)


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	_box_xform(st, Transform3D(Basis.IDENTITY, center), size, color)


static func _box_xform(st: SurfaceTool, xform: Transform3D, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = [
		xform * Vector3(-h.x, -h.y, -h.z),
		xform * Vector3(h.x, -h.y, -h.z),
		xform * Vector3(h.x, h.y, -h.z),
		xform * Vector3(-h.x, h.y, -h.z),
		xform * Vector3(-h.x, -h.y, h.z),
		xform * Vector3(h.x, -h.y, h.z),
		xform * Vector3(h.x, h.y, h.z),
		xform * Vector3(-h.x, h.y, h.z),
	]
	var faces: Array = [
		[0, 1, 2, 3, Vector3(0, 0, -1)],
		[5, 4, 7, 6, Vector3(0, 0, 1)],
		[4, 0, 3, 7, Vector3(-1, 0, 0)],
		[1, 5, 6, 2, Vector3(1, 0, 0)],
		[4, 5, 1, 0, Vector3(0, -1, 0)],
		[3, 2, 6, 7, Vector3(0, 1, 0)],
	]
	for face: Variant in faces:
		var f: Array = face as Array
		var n: Vector3 = (xform.basis * (f[4] as Vector3)).normalized()
		_colored_tri(st, corners[int(f[0])], corners[int(f[1])], corners[int(f[2])], n, color)
		_colored_tri(st, corners[int(f[0])], corners[int(f[2])], corners[int(f[3])], n, color)


static func _colored_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, _color: Color) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.add_vertex(p)
