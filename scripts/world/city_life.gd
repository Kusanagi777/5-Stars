class_name CityLife
extends Node3D
## People, traffic and police patrols on the real city's streets. They are
## kept only round the player: new ones appear a street away as the player
## moves on, and those left far behind are cleared.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const CHECK_EVERY := 0.5
## How many of each are kept near the player.
const PEOPLE := 18
const CARS := 7
const PATROLS := 2
## Seconds between one armoured truck and the next, and how far off one is
## still followed.
const TRUCK_EVERY := 210.0
const TRUCK_FIRST := 60.0
const TRUCK_FORGET := 320.0
## Newcomers appear between these distances from the player, in metres.
const APPEAR_NEAR := 45.0
const APPEAR_FAR := 110.0
## Anyone further than this from the player is cleared away.
const FORGET := 150.0
## Road points a walk covers before turning back.
const WALK_POINTS := 14
## People keep this far outside the road's edge, on the pavement.
const PAVEMENT := 1.0
const TEMPERAMENTS: Array[Civilian.Temperament] = [Civilian.Temperament.RUNNER, Civilian.Temperament.CALLER,
	Civilian.Temperament.RUNNER, Civilian.Temperament.FREEZER, Civilian.Temperament.FIGHTER, Civilian.Temperament.CALLER]

var _wait := 0.0
var _truck_wait := TRUCK_FIRST
var _spawned := 0
var _player: Player


func _ready() -> void:
	add_to_group(&"city_life")
	StreetGraph.load_data()


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	tend(_player.global_position)
	_tend_truck(_player.global_position)


## Clears whoever has been left behind and brings one newcomer of each
## kind that is short, so arrivals are spread over a few seconds.
func tend(centre: Vector3) -> void:
	var people := 0
	var cars := 0
	var patrols := 0
	for child in get_children():
		if child is ArmouredTruck:
			continue
		var far: bool = (child as Node3D).global_position.distance_to(centre) > FORGET
		if child is TrafficCar:
			var car := child as TrafficCar
			var abandoned := car.has_driver and (car.is_lost or car.held_up > TrafficCar.STUCK_TIME)
			# The car the player drove last is theirs to come back to.
			if car.driver == null and car != _player.last_car and car.trunk_count == 0 and car.captive_ransom == 0 and (far or (abandoned and car.global_position.distance_to(centre) > APPEAR_NEAR)):
				car.queue_free()
			elif car.has_driver:
				cars += 1
		elif child is Officer:
			var officer := child as Officer
			if far and officer.state == Officer.State.PATROL:
				officer.queue_free()
			else:
				patrols += 1
		elif child is Civilian:
			if far and (child as Civilian).state == Civilian.State.ROUTINE:
				child.queue_free()
			else:
				people += 1
	var spots := StreetGraph.points_around(centre, APPEAR_NEAR, APPEAR_FAR)
	if spots.is_empty():
		return
	if people < PEOPLE:
		_add_person(spots[randi() % spots.size()])
	if cars < CARS:
		_add_car(spots[randi() % spots.size()])
	if patrols < PATROLS and Heat.stars < 2:
		_add_patrol(spots[randi() % spots.size()])


## Keeps one armoured truck on its rounds somewhere near, some of the time.
func _tend_truck(centre: Vector3) -> void:
	for child in get_children():
		var truck := child as ArmouredTruck
		if truck == null:
			continue
		var away := truck.global_position.distance_to(centre)
		var done := truck.is_lost or truck.held_up > TrafficCar.STUCK_TIME * 2.0 or truck.bags_left == 0
		if away > TRUCK_FORGET or (done and away > APPEAR_NEAR):
			truck.queue_free()
			_truck_wait = TRUCK_EVERY
		return
	_truck_wait -= CHECK_EVERY
	if _truck_wait > 0.0 or Heat.stars >= 2:
		return
	var spots := StreetGraph.points_around(centre, APPEAR_NEAR, APPEAR_FAR)
	if spots.is_empty():
		return
	if add_truck(spots[randi() % spots.size()]) != null:
		get_tree().call_group(&"hud", &"say", "An armoured truck is on its rounds nearby. It is on your map", 6.0)


## An armoured truck setting off from a road point, or null if there is
## another vehicle there.
func add_truck(start: int) -> ArmouredTruck:
	var at := StreetGraph.point(start)
	for other: Node3D in get_tree().get_nodes_in_group(&"traffic"):
		if other.global_position.distance_to(at) < 14.0:
			return null
	var truck := ArmouredTruck.create_truck(start)
	if truck != null:
		add_child(truck, true)
	return truck


## A walk along the pavements from a road point: out along the streets and
## back the same way. Empty if the point is on a bridge or in a tunnel.
func walk_from(start: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var from := -1
	var here := start
	for step in WALK_POINTS:
		var choices: Array[int] = []
		for arc: int in StreetGraph.arcs_from(here):
			if StreetGraph.arc_end(arc) != from and StreetGraph.arc_flags(arc) & (StreetGraph.BRIDGE | StreetGraph.TUNNEL) == 0:
				choices.append(arc)
		if choices.is_empty():
			break
		var arc: int = choices[randi() % choices.size()]
		var edge := StreetGraph.arc_half_width(arc) + PAVEMENT
		if out.is_empty():
			# Start on the pavement too, beside the first road point.
			var first := StreetGraph.beside(here, arc, edge) - StreetGraph.point(StreetGraph.arc_end(arc)) + StreetGraph.point(here)
			out.append(first)
		out.append(StreetGraph.beside(here, arc, edge))
		from = here
		here = StreetGraph.arc_end(arc)
	if out.size() < 3:
		return PackedVector3Array()
	var back := out.slice(1, out.size() - 1)
	back.reverse()
	return out + back


func _add_person(start: int) -> void:
	var walk := walk_from(start)
	if walk.is_empty():
		return
	var person: Civilian = CIVILIAN_SCENE.instantiate()
	person.name = "Pedestrian"
	person.temperament = TEMPERAMENTS[_spawned % TEMPERAMENTS.size()]
	person.body_color = Interiors.PLAIN_CLOTHES[_spawned % Interiors.PLAIN_CLOTHES.size()]
	_spawned += 1
	person.waypoints = walk.slice(1) + walk.slice(0, 1)
	person.position = walk[0] + Vector3.UP * 0.4
	person.add_to_group(&"pedestrians")
	add_child(person, true)


func _add_car(start: int) -> void:
	# Not where another car already is.
	var at := StreetGraph.point(start)
	for other: Node3D in get_tree().get_nodes_in_group(&"traffic"):
		if other.global_position.distance_to(at) < 14.0:
			return
	var car := TrafficCar.create_on(start)
	if car != null:
		add_child(car, true)


func _add_patrol(start: int) -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	var walk := walk_from(start)
	if dispatch == null or walk.is_empty():
		return
	var officer := dispatch.make_officer(walk[0] + Vector3.UP * 0.4)
	officer.waypoints = walk.slice(1) + walk.slice(0, 1)
	add_child(officer, true)
