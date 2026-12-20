class_name HomeManager
extends Node3D
## Liam's house at 139 Cruikshank Street, Port Melbourne.
##
## Footprint and height come from the real OpenStreetMap building (way
## 895110604: a two-level semi-detached townhouse, 4.36 m frontage x 22.56 m
## deep, 7.7 m tall). Public photos/floor plans were not available, so the
## facade (red-brown brick base, cream render upper, charcoal roof, black
## frames, timber door) is a best-effort Port Melbourne townhouse replica.
## Includes a walk-up front yard and a small enterable interior.

const HOUSE_CENTER: Vector2 = Vector2(1918.2, -484.3)
const FRONT_MID: Vector2 = Vector2(1925.8, -479.35)
const OUT_NORMAL: Vector2 = Vector2(0.807, 0.590)
const HOUSE_W: float = 4.36
const HOUSE_D: float = 22.56
const DOOR_X: float = -1.05
const DOOR_OUT_Z: float = -1.15
const DOOR_IN_X: float = -0.40
const YARD_DEPTH: float = 6.1

var at_home: bool = false
var _yaw: float = 0.0
var _root: Node3D
var _interior_root: Node3D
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
# Interior: open-plan living / kitchen / bedroom, built far from the city
# ---------------------------------------------------------------------------

func _pick_interior_anchor() -> Vector2:
	# Interiors are built far outside the baked world, the same way the shops
	# are. That ground is flat, there are no chunks to stream there and the
	# water check can never fire: the old anchors (1700, 900) etc. sat in the
	# bay, so the "back on dry land" reset teleported Liam straight back out.
	return Vector2(-12000.0, 12000.0)


func _build_interior() -> void:
	_interior_anchor = _pick_interior_anchor()
	var gy: float = WorldData.driving_surface_height(_interior_anchor)
	_interior_root = Node3D.new()
	_interior_root.name = "HomeInterior"
	add_child(_interior_root)
	_interior_root.position = Vector3(_interior_anchor.x, gy, _interior_anchor.y)
	_interior_yaw = 0.0
	_interior_root.rotation.y = _interior_yaw

	var kit: MeshKit = MeshKit.new()
	var wall: Color = Color(0.86, 0.84, 0.79)
	var wall_accent: Color = Color(0.19, 0.21, 0.23)
	var wood: Color = Color(0.42, 0.29, 0.18)
	var wood_dark: Color = Color(0.26, 0.17, 0.10)
	var wood_light: Color = Color(0.62, 0.48, 0.32)
	var white: Color = Color(0.90, 0.90, 0.88)
	var stone: Color = Color(0.80, 0.79, 0.76)
	var charcoal: Color = Color(0.11, 0.12, 0.13)
	var sofa: Color = Color(0.23, 0.27, 0.32)
	var sofa_light: Color = Color(0.34, 0.39, 0.45)
	var steel: Color = Color(0.68, 0.70, 0.73)
	var glass: Color = Color(0.08, 0.12, 0.16)
	var sky: Color = Color(0.68, 0.82, 0.95)
	var leaf: Color = Color(0.16, 0.36, 0.17)
	var rug_col: Color = Color(0.34, 0.14, 0.12)

	# Room shell: 6.4 m wide x 11.2 m deep x 2.7 m high.
	kit.box(Vector3(6.4, 0.05, 11.2), Vector3(0.0, 0.025, 5.6), wood)
	# timber floorboard strips for texture
	for i in range(11):
		kit.box(Vector3(6.2, 0.012, 0.045), Vector3(0.0, 0.056, 0.55 + float(i) * 1.0), wood_dark)
	# walls
	kit.box(Vector3(0.16, 2.7, 11.2), Vector3(-3.28, 1.40, 5.6), wall)
	kit.box(Vector3(0.16, 2.7, 11.2), Vector3(3.28, 1.40, 5.6), wall)
	kit.box(Vector3(6.4, 2.7, 0.16), Vector3(0.0, 1.40, 11.28), wall)
	# front wall with a doorway gap at x = DOOR_IN_X (width 1.10)
	var gap_l: float = DOOR_IN_X - 0.55
	var gap_r: float = DOOR_IN_X + 0.55
	kit.box(Vector3(gap_l + 3.2, 2.7, 0.16), Vector3((-3.2 + gap_l) * 0.5, 1.40, 0.08), wall)
	kit.box(Vector3(3.2 - gap_r, 2.7, 0.16), Vector3((gap_r + 3.2) * 0.5, 1.40, 0.08), wall)
	kit.box(Vector3(gap_r - gap_l, 0.58, 0.16), Vector3(DOOR_IN_X, 2.41, 0.08), wall)
	# ceiling
	kit.box(Vector3(6.4, 0.12, 11.2), Vector3(0.0, 2.76, 5.6), white)
	# accent wall behind the TV and the bed
	kit.box(Vector3(0.04, 2.5, 3.6), Vector3(-3.19, 1.35, 3.0), wall_accent)
	kit.box(Vector3(0.04, 2.5, 3.4), Vector3(3.19, 1.35, 9.3), Color(0.30, 0.32, 0.35))

	# interior front door (closed; use Y at the door to leave)
	kit.box(Vector3(1.16, 2.18, 0.10), Vector3(DOOR_IN_X, 1.10, 0.09), charcoal)
	kit.box(Vector3(1.02, 2.06, 0.12), Vector3(DOOR_IN_X, 1.08, 0.10), wood)
	kit.box(Vector3(0.05, 0.22, 0.06), Vector3(DOOR_IN_X + 0.38, 1.05, 0.17), Color(0.80, 0.64, 0.28))

	# ---------- living room (z 0.5 .. 4.6) ----------
	kit.box(Vector3(3.0, 0.035, 2.2), Vector3(0.35, 0.068, 3.0), rug_col)
	kit.box(Vector3(3.2, 0.02, 2.4), Vector3(0.35, 0.064, 3.0), Color(0.46, 0.22, 0.18))
	# sofa against the right wall
	kit.box(Vector3(0.95, 0.42, 2.40), Vector3(2.42, 0.27, 3.05), sofa)
	kit.box(Vector3(0.24, 0.62, 2.40), Vector3(2.84, 0.66, 3.05), sofa)
	kit.box(Vector3(0.92, 0.20, 0.24), Vector3(2.42, 0.58, 1.80), sofa_light)
	kit.box(Vector3(0.92, 0.20, 0.24), Vector3(2.42, 0.58, 4.30), sofa_light)
	kit.box(Vector3(0.70, 0.14, 0.95), Vector3(2.30, 0.54, 2.50), sofa_light)
	kit.box(Vector3(0.70, 0.14, 0.95), Vector3(2.30, 0.54, 3.60), sofa_light)
	# coffee table
	kit.box(Vector3(1.00, 0.075, 0.62), Vector3(0.95, 0.44, 3.02), wood_dark)
	kit.box(Vector3(0.7, 0.03, 0.35), Vector3(0.95, 0.49, 3.02), wood_light)
	for lx: float in [-0.42, 0.42]:
		for lz: float in [-0.24, 0.24]:
			kit.box(Vector3(0.05, 0.40, 0.05), Vector3(0.95 + lx, 0.24, 3.02 + lz), charcoal)
	# TV console and wall TV
	kit.box(Vector3(0.45, 0.46, 2.0), Vector3(-2.95, 0.28, 3.0), charcoal)
	kit.box(Vector3(0.44, 0.03, 2.06), Vector3(-2.95, 0.52, 3.0), wood_light)
	kit.box(Vector3(0.08, 0.92, 1.62), Vector3(-3.13, 1.44, 3.0), charcoal)
	kit.box(Vector3(0.03, 0.80, 1.50), Vector3(-3.09, 1.44, 3.0), Color(0.04, 0.07, 0.10))
	# floor lamp
	kit.cylinder(0.16, 0.04, Vector3(-2.75, 0.08, 1.15), charcoal, 12)
	kit.cylinder(0.025, 1.5, Vector3(-2.75, 0.85, 1.15), charcoal, 8)
	kit.cylinder(0.24, 0.32, Vector3(-2.75, 1.72, 1.15), Color(0.95, 0.86, 0.66), 12, Vector3.ZERO, 0.15)
	# potted plant by the door
	kit.cylinder(0.17, 0.36, Vector3(2.82, 0.24, 0.95), charcoal, 10, Vector3.ZERO, 0.20)
	kit.sphere(0.30, Vector3(2.82, 0.72, 0.95), leaf, 8, 5)
	kit.sphere(0.22, Vector3(2.60, 0.92, 0.86), leaf, 8, 4)
	kit.sphere(0.20, Vector3(3.0, 0.90, 1.10), leaf, 8, 4)
	# entry console + coat hooks
	kit.box(Vector3(0.32, 0.80, 1.0), Vector3(-2.98, 0.46, 1.65), wood_dark)
	kit.box(Vector3(0.36, 0.04, 1.06), Vector3(-2.98, 0.88, 1.65), wood_light)
	# framed pictures on the living wall
	kit.box(Vector3(0.03, 0.62, 0.86), Vector3(3.18, 1.75, 2.0), charcoal)
	kit.box(Vector3(0.035, 0.50, 0.74), Vector3(3.17, 1.75, 2.0), Color(0.74, 0.62, 0.44))
	kit.box(Vector3(0.03, 0.48, 0.64), Vector3(3.18, 1.62, 4.15), charcoal)
	kit.box(Vector3(0.035, 0.36, 0.52), Vector3(3.17, 1.62, 4.15), Color(0.42, 0.55, 0.62))
	# tall window on the left wall (lit daytime panel)
	kit.box(Vector3(0.08, 1.75, 1.50), Vector3(-3.20, 1.62, 1.25), charcoal)
	kit.box(Vector3(0.05, 1.58, 1.34), Vector3(-3.17, 1.62, 1.25), sky)

	# ---------- kitchen & dining (z 4.8 .. 8.6) ----------
	# galley kitchen along the left wall
	kit.box(Vector3(0.64, 0.86, 3.40), Vector3(-2.86, 0.46, 6.45), white)
	kit.box(Vector3(0.70, 0.06, 3.48), Vector3(-2.86, 0.92, 6.45), charcoal)
	kit.box(Vector3(0.38, 0.74, 3.40), Vector3(-3.02, 2.04, 6.45), white)
	kit.box(Vector3(0.56, 0.42, 0.62), Vector3(-2.88, 1.14, 6.25), steel)
	kit.box(Vector3(0.03, 0.5, 0.6), Vector3(-2.535, 0.58, 5.35), charcoal)
	kit.box(Vector3(0.03, 0.5, 0.6), Vector3(-2.535, 0.58, 6.05), charcoal)
	kit.box(Vector3(0.03, 0.5, 0.6), Vector3(-2.535, 0.58, 6.75), charcoal)
	# fridge
	kit.box(Vector3(0.72, 1.90, 0.78), Vector3(-2.82, 0.99, 8.55), steel)
	kit.box(Vector3(0.04, 0.5, 0.04), Vector3(-2.44, 1.35, 8.28), charcoal)
	# island + stone top + stools
	kit.box(Vector3(0.92, 0.86, 2.50), Vector3(0.10, 0.46, 6.25), Color(0.22, 0.24, 0.26))
	kit.box(Vector3(1.08, 0.07, 2.66), Vector3(0.10, 0.925, 6.25), stone)
	for sz: float in [5.35, 6.25, 7.15]:
		kit.cylinder(0.18, 0.07, Vector3(0.95, 0.68, sz), wood_light, 12)
		kit.cylinder(0.045, 0.64, Vector3(0.95, 0.34, sz), charcoal, 8)
	# fruit bowl and kettle on the island
	kit.cylinder(0.17, 0.07, Vector3(-0.05, 0.99, 5.9), wood_dark, 12, Vector3.ZERO, 0.20)
	kit.sphere(0.05, Vector3(-0.10, 1.05, 5.86), Color(0.86, 0.55, 0.16), 8, 4)
	kit.sphere(0.05, Vector3(0.0, 1.05, 5.92), Color(0.72, 0.18, 0.12), 8, 4)
	kit.cylinder(0.10, 0.22, Vector3(0.1, 1.07, 6.9), steel, 10, Vector3.ZERO, 0.08)
	# dining table + chairs near the right wall
	kit.box(Vector3(1.15, 0.07, 1.95), Vector3(2.10, 0.76, 6.35), wood_light)
	for lx2: float in [-0.48, 0.48]:
		for lz2: float in [-0.86, 0.86]:
			kit.box(Vector3(0.07, 0.74, 0.07), Vector3(2.10 + lx2, 0.38, 6.35 + lz2), wood_dark)
	for cz: float in [5.75, 6.35, 6.95]:
		# left chairs (facing table) and right chairs
		for side: float in [-1.0, 1.0]:
			var cx: float = 2.10 + side * 0.86
			kit.box(Vector3(0.42, 0.06, 0.44), Vector3(cx, 0.47, cz), wood_dark)
			kit.box(Vector3(0.06, 0.54, 0.44), Vector3(cx + side * 0.19, 0.75, cz), wood_dark)
			for flx: float in [-0.16, 0.16]:
				for flz: float in [-0.17, 0.17]:
					kit.box(Vector3(0.04, 0.46, 0.04), Vector3(cx + flx, 0.24, cz + flz), charcoal)
	# pendant lights over the island
	for pz: float in [5.55, 6.25, 6.95]:
		kit.cylinder(0.012, 0.75, Vector3(0.10, 2.34, pz), charcoal, 6)
		kit.cylinder(0.13, 0.18, Vector3(0.10, 1.92, pz), Color(0.96, 0.86, 0.64), 10, Vector3.ZERO, 0.08)

	# ---------- bedroom (z 8.9 .. 11.2) ----------
	kit.box(Vector3(2.05, 0.45, 2.15), Vector3(1.95, 0.36, 9.95), Color(0.30, 0.27, 0.25))
	kit.box(Vector3(1.95, 0.22, 1.90), Vector3(1.95, 0.66, 9.88), Color(0.80, 0.82, 0.86))
	kit.box(Vector3(1.95, 0.06, 0.85), Vector3(1.95, 0.79, 10.35), Color(0.24, 0.32, 0.44))
	kit.box(Vector3(2.05, 1.05, 0.12), Vector3(1.95, 0.86, 11.08), Color(0.26, 0.28, 0.31))
	kit.box(Vector3(0.62, 0.14, 0.36), Vector3(1.40, 0.85, 10.78), white)
	kit.box(Vector3(0.62, 0.14, 0.36), Vector3(2.50, 0.85, 10.78), white)
	# bedside tables and lamps
	for bx: float in [0.72, 3.0]:
		kit.box(Vector3(0.42, 0.46, 0.42), Vector3(bx - 0.08, 0.26, 10.82), wood_dark)
		kit.cylinder(0.05, 0.24, Vector3(bx - 0.08, 0.62, 10.82), charcoal, 8)
		kit.cylinder(0.13, 0.18, Vector3(bx - 0.08, 0.82, 10.82), Color(0.96, 0.88, 0.70), 10, Vector3.ZERO, 0.09)
	# wardrobe along the left wall
	kit.box(Vector3(0.62, 2.25, 2.30), Vector3(-2.88, 1.17, 9.95), wood_light)
	kit.box(Vector3(0.03, 2.05, 1.06), Vector3(-2.555, 1.17, 9.38), wood_dark)
	kit.box(Vector3(0.03, 2.05, 1.06), Vector3(-2.555, 1.17, 10.52), wood_dark)
	kit.box(Vector3(0.04, 0.42, 0.035), Vector3(-2.53, 1.25, 9.82), steel)
	kit.box(Vector3(0.04, 0.42, 0.035), Vector3(-2.53, 1.25, 10.08), steel)
	# bright bedroom window panel
	kit.box(Vector3(0.07, 1.45, 1.70), Vector3(3.20, 1.70, 10.15), charcoal)
	kit.box(Vector3(0.05, 1.30, 1.55), Vector3(3.17, 1.70, 10.15), sky)
	kit.box(Vector3(0.06, 1.30, 0.05), Vector3(3.16, 1.70, 10.15), charcoal)

	kit.commit(_interior_root, 0.68, 0.05, true, "HomeInteriorMesh")

	# Warm interior lights + emissive downlight discs.
	for dpos: Vector3 in [Vector3(0.0, 2.68, 1.6), Vector3(0.0, 2.68, 3.4), Vector3(0.0, 2.68, 6.2), Vector3(1.6, 2.68, 10.0)]:
		var disc: MeshInstance3D = MeshInstance3D.new()
		var disc_mesh: CylinderMesh = CylinderMesh.new()
		disc_mesh.top_radius = 0.11
		disc_mesh.bottom_radius = 0.11
		disc_mesh.height = 0.02
		disc_mesh.radial_segments = 12
		disc.mesh = disc_mesh
		disc.material_override = MeshKit.glow_material(Color(1.0, 0.90, 0.72), 2.8)
		disc.position = dpos
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_interior_root.add_child(disc)
	for light_pos: Vector3 in [Vector3(0.0, 2.25, 2.8), Vector3(0.0, 2.25, 6.3), Vector3(1.2, 2.2, 10.0)]:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = Color(1.0, 0.86, 0.68)
		light.light_energy = 1.55
		light.omni_range = 7.5
		light.shadow_enabled = false
		light.position = light_pos
		_interior_root.add_child(light)

	# Colliders: shell + big furniture so Liam and the camera stay inside.
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "InteriorCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	_interior_root.add_child(body)
	_add_box_collider(body, Vector3(0.3, 3.0, 11.4), Vector3(-3.32, 1.5, 5.6))
	_add_box_collider(body, Vector3(0.3, 3.0, 11.4), Vector3(3.32, 1.5, 5.6))
	_add_box_collider(body, Vector3(6.9, 3.0, 0.3), Vector3(0.0, 1.5, 11.32))
	_add_box_collider(body, Vector3(6.9, 3.0, 0.3), Vector3(0.0, 1.5, 0.02))
	_add_box_collider(body, Vector3(6.9, 0.3, 11.5), Vector3(0.0, 2.86, 5.6))
	_add_box_collider(body, Vector3(1.0, 0.95, 2.4), Vector3(2.42, 0.48, 3.05))
	_add_box_collider(body, Vector3(0.5, 0.8, 2.0), Vector3(-2.95, 0.4, 3.0))
	_add_box_collider(body, Vector3(1.05, 0.95, 2.55), Vector3(0.10, 0.48, 6.25))
	_add_box_collider(body, Vector3(0.7, 1.0, 3.4), Vector3(-2.86, 0.5, 6.45))
	_add_box_collider(body, Vector3(1.05, 0.8, 1.95), Vector3(2.10, 0.4, 6.35))
	_add_box_collider(body, Vector3(0.75, 1.95, 0.8), Vector3(-2.82, 0.98, 8.55))
	_add_box_collider(body, Vector3(2.05, 0.7, 2.15), Vector3(1.95, 0.35, 9.95))
	_add_box_collider(body, Vector3(0.65, 2.25, 2.3), Vector3(-2.88, 1.12, 9.95))

	_door_inside = _interior_root.to_global(Vector3(DOOR_IN_X, 0.0, 0.85))
	_door_inside.y = gy
	_interior_spawn = _interior_root.to_global(Vector3(DOOR_IN_X, 0.0, 1.45))
	_interior_spawn.y = gy


# ---------------------------------------------------------------------------
# Gameplay API
# ---------------------------------------------------------------------------

func hint_at(pos: Vector3) -> String:
	var flat: Vector2 = Vector2(pos.x, pos.z)
	if at_home:
		if flat.distance_to(Vector2(_door_inside.x, _door_inside.z)) < 1.9:
			return "Y  Leave 139 Cruikshank St"
		return ""
	if flat.distance_to(Vector2(_door_outside.x, _door_outside.z)) < 2.7:
		return "Y  Enter 139 Cruikshank St"
	return ""


func try_interact(pos: Vector3) -> bool:
	if at_home:
		if Vector2(pos.x, pos.z).distance_to(Vector2(_door_inside.x, _door_inside.z)) < 1.9:
			at_home = false
			return true
		return false
	if Vector2(pos.x, pos.z).distance_to(Vector2(_door_outside.x, _door_outside.z)) < 2.7:
		at_home = true
		return true
	return false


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
