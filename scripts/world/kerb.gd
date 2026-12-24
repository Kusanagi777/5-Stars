class_name Kerb
## Spots at the side of the road where a car can pull in, in the old centre
## or anywhere in the real city.

## How far in from the road's edge the middle of a parked car is.
const INSET := 1.4
const STEP := 6.0


## Every kerbside spot between two distances of a place, nearest first, as
## {"at": Vector3, "yaw": float}: the yaw faces along the road.
static func spots(place: Vector3, nearest: float, farthest: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	if StreetGraph.in_centre(place):
		_add_centre(found, place, farthest)
	else:
		for index in StreetGraph.points_around(place, 0.0, farthest):
			for arc: int in StreetGraph.arcs_from(index):
				if StreetGraph.arc_flags(arc) & (StreetGraph.BRIDGE | StreetGraph.TUNNEL) != 0:
					continue
				var start := StreetGraph.point(index)
				var along := StreetGraph.point(StreetGraph.arc_end(arc)) - start
				along.y = 0.0
				if not along.is_zero_approx():
					_add(found, start, along.normalized(), StreetGraph.arc_half_width(arc))
	found = found.filter(func(spot: Dictionary) -> bool:
		var away: float = place.distance_to(spot.at)
		return away >= nearest and away <= farthest)
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return place.distance_squared_to(a.at) < place.distance_squared_to(b.at))
	return found


static func _add_centre(found: Array[Dictionary], place: Vector3, reach: float) -> void:
	for line in Roads.LINES:
		var half := Roads.width(line) / 2.0
		for step in range(int(-reach / STEP), int(reach / STEP) + 1):
			for along: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var middle := Vector3(place.x + step * STEP, 0.0, line) if along == Vector3.RIGHT \
					else Vector3(line, 0.0, place.z + step * STEP)
				var way := middle.dot(along)
				if way < Roads.FIRST or way > Roads.LAST:
					continue
				_add(found, middle, along, half)
				_add(found, middle, -along, half)


## Cars keep right, so the kerb is to the right of the way they face.
static func _add(found: Array[Dictionary], middle: Vector3, along: Vector3, half: float) -> void:
	var right := Vector3(-along.z, 0.0, along.x)
	found.append({"at": middle + right * maxf(half - INSET, 0.0), "yaw": atan2(-along.x, -along.z)})
