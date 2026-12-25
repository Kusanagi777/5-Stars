extends SceneTree
## Headless test of burglary: forcing and picking a door, taking valuables,
## the carrying limit, being seen inside, and the alarm. Run with:
##   godot --headless --script res://tests/burglary_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, House, ...) or autoloads as types.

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
	var house: Node3D = _main.get_node("CityBlock/HouseWest")
	var alarmed: Node3D = _main.get_node("CityBlock/HouseNorthWest")
	_check(get_nodes_in_group("houses").size() == 30, "there are thirty houses to burgle")
	_check(is_instance_valid(house.resident) and is_instance_valid(alarmed.resident), "each house has a resident")
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	get_first_node_in_group("police_dispatch").free()
	heat.crime_reported.connect(func(crime: StringName, _position: Vector3) -> void: _reports.append(crime))
	await _physics_frames(10)

	# --- Forcing the door. HouseWest's door is in its north wall. ---
	var door_step := house.global_position + Vector3(0, 0.1, -5.9)
	_player.global_position = door_step
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.get_prompt(_player) == "force the door",
		"a locked door can be forced")
	Input.action_press("interact")
	await _physics_frames(200)
	_check(not house.is_open, "forcing a door takes more than three seconds")
	await _hold_interact(180)
	_check(house.is_open, "after six seconds the door gives way")
	_check(heat.heat == 0.0, "a break-in nobody sees adds no heat")

	# --- Taking valuables. ---
	_player.global_position = house.global_position + Vector3(-5.4, 0.1, 3.8)
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "take the jewellery", "jewellery can be taken")
	await _hold_interact(100)
	_check(wallet.loot_value == 2000 and wallet.loot_count == 1, "the jewellery is $2,000 of loot")
	_check(_player.focused == null, "it can only be taken once")
	_player.global_position = house.global_position + Vector3(5.4, 0.1, 3.8)
	await _physics_frames(5)
	await _hold_interact(100)
	_check(wallet.loot_value == 3400 and wallet.loot_count == 2, "the laptop is $1,400 of loot")
	var cash_before: int = wallet.cash
	_player.global_position = house.global_position + Vector3(-5.4, 0.1, -3.6)
	await _physics_frames(5)
	await _hold_interact(100)
	_check(wallet.cash == cash_before + 1000 and wallet.loot_count == 2, "the cash stash goes straight to cash")

	# --- The carrying limit. ---
	wallet.add_loot(100)
	house.reset()
	_check(not house.is_open, "a reset house is locked again")
	_player.global_position = house.global_position + Vector3(-5.4, 0.1, 3.8)
	await _physics_frames(5)
	_check(wallet.loot_count == 3 and _player.focused == null, "with three pieces of loot the bag is full")
	wallet.add_cash(5000)
	_check(loadout.buy(&"duffel_bag"), "the dealer sells a duffel bag")
	await _physics_frames(5)
	_check(_player.focused != null, "a duffel bag makes room for more")
	wallet.sell_loot()
	_check(wallet.loot_count == 0, "selling to the fence empties the bag")

	# --- Lock picks. ---
	_check(loadout.buy(&"lock_picks"), "the dealer sells lock picks")
	_player.global_position = door_step
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.get_prompt(_player) == "pick the lock",
		"with lock picks the door can be picked")
	await _hold_interact(145)
	_check(house.is_open, "picking takes about two seconds")

	# --- Being seen inside. ---
	heat.reset()
	_reports.clear()
	_player.global_position = house.global_position + Vector3(-3, 0.1, 3)
	var witness: CharacterBody3D = load(CIVILIAN_SCENE).instantiate()
	witness.flees = false
	witness.position = house.global_position + Vector3(3, 0, 3)
	witness.rotation.y = PI / 2  # Facing west, toward the player.
	_main.add_child(witness)
	await _physics_frames(480)
	_check(_reports == [&"burglary"], "a resident who sees you inside reports a burglary (%s)" % [_reports])
	witness.free()

	# --- The alarm. HouseNorthWest's door is in its south wall. ---
	heat.reset()
	_reports.clear()
	_player.global_position = alarmed.global_position + Vector3(0, 0.1, 7.4)
	await _physics_frames(5)
	await _hold_interact(145)
	_check(alarmed.is_open and alarmed.alarm_left > 0.0, "opening an alarmed house starts the countdown")
	_player.global_position = alarmed.global_position + Vector3(0, 0.1, 12)
	await _physics_frames(1300)
	_check(_reports == [&"burglary"], "an alarm left alone calls the police (%s)" % [_reports])

	alarmed.reset()
	_reports.clear()
	_player.global_position = alarmed.global_position + Vector3(0, 0.1, 7.4)
	await _physics_frames(5)
	await _hold_interact(145)
	_player.global_position = alarmed.global_position + Vector3(2.3, 0.1, 5.2)
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "switch off the alarm", "the panel is inside the door")
	await _hold_interact(130)
	_check(alarmed.alarm_left == 0.0, "holding the panel switches the alarm off")
	_player.global_position = alarmed.global_position + Vector3(0, 0.1, 12)
	await _physics_frames(1300)
	_check(_reports.is_empty(), "a silenced alarm calls nobody")

	print("Burglary test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


func _hold_interact(frames: int) -> void:
	Input.action_press("interact")
	await _physics_frames(frames)
	Input.action_release("interact")
	await _physics_frames(2)

func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
