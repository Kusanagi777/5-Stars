extends Node
## Autoload "Gps". The way by road from the player to the marker they are
## tracking, for the maps to draw. It is worked out in the background, as
## it can cross the whole city, and again whenever the player leaves it.

## Leaving the route by this many metres finds a new one.
const OFF_ROUTE := 35.0
## Least seconds between looking for routes, and how often the way already
## covered is cut off the start.
const SEARCH_EVERY := 2.0
const TRIM_EVERY := 0.1
## How many road points a search may look at: enough for the whole city.
const SEARCH_LIMIT := 200000
## How far a place can be from a road and still be routed to.
const ROAD_REACH := 250.0
## Other road points tried if the nearest cannot be reached, such as one on
## a yard's own road, and how far apart they are.
const TRIES := 4
const TRY_APART := 30.0
const NEAR_ENOUGH := 25.0
## How many stretches ahead the player might have got to since last time.
const LOOK_AHEAD := 40

## The route left to go as points on the map, starting beside the player.
## Empty with no marker tracked or no road to it.
var path := PackedVector2Array()
## Its length in metres.
var length := 0.0

var _route := PackedVector2Array()
# The length of the route from each of its points to the end.
var _left := PackedFloat32Array()
var _passed := 0
var _goal: CityMap.Marker
var _task := -1
var _task_goal: CityMap.Marker
var _found := PackedVector2Array()
var _search_wait := 0.0
var _trim_wait := 0.0


func _ready() -> void:
	CityMap.markers_changed.connect(_on_markers_changed)


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)


func _process(delta: float) -> void:
	_search_wait = maxf(_search_wait - delta, 0.0)
	_trim_wait -= delta
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		if _task_goal == _goal:
			_take(_found)
	if _goal == null or _trim_wait > 0.0:
		return
	_trim_wait = TRIM_EVERY
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var strayed := _trim(CityMap.flat(player.global_position)) > OFF_ROUTE
	if strayed and _task < 0 and _search_wait <= 0.0:
		_search_wait = SEARCH_EVERY
		_task_goal = _goal
		StreetGraph.load_data()
		_task = WorkerThreadPool.add_task(_search.bind(player.global_position,
			Terrain.on_ground(Vector3(_goal.at.x, 0.0, _goal.at.y))), false, "Route to marker")


## The way by road between two places, or nothing if there is none. Slow
## over a long distance: this is what runs in the background.
static func find(from: Vector3, to: Vector3) -> PackedVector2Array:
	var from_centre := StreetGraph.in_centre(from)
	var to_centre := StreetGraph.in_centre(to)
	if from_centre and to_centre:
		return _flat(Roads.route(from, to))
	if from_centre:
		var gate := _gate(from, to)
		var beyond := _by_street(gate, to)
		return _flat(Roads.route(from, gate)) + beyond if not beyond.is_empty() else beyond
	if to_centre:
		var gate := _gate(to, from)
		var before := _by_street(from, gate)
		return before + _flat(Roads.route(gate, to)) if not before.is_empty() else before
	return _by_street(from, to)


func _search(from: Vector3, to: Vector3) -> void:
	_found = find(from, to)


func _on_markers_changed() -> void:
	if CityMap.tracked != _goal:
		_goal = CityMap.tracked
		_search_wait = 0.0
		_take(PackedVector2Array())


func _take(route: PackedVector2Array) -> void:
	_route = route
	_passed = 0
	_left.resize(route.size())
	var total := 0.0
	for index in range(route.size() - 1, -1, -1):
		if index < route.size() - 1:
			total += route[index].distance_to(route[index + 1])
		_left[index] = total
	path = PackedVector2Array()
	length = 0.0
	_trim_wait = 0.0


## Drops the part of the route behind the player. Returns how far they are
## from it.
func _trim(here: Vector2) -> float:
	var best := INF
	var nearest := Vector2.ZERO
	var at := _passed
	for index in range(_passed, mini(_passed + LOOK_AHEAD, _route.size() - 1)):
		var spot := Geometry2D.get_closest_point_to_segment(here, _route[index], _route[index + 1])
		if spot.distance_to(here) < best:
			best = spot.distance_to(here)
			nearest = spot
			at = index
	if best == INF:
		return INF
	_passed = at
	path = PackedVector2Array([nearest]) + _route.slice(at + 1)
	length = nearest.distance_to(_route[at + 1]) + _left[at + 1]
	return best


## Where the old centre's streets meet the ring road round it, on the best
## side for going from `inside` to `outside`.
static func _gate(inside: Vector3, outside: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_length := INF
	for line in Roads.LINES:
		for edge: float in [StreetGraph.CENTRE_MIN, StreetGraph.CENTRE_MAX]:
			for gate: Vector3 in [Vector3(edge, 0.0, line), Vector3(line, 0.0, edge)]:
				var way := Roads.distance(inside, gate) + gate.distance_to(outside)
				if way < best_length:
					best = gate
					best_length = way
	return best


static func _by_street(from: Vector3, to: Vector3) -> PackedVector2Array:
	var starts := _road_points(from)
	var ends := _road_points(to)
	for attempt in maxi(starts.size(), ends.size()):
		if starts.is_empty() or ends.is_empty():
			break
		var points := StreetGraph.route(starts[mini(attempt, starts.size() - 1)],
			ends[mini(attempt, ends.size() - 1)], SEARCH_LIMIT)
		if not points.is_empty():
			var route := PackedVector2Array()
			for index in points:
				route.append(CityMap.flat(StreetGraph.point(index)))
				# Pulling up across the road from it is near enough: no need
				# to go on and turn round to reach the nearer side.
				if route[-1].distance_to(CityMap.flat(StreetGraph.point(points[-1]))) < NEAR_ENOUGH:
					break
			return route
	return PackedVector2Array()


## The road points nearest a place, nearest first and spread out a little.
static func _road_points(place: Vector3) -> PackedInt32Array:
	var near: Array[Vector2] = []
	for index in StreetGraph.points_around(place, 0.0, ROAD_REACH):
		near.append(Vector2(StreetGraph.point(index).distance_squared_to(place), index))
	near.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	var found := PackedInt32Array()
	for entry in near:
		var spot := StreetGraph.point(int(entry.y))
		var apart := true
		for other in found:
			apart = apart and StreetGraph.point(other).distance_to(spot) > TRY_APART
		if apart:
			found.append(int(entry.y))
			if found.size() >= TRIES:
				break
	return found


static func _flat(points: PackedVector3Array) -> PackedVector2Array:
	var flat := PackedVector2Array()
	for point in points:
		flat.append(CityMap.flat(point))
	return flat
