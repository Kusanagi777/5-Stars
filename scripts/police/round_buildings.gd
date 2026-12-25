class_name RoundBuildings
extends RefCounted
## Ways round the buildings of the real city on foot, for one patch of it.
## Out there no navigation mesh is baked, and heading straight for a door
## round two corners gets an officer nowhere. This lays a grid over the
## patch, with every building's outline marked as blocked, and finds paths
## across that. It takes a few milliseconds to make, so make one for a
## place the police are going to be busy at, not for every step.

const HALF := 90.0
const CELL := 1.5
## How far from a wall a path keeps.
const KEEP_OFF := 0.45
## How far off a blocked spot the nearest open one is looked for, in cells.
const OPEN_WITHIN := 4

var centre := Vector3.ZERO

var _grid := AStarGrid2D.new()


func _init(around: Vector3) -> void:
	centre = around
	var cells := int(HALF * 2.0 / CELL)
	_grid.region = Rect2i(0, 0, cells, cells)
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(around.x - HALF, around.z - HALF)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	var patch := Rect2(_grid.offset, Vector2(HALF, HALF) * 2.0)
	var first := Terrain.chunk_at(patch.position)
	var last := Terrain.chunk_at(patch.end)
	# One more each way: a building belongs to the chunk its middle is in.
	for z in range(first.y - 1, last.y + 2):
		for x in range(first.x - 1, last.x + 2):
			for outline in Buildings.outlines(Vector2i(x, z)):
				_block(outline, patch)


func covers(place: Vector3) -> bool:
	return absf(place.x - centre.x) < HALF - CELL and absf(place.z - centre.z) < HALF - CELL


## The corners to walk to in turn, on the flat, or as near as can be got.
func path(from: Vector3, to: Vector3) -> PackedVector2Array:
	return _grid.get_point_path(_open_cell(from), _open_cell(to), true)


func _block(outline: PackedVector2Array, patch: Rect2) -> void:
	var box := Rect2(outline[0], Vector2.ZERO)
	for corner in outline:
		box = box.expand(corner)
	box = box.grow(KEEP_OFF)
	if not box.intersects(patch):
		return
	var low := _cell(box.position)
	var high := _cell(box.end)
	for walls in Geometry2D.offset_polygon(outline, KEEP_OFF):
		for y in range(low.y, high.y + 1):
			for x in range(low.x, high.x + 1):
				var id := Vector2i(x, y)
				if Geometry2D.is_point_in_polygon(_grid.get_point_position(id), walls):
					_grid.set_point_solid(id)


func _cell(place: Vector2) -> Vector2i:
	var id := Vector2i(((place - _grid.offset) / CELL).round())
	return id.clamp(Vector2i.ZERO, _grid.region.size - Vector2i.ONE)


func _open_cell(place: Vector3) -> Vector2i:
	var id := _cell(Vector2(place.x, place.z))
	var best := id
	var nearest := INF
	if not _grid.is_point_solid(id):
		return id
	for y in range(-OPEN_WITHIN, OPEN_WITHIN + 1):
		for x in range(-OPEN_WITHIN, OPEN_WITHIN + 1):
			var other := id + Vector2i(x, y)
			if not _grid.is_in_boundsv(other) or _grid.is_point_solid(other):
				continue
			var away := _grid.get_point_position(other).distance_to(Vector2(place.x, place.z))
			if away < nearest:
				nearest = away
				best = other
	return best
