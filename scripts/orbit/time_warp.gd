class_name TimeWarp
extends RefCounted
## Time warp ladder and the thresholds that decide how a step is integrated.
##
## Up to `PHYSICAL_LIMIT` the vehicle is stepped with the full physics model
## (thrust, drag, staging). At `ON_RAILS_FROM` and above the same state is
## propagated analytically on a Keplerian rail, which is what makes a lunar or
## interplanetary coast safe at 10,000x.

## The ladder reaches a million times real time, which is what an interplanetary
## coast needs. The system is at Spaceflight Simulator's 1:20 scale, so a Mars
## transfer is roughly 55 days, and at 1,000,000x that is a few seconds of
## flying instead of an hour.
const STEPS: Array[int] = [1, 5, 50, 1000, 10000, 100000, 1000000]
## Largest warp that still runs the physical integrator.
const PHYSICAL_LIMIT := 5
## Smallest warp that runs the on-rails propagator.
const ON_RAILS_FROM := 50


## Nearest supported warp step to `value`.
static func clamp_step(value: int) -> int:
	var best: int = STEPS[0]
	var best_delta: int = absi(value - best)
	for step in STEPS:
		var delta: int = absi(value - step)
		if delta < best_delta:
			best = step
			best_delta = delta
	return best


## Display label, e.g. "1x" or "10000x".
static func label(value: int) -> String:
	if value <= 1:
		return "1x"
	return "%dx" % value


## Next faster step, saturating at the top of the ladder.
static func faster(value: int) -> int:
	for step in STEPS:
		if step > value:
			return step
	return STEPS[STEPS.size() - 1]


## Next slower step, saturating at 1x.
static func slower(value: int) -> int:
	var result: int = STEPS[0]
	for step in STEPS:
		if step >= value:
			break
		result = step
	return result
