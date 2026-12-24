class_name MapChart
extends RefCounted
## The drawn map of the city: flat shapes of the streets and buildings, made
## from the same data as the city itself, one terrain chunk at a time and
## only when a map first shows that chunk. Shapes are in metres, x east and
## y south, and are shared by the full map and the minimap.

## Stands for the old hand-built centre, which is not in the city data.
const CENTRE_KEY := Vector2i(32767, 0)
## Time spent drawing new chunks each frame, in microseconds.
const BUDGET := 4000

const COLOR_BUILDING := Color(0.37, 0.39, 0.42)
const COLOR_ROAD := Color(0.72, 0.73, 0.74)
const COLOR_MAIN_ROAD := Color(0.9, 0.79, 0.56)
const COLOR_BRIDGE := Color(0.86, 0.87, 0.88)
const COLOR_TUNNEL := Color(0.45, 0.47, 0.52)
const COLOR_FOOTPATH := Color(0.56, 0.57, 0.55)
## Roads with a half width over this are drawn as main roads.
const MAIN_ROAD_FROM := 6.0
## Alpha that tells the road shader which strips are footpaths.
const FOOTPATH_MARK := 0.5

## Goes up each time something new has been drawn.
static var revision := 0
## Chunk key -> [buildings mesh, roads mesh], either of which can be null.
static var _drawn: Dictionary[Vector2i, Array] = {}
static var _wanted: Dictionary[Vector2i, bool] = {}


## A chunk's [buildings, roads], or an empty list if it is not drawn yet,
## in which case it is put on the list for `work`.
static func shapes(key: Vector2i) -> Array:
	if _drawn.has(key):
		return _drawn[key]
	_wanted[key] = true
	return []


## Draws some of what is wanted. Call every frame while a map shows.
static func work(tree: SceneTree) -> void:
	if _wanted.is_empty():
		return
	var until := Time.get_ticks_usec() + BUDGET
	for key: Vector2i in _wanted.keys():
		if key == CENTRE_KEY:
			var block := tree.get_first_node_in_group(&"city_block")
			if block == null:
				continue
			_drawn[key] = _draw_centre(block.get(&"footprints"))
		else:
			_drawn[key] = [_buildings(Buildings.outlines(key)), _roads(Streets.runs(key))]
		_wanted.erase(key)
		revision += 1
		if Time.get_ticks_usec() > until:
			break


static func _draw_centre(footprints: Array[Rect2]) -> Array:
	var outlines: Array[PackedVector2Array] = []
	for rect in footprints:
		outlines.append(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y),
			rect.end, Vector2(rect.position.x, rect.end.y)]))
	var runs: Array[Dictionary] = []
	for line in Roads.LINES:
		var half := Roads.width(line) / 2.0
		for along_x: bool in [true, false]:
			var points := PackedVector3Array()
			for end: float in [StreetGraph.CENTRE_MIN, StreetGraph.CENTRE_MAX]:
				points.append(Vector3(end, 0, line) if along_x else Vector3(line, 0, end))
			runs.append({"bridge": false, "tunnel": false, "foot": false, "half_width": half, "points": points})
	return [_buildings(outlines), _roads(runs)]


static func _buildings(outlines: Array[PackedVector2Array]) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	for outline in outlines:
		for index in Geometry2D.triangulate_polygon(outline):
			vertices.append(outline[index])
			colors.append(COLOR_BUILDING)
	return _mesh(vertices, colors, PackedVector2Array())


## Each road is a strip whose points all start on its middle line, with UV
## saying how far out to move them, so the shader can keep roads visible
## when the map is zoomed far out.
static func _roads(runs: Array[Dictionary]) -> ArrayMesh:
	var vertices := PackedVector2Array()
	var colors := PackedColorArray()
	var sides := PackedVector2Array()
	# What passes underneath is drawn first.
	runs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _level(a) < _level(b))
	for run in runs:
		var half: float = run.half_width
		var color := COLOR_MAIN_ROAD if half > MAIN_ROAD_FROM else COLOR_ROAD
		if run.foot:
			color = Color(COLOR_FOOTPATH, FOOTPATH_MARK)
		elif run.tunnel:
			color = COLOR_TUNNEL
		elif run.bridge and half <= MAIN_ROAD_FROM:
			color = COLOR_BRIDGE
		var points := PackedVector2Array()
		for point: Vector3 in run.points:
			var spot := Vector2(point.x, point.z)
			if points.is_empty() or spot.distance_squared_to(points[-1]) > 0.01:
				points.append(spot)
		if points.size() < 2:
			continue
		var last := points.size() - 1
		var outs := PackedVector2Array()
		for index in points.size():
			var before := (points[index] - points[maxi(index - 1, 0)]).normalized()
			var after := (points[mini(index + 1, last)] - points[index]).normalized()
			var along := (before + after).normalized()
			if along == Vector2.ZERO:
				along = after
			outs.append(along.orthogonal() * half)
		# Run the ends on a little, to close the gaps at junctions.
		points[0] += (points[0] - points[1]).normalized() * half * 0.6
		points[last] += (points[last] - points[last - 1]).normalized() * half * 0.6
		for index in last:
			for corner: Vector2i in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1), Vector2i(0, 1), Vector2i(1, -1), Vector2i(0, -1)]:
				vertices.append(points[index + corner.x])
				sides.append(outs[index + corner.x] * corner.y)
				colors.append(color)
	return _mesh(vertices, colors, sides)


static func _level(run: Dictionary) -> int:
	if run.tunnel:
		return 0
	if run.foot:
		return 1
	return 3 if run.bridge else 2


static func _mesh(vertices: PackedVector2Array, colors: PackedColorArray, uvs: PackedVector2Array) -> ArrayMesh:
	if vertices.is_empty():
		return null
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	if not uvs.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
