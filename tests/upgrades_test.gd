extends SceneTree
## Headless test of upgradable stats: buying levels, what each one changes,
## and that they are saved. Run with:
##   godot --headless --script res://tests/upgrades_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, PoliceCar, ...) or autoloads as types.

var _failures := 0
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var wallet: Node = root.get_node("Wallet")
	var loadout: Node = root.get_node("Loadout")
	var upgrades: Node = root.get_node("Upgrades")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras") + get_nodes_in_group("civilians"):
		extra.free()
	for officer in get_nodes_in_group("officers"):
		officer.set_physics_process(false)
	_player = main.get_node("Player")
	await _physics_frames(10)

	# --- Buying levels. ---
	_check(upgrades.STATS.size() == 7, "there are seven upgrades")
	_check(not upgrades.buy(&"running") and upgrades.level(&"running") == 0, "an upgrade cannot be bought without the cash")
	wallet.add_cash(100000)
	var before: int = wallet.cash
	_check(upgrades.buy(&"running") and upgrades.level(&"running") == 1 and wallet.cash == before - 500,
		"the first level costs $500")
	_check(upgrades.price(&"running") == 1200, "the second level costs more")
	upgrades.buy(&"running")
	upgrades.buy(&"running")
	_check(upgrades.level(&"running") == 3 and not upgrades.buy(&"running") and upgrades.price(&"running") == 0,
		"an upgrade stops at level three")
	upgrades.reset()

	# --- Running. ---
	var plain := await _sprint_distance()
	for i in 3:
		upgrades.buy(&"running")
	var trained := await _sprint_distance()
	_check(trained > plain * 1.15, "running at level three covers more ground (%.1f m against %.1f m)" % [trained, plain])

	# --- Toughness. ---
	_check(is_equal_approx(_player.max_health, 100.0), "full health starts at 100")
	upgrades.buy(&"toughness")
	upgrades.buy(&"toughness")
	_player.revive()
	_check(is_equal_approx(_player.max_health, 140.0) and is_equal_approx(_player.health, 140.0),
		"two levels of toughness make it 140")

	# --- Quick hands, low profile, strong back, driving, steady aim. ---
	var store: Node3D = get_first_node_in_group("store")
	var register: Node3D = get_first_node_in_group("register")
	_player.global_position = register.global_position + Vector3(0, 0, 1.2)
	_player.global_position.y = 0.1
	await _physics_frames(20)
	var slow: float = _player._required_hold_time() if _player.focused != null else 0.0
	upgrades.buy(&"quick_hands")
	var quick: float = _player._required_hold_time() if _player.focused != null else 0.0
	_check(store != null and slow > 0.0 and is_equal_approx(quick, slow * 0.88),
		"quick hands takes 12%% off a job (%.2f s against %.2f s)" % [quick, slow])
	var seen: float = _player.visibility
	upgrades.buy(&"low_profile")
	_check(is_equal_approx(_player.visibility, seen * 0.9), "low profile makes the player 10% harder to notice")
	var room: int = loadout.loot_capacity
	upgrades.buy(&"strong_back")
	_check(loadout.loot_capacity == room + 1, "strong back carries one more piece of loot")
	upgrades.buy(&"driving")
	_check(is_equal_approx(upgrades.faster(&"driving"), 1.06), "driving makes cars 6% faster")
	upgrades.buy(&"steady_aim")
	_check(is_equal_approx(upgrades.less(&"steady_aim"), 0.75) and is_equal_approx(upgrades.reload_multiplier(), 0.9),
		"steady aim tightens hip fire and speeds up reloads")

	# --- A car driven with the upgrade is faster. ---
	var car: CharacterBody3D = get_nodes_in_group("cars")[0]
	var speeds: Array[float] = []
	for trained_driver: bool in [true, false]:
		if not trained_driver:
			upgrades.levels.erase(&"driving")
		car.global_position = Vector3(-95, 0, -35)
		car.rotation.y = -PI / 2  # Facing east along a street.
		car.speed = 0.0
		car.is_started = true
		car._on_door_used(_player)
		Input.action_press("move_forward")
		await _physics_frames(200)
		Input.action_release("move_forward")
		speeds.append(car.speed)
		car.speed = 0.0
		_player.leave_vehicle()
		await _physics_frames(5)
	_check(speeds[0] > speeds[1] + 0.5, "the car tops out at %.1f m/s with the upgrade and %.1f without" % [speeds[0], speeds[1]])

	# --- Saving. ---
	var saved: Dictionary = upgrades.to_save()
	upgrades.reset()
	_check(upgrades.level(&"toughness") == 0 and is_equal_approx(_player.max_health, 100.0), "a new game clears upgrades")
	upgrades.from_save(saved)
	_check(upgrades.level(&"toughness") == 2 and upgrades.level(&"running") == 3, "loading a save brings them back")
	upgrades.from_save({"toughness": 99, "nonsense": 2})
	_check(upgrades.level(&"toughness") == 3 and upgrades.levels.size() == 1, "a damaged save cannot give impossible levels")

	print("Upgrades test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


## How far the player gets in a second of sprinting north along a street.
func _sprint_distance() -> float:
	_player.global_position = Vector3(-35, 0.1, 20)
	_player.velocity = Vector3.ZERO
	_player.get_node("CameraPivot").rotation.y = 0.0
	Input.action_press("sprint")
	Input.action_press("move_forward")
	await _physics_frames(30)
	var from := _player.global_position
	await _physics_frames(60)
	var to := _player.global_position
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _physics_frames(20)
	return from.distance_to(to)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
