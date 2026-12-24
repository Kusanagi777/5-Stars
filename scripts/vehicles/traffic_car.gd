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
## Seconds held up before the driver gives up and the car is cleared away.
const STUCK_TIME := 25.0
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


## A car on the road at `from`, heading along one of its arcs.
static func create_on(from: int) -> TrafficCar:
	var arcs := StreetGraph.arcs_from(from)
	if arcs.is_empty():
		return null
	var car := TrafficCar.new()
	car._color = COLORS[randi() % COLORS.size()]
	car.model = MODELS[randi() % MODELS.size()]
	car.key_id = Heat.new_crime_id()
	car.is_locked = false
	car.is_started = true
	car._from = from
	car._arc = arcs[randi() % arcs.size()]
	car._aim = StreetGraph.beside(from, car._arc, StreetGraph.lane(car._arc))
	var start := StreetGraph.point(from)
	var along := car._aim - start
	car.position = start + Vector3(-along.z, 0.0, along.x).normalized() * StreetGraph.lane(car._arc) + Vector3.UP * 0.3
	car.rotation.y = atan2(-along.x, -along.z)
	return car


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
	var wanted_speed := CORNER_SPEED if absf(turn_needed) > 0.4 else CRUISE_SPEED
	if is_lost or _blocked():
		wanted_speed = 0.0
	speed = move_toward(speed, wanted_speed, (BRAKING if wanted_speed < speed else ACCELERATION) * delta)
	rotation.y += clampf(turn_needed * 2.5, -1.0, 1.0) * TURN_RATE * clampf(speed / 5.0, 0.0, 1.0) * delta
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


## True if a person or another car is just ahead.
func _blocked() -> bool:
	var from := global_position + Vector3.UP * 0.8 - global_basis.z * (SIZE.z / 2)
	var query := PhysicsRayQueryParameters3D.create(from, from - global_basis.z * LOOK_AHEAD, 2 | 4 | LAYER, [get_rid()])
	return not get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _refresh_door() -> void:
	super()
	if has_driver:
		_door.prompt = "pull the driver out"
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
		thrown.witness_instant_crime(&"vehicle_theft", _door.last_crime_id, true)
	super(player)
