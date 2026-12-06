class_name PlanetData
extends Resource
## Physical description of one celestial body.
##
## Every number flight code needs lives here, so a new body is a new `.tres`
## file. Metric values (`radius_m`, `mu`, `atmosphere_height_m`) are derived from
## the authored SI-friendly fields and stay read-only.
##
## `parent_body` builds the system tree: a body with no parent is the
## gravitational root of the simulation. Earth's parent is the Sun, the Moon's is
## Earth and Mars' is the Sun, which is what gives the map and the time warp a
## real hierarchy to switch spheres of influence in.

const GRAVITATIONAL_CONSTANT := 6.6743e-11

@export_group("Identity")
## Name shown in the HUD, the map view and the VAB.
@export var body_name: String = "Earth"
## Base colour used by the planet mesh and the map view.
@export var surface_color: Color = Color(0.20, 0.36, 0.55, 1.0)
## Body this one orbits. `null` marks the gravitational root of the system.
@export var parent_body: PlanetData = null
## Whether the flight scene draws a globe for this body.
@export var render_mesh: bool = true
## Whether a vessel may touch down here instead of being destroyed.
@export var landable: bool = true

@export_group("Physical")
## Mean radius, in kilometres.
@export_range(1.0, 1000000.0, 1.0, "suffix:km") var radius_km: float = 6371.0
## Total mass, in kilograms.
@export var mass_kg: float = 5.9722e24
## Height of the atmosphere, in kilometres. Zero for an airless body.
@export_range(0.0, 10000.0, 1.0, "suffix:km") var atmosphere_height_km: float = 70.0
## Density at sea level, in kg/m^3.
@export_range(0.0, 100.0, 0.001, "suffix:kg/m³") var sea_level_density: float = 1.225
## Exponential atmosphere scale height, in metres.
@export_range(100.0, 50000.0, 10.0, "suffix:m") var scale_height_m: float = 8000.0
## Sidereal rotation period, in seconds. Zero stops the body spinning.
@export_range(0.0, 10000000.0, 1.0, "suffix:s") var rotation_period_s: float = 86164.0
## Spin axis in the system frame.
@export var rotation_axis: Vector3 = Vector3(0.0, 0.0, 1.0)

@export_group("Sky")
## Sky colour overhead, used by the flight view and the sky shader. Airless
## bodies leave this at near-black so the stars come through.
@export var sky_color: Color = Color(0.16, 0.38, 0.78)
## Sky colour at the horizon: the haze that gives a body its character.
@export var sky_horizon_color: Color = Color(0.74, 0.86, 0.98)

@export_group("Orbit")
## Radius of this body's circular orbit around its parent, in kilometres.
@export_range(0.0, 1000000000.0, 1.0, "suffix:km") var orbit_radius_km: float = 0.0
## Orbital period around the parent, in seconds.
@export_range(0.0, 100000000000.0, 1.0, "suffix:s") var orbit_period_s: float = 0.0
## Position along the orbit at simulation time zero, in degrees.
@export_range(0.0, 360.0, 0.1, "suffix:°") var orbit_phase_deg: float = 0.0
## Explicit sphere-of-influence radius in kilometres. Zero derives it from the
## parent's mass with the Laplace approximation.
@export_range(0.0, 1000000000.0, 1.0, "suffix:km") var soi_radius_km: float = 0.0


## Mean radius in metres.
var radius_m: float:
	get:
		return radius_km * 1000.0


## Gravitational parameter (G * M) in m^3/s^2.
var mu: float:
	get:
		return GRAVITATIONAL_CONSTANT * mass_kg


## Atmosphere ceiling in metres.
var atmosphere_height_m: float:
	get:
		return atmosphere_height_km * 1000.0


## True for the gravitational root of the system.
var is_root_body: bool:
	get:
		return parent_body == null


## Angular velocity vector of the body, in rad/s.
func get_omega_vector() -> Vector3:
	if rotation_period_s <= 0.0:
		return Vector3.ZERO
	return rotation_axis.normalized() * (TAU / rotation_period_s)


## Radius of this body's sphere of influence, in metres.
##
## A root body has an infinite sphere. Everything else uses the Laplace
## approximation `r_orbit * (m / m_parent) ^ 0.4`, which reproduces the real
## Earth, Moon and Mars values to within a few percent.
func get_soi_radius_m() -> float:
	if soi_radius_km > 0.0:
		return soi_radius_km * 1000.0
	if parent_body == null:
		return INF
	if orbit_radius_km <= 0.0 or parent_body.mass_kg <= 0.0:
		return INF
	var ratio: float = mass_kg / parent_body.mass_kg
	return orbit_radius_km * 1000.0 * pow(ratio, 0.4)


## Orbital period around the parent, deriving it from Kepler's third law when the
## resource does not spell it out.
func get_orbit_period_s() -> float:
	if orbit_period_s > 0.0:
		return orbit_period_s
	if parent_body == null or orbit_radius_km <= 0.0:
		return 0.0
	var radius: float = orbit_radius_km * 1000.0
	return TAU * sqrt(radius * radius * radius / parent_body.mu)


## True when the body has an atmosphere the vessel can burn up in.
func has_atmosphere() -> bool:
	return atmosphere_height_m > 0.0 and sea_level_density > 0.0
