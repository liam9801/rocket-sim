class_name Atmosphere
extends RefCounted
## Exponential atmosphere model with a smooth taper to exactly zero at the
## planet's atmosphere ceiling (70 km for Earth).


## Atmospheric density at `altitude_m`, in kg/m^3.
static func density_at(altitude_m: float, planet: PlanetData) -> float:
	if planet == null:
		return 0.0
	if altitude_m >= planet.atmosphere_height_m:
		return 0.0
	var height: float = maxf(altitude_m, 0.0)
	var density: float = planet.sea_level_density * exp(-height / maxf(planet.scale_height_m, 1.0))
	# Taper the last 15% of the atmosphere so density reaches zero smoothly
	# instead of ending with a step.
	var taper_start: float = planet.atmosphere_height_m * 0.85
	if height > taper_start:
		var t: float = (height - taper_start) / maxf(planet.atmosphere_height_m - taper_start, 1.0)
		density *= 1.0 - smoothstep(0.0, 1.0, t)
	return maxf(density, 0.0)
