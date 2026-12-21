class_name PedMesh
extends Node3D
## Procedural pedestrian or police officer: jointed arms and legs with simple
## walk, panic, fight, punch, surrender, talking and knocked-down poses.
## The head, hair, face and clothes are merged into one body mesh, so a ped is
## still only 5 draw calls (body, 2 arms, 2 legs).
##
## The ped faces local -Z. Face features sit just in front of the head sphere
## so they stay readable from the gameplay camera.

const EYE_COLORS: Array[Color] = [
	Color(0.24, 0.15, 0.08), Color(0.17, 0.32, 0.48), Color(0.20, 0.36, 0.22),
	Color(0.36, 0.26, 0.12), Color(0.12, 0.12, 0.14),
]
const LIPSTICKS: Array[Color] = [
	Color(0.58, 0.10, 0.12), Color(0.74, 0.22, 0.30), Color(0.42, 0.08, 0.20),
	Color(0.66, 0.18, 0.22),
]
const HAIR_SHORT: int = 0
const HAIR_PART: int = 1
const HAIR_LONG: int = 2
const HAIR_BUN: int = 3
const HAIR_PONYTAIL: int = 4
const HAIR_BUZZ: int = 5
const HAIR_BALD: int = 6

var _root: Node3D
var _arm_l: Node3D
var _arm_r: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _phase: float = 0.0
var _move_blend: float = 0.0
var _down: bool = false
var _down_blend: float = 0.0
var _time: float = 0.0
var _hands_up_blend: float = 0.0
var _hands_up_override: bool = false
var _talking: bool = false
var _umbrella: Node3D = null
var _umbrella_on: bool = false
var _bag: Node3D = null
var _guitar: Node3D = null
var _busking: bool = false


func _make_limb(parent: Node3D, position: Vector3, kit: MeshKit, node_name: String) -> Node3D:
	var pivot: Node3D = Node3D.new()
	pivot.name = node_name
	pivot.position = position
	parent.add_child(pivot)
	kit.commit(pivot, 0.78, 0.0, false, node_name + "Mesh")
	return pivot


## look_seed picks hair style, eye colour, facial hair, glasses and lipstick.
## Leave it below 0 to derive a stable seed from the colours and style.
func setup(jacket: Color, pants: Color, skin: Color, hair: Color, is_cop: bool, style: int = 0, look_seed: int = -1) -> void:
	_root = Node3D.new()
	_root.name = "Rig"
	add_child(_root)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	var seed_value: int = look_seed
	if seed_value < 0:
		var colour_sum: float = jacket.r * 3.0 + jacket.g * 5.0 + jacket.b * 7.0 + pants.r * 11.0 \
			+ skin.r * 13.0 + skin.g * 17.0 + skin.b * 19.0 + hair.r * 23.0 + hair.g * 29.0 + hair.b * 31.0
		seed_value = int(round(colour_sum * 1000.0)) + style * 131
	rng.seed = seed_value

	var shirt_col: Color = Color(0.66, 0.68, 0.72) if not is_cop else Color(0.12, 0.16, 0.26)
	if not is_cop and style == 2:
		# hi-vis work shirt seen on Port Melbourne building sites
		jacket = Color(0.88, 0.77, 0.12)

	# Torso, hips, belt, neck, head, face and hair merged into one mesh (casts shadow).
	var body: MeshKit = MeshKit.new()
	body.box(Vector3(0.36, 0.22, 0.24), Vector3(0.0, 0.94, 0.0), pants)
	body.box(Vector3(0.38, 0.055, 0.255), Vector3(0.0, 1.045, 0.0), Color(0.06, 0.055, 0.06))
	body.box(Vector3(0.055, 0.06, 0.025), Vector3(0.0, 1.045, -0.132), Color(0.62, 0.56, 0.40))
	body.box(Vector3(0.44, 0.58, 0.26), Vector3(0.0, 1.32, 0.0), jacket)
	body.box(Vector3(0.13, 0.48, 0.03), Vector3(0.0, 1.32, -0.135), shirt_col)
	# collar around the neck
	body.box(Vector3(0.20, 0.045, 0.045), Vector3(-0.075, 1.555, -0.122), jacket.lightened(0.12), Vector3(0.0, 0.0, -0.35))
	body.box(Vector3(0.20, 0.045, 0.045), Vector3(0.075, 1.555, -0.122), jacket.lightened(0.12), Vector3(0.0, 0.0, 0.35))
	body.box(Vector3(0.54, 0.13, 0.27), Vector3(0.0, 1.53, 0.0), jacket.darkened(0.28))
	if not is_cop and style == 2:
		body.box(Vector3(0.45, 0.055, 0.27), Vector3(0.0, 1.16, 0.0), Color(0.88, 0.90, 0.92))
		body.box(Vector3(0.45, 0.055, 0.27), Vector3(0.0, 1.40, 0.0), Color(0.88, 0.90, 0.92))
	elif not is_cop and style == 1:
		# backpack
		var pack_col: Color = Color(0.16, 0.17, 0.20).lerp(jacket.darkened(0.45), 0.45)
		body.box(Vector3(0.30, 0.38, 0.15), Vector3(0.0, 1.31, 0.205), pack_col)
		body.box(Vector3(0.24, 0.07, 0.16), Vector3(0.0, 1.52, 0.21), pack_col.darkened(0.25))
		body.box(Vector3(0.045, 0.42, 0.03), Vector3(-0.15, 1.33, -0.133), pack_col.darkened(0.15))
		body.box(Vector3(0.045, 0.42, 0.03), Vector3(0.15, 1.33, -0.133), pack_col.darkened(0.15))
	if is_cop:
		body.box(Vector3(0.455, 0.06, 0.275), Vector3(0.0, 1.24, 0.0), Color(0.82, 0.88, 0.30))
		# shoulder patches and radio
		body.box(Vector3(0.06, 0.09, 0.02), Vector3(-0.15, 1.50, -0.14), Color(0.86, 0.88, 0.92))
		body.box(Vector3(0.05, 0.09, 0.035), Vector3(0.16, 1.44, -0.14), Color(0.05, 0.05, 0.06))
		body.box(Vector3(0.018, 0.07, 0.018), Vector3(0.175, 1.52, -0.14), Color(0.05, 0.05, 0.06))
	else:
		# simple jacket zip / buttons
		body.box(Vector3(0.018, 0.50, 0.02), Vector3(0.0, 1.31, -0.152), jacket.darkened(0.35))

	_build_head_and_face(body, skin, hair, is_cop, style, rng)
	body.commit(_root, 0.78, 0.0, true, "Body")

	# Arms: sleeve and hand merged per arm.
	var arm_l_kit: MeshKit = MeshKit.new()
	arm_l_kit.box(Vector3(0.12, 0.52, 0.13), Vector3(0.0, -0.26, 0.0), jacket)
	arm_l_kit.box(Vector3(0.10, 0.12, 0.11), Vector3(0.0, -0.58, 0.0), skin)
	_arm_l = _make_limb(_root, Vector3(-0.29, 1.52, 0.0), arm_l_kit, "ArmLeft")
	var arm_r_kit: MeshKit = MeshKit.new()
	arm_r_kit.box(Vector3(0.12, 0.52, 0.13), Vector3(0.0, -0.26, 0.0), jacket)
	arm_r_kit.box(Vector3(0.10, 0.12, 0.11), Vector3(0.0, -0.58, 0.0), skin)
	_arm_r = _make_limb(_root, Vector3(0.29, 1.52, 0.0), arm_r_kit, "ArmRight")

	# Legs: trousers and shoe merged per leg.
	var leg_l_kit: MeshKit = MeshKit.new()
	leg_l_kit.box(Vector3(0.15, 0.76, 0.17), Vector3(0.0, -0.38, 0.0), pants)
	leg_l_kit.box(Vector3(0.16, 0.10, 0.26), Vector3(0.0, -0.81, -0.04), Color(0.035, 0.035, 0.04))
	_leg_l = _make_limb(_root, Vector3(-0.11, 0.86, 0.0), leg_l_kit, "LegLeft")
	var leg_r_kit: MeshKit = MeshKit.new()
	leg_r_kit.box(Vector3(0.15, 0.76, 0.17), Vector3(0.0, -0.38, 0.0), pants)
	leg_r_kit.box(Vector3(0.16, 0.10, 0.26), Vector3(0.0, -0.81, -0.04), Color(0.035, 0.035, 0.04))
	_leg_r = _make_limb(_root, Vector3(0.11, 0.86, 0.0), leg_r_kit, "LegRight")

	# Rain umbrella (raised by the manager in wet weather): octagonal canopy
	# on a leaning shaft. Civilians only; cops keep their hands free.
	if not is_cop:
		var umb_cols: Array[Color] = [Color(0.10, 0.11, 0.16), Color(0.45, 0.08, 0.10), Color(0.08, 0.22, 0.14), Color(0.55, 0.45, 0.12), Color(0.16, 0.16, 0.20)]
		var umb_col: Color = umb_cols[rng.randi() % umb_cols.size()]
		_umbrella = Node3D.new()
		_umbrella.name = "Umbrella"
		_root.add_child(_umbrella)
		var ukit: MeshKit = MeshKit.new()
		ukit.box(Vector3(0.032, 0.62, 0.032), Vector3(0.26, 1.92, -0.22), Color(0.08, 0.08, 0.09), Vector3(-0.35, 0.0, 0.0))
		ukit.box(Vector3(1.10, 0.035, 1.10), Vector3(0.14, 2.16, -0.12), umb_col, Vector3(0.06, 0.0, 0.03))
		ukit.box(Vector3(0.82, 0.03, 0.82), Vector3(0.14, 2.195, -0.12), umb_col.lightened(0.18), Vector3(0.06, PI * 0.25, 0.03))
		ukit.box(Vector3(1.10, 0.02, 1.10), Vector3(0.14, 2.135, -0.12), umb_col.darkened(0.35), Vector3(0.06, 0.0, 0.03))
		ukit.commit(_umbrella, 0.85, 0.0, true, "Canopy")
		_umbrella.visible = false

	# Paper shopping bag swinging from the left hand (style 3 shoppers).
	if not is_cop and style == 3:
		_bag = Node3D.new()
		_bag.name = "Bag"
		_arm_l.add_child(_bag)
		var bag_cols: Array[Color] = [Color(0.82, 0.74, 0.58), Color(0.55, 0.62, 0.48), Color(0.42, 0.52, 0.66), Color(0.78, 0.62, 0.52)]
		var bag_col: Color = bag_cols[rng.randi() % bag_cols.size()]
		var bag_kit: MeshKit = MeshKit.new()
		bag_kit.box(Vector3(0.27, 0.34, 0.15), Vector3(0.0, -0.80, 0.0), bag_col)
		bag_kit.box(Vector3(0.28, 0.07, 0.16), Vector3(0.0, -0.60, 0.0), bag_col.darkened(0.25))
		bag_kit.commit(_bag, 0.85, 0.0, true, "BagMesh")

	# Busker guitar (style 4): warm body, neck and dark sound hole, cradled
	# at the chest. The manager/game poses the strumming arm (set_busking).
	if not is_cop and style == 4:
		_guitar = Node3D.new()
		_guitar.name = "Guitar"
		_root.add_child(_guitar)
		var gkit: MeshKit = MeshKit.new()
		gkit.box(Vector3(0.44, 0.52, 0.15), Vector3(0.06, 1.06, -0.26), Color(0.55, 0.32, 0.14), Vector3(0.28, 0.0, 0.12))
		gkit.box(Vector3(0.17, 0.17, 0.03), Vector3(0.03, 1.13, -0.345), Color(0.10, 0.06, 0.04), Vector3(0.28, 0.0, 0.12))
		gkit.box(Vector3(0.07, 0.58, 0.05), Vector3(0.24, 1.47, -0.30), Color(0.35, 0.20, 0.10), Vector3(0.28, 0.0, -0.55))
		gkit.commit(_guitar, 0.55, 0.0, true, "GuitarMesh")


## Head, face, hair / headwear. Front of the face is local -Z.
func _build_head_and_face(body: MeshKit, skin: Color, hair: Color, is_cop: bool, style: int, rng: RandomNumberGenerator) -> void:
	var skin_shade: Color = skin.darkened(0.13)
	var skin_dark: Color = skin.darkened(0.30)
	var skin_pink: Color = skin.lerp(Color(0.86, 0.44, 0.40), 0.32)
	var hair_dark: Color = hair.darkened(0.38)
	var eye_white: Color = Color(0.95, 0.94, 0.90)
	var eye_color: Color = EYE_COLORS[rng.randi() % EYE_COLORS.size()]
	var pupil: Color = Color(0.035, 0.03, 0.03)

	# Neck, skull, jaw and cheeks give the head a human shape instead of a ball.
	body.box(Vector3(0.10, 0.12, 0.11), Vector3(0.0, 1.60, 0.0), skin_shade)
	body.sphere(0.125, Vector3(0.0, 1.73, 0.0), skin, 12, 6)
	body.sphere(0.088, Vector3(0.0, 1.655, -0.020), skin, 8, 4)
	body.sphere(0.044, Vector3(-0.062, 1.702, -0.082), skin, 6, 3)
	body.sphere(0.044, Vector3(0.062, 1.702, -0.082), skin, 6, 3)
	# Ears with a darker inner fold.
	body.sphere(0.032, Vector3(-0.128, 1.725, 0.008), skin_shade, 6, 3)
	body.sphere(0.032, Vector3(0.128, 1.725, 0.008), skin_shade, 6, 3)
	body.box(Vector3(0.012, 0.046, 0.026), Vector3(-0.142, 1.725, 0.002), skin_dark)
	body.box(Vector3(0.012, 0.046, 0.026), Vector3(0.142, 1.725, 0.002), skin_dark)

	# Hair style is rolled first: it affects lipstick and beard odds.
	var hair_roll: int = rng.randi() % 100
	var hair_style: int = HAIR_SHORT
	if hair_roll >= 60 and hair_roll < 72:
		hair_style = HAIR_PART
	elif hair_roll >= 72 and hair_roll < 84:
		hair_style = HAIR_LONG
	elif hair_roll >= 84 and hair_roll < 89:
		hair_style = HAIR_BUN
	elif hair_roll >= 89 and hair_roll < 94:
		hair_style = HAIR_PONYTAIL
	elif hair_roll >= 94 and hair_roll < 98:
		hair_style = HAIR_BUZZ
	elif hair_roll >= 98:
		hair_style = HAIR_BALD
	var feminine: bool = hair_style == HAIR_LONG or hair_style == HAIR_BUN or hair_style == HAIR_PONYTAIL
	var lash_col: Color = Color(0.07, 0.05, 0.05) if (feminine or rng.randf() < 0.4) else hair_dark

	# Eyes: whites, coloured iris, pupil, catch light, lash line and eyebrows.
	for side_i in range(2):
		var sx: float = -1.0 if side_i == 0 else 1.0
		var ex: float = 0.047 * sx
		body.box(Vector3(0.064, 0.036, 0.018), Vector3(ex, 1.758, -0.116), eye_white)
		body.box(Vector3(0.030, 0.032, 0.016), Vector3(ex, 1.757, -0.123), eye_color)
		body.box(Vector3(0.014, 0.021, 0.012), Vector3(ex, 1.757, -0.131), pupil)
		body.box(Vector3(0.010, 0.009, 0.008), Vector3(ex - 0.006 * sx, 1.765, -0.134), Color(1.0, 1.0, 1.0))
		body.box(Vector3(0.070, 0.010, 0.020), Vector3(ex, 1.778, -0.114), lash_col)
		body.box(Vector3(0.078, 0.017, 0.022), Vector3(ex, 1.796, -0.112), hair_dark, Vector3(0.0, 0.0, 0.07 * sx))

	# Nose: bridge, tip and nostrils.
	body.box(Vector3(0.032, 0.070, 0.040), Vector3(0.0, 1.728, -0.124), skin_shade)
	body.sphere(0.028, Vector3(0.0, 1.702, -0.140), skin, 6, 3)
	body.box(Vector3(0.012, 0.012, 0.016), Vector3(-0.017, 1.690, -0.146), skin_dark)
	body.box(Vector3(0.012, 0.012, 0.016), Vector3(0.017, 1.690, -0.146), skin_dark)

	# Mouth: lips, dark smile line, lower lip and upturned corners.
	var lip_col: Color = skin.darkened(0.20).lerp(Color(0.64, 0.30, 0.28), 0.35)
	if not is_cop and (feminine or rng.randf() < 0.10):
		lip_col = LIPSTICKS[rng.randi() % LIPSTICKS.size()]
	body.box(Vector3(0.088, 0.024, 0.022), Vector3(0.0, 1.662, -0.114), lip_col)
	body.box(Vector3(0.072, 0.007, 0.012), Vector3(0.0, 1.662, -0.126), Color(0.16, 0.06, 0.06))
	body.box(Vector3(0.036, 0.012, 0.016), Vector3(0.0, 1.650, -0.121), lip_col.lightened(0.18))
	body.box(Vector3(0.014, 0.014, 0.014), Vector3(-0.048, 1.672, -0.116), lip_col)
	body.box(Vector3(0.014, 0.014, 0.014), Vector3(0.048, 1.672, -0.116), lip_col)

	# Blush and freckles add variety.
	if not is_cop and feminine and rng.randf() < 0.60:
		body.box(Vector3(0.048, 0.026, 0.012), Vector3(-0.078, 1.704, -0.120), skin_pink)
		body.box(Vector3(0.048, 0.026, 0.012), Vector3(0.078, 1.704, -0.120), skin_pink)
	if not is_cop and rng.randf() < 0.18:
		var freckle: Color = skin.darkened(0.24)
		for fi in range(5):
			var fx: float = -0.056 + float(fi) * 0.028
			var fy: float = 1.722 - absf(fx) * 0.16 + (0.006 if fi % 2 == 0 else 0.0)
			body.box(Vector3(0.011, 0.011, 0.010), Vector3(fx, fy, -0.116), freckle)

	# Facial hair: clean, stubble, goatee, moustache or full beard.
	var beard_roll: int = rng.randi() % 100
	if is_cop:
		beard_roll = 100
	elif feminine:
		beard_roll = 100 if rng.randf() < 0.93 else 3
	if beard_roll >= 46 and beard_roll < 62:
		var stub: Color = hair.lerp(skin, 0.55)
		body.box(Vector3(0.112, 0.036, 0.022), Vector3(0.0, 1.632, -0.100), stub)
		body.box(Vector3(0.088, 0.011, 0.018), Vector3(0.0, 1.683, -0.126), stub)
		body.box(Vector3(0.020, 0.070, 0.050), Vector3(-0.112, 1.700, -0.040), stub)
		body.box(Vector3(0.020, 0.070, 0.050), Vector3(0.112, 1.700, -0.040), stub)
	elif beard_roll >= 62 and beard_roll < 76:
		var goatee: Color = hair_dark.lerp(skin, 0.15)
		body.box(Vector3(0.078, 0.055, 0.032), Vector3(0.0, 1.626, -0.102), goatee)
		body.box(Vector3(0.088, 0.018, 0.026), Vector3(0.0, 1.684, -0.126), goatee)
	elif beard_roll >= 76 and beard_roll < 86:
		var tash: Color = hair_dark.lerp(skin, 0.15)
		body.box(Vector3(0.050, 0.020, 0.024), Vector3(-0.028, 1.684, -0.126), tash, Vector3(0.0, 0.0, 0.16))
		body.box(Vector3(0.050, 0.020, 0.026), Vector3(0.028, 1.684, -0.126), tash, Vector3(0.0, 0.0, -0.16))
	elif beard_roll >= 86:
		var beard: Color = hair_dark.lerp(skin, 0.15)
		body.sphere(0.094, Vector3(0.0, 1.650, -0.018), beard, 10, 4)
		body.box(Vector3(0.104, 0.022, 0.028), Vector3(0.0, 1.684, -0.126), beard)
		body.box(Vector3(0.024, 0.105, 0.060), Vector3(-0.114, 1.705, -0.036), beard)
		body.box(Vector3(0.024, 0.105, 0.060), Vector3(0.114, 1.705, -0.036), beard)

	# Glasses: thin frames in front of the eyes, with arms to the ears.
	if not is_cop and rng.randf() < 0.20:
		var frame_col: Color = Color(0.05, 0.05, 0.06) if rng.randf() < 0.7 else Color(0.30, 0.18, 0.08)
		for side_g in range(2):
			var gx: float = -0.047 if side_g == 0 else 0.047
			body.box(Vector3(0.078, 0.009, 0.014), Vector3(gx, 1.786, -0.136), frame_col)
			body.box(Vector3(0.078, 0.009, 0.014), Vector3(gx, 1.733, -0.136), frame_col)
			body.box(Vector3(0.009, 0.050, 0.014), Vector3(gx - 0.036, 1.759, -0.136), frame_col)
			body.box(Vector3(0.009, 0.050, 0.014), Vector3(gx + 0.036, 1.759, -0.136), frame_col)
			var side_x: float = -0.122 if side_g == 0 else 0.122
			body.box(Vector3(0.010, 0.010, 0.140), Vector3(side_x, 1.766, -0.058), frame_col)
		body.box(Vector3(0.026, 0.009, 0.014), Vector3(0.0, 1.764, -0.136), frame_col)

	# Hats and hair.
	if is_cop:
		_add_police_cap(body, hair)
	elif style == 3:
		# baseball cap with a brim
		var cap_col: Color = Color(0.12, 0.20, 0.34) if rng.randf() < 0.5 else hair.darkened(0.05).lerp(Color(0.5, 0.08, 0.08), 0.5)
		body.box(Vector3(0.275, 0.095, 0.27), Vector3(0.0, 1.866, 0.015), cap_col)
		body.box(Vector3(0.20, 0.050, 0.03), Vector3(0.0, 1.862, -0.124), cap_col.lightened(0.14))
		body.box(Vector3(0.245, 0.026, 0.155), Vector3(0.0, 1.814, -0.182), cap_col.darkened(0.22))
		body.box(Vector3(0.030, 0.020, 0.030), Vector3(0.0, 1.92, 0.015), cap_col.darkened(0.25))
		body.box(Vector3(0.24, 0.075, 0.055), Vector3(0.0, 1.768, 0.120), hair)
		body.box(Vector3(0.024, 0.075, 0.07), Vector3(-0.122, 1.765, 0.045), hair)
		body.box(Vector3(0.024, 0.075, 0.07), Vector3(0.122, 1.765, 0.045), hair)
	elif style == 2 and rng.randf() < 0.60:
		# hard hat for the hi-vis workers
		var hard_hat: Color = Color(0.93, 0.76, 0.10)
		body.cylinder(0.168, 0.022, Vector3(0.0, 1.800, 0.004), hard_hat.darkened(0.10), 12)
		body.box(Vector3(0.255, 0.105, 0.255), Vector3(0.0, 1.855, 0.012), hard_hat)
		body.box(Vector3(0.055, 0.036, 0.25), Vector3(0.0, 1.920, 0.012), hard_hat.lightened(0.10))
		body.box(Vector3(0.24, 0.06, 0.06), Vector3(0.0, 1.75, 0.122), hair)
	else:
		_add_hair(body, hair_style, hair, hair_dark)


func _add_hair(body: MeshKit, hair_style: int, hair: Color, hair_dark: Color) -> void:
	if hair_style != HAIR_BALD:
		# back and temples common to every style
		body.box(Vector3(0.26, 0.17, 0.075), Vector3(0.0, 1.745, 0.118), hair)
		body.box(Vector3(0.026, 0.085, 0.085), Vector3(-0.118, 1.78, 0.035), hair)
		body.box(Vector3(0.026, 0.085, 0.085), Vector3(0.118, 1.78, 0.035), hair)
	match hair_style:
		HAIR_SHORT:
			body.box(Vector3(0.272, 0.092, 0.26), Vector3(0.0, 1.852, 0.020), hair)
			body.box(Vector3(0.20, 0.032, 0.05), Vector3(0.02, 1.818, -0.094), hair)
		HAIR_PART:
			body.box(Vector3(0.272, 0.092, 0.262), Vector3(0.0, 1.852, 0.020), hair)
			body.box(Vector3(0.19, 0.048, 0.06), Vector3(0.04, 1.822, -0.090), hair, Vector3(0.0, 0.0, -0.14))
			body.box(Vector3(0.08, 0.075, 0.055), Vector3(-0.098, 1.812, -0.082), hair)
		HAIR_LONG:
			body.box(Vector3(0.276, 0.094, 0.262), Vector3(0.0, 1.852, 0.020), hair)
			body.box(Vector3(0.20, 0.040, 0.05), Vector3(-0.03, 1.816, -0.094), hair, Vector3(0.0, 0.0, 0.10))
			body.box(Vector3(0.30, 0.38, 0.085), Vector3(0.0, 1.665, 0.128), hair)
			body.box(Vector3(0.058, 0.34, 0.15), Vector3(-0.137, 1.685, 0.020), hair)
			body.box(Vector3(0.058, 0.34, 0.15), Vector3(0.137, 1.685, 0.020), hair)
			body.box(Vector3(0.30, 0.075, 0.07), Vector3(0.0, 1.842, 0.110), hair_dark)
		HAIR_BUN:
			body.box(Vector3(0.272, 0.092, 0.26), Vector3(0.0, 1.852, 0.020), hair)
			body.box(Vector3(0.20, 0.036, 0.05), Vector3(0.0, 1.816, -0.094), hair)
			body.sphere(0.066, Vector3(0.0, 1.885, 0.128), hair, 8, 4)
			body.box(Vector3(0.10, 0.025, 0.05), Vector3(0.0, 1.842, 0.145), hair_dark)
		HAIR_PONYTAIL:
			body.box(Vector3(0.272, 0.092, 0.26), Vector3(0.0, 1.852, 0.020), hair)
			body.box(Vector3(0.20, 0.036, 0.05), Vector3(0.0, 1.816, -0.094), hair)
			body.box(Vector3(0.075, 0.30, 0.075), Vector3(0.0, 1.68, 0.175), hair, Vector3(0.16, 0.0, 0.0))
			body.box(Vector3(0.085, 0.035, 0.085), Vector3(0.0, 1.80, 0.155), hair_dark)
		HAIR_BUZZ:
			body.box(Vector3(0.255, 0.05, 0.245), Vector3(0.0, 1.868, 0.022), hair.lerp(Color(0.6, 0.5, 0.42), 0.15))
		HAIR_BALD:
			body.box(Vector3(0.24, 0.10, 0.055), Vector3(0.0, 1.71, 0.125), hair)
			body.box(Vector3(0.028, 0.075, 0.10), Vector3(-0.122, 1.735, 0.045), hair)
			body.box(Vector3(0.028, 0.075, 0.10), Vector3(0.122, 1.735, 0.045), hair)


func _add_police_cap(body: MeshKit, hair: Color) -> void:
	var navy: Color = Color(0.07, 0.09, 0.17)
	var navy_dark: Color = Color(0.035, 0.045, 0.09)
	body.box(Vector3(0.24, 0.10, 0.055), Vector3(0.0, 1.72, 0.122), hair)
	body.box(Vector3(0.030, 0.075, 0.085), Vector3(-0.122, 1.755, 0.045), hair)
	body.box(Vector3(0.030, 0.075, 0.085), Vector3(0.122, 1.755, 0.045), hair)
	# peaked cap: crown, dark band, glossy brim, gold badge and checkered band
	body.box(Vector3(0.285, 0.10, 0.285), Vector3(0.0, 1.865, 0.012), navy)
	body.box(Vector3(0.295, 0.042, 0.295), Vector3(0.0, 1.806, 0.012), navy_dark)
	body.box(Vector3(0.250, 0.020, 0.155), Vector3(0.0, 1.796, -0.178), Color(0.025, 0.03, 0.045))
	body.box(Vector3(0.050, 0.056, 0.018), Vector3(0.0, 1.868, -0.137), Color(0.94, 0.78, 0.32))
	body.box(Vector3(0.022, 0.020, 0.014), Vector3(-0.060, 1.806, -0.139), Color(0.86, 0.88, 0.92))
	body.box(Vector3(0.022, 0.020, 0.014), Vector3(0.060, 1.806, -0.139), Color(0.86, 0.88, 0.92))
	body.box(Vector3(0.272, 0.028, 0.272), Vector3(0.0, 1.918, 0.012), navy.lightened(0.08))


## Raise/lower the rain umbrella. Returns false when this ped has none
## (cops), so the manager can count how many are actually up.
func set_umbrella(on: bool) -> bool:
	if _umbrella == null:
		return false
	_umbrella_on = on
	_umbrella.visible = on and not _down
	return true


func set_busking(on: bool) -> void:
	_busking = on


func has_guitar() -> bool:
	return _guitar != null


func has_bag() -> bool:
	return _bag != null


func umbrella_up() -> bool:
	return _umbrella_on and _umbrella != null


func knock_down() -> void:
	_down = true


## Force a surrender pose regardless of the hands_up argument passed to animate.
func set_hands_up(on: bool) -> void:
	_hands_up_override = on


## Arm gesture while an actor is talking (used by named mission actors).
func set_talking(on: bool) -> void:
	_talking = on


func animate(delta: float, speed: float, fighting: bool, punch_t: float, down: bool, panic: bool, hands_up: bool = false) -> void:
	if _root == null:
		return
	_time += delta
	_down = down
	_down_blend = lerpf(_down_blend, 1.0 if _down else 0.0, clampf(8.0 * delta, 0.0, 1.0))
	var up: bool = (hands_up or _hands_up_override) and not _down
	_hands_up_blend = lerpf(_hands_up_blend, 1.0 if up else 0.0, clampf(7.0 * delta, 0.0, 1.0))
	var moving: bool = speed > 0.2
	_move_blend = lerpf(_move_blend, 1.0 if moving else 0.0, 1.0 - exp(-12.0 * delta))

	# subtle breathing when standing still, plus lying on the ground when down
	var idle_amp: float = (1.0 - _move_blend) * (1.0 - _down_blend)
	_root.position.y = _down_blend * 0.26 + sin(_time * 2.1) * 0.008 * idle_amp
	_root.rotation.x = _down_blend * 1.42
	if _umbrella != null:
		_umbrella.visible = _umbrella_on and not _down
	if _down:
		var down_blend: float = clampf(8.0 * delta, 0.0, 1.0)
		_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, 0.35, down_blend)
		_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, 0.55, down_blend)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -0.20, down_blend)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.25, down_blend)
		_leg_l.rotation.x = lerp_angle(_leg_l.rotation.x, 0.12, down_blend)
		_leg_r.rotation.x = lerp_angle(_leg_r.rotation.x, -0.10, down_blend)
		return

	if moving:
		_phase += delta * (5.2 + minf(speed, 5.0) * 1.5)
	var amp: float = 0.82 if panic else 0.55
	var swing: float = sin(_phase) * amp * _move_blend
	_leg_l.rotation.x = lerp_angle(_leg_l.rotation.x, swing, clampf(18.0 * delta, 0.0, 1.0))
	_leg_r.rotation.x = lerp_angle(_leg_r.rotation.x, -swing, clampf(18.0 * delta, 0.0, 1.0))

	var arm_l_target: float = -swing * 0.7 - 0.05 + sin(_time * 2.1) * 0.03 * idle_amp
	var arm_r_target: float = swing * 0.7 - 0.05 - sin(_time * 2.1 + 0.6) * 0.03 * idle_amp
	var arm_l_z: float = -0.04
	var arm_r_z: float = 0.04
	if fighting:
		arm_l_target = 1.15
		arm_r_target = 1.15
		if punch_t > 0.0:
			var pp: float = clampf(1.0 - punch_t / 0.30, 0.0, 1.0)
			arm_r_target = 0.35 + sin(pp * PI) * 1.4
	elif panic:
		arm_l_target = -0.9 + swing * 0.3
		arm_r_target = -0.9 - swing * 0.3
		arm_l_z = -0.28
		arm_r_z = 0.28
	if _talking and not fighting and not panic and _move_blend < 0.25 and _hands_up_blend < 0.05:
		# friendly hand gesture while talking
		arm_r_target = 0.92 + sin(_time * 5.2) * 0.22
		arm_l_target = 0.16 + sin(_time * 3.3) * 0.06
		arm_r_z = 0.20
	if _hands_up_blend > 0.001:
		# both arms up in surrender, trembling slightly
		var shake: float = sin(_time * 8.5) * 0.07
		arm_l_target = lerpf(arm_l_target, 2.55 + shake, _hands_up_blend)
		arm_r_target = lerpf(arm_r_target, 2.72 - shake, _hands_up_blend)
		arm_l_z = lerpf(arm_l_z, -0.30, _hands_up_blend)
		arm_r_z = lerpf(arm_r_z, 0.30, _hands_up_blend)
	if _busking and not _down and not fighting and not panic:
		# strumming right arm over the guitar body
		arm_r_target = 0.9 + sin(_time * 8.5) * 0.2
		arm_r_z = 0.10
	if _umbrella_on and not fighting and not panic and _hands_up_blend < 0.05:
		# right arm up holding the umbrella shaft
		arm_r_target = 2.3
		arm_r_z = 0.15
	var blend: float = clampf(16.0 * delta, 0.0, 1.0)
	_arm_l.rotation.x = lerp_angle(_arm_l.rotation.x, arm_l_target, blend)
	_arm_r.rotation.x = lerp_angle(_arm_r.rotation.x, arm_r_target, blend)
	_arm_l.rotation.z = lerpf(_arm_l.rotation.z, arm_l_z, clampf(12.0 * delta, 0.0, 1.0))
	_arm_r.rotation.z = lerpf(_arm_r.rotation.z, arm_r_z, clampf(12.0 * delta, 0.0, 1.0))
