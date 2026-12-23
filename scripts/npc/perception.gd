class_name Perception
extends Node3D
## An NPC's eyes. `awareness` climbs from 0 to 1 while the player is in view
## doing something suspicious, and falls back when they are not. This node
## looks along its own -Z axis.

@export var view_range := 16.0
@export var fov_degrees := 110.0
## Seconds to fully notice a standing player at point-blank range.
@export var notice_time := 0.8
## How much slower noticing is at the edge of the view range.
@export var far_multiplier := 0.3
## Awareness lost per second when the player is out of view.
@export var forget_rate := 0.4

var awareness := 0.0


func can_see(target: Player) -> bool:
	var aim := target.get_aim_point()
	var to_target := aim - global_position
	if to_target.length() > view_range:
		return false
	if (-global_basis.z).angle_to(to_target) > deg_to_rad(fov_degrees) / 2:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position, aim, 1)  # World only.
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func update(delta: float, target: Player, suspicious: bool) -> void:
	if suspicious and target != null and can_see(target):
		var closeness := 1.0 - global_position.distance_to(target.global_position) / view_range
		var rate := lerpf(far_multiplier, 1.0, closeness) / notice_time * target.visibility
		awareness = minf(awareness + rate * delta, 1.0)
	else:
		awareness = maxf(awareness - forget_rate * delta, 0.0)
