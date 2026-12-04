# Project: Realistic 3D Rocket Simulator (Godot 4.7 / Xogot iPadOS)

## Engine & Platform Rules
- Target **Godot 4.7** running on **Xogot (iPadOS)**.
- Use **strictly typed GDScript only** (`class_name`, explicit parameter and return types). Never use C#, `.NET`, or native C++ GDExtensions.
- Keep all systems modular and data-driven using custom `Resource` scripts (`PartData`, `PlanetData`) so new rockets and planets can be added without rewriting core flight code.
- Support both **touch controls** (on-screen throttle slider, virtual gimbal joystick, stage button) and keyboard/controller input.

## Folder Structure
- `res://scenes/main/` — Main game state switcher (VAB, Launchpad, Map View)
- `res://scenes/parts/` — Individual modular rocket part scenes (`.tscn`)
- `res://scenes/planets/` — Earth, Moon, Mars, and orbital body scenes
- `res://scripts/core/` — Floating origin manager, orbital propagator, staging controller
- `res://scripts/parts/` — Base `RocketPart` class and specialized `EnginePart`, `FuelTankPart`, `DecouplerPart`, `CommandPodPart`
- `res://resources/parts/` — `.tres` data files for real-world parts (Merlin 1D, Raptor, Falcon 9 tanks, Saturn V F-1, etc.)
- `res://ui/` — Flight HUD (navball, altitude, velocity, delta-v, staging bar) and VAB part picker

## Physics & Architecture Rules
- **Floating Origin:** Keep the active rocket within 1,000 meters of `(0, 0, 0)`. Shift celestial bodies and world coordinates relative to the rocket to prevent 3D floating-point jitter at orbital distances.
- **Rocket Physics:** Calculate total vessel mass dynamically every physics frame (`dry_mass + remaining_fuel_mass`). Compute fuel burn rate from `thrust / (isp * 9.81)`.
- **Clean Scene Edits:** Prefer building nodes and wiring signals in GDScript or clean `.tscn` files with valid `uid://` headers and zero external missing dependencies.