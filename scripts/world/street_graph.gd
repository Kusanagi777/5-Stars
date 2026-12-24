class_name StreetGraph
## How the real city's roads join, for traffic, police cars and people on
## foot to follow. Made by tools/make_chongqing.py from the same street data
## as the roads themselves: every road point, and the arcs from each to the
## next. A one-way street has arcs one way only. The old hand-built centre
## is not in it; the ring road round the centre is.

const DATA := "res://assets/chongqing/graph.bin"
const BRIDGE := 1
const TUNNEL := 2
const TWO_WAY := 4
## The ring road round the old centre: inside it the old street grid rules.
const CENTRE_MIN := -134.0
const CENTRE_MAX := 218.0
## A route search gives up after looking at this many points.
const SEARCH_LIMIT := 3000

static var count := 0
static var _points := PackedFloat32Array()
static var _first := PackedInt32Array()
static var _far := PackedInt32Array()
static var _widths := PackedFloat32Array()
static var _flags := PackedByteArray()
static var _squares: Dictionary[Vector2i, Vector2i] = {}
static var _square := 64.0
static var _loaded := false


static func load_data() -> void:
	if _loaded:
		return
	_loaded = true
	var bytes := FileAccess.get_file_as_bytes(DATA)
	if bytes.size() < 20:
		push_error("StreetGraph: %s is missing; run tools/make_chongqing.py" % DATA)
		return
	count = bytes.decode_u32(4)
	var arcs := bytes.decode_u32(8)
	var squares := bytes.decode_u32(12)
	_square = bytes.decode_float(16)
	var at := 20
	_points = bytes.slice(at, at + count * 12).to_float32_array()
	at += count * 12
	_first = bytes.slice(at, at + (count + 1) * 4).to_int32_array()
	at += (count + 1) * 4
	_far = bytes.slice(at, at + arcs * 4).to_int32_array()
	at += arcs * 4
	_widths = bytes.slice(at, at + arcs * 4).to_float32_array()
	at += arcs * 4
	_flags = bytes.slice(at, at + arcs)
	at += arcs
	for index in squares:
		var entry := at + index * 12
		_squares[Vector2i(bytes.decode_s16(entry), bytes.decode_s16(entry + 2))] = Vector2i(
			bytes.decode_u32(entry + 4), bytes.decode_u32(entry + 8))


## True inside the ring road, where the old centre's own streets are.
static func in_centre(point: Vector3) -> bool:
	return point.x > CENTRE_MIN and point.x < CENTRE_MAX and point.z > CENTRE_MIN and point.z < CENTRE_MAX


static func point(index: int) -> Vector3:
	return Vector3(_points[index * 3], _points[index * 3 + 1], _points[index * 3 + 2])


## The arcs leaving a point, as indices for `arc_end`, `arc_half_width`
## and `arc_flags`.
static func arcs_from(index: int) -> Array:
	return range(_first[index], _first[index + 1])


static func arc_end(arc: int) -> int:
	return _far[arc]


static func arc_half_width(arc: int) -> float:
	return _widths[arc]


static func arc_flags(arc: int) -> int:
	return _flags[arc]


## Every road point between `nearest` and `farthest` metres of a place.
static func points_around(place: Vector3, nearest: float, farthest: float) -> PackedInt32Array:
	load_data()
	var found := PackedInt32Array()
	var low := Vector2i(floori((place.x - farthest) / _square), floori((place.z - farthest) / _square))
	var high := Vector2i(floori((place.x + farthest) / _square), floori((place.z + farthest) / _square))
	for column in range(low.x, high.x + 1):
		for row in range(low.y, high.y + 1):
			var square: Vector2i = _squares.get(Vector2i(column, row), Vector2i.ZERO)
			for index in range(square.x, square.x + square.y):
				var distance := point(index).distance_to(place)
				if distance >= nearest and distance <= farthest:
					found.append(index)
	return found


## The road point nearest a place, or -1 if none is within `reach` metres.
static func nearest(place: Vector3, reach := 80.0) -> int:
	var best := -1
	var best_distance := INF
	for index in points_around(place, 0.0, reach):
		var distance := point(index).distance_squared_to(place)
		if distance < best_distance:
			best = index
			best_distance = distance
	return best


## Where to be on the road when driving or walking from `from` along
## `arc`: `aside` metres to the right of its middle at the far end.
static func beside(from: int, arc: int, aside: float) -> Vector3:
	var start := point(from)
	var end := point(_far[arc])
	var along := end - start
	along.y = 0.0
	if along.is_zero_approx():
		return end
	along = along.normalized()
	return end + Vector3(-along.z, 0.0, along.x) * aside


## How far to keep right of the middle when driving along an arc.
static func lane(arc: int) -> float:
	return _widths[arc] / 2.0 if _flags[arc] & TWO_WAY else 0.0


## The road points to pass, in order, to drive from one point to another
## the legal way round. Empty if there is no way within reach, which is
## as far as looking at `limit` points gets.
static func route(from: int, to: int, limit := SEARCH_LIMIT) -> PackedInt32Array:
	load_data()
	var found := PackedInt32Array()
	if from < 0 or to < 0:
		return found
	var goal := point(to)
	var came_from: Dictionary[int, int] = {from: -1}
	var cost: Dictionary[int, float] = {from: 0.0}
	# A heap of [estimated total, point], smallest first.
	var open: Array[Vector2] = [Vector2(point(from).distance_to(goal), from)]
	var looked := 0
	while not open.is_empty() and looked < limit:
		var current := int(_pop(open).y)
		looked += 1
		if current == to:
			while current != -1:
				found.append(current)
				current = came_from[current]
			found.reverse()
			return found
		var here := point(current)
		for arc in range(_first[current], _first[current + 1]):
			var next := _far[arc]
			var there := point(next)
			var so_far: float = cost[current] + here.distance_to(there)
			if so_far < cost.get(next, INF):
				cost[next] = so_far
				came_from[next] = current
				_push(open, Vector2(so_far + there.distance_to(goal), next))
	return found


static func _push(heap: Array[Vector2], entry: Vector2) -> void:
	heap.append(entry)
	var at := heap.size() - 1
	while at > 0:
		var parent := (at - 1) / 2
		if heap[parent].x <= heap[at].x:
			break
		var held := heap[parent]
		heap[parent] = heap[at]
		heap[at] = held
		at = parent


static func _pop(heap: Array[Vector2]) -> Vector2:
	var top := heap[0]
	var last: Vector2 = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = last
	var at := 0
	while true:
		var left := at * 2 + 1
		var smallest := at
		if left < heap.size() and heap[left].x < heap[smallest].x:
			smallest = left
		if left + 1 < heap.size() and heap[left + 1].x < heap[smallest].x:
			smallest = left + 1
		if smallest == at:
			break
		var held := heap[smallest]
		heap[smallest] = heap[at]
		heap[at] = held
		at = smallest
	return top
