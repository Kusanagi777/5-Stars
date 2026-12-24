class_name PoliceDispatch
extends Node3D
## Runs the police response. Keeps patrol officers on the street, sends
## reinforcements as the stars climb, shares the player's last known position
## between officers, and handles the player being caught.

signal busted(cash_lost: int, loot_lost: int, killed: bool)

const OFFICER_SCENE := preload("res://scenes/police/officer.tscn")

## Officers on the map at each star level. From four stars the extra
## officers are armed response.
const OFFICERS_BY_STARS: Array[int] = [2, 2, 4, 6, 8, 10]
## Police cars on the road at each star level.
const CARS_BY_STARS: Array[int] = [0, 0, 1, 1, 2, 3]
## Roadblocks across the ring road at each star level.
const ROADBLOCKS_BY_STARS: Array[int] = [0, 0, 0, 0, 1, 2]
## Seconds an emptied police car stays where its crew left it.
const EMPTY_CAR_TIME := 20.0
## Share of cash taken when the player is caught.
const CASH_PENALTY := 0.2
## Seconds between checks that replace officers who have been killed.
const TOP_UP_INTERVAL := 10.0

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
var _top_up_wait := TOP_UP_INTERVAL
# The officer walking each patrol route, by route index.
var _patrols: Array[Officer] = []
# Roadblocks in place, by which side of the ring road they are on.
var _roadblocks: Dictionary[int, Array] = {}


func _ready() -> void:
	add_to_group(&"police_dispatch")
	Heat.stars_changed.connect(_on_stars_changed)
	Heat.crime_reported.connect(_on_crime_reported)
	for route in patrol_routes:
		var officer := _spawn_officer(route[0])
		officer.waypoints = route.slice(1) + route.slice(0, 1)
		_patrols.append(officer)


func _physics_process(delta: float) -> void:
	_since_sighting += delta
	for car: PoliceCar in get_tree().get_nodes_in_group(&"police_cars"):
		if car.crew_deployed and car.deployed_time > EMPTY_CAR_TIME:
			car.queue_free()
	_top_up_wait -= delta
	if _top_up_wait <= 0.0:
		_top_up_wait = TOP_UP_INTERVAL
		_replace_losses()


## Called by an officer every frame they can see the wanted player.
func report_sighting(position: Vector3) -> void:
	last_known_position = position
	_since_sighting = 0.0
	Heat.notify_player_spotted()


## Called when an officer completes an arrest, or with `killed` when the
## player is shot down. Either way the player loses their loot and a share
## of their cash and restarts at the hideout.
func bust(killed := false) -> void:
	var loot_lost := Wallet.loot_value
	var cash_lost := Wallet.confiscate(CASH_PENALTY)
	Heat.reset()
	_since_sighting = INF
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.drop_carried()
		player.leave_vehicle()
		player.global_position = respawn_point
		player.revive()
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		officer.stand_down()
	_recall_vehicles()
	busted.emit(cash_lost, loot_lost, killed)


func _on_crime_reported(_crime: StringName, position: Vector3) -> void:
	last_known_position = position


func _on_stars_changed(stars: int) -> void:
	_send_reinforcements()
	if stars < 2:
		_recall_vehicles()
	else:
		_send_cars()
		_set_up_roadblocks()


## An officer arriving as part of the response, wherever they appear.
func spawn_reinforcement(at: Vector3) -> Officer:
	var officer := _spawn_officer(at)
	officer.is_reinforcement = true
	officer.exit_point = _nearest_spawn_point(at)
	officer.state = Officer.State.RESPOND
	if Heat.stars >= 4:
		officer.make_armed_response()
	return officer


## Brings the number of officers on duty up to what the stars call for.
func _send_reinforcements() -> void:
	var on_duty := 0
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		if officer.state != Officer.State.LEAVE and not officer.is_guard:
			on_duty += 1
	for i in OFFICERS_BY_STARS[Heat.stars] - on_duty:
		spawn_reinforcement(_farthest_spawn_point())


## Puts police cars on the road, up to what the stars call for.
func _send_cars() -> void:
	var on_road := 0
	var crews_coming := 0
	for car: PoliceCar in get_tree().get_nodes_in_group(&"police_cars"):
		if not car.is_roadblock:
			on_road += 1
			if not car.crew_deployed:
				crews_coming += 1
	# Each car delivers a crew, so stop sending them once the officers
	# already out, plus those on the way, fill the response.
	var most_officers := OFFICERS_BY_STARS[Heat.stars] + PoliceCar.CREW * CARS_BY_STARS[Heat.stars]
	var officers := PoliceCar.CREW * crews_coming
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		if officer.state != Officer.State.LEAVE and not officer.is_guard:
			officers += 1
	for i in CARS_BY_STARS[Heat.stars] - on_road:
		officers += PoliceCar.CREW
		if officers > most_officers:
			return
		var car := PoliceCar.create_police(self)
		var spawn := _farthest_spawn_point()
		car.position = Vector3(spawn.x, 0, spawn.z)
		# Start facing along the road toward the next corner.
		var along := PoliceCar.ring_position(car.position)
		var ahead := PoliceCar.ring_point(along + 10.0 + i * 12.0)
		car.position = PoliceCar.ring_point(along + i * 12.0)
		car.rotation.y = atan2(-(ahead.x - car.position.x), -(ahead.z - car.position.z))
		add_child(car, true)


## Blocks the ring road with parked police cars and armed officers, on the
## sides of the block the player is not on.
func _set_up_roadblocks() -> void:
	var wanted := ROADBLOCKS_BY_STARS[Heat.stars]
	if _roadblocks.size() >= wanted:
		return
	var player_side := int(PoliceCar.ring_position(last_known_position) / PoliceCar.RING_SIDE)
	# The far side first, then the one after the player's.
	for side: int in [(player_side + 2) % 4, (player_side + 1) % 4]:
		if _roadblocks.size() >= wanted:
			return
		if _roadblocks.has(side):
			continue
		var centre := PoliceCar.ring_point(side * PoliceCar.RING_SIDE + PoliceCar.RING_HALF)
		var along := PoliceCar.ring_point(side * PoliceCar.RING_SIDE + PoliceCar.RING_HALF + 1.0) - centre
		var across := Vector3(along.z, 0, -along.x)
		var parts: Array[Node] = []
		for offset: float in [-2.3, 2.3]:
			var car := PoliceCar.create_police(self)
			car.is_roadblock = true
			car.position = centre + across * offset
			# Nose to tail across the road.
			car.rotation.y = atan2(-across.x, -across.z)
			add_child(car, true)
			parts.append(car)
		_roadblocks[side] = parts
		for offset: float in [-3.0, 3.0]:
			spawn_reinforcement(centre + across * offset + along * 2.5)


## Clears police cars and roadblocks off the road.
func _recall_vehicles() -> void:
	for car in get_tree().get_nodes_in_group(&"police_cars"):
		car.queue_free()
	_roadblocks.clear()


## Puts a fresh officer on any beat whose officer has been killed, and tops
## the response back up while the player is wanted.
func _replace_losses() -> void:
	for index in _patrols.size():
		if not is_instance_valid(_patrols[index]):
			_patrols[index] = _spawn_officer(_farthest_spawn_point())
			_patrols[index].waypoints = patrol_routes[index]
	if Heat.stars >= 2:
		_send_reinforcements()
		_send_cars()
		_set_up_roadblocks()


func _spawn_officer(at: Vector3) -> Officer:
	var officer: Officer = OFFICER_SCENE.instantiate()
	officer.dispatch = self
	officer.position = at
	add_child(officer, true)
	return officer


func _nearest_spawn_point(to: Vector3) -> Vector3:
	var best := spawn_points[0]
	for point in spawn_points:
		if point.distance_squared_to(to) < best.distance_squared_to(to):
			best = point
	return best


## Reinforcements arrive from the corner farthest from where the player was
## last known to be, so they do not appear on top of them.
func _farthest_spawn_point() -> Vector3:
	var best := spawn_points[0]
	for point in spawn_points:
		if point.distance_squared_to(last_known_position) > best.distance_squared_to(last_known_position):
			best = point
	return best
