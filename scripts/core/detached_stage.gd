class_name DetachedStage
extends RigidBody3D
## A spent stage that has been released from the vessel. It keeps integrating its
## own trajectory with the planet's gravity and atmosphere drag, using Godot's
## rigid-body solver with a custom integrator.
##
## The body lives under the floating origin's surface frame, so its local
## position is measured from the launch site (`origin_eci`), not the planet
## centre. That keeps its coordinates small while it is next to the camera.

var planet: PlanetData
var drag_area_m2: float = 10.0
## Planet-centred position of the surface frame's origin.
var origin_eci: Vector3 = Vector3.ZERO


func _ready() -> void:
	custom_integrator = true
	gravity_scale = 0.0
	collision_layer = 0
	collision_mask = 0
	linear_damp = 0.0
	angular_damp = 0.02
	can_sleep = false
	continuous_cd = false


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if planet == null:
		return
	var step: float = state.step
	var eci_position: Vector3 = origin_eci + position
	var velocity: Vector3 = state.linear_velocity

	velocity += OrbitalMath.gravity_acceleration(eci_position, planet.mu) * step

	var altitude: float = eci_position.length() - planet.radius_m
	var density: float = Atmosphere.density_at(altitude, planet)
	if density > 0.0 and velocity.length_squared() > 0.01:
		var speed: float = velocity.length()
		var deceleration: float = 0.5 * density * speed * speed * drag_area_m2 / maxf(mass, 1.0)
		velocity -= velocity / speed * deceleration * step
		state.angular_velocity *= clampf(1.0 - density * 0.05 * step, 0.5, 1.0)

	state.linear_velocity = velocity
