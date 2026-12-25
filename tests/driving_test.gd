extends SceneTree
## Headless test of car theft and driving: getting in by window, key and
## slim jim, hot-wiring, driving, selling at the car drop, witnesses,
## running people down, and being busted at the wheel. Run with:
##   godot --headless --script res://tests/driving_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Car, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D
var _reports: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	var wallet: Node = root.get_node("Wallet")
	var loadout: Node = root.get_node("Loadout")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	# Store security has a test of its own.
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	_player = _main.get_node("Player")
	var cars := get_nodes_in_group("cars")
	_check(cars.size() == 11, "eleven cars are parked around the city")
	var owners := 0
	for civilian in get_nodes_in_group("civilians"):
		if civilian.car_key != 0:
			owners += 1
		civilian.free()
	_check(owners == 5, "five of the owners are standing by their cars")
	for officer in get_nodes_in_group("officers"):
		officer.free()
	var dispatch: Node = get_first_node_in_group("police_dispatch")
	dispatch.process_mode = Node.PROCESS_MODE_DISABLED
	heat.crime_reported.connect(func(crime: StringName, _position: Vector3) -> void: _reports.append(crime))
	await _physics_frames(10)

	# --- Smashing the window and hot-wiring. ---
	var car: CharacterBody3D = cars[0]
	_stand_at_door(car)
	await _physics_frames(5)
	_check(_prompt() == "smash the window", "a locked car's window can be smashed")
	await _hold_interact(100)
	_check(not car.is_locked and car.window_broken, "smashing the window gets the door open")
	_check(_prompt() == "hot-wire the car", "an open car still has to be hot-wired")
	await _hold_interact(370)
	_check(car.is_started, "hot-wiring takes six seconds")
	_check(heat.heat == 0.0, "a theft nobody sees adds no heat")
	await _hold_interact(30)
	_check(_player.vehicle == car, "the player gets in")

	# --- Driving. ---
	var start := car.global_position
	var heading: float = car.rotation.y
	Input.action_press("accelerate")
	await _physics_frames(150)
	_check(car.speed > 10.0, "the car picks up speed (%.1f m/s)" % car.speed)
	_check(car.global_position.x - start.x > 10.0, "it drives the way it is facing")
	_check(_player.global_position.distance_to(car.global_position) < 0.1, "the player rides along")
	Input.action_press("interact")
	await _physics_frames(3)
	Input.action_release("interact")
	_check(_player.vehicle == car, "nobody gets out of a moving car")
	Input.action_press("move_left")
	await _physics_frames(20)
	Input.action_release("move_left")
	Input.action_release("accelerate")
	_check(car.rotation.y > heading + 0.2, "it steers")
	car.speed = 0.0
	await _physics_frames(5)
	await _tap_interact()
	_check(_player.vehicle == null and _player.global_position.distance_to(car.global_position) < 3.0,
		"stopped, the player can get out beside it")

	# --- Selling at the car drop. ---
	var drop: Area3D = get_first_node_in_group("car_drops")
	car.global_position = Vector3(drop.global_position.x, 0, drop.global_position.z)
	car.rotation.y = 0.0
	_stand_at_door(car)
	await _physics_frames(5)
	_check(_prompt() == "get in", "a car that is running needs no more work")
	await _hold_interact(30)
	_check(car.driver_prompt().begins_with("sell"), "on the car drop, the car can be sold")
	await _tap_interact()
	await _physics_frames(3)
	_check(wallet.cash == 1400 and not is_instance_valid(car), "a car with a smashed window sells for $1,400 (cash %d)" % wallet.cash)
	_check(_player.vehicle == null, "selling puts the player back on foot")

	# --- The owner's key. ---
	car = cars[2]
	var owner_civilian := _spawn_civilian(car.global_position + Vector3(6, 0, 0))
	owner_civilian.car_key = car.key_id
	owner_civilian.die(&"murder", heat.new_crime_id())
	await _physics_frames(3)
	var body: Node3D = get_first_node_in_group("bodies")
	_player.global_position = body.global_position + Vector3(0.6, 0.1, 0)
	await _physics_frames(5)
	await _hold_interact(100)
	_check(wallet.has_key(car.key_id), "searching the owner's body finds the key")
	body.free()
	_stand_at_door(car)
	await _physics_frames(5)
	_check(_prompt() == "unlock the car with its key", "the key opens the car")
	await _hold_interact(30)
	await _hold_interact(30)
	_check(_player.vehicle == car and not car.window_broken, "with the key there is nothing to smash or hot-wire")
	await _tap_interact()

	# --- Slim jim and wiring kit. ---
	wallet.add_cash(1000)
	_check(loadout.buy(&"slim_jim") and loadout.buy(&"wiring_kit"), "the dealer sells a slim jim and a wiring kit")
	car = cars[1]
	_stand_at_door(car)
	await _physics_frames(5)
	_check(_prompt() == "slip the lock", "a slim jim opens a door without breaking anything")
	await _hold_interact(190)
	_check(not car.is_locked and not car.window_broken, "the window is left alone")
	await _hold_interact(155)
	_check(car.is_started, "a wiring kit hot-wires in under three seconds")

	# --- Witnesses see one theft, however many steps it takes. ---
	heat.reset()
	_reports.clear()
	car = cars[3]
	_stand_at_door(car)
	var witness := _spawn_civilian(_player.global_position + Vector3(0, 0, 5))
	witness.flees = false
	witness.rotation.y = PI  # Facing north... toward the player.
	witness.look_at(_player.global_position, Vector3.UP)
	await _physics_frames(5)
	await _hold_interact(190)
	await _hold_interact(155)
	await _physics_frames(360)
	_check(_reports == [&"vehicle_theft"], "breaking in and hot-wiring in front of someone is reported once (%s)" % [_reports])
	witness.free()

	# --- Running someone down. ---
	await _hold_interact(30)
	_check(_player.vehicle == car, "the player gets into the last car")
	car.global_position = Vector3(-20, 0, 35)
	car.rotation.y = -PI / 2  # Facing east along the south road.
	var victim := _spawn_civilian(Vector3(0, 0, 35))
	victim.flees = false
	Input.action_press("accelerate")
	await _physics_frames(200)
	Input.action_release("accelerate")
	_check(not is_instance_valid(victim) or victim.health < 100.0, "hitting someone at speed hurts them")

	# --- Brakes, reverse and the handbrake. ---
	for leftover in get_nodes_in_group("civilians") + get_nodes_in_group("bodies"):
		leftover.free()
	car.global_position = Vector3(-60, 0, 48)
	car.rotation.y = -PI / 2  # Facing east along the highway.
	car.speed = 0.0
	Input.action_press("accelerate")
	await _physics_frames(30)
	_check(car.speed > 6.0, "the car pulls away hard (%.1f m/s in half a second)" % car.speed)
	await _physics_frames(150)
	Input.action_press("move_left")
	await _physics_frames(30)
	var grip_slide: float = absf(car.slip)
	_check(grip_slide < 4.0, "the tyres hold in an ordinary corner (%.1f m/s sideways)" % grip_slide)
	Input.action_release("move_left")
	await _physics_frames(30)
	var before_handbrake: float = car.speed
	car.rotation.y = -PI / 2
	Input.action_press("handbrake")
	Input.action_press("move_left")
	await _physics_frames(30)
	_check(car.is_handbraking and absf(car.slip) > grip_slide + 2.0,
			"the handbrake throws the car sideways (%.1f m/s sideways)" % absf(car.slip))
	_check(car.speed < before_handbrake - 2.0, "and scrubs off speed")
	Input.action_release("handbrake")
	Input.action_release("move_left")
	Input.action_release("accelerate")
	await _physics_frames(60)
	_check(absf(car.slip) < 0.5, "letting go lets the tyres bite again")
	Input.action_press("brake")
	await _physics_frames(240)
	Input.action_release("brake")
	_check(car.speed < -3.0 and car.speed >= -6.01, "the brake stops the car and then reverses it (%.1f m/s)" % car.speed)
	car.speed = 0.0
	car.slip = 0.0

	# --- Shooting from the driver's seat. ---
	var combat: Node = _player.get_node("Combat")
	wallet.add_cash(10000)
	for id: StringName in [&"pistol", &"rifle"]:
		loadout.buy(id)
		loadout.equip(id)
	car.global_position = Vector3(-60, 0, 48)
	car.rotation.y = -PI / 2
	_player.get_node("CameraPivot").global_rotation.y = -PI / 2
	_player.get_node("CameraPivot/SpringArm3D").rotation.x = 0.0
	var target := _spawn_civilian(Vector3(-48, 0, 48))
	target.flees = false
	await _physics_frames(10)
	_check(not combat.attack(), "nobody throws punches from the driver's seat")
	combat.draw(&"rifle")
	_check(not combat.attack(), "a heavy weapon cannot be used at the wheel")
	combat.draw(&"pistol")
	Input.action_press("drive_aim")
	await _physics_frames(30)
	_check(_player.is_aiming, "the driver can aim a side arm")
	_check(combat.attack() and target.health < 100.0, "and shoot someone from the car (health %.0f)" % target.health)
	Input.action_release("drive_aim")
	combat.draw(&"")
	target.free()
	heat.reset()

	# --- Busted at the wheel. ---
	dispatch.bust()
	await _physics_frames(3)
	_check(_player.vehicle == null and _player.visible, "being caught pulls the player out of the car")

	print("Driving test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


## Puts the player on foot next to the driver's door.
func _stand_at_door(car: Node3D) -> void:
	_player.global_position = car.to_global(Vector3(-1.9, 0.1, 0.2))


func _prompt() -> String:
	return _player.focused.get_prompt(_player) if _player.focused != null else ""


func _tap_interact() -> void:
	Input.action_press("interact")
	await _physics_frames(2)
	Input.action_release("interact")
	await _physics_frames(2)


func _hold_interact(frames: int) -> void:
	Input.action_press("interact")
	await _physics_frames(frames)
	Input.action_release("interact")
	await _physics_frames(2)

func _spawn_civilian(at: Vector3) -> CharacterBody3D:
	var civilian: CharacterBody3D = load(CIVILIAN_SCENE).instantiate()
	civilian.position = at
	_main.add_child(civilian)
	return civilian


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
