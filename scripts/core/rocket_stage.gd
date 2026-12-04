class_name RocketStage
extends RefCounted
## One stage of the vehicle: the parts that burn together, its engine(s), its
## propellant pool and the decoupler that releases it.

var index: int = 0
var parts: Array[RocketPart] = []
var engines: Array[EnginePart] = []
## Every part that carries propellant, including strap-on boosters.
var tanks: Array[RocketPart] = []
var decoupler: DecouplerPart = null

var fuel_remaining_kg: float = 0.0
var fuel_capacity_kg: float = 0.0
var ignited: bool = false
var separated: bool = false


## Called once the parts have been registered.
func initialise() -> void:
	fuel_capacity_kg = 0.0
	for tank in tanks:
		fuel_capacity_kg += tank.fuel_remaining_kg
	fuel_remaining_kg = fuel_capacity_kg
	if engines.is_empty():
		ignited = false


## Total thrust available at the given ambient pressure ratio, in newtons.
func get_thrust_n(pressure_ratio: float) -> float:
	var total: float = 0.0
	for engine in engines:
		total += engine.get_thrust_n(pressure_ratio)
	return total


## Mass-flow weighted specific impulse of the stage at the given pressure ratio.
func get_isp(pressure_ratio: float) -> float:
	var thrust_total: float = 0.0
	var mass_flow_total: float = 0.0
	for engine in engines:
		var isp: float = engine.get_isp(pressure_ratio)
		if isp <= 0.0:
			continue
		var thrust: float = engine.get_thrust_n(pressure_ratio)
		thrust_total += thrust
		mass_flow_total += thrust / (isp * OrbitalMath.G0)
	if mass_flow_total <= 0.0:
		return 0.0
	return thrust_total / (mass_flow_total * OrbitalMath.G0)


## Effective drag area contributed by the stage's parts.
func drag_area_m2() -> float:
	var total: float = 0.0
	for part in parts:
		total += part.get_drag_area()
	return total


## Drains propellant proportionally from the stage's tanks.
func consume_fuel(amount_kg: float) -> void:
	if amount_kg <= 0.0 or fuel_remaining_kg <= 0.0:
		return
	var fraction: float = clampf(amount_kg / fuel_remaining_kg, 0.0, 1.0)
	for tank in tanks:
		tank.fuel_remaining_kg *= 1.0 - fraction
	fuel_remaining_kg = maxf(fuel_remaining_kg - amount_kg, 0.0)
