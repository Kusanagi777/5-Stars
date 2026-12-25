class_name TrafficCar
extends Car
## A car somebody is driving round the real city. It follows the streets at
## a steady pace, keeps to the right, and stops for anything in its way.
## Standing in front of one and pulling the driver out is car theft; after
## that it is an ordinary car in the player's hands.

const CRUISE_SPEED := 10.0
const CORNER_SPEED := 5.0
## The car turns to its next road point once it is this close to this one.
const ARRIVE := 4.5
## It brakes for anything this far ahead: people, the player, other cars.
const LOOK_AHEAD := 9.0
const PULL_OUT_TIME := 1.0
## Cruising speed on the narrowest street, and what each metre of road
## half-width adds to it.
const STREET_SPEED := 5.0
const SPEED_PER_WIDTH := 1.1
## Going round something stopped: how long the manoeuvre lasts, how much
## of it is spent pulling out, and how close the driver lets things get.
const PASS_TIME := 9.0
const PASS_ASIDE := 3.0
const PASS_LENGTH := 20.0
const PASS_GAP := 2.5
## A driver who has heard gunfire or had a gun pointed at them.
const SCARED_TIME := 9.0
const SCARED_PACE := 1.7
const THREAT_DISTANCE := 12.0
const GUNFIRE_NOISE := 30.0
## Seconds held up before the driver gives up and the car is cleared away.
const STUCK_TIME := 25.0
## How many of the cars on the road are worth following.
const LUXURY_CHANCE := 0.15
const COLORS: Array[Color] = [Color(0.75, 0.75, 0.78), Color(0.15, 0.15, 0.17), Color(0.6, 0.1, 0.1),
	Color(0.2, 0.3, 0.55), Color(0.85, 0.85, 0.8), Color(0.35, 0.4, 0.35)]
const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")

## False once the player has taken the car.
var has_driver := true
## Seconds the car has been unable to move.
var held_up := 0.0
## Set when the road ran out: CityLife clears the car away.
var is_lost := false

var _from := -1
var _arc := -1
var _aim := Vector3.ZERO
# Every driver has habits of their own: how fast they like to go, how
# close they follow, how long they wait behind something that has stopped
# and whether a gun makes them stop or put their foot down.
var _pace := 1.0
var _gap := LOOK_AHEAD
var _patience := 4.0
var _bolts := false
var _waited := 0.0
var _pass_left := 0.0
var _pass_from := Vector3.ZERO
var _pass_along := Vector3.ZERO
var _pass_aside := Vector3.ZERO
var _scared_left := 0.0


## A car on the road at `from`, heading along one of its arcs.
static func create_on(from: int) -> TrafficCar:
	var car := TrafficCar.new()
	if not car.set_off(from):
		car.free()
		return null
	car._color = COLORS[randi() % COLORS.size()]
	car.model = MODELS[randi() % MODELS.size()]
	car.is_luxury = randf() < LUXURY_CHANCE
	car._pace = randf_range(0.8, 1.25)
	car._gap = LOOK_AHEAD * randf_range(0.75, 1.3)
	car._patience = randf_range(2.0, 6.0)
	car._bolts = randf() < 0.5
	return car


## Puts the car, running, on the road at a point, heading along one of its
## arcs. Returns false if no road leaves it.
func set_off(from: int) -> bool:
	var arcs := StreetGraph.arcs_from(from)
	if arcs.is_empty():
		return false
	key_id = Heat.new_crime_id()
	is_locked = false
	is_started = true
	_from = from
	_arc = arcs[randi() % arcs.size()]
	_aim = StreetGraph.beside(from, _arc, StreetGraph.lane(_arc))
	var start := StreetGraph.point(from)
	var along := _aim - start
	position = start + Vector3(-along.z, 0.0, along.x).normalized() * StreetGraph.lane(_arc) + Vector3.UP * 0.3
	rotation.y = atan2(-along.x, -along.z)
	return true


func _ready() -> void:
	super()
	add_to_group(&"traffic")
	_door.usable_when = func(_player: Player) -> bool: return not has_driver or absf(speed) < EXIT_SPEED


func _physics_process(delta: float) -> void:
	if not has_driver:
		super(delta)
		return
	var to_aim := _aim - global_position
	to_aim.y = 0.0
	if to_aim.length() < ARRIVE:
		_next_arc()
		to_aim = _aim - global_position
		to_aim.y = 0.0
	var turn_needed := wrapf(atan2(-to_aim.x, -to_aim.z) - rotation.y, -PI, PI)
	_scared_left = maxf(_scared_left - delta, 0.0)
	_pass_left = maxf(_pass_left - delta, 0.0)
	var threatened := _threatened()
	if threatened and _bolts:
		_scared_left = SCARED_TIME
	# Slower down a lane than along an avenue, and each at their own pace.
	var cruise := clampf(STREET_SPEED + StreetGraph.arc_half_width(_arc) * SPEED_PER_WIDTH, CRUISE_SPEED * 0.7, CRUISE_SPEED * 1.6)
	cruise *= _pace * (SCARED_PACE if _scared_left > 0.0 else 1.0)
	var wanted_speed := minf(CORNER_SPEED * _pace, cruise) if absf(turn_needed) > 0.4 else cruise
	var blocked := _blocked(PASS_GAP if _pass_left > 0.0 else _gap)
	# Stuck behind something that is not moving: after a while, pull out
	# and go round it. A frightened driver does not wait at all.
	_waited = _waited + delta if blocked and speed < 1.0 else 0.0
	if _waited > (0.3 if _scared_left > 0.0 else _patience) and _pass_left <= 0.0:
		_pass_left = PASS_TIME
		_waited = 0.0
		_pass_from = global_position
		_pass_along = -global_basis.z
		_pass_aside = _pass_along.rotated(Vector3.UP, _pass_side() * PI / 2)
	if _pass_left > 0.0:
		# Out to one side of where they were stuck, along past it, and
		# then back to their own road.
		wanted_speed = minf(wanted_speed, CORNER_SPEED)
		var gone := (global_position - _pass_from).dot(_pass_along)
		var beside := _pass_from + _pass_along * (gone + 5.0) + _pass_aside * PASS_ASIDE - global_position
		turn_needed = wrapf(atan2(-beside.x, -beside.z) - rotation.y, -PI, PI)
		if gone > PASS_LENGTH:
			_pass_left = 0.0
	if is_lost or tyres_flat or blocked or (threatened and not _bolts and _scared_left <= 0.0):
		wanted_speed = 0.0
	speed = move_toward(speed, wanted_speed, (BRAKING if wanted_speed < speed else ACCELERATION) * delta)
	rotation.y += clampf(turn_needed * 2.5, -1.0, 1.0) * TURN_RATE * clampf(speed / (2.0 if _pass_left > 0.0 else 5.0), 0.0, 1.0) * delta
	var forward := -global_basis.z
	var before := global_position
	_drive(forward * speed, delta)
	# What the car really covered, so one pushing against a wall reads as
	# stopped.
	var covered := (global_position - before).length() / delta
	speed = clampf(velocity.dot(forward), 0.0, covered + 1.0)
	held_up = held_up + delta if covered < 0.5 else 0.0


## Picks the road to take from the point just reached: any but the way
## back, and straight on more often than a turn.
func _next_arc() -> void:
	var here := StreetGraph.arc_end(_arc)
	var heading := StreetGraph.point(here) - StreetGraph.point(_from)
	var choices: Array[int] = []
	for arc: int in StreetGraph.arcs_from(here):
		var there := StreetGraph.arc_end(arc)
		if there == _from:
			continue
		choices.append(arc)
		var onward := StreetGraph.point(there) - StreetGraph.point(here)
		if heading.normalized().dot(onward.normalized()) > 0.8:
			choices.append_array([arc, arc, arc])
	if choices.is_empty():
		is_lost = true
		return
	_from = here
	_arc = choices[randi() % choices.size()]
	_aim = StreetGraph.beside(_from, _arc, StreetGraph.lane(_arc))


## True if a person or another car is within `gap` ahead.
func _blocked(gap: float) -> bool:
	var from := global_position + Vector3.UP * 0.8 - global_basis.z * (SIZE.z / 2)
	var query := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * gap, 2 | 4 | LAYER, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Which way to pull out to pass: toward the middle of the road, +1 for
## left and -1 for right.
func _pass_side() -> float:
	var to_middle := StreetGraph.point(StreetGraph.arc_end(_arc)) - global_position
	var turn := wrapf(atan2(-to_middle.x, -to_middle.z) - rotation.y, -PI, PI)
	return -1.0 if turn < -0.02 else 1.0


## True while the player on foot is pointing a gun at this car from close
## by. Some drivers stop with their hands up; others put their foot down.
func _threatened() -> bool:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.vehicle != null or not player.is_aiming:
		return false
	var to_car := global_position - player.global_position
	return to_car.length() < THREAT_DISTANCE and player.facing.dot(to_car.normalized()) > 0.94


## Gunfire close by: every driver in earshot gets out of there.
func hear_noise(noise_position: Vector3, radius: float) -> void:
	if has_driver and radius >= GUNFIRE_NOISE and global_position.distance_to(noise_position) < radius:
		_scared_left = SCARED_TIME


func _refresh_door() -> void:
	super()
	if has_driver:
		_door.prompt = "pull the driver out of a $%s car" % UiTheme.grouped(sale_value) if is_luxury else "pull the driver out"
		_door.hold_time = PULL_OUT_TIME
		_door.crime = &"vehicle_theft"
		_door.crime_id = _crime_id


## The driver is thrown out, having seen exactly who did it.
func _on_door_used(player: Player) -> void:
	if has_driver:
		has_driver = false
		speed = 0.0
		var thrown: Civilian = CIVILIAN_SCENE.instantiate()
		thrown.name = "Driver"
		thrown.position = global_position - global_basis.x * (SIZE.x / 2 + 1.6) - global_basis.z * 1.5 + Vector3.UP * 0.3
		thrown.car_key = key_id
		get_parent().add_child(thrown, true)
		# Nobody gives up a car like that without a fight.
		if is_luxury:
			thrown.temperament = Civilian.Temperament.FIGHTER
		thrown.witness_instant_crime(&"vehicle_theft", _door.last_crime_id, true)
	super(player)
