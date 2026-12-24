class_name Roads
## The street grid. Five roads run east-west and five north-south. The
## middle one each way is a highway that separates the districts; the rest
## are streets between the blocks of a district. Police cars use the grid
## to find their way, and dispatch uses it to place roadblocks.

## Where the centre line of each road sits, on both axes.
const LINES: Array[float] = [-105.0, -35.0, 42.0, 119.0, 189.0]
## The line that is a highway, on both axes.
const HIGHWAY := 42.0
const STREET_WIDTH := 10.0
const HIGHWAY_WIDTH := 24.0
const FIRST := -105.0
const LAST := 189.0
## The middle of each block, on both axes: two blocks either side of the highway.
const BLOCKS: Array[float] = [-70.0, 0.0, 84.0, 154.0]


## How wide the road on `line` is.
static func width(line: float) -> float:
	return HIGHWAY_WIDTH if is_equal_approx(line, HIGHWAY) else STREET_WIDTH


## True if `point` is on one of the two highways.
static func on_highway(point: Vector3) -> bool:
	return absf(point.x - HIGHWAY) < HIGHWAY_WIDTH / 2 or absf(point.z - HIGHWAY) < HIGHWAY_WIDTH / 2


## The nearest point on any road's centre line.
static func nearest_point(point: Vector3) -> Vector3:
	var x := clampf(point.x, FIRST, LAST)
	var z := clampf(point.z, FIRST, LAST)
	var line_x := _nearest_line(x)
	var line_z := _nearest_line(z)
	if absf(x - line_x) < absf(z - line_z):
		return Vector3(line_x, 0, z)
	return Vector3(x, 0, line_z)


## True if `point` is on a road running north-south rather than east-west.
static func runs_north_south(point: Vector3) -> bool:
	return absf(point.x - _nearest_line(point.x)) < absf(point.z - _nearest_line(point.z))


## The way along the roads from `from` to `to`, as a list of points that
## starts on the road nearest `from` and ends on the road nearest `to`.
static func route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var start := nearest_point(from)
	var end := nearest_point(to)
	var points := PackedVector3Array([start])
	var start_ns := runs_north_south(start)
	var end_ns := runs_north_south(end)
	if start_ns and end_ns:
		if not is_equal_approx(start.x, end.x):
			# Along to a cross street, across, then along the other road.
			var cross := _line_between(start.z, end.z)
			points.append(Vector3(start.x, 0, cross))
			points.append(Vector3(end.x, 0, cross))
	elif not start_ns and not end_ns:
		if not is_equal_approx(start.z, end.z):
			var cross := _line_between(start.x, end.x)
			points.append(Vector3(cross, 0, start.z))
			points.append(Vector3(cross, 0, end.z))
	elif start_ns:
		points.append(Vector3(start.x, 0, end.z))
	else:
		points.append(Vector3(end.x, 0, start.z))
	points.append(end)
	return points


## The point `distance` metres along the route from `from` to `to`.
static func ahead(from: Vector3, to: Vector3, distance: float) -> Vector3:
	var points := route(from, to)
	var left := distance
	for index in range(1, points.size()):
		var step := points[index - 1].distance_to(points[index])
		if step >= left and step > 0.0:
			return points[index - 1].move_toward(points[index], left)
		left -= step
	return points[points.size() - 1]


## How far it is along the roads from `from` to `to`.
static func distance(from: Vector3, to: Vector3) -> float:
	var points := route(from, to)
	var total := 0.0
	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
	return total


## Every stretch of road between two junctions: its middle, the direction
## it runs in and how wide it is.
static func stretches() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for line in LINES:
		for index in LINES.size() - 1:
			var middle := (LINES[index] + LINES[index + 1]) / 2
			found.append({"centre": Vector3(middle, 0, line), "along": Vector3.RIGHT, "width": width(line)})
			found.append({"centre": Vector3(line, 0, middle), "along": Vector3.BACK, "width": width(line)})
	return found


## Every junction in the grid.
static func junctions() -> PackedVector3Array:
	var found := PackedVector3Array()
	for x in LINES:
		for z in LINES:
			found.append(Vector3(x, 0, z))
	return found


static func _nearest_line(value: float) -> float:
	var best := LINES[0]
	for line in LINES:
		if absf(value - line) < absf(value - best):
			best = line
	return best


## The cross street to use between two positions along parallel roads: one
## that lies between them if there is one, else the nearest to the start.
static func _line_between(from: float, to: float) -> float:
	var best := _nearest_line(from)
	var best_cost := INF
	for line in LINES:
		var cost := absf(from - line) + absf(to - line)
		if cost < best_cost:
			best = line
			best_cost = cost
	return best
