class_name RocketBlueprints
extends RefCounted
## Ready-made vehicles the assembly pad can load in one tap.
##
## A blueprint is just the bottom-to-top list of part scene names. Stage numbers
## are derived from the decouplers by the builder, exactly as they are for a
## hand-built stack, so a loaded vehicle flies with the normal staging model.

const SATURN_V := "SATURN V"

## Saturn V, 1969: S-IC (five F-1), S-II (five J-2), S-IVB (one J-2) and the
## Apollo command and service module.
const SATURN_V_STACK: Array[String] = [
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
]


## Names shown on the load button, in menu order.
static func names() -> Array[String]:
	return [SATURN_V]


## Part scene names for a blueprint, bottom of the stack to the top.
static func stack_for(blueprint_name: String) -> Array[String]:
	var result: Array[String] = []
	match blueprint_name:
		SATURN_V:
			result.assign(SATURN_V_STACK)
	return result
