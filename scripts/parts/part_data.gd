class_name PartData
extends Resource
## Data-driven definition of one stackable rocket part.
##
## Every number the flight model needs lives here so new rockets can be built by
## adding `.tres` files instead of touching flight code.

enum PartType {
	TANK,
	ENGINE,
	DECOUPLER,
	COMMAND_POD,
	AERODYNAMIC,
	LANDING_LEG,
}

@export_group("Identity")
## Display name shown in the VAB / HUD.
@export var part_name: String = "Unnamed Part"
## What role this part plays inside its stage.
@export var part_type: PartType = PartType.TANK
## Stage index this part belongs to. 0 is the first (bottom-most) stage to fire.
@export var stage_index: int = 0

@export_group("Mass")
## Structural mass without propellant, in kilograms.
@export_range(0.0, 1000000.0, 1.0, "suffix:kg") var dry_mass_kg: float = 0.0
## Usable propellant mass at lift-off, in kilograms.
@export_range(0.0, 2000000.0, 1.0, "suffix:kg") var fuel_mass_kg: float = 0.0

@export_group("Propulsion")
## Sea-level thrust of the whole part (all engines summed), in kilonewtons.
@export_range(0.0, 50000.0, 1.0, "suffix:kN") var max_thrust_kn: float = 0.0
## Specific impulse at sea level, in seconds.
@export_range(0.0, 600.0, 0.1, "suffix:s") var isp_sea_level: float = 0.0
## Specific impulse in vacuum, in seconds.
@export_range(0.0, 600.0, 0.1, "suffix:s") var isp_vacuum: float = 0.0
## Drag coefficient used with the part's frontal area.
@export_range(0.0, 10.0, 0.01) var drag_coefficient: float = 0.3
## Maximum engine gimbal deflection, in degrees.
@export_range(0.0, 30.0, 0.5, "suffix:°") var max_gimbal_deg: float = 0.0
## Number of bells in an engine cluster (visual only, thrust comes from max_thrust_kn).
@export_range(1, 9, 1) var engine_count: int = 1

@export_group("Attachment")
## Radial parts mount around the side of a host tank instead of stacking on top.
@export var radial: bool = false
## Gap from the host tank skin to this part's origin, in meters (radial only).
## Negative values embed the part root into the tank.
@export_range(-1.0, 10.0, 0.01, "suffix:m") var radial_offset_m: float = 0.0
## Height fraction along the host tank where a radial part is mounted (0 = base).
@export_range(0.0, 1.0, 0.01) var radial_mount_ratio: float = 0.05

@export_group("Geometry")
## Outer radius of the part, in meters.
@export_range(0.1, 30.0, 0.1, "suffix:m") var radius_m: float = 1.83
## Height of the part along the stack axis, in meters.
@export_range(0.2, 120.0, 0.1, "suffix:m") var height_m: float = 1.0
## Main hull colour.
@export var body_color: Color = Color(0.88, 0.89, 0.91)
## Darker accent colour used for bands, bells and plates.
@export var accent_color: Color = Color(0.12, 0.13, 0.15)


## Maximum thrust at sea level in newtons.
func get_max_thrust_n() -> float:
	return max_thrust_kn * 1000.0


## Frontal area in square meters.
func get_cross_section_m2() -> float:
	return PI * radius_m * radius_m


## Effective drag area (Cd * A) in square meters.
func get_drag_area() -> float:
	return drag_coefficient * get_cross_section_m2()


## Thrust in vacuum. Derived from the engine mass flow implied by the two Isp values.
func get_vacuum_thrust_n() -> float:
	if isp_sea_level <= 0.0 or isp_vacuum <= 0.0:
		return get_max_thrust_n()
	return get_max_thrust_n() * (isp_vacuum / isp_sea_level)
