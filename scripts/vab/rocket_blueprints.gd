class_name RocketBlueprints
extends RefCounted
## Ready-made vehicles the assembly pad can load in one tap.
##
## A blueprint is the bottom-to-top list of part scene names plus any radial
## parts mounted around a stack index. Stage numbers are derived from the
## decouplers by the builder, exactly as they are for a hand-built stack, so a
## loaded vehicle flies with the normal staging model.
##
## Every vehicle here is built from the SFS part set: Titan and Hawk first
## stages, Valiant and Kolibri upper stages, and the 4 / 6 / 8 metre tanks.

const SOUNDING_ROCKET := "SFS SOUNDING ROCKET"
const ORBITAL_TWO_STAGE := "SFS ORBITAL"
const HEAVY_SIX_WIDE := "SFS HEAVY"
const MONSTER_EIGHT_WIDE := "SFS MONSTER"
const MOON_LANDER := "SFS MOON LANDER"

## Every blueprint: `stack` is bottom-to-top, `radials` mounts parts around a
## stack index with 1x / 2x / 4x symmetry.
const BLUEPRINTS: Dictionary = {
	SOUNDING_ROCKET: {
		"stack": [
			"sfs_kolibri",
			"sfs_tank_4x4",
			"sfs_nose_4",
		],
		"radials": [],
	},
	ORBITAL_TWO_STAGE: {
		"stack": [
			"sfs_titan",
			"sfs_tank_4x8",
			"sfs_separator_4",
			"sfs_valiant",
			"sfs_tank_4x4",
			"sfs_capsule",
		],
		"radials": [],
	},
	HEAVY_SIX_WIDE: {
		"stack": [
			"sfs_titan",
			"sfs_tank_6x8",
			"sfs_separator_6",
			"sfs_hawk",
			"sfs_tank_6x4",
			"sfs_capsule",
		],
		"radials": [],
	},
	MONSTER_EIGHT_WIDE: {
		"stack": [
			"sfs_titan",
			"sfs_tank_8x8",
			"sfs_separator_6",
			"sfs_hawk",
			"sfs_tank_8x4",
			"sfs_capsule",
		],
		"radials": [],
	},
	MOON_LANDER: {
		"stack": [
			"sfs_kolibri",
			"sfs_tank_4x4",
			"sfs_capsule",
		],
		"radials": [
			{"scene": "sfs_leg", "host": 1, "count": 4},
		],
	},
}


## Names shown in the blueprint menu, in menu order.
static func names() -> Array[String]:
	return [
		SOUNDING_ROCKET,
		ORBITAL_TWO_STAGE,
		HEAVY_SIX_WIDE,
		MONSTER_EIGHT_WIDE,
		MOON_LANDER,
	]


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
		SOUNDING_ROCKET:
			return "Kolibri, 10 t tank, nose cone. First flight."
		ORBITAL_TWO_STAGE:
			return "Titan core, Valiant upper stage, capsule"
		HEAVY_SIX_WIDE:
			return "Titan on a 30 t 6-wide tank, Hawk upper stage"
		MONSTER_EIGHT_WIDE:
			return "Titan on a 40 t 8-wide tank, Hawk upper stage"
		MOON_LANDER:
			return "Kolibri lander, 10 t tank, four legs"
	return ""
