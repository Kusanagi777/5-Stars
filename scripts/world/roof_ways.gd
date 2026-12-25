class_name RoofWays
extends Node3D
## Puts drainpipes and fire escapes up the walls of the real city, so its
## roofs can be used as streets of their own. A building gets one if it is
## no taller than `TALLEST` and has a wall with open ground in front of it.
## It is always the same wall, and only those near the player are in the
## world. Banks have none, nor does anything around a final job: those are
## meant to be got into the hard way. Now and then a crate has been hidden
## on the roof.

const CHECK_EVERY := 0.5
const NEAR := 75.0
const FORGET := 110.0
## The most put up in one go, so that none is felt as a hitch.
const AT_ONCE := 4
const TALLEST := 20.0
## Anything lower can be jumped at and climbed.
const LOWEST := 2.6
## From this high it may be a fire escape, if there is room for one.
const ESCAPE_FROM := 8.0
const HEIST_KEEPS_CLEAR := 80.0
const WALL_NEEDED := 1.6
## The room in front of the wall a climber needs, and a fire escape.
const PIPE_ROOM := Vector3(1.0, 0.0, 1.0)
const ESCAPE_ROOM := Vector3(4.2, 0.0, 1.2)
const CRATE_ONE_IN := 24
const CRATE_INSIDE := 2.0

var _terrain: Terrain
var _wait := 0.0
# What was put up, by building. Null where there was nowhere for it.
var _up: Dictionary[Vector3i, Node3D] = {}
var _where: Dictionary[Vector3i, Vector3] = {}


func _init(terrain: Terrain) -> void:
	_terrain = terrain
	name = "RoofWays"


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		tend(player.global_position)


func tend(centre: Vector3, at_once := AT_ONCE) -> void:
	for id: Vector3i in _up.keys():
		if _flat(_where[id], centre) > FORGET:
			if _up[id] != null:
				_up[id].queue_free()
			_up.erase(id)
			_where.erase(id)
	var waiting := _terrain.roofs_near(centre, NEAR).filter(func(roof: Dictionary) -> bool: return not _up.has(roof.id))
	waiting.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _flat(_corner(a), centre) < _flat(_corner(b), centre))
	for roof: Dictionary in waiting.slice(0, at_once):
		_where[roof.id] = _corner(roof)
		_up[roof.id] = _put_up(roof)


static func _corner(roof: Dictionary) -> Vector3:
	var corner: Vector2 = roof.outline[0]
	return Vector3(corner.x, roof.top, corner.y)


static func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


## A way up a building, with whatever is hidden on its roof, or null.
func _put_up(roof: Dictionary) -> Node3D:
	if roof.occupant == Interiors.BANK:
		return null
	for job: Node3D in get_tree().get_nodes_in_group(&"heists"):
		if _flat(job.global_position, _corner(roof)) < HEIST_KEEPS_CLEAR:
			return null
	var outline: PackedVector2Array = roof.outline
	var pick := absi(hash(roof.id))
	for turn in outline.size():
		var edge := (pick + turn) % outline.size()
		if edge == roof.door_edge:
			continue
		var a := outline[edge]
		var b := outline[(edge + 1) % outline.size()]
		if a.distance_to(b) < WALL_NEEDED:
			continue
		for share: float in [0.5, 0.2, 0.8]:
			var along := (b - a).normalized()
			var spot := a.lerp(b, share)
			var made := _try_wall(Vector3(spot.x, roof.top, spot.y), Vector3(along.y, 0, -along.x), pick)
			if made != null:
				made.roof = outline
				if pick / 7 % CRATE_ONE_IN == 0:
					_hide_crate(made, roof, pick)
				return made
	return null


## Puts a pipe or a fire escape up to `edge`, a point on the lip of a roof
## whose wall faces `out`, if there is room and open ground below.
func _try_wall(edge: Vector3, out: Vector3, pick: int) -> Ladder:
	var space := get_world_3d().direct_space_state
	var stand := edge + out * Ladder.STAND_OFF
	# From high above, so that a neighbour or a bridge in the way is met first.
	var foot := space.intersect_ray(PhysicsRayQueryParameters3D.create(stand + Vector3.UP * 150.0, stand + Vector3.DOWN * (TALLEST + 1.0), 1))
	if foot.is_empty() or (foot["normal"] as Vector3).y < 0.7:
		return null
	var ground: Vector3 = foot["position"]
	var height := edge.y - ground.y
	if height < LOWEST or height > TALLEST or ground.y > Terrain.height_at(stand.x, stand.z) + 1.0:
		return null
	# Somewhere to stand at the top.
	var inside := edge - out * 0.9
	var top := space.intersect_ray(PhysicsRayQueryParameters3D.create(inside + Vector3.UP * 3.0, inside + Vector3.DOWN * 0.5, 1))
	if top.is_empty() or absf((top["position"] as Vector3).y - edge.y) > 0.1:
		return null
	var facing := Basis(Vector3.UP, atan2(out.x, out.z))
	var foot_at := Vector3(edge.x, ground.y, edge.z)
	if not _is_clear(space, foot_at, facing, PIPE_ROOM, height):
		return null
	var kind := Ladder.Kind.PIPE
	if height >= ESCAPE_FROM and pick / 3 % 2 == 0 and _is_clear(space, foot_at, facing, ESCAPE_ROOM, height):
		kind = Ladder.Kind.FIRE_ESCAPE
	var way := Ladder.create(height, kind)
	way.transform = Transform3D(facing, foot_at)
	add_child(way)
	return way


func _is_clear(space: PhysicsDirectSpaceState3D, foot: Vector3, facing: Basis, room: Vector3, height: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(room.x, height, room.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Off the wall, and off the ground, which may slope.
	query.transform = Transform3D(facing, foot + facing.z * (0.15 + room.z / 2) + Vector3.UP * (height / 2 + 0.6))
	query.collision_mask = 1
	return space.intersect_shape(query, 1).is_empty()


## In from the edge, on whichever way up goes with it, so that it comes
## and goes with that.
func _hide_crate(way: Ladder, roof: Dictionary, pick: int) -> void:
	var outline: PackedVector2Array = roof.outline
	var middle := Vector2.ZERO
	for corner in outline:
		middle += corner / outline.size()
	var from := Vector2(way.global_position.x, way.global_position.z)
	var at := from + (middle - from).limit_length(maxf(from.distance_to(middle) * 0.8, CRATE_INSIDE))
	if not Geometry2D.is_point_in_polygon(at, outline):
		return
	var id: Vector3i = roof.id
	var tier := clampi(int(way.height / 7.0), 0, Catalogue.CRATE_GEAR.size() - 1)
	var crate := WeaponCrate.create("roof/%d_%d_%d" % [id.x, id.y, id.z], tier)
	way.add_child(crate)
	crate.global_position = Vector3(at.x, roof.top, at.y)
	crate.global_rotation = Vector3(0, pick % 6, 0)
