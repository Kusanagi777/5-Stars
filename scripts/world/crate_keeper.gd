class_name CrateKeeper
extends Node3D
## Puts out the crates hidden along the real city's streets. There is one
## at the side of about every fiftieth road point, always the same ones,
## and only those near the player are in the world.

const CHECK_EVERY := 1.0
const NEAR := 90.0
const FORGET := 130.0
const ONE_IN := 50
## How far off the edge of the road one lies, nearest first.
const ASIDE: Array[float] = [1.4, 2.4, 3.6]

var _wait := 0.0
# The crates put out, by road point. Null where there was no room for one.
var _out: Dictionary[int, WeaponCrate] = {}


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		tend(player.global_position)


func tend(centre: Vector3) -> void:
	for index: int in _out.keys():
		if StreetGraph.point(index).distance_to(centre) > FORGET:
			if _out[index] != null:
				_out[index].queue_free()
			_out.erase(index)
	for index in StreetGraph.points_around(centre, 0.0, NEAR):
		if has_crate(index) and not _out.has(index) and _is_ground_there(index):
			_out[index] = _put_out(index)


## The ground is put out piece by piece too, and may not be there yet.
func _is_ground_there(index: int) -> bool:
	var road := StreetGraph.point(index)
	return not get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(road + Vector3.UP * 2.0, road + Vector3.DOWN * 3.0, 1)).is_empty()


static func has_crate(index: int) -> bool:
	return posmod(hash(index * 7 + 3), ONE_IN) == 0


## A crate beside a road point, on clear ground, or null if there is none.
func _put_out(index: int) -> WeaponCrate:
	var space := get_world_3d().direct_space_state
	for arc: int in StreetGraph.arcs_from(index):
		if StreetGraph.arc_flags(arc) & (StreetGraph.BRIDGE | StreetGraph.TUNNEL) != 0:
			return null
		var here := StreetGraph.point(index)
		var along := (StreetGraph.point(StreetGraph.arc_end(arc)) - here) * Vector3(1, 0, 1)
		if along.length() < 0.1:
			continue
		var right := along.normalized().cross(Vector3.UP)
		for side: float in [1.0, -1.0]:
			for aside in ASIDE:
				var spot := here + right * side * (StreetGraph.arc_half_width(arc) + aside)
				var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 2.0, spot + Vector3.DOWN * 3.0, 1))
				if hit.is_empty() or (hit["normal"] as Vector3).y < 0.9:
					continue
				var ground: Vector3 = hit["position"]
				if not _is_clear(space, ground):
					continue
				var crate := WeaponCrate.create("city/%d" % index, posmod(hash(index), Catalogue.CRATE_GEAR.size()))
				add_child(crate)
				crate.global_position = ground
				crate.rotation.y = atan2(-right.x * side, -right.z * side)
				return crate
	return null


func _is_clear(space: PhysicsDirectSpaceState3D, ground: Vector3) -> bool:
	var room := BoxShape3D.new()
	room.size = Vector3(1.3, 0.9, 1.3)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = room
	query.transform.origin = ground + Vector3.UP * 0.85
	query.collision_mask = 1
	return space.intersect_shape(query, 1).is_empty()
