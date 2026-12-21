class_name HomeManager
extends Node3D
## Liam's house at 139 Cruikshank Street, Port Melbourne.
##
## Footprint and height come from the real OpenStreetMap building (way
## 895110604: a two-level semi-detached townhouse, 4.36 m frontage x 22.56 m
## deep, 7.7 m tall). The rooms follow the real rental listing for the house:
## entry straight into the front lounge with a gas wall log fire, a separate
## study with built-in desk and cupboard, a kitchen with induction cooktop,
## wall oven and steam oven, dishwasher, marble benches, island and a separate
## walk-in pantry, a laundry with drying cupboard, a guest powder room, a
## lock-up garage and a rear courtyard garden. Upstairs has three double
## bedrooms (the main one with walk-in robe and ensuite), the central bathroom
## with a bath, and a linen store. No public photos or floor plans were
## available, so colours, furniture and the facade are a typical renovated
## Port Melbourne brick townhouse.
## Mum (Leah), Dad (Mark) and sister Zara live inside and can be talked to.

const HOUSE_CENTER: Vector2 = Vector2(1918.2, -484.3)
const FRONT_MID: Vector2 = Vector2(1925.8, -479.35)
const OUT_NORMAL: Vector2 = Vector2(0.807, 0.590)
const HOUSE_W: float = 4.36
const HOUSE_D: float = 22.56
const DOOR_X: float = -1.05
const DOOR_OUT_Z: float = -1.15
const DOOR_IN_X: float = -0.40
const YARD_DEPTH: float = 6.1

# Interior shell: x -IW .. IW, floor at y 0, ceiling at y ROOM_H.
const ROOM_H: float = 2.7
const WALL_T: float = 0.16
const DOOR_H: float = 2.08
const IW: float = 3.2
const UPSTAIRS_ANCHOR: Vector2 = Vector2(-12260.0, 12000.0)
const STAIR_RANGE: float = 0.95
const GROUND_STAIR_TRIGGER: Vector2 = Vector2(-1.85, 0.62)
const UP_STAIR_TRIGGER: Vector2 = Vector2(-0.60, 3.95)
const GROUND_STAIR_ARRIVE: Vector3 = Vector3(-1.10, 0.0, 0.80)
const GROUND_STAIR_ARRIVE_DIR: Vector2 = Vector2(0.95, 0.30)
const UP_STAIR_ARRIVE: Vector3 = Vector3(-0.35, 0.0, 4.35)
const UP_STAIR_ARRIVE_DIR: Vector2 = Vector2(0.0, 1.0)

# Interior palette
const C_WALL: Color = Color(0.86, 0.84, 0.79)
const C_WALL_UP: Color = Color(0.85, 0.84, 0.81)
const C_TRIM: Color = Color(0.94, 0.94, 0.91)
const C_WOOD: Color = Color(0.47, 0.33, 0.20)
const C_WOOD_DARK: Color = Color(0.25, 0.16, 0.09)
const C_WOOD_LIGHT: Color = Color(0.64, 0.49, 0.32)
const C_WHITE: Color = Color(0.91, 0.91, 0.89)
const C_MARBLE: Color = Color(0.88, 0.87, 0.85)
const C_CHARCOAL: Color = Color(0.11, 0.12, 0.13)
const C_SOFA: Color = Color(0.23, 0.27, 0.32)
const C_SOFA_LIGHT: Color = Color(0.35, 0.40, 0.46)
const C_STEEL: Color = Color(0.68, 0.70, 0.73)
const C_BLACK_GLASS: Color = Color(0.05, 0.06, 0.08)
const C_SKY: Color = Color(0.70, 0.83, 0.95)
const C_LEAF: Color = Color(0.16, 0.36, 0.17)
const C_LEAF_LIGHT: Color = Color(0.24, 0.46, 0.20)
const C_SOIL: Color = Color(0.22, 0.16, 0.11)
const C_PAVING: Color = Color(0.62, 0.61, 0.58)
const C_LAWN: Color = Color(0.20, 0.36, 0.15)
const C_TIMBER: Color = Color(0.46, 0.32, 0.20)
const C_TIMBER_DARK: Color = Color(0.33, 0.22, 0.13)
const C_BRICK: Color = Color(0.45, 0.23, 0.17)
const C_CEIL: Color = Color(0.93, 0.93, 0.91)

var at_home: bool = false
## 0 = outside, 1 = ground floor, 2 = upstairs.
var home_level: int = 0
var _yaw: float = 0.0
var _root: Node3D
var _interior_root: Node3D
var _upstairs_root: Node3D
var _family: Array[Dictionary] = []
var _interior_anchor: Vector2 = Vector2(1700.0, 900.0)
var _interior_yaw: float = 0.0
var _stream_anchor: Node3D
var _door_outside: Vector3 = Vector3.ZERO
var _door_inside: Vector3 = Vector3.ZERO
var _foot_spawn: Vector3 = Vector3.ZERO
var _interior_spawn: Vector3 = Vector3.ZERO
var _excluded_index: int = -1


func _ready() -> void:
	_excluded_index = WorldData.exclude_building_near(HOUSE_CENTER, 3.0)
	_yaw = atan2(-OUT_NORMAL.x, -OUT_NORMAL.y)
	_build_exterior()
	_build_interior()
	_stream_anchor = Node3D.new()
	_stream_anchor.name = "HomeStreamAnchor"
	add_child(_stream_anchor)
	_stream_anchor.global_position = Vector3(FRONT_MID.x, WorldData.driving_surface_height(FRONT_MID), FRONT_MID.y)


func excluded_index() -> int:
	return _excluded_index


func house_center() -> Vector2:
	return HOUSE_CENTER


func stream_anchor() -> Node3D:
	return _stream_anchor


func house_label() -> String:
	return "139 Cruikshank St"


# ---------------------------------------------------------------------------
# Exterior: 139 Cruikshank Street
# ---------------------------------------------------------------------------

func _build_exterior() -> void:
	_root = Node3D.new()
	_root.name = "House139"
	add_child(_root)
	_root.position = Vector3(FRONT_MID.x, WorldData.driving_surface_height(FRONT_MID), FRONT_MID.y)
	_root.rotation.y = _yaw

	var kit: MeshKit = MeshKit.new()
	var brick: Color = Color(0.42, 0.20, 0.14)
	var brick_light: Color = Color(0.50, 0.27, 0.19)
	var render: Color = Color(0.82, 0.80, 0.74)
	var render_dark: Color = Color(0.70, 0.69, 0.65)
	var charcoal: Color = Color(0.10, 0.11, 0.12)
	var roof_col: Color = Color(0.15, 0.16, 0.17)
	var timber: Color = Color(0.36, 0.21, 0.11)
	var timber_light: Color = Color(0.55, 0.38, 0.22)
	var glass: Color = Color(0.07, 0.11, 0.15)
	var concrete: Color = Color(0.60, 0.59, 0.56)
	var concrete_dark: Color = Color(0.44, 0.44, 0.43)
	var metal: Color = Color(0.68, 0.70, 0.72)
	var lawn: Color = Color(0.19, 0.32, 0.14)
	var hedge: Color = Color(0.10, 0.23, 0.10)
	var d: float = HOUSE_D
	var zc: float = d * 0.5

	# Main body: concrete plinth, brick ground floor, rendered upper floor, roof.
	kit.box(Vector3(HOUSE_W + 0.14, 0.20, d + 0.10), Vector3(0.0, 0.10, zc), concrete_dark)
	kit.box(Vector3(HOUSE_W, 3.0, d), Vector3(0.0, 1.70, zc), brick)
	# brick courses suggested by lighter banding near the top of the ground floor
	kit.box(Vector3(HOUSE_W + 0.02, 0.12, d + 0.02), Vector3(0.0, 3.10, zc), brick_light)
	kit.box(Vector3(HOUSE_W + 0.10, 3.10, d + 0.10), Vector3(0.0, 4.72, zc), render)
	kit.box(Vector3(HOUSE_W + 0.14, 0.24, d + 0.14), Vector3(0.0, 6.30, zc), render_dark)
	kit.box(Vector3(HOUSE_W + 0.20, 0.62, d + 0.20), Vector3(0.0, 6.70, zc), charcoal)
	kit.box(Vector3(HOUSE_W + 0.36, 0.20, d + 0.36), Vector3(0.0, 7.08, zc), roof_col)
	# low pitched roof ridge
	kit.box(Vector3(2.2, 0.34, d + 0.10), Vector3(0.0, 7.28, zc), roof_col)
	kit.box(Vector3(0.9, 0.30, d - 0.4), Vector3(0.0, 7.52, zc), roof_col)
	# parapet returns on both sides of the roof
	kit.box(Vector3(0.24, 0.95, d + 0.24), Vector3(-HOUSE_W * 0.5 - 0.04, 6.98, zc), charcoal)
	kit.box(Vector3(0.24, 0.95, d + 0.24), Vector3(HOUSE_W * 0.5 + 0.04, 6.98, zc), charcoal)

	# ---- front facade (local z = 0, outward = -Z) ----
	var fz: float = -0.05
	# front door with frame and brass handle
	kit.box(Vector3(0.98, 2.22, 0.10), Vector3(DOOR_X, 1.29, fz), charcoal)
	kit.box(Vector3(0.86, 2.10, 0.12), Vector3(DOOR_X, 1.25, fz - 0.02), timber)
	kit.box(Vector3(0.30, 0.55, 0.03), Vector3(DOOR_X, 1.98, fz - 0.09), glass)
	kit.box(Vector3(0.26, 0.80, 0.03), Vector3(DOOR_X, 0.95, fz - 0.09), Color(0.30, 0.17, 0.09))
	kit.box(Vector3(0.05, 0.22, 0.05), Vector3(DOOR_X + 0.32, 1.16, fz - 0.10), Color(0.80, 0.64, 0.28))
	# porch: step, canopy, post
	kit.box(Vector3(1.55, 0.16, 1.05), Vector3(DOOR_X, 0.09, -0.62), concrete)
	kit.box(Vector3(1.85, 0.13, 1.35), Vector3(DOOR_X, 2.88, -0.68), charcoal)
	kit.box(Vector3(0.09, 2.62, 0.09), Vector3(DOOR_X - 0.86, 1.56, -1.24), charcoal)
	# front garden window (ground floor) with black frame, brick header and planter box
	var wx: float = 0.82
	kit.box(Vector3(1.86, 1.78, 0.08), Vector3(wx, 1.82, fz), charcoal)
	kit.box(Vector3(1.68, 1.60, 0.10), Vector3(wx, 1.82, fz - 0.01), glass)
	kit.box(Vector3(0.06, 1.60, 0.12), Vector3(wx, 1.82, fz - 0.02), charcoal)
	kit.box(Vector3(1.68, 0.05, 0.12), Vector3(wx, 2.12, fz - 0.02), charcoal)
	# warm curtain hint / interior lamp glow behind glass
	kit.box(Vector3(0.42, 1.30, 0.02), Vector3(wx - 0.5, 1.82, fz - 0.065), Color(0.72, 0.56, 0.34))
	kit.box(Vector3(2.02, 0.16, 0.12), Vector3(wx, 2.80, fz), brick_light)
	kit.box(Vector3(1.92, 0.14, 0.30), Vector3(wx, 0.88, -0.16), charcoal)
	for i in range(4):
		kit.sphere(0.20, Vector3(wx - 0.66 + float(i) * 0.44, 1.06, -0.19), hedge, 8, 4)
	# upper floor: big window, narrow window, timber batten screen, Juliet balcony
	kit.box(Vector3(2.20, 1.70, 0.10), Vector3(0.32, 4.86, fz), charcoal)
	kit.box(Vector3(2.02, 1.52, 0.12), Vector3(0.32, 4.86, fz - 0.01), glass)
	kit.box(Vector3(0.07, 1.52, 0.14), Vector3(0.32, 4.86, fz - 0.02), charcoal)
	kit.box(Vector3(0.56, 1.80, 0.10), Vector3(-1.28, 4.86, fz), charcoal)
	kit.box(Vector3(0.42, 1.62, 0.12), Vector3(-1.28, 4.86, fz - 0.01), glass)
	# vertical spotted-gum screen on the right
	for i in range(5):
		kit.box(Vector3(0.07, 2.55, 0.10), Vector3(1.62 + float(i) * 0.11, 4.82, fz - 0.02), timber_light)
	kit.box(Vector3(0.08, 2.60, 0.12), Vector3(1.52, 4.82, fz - 0.02), charcoal)
	# Juliet balcony slab and metal rail
	kit.box(Vector3(2.30, 0.10, 0.42), Vector3(0.32, 4.00, -0.20), charcoal)
	kit.box(Vector3(2.30, 0.05, 0.05), Vector3(0.32, 4.98, -0.39), charcoal)
	for i in range(5):
		kit.box(Vector3(0.035, 0.95, 0.035), Vector3(-0.76 + float(i) * 0.54, 4.50, -0.39), charcoal)
	# downpipe
	kit.cylinder(0.055, 6.4, Vector3(-2.08, 3.35, -0.09), charcoal, 8)
	# side details: a couple of windows and an air conditioner
	kit.box(Vector3(0.09, 1.1, 1.5), Vector3(-HOUSE_W * 0.5 - 0.04, 4.7, 5.5), glass)
	kit.box(Vector3(0.11, 1.25, 1.66), Vector3(-HOUSE_W * 0.5 - 0.03, 4.7, 5.5), charcoal)
	kit.box(Vector3(0.11, 1.1, 1.4), Vector3(HOUSE_W * 0.5 + 0.06, 4.7, 9.0), glass)
	kit.box(Vector3(0.13, 1.25, 1.56), Vector3(HOUSE_W * 0.5 + 0.05, 4.7, 9.0), charcoal)
	kit.box(Vector3(0.32, 0.62, 0.86), Vector3(HOUSE_W * 0.5 + 0.16, 5.2, 13.5), Color(0.72, 0.73, 0.74))
	# rear roller garage door
	kit.box(Vector3(3.40, 2.35, 0.10), Vector3(0.0, 1.36, d + 0.04), charcoal)
	for i in range(5):
		kit.box(Vector3(3.30, 0.04, 0.12), Vector3(0.0, 0.42 + float(i) * 0.46, d + 0.06), Color(0.22, 0.23, 0.25))

	# ---- front yard ----
	var yard_z: float = -YARD_DEPTH * 0.5 - 0.2
	kit.box(Vector3(HOUSE_W + 0.1, 0.05, YARD_DEPTH), Vector3(0.0, 0.02, yard_z), lawn)
	kit.box(Vector3(1.18, 0.07, YARD_DEPTH - 0.2), Vector3(DOOR_X, 0.045, yard_z), concrete)
	kit.box(Vector3(1.30, 0.07, 0.9), Vector3(DOOR_X, 0.05, -0.85), concrete)
	# fence: low brick base + piers, hedge, letterbox and wheelie bins
	var fence_z: float = -YARD_DEPTH - 0.15
	kit.box(Vector3(HOUSE_W, 0.42, 0.20), Vector3(0.0, 0.21, fence_z), brick)
	for px: float in [-2.02, -0.30, 0.92, 2.02]:
		kit.box(Vector3(0.34, 1.20, 0.34), Vector3(px, 0.60, fence_z), brick)
		kit.box(Vector3(0.40, 0.08, 0.40), Vector3(px, 1.23, fence_z), brick_light)
	# black metal gate between the door path posts
	for i in range(6):
		kit.box(Vector3(0.035, 0.82, 0.035), Vector3(-1.70 + float(i) * 0.25, 0.80, fence_z), charcoal)
	kit.box(Vector3(1.20, 0.045, 0.045), Vector3(-1.07, 1.16, fence_z), charcoal)
	kit.box(Vector3(1.20, 0.045, 0.045), Vector3(-1.07, 0.56, fence_z), charcoal)
	# clipped hedge on the right of the gate
	kit.box(Vector3(1.70, 0.86, 0.42), Vector3(1.38, 0.64, fence_z - 0.25), hedge)
	kit.sphere(0.24, Vector3(-2.0, 0.58, -1.4), hedge, 8, 4)
	kit.sphere(0.18, Vector3(-2.05, 0.50, -1.9), hedge, 8, 4)
	# letterbox on the left pier
	kit.box(Vector3(0.26, 0.05, 0.03), Vector3(-2.02, 1.08, fence_z - 0.18), metal)
	# bins
	kit.box(Vector3(0.52, 0.92, 0.62), Vector3(1.72, 0.52, -4.9), Color(0.12, 0.28, 0.16))
	kit.box(Vector3(0.56, 0.08, 0.66), Vector3(1.72, 1.01, -4.9), Color(0.08, 0.20, 0.11))
	kit.box(Vector3(0.52, 0.92, 0.62), Vector3(1.14, 0.52, -5.0), Color(0.42, 0.12, 0.10))
	kit.box(Vector3(0.56, 0.08, 0.66), Vector3(1.14, 1.01, -5.0), Color(0.30, 0.08, 0.07))

	kit.commit(_root, 0.78, 0.0, true, "House139Mesh")

	# Porch lamp (emissive) and soft warm light.
	var lamp: MeshInstance3D = MeshInstance3D.new()
	var lamp_mesh: BoxMesh = BoxMesh.new()
	lamp_mesh.size = Vector3(0.10, 0.24, 0.07)
	lamp.mesh = lamp_mesh
	lamp.material_override = MeshKit.glow_material(Color(1.0, 0.82, 0.55), 2.6)
	lamp.position = Vector3(DOOR_X - 0.66, 2.32, -0.10)
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(lamp)
	var porch_light: OmniLight3D = OmniLight3D.new()
	porch_light.light_color = Color(1.0, 0.80, 0.56)
	porch_light.light_energy = 1.4
	porch_light.omni_range = 6.0
	porch_light.position = Vector3(DOOR_X, 2.25, -0.9)
	porch_light.shadow_enabled = false
	_root.add_child(porch_light)

	# House number "139" on the pier by the gate and beside the door.
	var plate: Label3D = Label3D.new()
	plate.text = "139"
	plate.font_size = 64
	plate.pixel_size = 0.0042
	plate.outline_size = 12
	plate.modulate = Color(0.98, 0.86, 0.46)
	plate.outline_modulate = Color(0.06, 0.04, 0.02)
	plate.position = Vector3(-2.02, 1.48, fence_z - 0.19)
	_root.add_child(plate)
	var door_num: Label3D = Label3D.new()
	door_num.text = "139"
	door_num.font_size = 72
	door_num.pixel_size = 0.0038
	door_num.outline_size = 12
	door_num.modulate = Color(0.94, 0.92, 0.86)
	door_num.outline_modulate = Color(0.08, 0.07, 0.06)
	door_num.position = Vector3(DOOR_X, 2.66, -0.14)
	_root.add_child(door_num)

	# Colliders: house body, front fence/hedge, bins.
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "HouseCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	_root.add_child(body)
	_add_box_collider(body, Vector3(HOUSE_W + 0.2, 8.0, d + 0.2), Vector3(0.0, 4.0, zc))
	_add_box_collider(body, Vector3(HOUSE_W, 1.25, 0.4), Vector3(0.0, 0.62, fence_z))
	_add_box_collider(body, Vector3(1.2, 1.3, 1.2), Vector3(1.45, 0.65, -4.95))

	# Key world positions.
	_door_outside = _root.to_global(Vector3(DOOR_X, 0.0, DOOR_OUT_Z))
	_door_outside.y = WorldData.driving_surface_height(Vector2(_door_outside.x, _door_outside.z))
	_foot_spawn = _root.to_global(Vector3(DOOR_X, 0.0, -4.3))
	_foot_spawn.y = WorldData.driving_surface_height(Vector2(_foot_spawn.x, _foot_spawn.z))


func _add_box_collider(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


# ---------------------------------------------------------------------------
# Interior helpers: walls, windows, lights
# ---------------------------------------------------------------------------

func _wall_x(kit: MeshKit, body: StaticBody3D, x: float, z0: float, z1: float, gaps: Array[Vector2], col: Color, height: float = ROOM_H) -> void:
	_wall_run(kit, body, true, x, z0, z1, gaps, col, height)


func _wall_z(kit: MeshKit, body: StaticBody3D, z: float, x0: float, x1: float, gaps: Array[Vector2], col: Color, height: float = ROOM_H) -> void:
	_wall_run(kit, body, false, z, x0, x1, gaps, col, height)


## Build one wall along Z (along_z = true, at = x) or along X (at = z).
## Each gap [g0, g1] is an open doorway with a lintel above and trim around it.
func _wall_run(kit: MeshKit, body: StaticBody3D, along_z: bool, at: float, a0: float, a1: float, gaps: Array[Vector2], col: Color, height: float) -> void:
	var cursor: float = a0
	for gap: Vector2 in gaps:
		var g0: float = clampf(gap.x, a0, a1)
		var g1: float = clampf(gap.y, a0, a1)
		if g0 > cursor + 0.01:
			_wall_piece(kit, body, along_z, at, cursor, g0, 0.0, height, col, true)
		if g1 > g0:
			var lintel: float = maxf(height - DOOR_H, 0.05)
			_wall_piece(kit, body, along_z, at, g0, g1, DOOR_H, DOOR_H + lintel, col, false)
			_door_trim(kit, along_z, at, g0, g1)
		cursor = maxf(cursor, g1)
	if a1 > cursor + 0.01:
		_wall_piece(kit, body, along_z, at, cursor, a1, 0.0, height, col, true)


func _wall_piece(kit: MeshKit, body: StaticBody3D, along_z: bool, at: float, b0: float, b1: float, y0: float, y1: float, col: Color, collide: bool) -> void:
	var length: float = b1 - b0
	var cy: float = (y0 + y1) * 0.5
	var h: float = y1 - y0
	var mid: float = (b0 + b1) * 0.5
	if along_z:
		kit.box(Vector3(WALL_T, h, length), Vector3(at, cy, mid), col)
		if collide:
			_add_box_collider(body, Vector3(WALL_T + 0.04, h, length), Vector3(at, cy, mid))
	else:
		kit.box(Vector3(length, h, WALL_T), Vector3(mid, cy, at), col)
		if collide:
			_add_box_collider(body, Vector3(length, h, WALL_T + 0.04), Vector3(mid, cy, at))


func _door_trim(kit: MeshKit, along_z: bool, at: float, g0: float, g1: float) -> void:
	var jw: float = 0.07
	var depth: float = WALL_T + 0.06
	var top: float = DOOR_H + jw * 0.5
	for side: float in [g0 - jw * 0.5, g1 + jw * 0.5]:
		if along_z:
			kit.box(Vector3(depth, top, jw), Vector3(at, top * 0.5, side), C_TRIM)
		else:
			kit.box(Vector3(jw, top, depth), Vector3(side, top * 0.5, at), C_TRIM)
	if along_z:
		kit.box(Vector3(depth, jw, g1 - g0 + jw * 2.0), Vector3(at, top, (g0 + g1) * 0.5), C_TRIM)
	else:
		kit.box(Vector3(g1 - g0 + jw * 2.0, jw, depth), Vector3((g0 + g1) * 0.5, top, at), C_TRIM)


## Framed window laid on the inside face of a wall running along Z.
## face = +1 puts the glass on the +X side of the frame, -1 on the -X side.
func _window_on_x(kit: MeshKit, x: float, z: float, y: float, w: float, h: float, face: float, frame: Color, glass: Color) -> void:
	kit.box(Vector3(0.08, h + 0.14, w + 0.14), Vector3(x, y, z), frame)
	kit.box(Vector3(0.04, h, w), Vector3(x + 0.045 * face, y, z), glass)
	kit.box(Vector3(0.05, h, 0.06), Vector3(x + 0.05 * face, y, z), frame)
	kit.box(Vector3(0.05, 0.06, w), Vector3(x + 0.05 * face, y, z), frame)


## Framed window on a wall running along X. face = +1 is the +Z side.
func _window_on_z(kit: MeshKit, z: float, x: float, y: float, w: float, h: float, face: float, frame: Color, glass: Color) -> void:
	kit.box(Vector3(w + 0.14, h + 0.14, 0.08), Vector3(x, y, z), frame)
	kit.box(Vector3(w, h, 0.04), Vector3(x, y, z + 0.045 * face), glass)
	kit.box(Vector3(0.06, h, 0.05), Vector3(x, y, z + 0.05 * face), frame)
	kit.box(Vector3(w, 0.06, 0.05), Vector3(x, y, z + 0.05 * face), frame)


func _add_glow(parent: Node3D, size: Vector3, pos: Vector3, color: Color, energy: float = 2.5) -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	var bm: BoxMesh = BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = MeshKit.glow_material(color, energy)
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## Ceiling downlight discs at the given points, and warm lights at light_points.
func _add_downlights(parent: Node3D, points: Array[Vector3], light_points: Array[Vector3], energy: float = 1.5) -> void:
	for p: Vector3 in points:
		var disc: MeshInstance3D = MeshInstance3D.new()
		var cm: CylinderMesh = CylinderMesh.new()
		cm.top_radius = 0.10
		cm.bottom_radius = 0.10
		cm.height = 0.02
		cm.radial_segments = 12
		disc.mesh = cm
		disc.material_override = MeshKit.glow_material(Color(1.0, 0.90, 0.72), 2.8)
		disc.position = Vector3(p.x, 2.67, p.z)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(disc)
	for p: Vector3 in light_points:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.68)
		light.light_energy = energy
		light.omni_range = 8.0
		light.shadow_enabled = false
		light.position = p
		parent.add_child(light)


func _pick_interior_anchor() -> Vector2:
	# Interiors are built far outside the baked world, the same way the shops
	# are. That ground is flat, there are no chunks to stream there and the
	# water check can never fire: the old anchors (1700, 900) etc. sat in the
	# bay, so the "back on dry land" reset teleported Liam straight back out.
	return Vector2(-12000.0, 12000.0)


func _yaw_from_dir(dir: Vector2) -> float:
	var d: Vector2 = dir.normalized()
	return atan2(-d.x, -d.y)


func _build_interior() -> void:
	_build_ground_floor()
	_build_upstairs()
	_build_family()


# ---------------------------------------------------------------------------
# Ground floor: the rooms from the real listing for 139 Cruikshank Street.
# Local x -3.2 .. 3.2 (6.4 m wide), z 0 (front door) .. 19.0 (rear fence).
# z 0 .. 13.6 is under the roof; z 13.6 .. 19.0 is the open-air courtyard.
# ---------------------------------------------------------------------------

func _build_ground_floor() -> void:
	_interior_anchor = _pick_interior_anchor()
	var gy: float = WorldData.driving_surface_height(_interior_anchor)
	_interior_root = Node3D.new()
	_interior_root.name = "HomeGroundFloor"
	add_child(_interior_root)
	_interior_root.position = Vector3(_interior_anchor.x, gy, _interior_anchor.y)
	_interior_yaw = 0.0
	_interior_root.rotation.y = _interior_yaw

	var kit: MeshKit = MeshKit.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "HomeGroundCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	_interior_root.add_child(body)

	_ground_shell(kit, body)
	_ground_lounge(kit, body)
	_ground_study_laundry(kit, body)
	_ground_kitchen(kit, body)
	_ground_rear(kit, body)

	kit.commit(_interior_root, 0.68, 0.05, true, "HomeGroundMesh")

	var discs: Array[Vector3] = [
		Vector3(1.0, 0.0, 2.2), Vector3(1.2, 0.0, 4.1), Vector3(0.1, 0.0, 6.2),
		Vector3(-1.9, 0.0, 6.1), Vector3(2.05, 0.0, 6.2), Vector3(-1.0, 0.0, 9.3),
		Vector3(0.5, 0.0, 9.9), Vector3(1.55, 0.0, 10.6), Vector3(2.4, 0.0, 8.4),
		Vector3(0.0, 0.0, 12.7), Vector3(2.05, 0.0, 12.7), Vector3(-2.05, 0.0, 14.9),
	]
	_add_downlights(_interior_root, discs, [
		Vector3(0.9, 2.25, 3.0), Vector3(0.0, 2.25, 6.2), Vector3(0.0, 2.25, 9.5),
		Vector3(1.4, 2.25, 12.6), Vector3(-2.05, 2.25, 14.8),
	])
	# gas log fire glow
	var fire_light: OmniLight3D = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.62, 0.30)
	fire_light.light_energy = 1.1
	fire_light.omni_range = 4.2
	fire_light.shadow_enabled = false
	fire_light.position = Vector3(2.80, 0.75, 2.80)
	_interior_root.add_child(fire_light)

	_door_inside = _interior_root.to_global(Vector3(DOOR_IN_X, 0.0, 0.85))
	_door_inside.y = gy
	# Stand clear of the sofa collider so Liam never spawns inside furniture.
	_interior_spawn = _interior_root.to_global(Vector3(DOOR_IN_X - 0.15, 0.0, 1.10))
	_interior_spawn.y = gy


func _ground_shell(kit: MeshKit, body: StaticBody3D) -> void:
	# timber floorboards under the roof, ceiling, plain white walls
	kit.box(Vector3(6.4, 0.06, 17.0), Vector3(0.0, 0.03, 8.5), C_WOOD)
	for i: int in range(16):
		kit.box(Vector3(6.2, 0.012, 0.045), Vector3(0.0, 0.066, 0.55 + float(i) * 1.0), C_WOOD_DARK)
	kit.box(Vector3(6.4, 0.12, 13.6), Vector3(0.0, 2.76, 6.8), C_CEIL)
	kit.box(Vector3(2.3, 0.12, 3.4), Vector3(-2.05, 2.76, 15.3), C_CEIL)
	# outer walls
	_wall_z(kit, body, 0.0, -3.2, 3.2, [Vector2(-0.95, 0.15)], C_WALL)
	_wall_x(kit, body, -3.2, 0.0, 17.0, [], C_WALL)
	_wall_x(kit, body, 3.2, 0.0, 13.6, [], C_WALL)
	_wall_z(kit, body, 13.6, -0.9, 3.2, [Vector2(-0.55, 0.75)], C_WALL)
	_wall_z(kit, body, 17.0, -3.2, -0.9, [], C_WALL)
	# front door (closed: press Y at the door to leave) and front window
	kit.box(Vector3(1.14, 2.16, 0.14), Vector3(DOOR_IN_X, 1.08, 0.06), C_CHARCOAL)
	kit.box(Vector3(1.00, 2.02, 0.12), Vector3(DOOR_IN_X, 1.04, 0.09), C_WOOD)
	kit.box(Vector3(0.26, 0.62, 0.02), Vector3(DOOR_IN_X, 1.55, 0.155), C_WOOD_DARK)
	kit.box(Vector3(0.04, 0.24, 0.09), Vector3(DOOR_IN_X + 0.38, 1.03, 0.17), Color(0.80, 0.64, 0.28))
	_add_box_collider(body, Vector3(1.1, 2.2, 0.24), Vector3(DOOR_IN_X, 1.1, 0.0))
	_window_on_z(kit, 0.09, 1.95, 1.65, 1.75, 1.48, 1.0, C_CHARCOAL, C_SKY)
	# sliding glass door panel in the rear wall, onto the courtyard
	kit.box(Vector3(1.36, 0.04, 0.22), Vector3(0.10, 0.07, 13.60), C_CHARCOAL)
	_window_on_z(kit, 13.51, 1.30, 1.10, 0.92, 1.95, -1.0, C_CHARCOAL, C_SKY)
	# brick skin on the garage wall that faces the courtyard
	kit.box(Vector3(0.03, 2.7, 3.8), Vector3(-0.80, 1.36, 15.1), C_BRICK)
	# inner walls (hall runs down the middle at x -0.75 .. 0.95)
	_wall_z(kit, body, 5.0, -3.2, -0.7, [], C_WALL)   # study front
	_wall_z(kit, body, 5.0, 0.9, 3.2, [], C_WALL)     # laundry front
	_wall_z(kit, body, 7.4, -3.2, -0.7, [], C_WALL)   # study back
	_wall_z(kit, body, 7.4, 0.9, 3.2, [], C_WALL)     # laundry back / pantry front
	_wall_x(kit, body, -0.7, 5.0, 7.4, [Vector2(5.35, 6.25)], C_WALL)   # study / hall
	_wall_x(kit, body, 0.9, 5.0, 7.4, [Vector2(5.35, 6.25)], C_WALL)    # laundry / hall
	_wall_x(kit, body, 1.55, 7.4, 9.4, [Vector2(7.9, 8.9)], C_WALL)   # walk-in pantry
	_wall_z(kit, body, 9.4, 1.55, 3.2, [], C_WALL)
	_wall_z(kit, body, 11.8, 0.9, 3.2, [], C_WALL)    # powder room front
	_wall_x(kit, body, 0.9, 11.8, 13.6, [Vector2(12.05, 13.15)], C_WALL)  # powder room / hall
	_wall_z(kit, body, 11.8, -3.2, -0.9, [], C_WALL)  # garage front
	_wall_x(kit, body, -0.9, 11.8, 17.0, [Vector2(12.05, 13.15)], C_WALL)   # garage / hall


func _ground_lounge(kit: MeshKit, body: StaticBody3D) -> void:
	# Front lounge (z 0 .. 5): sofas face the gas log fire on the right wall.
	kit.box(Vector3(3.15, 0.02, 2.60), Vector3(1.20, 0.078, 2.80), Color(0.46, 0.22, 0.18))
	kit.box(Vector3(2.85, 0.012, 2.30), Vector3(1.20, 0.086, 2.80), Color(0.62, 0.42, 0.30))
	# three-seat sofa
	kit.box(Vector3(0.95, 0.42, 2.30), Vector3(0.20, 0.30, 2.80), C_SOFA)
	kit.box(Vector3(0.24, 0.66, 2.30), Vector3(-0.20, 0.66, 2.80), C_SOFA)
	kit.box(Vector3(0.95, 0.26, 0.24), Vector3(0.20, 0.62, 1.71), C_SOFA)
	kit.box(Vector3(0.95, 0.26, 0.24), Vector3(0.20, 0.62, 3.89), C_SOFA)
	kit.box(Vector3(0.72, 0.15, 0.95), Vector3(0.28, 0.585, 2.25), C_SOFA_LIGHT)
	kit.box(Vector3(0.72, 0.15, 0.95), Vector3(0.28, 0.585, 3.35), C_SOFA_LIGHT)
	kit.box(Vector3(0.16, 0.34, 0.34), Vector3(-0.01, 0.85, 2.02), Color(0.70, 0.52, 0.28), Vector3(0.0, 0.3, 0.2))
	kit.box(Vector3(0.16, 0.34, 0.34), Vector3(-0.01, 0.85, 3.55), Color(0.36, 0.46, 0.38), Vector3(0.0, -0.3, 0.2))
	_add_box_collider(body, Vector3(1.0, 0.95, 2.4), Vector3(0.15, 0.48, 2.80))
	# coffee table
	kit.box(Vector3(0.60, 0.07, 1.05), Vector3(1.30, 0.44, 2.80), C_WOOD_DARK)
	kit.box(Vector3(0.50, 0.03, 0.90), Vector3(1.30, 0.20, 2.80), C_WOOD_DARK)
	for lx: float in [-0.25, 0.25]:
		for lz: float in [-0.46, 0.46]:
			kit.box(Vector3(0.05, 0.40, 0.05), Vector3(1.30 + lx, 0.22, 2.80 + lz), C_CHARCOAL)
	kit.box(Vector3(0.22, 0.05, 0.32), Vector3(1.30, 0.50, 2.62), Color(0.25, 0.42, 0.55))
	kit.cylinder(0.10, 0.06, Vector3(1.30, 0.51, 3.05), C_WOOD_LIGHT, 10, Vector3.ZERO, 0.12)
	_add_box_collider(body, Vector3(0.65, 0.5, 1.1), Vector3(1.30, 0.25, 2.80))
	# armchair by the front window
	kit.box(Vector3(0.85, 0.42, 0.85), Vector3(2.05, 0.30, 1.02), C_SOFA_LIGHT)
	kit.box(Vector3(0.85, 0.64, 0.22), Vector3(2.05, 0.64, 0.64), C_SOFA_LIGHT)
	kit.box(Vector3(0.20, 0.28, 0.85), Vector3(1.69, 0.64, 1.02), C_SOFA_LIGHT)
	kit.box(Vector3(0.20, 0.28, 0.85), Vector3(2.41, 0.64, 1.02), C_SOFA_LIGHT)
	_add_box_collider(body, Vector3(0.95, 0.9, 0.95), Vector3(2.05, 0.45, 1.0))
	# gas log fire with a dark feature wall, stone hearth and timber mantel
	kit.box(Vector3(0.20, 2.70, 2.00), Vector3(3.10, 1.35, 2.80), Color(0.24, 0.25, 0.27))
	kit.box(Vector3(0.10, 1.20, 1.55), Vector3(2.96, 0.62, 2.80), Color(0.15, 0.16, 0.18))
	kit.box(Vector3(0.05, 0.56, 0.96), Vector3(2.94, 0.66, 2.80), C_BLACK_GLASS)
	kit.box(Vector3(0.06, 0.10, 1.00), Vector3(2.93, 0.34, 2.80), C_STEEL)
	for i: int in range(3):
		kit.cylinder(0.055, 0.54, Vector3(2.905 - float(i % 2) * 0.04, 0.41 + float(i) * 0.055, 2.80), C_WOOD_DARK, 8, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.34, 0.10, 1.90), Vector3(2.92, 1.32, 2.80), C_WOOD_LIGHT)
	kit.box(Vector3(0.55, 0.05, 1.80), Vector3(2.92, 0.085, 2.80), C_MARBLE)
	_add_box_collider(body, Vector3(0.45, 1.4, 1.95), Vector3(3.02, 0.7, 2.80))
	_add_glow(_interior_root, Vector3(0.03, 0.20, 0.60), Vector3(2.900, 0.57, 2.80), Color(1.0, 0.52, 0.18), 3.2)
	_add_glow(_interior_root, Vector3(0.03, 0.10, 0.36), Vector3(2.895, 0.50, 2.80), Color(1.0, 0.84, 0.40), 3.0)
	# wall TV over the mantel
	kit.box(Vector3(0.06, 0.80, 1.40), Vector3(3.11, 1.92, 2.80), C_CHARCOAL)
	kit.box(Vector3(0.03, 0.70, 1.28), Vector3(3.07, 1.92, 2.80), Color(0.04, 0.07, 0.11))
	# framed print and low media unit beside the fire
	kit.box(Vector3(0.03, 0.56, 0.74), Vector3(3.11, 1.62, 4.35), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.44, 0.62), Vector3(3.10, 1.62, 4.35), Color(0.70, 0.58, 0.42))
	kit.box(Vector3(0.36, 0.40, 1.10), Vector3(2.98, 0.27, 4.20), C_WOOD_DARK)
	kit.box(Vector3(0.40, 0.04, 1.16), Vector3(2.98, 0.49, 4.20), C_WOOD_LIGHT)
	# potted plant by the window
	kit.cylinder(0.16, 0.34, Vector3(2.86, 0.23, 0.52), C_CHARCOAL, 10, Vector3.ZERO, 0.19)
	kit.sphere(0.26, Vector3(2.86, 0.68, 0.52), C_LEAF, 8, 5)
	kit.sphere(0.18, Vector3(2.72, 0.86, 0.44), C_LEAF_LIGHT, 8, 4)
	kit.sphere(0.17, Vector3(2.98, 0.84, 0.60), C_LEAF_LIGHT, 8, 4)
	# staircase in the front-left corner, rising towards +z
	for k: int in range(12):
		var h: float = 0.2 * float(k + 1)
		var sz: float = 1.13 + float(k) * 0.26
		kit.box(Vector3(1.40, h, 0.26), Vector3(-2.32, h * 0.5, sz), C_WOOD)
		kit.box(Vector3(1.44, 0.035, 0.28), Vector3(-2.32, h - 0.015, sz), C_WOOD_LIGHT)
	_add_box_collider(body, Vector3(1.46, 2.4, 3.35), Vector3(-2.32, 1.2, 2.62))
	kit.box(Vector3(0.09, 1.06, 0.09), Vector3(-1.62, 0.53, 0.98), C_WOOD_DARK)
	kit.sphere(0.075, Vector3(-1.62, 1.10, 0.98), C_WOOD_LIGHT, 8, 4)
	kit.box(Vector3(0.05, 0.07, 3.45), Vector3(-1.62, 1.68, 2.62), C_WOOD_DARK, Vector3(-0.62, 0.0, 0.0))
	for bz: float in [1.60, 2.30, 3.00, 3.60]:
		kit.box(Vector3(0.035, 0.32, 0.035), Vector3(-1.62, 0.60 + (bz - 1.13) * 0.62, bz), C_WOOD_DARK)


func _ground_study_laundry(kit: MeshKit, body: StaticBody3D) -> void:
	# ---- study (x -3.2 .. -0.7, z 5.0 .. 7.4): built-in desk and cupboard ----
	kit.box(Vector3(1.95, 0.06, 0.62), Vector3(-2.02, 0.76, 7.04), C_WOOD_LIGHT)
	kit.box(Vector3(0.50, 0.72, 0.56), Vector3(-2.70, 0.37, 7.06), C_WHITE)
	kit.box(Vector3(0.50, 0.72, 0.56), Vector3(-1.34, 0.37, 7.06), C_WHITE)
	for dy: float in [0.60, 0.44, 0.28]:
		kit.box(Vector3(0.42, 0.03, 0.02), Vector3(-2.70, dy, 6.775), Color(0.66, 0.66, 0.64))
		kit.box(Vector3(0.20, 0.025, 0.03), Vector3(-2.70, dy + 0.05, 6.77), C_STEEL)
	kit.box(Vector3(0.03, 0.55, 0.02), Vector3(-1.34, 0.40, 6.775), Color(0.66, 0.66, 0.64))
	kit.box(Vector3(0.025, 0.16, 0.03), Vector3(-1.48, 0.52, 6.77), C_STEEL)
	# monitor, keyboard, desk lamp and papers
	kit.box(Vector3(0.26, 0.02, 0.16), Vector3(-2.05, 0.80, 7.02), C_CHARCOAL)
	kit.box(Vector3(0.05, 0.24, 0.05), Vector3(-2.05, 0.91, 7.06), C_CHARCOAL)
	kit.box(Vector3(0.80, 0.46, 0.04), Vector3(-2.05, 1.28, 7.04), C_CHARCOAL)
	kit.box(Vector3(0.74, 0.40, 0.02), Vector3(-2.05, 1.28, 7.015), Color(0.22, 0.38, 0.56))
	kit.box(Vector3(0.42, 0.025, 0.14), Vector3(-2.05, 0.805, 6.84), C_CHARCOAL)
	kit.box(Vector3(0.06, 0.03, 0.10), Vector3(-1.72, 0.805, 6.84), C_CHARCOAL)
	kit.cylinder(0.08, 0.02, Vector3(-2.80, 0.80, 7.12), C_CHARCOAL, 10)
	kit.cylinder(0.015, 0.32, Vector3(-2.80, 0.96, 7.12), C_CHARCOAL, 6, Vector3(0.0, 0.0, 0.22))
	kit.cylinder(0.09, 0.12, Vector3(-2.74, 1.12, 7.12), Color(0.95, 0.85, 0.60), 10, Vector3.ZERO, 0.05)
	kit.box(Vector3(0.24, 0.02, 0.32), Vector3(-1.45, 0.80, 6.98), C_WHITE)
	# office chair
	kit.box(Vector3(0.46, 0.08, 0.46), Vector3(-2.05, 0.48, 6.42), Color(0.22, 0.28, 0.36))
	kit.box(Vector3(0.44, 0.52, 0.07), Vector3(-2.05, 0.84, 6.20), Color(0.22, 0.28, 0.36))
	kit.cylinder(0.035, 0.34, Vector3(-2.05, 0.27, 6.42), C_CHARCOAL, 8)
	kit.cylinder(0.24, 0.04, Vector3(-2.05, 0.08, 6.42), C_CHARCOAL, 10)
	# built-in cupboard along the left wall
	kit.box(Vector3(0.55, 2.30, 1.50), Vector3(-2.92, 1.15, 5.78), C_WHITE)
	kit.box(Vector3(0.02, 2.10, 0.03), Vector3(-2.635, 1.15, 5.78), Color(0.62, 0.62, 0.60))
	kit.box(Vector3(0.03, 0.16, 0.025), Vector3(-2.62, 1.15, 5.72), C_STEEL)
	kit.box(Vector3(0.03, 0.16, 0.025), Vector3(-2.62, 1.15, 5.84), C_STEEL)
	_add_box_collider(body, Vector3(0.60, 2.3, 1.55), Vector3(-2.90, 1.15, 5.78))
	# bookcase against the hall wall
	kit.box(Vector3(0.28, 1.50, 0.85), Vector3(-0.88, 0.78, 6.88), C_WOOD_DARK)
	for sy: float in [0.32, 0.72, 1.12]:
		kit.box(Vector3(0.22, 0.03, 0.78), Vector3(-0.84, sy, 6.88), C_WOOD_LIGHT)
	var book_cols: Array[Color] = [Color(0.55, 0.20, 0.16), Color(0.20, 0.34, 0.48), Color(0.68, 0.56, 0.28), Color(0.26, 0.42, 0.28), Color(0.42, 0.30, 0.46)]
	for row: int in range(2):
		for bi: int in range(5):
			var bh: float = 0.24 + float((bi + row) % 3) * 0.035
			kit.box(Vector3(0.16, bh, 0.11), Vector3(-0.78, 0.36 + float(row) * 0.40 + bh * 0.5, 6.56 + float(bi) * 0.155), book_cols[(bi + row * 2) % book_cols.size()])
	_add_box_collider(body, Vector3(0.32, 1.5, 0.9), Vector3(-0.88, 0.78, 6.88))

	# ---- hall runner and family photos (x -0.7 .. 0.9) ----
	kit.box(Vector3(0.75, 0.02, 2.10), Vector3(0.10, 0.078, 6.20), Color(0.35, 0.22, 0.20))
	kit.box(Vector3(0.55, 0.012, 1.85), Vector3(0.10, 0.086, 6.20), Color(0.56, 0.38, 0.30))
	kit.box(Vector3(0.03, 0.40, 0.30), Vector3(-0.60, 1.62, 6.72), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.30, 0.20), Vector3(-0.59, 1.62, 6.72), Color(0.74, 0.66, 0.52))
	kit.box(Vector3(0.03, 0.34, 0.26), Vector3(-0.60, 1.56, 7.06), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.24, 0.16), Vector3(-0.59, 1.56, 7.06), Color(0.46, 0.56, 0.62))

	# ---- laundry (x 0.9 .. 3.2, z 5.0 .. 7.4): washer, dryer, trough, drying cupboard ----
	kit.box(Vector3(2.15, 0.86, 0.58), Vector3(2.06, 0.43, 7.07), C_WHITE)
	kit.box(Vector3(2.20, 0.06, 0.64), Vector3(2.06, 0.90, 7.05), C_MARBLE)
	kit.box(Vector3(2.20, 0.50, 0.03), Vector3(2.06, 1.20, 7.30), C_MARBLE)
	kit.box(Vector3(0.60, 0.80, 0.04), Vector3(1.36, 0.44, 6.76), C_WHITE)
	kit.cylinder(0.20, 0.04, Vector3(1.36, 0.45, 6.73), C_CHARCOAL, 14, Vector3(PI * 0.5, 0.0, 0.0))
	kit.cylinder(0.14, 0.05, Vector3(1.36, 0.45, 6.72), Color(0.35, 0.45, 0.52), 12, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.50, 0.07, 0.03), Vector3(1.36, 0.78, 6.735), Color(0.78, 0.80, 0.82))
	kit.box(Vector3(0.60, 0.80, 0.04), Vector3(2.80, 0.44, 6.76), C_WHITE)
	kit.cylinder(0.19, 0.04, Vector3(2.80, 0.45, 6.73), Color(0.72, 0.74, 0.76), 14, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.50, 0.07, 0.03), Vector3(2.80, 0.78, 6.735), Color(0.78, 0.80, 0.82))
	kit.box(Vector3(0.54, 0.03, 0.44), Vector3(2.08, 0.94, 7.05), C_STEEL)
	kit.box(Vector3(0.44, 0.02, 0.34), Vector3(2.08, 0.955, 7.05), Color(0.42, 0.45, 0.48))
	kit.cylinder(0.022, 0.28, Vector3(2.08, 1.08, 7.25), C_STEEL, 8)
	kit.cylinder(0.018, 0.20, Vector3(2.08, 1.21, 7.16), C_STEEL, 8, Vector3(PI * 0.5, 0.0, 0.0))
	kit.box(Vector3(0.08, 0.22, 0.08), Vector3(1.75, 1.04, 7.18), Color(0.25, 0.48, 0.62))
	kit.box(Vector3(0.08, 0.18, 0.08), Vector3(1.90, 1.02, 7.18), Color(0.75, 0.42, 0.20))
	_add_box_collider(body, Vector3(2.2, 0.95, 0.68), Vector3(2.06, 0.47, 7.05))
	# tall drying cupboard with louvre doors
	kit.box(Vector3(0.50, 2.25, 1.20), Vector3(2.93, 1.16, 5.70), C_WHITE)
	for li: int in range(6):
		kit.box(Vector3(0.03, 0.035, 0.95), Vector3(2.665, 0.92 + float(li) * 0.08, 5.70), Color(0.72, 0.72, 0.70))
	kit.box(Vector3(0.02, 2.05, 0.02), Vector3(2.665, 1.16, 5.70), Color(0.62, 0.62, 0.60))
	kit.box(Vector3(0.03, 0.16, 0.025), Vector3(2.655, 1.22, 5.64), C_STEEL)
	kit.box(Vector3(0.03, 0.16, 0.025), Vector3(2.655, 1.22, 5.76), C_STEEL)
	_add_box_collider(body, Vector3(0.55, 2.25, 1.25), Vector3(2.92, 1.16, 5.70))
	# laundry basket
	kit.cylinder(0.20, 0.36, Vector3(1.55, 0.22, 6.15), Color(0.65, 0.55, 0.38), 10, Vector3.ZERO, 0.24)
	kit.cylinder(0.22, 0.04, Vector3(1.55, 0.42, 6.15), Color(0.52, 0.42, 0.28), 10)


func _ground_kitchen(kit: MeshKit, body: StaticBody3D) -> void:
	# ---- kitchen along the left wall (z 7.4 .. 11.8) ----
	# tall oven tower: wall oven with steam oven above
	kit.box(Vector3(0.64, 2.20, 1.05), Vector3(-2.88, 1.10, 8.22), C_WHITE)
	kit.box(Vector3(0.04, 0.52, 0.72), Vector3(-2.545, 1.12, 8.22), C_BLACK_GLASS)
	kit.box(Vector3(0.05, 0.035, 0.62), Vector3(-2.50, 1.34, 8.22), C_STEEL)
	kit.box(Vector3(0.04, 0.40, 0.72), Vector3(-2.545, 1.68, 8.22), C_BLACK_GLASS)
	kit.box(Vector3(0.05, 0.035, 0.62), Vector3(-2.50, 1.84, 8.22), C_STEEL)
	# base cabinets and marble benchtop
	kit.box(Vector3(0.62, 0.86, 2.20), Vector3(-2.89, 0.43, 9.85), C_WHITE)
	kit.box(Vector3(0.72, 0.06, 2.30), Vector3(-2.84, 0.90, 9.85), C_MARBLE)
	kit.box(Vector3(0.03, 0.55, 2.20), Vector3(-3.11, 1.20, 9.85), C_MARBLE)
	for hz: float in [9.10, 9.72, 10.20]:
		kit.box(Vector3(0.02, 0.55, 0.03), Vector3(-2.575, 0.46, hz), Color(0.62, 0.62, 0.60))
		kit.box(Vector3(0.03, 0.025, 0.24), Vector3(-2.565, 0.74, hz + 0.26), C_STEEL)
	# induction cooktop: black glass with four rings
	kit.box(Vector3(0.52, 0.02, 0.64), Vector3(-2.84, 0.94, 9.24), C_BLACK_GLASS)
	kit.cylinder(0.085, 0.012, Vector3(-2.95, 0.955, 9.09), Color(0.34, 0.35, 0.37), 14)
	kit.cylinder(0.085, 0.012, Vector3(-2.73, 0.955, 9.09), Color(0.34, 0.35, 0.37), 14)
	kit.cylinder(0.075, 0.012, Vector3(-2.95, 0.955, 9.39), Color(0.34, 0.35, 0.37), 14)
	kit.cylinder(0.075, 0.012, Vector3(-2.73, 0.955, 9.39), Color(0.34, 0.35, 0.37), 14)
	# dishwasher front
	kit.box(Vector3(0.03, 0.70, 0.58), Vector3(-2.57, 0.48, 10.55), C_STEEL)
	kit.box(Vector3(0.04, 0.035, 0.50), Vector3(-2.54, 0.80, 10.55), Color(0.80, 0.82, 0.84))
	# sink and tap
	kit.box(Vector3(0.46, 0.025, 0.52), Vector3(-2.84, 0.935, 10.04), C_STEEL)
	kit.box(Vector3(0.38, 0.02, 0.44), Vector3(-2.84, 0.948, 10.04), Color(0.40, 0.43, 0.46))
	kit.cylinder(0.025, 0.32, Vector3(-3.04, 1.08, 10.04), C_STEEL, 8)
	kit.box(Vector3(0.20, 0.035, 0.035), Vector3(-2.95, 1.24, 10.04), C_STEEL)
	# wall cabinets
	kit.box(Vector3(0.38, 0.72, 2.05), Vector3(-3.00, 1.82, 9.80), C_WHITE)
	kit.box(Vector3(0.02, 0.68, 0.03), Vector3(-2.805, 1.82, 9.80), Color(0.62, 0.62, 0.60))
	_add_box_collider(body, Vector3(0.70, 1.0, 3.45), Vector3(-2.86, 0.50, 9.55))
	# island with marble top and three stools
	kit.box(Vector3(0.90, 0.86, 2.50), Vector3(-1.00, 0.43, 9.55), Color(0.20, 0.23, 0.27))
	kit.box(Vector3(1.10, 0.07, 2.72), Vector3(-1.00, 0.905, 9.55), C_MARBLE)
	_add_box_collider(body, Vector3(1.12, 0.98, 2.76), Vector3(-1.00, 0.49, 9.55))
	for sz: float in [8.85, 9.55, 10.25]:
		kit.cylinder(0.18, 0.06, Vector3(-0.26, 0.66, sz), C_WOOD_LIGHT, 12)
		kit.cylinder(0.04, 0.62, Vector3(-0.26, 0.33, sz), C_CHARCOAL, 8)
	# fruit bowl and kettle on the island
	kit.cylinder(0.17, 0.07, Vector3(-1.00, 0.975, 8.72), C_WOOD_DARK, 12, Vector3.ZERO, 0.20)
	kit.sphere(0.05, Vector3(-1.05, 1.035, 8.68), Color(0.86, 0.55, 0.16), 8, 4)
	kit.sphere(0.05, Vector3(-0.95, 1.035, 8.74), Color(0.72, 0.18, 0.12), 8, 4)
	kit.sphere(0.05, Vector3(-0.98, 1.06, 8.64), Color(0.82, 0.76, 0.22), 8, 4)
	kit.cylinder(0.10, 0.22, Vector3(-1.00, 1.05, 10.22), C_STEEL, 10, Vector3.ZERO, 0.08)
	# hanging pendant lights over the island
	for pz: float in [8.85, 9.55, 10.25]:
		kit.cylinder(0.012, 0.62, Vector3(-1.00, 2.38, pz), C_CHARCOAL, 6)
		kit.cylinder(0.13, 0.18, Vector3(-1.00, 2.00, pz), Color(0.96, 0.86, 0.64), 10, Vector3.ZERO, 0.08)

	# ---- walk-in pantry (x 1.55 .. 3.2, z 7.4 .. 9.4) ----
	for sy: float in [0.72, 1.12, 1.52, 1.92]:
		kit.box(Vector3(0.36, 0.035, 1.55), Vector3(3.00, sy, 8.42), C_WOOD_LIGHT)
	kit.box(Vector3(0.04, 1.95, 0.05), Vector3(2.83, 0.98, 8.42), C_WOOD_LIGHT)
	var jar_cols: Array[Color] = [Color(0.82, 0.42, 0.20), Color(0.36, 0.52, 0.26), Color(0.86, 0.76, 0.40), Color(0.62, 0.24, 0.22), Color(0.90, 0.88, 0.82)]
	for si: int in range(3):
		for ji: int in range(4):
			var jc: Color = jar_cols[(si * 2 + ji) % jar_cols.size()]
			var jh: float = 0.16 + float((ji + si) % 2) * 0.06
			kit.box(Vector3(0.14, jh, 0.16), Vector3(2.98, 0.74 + float(si) * 0.40 + jh * 0.5, 7.85 + float(ji) * 0.34), jc)
	# Counter sits back from the doorway so Liam can step into the pantry.
	kit.box(Vector3(1.40, 0.86, 0.44), Vector3(2.40, 0.43, 9.16), C_WHITE)
	kit.box(Vector3(1.46, 0.06, 0.50), Vector3(2.40, 0.90, 9.15), C_MARBLE)
	_add_box_collider(body, Vector3(0.45, 2.0, 1.65), Vector3(2.98, 1.0, 8.42))
	_add_box_collider(body, Vector3(1.5, 0.95, 0.48), Vector3(2.40, 0.47, 9.16))
	kit.cylinder(0.09, 0.24, Vector3(2.05, 1.05, 9.16), Color(0.92, 0.90, 0.86), 10)
	kit.cylinder(0.07, 0.30, Vector3(2.28, 1.08, 9.16), C_WOOD_DARK, 10)
	kit.box(Vector3(0.20, 0.30, 0.16), Vector3(2.62, 1.08, 9.16), Color(0.70, 0.40, 0.24))

	# ---- dining table and six chairs (centre around x 1.55, z 10.55) ----
	kit.box(Vector3(1.15, 0.07, 1.95), Vector3(1.55, 0.76, 10.55), C_WOOD_LIGHT)
	for lx: float in [-0.48, 0.48]:
		for lz: float in [-0.86, 0.86]:
			kit.box(Vector3(0.07, 0.74, 0.07), Vector3(1.55 + lx, 0.38, 10.55 + lz), C_WOOD_DARK)
	_add_box_collider(body, Vector3(1.25, 0.8, 2.05), Vector3(1.55, 0.40, 10.55))
	for cz: float in [10.0, 10.55, 11.10]:
		for side: float in [-1.0, 1.0]:
			var cx: float = 1.55 + side * 0.86
			kit.box(Vector3(0.42, 0.06, 0.42), Vector3(cx, 0.47, cz), C_WOOD_DARK)
			kit.box(Vector3(0.06, 0.54, 0.42), Vector3(cx + side * 0.19, 0.75, cz), C_WOOD_DARK)
			for flx: float in [-0.16, 0.16]:
				for flz: float in [-0.16, 0.16]:
					kit.box(Vector3(0.04, 0.46, 0.04), Vector3(cx + flx, 0.24, cz + flz), C_CHARCOAL)
	# fruit bowl and flowers on the table
	kit.cylinder(0.16, 0.07, Vector3(1.55, 0.83, 10.55), C_WOOD_DARK, 12, Vector3.ZERO, 0.19)
	kit.cylinder(0.05, 0.18, Vector3(1.90, 0.88, 10.15), Color(0.82, 0.86, 0.90), 10)
	kit.sphere(0.09, Vector3(1.90, 1.02, 10.15), Color(0.86, 0.42, 0.50), 8, 4)
	kit.sphere(0.07, Vector3(1.98, 0.99, 10.10), Color(0.92, 0.82, 0.42), 8, 4)

	# ---- guest powder room (x 0.9 .. 3.2, z 11.8 .. 13.6) ----
	kit.box(Vector3(0.46, 0.05, 1.55), Vector3(1.55, 0.085, 12.75), Color(0.70, 0.69, 0.66))
	kit.box(Vector3(0.20, 0.42, 0.50), Vector3(3.05, 0.62, 12.15), C_WHITE)
	kit.cylinder(0.21, 0.38, Vector3(2.82, 0.21, 12.15), C_WHITE, 12)
	kit.box(Vector3(0.42, 0.05, 0.42), Vector3(2.84, 0.44, 12.15), C_WHITE)
	_add_box_collider(body, Vector3(0.6, 0.7, 0.55), Vector3(2.95, 0.35, 12.15))
	# vanity with basin and mirror on the rear wall
	# Slimmer vanity leaves a clear path in front of the toilet.
	kit.box(Vector3(0.80, 0.78, 0.34), Vector3(1.55, 0.40, 13.42), C_WOOD_LIGHT)
	kit.box(Vector3(0.86, 0.06, 0.38), Vector3(1.55, 0.82, 13.40), C_MARBLE)
	kit.cylinder(0.16, 0.10, Vector3(1.55, 0.89, 13.40), C_WHITE, 12, Vector3.ZERO, 0.19)
	kit.box(Vector3(0.035, 0.16, 0.035), Vector3(1.55, 0.98, 13.54), C_STEEL)
	kit.box(Vector3(0.05, 0.05, 0.10), Vector3(1.55, 1.05, 13.49), C_STEEL)
	kit.box(Vector3(0.76, 0.94, 0.03), Vector3(1.55, 1.55, 13.58), C_CHARCOAL)
	kit.box(Vector3(0.66, 0.84, 0.02), Vector3(1.55, 1.55, 13.56), Color(0.72, 0.82, 0.88))
	_add_box_collider(body, Vector3(0.85, 0.9, 0.42), Vector3(1.55, 0.45, 13.40))
	kit.box(Vector3(0.04, 0.05, 0.42), Vector3(1.0, 1.15, 12.95), C_STEEL)


func _ground_rear(kit: MeshKit, body: StaticBody3D) -> void:
	# ---- lock-up garage (x -3.2 .. -0.9, z 11.8 .. 17.0) ----
	kit.box(Vector3(2.30, 0.02, 5.20), Vector3(-2.05, 0.077, 14.40), Color(0.55, 0.55, 0.54))
	# roller door on the inside face of the rear wall
	kit.box(Vector3(2.16, 2.20, 0.08), Vector3(-2.05, 1.12, 16.88), Color(0.30, 0.32, 0.34))
	for i: int in range(5):
		kit.box(Vector3(2.10, 0.03, 0.03), Vector3(-2.05, 0.35 + float(i) * 0.42, 16.83), Color(0.42, 0.44, 0.46))
	for px: float in [-2.78, -2.34, -1.76, -1.32]:
		kit.box(Vector3(0.32, 0.14, 0.03), Vector3(px, 1.92, 16.835), Color(0.62, 0.76, 0.86))
	kit.box(Vector3(0.24, 0.04, 0.05), Vector3(-2.05, 0.50, 16.82), C_STEEL)
	# the family car
	# Parked back from the doorway so the front bay stays walkable.
	_garage_car(kit, -2.05, 15.05, Color(0.14, 0.24, 0.40))
	_add_box_collider(body, Vector3(1.78, 1.40, 3.50), Vector3(-2.05, 0.70, 15.05))
	# storage shelves on the left wall
	for sy: float in [0.42, 0.86, 1.30, 1.74]:
		kit.box(Vector3(0.38, 0.03, 0.78), Vector3(-3.00, sy, 12.28), C_WOOD_LIGHT)
	for uz: float in [11.90, 12.66]:
		kit.box(Vector3(0.38, 1.78, 0.03), Vector3(-3.00, 0.95, uz), C_WOOD_DARK)
	kit.box(Vector3(0.28, 0.24, 0.30), Vector3(-3.00, 0.99, 12.25), Color(0.62, 0.50, 0.36))
	kit.box(Vector3(0.28, 0.20, 0.28), Vector3(-3.00, 1.45, 12.45), Color(0.30, 0.42, 0.52))
	kit.box(Vector3(0.30, 0.18, 0.22), Vector3(-3.00, 0.56, 12.12), Color(0.72, 0.22, 0.16))
	kit.cylinder(0.10, 0.16, Vector3(-3.00, 0.56, 12.42), C_STEEL, 10)
	_add_box_collider(body, Vector3(0.42, 1.85, 0.85), Vector3(-3.00, 0.95, 12.28))
	# tool board on the garage wall
	kit.box(Vector3(0.04, 0.90, 1.40), Vector3(-3.12, 1.75, 13.40), Color(0.72, 0.58, 0.38))
	for ti: int in range(3):
		kit.box(Vector3(0.03, 0.34, 0.05), Vector3(-3.09, 1.72, 13.05 + float(ti) * 0.36), C_STEEL)
		kit.box(Vector3(0.04, 0.12, 0.06), Vector3(-3.08, 1.52, 13.05 + float(ti) * 0.36), Color(0.72, 0.22, 0.16))
	# moving boxes tucked against the wall by the garage door
	kit.box(Vector3(0.46, 0.40, 0.46), Vector3(-1.28, 0.26, 12.28), Color(0.62, 0.50, 0.36))
	kit.box(Vector3(0.40, 0.34, 0.40), Vector3(-1.30, 0.23, 12.74), Color(0.58, 0.46, 0.32))

	# ---- rear courtyard garden (z 13.6 .. 19.0, open to the sky) ----
	kit.box(Vector3(4.10, 0.05, 1.80), Vector3(1.15, 0.025, 14.50), C_PAVING)
	for jz: float in [14.10, 14.50, 14.90]:
		kit.box(Vector3(4.06, 0.012, 0.03), Vector3(1.15, 0.056, jz), Color(0.48, 0.47, 0.45))
	kit.box(Vector3(4.10, 0.05, 3.60), Vector3(1.15, 0.02, 17.20), C_LAWN)
	kit.box(Vector3(2.30, 0.05, 2.00), Vector3(-2.05, 0.02, 18.00), C_LAWN)
	for sz: float in [15.85, 16.45, 17.05, 17.65]:
		kit.box(Vector3(0.46, 0.04, 0.36), Vector3(0.15, 0.055, sz), C_PAVING)
	# fences: back, right side and the strip behind the garage
	kit.box(Vector3(6.40, 1.85, 0.10), Vector3(0.0, 0.95, 19.0), C_TIMBER)
	for rz: float in [0.55, 1.45]:
		kit.box(Vector3(6.40, 0.08, 0.04), Vector3(0.0, rz, 18.93), C_TIMBER_DARK)
	for px: float in [-3.13, -1.70, -0.30, 0.60, 1.90, 3.13]:
		kit.box(Vector3(0.14, 2.0, 0.14), Vector3(px, 1.0, 19.0), C_TIMBER_DARK)
	kit.box(Vector3(0.74, 1.78, 0.08), Vector3(0.15, 0.93, 18.92), C_TIMBER_DARK)
	for gx: float in [-0.10, 0.15, 0.40]:
		kit.box(Vector3(0.06, 1.70, 0.03), Vector3(gx, 0.93, 18.87), C_TIMBER)
	kit.box(Vector3(0.08, 0.10, 0.05), Vector3(0.48, 1.05, 18.86), C_STEEL)
	kit.box(Vector3(0.10, 1.85, 5.40), Vector3(3.20, 0.95, 16.30), C_TIMBER)
	for rz2: float in [0.60, 1.45]:
		kit.box(Vector3(0.04, 0.08, 5.40), Vector3(3.13, rz2, 16.30), C_TIMBER_DARK)
	for pz: float in [13.65, 16.30, 18.93]:
		kit.box(Vector3(0.14, 2.0, 0.14), Vector3(3.20, 1.0, pz), C_TIMBER_DARK)
	kit.box(Vector3(0.10, 1.85, 2.00), Vector3(-3.20, 0.95, 18.0), C_TIMBER)
	for rz3: float in [0.60, 1.45]:
		kit.box(Vector3(0.04, 0.08, 2.00), Vector3(-3.13, rz3, 18.0), C_TIMBER_DARK)
	_add_box_collider(body, Vector3(6.50, 2.0, 0.24), Vector3(0.0, 1.0, 19.0))
	_add_box_collider(body, Vector3(0.24, 2.0, 5.50), Vector3(3.20, 1.0, 16.30))
	_add_box_collider(body, Vector3(0.24, 2.0, 2.05), Vector3(-3.20, 1.0, 18.0))
	# garden beds, shrubs and flowers
	kit.box(Vector3(0.50, 0.12, 3.40), Vector3(2.95, 0.08, 17.30), C_SOIL)
	kit.box(Vector3(1.40, 0.12, 0.46), Vector3(-0.50, 0.08, 18.62), C_SOIL)
	for bi: int in range(5):
		var bz: float = 15.90 + float(bi) * 0.62
		kit.sphere(0.24, Vector3(2.94, 0.34, bz), C_LEAF, 8, 4)
		kit.sphere(0.16, Vector3(2.84, 0.30, bz + 0.28), C_LEAF_LIGHT, 7, 4)
		kit.sphere(0.065, Vector3(2.80, 0.47, bz + 0.10), Color(0.90, 0.52, 0.62), 6, 3)
		kit.sphere(0.06, Vector3(3.02, 0.52, bz + 0.22), Color(0.95, 0.84, 0.42), 6, 3)
	for fi: int in range(3):
		kit.sphere(0.15, Vector3(-0.95 + float(fi) * 0.42, 0.28, 18.62), C_LEAF_LIGHT, 7, 4)
		kit.sphere(0.06, Vector3(-0.90 + float(fi) * 0.42, 0.45, 18.56), Color(0.92, 0.92, 0.88), 6, 3)
	# small tree in the far corner
	kit.cylinder(0.11, 1.95, Vector3(2.50, 1.0, 17.90), C_WOOD_DARK, 8, Vector3.ZERO, 0.08)
	kit.sphere(0.58, Vector3(2.50, 2.42, 17.90), C_LEAF, 9, 5)
	kit.sphere(0.40, Vector3(2.22, 2.20, 17.70), C_LEAF_LIGHT, 8, 4)
	kit.sphere(0.38, Vector3(2.76, 2.24, 18.10), C_LEAF, 8, 4)
	kit.sphere(0.34, Vector3(2.50, 2.78, 17.86), C_LEAF_LIGHT, 8, 4)
	# outdoor table and two chairs on the paving
	kit.box(Vector3(1.05, 0.06, 0.68), Vector3(1.75, 0.74, 14.55), C_WOOD_LIGHT)
	for tx: float in [-0.40, 0.40]:
		kit.box(Vector3(0.08, 0.72, 0.56), Vector3(1.75 + tx, 0.37, 14.55), C_WOOD_DARK)
	_patio_chair(kit, 1.75, 13.98, -0.19)
	_patio_chair(kit, 1.75, 15.12, 0.19)
	_add_box_collider(body, Vector3(1.15, 0.80, 0.78), Vector3(1.75, 0.40, 14.55))
	# potted plant by the sliding door and the outdoor tap
	kit.cylinder(0.17, 0.34, Vector3(1.05, 0.23, 13.92), Color(0.62, 0.48, 0.36), 10, Vector3.ZERO, 0.20)
	kit.sphere(0.24, Vector3(1.05, 0.66, 13.92), C_LEAF, 8, 5)
	kit.sphere(0.16, Vector3(1.16, 0.84, 13.86), C_LEAF_LIGHT, 7, 4)
	kit.cylinder(0.025, 0.14, Vector3(-0.77, 0.52, 14.05), C_STEEL, 8, Vector3(0.0, 0.0, PI * 0.5))
	# rotary clothes line on the lawn
	kit.cylinder(0.035, 1.80, Vector3(1.45, 0.92, 17.25), C_STEEL, 8)
	kit.box(Vector3(0.05, 0.05, 0.90), Vector3(1.45, 1.80, 17.25), C_STEEL)
	for ly: float in [1.76, 1.64, 1.52]:
		kit.box(Vector3(1.95, 0.015, 0.015), Vector3(1.45, ly, 17.25), Color(0.86, 0.86, 0.84))
	kit.box(Vector3(0.36, 0.40, 0.02), Vector3(0.85, 1.40, 17.25), Color(0.90, 0.90, 0.92))
	kit.box(Vector3(0.30, 0.44, 0.02), Vector3(1.62, 1.29, 17.25), Color(0.56, 0.72, 0.86))


func _patio_chair(kit: MeshKit, x: float, z: float, back_dz: float) -> void:
	kit.box(Vector3(0.46, 0.06, 0.44), Vector3(x, 0.46, z), C_WOOD_LIGHT)
	kit.box(Vector3(0.46, 0.52, 0.06), Vector3(x, 0.74, z + back_dz), C_WOOD_LIGHT)
	for lx: float in [-0.18, 0.18]:
		for lz: float in [-0.17, 0.17]:
			kit.box(Vector3(0.045, 0.44, 0.045), Vector3(x + lx, 0.24, z + lz), C_CHARCOAL)


func _garage_car(kit: MeshKit, x: float, z: float, paint: Color) -> void:
	var dark: Color = Color(0.06, 0.07, 0.08)
	var glass: Color = Color(0.14, 0.20, 0.26)
	kit.box(Vector3(1.74, 0.50, 3.95), Vector3(x, 0.62, z), paint)
	kit.box(Vector3(1.72, 0.22, 0.20), Vector3(x, 0.44, z - 1.95), dark)
	kit.box(Vector3(1.72, 0.22, 0.20), Vector3(x, 0.44, z + 1.95), dark)
	kit.box(Vector3(1.56, 0.50, 2.05), Vector3(x, 1.10, z + 0.05), paint)
	kit.box(Vector3(1.60, 0.28, 1.60), Vector3(x, 1.12, z + 0.08), glass)
	kit.box(Vector3(1.46, 0.06, 1.80), Vector3(x, 1.38, z + 0.05), paint)
	kit.box(Vector3(1.58, 0.34, 0.10), Vector3(x, 1.10, z - 0.97), glass, Vector3(-0.42, 0.0, 0.0))
	kit.box(Vector3(1.58, 0.34, 0.10), Vector3(x, 1.10, z + 1.07), glass, Vector3(0.42, 0.0, 0.0))
	for mx: float in [-0.90, 0.90]:
		kit.box(Vector3(0.14, 0.10, 0.08), Vector3(x + mx, 1.02, z - 0.78), paint)
	for wx: float in [-0.80, 0.80]:
		for wz: float in [-1.28, 1.28]:
			kit.cylinder(0.33, 0.24, Vector3(x + wx, 0.33, z + wz), dark, 12, Vector3(0.0, 0.0, PI * 0.5))
			kit.cylinder(0.17, 0.26, Vector3(x + wx, 0.33, z + wz), C_STEEL, 10, Vector3(0.0, 0.0, PI * 0.5))
	for hx: float in [-0.56, 0.56]:
		kit.box(Vector3(0.36, 0.13, 0.05), Vector3(x + hx, 0.68, z - 1.98), Color(0.92, 0.94, 0.96))
		kit.box(Vector3(0.36, 0.13, 0.05), Vector3(x + hx, 0.68, z + 1.98), Color(0.72, 0.12, 0.10))
	kit.box(Vector3(0.34, 0.11, 0.03), Vector3(x, 0.47, z - 1.985), Color(0.92, 0.92, 0.88))


# ---------------------------------------------------------------------------
# Upstairs: three double bedrooms, walk-in robe, ensuite, central bathroom,
# linen store and the stairwell. Built at its own far anchor and shown only
# while home_level == 2 (the stairs are a "Y Go upstairs" interaction).
# Local x -3.2 .. 3.2, z 0 .. 14.4.
# ---------------------------------------------------------------------------

func _build_upstairs() -> void:
	var gy: float = WorldData.driving_surface_height(UPSTAIRS_ANCHOR)
	_upstairs_root = Node3D.new()
	_upstairs_root.name = "HomeUpstairs"
	add_child(_upstairs_root)
	_upstairs_root.position = Vector3(UPSTAIRS_ANCHOR.x, gy, UPSTAIRS_ANCHOR.y)
	_upstairs_root.rotation.y = 0.0

	var kit: MeshKit = MeshKit.new()
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "HomeUpstairsCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	_upstairs_root.add_child(body)

	_upstairs_shell(kit, body)
	_upstairs_stairwell_hall(kit, body)
	_upstairs_left_rooms(kit, body)
	_upstairs_right_rooms(kit, body)
	_upstairs_glow()

	kit.commit(_upstairs_root, 0.68, 0.05, true, "HomeUpstairsMesh")

	var discs: Array[Vector3] = [
		Vector3(-0.35, 0.0, 1.8), Vector3(-2.1, 0.0, 6.25), Vector3(-0.35, 0.0, 7.4),
		Vector3(-2.05, 0.0, 9.45), Vector3(-0.35, 0.0, 10.4), Vector3(-2.1, 0.0, 12.6),
		Vector3(-0.35, 0.0, 12.9), Vector3(1.75, 0.0, 1.8), Vector3(1.75, 0.0, 6.0),
		Vector3(1.75, 0.0, 9.9), Vector3(1.75, 0.0, 12.9),
	]
	_add_downlights(_upstairs_root, discs, [
		Vector3(-0.6, 2.25, 3.0), Vector3(-1.6, 2.25, 6.2), Vector3(-1.6, 2.25, 9.6),
		Vector3(-1.6, 2.25, 12.8), Vector3(1.7, 2.25, 2.2), Vector3(1.7, 2.25, 6.2),
		Vector3(1.8, 2.25, 11.2),
	], 1.4)

	_upstairs_root.visible = false


func _upstairs_shell(kit: MeshKit, body: StaticBody3D) -> void:
	kit.box(Vector3(6.4, 0.06, 14.4), Vector3(0.0, 0.03, 7.2), C_WOOD)
	for i: int in range(14):
		kit.box(Vector3(6.2, 0.012, 0.045), Vector3(0.0, 0.066, 0.55 + float(i) * 1.0), C_WOOD_DARK)
	kit.box(Vector3(6.4, 0.12, 14.4), Vector3(0.0, 2.76, 7.2), C_CEIL)
	_wall_z(kit, body, 0.0, -3.2, 3.2, [], C_WALL_UP)
	_wall_z(kit, body, 14.4, -3.2, 3.2, [], C_WALL_UP)
	_wall_x(kit, body, -3.2, 0.0, 14.4, [], C_WALL_UP)
	_wall_x(kit, body, 3.2, 0.0, 14.4, [], C_WALL_UP)
	# windows
	_window_on_z(kit, 0.09, -2.45, 1.85, 1.00, 1.10, 1.0, C_CHARCOAL, C_SKY)
	_window_on_z(kit, 0.09, -0.35, 1.65, 0.70, 1.50, 1.0, C_CHARCOAL, C_SKY)
	_window_on_x(kit, 3.12, 4.45, 1.65, 0.90, 1.30, -1.0, C_CHARCOAL, C_SKY)
	_window_on_x(kit, -3.12, 6.45, 1.85, 0.90, 0.85, 1.0, C_CHARCOAL, C_SKY)
	_window_on_x(kit, -3.12, 9.10, 1.88, 0.70, 0.75, 1.0, C_CHARCOAL, Color(0.80, 0.86, 0.90))
	_window_on_x(kit, -3.12, 12.65, 1.80, 1.00, 0.95, 1.0, C_CHARCOAL, C_SKY)
	# inner walls: hall runs front to back at x -1.0 .. 0.3
	_wall_x(kit, body, -1.0, 0.0, 14.4, [Vector2(3.55, 4.45), Vector2(4.95, 5.85), Vector2(8.55, 9.35), Vector2(11.35, 12.25)], C_WALL_UP)
	_wall_x(kit, body, 0.3, 0.0, 14.4, [Vector2(4.15, 5.05), Vector2(12.0, 12.9)], C_WALL_UP)
	_wall_z(kit, body, 4.6, -3.2, -1.0, [], C_WALL_UP)    # stairwell / bedroom 2
	_wall_z(kit, body, 7.9, -3.2, -1.0, [], C_WALL_UP)    # bedroom 2 / bathroom
	_wall_z(kit, body, 11.0, -3.2, -1.0, [], C_WALL_UP)   # bathroom / Zara's room
	_wall_z(kit, body, 3.6, 0.3, 3.2, [Vector2(0.55, 1.40)], C_WALL_UP)   # main / walk-in robe
	_wall_z(kit, body, 8.4, 0.3, 3.2, [Vector2(0.55, 1.40)], C_WALL_UP)   # main / ensuite
	_wall_z(kit, body, 11.4, 0.3, 3.2, [], C_WALL_UP)     # ensuite / linen store


func _upstairs_stairwell_hall(kit: MeshKit, body: StaticBody3D) -> void:
	# stairwell (x -3.2 .. -1.0, z 0 .. 4.6): flight down towards -z
	for k: int in range(12):
		var top_y: float = -0.2 * float(k)
		var sz: float = 4.12 - float(k) * 0.26
		kit.box(Vector3(1.40, 0.20, 0.26), Vector3(-2.30, top_y - 0.10, sz), C_WOOD)
		kit.box(Vector3(1.46, 0.028, 0.28), Vector3(-2.30, top_y, sz), C_WOOD_LIGHT)
	# dark lower hall so the stairs read as going down a level
	kit.box(Vector3(1.90, 0.08, 1.10), Vector3(-2.25, -2.30, 0.52), Color(0.20, 0.19, 0.18))
	kit.box(Vector3(1.90, 2.10, 1.10), Vector3(-2.25, -1.20, 0.52), Color(0.13, 0.12, 0.12))
	# handrail on the left wall
	kit.box(Vector3(0.05, 0.06, 3.62), Vector3(-3.11, -0.20, 2.69), C_WOOD_DARK, Vector3(-0.656, 0.0, 0.0))
	# picture at the top of the stairs
	kit.box(Vector3(0.03, 0.60, 0.80), Vector3(-3.12, 1.45, 2.60), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.48, 0.68), Vector3(-3.11, 1.45, 2.60), Color(0.62, 0.54, 0.44))
	# half gate across the stair doorway, closed so Liam uses the Y prompt
	kit.box(Vector3(0.06, 0.92, 0.86), Vector3(-1.0, 0.52, 4.00), C_TIMBER)
	kit.box(Vector3(0.10, 0.06, 0.92), Vector3(-1.0, 1.00, 4.00), C_TIMBER_DARK)
	for gz: float in [3.57, 4.43]:
		kit.box(Vector3(0.09, 1.04, 0.09), Vector3(-1.0, 0.52, gz), C_TIMBER_DARK)
	_add_box_collider(body, Vector3(0.14, 1.05, 0.92), Vector3(-1.0, 0.52, 4.00))

	# hall runner and pictures
	kit.box(Vector3(0.85, 0.02, 8.00), Vector3(-0.35, 0.078, 8.90), Color(0.36, 0.24, 0.22))
	kit.box(Vector3(0.63, 0.012, 7.70), Vector3(-0.35, 0.086, 8.90), Color(0.56, 0.40, 0.32))
	kit.box(Vector3(0.03, 0.50, 0.66), Vector3(0.20, 1.65, 6.90), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.38, 0.54), Vector3(0.19, 1.65, 6.90), Color(0.70, 0.62, 0.46))
	kit.box(Vector3(0.03, 0.56, 0.72), Vector3(0.20, 1.62, 10.20), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.44, 0.60), Vector3(0.19, 1.62, 10.20), Color(0.44, 0.56, 0.62))
	kit.box(Vector3(0.03, 0.56, 0.72), Vector3(-0.90, 1.64, 7.20), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.44, 0.60), Vector3(-0.89, 1.64, 7.20), Color(0.62, 0.50, 0.38))
	kit.box(Vector3(0.03, 0.44, 0.58), Vector3(-0.90, 1.60, 10.10), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.34, 0.46), Vector3(-0.89, 1.60, 10.10), Color(0.50, 0.58, 0.50))
	# ceiling hatch
	kit.box(Vector3(0.55, 0.03, 0.65), Vector3(-0.35, 2.685, 13.30), C_TRIM)


func _upstairs_left_rooms(kit: MeshKit, body: StaticBody3D) -> void:
	# ---- bedroom 2 (x -3.2 .. -1.0, z 4.6 .. 7.9): double bed and built-in robe ----
	kit.box(Vector3(1.50, 0.02, 1.50), Vector3(-2.15, 0.08, 6.35), Color(0.42, 0.44, 0.50))
	kit.box(Vector3(1.94, 0.30, 1.25), Vector3(-2.20, 0.24, 6.55), C_WOOD_DARK)
	kit.box(Vector3(1.86, 0.20, 1.18), Vector3(-2.20, 0.48, 6.55), C_WHITE)
	kit.box(Vector3(1.20, 0.08, 1.26), Vector3(-1.85, 0.58, 6.55), Color(0.30, 0.42, 0.55))
	kit.box(Vector3(0.14, 0.07, 1.28), Vector3(-2.50, 0.60, 6.55), Color(0.86, 0.88, 0.92))
	kit.box(Vector3(0.34, 0.13, 0.62), Vector3(-3.00, 0.645, 6.55), C_WHITE)
	kit.box(Vector3(0.10, 0.95, 1.45), Vector3(-3.13, 0.62, 6.55), C_WOOD_DARK)
	_add_box_collider(body, Vector3(1.96, 0.75, 1.22), Vector3(-2.20, 0.37, 6.66))
	# bedside table and lamp
	kit.box(Vector3(0.40, 0.46, 0.40), Vector3(-2.94, 0.29, 5.62), C_WOOD_DARK)
	kit.box(Vector3(0.03, 0.025, 0.16), Vector3(-2.73, 0.36, 5.62), C_STEEL)
	kit.cylinder(0.05, 0.20, Vector3(-2.94, 0.62, 5.62), C_CHARCOAL, 8)
	kit.cylinder(0.11, 0.16, Vector3(-2.94, 0.80, 5.62), Color(0.96, 0.88, 0.70), 10, Vector3.ZERO, 0.08)
	# built-in robe with sliding doors
	kit.box(Vector3(1.85, 2.30, 0.60), Vector3(-2.18, 1.16, 7.60), C_WHITE)
	kit.box(Vector3(0.02, 2.12, 0.92), Vector3(-2.72, 1.16, 7.29), C_WOOD_LIGHT)
	kit.box(Vector3(0.02, 2.12, 0.92), Vector3(-1.63, 1.16, 7.29), C_WOOD_LIGHT)
	kit.box(Vector3(0.03, 0.30, 0.025), Vector3(-2.28, 1.20, 7.27), C_STEEL)
	kit.box(Vector3(0.03, 0.30, 0.025), Vector3(-2.07, 1.20, 7.27), C_STEEL)
	_add_box_collider(body, Vector3(1.90, 2.30, 0.56), Vector3(-2.18, 1.15, 7.64))
	# poster on the hall wall
	kit.box(Vector3(0.03, 0.66, 0.48), Vector3(-1.095, 1.66, 6.95), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.56, 0.38), Vector3(-1.085, 1.66, 6.95), Color(0.55, 0.34, 0.52))

	# ---- central bathroom (x -3.2 .. -1.0, z 7.9 .. 11.0): bath, shower over, vanity ----
	kit.box(Vector3(2.05, 0.02, 2.95), Vector3(-2.10, 0.075, 9.45), Color(0.74, 0.76, 0.78))
	# bath along the left wall
	kit.box(Vector3(0.78, 0.56, 1.75), Vector3(-2.78, 0.36, 9.20), C_WHITE)
	kit.box(Vector3(0.86, 0.05, 1.83), Vector3(-2.78, 0.645, 9.20), C_WHITE)
	kit.box(Vector3(0.62, 0.03, 1.55), Vector3(-2.78, 0.665, 9.20), Color(0.56, 0.72, 0.80))
	kit.box(Vector3(0.03, 0.54, 1.75), Vector3(-2.385, 0.36, 9.20), Color(0.86, 0.87, 0.88))
	_add_box_collider(body, Vector3(0.86, 0.72, 1.85), Vector3(-2.78, 0.36, 9.20))
	# glass shower screen, riser rail and shower head over the bath
	kit.box(Vector3(0.03, 1.30, 0.85), Vector3(-2.40, 1.25, 8.78), Color(0.72, 0.84, 0.90))
	kit.box(Vector3(0.05, 0.04, 0.87), Vector3(-2.40, 1.91, 8.78), C_STEEL)
	kit.box(Vector3(0.05, 1.30, 0.04), Vector3(-2.40, 1.25, 8.355), C_STEEL)
	kit.cylinder(0.020, 0.85, Vector3(-3.08, 1.55, 9.00), C_STEEL, 8)
	kit.box(Vector3(0.26, 0.035, 0.035), Vector3(-2.97, 1.98, 9.00), C_STEEL)
	kit.cylinder(0.10, 0.03, Vector3(-2.84, 1.96, 9.00), C_STEEL, 10, Vector3.ZERO, 0.11)
	kit.box(Vector3(0.08, 0.10, 0.26), Vector3(-3.08, 0.95, 9.00), C_STEEL)
	# vanity, basin and mirror on the rear wall
	kit.box(Vector3(1.30, 0.78, 0.50), Vector3(-2.05, 0.42, 10.67), C_WOOD_LIGHT)
	kit.box(Vector3(1.36, 0.06, 0.54), Vector3(-2.05, 0.84, 10.65), C_MARBLE)
	kit.cylinder(0.17, 0.10, Vector3(-2.05, 0.91, 10.65), C_WHITE, 12, Vector3.ZERO, 0.20)
	kit.box(Vector3(0.04, 0.16, 0.04), Vector3(-2.05, 1.00, 10.86), C_STEEL)
	kit.box(Vector3(0.035, 0.035, 0.10), Vector3(-2.05, 1.07, 10.80), C_STEEL)
	kit.box(Vector3(0.82, 0.90, 0.03), Vector3(-2.05, 1.62, 10.90), C_CHARCOAL)
	kit.box(Vector3(0.72, 0.80, 0.02), Vector3(-2.05, 1.62, 10.88), Color(0.74, 0.84, 0.90))
	_add_box_collider(body, Vector3(1.34, 0.90, 0.56), Vector3(-2.05, 0.45, 10.64))
	# toilet by the door wall
	kit.box(Vector3(0.46, 0.44, 0.20), Vector3(-1.38, 0.64, 8.02), C_WHITE)
	kit.cylinder(0.20, 0.38, Vector3(-1.38, 0.22, 8.30), C_WHITE, 12)
	kit.box(Vector3(0.42, 0.05, 0.44), Vector3(-1.38, 0.45, 8.31), C_WHITE)
	_add_box_collider(body, Vector3(0.50, 0.70, 0.62), Vector3(-1.38, 0.35, 8.24))
	# towel rail and bath mat
	kit.box(Vector3(0.04, 0.04, 0.55), Vector3(-1.06, 1.22, 9.95), C_STEEL)
	kit.box(Vector3(0.06, 0.42, 0.36), Vector3(-1.05, 1.02, 9.95), Color(0.80, 0.86, 0.90))
	kit.box(Vector3(0.55, 0.02, 0.80), Vector3(-2.00, 0.085, 9.55), Color(0.38, 0.50, 0.56))

	# ---- Zara's bedroom (x -3.2 .. -1.0, z 11.0 .. 14.4) ----
	kit.box(Vector3(1.45, 0.02, 1.30), Vector3(-2.20, 0.08, 12.90), Color(0.50, 0.42, 0.56))
	kit.box(Vector3(1.94, 0.30, 1.15), Vector3(-2.20, 0.24, 12.85), C_WOOD_DARK)
	kit.box(Vector3(1.86, 0.20, 1.08), Vector3(-2.20, 0.48, 12.85), C_WHITE)
	kit.box(Vector3(1.22, 0.08, 1.15), Vector3(-1.84, 0.58, 12.85), Color(0.18, 0.50, 0.52))
	kit.box(Vector3(0.14, 0.07, 1.17), Vector3(-2.50, 0.60, 12.85), Color(0.90, 0.86, 0.78))
	kit.box(Vector3(0.34, 0.13, 0.50), Vector3(-3.00, 0.645, 12.62), C_WHITE)
	kit.box(Vector3(0.34, 0.13, 0.50), Vector3(-3.00, 0.645, 13.08), C_WHITE)
	kit.box(Vector3(0.10, 0.95, 1.35), Vector3(-3.13, 0.62, 12.85), C_WOOD_LIGHT)
	_add_box_collider(body, Vector3(1.96, 0.75, 1.20), Vector3(-2.20, 0.37, 12.85))
	# bedside table and lamp
	kit.box(Vector3(0.38, 0.44, 0.38), Vector3(-2.94, 0.28, 13.62), C_WOOD_LIGHT)
	kit.cylinder(0.05, 0.18, Vector3(-2.94, 0.60, 13.62), C_CHARCOAL, 8)
	kit.cylinder(0.11, 0.15, Vector3(-2.94, 0.77, 13.62), Color(0.96, 0.88, 0.70), 10, Vector3.ZERO, 0.08)
	# desk with laptop, lamp and books on the rear wall
	kit.box(Vector3(1.55, 0.05, 0.58), Vector3(-2.02, 0.74, 14.05), C_WHITE)
	kit.box(Vector3(0.05, 0.72, 0.52), Vector3(-2.76, 0.37, 14.05), C_CHARCOAL)
	kit.box(Vector3(0.42, 0.54, 0.50), Vector3(-1.43, 0.44, 14.06), C_WHITE)
	kit.box(Vector3(0.34, 0.025, 0.03), Vector3(-1.43, 0.60, 13.80), C_STEEL)
	kit.box(Vector3(0.34, 0.025, 0.03), Vector3(-1.43, 0.42, 13.80), C_STEEL)
	kit.box(Vector3(0.36, 0.02, 0.26), Vector3(-2.05, 0.775, 13.98), C_STEEL)
	kit.box(Vector3(0.36, 0.24, 0.02), Vector3(-2.05, 0.89, 14.11), Color(0.10, 0.11, 0.14))
	kit.box(Vector3(0.32, 0.20, 0.012), Vector3(-2.05, 0.89, 14.095), Color(0.44, 0.62, 0.82))
	kit.cylinder(0.07, 0.02, Vector3(-2.64, 0.775, 14.15), C_CHARCOAL, 10)
	kit.cylinder(0.015, 0.26, Vector3(-2.64, 0.90, 14.15), C_CHARCOAL, 6, Vector3(0.0, 0.0, 0.20))
	kit.cylinder(0.085, 0.12, Vector3(-2.59, 1.04, 14.15), Color(0.92, 0.74, 0.84), 10, Vector3.ZERO, 0.05)
	kit.box(Vector3(0.22, 0.06, 0.30), Vector3(-1.44, 0.80, 14.08), Color(0.66, 0.34, 0.50))
	kit.cylinder(0.045, 0.11, Vector3(-1.64, 0.82, 14.20), Color(0.30, 0.50, 0.56), 8)
	_add_box_collider(body, Vector3(1.60, 0.80, 0.62), Vector3(-2.02, 0.40, 14.05))
	# desk chair
	kit.box(Vector3(0.46, 0.07, 0.46), Vector3(-2.00, 0.46, 13.70), Color(0.84, 0.74, 0.78))
	kit.box(Vector3(0.44, 0.44, 0.06), Vector3(-2.00, 0.78, 13.48), Color(0.84, 0.74, 0.78))
	for clx: float in [-0.18, 0.18]:
		for clz: float in [-0.18, 0.18]:
			kit.box(Vector3(0.035, 0.44, 0.035), Vector3(-2.00 + clx, 0.22, 13.70 + clz), C_WOOD_LIGHT)
	# built-in robe on the front wall
	kit.box(Vector3(1.05, 2.30, 0.55), Vector3(-2.52, 1.16, 11.36), C_WHITE)
	kit.box(Vector3(0.50, 2.12, 0.02), Vector3(-2.78, 1.16, 11.65), C_WOOD_LIGHT)
	kit.box(Vector3(0.50, 2.12, 0.02), Vector3(-2.26, 1.16, 11.65), C_WOOD_LIGHT)
	kit.box(Vector3(0.025, 0.28, 0.03), Vector3(-2.57, 1.20, 11.67), C_STEEL)
	kit.box(Vector3(0.025, 0.28, 0.03), Vector3(-2.47, 1.20, 11.67), C_STEEL)
	_add_box_collider(body, Vector3(0.96, 2.30, 0.58), Vector3(-2.60, 1.15, 11.36))
	# beanbag and posters
	kit.sphere(0.36, Vector3(-1.42, 0.36, 11.55), Color(0.72, 0.36, 0.44), 10, 5)
	kit.box(Vector3(0.03, 0.72, 0.52), Vector3(-1.095, 1.66, 13.15), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.62, 0.42), Vector3(-1.085, 1.66, 13.15), Color(0.32, 0.56, 0.62))
	kit.box(Vector3(0.03, 0.52, 0.40), Vector3(-1.095, 1.72, 13.75), C_CHARCOAL)
	kit.box(Vector3(0.035, 0.42, 0.30), Vector3(-1.085, 1.72, 13.75), Color(0.84, 0.62, 0.36))


func _upstairs_right_rooms(kit: MeshKit, body: StaticBody3D) -> void:
	# ---- walk-in robe (x 0.3 .. 3.2, z 0 .. 3.6) ----
	kit.box(Vector3(1.20, 0.02, 2.60), Vector3(1.75, 0.08, 1.85), Color(0.52, 0.48, 0.44))
	kit.box(Vector3(1.00, 0.90, 0.45), Vector3(1.05, 0.50, 0.33), C_WHITE)
	for dy: float in [0.30, 0.50, 0.70]:
		kit.box(Vector3(0.86, 0.025, 0.02), Vector3(1.05, dy, 0.56), Color(0.64, 0.64, 0.62))
		kit.box(Vector3(0.22, 0.025, 0.03), Vector3(1.05, dy + 0.05, 0.57), C_STEEL)
	kit.box(Vector3(1.10, 0.04, 0.36), Vector3(1.05, 1.90, 0.28), C_WHITE)
	kit.box(Vector3(0.34, 0.22, 0.28), Vector3(0.72, 2.03, 0.28), Color(0.62, 0.54, 0.44))
	kit.box(Vector3(0.34, 0.22, 0.28), Vector3(1.15, 2.03, 0.28), Color(0.50, 0.52, 0.56))
	_add_box_collider(body, Vector3(1.05, 0.95, 0.50), Vector3(1.05, 0.47, 0.32))
	# hanging rail, clothes and top shelf along the right wall
	kit.box(Vector3(0.40, 0.04, 3.10), Vector3(2.97, 1.95, 1.80), C_WHITE)
	kit.cylinder(0.018, 3.00, Vector3(2.97, 1.72, 1.80), C_STEEL, 8, Vector3(PI * 0.5, 0.0, 0.0))
	var clothes: Array[Color] = [Color(0.88, 0.86, 0.82), Color(0.16, 0.22, 0.34), Color(0.78, 0.58, 0.58), Color(0.36, 0.42, 0.28), Color(0.84, 0.78, 0.66), Color(0.16, 0.17, 0.19)]
	for ci: int in range(6):
		kit.box(Vector3(0.34, 0.86, 0.08), Vector3(2.95, 1.27, 0.55 + float(ci) * 0.44), clothes[ci])
	for bi: int in range(3):
		kit.box(Vector3(0.34, 0.24, 0.46), Vector3(2.97, 2.09, 0.70 + float(bi) * 0.92), Color(0.58, 0.50, 0.40) if bi % 2 == 0 else Color(0.46, 0.48, 0.52))
	_add_box_collider(body, Vector3(0.45, 2.0, 3.15), Vector3(2.97, 1.0, 1.80))
	# ottoman and full-length mirror
	kit.cylinder(0.24, 0.36, Vector3(1.65, 0.25, 2.65), Color(0.60, 0.48, 0.40), 12)
	kit.cylinder(0.235, 0.08, Vector3(1.65, 0.47, 2.65), Color(0.74, 0.62, 0.50), 12)
	kit.box(Vector3(0.03, 1.70, 0.62), Vector3(0.40, 1.02, 1.35), C_CHARCOAL)
	kit.box(Vector3(0.035, 1.60, 0.52), Vector3(0.39, 1.02, 1.35), Color(0.76, 0.84, 0.90))

	# ---- main bedroom (x 0.3 .. 3.2, z 3.6 .. 8.4) ----
	kit.box(Vector3(2.00, 0.02, 2.00), Vector3(1.75, 0.08, 6.00), Color(0.70, 0.66, 0.58))
	kit.box(Vector3(1.70, 0.012, 1.70), Vector3(1.75, 0.088, 6.00), Color(0.60, 0.54, 0.46))
	# queen bed, head against the right wall, leaving a clear walkway on the left
	kit.box(Vector3(1.90, 0.32, 1.72), Vector3(2.17, 0.25, 6.00), C_WOOD_DARK)
	kit.box(Vector3(1.82, 0.24, 1.62), Vector3(2.17, 0.52, 6.00), C_WHITE)
	kit.box(Vector3(1.25, 0.09, 1.72), Vector3(1.92, 0.64, 6.00), Color(0.26, 0.34, 0.46))
	kit.box(Vector3(0.16, 0.08, 1.74), Vector3(2.52, 0.65, 6.00), C_WHITE)
	kit.box(Vector3(0.40, 0.15, 0.62), Vector3(2.94, 0.70, 5.56), C_WHITE)
	kit.box(Vector3(0.40, 0.15, 0.62), Vector3(2.94, 0.70, 6.44), C_WHITE)
	kit.box(Vector3(0.18, 0.34, 0.50), Vector3(2.72, 0.82, 6.00), Color(0.80, 0.74, 0.62))
	kit.box(Vector3(0.10, 1.20, 1.94), Vector3(3.13, 0.68, 6.00), C_WOOD_LIGHT)
	_add_box_collider(body, Vector3(1.86, 0.80, 1.78), Vector3(2.25, 0.40, 6.00))
	# bedside tables and lamps
	for nz: float in [4.90, 7.10]:
		kit.box(Vector3(0.42, 0.46, 0.42), Vector3(2.94, 0.29, nz), C_WOOD_DARK)
		kit.box(Vector3(0.03, 0.025, 0.16), Vector3(2.72, 0.36, nz), C_STEEL)
		kit.cylinder(0.05, 0.22, Vector3(2.94, 0.65, nz), C_CHARCOAL, 8)
		kit.cylinder(0.12, 0.16, Vector3(2.94, 0.84, nz), Color(0.96, 0.88, 0.70), 10, Vector3.ZERO, 0.08)
	# dresser and mirror on the rear wall, right of the ensuite door
	kit.box(Vector3(1.50, 0.85, 0.45), Vector3(2.32, 0.48, 8.10), C_WOOD_LIGHT)
	for dy2: float in [0.30, 0.52, 0.74]:
		kit.box(Vector3(1.36, 0.025, 0.02), Vector3(2.32, dy2, 7.87), Color(0.54, 0.40, 0.26))
		kit.box(Vector3(0.20, 0.03, 0.03), Vector3(2.32, dy2 + 0.05, 7.86), C_STEEL)
	kit.box(Vector3(1.00, 0.90, 0.03), Vector3(2.32, 1.66, 8.32), C_CHARCOAL)
	kit.box(Vector3(0.90, 0.80, 0.02), Vector3(2.32, 1.66, 8.30), Color(0.76, 0.84, 0.90))
	_add_box_collider(body, Vector3(1.54, 0.90, 0.50), Vector3(2.32, 0.45, 8.08))
	# armchair by the window
	kit.box(Vector3(0.80, 0.42, 0.80), Vector3(2.72, 0.30, 4.25), C_SOFA_LIGHT)
	kit.box(Vector3(0.22, 0.62, 0.80), Vector3(3.02, 0.64, 4.25), C_SOFA_LIGHT)
	kit.box(Vector3(0.80, 0.26, 0.20), Vector3(2.72, 0.62, 3.95), C_SOFA_LIGHT)
	kit.box(Vector3(0.80, 0.26, 0.20), Vector3(2.72, 0.62, 4.55), C_SOFA_LIGHT)
	_add_box_collider(body, Vector3(0.86, 0.80, 0.86), Vector3(2.70, 0.40, 4.25))

	# ---- ensuite (x 0.3 .. 3.2, z 8.4 .. 11.4) ----
	kit.box(Vector3(2.75, 0.02, 2.85), Vector3(1.75, 0.075, 9.90), Color(0.72, 0.74, 0.76))
	# shower in the far corner
	kit.box(Vector3(1.05, 0.07, 1.30), Vector3(2.58, 0.095, 9.12), C_WHITE)
	kit.box(Vector3(0.12, 0.01, 0.12), Vector3(2.58, 0.135, 9.12), Color(0.50, 0.52, 0.54))
	kit.box(Vector3(0.03, 1.95, 1.30), Vector3(2.05, 1.05, 9.12), Color(0.70, 0.82, 0.88))
	kit.box(Vector3(1.05, 1.95, 0.03), Vector3(2.58, 1.05, 9.85), Color(0.70, 0.82, 0.88))
	kit.box(Vector3(0.05, 0.04, 1.32), Vector3(2.05, 2.04, 9.12), C_STEEL)
	kit.box(Vector3(1.07, 0.04, 0.05), Vector3(2.58, 2.04, 9.85), C_STEEL)
	_add_box_collider(body, Vector3(0.07, 2.0, 1.32), Vector3(2.05, 1.0, 9.12))
	_add_box_collider(body, Vector3(1.07, 2.0, 0.07), Vector3(2.58, 1.0, 9.85))
	kit.box(Vector3(0.03, 0.03, 0.22), Vector3(3.08, 2.05, 9.12), C_STEEL)
	kit.cylinder(0.11, 0.03, Vector3(2.96, 2.03, 9.12), C_STEEL, 10, Vector3.ZERO, 0.12)
	kit.box(Vector3(0.05, 0.08, 0.26), Vector3(3.10, 1.05, 9.12), C_STEEL)
	# toilet beside the door
	kit.box(Vector3(0.44, 0.44, 0.20), Vector3(1.72, 0.64, 8.60), C_WHITE)
	kit.cylinder(0.20, 0.38, Vector3(1.72, 0.22, 8.88), C_WHITE, 12)
	kit.box(Vector3(0.42, 0.05, 0.44), Vector3(1.72, 0.45, 8.89), C_WHITE)
	_add_box_collider(body, Vector3(0.48, 0.70, 0.62), Vector3(1.72, 0.35, 8.84))
	# vanity, basin and mirror on the rear wall
	kit.box(Vector3(1.50, 0.78, 0.50), Vector3(1.25, 0.42, 11.05), C_WOOD_LIGHT)
	kit.box(Vector3(1.56, 0.06, 0.54), Vector3(1.25, 0.84, 11.03), C_MARBLE)
	kit.cylinder(0.17, 0.10, Vector3(1.25, 0.91, 11.03), C_WHITE, 12, Vector3.ZERO, 0.20)
	kit.box(Vector3(0.04, 0.16, 0.04), Vector3(1.25, 1.00, 11.26), C_STEEL)
	kit.box(Vector3(0.035, 0.035, 0.10), Vector3(1.25, 1.07, 11.20), C_STEEL)
	kit.box(Vector3(0.86, 0.90, 0.03), Vector3(1.25, 1.62, 11.30), C_CHARCOAL)
	kit.box(Vector3(0.76, 0.80, 0.02), Vector3(1.25, 1.62, 11.28), Color(0.76, 0.86, 0.92))
	_add_box_collider(body, Vector3(1.54, 0.90, 0.56), Vector3(1.25, 0.45, 11.02))
	kit.box(Vector3(0.04, 0.04, 0.55), Vector3(0.42, 1.25, 10.30), C_STEEL)
	kit.box(Vector3(0.06, 0.42, 0.36), Vector3(0.43, 1.05, 10.30), Color(0.84, 0.88, 0.92))
	kit.box(Vector3(0.60, 0.02, 0.90), Vector3(0.95, 0.085, 9.40), Color(0.60, 0.66, 0.70))

	# ---- linen store (x 0.3 .. 3.2, z 11.4 .. 14.4) ----
	kit.box(Vector3(2.70, 2.20, 0.58), Vector3(1.78, 1.16, 14.06), C_WHITE)
	for dx: float in [1.10, 1.78, 2.46]:
		kit.box(Vector3(0.02, 2.05, 0.03), Vector3(dx, 1.16, 13.76), Color(0.64, 0.64, 0.62))
	for hx: float in [1.03, 1.17, 1.71, 1.85, 2.39, 2.53]:
		kit.box(Vector3(0.03, 0.20, 0.025), Vector3(hx, 1.25, 13.75), C_STEEL)
	_add_box_collider(body, Vector3(2.74, 2.20, 0.62), Vector3(1.78, 1.10, 14.06))
	for sy: float in [0.80, 1.20, 1.60, 2.00]:
		kit.box(Vector3(0.34, 0.03, 1.60), Vector3(2.98, sy, 12.45), C_WOOD_LIGHT)
	kit.box(Vector3(0.28, 0.10, 0.40), Vector3(2.98, 0.865, 11.85), C_WHITE)
	kit.box(Vector3(0.28, 0.10, 0.40), Vector3(2.98, 1.265, 12.50), Color(0.56, 0.70, 0.84))
	kit.box(Vector3(0.28, 0.10, 0.40), Vector3(2.98, 1.665, 13.05), Color(0.86, 0.72, 0.76))
	kit.box(Vector3(0.28, 0.26, 0.40), Vector3(2.98, 2.145, 11.95), Color(0.62, 0.56, 0.46))
	_add_box_collider(body, Vector3(0.38, 2.05, 1.65), Vector3(2.98, 1.0, 12.45))
	# ironing board and suitcase
	kit.box(Vector3(0.36, 1.40, 0.05), Vector3(0.85, 0.74, 11.55), Color(0.82, 0.84, 0.88))
	kit.box(Vector3(0.22, 0.10, 0.10), Vector3(0.92, 1.48, 11.60), C_CHARCOAL)
	kit.box(Vector3(0.44, 0.66, 0.26), Vector3(1.20, 0.39, 13.45), Color(0.26, 0.42, 0.50))
	kit.box(Vector3(0.16, 0.06, 0.06), Vector3(1.20, 0.75, 13.44), C_CHARCOAL)


func _upstairs_glow() -> void:
	# Zara's warm fairy lights along the wall above her robe.
	for i: int in range(7):
		var x: float = -3.00 + float(i) * 0.28
		var y: float = 2.10 if i % 2 == 0 else 2.02
		_add_glow(_upstairs_root, Vector3(0.05, 0.05, 0.03), Vector3(x, y, 11.10), Color(1.0, 0.82, 0.58), 2.6)


# ---------------------------------------------------------------------------
# Family: Mum (Leah), Dad (Mark) and sister (Zara)
# ---------------------------------------------------------------------------

func _build_family() -> void:
	_family.clear()
	_add_family_member("Leah", "Mum", 1, _interior_root, Vector3(0.20, 0.06, 8.70), Vector3(-0.90, 0.0, 8.55),
		Color(0.62, 0.24, 0.28), Color(0.22, 0.24, 0.30), Color(0.86, 0.66, 0.54), Color(0.34, 0.21, 0.12), 0, 16, [
			"Hey love! You're home. I'm just getting dinner ready.",
			"Your dad is in the lounge by the fire if you want him.",
			"Zara's upstairs in her room. Go and say hi.",
			"And don't forget your washing in the laundry!",
		])
	_add_family_member("Mark", "Dad", 1, _interior_root, Vector3(2.30, 0.06, 1.72), Vector3(0.95, 0.0, 2.95),
		Color(0.18, 0.26, 0.40), Color(0.36, 0.32, 0.24), Color(0.80, 0.60, 0.46), Color(0.20, 0.16, 0.12), 0, 7, [
			"G'day champ. Good to see you back in one piece.",
			"The car's in the garage if you need it. Park it tidy.",
			"Mum's cooking in the kitchen, and Zara's upstairs.",
			"Reckon we could nip out for a GYG feed later?",
		])
	_add_family_member("Zara", "Sister", 2, _upstairs_root, Vector3(-1.42, 0.06, 12.05), Vector3(-1.05, 0.0, 11.95),
		Color(0.80, 0.56, 0.24), Color(0.26, 0.34, 0.50), Color(0.88, 0.70, 0.58), Color(0.50, 0.36, 0.18), 0, 31, [
			"Oh hey! You're finally back.",
			"Mum said dinner's nearly ready, so don't go far.",
			"Are you heading to Bay Street later? Take me with you!",
			"Dad's been watching telly all afternoon, ha.",
		])


## target is in the parent's local space; the ped turns to face it.
func _add_family_member(display_name: String, role: String, level: int, parent: Node3D, local: Vector3, target: Vector3,
		jacket: Color, pants: Color, skin: Color, hair: Color, style: int, look_seed: int, lines: Array[String]) -> void:
	var ped: PedMesh = PedMesh.new()
	ped.name = "Family" + display_name
	parent.add_child(ped)
	ped.position = local
	ped.rotation.y = _yaw_from_dir(Vector2(target.x - local.x, target.z - local.z))
	ped.setup(jacket, pants, skin, hair, false, style, look_seed)
	_family.append({
		"name": display_name, "role": role, "level": level, "ped": ped, "parent": parent,
		"local": local, "lines": lines, "talking": false,
	})


func _refresh_visible() -> void:
	if _interior_root != null:
		_interior_root.visible = at_home and home_level == 1
	if _upstairs_root != null:
		_upstairs_root.visible = at_home and home_level == 2


func _process(delta: float) -> void:
	if _interior_root != null and _interior_root.visible != (at_home and home_level == 1):
		_refresh_visible()
	if not at_home:
		return
	for fam: Dictionary in _family:
		if int(fam["level"]) == home_level:
			var ped: PedMesh = fam["ped"] as PedMesh
			ped.animate(delta, 0.0, false, 0.0, false, false, false)


func family_count() -> int:
	return _family.size()


func family_level(index: int) -> int:
	if index < 0 or index >= _family.size():
		return 0
	return int(_family[index]["level"])


func family_world_pos(index: int) -> Vector3:
	if index < 0 or index >= _family.size():
		return Vector3.ZERO
	var fam: Dictionary = _family[index]
	return (fam["parent"] as Node3D).to_global(fam["local"] as Vector3)


func family_name(index: int) -> String:
	if index < 0 or index >= _family.size():
		return ""
	return str(_family[index]["name"])


func family_role(index: int) -> String:
	if index < 0 or index >= _family.size():
		return ""
	return str(_family[index]["role"])


func family_speaker(index: int) -> String:
	if index < 0 or index >= _family.size():
		return ""
	return "%s (%s)" % [str(_family[index]["name"]), str(_family[index]["role"])]


func family_lines(index: int) -> Array[String]:
	var out: Array[String] = []
	if index < 0 or index >= _family.size():
		return out
	out.assign(_family[index]["lines"] as Array)
	return out


func family_talk_at(pos: Vector3) -> int:
	if not at_home:
		return -1
	var flat: Vector2 = Vector2(pos.x, pos.z)
	for i: int in range(_family.size()):
		var fam: Dictionary = _family[i]
		if int(fam["level"]) != home_level:
			continue
		var wp: Vector3 = family_world_pos(i)
		if flat.distance_to(Vector2(wp.x, wp.z)) < 2.0 and absf(pos.y - wp.y) < 1.6:
			return i
	return -1


func family_hint_at(pos: Vector3) -> String:
	var idx: int = family_talk_at(pos)
	if idx < 0:
		return ""
	return "Y  Talk to %s (%s)" % [family_name(idx), family_role(idx)]


func set_family_talking(index: int, on: bool) -> void:
	if index < 0 or index >= _family.size():
		return
	_family[index]["talking"] = on
	var ped: PedMesh = _family[index]["ped"] as PedMesh
	ped.set_talking(on)


# ---------------------------------------------------------------------------
# Stairs between the two levels
# ---------------------------------------------------------------------------

func _stair_trigger_world() -> Vector3:
	if home_level == 2 and _upstairs_root != null:
		return _upstairs_root.to_global(Vector3(UP_STAIR_TRIGGER.x, 0.0, UP_STAIR_TRIGGER.y))
	if home_level == 1 and _interior_root != null:
		return _interior_root.to_global(Vector3(GROUND_STAIR_TRIGGER.x, 0.0, GROUND_STAIR_TRIGGER.y))
	return Vector3.ZERO


func stair_hint_at(pos: Vector3) -> String:
	if not at_home or (home_level != 1 and home_level != 2):
		return ""
	var wp: Vector3 = _stair_trigger_world()
	if Vector2(pos.x, pos.z).distance_to(Vector2(wp.x, wp.z)) < STAIR_RANGE:
		return "Y  Go upstairs" if home_level == 1 else "Y  Go downstairs"
	return ""


func try_stair(pos: Vector3) -> bool:
	if stair_hint_at(pos).is_empty():
		return false
	home_level = 2 if home_level == 1 else 1
	_refresh_visible()
	return true


func stair_spawn_pos() -> Vector3:
	if home_level == 2 and _upstairs_root != null:
		var p: Vector3 = _upstairs_root.to_global(UP_STAIR_ARRIVE)
		p.y = _upstairs_root.position.y
		return p
	if _interior_root != null:
		var q: Vector3 = _interior_root.to_global(GROUND_STAIR_ARRIVE)
		q.y = _interior_root.position.y
		return q
	return interior_spawn_pos()


func stair_spawn_yaw() -> float:
	return _yaw_from_dir(UP_STAIR_ARRIVE_DIR if home_level == 2 else GROUND_STAIR_ARRIVE_DIR)


# ---------------------------------------------------------------------------
# Gameplay API
# ---------------------------------------------------------------------------

func hint_at(pos: Vector3) -> String:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_home:
		# Stairs first: the foot of the stairs is close to the front door.
		var s: String = stair_hint_at(pos)
		if not s.is_empty():
			return s
		if home_level == 1 and flat.distance_to(Vector2(_door_inside.x, _door_inside.z)) < 1.8:
			return "Y  Leave 139 Cruikshank St"
		return family_hint_at(pos)
	if flat.distance_to(Vector2(_door_outside.x, _door_outside.z)) < 2.7:
		return "Y  Enter 139 Cruikshank St"
	return ""


func try_interact(pos: Vector3) -> bool:
	if at_home:
		if home_level == 1 and Vector2(pos.x, pos.z).distance_to(Vector2(_door_inside.x, _door_inside.z)) < 1.8:
			at_home = false
			home_level = 0
			_refresh_visible()
			return true
		return false
	if Vector2(pos.x, pos.z).distance_to(Vector2(_door_outside.x, _door_outside.z)) < 2.7:
		at_home = true
		home_level = 1
		_refresh_visible()
		return true
	return false


## Standing spots in walkable floor space: entry and stair arrivals plus one
## clear spot per room. The self-test checks Liam's capsule fits at every one,
## so he can never be wedged inside furniture or a wall.
func walk_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _interior_root != null:
		var gy: float = _interior_root.position.y
		var floor_pts: Array[Vector3] = [
			Vector3(DOOR_IN_X - 0.15, 0.0, 1.10),  # entry beside the sofa
			Vector3(GROUND_STAIR_ARRIVE.x, 0.0, GROUND_STAIR_ARRIVE.z),  # foot of stairs
			Vector3(0.10, 0.0, 5.50),    # hall
			Vector3(0.20, 0.0, 7.60),    # kitchen hallway
			Vector3(2.15, 0.0, 8.35),    # walk-in pantry
			Vector3(1.55, 0.0, 12.55),   # powder room
			Vector3(-1.45, 0.0, 12.55),  # garage bay
		]
		for p: Vector3 in floor_pts:
			var w: Vector3 = _interior_root.to_global(Vector3(p.x, 0.0, p.z))
			w.y = gy
			out.append(w)
	if _upstairs_root != null:
		var uy: float = _upstairs_root.position.y
		var up_pts: Array[Vector3] = [
			Vector3(UP_STAIR_ARRIVE.x, 0.0, UP_STAIR_ARRIVE.z),  # top of stairs
			Vector3(-1.45, 0.0, 5.30),   # bedroom 2
			Vector3(-1.45, 0.0, 9.45),   # bathroom
			Vector3(-1.50, 0.0, 11.80),  # Zara's room
			Vector3(0.80, 0.0, 4.60),    # main bedroom
			Vector3(0.80, 0.0, 10.20),   # ensuite
			Vector3(1.20, 0.0, 12.60),   # linen store
		]
		for p: Vector3 in up_pts:
			var w2: Vector3 = _upstairs_root.to_global(Vector3(p.x, 0.0, p.z))
			w2.y = uy
			out.append(w2)
	return out


func interior_spawn_pos() -> Vector3:
	return _interior_spawn


func interior_spawn_yaw() -> float:
	return _interior_yaw + PI


func foot_spawn_pos() -> Vector3:
	return _foot_spawn


func foot_spawn_yaw() -> float:
	# face the house from the front path
	return atan2(OUT_NORMAL.x, OUT_NORMAL.y)


func door_pos() -> Vector3:
	return _door_outside


func drive_spawn_transform() -> Transform3D:
	var hit: Dictionary = WorldData.nearest_road(FRONT_MID, 80.0)
	if hit.is_empty():
		var p: Vector2 = FRONT_MID + OUT_NORMAL * 8.0
		return Transform3D(Basis.IDENTITY, Vector3(p.x, WorldData.driving_surface_height(p) + 0.12, p.y))
	var road: RoadData = hit["road"] as RoadData
	var offset: float = float(hit["offset"])
	var point: Vector2 = road.point_at_offset(offset)
	var dir: Vector2 = road.direction_at_offset(offset)
	return Transform3D(
		Basis(Vector3.UP, atan2(-dir.x, -dir.y)),
		Vector3(point.x, WorldData.driving_surface_height(point) + 0.12, point.y)
	)
