class_name SpikeStrip
extends Node3D
## A strip of spikes the police throw across the road ahead of a car. It
## reaches from one kerb most of the way to the other, so a driver who sees
## it in time can go round the end of it, or jump it. Only the player's car
## is hurt by it: the police know where they put it.

## Room left at the open end, and how far ahead of the car it is laid.
const GAP := 3.4
const AHEAD_LEAST := 55.0
const AHEAD_MOST := 95.0
const AHEAD := 72.0
## How far from a junction a strip has to be in the old centre.
const CLEAR_OF_JUNCTION := 14.0
const LASTS := 40.0
const FORGET := 140.0
const COLOR_STRIP := Color(0.08, 0.08, 0.09)
const COLOR_SPIKE := Color(0.75, 0.77, 0.8)
const COLOR_FLAG := Color(1.0, 0.45, 0.05)

## A strip of the player's own: how wide, how long it lies there, and how
## many cars it stops.
const OWN_HALF := 3.4
const OWN_LASTS := 90.0
const OWN_CARS := 3

## The ends of the strip, along this node's own x axis.
var from_x := 0.0
var to_x := 0.0

var _left := LASTS
var _was_z := NAN
var _player: Player
# Laid by the player, for the police and anyone else behind them.
var _is_own := false
var _cars_left := OWN_CARS
# Which side of the strip each car was on last, by instance id.
var _sides: Dictionary[int, float] = {}


## Where to lay a strip in front of a car, as {"at", "yaw", "half"}: the
## middle of the road, the way it runs and half its width. Empty if there
## is no fit place.
static func spot_ahead(car: Car) -> Dictionary:
	var forward := (-car.global_basis.z * Vector3(1, 0, 1)).normalized()
	if StreetGraph.in_centre(car.global_position):
		return _centre_spot(car.global_position, forward)
	return _street_spot(car.global_position, forward)


static func _centre_spot(from: Vector3, forward: Vector3) -> Dictionary:
	for line in Roads.LINES:
		for along: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
			var aside := from.z - line if along == Vector3.RIGHT else from.x - line
			var half := Roads.width(line) / 2.0
			if absf(aside) > half or absf(forward.dot(along)) < 0.85:
				continue
			var way := from.dot(along) + AHEAD * signf(forward.dot(along))
			for junction in Roads.LINES:
				if absf(way - junction) < CLEAR_OF_JUNCTION:
					way = junction - CLEAR_OF_JUNCTION * signf(forward.dot(along))
			if way < Roads.FIRST or way > Roads.LAST:
				return {}
			var at := Vector3(way, 0, line) if along == Vector3.RIGHT else Vector3(line, 0, way)
			return {"at": at, "yaw": atan2(-forward.dot(along) * along.x, -forward.dot(along) * along.z), "half": half}
	return {}


## Follows the streets the way the car is going, keeping as straight on as
## they allow.
static func _street_spot(from: Vector3, forward: Vector3) -> Dictionary:
	var here := -1
	var best := INF
	for index in StreetGraph.points_around(from, 0.0, 45.0):
		var to_point := StreetGraph.point(index) - from
		var ahead := to_point.dot(forward)
		var aside := (to_point - forward * ahead).length()
		if ahead > 4.0 and aside < 9.0 and ahead + aside * 2.0 < best:
			best = ahead + aside * 2.0
			here = index
	if here < 0:
		return {}
	var gone := from.distance_to(StreetGraph.point(here))
	var heading := forward
	for step in 40:
		var onward := -1
		var straightest := 0.5
		for arc: int in StreetGraph.arcs_from(here):
			var way := (StreetGraph.point(StreetGraph.arc_end(arc)) - StreetGraph.point(here)) * Vector3(1, 0, 1)
			var straight := way.normalized().dot(heading)
			if straight > straightest:
				straightest = straight
				onward = arc
		if onward < 0:
			return {}
		var start := StreetGraph.point(here)
		here = StreetGraph.arc_end(onward)
		var end := StreetGraph.point(here)
		var length := start.distance_to(end)
		if length > 0.1:
			heading = ((end - start) * Vector3(1, 0, 1)).normalized()
		if gone + length >= AHEAD_LEAST + 6.0:
			var along := clampf(AHEAD - gone, 6.0, length - 2.0) if length > 10.0 else length / 2.0
			if gone + along > AHEAD_MOST or StreetGraph.arc_flags(onward) & (StreetGraph.BRIDGE | StreetGraph.TUNNEL) != 0:
				return {}
			return {"at": start.move_toward(end, along), "yaw": atan2(-heading.x, -heading.z),
				"half": StreetGraph.arc_half_width(onward)}
		gone += length
	return {}


static func create(spot: Dictionary) -> SpikeStrip:
	var strip := SpikeStrip.new()
	strip.name = "SpikeStrip"
	strip.position = spot.at
	strip.rotation.y = spot.yaw
	var half: float = spot.half
	# A narrow street leaves less of a way round.
	var gap := minf(GAP, half)
	var side := 1.0 if randf() < 0.5 else -1.0
	strip.from_x = -half * side
	strip.to_x = (half - gap) * side
	return strip


## A strip the player has put down.
static func lay(at: Vector3, yaw: float) -> SpikeStrip:
	var strip := SpikeStrip.new()
	strip.name = "OwnSpikes"
	strip.position = at
	strip.rotation.y = yaw
	strip.from_x = -OWN_HALF
	strip.to_x = OWN_HALF
	strip._left = OWN_LASTS
	strip._is_own = true
	return strip


func _ready() -> void:
	if not _is_own:
		add_to_group(&"spike_strips")
	var low := minf(from_x, to_x)
	var length := absf(to_x - from_x)
	var pieces := maxi(int(length), 1)
	var each := length / pieces
	for index in pieces:
		var x := low + each * (index + 0.5)
		# Laid piece by piece, to lie on whatever slope the road has.
		var at := Vector3(x, _ground(x), 0)
		Greybox.box(self, "Strip", at + Vector3(0, 0.03, 0), Vector3(each, 0.06, 0.5), COLOR_STRIP, false)
		for row: float in [-0.14, 0.14]:
			for spike: float in [-0.25, 0.25]:
				var prong := Greybox.box(self, "Spike", at + Vector3(spike * each, 0.11, row), Vector3(0.05, 0.14, 0.05), COLOR_SPIKE, false)
				prong.rotation = Vector3(0.3, 0.6, 0.3)
	if _is_own:
		return
	# A marker at the open end, which is where to aim for.
	var post := Greybox.box(self, "Post", Vector3(to_x, _ground(to_x) + 0.35, 0), Vector3(0.2, 0.7, 0.2), COLOR_FLAG, false)
	post.name = "Post"


func _ground(x: float) -> float:
	var from := to_global(Vector3(x, 2.5, 0))
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 5.0, 1))
	return to_local(hit["position"]).y if not hit.is_empty() else 0.0


func _physics_process(delta: float) -> void:
	_left -= delta
	if _is_own:
		_watch_road()
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var away := _player.global_position.distance_to(global_position)
	if away > FORGET or _left <= 0.0 and away > 30.0 or Heat.stars < 2:
		queue_free()
		return
	var car := _player.vehicle
	if car == null:
		_was_z = NAN
		return
	if _crossed(car, _was_z):
		car.puncture()
	_was_z = to_local(car.global_position).z


## True if a car has gone over the strip since it was at `was` along the
## road, however fast that was.
func _crossed(car: Car, was: float) -> bool:
	var at := to_local(car.global_position)
	if is_nan(was) or signf(at.z) == signf(was) or absf(at.z - was) >= 8.0 or not car.is_grounded or absf(at.y) >= 2.5:
		return false
	var half := Car.SIZE.x / 2.0 - 0.1
	return at.x + half > minf(from_x, to_x) and at.x - half < maxf(from_x, to_x)


## The player's own strip stops the police and anyone else but them.
func _watch_road() -> void:
	if _left <= 0.0 or _cars_left <= 0:
		queue_free()
		return
	for car: Car in get_tree().get_nodes_in_group(&"police_cars") + get_tree().get_nodes_in_group(&"traffic"):
		if car.driver != null or car.global_position.distance_to(global_position) > 30.0:
			continue
		var key := car.get_instance_id()
		if not car.tyres_flat and _crossed(car, _sides.get(key, NAN)):
			car.puncture()
			_cars_left -= 1
		_sides[key] = to_local(car.global_position).z
