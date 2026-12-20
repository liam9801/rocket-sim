class_name ShopInterior
extends Node3D
## Walk-in interior for a shop, built far outside the baked city (west of the
## world bounds, on empty flat land at y = 0). Only the active shop's interior
## is visible, so its lights and colliders cost nothing while outside.

const ROOM_W: float = 9.0
const ROOM_D: float = 7.0
const ROOM_H: float = 3.2
const SPAWN_Z: float = 1.75
const DOOR_Z: float = 0.45
const COUNTER_Z: float = 4.75
const ANCHOR_X: float = -9000.0
const ANCHOR_Z: float = -6000.0
const ANCHOR_STEP: float = 95.0
## Robbery shops put the register at this x and leave room for a cashier
## between the counter and the back shelves.
const REGISTER_X: float = -1.55
const CASHIER_X: float = 0.55
const COUNTER_BACK_GAP: float = 1.80
const DRAWER_OPEN_Z: float = -0.34

var theme: String = "supermarket"
var spawn_pos: Vector3 = Vector3.ZERO
var spawn_yaw: float = PI
var counter_point: Vector3 = Vector3.ZERO
var door_point: Vector3 = Vector3.ZERO
var sign_label: Label3D
var shape: String = "counter"
var anchor: Vector2 = Vector2.ZERO
var counter_front_z: float = ROOM_D - 1.05
var counter_z: float = ROOM_D - 1.05 + 0.32
## World-space stand point behind the counter (robbery theme only).
var cashier_stand: Vector3 = Vector3.ZERO
## World-space point in front of the register where Liam opens it.
var register_pos: Vector3 = Vector3.ZERO
## "closed" (locked), "open" (drawer out, cash inside) or "empty".
var register_state: String = "closed"
var register_root: Node3D
var register_drawer: Node3D
var register_cash: Node3D
var register_label: Label3D


func build(anchor_index: int, p_theme: String, title: String, accent: Color, subtitle: String = "") -> void:
	theme = p_theme
	anchor = Vector2(ANCHOR_X - float(anchor_index) * ANCHOR_STEP, ANCHOR_Z)
	name = "ShopInterior_%d_%s" % [anchor_index, p_theme]
	position = Vector3(anchor.x, 0.0, anchor.y)

	var supermarket: bool = p_theme == "supermarket"
	var gun: bool = p_theme == "gun_shop"
	var wall: Color = Color(0.86, 0.84, 0.79)
	var wall_accent: Color = accent
	var floor_col: Color = Color(0.70, 0.69, 0.66)
	var counter_col: Color = Color(0.20, 0.26, 0.23) if supermarket else (Color(0.16, 0.15, 0.14) if gun else Color(0.32, 0.19, 0.12))
	var shelf_col: Color = Color(0.84, 0.84, 0.82) if supermarket else (Color(0.24, 0.25, 0.27) if gun else Color(0.80, 0.78, 0.72))
	var ceiling: Color = Color(0.93, 0.93, 0.91)
	var steel: Color = Color(0.68, 0.70, 0.73)
	var charcoal: Color = Color(0.11, 0.12, 0.13)
	var glass: Color = Color(0.08, 0.12, 0.16)
	var sky: Color = Color(0.68, 0.82, 0.95)
	var door_col: Color = Color(0.30, 0.17, 0.09) if not gun else Color(0.14, 0.15, 0.17)
	var goods: Array[Color] = [
		Color(0.95, 0.72, 0.16), Color(0.30, 0.62, 0.85), Color(0.82, 0.26, 0.20),
		Color(0.42, 0.78, 0.34), Color(0.92, 0.88, 0.80), Color(0.55, 0.40, 0.78),
	]
	if gun:
		wall = Color(0.30, 0.31, 0.33)
		floor_col = Color(0.28, 0.27, 0.25)
		ceiling = Color(0.20, 0.21, 0.23)
	if p_theme == "robbery":
		wall = Color(0.86, 0.82, 0.72)
		floor_col = Color(0.62, 0.58, 0.50)

	var hw: float = ROOM_W * 0.5
	var kit: MeshKit = MeshKit.new()

	# ---- shell -----------------------------------------------------------
	kit.box(Vector3(ROOM_W + 0.5, 0.06, ROOM_D + 0.5), Vector3(0.0, 0.03, ROOM_D * 0.5), floor_col)
	kit.box(Vector3(ROOM_W + 0.5, 0.1, ROOM_D + 0.5), Vector3(0.0, ROOM_H + 0.05, ROOM_D * 0.5), ceiling)
	kit.box(Vector3(0.2, ROOM_H, ROOM_D + 0.4), Vector3(-hw - 0.1, ROOM_H * 0.5, ROOM_D * 0.5), wall)
	kit.box(Vector3(0.2, ROOM_H, ROOM_D + 0.4), Vector3(hw + 0.1, ROOM_H * 0.5, ROOM_D * 0.5), wall)
	kit.box(Vector3(ROOM_W + 0.4, ROOM_H, 0.2), Vector3(0.0, ROOM_H * 0.5, ROOM_D + 0.1), wall)
	# front wall with a 1.6 m doorway gap in the middle
	var gap: float = 0.8
	var seg_w: float = hw - gap + 0.2
	kit.box(Vector3(seg_w, ROOM_H, 0.2), Vector3(-(gap + seg_w * 0.5), ROOM_H * 0.5, -0.1), wall)
	kit.box(Vector3(seg_w, ROOM_H, 0.2), Vector3(gap + seg_w * 0.5, ROOM_H * 0.5, -0.1), wall)
	kit.box(Vector3(gap * 2.0, ROOM_H - 2.45, 0.2), Vector3(0.0, 2.45 + (ROOM_H - 2.45) * 0.5, -0.1), wall)
	# colour accent band along the side walls
	kit.box(Vector3(0.05, 0.16, ROOM_D - 0.3), Vector3(-hw + 0.03, 2.72, ROOM_D * 0.5), wall_accent)
	kit.box(Vector3(0.05, 0.16, ROOM_D - 0.3), Vector3(hw - 0.03, 2.72, ROOM_D * 0.5), wall_accent)
	# front windows either side of the door (lit street-side panels)
	for side: float in [-1.0, 1.0]:
		var wx: float = side * 2.75
		kit.box(Vector3(2.7, 1.7, 0.08), Vector3(wx, 1.75, -0.02), charcoal)
		kit.box(Vector3(2.5, 1.5, 0.10), Vector3(wx, 1.75, -0.03), sky)
		kit.box(Vector3(0.07, 1.5, 0.12), Vector3(wx, 1.75, -0.04), charcoal)
	# closed front door (leave with Y)
	kit.box(Vector3(1.2, 2.42, 0.12), Vector3(0.0, 1.21, 0.02), charcoal)
	kit.box(Vector3(1.02, 2.26, 0.14), Vector3(0.0, 1.14, 0.04), door_col)
	kit.box(Vector3(0.54, 0.9, 0.04), Vector3(0.0, 1.56, 0.12), glass)
	kit.box(Vector3(0.05, 0.32, 0.05), Vector3(0.36, 1.08, 0.13), Color(0.80, 0.82, 0.84))
	kit.box(Vector3(1.8, 0.03, 0.9), Vector3(0.0, 0.035, 0.75), Color(0.36, 0.22, 0.14))

	# ---- checkout counter along the back --------------------------------
	var robbery: bool = p_theme == "robbery"
	# Robbery shops move the counter forward so a cashier fits behind it.
	counter_front_z = ROOM_D - (COUNTER_BACK_GAP if robbery else 1.05)
	counter_z = counter_front_z + 0.32
	var counter_front: float = counter_front_z
	kit.box(Vector3(5.4, 1.04, 0.64), Vector3(0.0, 0.52, counter_z), counter_col)
	kit.box(Vector3(5.62, 0.08, 0.80), Vector3(0.0, 1.08, counter_z), Color(0.84, 0.84, 0.82) if not gun else Color(0.34, 0.34, 0.36))
	kit.box(Vector3(5.42, 0.18, 0.04), Vector3(0.0, 0.72, counter_front - 0.02), wall_accent)
	# till, card reader and a small bell (robbery shops get a moving register)
	if not robbery:
		kit.box(Vector3(0.48, 0.34, 0.42), Vector3(-1.65, 1.29, counter_z), charcoal)
		kit.box(Vector3(0.40, 0.22, 0.04), Vector3(-1.65, 1.42, counter_front - 0.02), Color(0.20, 0.42, 0.36))
	kit.box(Vector3(0.14, 0.10, 0.20), Vector3(-1.05, 1.17, counter_front + 0.12), charcoal)
	kit.cylinder(0.09, 0.06, Vector3(1.75, 1.15, counter_z), Color(0.85, 0.72, 0.30), 10)
	# glass display case on the counter for the gun shop
	if gun:
		kit.box(Vector3(1.35, 0.42, 0.56), Vector3(0.30, 1.33, counter_z), glass)
		kit.box(Vector3(1.41, 0.06, 0.62), Vector3(0.30, 1.56, counter_z), charcoal)
		kit.box(Vector3(1.41, 0.06, 0.62), Vector3(0.30, 1.10, counter_z), charcoal)
		kit.box(Vector3(0.86, 0.07, 0.10), Vector3(0.30, 1.24, counter_z), Color(0.22, 0.23, 0.25))
		kit.box(Vector3(0.34, 0.16, 0.10), Vector3(0.05, 1.18, counter_z), Color(0.22, 0.23, 0.25))
	# back wall shelving behind the counter
	for row in range(3):
		var sy: float = 1.25 + float(row) * 0.46
		kit.box(Vector3(ROOM_W - 0.8, 0.06, 0.34), Vector3(0.0, sy, ROOM_D - 0.22), shelf_col)
		var n_items: int = 12
		for k in range(n_items):
			var ix: float = -hw + 0.75 + float(k) * ((ROOM_W - 1.5) / float(n_items - 1))
			var gcol: Color = goods[(k * 3 + row * 2 + anchor_index) % goods.size()]
			var ih: float = 0.24 + 0.08 * float((k + row) % 2)
			kit.box(Vector3(0.30, ih, 0.20), Vector3(ix, sy + 0.04 + ih * 0.5, ROOM_D - 0.22), gcol if not gun else Color(0.24, 0.24, 0.26))
	# ceiling strip light over the counter
	kit.box(Vector3(3.2, 0.06, 0.22), Vector3(0.0, ROOM_H - 0.08, counter_z), Color(0.96, 0.95, 0.88))

	# ---- shelves in the aisles (centre aisle stays clear) ----------------
	for side: float in [-1.0, 1.0]:
		var sx: float = side * 2.95
		var sz: float = 3.35
		kit.box(Vector3(0.62, 1.50, 2.0), Vector3(sx, 0.75, sz), shelf_col)
		kit.box(Vector3(0.70, 0.06, 2.06), Vector3(sx, 1.52, sz), wall_accent if not gun else Color(0.30, 0.30, 0.32))
		for row in range(3):
			var ry: float = 0.34 + float(row) * 0.42
			for k in range(5):
				var rz: float = sz - 0.8 + float(k) * 0.4
				var col_a: Color = goods[(k * 2 + row + anchor_index + (1 if side > 0.0 else 0)) % goods.size()]
				if gun:
					col_a = Color(0.20, 0.21, 0.23)
				kit.box(Vector3(0.10, 0.26, 0.28), Vector3(sx - side * 0.33, ry, rz), col_a)
				kit.box(Vector3(0.10, 0.24, 0.26), Vector3(sx + side * 0.33, ry, rz + 0.1), goods[(k + row * 3 + 2 + anchor_index) % goods.size()])
	# a poster on the right wall
	kit.box(Vector3(0.04, 0.9, 1.3), Vector3(hw - 0.04, 1.85, 1.9), charcoal)
	kit.box(Vector3(0.05, 0.76, 1.16), Vector3(hw - 0.05, 1.85, 1.9), accent)

	kit.commit(self, 0.72, 0.0, true, "ShopInteriorMesh")

	if robbery:
		_build_register()

	# ---- counter sign (updateable) ---------------------------------------
	sign_label = Label3D.new()
	sign_label.text = title.to_upper()
	sign_label.font_size = 52
	sign_label.pixel_size = 0.0062
	sign_label.outline_size = 12
	sign_label.modulate = Color(1.0, 0.93, 0.74)
	sign_label.outline_modulate = Color(0.05, 0.05, 0.06)
	sign_label.position = Vector3(0.0, 2.38, counter_z - 0.45)
	add_child(sign_label)
	if not subtitle.is_empty():
		var sub: Label3D = Label3D.new()
		sub.text = subtitle.to_upper()
		sub.font_size = 34
		sub.pixel_size = 0.0052
		sub.outline_size = 10
		sub.modulate = accent.lightened(0.35)
		sub.outline_modulate = Color(0.04, 0.04, 0.05)
		sub.position = Vector3(0.0, 2.05, counter_z - 0.45)
		add_child(sub)

	# ---- lights: emissive downlights + a couple of omni lights -----------
	var light_col: Color = Color(1.0, 0.92, 0.78) if not gun else Color(1.0, 0.84, 0.62)
	for ly: float in [2.4, 4.9]:
		var disc: MeshInstance3D = MeshInstance3D.new()
		var disc_mesh: CylinderMesh = CylinderMesh.new()
		disc_mesh.top_radius = 0.14
		disc_mesh.bottom_radius = 0.14
		disc_mesh.height = 0.02
		disc_mesh.radial_segments = 12
		disc.mesh = disc_mesh
		disc.material_override = MeshKit.glow_material(light_col, 2.6)
		disc.position = Vector3(0.0, ROOM_H - 0.12, ly)
		disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(disc)
	for light_z: float in [2.3, 5.0]:
		var light: OmniLight3D = OmniLight3D.new()
		light.light_color = light_col
		light.light_energy = 1.5
		light.omni_range = 8.5
		light.shadow_enabled = false
		light.position = Vector3(0.0, 2.55, light_z)
		add_child(light)

	# ---- colliders: walls, counter, shelves, back shelves ----------------
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ShopInteriorCollision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	_add_box(body, Vector3(0.4, ROOM_H, ROOM_D + 0.6), Vector3(-hw - 0.15, ROOM_H * 0.5, ROOM_D * 0.5))
	_add_box(body, Vector3(0.4, ROOM_H, ROOM_D + 0.6), Vector3(hw + 0.15, ROOM_H * 0.5, ROOM_D * 0.5))
	_add_box(body, Vector3(ROOM_W + 0.6, ROOM_H, 0.4), Vector3(0.0, ROOM_H * 0.5, ROOM_D + 0.15))
	_add_box(body, Vector3(ROOM_W + 0.6, ROOM_H, 0.3), Vector3(0.0, ROOM_H * 0.5, -0.15))
	_add_box(body, Vector3(ROOM_W + 0.6, 0.3, ROOM_D + 0.6), Vector3(0.0, ROOM_H + 0.1, ROOM_D * 0.5))
	_add_box(body, Vector3(5.6, 1.15, 0.8), Vector3(0.0, 0.575, counter_z))
	_add_box(body, Vector3(0.7, 1.55, 2.05), Vector3(-2.95, 0.775, 3.35))
	_add_box(body, Vector3(0.7, 1.55, 2.05), Vector3(2.95, 0.775, 3.35))
	_add_box(body, Vector3(ROOM_W - 0.6, 0.6, 0.4), Vector3(0.0, 0.3, ROOM_D - 0.24))

	spawn_pos = to_global(Vector3(0.0, 0.0, SPAWN_Z))
	spawn_pos.y = 0.0
	counter_point = to_global(Vector3(0.0, 0.0, COUNTER_Z))
	counter_point.y = 0.0
	door_point = to_global(Vector3(0.0, 0.0, DOOR_Z))
	door_point.y = 0.0
	spawn_yaw = PI
	if robbery:
		cashier_stand = to_global(Vector3(CASHIER_X, 0.0, counter_z + 0.86))
		cashier_stand.y = 0.0
		register_pos = to_global(Vector3(REGISTER_X, 0.0, counter_front_z - 0.55))
		register_pos.y = 0.0
		set_register_state("closed")


## Cash register with a sliding cash drawer and a glowing OPEN sign. Only the
## robbery theme builds one; the drawer and cash are separate nodes so they
## can move or hide without rebuilding the room mesh.
func _build_register() -> void:
	register_root = Node3D.new()
	register_root.name = "Register"
	register_root.position = Vector3(REGISTER_X, 1.12, counter_z)
	add_child(register_root)
	var charcoal: Color = Color(0.11, 0.12, 0.13)
	var steel: Color = Color(0.68, 0.70, 0.73)
	var body: MeshKit = MeshKit.new()
	body.box(Vector3(0.54, 0.10, 0.48), Vector3(0.0, 0.05, 0.0), charcoal)
	body.box(Vector3(0.50, 0.24, 0.42), Vector3(0.0, 0.22, 0.02), Color(0.17, 0.18, 0.20))
	# angled screen facing the cashier and a smaller customer display
	body.box(Vector3(0.38, 0.24, 0.06), Vector3(0.0, 0.47, 0.09), charcoal, Vector3(-0.28, 0.0, 0.0))
	body.box(Vector3(0.30, 0.16, 0.02), Vector3(0.0, 0.48, 0.055), Color(0.18, 0.52, 0.42), Vector3(-0.28, 0.0, 0.0))
	body.box(Vector3(0.30, 0.10, 0.04), Vector3(0.0, 0.42, -0.20), charcoal)
	body.box(Vector3(0.22, 0.05, 0.02), Vector3(0.0, 0.42, -0.225), Color(0.20, 0.42, 0.36))
	# keypad on the customer side
	for kx in range(3):
		for ky in range(2):
			body.box(Vector3(0.06, 0.045, 0.02), Vector3(-0.10 + float(kx) * 0.10, 0.28 - float(ky) * 0.07, -0.20), steel)
	body.commit(register_root, 0.55, 0.25, false, "RegisterBody")
	register_drawer = Node3D.new()
	register_drawer.name = "RegisterDrawer"
	register_root.add_child(register_drawer)
	var drawer: MeshKit = MeshKit.new()
	drawer.box(Vector3(0.44, 0.07, 0.38), Vector3(0.0, 0.085, -0.02), Color(0.24, 0.25, 0.27))
	drawer.box(Vector3(0.46, 0.06, 0.03), Vector3(0.0, 0.085, 0.17), Color(0.16, 0.17, 0.19))
	drawer.box(Vector3(0.48, 0.13, 0.035), Vector3(0.0, 0.15, -0.215), Color(0.28, 0.30, 0.33))
	drawer.box(Vector3(0.12, 0.03, 0.035), Vector3(0.0, 0.17, -0.24), steel)
	drawer.commit(register_drawer, 0.5, 0.35, false, "RegisterDrawerMesh")
	register_cash = Node3D.new()
	register_cash.name = "RegisterCash"
	register_drawer.add_child(register_cash)
	var cash_kit: MeshKit = MeshKit.new()
	var note: Color = Color(0.36, 0.64, 0.34)
	cash_kit.box(Vector3(0.32, 0.035, 0.20), Vector3(0.0, 0.14, -0.04), note)
	cash_kit.box(Vector3(0.28, 0.025, 0.17), Vector3(0.02, 0.168, -0.05), note.lightened(0.18))
	cash_kit.box(Vector3(0.10, 0.05, 0.14), Vector3(-0.15, 0.17, -0.06), Color(0.84, 0.70, 0.26))
	cash_kit.box(Vector3(0.10, 0.05, 0.14), Vector3(-0.04, 0.17, -0.06), Color(0.78, 0.62, 0.20))
	cash_kit.commit(register_cash, 0.6, 0.0, false, "RegisterCashMesh")
	# glowing OPEN sign standing on top of the register
	register_label = Label3D.new()
	register_label.name = "RegisterOpenSign"
	register_label.text = "REGISTER OPEN"
	register_label.font_size = 44
	register_label.pixel_size = 0.0032
	register_label.outline_size = 12
	register_label.modulate = Color(0.55, 1.0, 0.62)
	register_label.outline_modulate = Color(0.02, 0.08, 0.03)
	register_label.position = Vector3(0.0, 0.86, -0.10)
	register_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	register_label.no_depth_test = true
	register_label.visible = false
	register_root.add_child(register_label)


## "closed" drawer in, "open" drawer out with cash, "empty" drawer out, no cash.
func set_register_state(state: String) -> void:
	register_state = state
	if register_drawer != null and is_instance_valid(register_drawer):
		register_drawer.position.z = DRAWER_OPEN_Z if state != "closed" else 0.0
	if register_cash != null and is_instance_valid(register_cash):
		register_cash.visible = state == "open"
	if register_label != null and is_instance_valid(register_label):
		register_label.visible = state == "open"


func get_register_state() -> String:
	return register_state


func set_title(text: String) -> void:
	if sign_label != null:
		sign_label.text = text.to_upper()


func _add_box(body: StaticBody3D, size: Vector3, center: Vector3) -> void:
	var shape: BoxShape3D = BoxShape3D.new()
	shape.size = size
	var cs: CollisionShape3D = CollisionShape3D.new()
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
