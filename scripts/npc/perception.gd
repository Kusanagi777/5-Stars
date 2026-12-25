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
## How far away a body on the ground is recognised for what it is.
@export var body_range := 12.0

var awareness := 0.0
var _blind_left := 0.0


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	_blind_left -= delta
	if _blind_left <= 0.0:
		set_process(false)


## Sees nothing at all for a while.
func blind(seconds: float) -> void:
	_blind_left = maxf(_blind_left, seconds)
	awareness = 0.0
	set_process(true)


func can_see(target: Player) -> bool:
	return can_see_point(target.get_aim_point(), minf(view_range, target.hidden_range))


## True if `point` is in range, inside the view cone and not behind a wall.
func can_see_point(point: Vector3, max_range: float) -> bool:
	var to_point := point - global_position
	if _blind_left > 0.0 or to_point.length() > max_range:
		return false
	if (-global_basis.z).angle_to(to_point) > deg_to_rad(fov_degrees) / 2:
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position, point, 1)  # World only.
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty() and not SmokeCloud.blocks(global_position, point)


## The first body in view that nobody has found yet, or null.
func find_body() -> Body:
	for body: Body in get_tree().get_nodes_in_group(&"bodies"):
		if not body.found and not body.carried and can_see_point(body.global_position + Vector3.UP * 0.4, body_range):
			return body
	return null


func update(delta: float, target: Player, suspicious: bool) -> void:
	if suspicious and target != null and can_see(target):
		var closeness := 1.0 - global_position.distance_to(target.global_position) / view_range
		var rate := lerpf(far_multiplier, 1.0, closeness) / notice_time * target.visibility
		awareness = minf(awareness + rate * delta, 1.0)
	else:
		awareness = maxf(awareness - forget_rate * delta, 0.0)
