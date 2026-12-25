class_name AutoDrive
extends RefCounted
## Takes the wheel and follows the route to the tracked marker, keeping to
## the right and waiting for whatever is in the way. The accelerator hurries
## it and the brake slows it; steering or the handbrake takes over.

const CRUISE := 12.0
const HURRY := 18.0
const DAWDLE := 5.0
const CORNER := 5.0
## How far ahead it steers for, and how much more for each metre a second.
const LOOK := 5.0
const LOOK_PER_SPEED := 0.45
const BEND_AHEAD := 14.0
const LANE := 1.8
const PASS_LANE := -2.2
## Seconds of waiting behind something before going round it.
const PATIENCE := 3.0
const PASS_TIME := 4.0
const REVERSE_TIME := 1.4
const STUCK_TIME := 1.5
const MIDDLE_TIME := 9.0
const SLIP_TIME := 3.5
const SLIP_LOOK := 3.0
## Slow enough going round things not to hurt anyone.
const PASS_SPEED := 4.5
## Seconds of getting no nearer before it hands the wheel back.
const GIVES_UP := 30.0
const TAKES_OVER := 0.4
## Pulls up with this much of the route left.
const STOP_AT := 9.0

var is_done := false

var _lane := LANE
var _waited := 0.0
var _pass_left := 0.0
var _stuck := 0.0
var _middle_left := 0.0
var _reverse_left := 0.0
var _no_route := 0.0
var _was_at := Vector3.INF
var _nearest := INF
var _no_progress := 0.0
var _tries := 0


## Why it cannot be used now, or nothing.
static func refusal() -> String:
	if Heat.stars >= 2:
		return "Not with the police after you: you will have to drive"
	if CityMap.tracked == null:
		return "Track a marker on the map first, and the car will drive there"
	return ""


## What to do with the pedals and the wheel now: x is the throttle, from -1
## to 1, and y the steering, with left positive.
func controls(car: Car, delta: float) -> Vector2:
	if CityMap.tracked == null or Heat.stars >= 2:
		return _stop(car)
	# What the car really covers: one pushing at a wall still reads as moving.
	var covered := car.global_position.distance_to(_was_at) / delta if _was_at.is_finite() else INF
	_was_at = car.global_position
	var path := Gps.path
	if path.size() < 2:
		# Still being worked out, or there is no way there.
		_no_route += delta
		if _no_route > 8.0:
			car.get_tree().call_group(&"hud", &"say", "There is no road to your marker")
			return _stop(car)
		return Vector2(-1.0 if car.speed > 0.6 else 0.0, 0.0)
	_no_route = 0.0
	if Gps.length < STOP_AT:
		return _stop(car)
	if Gps.length < _nearest - 4.0 or Gps.length > _nearest + 60.0:
		_nearest = Gps.length  # Getting on, or sent round another way.
		_no_progress = 0.0
		_tries = 0
	elif _waited <= 0.0:
		_no_progress += delta
		if _no_progress > GIVES_UP:
			car.get_tree().call_group(&"hud", &"say", "The car cannot get through here. You will have to drive this bit", 5.0)
			return _stop(car)

	# Let through things, it keeps to the line and cuts no corners.
	var ahead := LOOK + car.speed * LOOK_PER_SPEED if not car.is_slipping else SLIP_LOOK
	var aim := _along(path, ahead)
	var way := (_along(path, ahead + 3.0) - _along(path, maxf(ahead - 3.0, 0.0))).normalized()
	_lane = move_toward(_lane, (PASS_LANE if _pass_left > 0.0 else LANE) if _middle_left <= 0.0 else 0.0, 3.0 * delta)
	aim += Vector2(-way.y, way.x) * _lane
	var here := CityMap.flat(car.global_position)
	var nose := CityMap.flat(-car.global_basis.z).normalized()
	var turn := -nose.angle_to(here.direction_to(aim))
	var bend := absf(nose.angle_to((_along(path, ahead + BEND_AHEAD) - _along(path, ahead)).normalized()))

	var cruise := CRUISE
	if Input.is_action_pressed("accelerate"):
		cruise = HURRY
	elif Input.is_action_pressed("brake"):
		cruise = DAWDLE
	var wanted := lerpf(cruise, CORNER, clampf(maxf(bend, absf(turn) * 1.5) / 1.1, 0.0, 1.0))
	wanted = minf(wanted, 3.0 + Gps.length * 0.4)

	_pass_left = maxf(_pass_left - delta, 0.0)
	_middle_left = maxf(_middle_left - delta, 0.0)
	if _reverse_left > 0.0:
		_reverse_left -= delta
		return Vector2(-0.7, clampf(-turn * 2.0, -1.0, 1.0))
	if _pass_left > 0.0 or car.is_slipping:
		wanted = minf(wanted, PASS_SPEED)
	if not car.is_slipping and _blocked(car, 3.0 + maxf(car.speed, 0.0) * 0.7 if _pass_left <= 0.0 else 2.0):
		wanted = 0.0
		_waited += delta
		if _waited > PATIENCE:
			_waited = 0.0
			_try_again(car)
			if _pass_left > 0.0 or car.speed < 0.5:
				_reverse_left = REVERSE_TIME
			_pass_left = PASS_TIME
	else:
		_waited = 0.0
		_stuck = _stuck + delta if covered < 0.8 else 0.0
		if _stuck > STUCK_TIME:
			# Caught on something at the side: keep to the middle past it.
			_stuck = 0.0
			_try_again(car)
			_middle_left = MIDDLE_TIME
			_reverse_left = REVERSE_TIME
	return Vector2(_pedal(car.speed, wanted), clampf(turn * 2.0, -1.0, 1.0))


## True if the driver has taken hold of the wheel.
func is_overridden() -> bool:
	return absf(Input.get_axis("move_right", "move_left")) > TAKES_OVER or Input.is_action_pressed("handbrake")


func _pedal(speed: float, wanted: float) -> float:
	if speed > wanted + 1.0 or (wanted <= 0.0 and speed > 0.6):
		return -1.0
	if wanted <= 0.0:
		return 0.0
	return 1.0 if speed < wanted - 0.5 else wanted / Car.MAX_SPEED


func _stop(car: Car) -> Vector2:
	if car.speed <= 0.6:
		is_done = true
		return Vector2.ZERO
	return Vector2(-1.0, 0.0)


## The point this many metres along the route.
func _along(path: PackedVector2Array, metres: float) -> Vector2:
	for index in path.size() - 1:
		var length := path[index].distance_to(path[index + 1])
		if metres <= length and length > 0.0:
			return path[index].lerp(path[index + 1], metres / length)
		metres -= length
	return path[-1]


## Backs up for another go. Some streets run through the foot of a wall, or
## turn back on themselves where people stand: caught there again and
## again, the car is let through.
func _try_again(car: Car) -> void:
	_tries += 1
	if _tries > 1:
		_middle_left = MIDDLE_TIME
		car.slip_through(SLIP_TIME)


## The next point of the street graph on the route, at the road's height.
## Gives back `place` if there is none.
func onward(place: Vector3) -> Vector3:
	var here := CityMap.flat(place)
	for index in range(1, Gps.path.size()):
		var spot := Gps.path[index]
		if here.distance_to(spot) < 4.0:
			continue
		var street := StreetGraph.nearest(Vector3(spot.x, place.y, spot.y), 6.0)
		if street >= 0:
			return StreetGraph.point(street)
	return place


## True if a car or a person is in the way, or about to step into it.
func _blocked(car: Car, gap: float) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.3, 1.0, gap)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(car.global_basis, car.to_global(Vector3(0, 0.9, -(Car.SIZE.z + gap) / 2 - 0.1)))
	query.collision_mask = 4 | Car.LAYER
	query.exclude = [car.get_rid()]
	return not car.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
