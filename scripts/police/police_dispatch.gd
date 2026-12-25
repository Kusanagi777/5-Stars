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
## Helicopters over the player at each star level, and how long another
## takes to come after one is shot down.
const HELICOPTERS_BY_STARS: Array[int] = [0, 0, 0, 0, 1, 1]
## Dogs after a player on foot at each star level.
const DOGS_BY_STARS: Array[int] = [0, 0, 0, 1, 2, 2]
const DOG_SCENE := preload("res://scenes/police/police_dog.tscn")
const HELICOPTER_REPLACED := 75.0
const HELICOPTER_FROM := 190.0
## A wanted player on a roof. From this height above whoever is below, out
## of reach, the police watch the ways down instead of running underneath.
const ROOF_HEIGHT := 2.2
const ROOF_CHECK := 0.4
## Ways down are looked for this far around, with tops this near the
## height the player was seen at.
const ROOF_WAYS_WITHIN := 45.0
const ROOF_WAY_TOP := 1.5
## The paths are found afresh once the player has moved this far.
const ROOF_PATHS_FOR := 40.0
## At this many stars a helicopter comes for a player who has been up on
## the roofs this long, though the stars alone would not bring one.
const ROOF_HELICOPTER_FROM_STARS := 3
const ROOF_HELICOPTER_AFTER := 20.0
## From this many stars the police lay spikes ahead of the player's car,
## if it is going at least this fast, with this long between strips.
const SPIKES_FROM_STARS := 3
const SPIKES_MIN_SPEED := 9.0
const SPIKES_EVERY := 24.0
const SPIKES_RETRY := 1.5
## Seconds an emptied police car stays where its crew left it.
const EMPTY_CAR_TIME := 20.0
## Share of the cash carried that is taken when the player is caught. What
## is in the bank is safe.
const CASH_PENALTY := 0.5
## The share taken from a player who gives themselves up.
const SURRENDER_PENALTY := 0.25
## Seconds between checks that replace officers who have been killed.
const TOP_UP_INTERVAL := 10.0

## Officers further away than this are not counted as part of the response.
const ON_CALL_RANGE := 300.0
## Police do not arrive, or block the road, closer to the player than this.
const ARRIVAL_MIN_DISTANCE := 60.0
const ROADBLOCK_MIN_DISTANCE := 30.0
const ROADBLOCK_CAR_SPACING := 4.6

var patrol_routes: Array[PackedVector3Array] = []
var spawn_points := PackedVector3Array()
## Where the player is put back after being caught.
var respawn_point := Vector3.ZERO
## Where police last knew the player to be.
var last_known_position := Vector3.ZERO
## How the player was moving when last seen, in metres a second. Officers
## use it to cut the player off and to search the way they were heading.
var last_known_heading := Vector3.ZERO

## True while at least one officer can see the wanted player.
var player_spotted: bool:
	get:
		return _since_sighting < 0.5

## True while the place the police last knew the player to be is a roof, and
## the ladders and pipes down from it, nearest first.
var on_roof := false
var ways_down: Array[Ladder] = []
## Paths round the buildings about that roof. Null in the old centre, which
## has a navigation mesh.
var streets_round: RoundBuildings
var _roof_wait := 0.0
var _roof_time := 0.0

## True if the player gave themselves up the last time they were caught.
var gave_up := false

var _since_sighting := INF
var _helicopter_wait := 0.0
var _spikes_wait := SPIKES_EVERY / 3.0
var _officers_spawned := 0
## Seconds before an officer who has stopped answering is looked for, and
## how far away the one sent can be.
const RADIO_TIME := 45.0
const RADIO_REACH := 150.0
var _quiet_at := Vector3.ZERO
var _quiet_left := 0.0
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


## An officer on the beat has gone quiet. After a while the nearest other
## one is sent to where they last were.
func officer_quiet(at: Vector3) -> void:
	if _quiet_left <= 0.0:
		_quiet_at = at
		_quiet_left = RADIO_TIME


func _check_on_quiet() -> void:
	var nearest: Officer
	var best := RADIO_REACH
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		var away := officer.global_position.distance_to(_quiet_at)
		if not officer.is_guard and officer.state == Officer.State.PATROL and away < best:
			nearest = officer
			best = away
	if nearest != null and nearest.lure(_quiet_at):
		nearest._speak("No answer from them. Going to look")


func _physics_process(delta: float) -> void:
	if _quiet_left > 0.0:
		_quiet_left -= delta
		if _quiet_left <= 0.0:
			_check_on_quiet()
	_since_sighting += delta
	_helicopter_wait = maxf(_helicopter_wait - delta, 0.0)
	for car: PoliceCar in get_tree().get_nodes_in_group(&"police_cars"):
		if car.crew_deployed and car.deployed_time > EMPTY_CAR_TIME:
			car.queue_free()
	_update_spikes(delta)
	_update_roof(delta)
	_top_up_wait -= delta
	if _top_up_wait <= 0.0:
		_top_up_wait = TOP_UP_INTERVAL
		_replace_losses()


## Called by an officer every frame they can see the wanted player.
func report_sighting(position: Vector3, heading := Vector3.ZERO) -> void:
	last_known_position = position
	last_known_heading = Vector3(heading.x, 0.0, heading.z)
	_since_sighting = 0.0
	Heat.notify_player_spotted()


## Called when an officer completes an arrest, or with `killed` when the
## player is shot down. Either way the player loses their loot and a share
## of their cash and restarts at the hideout.
func bust(killed := false) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	gave_up = not killed and player != null and player.is_surrendering
	var loot_lost := Wallet.loot_value
	var cash_lost := Wallet.confiscate(SURRENDER_PENALTY if gave_up else CASH_PENALTY)
	Heat.reset()
	_since_sighting = INF
	if player != null:
		player.drop_carried()
		player.leave_vehicle()
		player.global_position = respawn_point
		player.revive()
	_settle_world()
	_recall_vehicles()
	# Heat is cleared last, after everything that could have raised it again.
	Heat.reset()
	busted.emit(cash_lost, loot_lost, killed)


## Puts the city back to an ordinary day after the player is caught or
## killed: nobody is still phoning it in, no bodies are waiting to be
## found, the extra police are gone, and alarms and cameras are quiet.
## Without this the old trouble raises the heat again the moment it clears.
func _settle_world() -> void:
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		if officer.is_reinforcement:
			officer.queue_free()
		else:
			officer.stand_down()
	for tow in get_tree().get_nodes_in_group(&"atm_tows") + get_tree().get_nodes_in_group(&"cash_boxes"):
		tow.queue_free()
	for dog in get_tree().get_nodes_in_group(&"police_dogs"):
		dog.queue_free()
	get_tree().call_group(&"strongholds", &"settle")
	for civilian: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		civilian.calm()
	for body in get_tree().get_nodes_in_group(&"bodies"):
		body.queue_free()
	for house: House in get_tree().get_nodes_in_group(&"houses"):
		house.alarm_left = 0.0
	for camera: SecurityCamera in get_tree().get_nodes_in_group(&"cameras"):
		camera.perception.awareness = 0.0
		camera.since_recorded = INF
	for cctv: Cctv in get_tree().get_nodes_in_group(&"cctv"):
		cctv.wipe()


func _on_crime_reported(_crime: StringName, position: Vector3) -> void:
	last_known_position = position
	last_known_heading = Vector3.ZERO


func _on_stars_changed(stars: int) -> void:
	_send_reinforcements()
	if stars < 2:
		_recall_vehicles()
	else:
		_send_cars()
		_set_up_roadblocks()
		_send_helicopter()
		_send_dogs()


## Keeps track of whether the player is up on the roofs, and calls in the
## helicopter if they stay there.
func _update_roof(delta: float) -> void:
	if Heat.stars < 2:
		on_roof = false
		_roof_time = 0.0
		return
	if on_roof and Heat.stars >= ROOF_HELICOPTER_FROM_STARS:
		var was := _roof_time
		_roof_time += delta
		if was < ROOF_HELICOPTER_AFTER and _roof_time >= ROOF_HELICOPTER_AFTER and _send_helicopter(true):
			get_tree().call_group(&"hud", &"warn", "You have been on the roofs too long. A helicopter is coming")
	elif not on_roof:
		_roof_time = maxf(_roof_time - delta, 0.0)
	_roof_wait -= delta
	if _roof_wait > 0.0:
		return
	_roof_wait = ROOF_CHECK
	var was_up := on_roof
	on_roof = _is_roof(last_known_position)
	ways_down.clear()
	if not on_roof:
		return
	if StreetGraph.in_centre(last_known_position):
		streets_round = null
	elif streets_round == null or streets_round.centre.distance_to(last_known_position) > ROOF_PATHS_FOR:
		streets_round = RoundBuildings.new(last_known_position)
	for way: Ladder in get_tree().get_nodes_in_group(&"ladders"):
		if absf(way.top - last_known_position.y) < ROOF_WAY_TOP and _across(way) < ROOF_WAYS_WITHIN:
			ways_down.append(way)
	ways_down.sort_custom(func(a: Ladder, b: Ladder) -> bool: return _across(a) < _across(b))
	if not was_up and player_spotted:
		get_tree().call_group(&"hud", &"warn", "Police are covering the ways down from this roof")


## Nothing at all for the way up to the very roof the player is on.
func _across(way: Ladder) -> float:
	if Geometry2D.is_point_in_polygon(Vector2(last_known_position.x, last_known_position.z), way.roof):
		return 0.0
	return Vector2(way.global_position.x - last_known_position.x, way.global_position.z - last_known_position.z).length()


## True for a place on top of a building with the sky over it. In mid air,
## on a jump between two, it stays as it was.
func _is_roof(place: Vector3) -> bool:
	var ground := 0.0 if StreetGraph.in_centre(place) else Terrain.height_at(place.x, place.z)
	if place.y - ground < ROOF_HEIGHT:
		return false
	var space := get_world_3d().direct_space_state
	var up := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 1.5, place + Vector3.UP * 6.0, 1)
	if not space.intersect_ray(up).is_empty():
		return false
	var down := PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.5, place + Vector3.DOWN * 60.0, 1)
	var under := space.intersect_ray(down)
	if under.is_empty() or place.y - (under["position"] as Vector3).y > 1.5:
		return on_roof
	return (under["collider"] as Node).name != &"Roads"  # A bridge is only a road.


## Sends a helicopter if the stars call for one, or `early` before they do,
## and none is up. It comes in from out of sight. True if one was sent.
func _send_helicopter(early := false) -> bool:
	if (HELICOPTERS_BY_STARS[Heat.stars] == 0 and not early) or _helicopter_wait > 0.0:
		return false
	for helicopter: PoliceHelicopter in get_tree().get_nodes_in_group(&"police_helicopters"):
		if helicopter.state not in [PoliceHelicopter.State.FALLING, PoliceHelicopter.State.WRECK]:
			return false
	var from := last_known_position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * HELICOPTER_FROM
	add_child(PoliceHelicopter.create(self, from + Vector3.UP * 70.0), true)
	return true


## Lets a dog loose, up to what the stars call for, if the player is on
## foot. Dogs come with whoever is arriving.
func _send_dogs() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.vehicle != null or player.is_riding:
		return
	for i in DOGS_BY_STARS[Heat.stars] - get_tree().get_nodes_in_group(&"police_dogs").size():
		var dog: PoliceDog = DOG_SCENE.instantiate()
		dog.dispatch = self
		dog.position = dog_arrival()
		dog.exit_point = dog.position
		add_child(dog, true)


## In a car chase somebody gets ahead now and then, and throws a strip of
## spikes across the road the player is on.
func _update_spikes(delta: float) -> void:
	if Heat.stars < SPIKES_FROM_STARS:
		_spikes_wait = SPIKES_EVERY / 3.0
		return
	_spikes_wait = maxf(_spikes_wait - delta, 0.0)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if _spikes_wait > 0.0 or player == null or player.vehicle == null or not Heat.fits_car:
		return
	if player.vehicle.tyres_flat or player.vehicle.speed < SPIKES_MIN_SPEED:
		return
	_spikes_wait = SPIKES_RETRY
	if lay_spikes(player.vehicle) != null:
		_spikes_wait = SPIKES_EVERY
		get_tree().call_group(&"hud", &"warn", "Spike strip ahead! Go round the end with the orange post")


## Lays a strip ahead of a car, with an officer beside it. Returns null if
## there is nowhere to put one.
func lay_spikes(car: Car) -> SpikeStrip:
	var spot := SpikeStrip.spot_ahead(car)
	if spot.is_empty():
		return null
	var strip := SpikeStrip.create(spot)
	add_child(strip, true)
	# At the kerb end, off the road.
	spawn_reinforcement(strip.to_global(Vector3(strip.from_x + signf(strip.from_x) * 1.2, 0.4, 0)))
	return strip


## Where a dog is let loose. In the real city two streets can be close
## together and a long way round, so the handler picks the best of a few.
func dog_arrival() -> Vector3:
	var best := _farthest_spawn_point()
	if StreetGraph.in_centre(last_known_position):
		return best
	var target := StreetGraph.nearest(last_known_position)
	var shortest := INF
	for attempt in 6:
		var spot := _street_arrival(last_known_position)
		var length := 0.0
		var from := spot
		for index in StreetGraph.route(StreetGraph.nearest(spot), target):
			length += from.distance_to(StreetGraph.point(index))
			from = StreetGraph.point(index)
		# A route that stops short has the rest still to go, and then some.
		length += from.distance_to(last_known_position) * 3.0
		if length < shortest:
			shortest = length
			best = spot
	return best


## One has been shot down: the next takes a while.
func helicopter_lost() -> void:
	_helicopter_wait = HELICOPTER_REPLACED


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
		# The old centre's patrols are no help to a chase across the city.
		var away := officer.global_position.distance_to(last_known_position)
		if officer.state != Officer.State.LEAVE and not officer.is_guard and away < ON_CALL_RANGE:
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
		# Start on the road toward the scene, each car a little ahead of
		# the last, facing the way it will drive.
		car.position = Roads.ahead(spawn, last_known_position, i * 12.0)
		var ahead := Roads.ahead(spawn, last_known_position, i * 12.0 + 10.0)
		if not StreetGraph.in_centre(last_known_position):
			# Out in the real city the car starts where it arrives,
			# pointing at the scene, and finds its own way by the streets.
			car.position = spawn
			ahead = last_known_position
		if not ahead.is_equal_approx(car.position):
			car.rotation.y = atan2(-(ahead.x - car.position.x), -(ahead.z - car.position.z))
		add_child(car, true)


## Blocks the streets round the player with parked police cars and armed
## officers: the nearest stretches of road other than the one they are on.
func _set_up_roadblocks() -> void:
	var wanted := ROADBLOCKS_BY_STARS[Heat.stars]
	# Roadblocks go on the old centre's street grid only, for now.
	if _roadblocks.size() >= wanted or not StreetGraph.in_centre(last_known_position):
		return
	var stretches := Roads.stretches()
	var order: Array = range(stretches.size())
	order.sort_custom(func(a: int, b: int) -> bool:
		var to_a: float = stretches[a]["centre"].distance_squared_to(last_known_position)
		var to_b: float = stretches[b]["centre"].distance_squared_to(last_known_position)
		return to_a < to_b if not is_equal_approx(to_a, to_b) else a < b)
	for index: int in order:
		if _roadblocks.size() >= wanted:
			return
		var centre: Vector3 = stretches[index]["centre"]
		if _roadblocks.has(index) or centre.distance_to(last_known_position) < ROADBLOCK_MIN_DISTANCE:
			continue
		var along: Vector3 = stretches[index]["along"]
		var across := Vector3(along.z, 0, -along.x)
		var parts: Array[Node] = []
		# Enough cars, nose to tail, to close the road from kerb to kerb.
		var width: float = stretches[index]["width"]
		var cars := maxi(roundi(width / ROADBLOCK_CAR_SPACING), 2)
		for slot in cars:
			var offset := (slot - (cars - 1) / 2.0) * ROADBLOCK_CAR_SPACING
			var car := PoliceCar.create_police(self)
			car.is_roadblock = true
			car.position = centre + across * offset
			car.rotation.y = atan2(-across.x, -across.z)
			add_child(car, true)
			parts.append(car)
		_roadblocks[index] = parts
		for offset: float in [-3.0, 3.0]:
			spawn_reinforcement(centre + across * offset + along * 2.5)


## Clears police cars and roadblocks off the road.
func _recall_vehicles() -> void:
	for car in get_tree().get_nodes_in_group(&"police_cars"):
		car.queue_free()
	# The helicopter flies off by itself, unless the player has been caught.
	if Heat.heat <= 0.0:
		for helicopter in get_tree().get_nodes_in_group(&"police_helicopters"):
			helicopter.queue_free()
		_helicopter_wait = 0.0
	for strip in get_tree().get_nodes_in_group(&"spike_strips"):
		strip.queue_free()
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
		_send_helicopter()
		_send_dogs()


func _spawn_officer(at: Vector3) -> Officer:
	var officer := make_officer(at)
	add_child(officer, true)
	return officer


## Officers sent on foot to look into a noise. They are nobody's beat: who
## asked for them clears them away.
func send_patrol(place: Vector3, count: int) -> Array[Officer]:
	var sent: Array[Officer] = []
	var from := Kerb.spots(place, 40.0, 75.0)
	for index in (count if not from.is_empty() else 0):
		var officer := make_officer(from[randi() % from.size()].at + Vector3.UP * 0.4)
		officer.waypoints = PackedVector3Array([place + Vector3(3, 0, 0), place + Vector3(-3, 0, 2)])
		add_child(officer, true)
		officer.hear_noise(place, INF)
		sent.append(officer)
	return sent


## An officer ready to be put in the world by whoever asked for one.
func make_officer(at: Vector3) -> Officer:
	var officer: Officer = OFFICER_SCENE.instantiate()
	officer.dispatch = self
	officer.squad_index = _officers_spawned
	_officers_spawned += 1
	officer.position = at
	return officer


## Somewhere on the real city's streets for police to arrive: a street or
## so from the place, out of the player's lap. The place itself if no
## street is near.
func _street_arrival(place: Vector3) -> Vector3:
	var spots := StreetGraph.points_around(place, ARRIVAL_MIN_DISTANCE, ARRIVAL_MIN_DISTANCE * 2.0)
	# Not in a tunnel or on a bridge, which may pass far over or under.
	for attempt in 8:
		if spots.is_empty():
			break
		var spot := spots[randi() % spots.size()]
		var open_road := true
		for arc: int in StreetGraph.arcs_from(spot):
			if StreetGraph.arc_flags(arc) & (StreetGraph.BRIDGE | StreetGraph.TUNNEL) != 0:
				open_road = false
		if open_road:
			return StreetGraph.point(spot) + Vector3.UP * 0.4
	return place


func _nearest_spawn_point(to: Vector3) -> Vector3:
	if not StreetGraph.in_centre(to):
		return _street_arrival(to)
	var best := spawn_points[0]
	for point in spawn_points:
		if point.distance_squared_to(to) < best.distance_squared_to(to):
			best = point
	return best


## Reinforcements arrive at the nearest junction that is not on top of
## where the player was last known to be.
func _farthest_spawn_point() -> Vector3:
	if not StreetGraph.in_centre(last_known_position):
		return _street_arrival(last_known_position)
	var best := spawn_points[0]
	var best_distance := INF
	var farthest := spawn_points[0]
	for point in spawn_points:
		var distance := point.distance_to(last_known_position)
		if distance >= ARRIVAL_MIN_DISTANCE and distance < best_distance:
			best = point
			best_distance = distance
		if distance > farthest.distance_to(last_known_position):
			farthest = point
	return best if best_distance < INF else farthest
