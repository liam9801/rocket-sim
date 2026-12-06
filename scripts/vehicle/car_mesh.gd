class_name CarMesh
extends RefCounted
## Procedurally built hero car: a lofted coupe body, glazed greenhouse, trim,
## lights and four detailed wheels. No external assets.

const RING_COUNT: int = 20

## Longitudinal stations, front (-Z) to rear (+Z).
const STATIONS: Array = [
	{"z": -2.14, "w": 0.60, "y0": 0.26, "y1": 0.62},
	{"z": -1.92, "w": 0.80, "y0": 0.20, "y1": 0.78},
	{"z": -1.45, "w": 0.92, "y0": 0.17, "y1": 0.90},
	{"z": -0.85, "w": 0.96, "y0": 0.15, "y1": 0.96},
	{"z": -0.15, "w": 0.97, "y0": 0.15, "y1": 0.98},
	{"z": 0.55, "w": 0.96, "y0": 0.16, "y1": 0.97},
	{"z": 1.20, "w": 0.93, "y0": 0.18, "y1": 0.92},
	{"z": 1.75, "w": 0.87, "y0": 0.21, "y1": 0.84},
	{"z": 2.08, "w": 0.72, "y0": 0.26, "y1": 0.70},
]

const CABIN_STATIONS: Array = [
	{"z": -0.95, "w": 0.72, "y0": 0.86, "y1": 1.06},
	{"z": -0.45, "w": 0.80, "y0": 0.88, "y1": 1.28},
	{"z": 0.10, "w": 0.81, "y0": 0.90, "y1": 1.34},
	{"z": 0.62, "w": 0.78, "y0": 0.90, "y1": 1.30},
	{"z": 1.05, "w": 0.68, "y0": 0.88, "y1": 1.06},
]


static func paint_material(paint: Color) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = paint
	mat.metallic = 0.55
	mat.roughness = 0.26
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.clearcoat_roughness = 0.08
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func glass_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.05, 0.07, 0.09)
	mat.metallic = 0.4
	mat.roughness = 0.05
	mat.clearcoat_enabled = true
	mat.clearcoat = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func trim_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.055, 0.055, 0.06)
	mat.metallic = 0.2
	mat.roughness = 0.55
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func headlight_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.95, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.85, 0.93, 1.0)
	mat.emission_energy_multiplier = 2.4
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func taillight_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.5, 0.03, 0.03)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.06, 0.04)
	mat.emission_energy_multiplier = 1.6
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


static func chrome_material() -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.72, 0.74, 0.78)
	mat.metallic = 0.95
	mat.roughness = 0.18
	return mat


static func build_body(paint: Color) -> ArrayMesh:
	var paint_st: SurfaceTool = SurfaceTool.new()
	var glass_st: SurfaceTool = SurfaceTool.new()
	var trim_st: SurfaceTool = SurfaceTool.new()
	var head_st: SurfaceTool = SurfaceTool.new()
	var tail_st: SurfaceTool = SurfaceTool.new()
	for st: SurfaceTool in [paint_st, glass_st, trim_st, head_st, tail_st]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	_loft(paint_st, STATIONS, 3.4, 2.2)
	_loft(glass_st, CABIN_STATIONS, 2.8, 2.4)

	# front splitter and rear diffuser
	_box(trim_st, Vector3(0.0, 0.16, -2.16), Vector3(1.62, 0.09, 0.30), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(0.0, 0.20, 2.12), Vector3(1.46, 0.14, 0.28), Color(0.06, 0.06, 0.07))
	# side skirts
	_box(trim_st, Vector3(0.92, 0.18, 0.0), Vector3(0.10, 0.10, 2.35), Color(0.06, 0.06, 0.07))
	_box(trim_st, Vector3(-0.92, 0.18, 0.0), Vector3(0.10, 0.10, 2.35), Color(0.06, 0.06, 0.07))
	# mirrors
	_box(trim_st, Vector3(0.98, 0.98, -0.62), Vector3(0.20, 0.09, 0.12), Color(0.08, 0.08, 0.09))
	_box(trim_st, Vector3(-0.98, 0.98, -0.62), Vector3(0.20, 0.09, 0.12), Color(0.08, 0.08, 0.09))
	# rear wing
	_box(trim_st, Vector3(0.0, 1.06, 1.92), Vector3(1.56, 0.05, 0.28), Color(0.07, 0.07, 0.08))
	_box(trim_st, Vector3(0.62, 0.95, 1.94), Vector3(0.07, 0.22, 0.10), Color(0.07, 0.07, 0.08))
	_box(trim_st, Vector3(-0.62, 0.95, 1.94), Vector3(0.07, 0.22, 0.10), Color(0.07, 0.07, 0.08))
	# exhaust tips
	_box(trim_st, Vector3(0.36, 0.28, 2.16), Vector3(0.11, 0.11, 0.14), Color(0.55, 0.56, 0.58))
	_box(trim_st, Vector3(-0.36, 0.28, 2.16), Vector3(0.11, 0.11, 0.14), Color(0.55, 0.56, 0.58))

	# headlights (front faces -Z)
	_box(head_st, Vector3(0.56, 0.63, -2.13), Vector3(0.36, 0.10, 0.06), Color.WHITE)
	_box(head_st, Vector3(-0.56, 0.63, -2.13), Vector3(0.36, 0.10, 0.06), Color.WHITE)
	# tail light bar
	_box(tail_st, Vector3(0.0, 0.72, 2.09), Vector3(1.30, 0.08, 0.05), Color(0.8, 0.05, 0.05))

	var mesh: ArrayMesh = ArrayMesh.new()
	var layers: Array = [
		[paint_st, paint_material(paint)],
		[glass_st, glass_material()],
		[trim_st, trim_material()],
		[head_st, headlight_material()],
		[tail_st, taillight_material()],
	]
	for layer: Variant in layers:
		var st: SurfaceTool = layer[0] as SurfaceTool
		st.set_material(layer[1] as Material)
		st.commit(mesh)
	return mesh


static func create_wheel(parent: Node3D, radius: float, width: float) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = "WheelPivot"
	var spin: Node3D = Node3D.new()
	spin.name = "Spin"
	pivot.add_child(spin)

	var tyre: MeshInstance3D = MeshInstance3D.new()
	var tyre_mesh: CylinderMesh = CylinderMesh.new()
	tyre_mesh.top_radius = radius
	tyre_mesh.bottom_radius = radius
	tyre_mesh.height = width
	tyre_mesh.radial_segments = 20
	tyre_mesh.rings = 2
	tyre.mesh = tyre_mesh
	var rubber: StandardMaterial3D = StandardMaterial3D.new()
	rubber.albedo_color = Color(0.045, 0.045, 0.05)
	rubber.roughness = 0.9
	tyre.material_override = rubber
	tyre.rotation = Vector3(0.0, 0.0, PI * 0.5)
	spin.add_child(tyre)

	var rim: MeshInstance3D = MeshInstance3D.new()
	var rim_mesh: CylinderMesh = CylinderMesh.new()
	rim_mesh.top_radius = radius * 0.66
	rim_mesh.bottom_radius = radius * 0.66
	rim_mesh.height = width * 1.02
	rim_mesh.radial_segments = 16
	rim_mesh.rings = 1
	rim.mesh = rim_mesh
	rim.material_override = chrome_material()
	rim.rotation = Vector3(0.0, 0.0, PI * 0.5)
	spin.add_child(rim)

	var hub: MeshInstance3D = MeshInstance3D.new()
	var hub_mesh: CylinderMesh = CylinderMesh.new()
	hub_mesh.top_radius = radius * 0.34
	hub_mesh.bottom_radius = radius * 0.34
	hub_mesh.height = width * 1.08
	hub_mesh.radial_segments = 12
	hub_mesh.rings = 1
	hub.mesh = hub_mesh
	hub.material_override = trim_material()
	hub.rotation = Vector3(0.0, 0.0, PI * 0.5)
	spin.add_child(hub)

	# brake disc glow, subtly visible through the spokes
	var brake: MeshInstance3D = MeshInstance3D.new()
	var brake_mesh: CylinderMesh = CylinderMesh.new()
	brake_mesh.top_radius = radius * 0.5
	brake_mesh.bottom_radius = radius * 0.5
	brake_mesh.height = width * 0.55
	brake_mesh.radial_segments = 12
	brake.mesh = brake_mesh
	var disc: StandardMaterial3D = StandardMaterial3D.new()
	disc.albedo_color = Color(0.22, 0.22, 0.23)
	disc.metallic = 0.8
	disc.roughness = 0.35
	brake.material_override = disc
	brake.rotation = Vector3(0.0, 0.0, PI * 0.5)
	spin.add_child(brake)

	parent.add_child(pivot)
	return pivot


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

	# accumulate face normals per ring vertex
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
	for k in range(RING_COUNT):
		var k2: int = (k + 1) % RING_COUNT
		_tri_n(st, front_center, front[k2], front[k], Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1))
		_tri_n(st, rear_center, rear[k], rear[k2], Vector3(0, 0, 1), Vector3(0, 0, 1), Vector3(0, 0, 1))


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


static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color) -> void:
	var h: Vector3 = size * 0.5
	var corners: Array[Vector3] = [
		center + Vector3(-h.x, -h.y, -h.z),
		center + Vector3(h.x, -h.y, -h.z),
		center + Vector3(h.x, h.y, -h.z),
		center + Vector3(-h.x, h.y, -h.z),
		center + Vector3(-h.x, -h.y, h.z),
		center + Vector3(h.x, -h.y, h.z),
		center + Vector3(h.x, h.y, h.z),
		center + Vector3(-h.x, h.y, h.z),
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
		var n: Vector3 = f[4] as Vector3
		_colored_tri(st, corners[int(f[0])], corners[int(f[1])], corners[int(f[2])], n, color)
		_colored_tri(st, corners[int(f[0])], corners[int(f[2])], corners[int(f[3])], n, color)


static func _colored_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, color: Color) -> void:
	for p: Vector3 in [a, b, c]:
		st.set_normal(n)
		st.set_uv(Vector2.ZERO)
		st.set_color(color)
		st.add_vertex(p)
