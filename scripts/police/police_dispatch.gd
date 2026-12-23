class_name PoliceDispatch
extends Node3D
## Runs the police response. Keeps patrol officers on the street, sends
## reinforcements as the stars climb, shares the player's last known position
## between officers, and handles the player being caught.

signal busted(cash_lost: int, loot_lost: int)

const OFFICER_SCENE := preload("res://scenes/police/officer.tscn")

## Officers on the map at each star level. Four and five stars use the
## three-star response until their own units exist.
const OFFICERS_BY_STARS: Array[int] = [2, 2, 4, 6, 6, 6]
## Share of cash taken when the player is caught.
const CASH_PENALTY := 0.2

var patrol_routes: Array[PackedVector3Array] = []
var spawn_points := PackedVector3Array()
## Where the player is put back after being caught.
var respawn_point := Vector3.ZERO
## Where police last knew the player to be.
var last_known_position := Vector3.ZERO

## True while at least one officer can see the wanted player.
var player_spotted: bool:
	get:
		return _since_sighting < 0.5

var _since_sighting := INF


func _ready() -> void:
	add_to_group(&"police_dispatch")
	Heat.stars_changed.connect(_on_stars_changed)
	Heat.crime_reported.connect(_on_crime_reported)
	for route in patrol_routes:
		var officer := _spawn_officer(route[0])
		officer.waypoints = route.slice(1) + route.slice(0, 1)


func _physics_process(delta: float) -> void:
	_since_sighting += delta


## Called by an officer every frame they can see the wanted player.
func report_sighting(position: Vector3) -> void:
	last_known_position = position
	_since_sighting = 0.0
	Heat.notify_player_spotted()


## Called by the officer who completes an arrest.
func bust() -> void:
	var loot_lost := Wallet.loot_value
	var cash_lost := Wallet.confiscate(CASH_PENALTY)
	Heat.reset()
	_since_sighting = INF
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.global_position = respawn_point
		player.velocity = Vector3.ZERO
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		officer.stand_down()
	busted.emit(cash_lost, loot_lost)


func _on_crime_reported(_crime: StringName, position: Vector3) -> void:
	last_known_position = position


func _on_stars_changed(stars: int) -> void:
	var officers := get_tree().get_nodes_in_group(&"officers")
	var on_duty := 0
	for officer: Officer in officers:
		if officer.state != Officer.State.LEAVE:
			on_duty += 1
	for i in OFFICERS_BY_STARS[stars] - on_duty:
		var spawn := _farthest_spawn_point()
		var officer := _spawn_officer(spawn)
		officer.is_reinforcement = true
		officer.exit_point = spawn


func _spawn_officer(at: Vector3) -> Officer:
	var officer: Officer = OFFICER_SCENE.instantiate()
	officer.dispatch = self
	officer.position = at
	add_child(officer, true)
	return officer


## Reinforcements arrive from the corner farthest from where the player was
## last known to be, so they do not appear on top of them.
func _farthest_spawn_point() -> Vector3:
	var best := spawn_points[0]
	for point in spawn_points:
		if point.distance_squared_to(last_known_position) > best.distance_squared_to(last_known_position):
			best = point
	return best
