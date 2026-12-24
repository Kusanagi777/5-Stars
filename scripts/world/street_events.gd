class_name StreetEvents
extends Node3D
## Things that happen in the street whether or not the player has anything
## to do with them. Every so often one starts a little way off: a bag is
## snatched, a deal has gone wrong, or someone leaves their car running.
## There is no mission and no marker beyond a line on the screen and an
## exclamation mark on the map; the player can step in or walk on.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
## Seconds between the end of one event and the start of the next.
const WAIT_LEAST := 70.0
const WAIT_MOST := 130.0
const FIRST_WAIT := 45.0
## Seconds before trying again when there was nowhere to put one.
const RETRY := 10.0
const NEAR := 24.0
const FAR := 60.0
## An event is over once the player has gone this far, or after this long.
const FORGET := 130.0
const LASTS := 100.0
## The bag snatcher.
const THIEF_SPEED := 5.0
const BAG_VALUE := 350
const BAG_REWARD := 250
const GOOD_DEED_HEAT := 15.0
## The deal gone wrong.
const STASH_LEAST := 1200
const STASH_MOST := 2600
const STASH_GOODS := 500
const PATROL_AFTER := 25.0
const GUNFIRE_EARSHOT := 70.0
const COLOR_BAG := Color(0.45, 0.2, 0.12)
const COLOR_STASH := Color(0.12, 0.14, 0.12)

enum Kind { SNATCH, DEAL, RUNNING_CAR }

## Where the event now going on is, for the map; not finite if there is none.
var place := Vector3.INF

var _wait := FIRST_WAIT
var _left := 0.0
var _patrol_wait := 0.0
var _last := -1
# Everyone and everything put in the world for the event going on.
var _parts: Array[Node3D] = []
var _thief: Civilian
var _player: Player


func _ready() -> void:
	name = "StreetEvents"
	add_to_group(&"street_events")


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		return
	if place.is_finite():
		_go_on(delta)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = RETRY
	# Nobody lingers in the street with a chase going on.
	if Heat.stars > 1 or _player.is_riding:
		return
	var kind := randi() % Kind.size()
	if kind == _last:
		kind = (kind + 1) % Kind.size()
	start(kind)


## Starts one of the events near the player. Returns false if there is
## nowhere for it.
func start(kind: Kind) -> bool:
	finish()
	var spots := Kerb.spots(_player.global_position, NEAR, FAR)
	if spots.is_empty():
		return false
	var camera := get_viewport().get_camera_3d()
	for attempt in 12:
		var spot: Dictionary = spots[randi() % spots.size()]
		# People do not appear out of thin air in front of the player.
		if attempt < 8 and camera != null and not camera.is_position_behind(spot.at):
			continue
		if not _is_open(spot):
			continue
		_last = kind
		_left = LASTS
		place = spot.at
		match kind:
			Kind.SNATCH: _snatch(spot)
			Kind.DEAL: _deal(spot)
			Kind.RUNNING_CAR: _running_car(spot)
		return true
	return false


## Clears away whatever is left of the event, sparing anything the player
## has made their own.
func finish() -> void:
	for part in _parts:
		if not is_instance_valid(part):
			continue
		if part is Car and ((part as Car).was_driven or (part as Car).driver != null):
			continue
		if part is Body and (part as Body).carried:
			continue
		part.queue_free()
	_parts.clear()
	_thief = null
	place = Vector3.INF
	_wait = randf_range(WAIT_LEAST, WAIT_MOST)


func _go_on(delta: float) -> void:
	_left -= delta
	if is_instance_valid(_thief):
		place = _thief.global_position
	if _patrol_wait > 0.0:
		_patrol_wait -= delta
		if _patrol_wait <= 0.0:
			_send_patrol()
	var away := _player.global_position.distance_to(place)
	if away > FORGET or (_left <= 0.0 and away > NEAR and Heat.stars < 2):
		finish()


## Room for a car and a few people, clear of walls and other cars.
func _is_open(spot: Dictionary) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.0, 1.0, 6.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP, spot.yaw), spot.at + Vector3.UP * 1.4)
	query.collision_mask = 1 | 4 | Car.LAYER
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _add(part: Node3D, at: Vector3) -> void:
	part.position = at
	add_child(part, true)
	_parts.append(part)


func _person(called: String, at: Vector3, color: Color) -> Civilian:
	var person: Civilian = CIVILIAN_SCENE.instantiate()
	person.name = called
	person.body_color = color
	_add(person, at + Vector3.UP * 0.4)
	return person


func _tell(text: String) -> void:
	get_tree().call_group(&"hud", &"say", text, 6.0)


# --- A bag snatcher.

func _snatch(spot: Dictionary) -> void:
	var along := Vector3.FORWARD.rotated(Vector3.UP, spot.yaw)
	var from: Vector3 = spot.at
	# Along the kerb and back in the old centre. Elsewhere by the pavements,
	# starting up on one, as nobody on foot runs up a kerb.
	var way := PackedVector3Array([from + along * 45.0, from - along * 45.0])
	var life := get_tree().get_first_node_in_group(&"city_life") as CityLife
	if life != null and not StreetGraph.in_centre(from):
		var walk := life.walk_from(StreetGraph.nearest(from))
		if not walk.is_empty():
			from = walk[0]
			along = from.direction_to(walk[1])
			way = walk.slice(1) + walk.slice(0, 1)
	var victim := _person("Victim", from, Color(0.8, 0.7, 0.35))
	victim.is_calling_out = true
	victim.waypoints = PackedVector3Array([victim.global_position])
	_thief = _person("Thief", from + along * 2.0, Color(0.16, 0.16, 0.18))
	_thief.is_thief = true
	_thief.temperament = Civilian.Temperament.RUNNER
	_thief.walk_speed = THIEF_SPEED
	_thief.waypoints = way
	_thief.loses_grip.connect(func(at: Vector3) -> void: _drop_bag(at, victim), CONNECT_ONE_SHOT)
	_tell("\"Stop, thief!\" Someone near you has had their bag snatched")


## The bag falls where the thief was hit. What happens to it is up to the
## player: it sells like any other loot, or its owner will pay to have it.
func _drop_bag(at: Vector3, victim: Civilian) -> void:
	if is_instance_valid(_thief):
		_thief.walk_speed = THIEF_SPEED * 1.2
	_thief = null
	place = at
	var bag := _bag(COLOR_BAG, "pick up the snatched bag", 0.6)
	_add(bag, at)
	var take: Interactable = bag.get_meta(&"take")
	take.usable_when = func(_who: Player) -> bool: return Wallet.has_room()
	take.completed.connect(func(_who: Player) -> void:
		Wallet.add_loot(BAG_VALUE)
		bag.queue_free()
		if not is_instance_valid(victim):
			return
		place = victim.global_position
		_tell("Give the bag back for a reward, or keep it to sell")
		var give := Interactable.create("give the bag back", 0.6, &"", true, 1.6)
		give.position.y = 0.9
		give.usable_when = func(_asked: Player) -> bool:
			return Wallet.loot_count > 0 and Wallet.loot_value >= BAG_VALUE and victim.state == Civilian.State.ROUTINE
		give.completed.connect(func(_giver: Player) -> void:
			Wallet.give_up(BAG_VALUE)
			Wallet.add_cash(BAG_REWARD)
			Heat.shake_description(GOOD_DEED_HEAT)
			victim.is_calling_out = false
			_tell("\"Thank you!\" They give you $%d" % BAG_REWARD)
			_left = minf(_left, 15.0))
		victim.add_child(give))


# --- A deal gone wrong.

func _deal(spot: Dictionary) -> void:
	var along := Vector3.FORWARD.rotated(Vector3.UP, spot.yaw)
	var aside := along.cross(Vector3.UP)
	Sfx.play_at(&"shot", spot.at, 8.0)
	get_tree().create_timer(0.4, false).timeout.connect(func() -> void: Sfx.play_at(&"shot", spot.at, 8.0))
	get_tree().call_group(&"witnesses", &"hear_noise", spot.at, GUNFIRE_EARSHOT)
	for index in 2:
		var body := Body.create([Color(0.3, 0.1, 0.1), Color(0.15, 0.2, 0.3)][index], &"murder", Heat.new_crime_id(),
			randi_range(80, 260), &"civilian" if index == 0 else &"civilian_b")
		# These two are none of the player's doing, so nobody reports them.
		body.found = true
		_add(body, spot.at + along * (2.0 - index * 4.5) + Vector3.UP * 0.1)
		body.rotation.y = randf() * TAU
	# One is still standing, and is not going to let the money go.
	var survivor := _person("Dealer", spot.at + aside * 1.2 - along, Color(0.12, 0.12, 0.12))
	survivor.is_staff = true
	survivor.flees = false
	survivor.nerve = Civilian.Nerve.ARMED
	survivor.report_delay = 9999.0  # The last person to call the police.
	survivor.waypoints = PackedVector3Array([survivor.global_position])
	var money := randi_range(STASH_LEAST / 50, STASH_MOST / 50) * 50
	var bag := _bag(COLOR_STASH, "take the money bag", 1.2)
	_add(bag, spot.at - along * 0.4)
	var take: Interactable = bag.get_meta(&"take")
	take.crime = &"theft"
	take.completed.connect(func(_who: Player) -> void:
		Wallet.add_marked(money)
		if Wallet.has_room():
			Wallet.add_loot(STASH_GOODS)
		if is_instance_valid(survivor):
			survivor.witness_instant_crime(&"theft", take.last_crime_id, true)
		bag.queue_free())
	_patrol_wait = PATROL_AFTER
	_tell("Gunshots nearby: a deal has gone wrong. The police will not be long")


## Someone heard the shots: a patrol comes to look.
func _send_patrol() -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch == null or not place.is_finite():
		return
	var from := Kerb.spots(place, 40.0, 75.0)
	if from.is_empty():
		return
	for index in 2:
		var spot: Dictionary = from[randi() % from.size()]
		var officer := dispatch.make_officer(Vector3.ZERO)
		officer.waypoints = PackedVector3Array([place + Vector3(3, 0, 0), place + Vector3(-3, 0, 2)])
		_add(officer, spot.at + Vector3.UP * 0.4)
		officer.hear_noise(place, INF)


# --- A car left running.

func _running_car(spot: Dictionary) -> void:
	var car := Car.create(Color.WHITE, Heat.new_crime_id())
	car.model = Car.MODELS[randi() % Car.MODELS.size()]
	car.is_luxury = randf() < 0.4
	car.is_locked = false
	car.is_started = true
	car.left_running = true
	car.rotation.y = spot.yaw
	_add(car, spot.at + Vector3.UP * 0.4)
	var along := Vector3.FORWARD.rotated(Vector3.UP, spot.yaw)
	var right := along.cross(Vector3.UP)
	var driver := _person("Driver", spot.at + right * 3.0 + along * 7.0, Color(0.3, 0.4, 0.55))
	driver.temperament = Civilian.Temperament.FIGHTER
	driver.car_key = car.key_id
	driver.wait_time = 9.0
	# On the pavement with their back to it, then a stroll and a glance back.
	driver.waypoints = PackedVector3Array([driver.global_position, driver.global_position + along * 9.0])
	_tell("Someone near you has left their car running")


## A bag on the ground with something in it, and what picks it up under
## the meta "take".
func _bag(color: Color, prompt: String, hold: float) -> Node3D:
	var bag := Node3D.new()
	bag.name = "Bag"
	Greybox.box(bag, "Sack", Vector3(0, 0.17, 0), Vector3(0.55, 0.32, 0.3), color, false)
	Greybox.box(bag, "Strap", Vector3(0, 0.37, 0), Vector3(0.3, 0.06, 0.05), color.lightened(0.25), false)
	var take := Interactable.create(prompt, hold, &"", true, 1.2)
	take.position.y = 0.4
	bag.add_child(take)
	bag.set_meta(&"take", take)
	return bag
