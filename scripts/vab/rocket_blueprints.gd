class_name RocketBlueprints
extends RefCounted
## Ready-made vehicles the assembly pad can load in one tap.
##
## A blueprint is the bottom-to-top list of part scene names plus any radial
## parts mounted around a stack index. Stage numbers are derived from the
## decouplers by the builder, exactly as they are for a hand-built stack, so a
## loaded vehicle flies with the normal staging model.

const SATURN_V := "SATURN V"
const FALCON_9 := "FALCON 9"
const FALCON_HEAVY := "FALCON HEAVY"
const ARES_HEAVY := "ARES HEAVY"
const HAIL_MARY := "HAIL MARY"

## Every blueprint: `stack` is bottom-to-top, `radials` mounts parts around a
## stack index with 1x / 2x / 4x symmetry.
const BLUEPRINTS: Dictionary = {
	SATURN_V: {
		"stack": [
			"saturn_f1_cluster",
			"saturn_s1c_tank",
			"saturn_interstage",
			"saturn_j2_cluster",
			"saturn_s2_tank",
			"saturn_interstage_upper",
			"saturn_j2_vacuum",
			"saturn_s4b_tank",
			"saturn_apu_decoupler",
			"saturn_csm",
		],
		"radials": [],
	},
	FALCON_9: {
		"stack": [
			"merlin_cluster",
			"booster_tank",
			"interstage_decoupler",
			"vacuum_engine",
			"upper_stage_tank",
			"fairing",
		],
		"radials": [],
	},
	FALCON_HEAVY: {
		"stack": [
			"merlin_cluster",
			"booster_tank",
			"interstage_decoupler",
			"vacuum_engine",
			"upper_stage_tank",
			"fairing",
		],
		"radials": [
			{"scene": "side_booster", "host": 1, "count": 2},
		],
	},
	ARES_HEAVY: {
		"stack": [
			"merlin_cluster",
			"heavy_booster_tank",
			"interstage_decoupler",
			"vacuum_engine",
			"upper_stage_tank",
			"crew_capsule",
		],
		"radials": [
			{"scene": "side_booster", "host": 1, "count": 4},
		],
	},
	HAIL_MARY: {
		"stack": [
			"astrophage_drive",
			"astrophage_tank",
			"xenonite_habitat",
		],
		"radials": [
			{"scene": "beetle_probe", "host": 1, "count": 4},
		],
	},
}


## Names shown in the blueprint menu, in menu order.
static func names() -> Array[String]:
	return [SATURN_V, FALCON_9, FALCON_HEAVY, ARES_HEAVY, HAIL_MARY]


## Part scene names for a blueprint, bottom of the stack to the top.
static func stack_for(blueprint_name: String) -> Array[String]:
	var result: Array[String] = []
	var layout: Dictionary = BLUEPRINTS.get(blueprint_name, {})
	for scene_name in layout.get("stack", []):
		result.append(str(scene_name))
	return result


## Radial mounts for a blueprint: `scene`, `host` stack index and `count`.
static func radials_for(blueprint_name: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var layout: Dictionary = BLUEPRINTS.get(blueprint_name, {})
	for entry in layout.get("radials", []):
		result.append(entry as Dictionary)
	return result


## One-line description shown under the blueprint name in the VAB menu.
static func summary_for(blueprint_name: String) -> String:
	match blueprint_name:
		SATURN_V:
			return "3 stages, 5 F-1 bells, 140 t to LEO"
		FALCON_9:
			return "2 stages, reusable core, 22 t to LEO"
		FALCON_HEAVY:
			return "Falcon 9 core with two strap-on boosters"
		ARES_HEAVY:
			return "Heavy core with four boosters and a crew capsule"
		HAIL_MARY:
			return "Astrophage spin drive, xenonite hull, 4 Beetles"
	return ""
