extends SceneTree
## Headless test of the first crime: robbing the store unseen and seen, heat
## and stars, selling loot and cooling off at the hideout. Run with:
##   godot --headless --script res://tests/robbery_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Civilian, ...) or autoloads as types.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	var wallet: Node = root.get_node("Wallet")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	# Store security has a test of its own.
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	var player: CharacterBody3D = main.get_node("Player")
	var store: Node3D = main.get_node("CityBlock/Store")
	var clerk: CharacterBody3D = store.get_node("Clerk")
	# This test is about witnesses and heat; police have their own test.
	main.get_node("CityBlock/PoliceDispatch").free()
	await _physics_frames(10)

	_check(heat.stars == 1, "the player starts at one star in public")
	_check(get_nodes_in_group("civilians").size() == 68, "thirty pedestrians, a clerk, thirty residents, two office staff and five car owners are spawned")

	# --- Heat rules, driven directly. ---
	heat.report_crime(&"store_robbery", 9001)
	_check(is_equal_approx(heat.heat, 25.0) and heat.stars == 2, "a reported store robbery is 25 heat, two stars")
	heat.report_crime(&"store_robbery", 9001)
	_check(is_equal_approx(heat.heat, 25.0), "a second witness to the same crime adds nothing")
	heat.report_crime(&"murder", 9002)
	_check(heat.stars == 4, "a murder on top takes it to four stars (heat %.0f)" % heat.heat)
	heat.report_crime(&"murder_officer", 9003)
	_check(is_equal_approx(heat.heat, 100.0) and heat.stars == 5, "heat caps at 100, five stars")
	heat.reset()
	heat.report_crime(&"vehicle_theft", 9004)
	heat.decay_delay = 0.5
	await _physics_frames(20)
	_check(is_equal_approx(heat.heat, 10.0), "heat holds during the decay delay")
	heat.decay_rate = 20.0
	await _physics_frames(60)
	_check(heat.heat == 0.0 and heat.stars == 1, "heat decays to zero but stays at one star in public")
	heat.reset()
	heat.decay_delay = 8.0
	heat.decay_rate = 2.0

	# --- Robbing the register while the clerk has their back turned. ---
	# Park the pedestrians out of the way so only the clerk matters.
	for civilian in get_nodes_in_group("civilians"):
		if civilian != clerk:
			civilian.set_physics_process(false)
			civilian.global_position = Vector3(0, 0.1, -50)
	clerk.set_physics_process(false)
	clerk.global_position = store.to_global(Vector3(-5.5, 0, -3))
	clerk.rotation.y = PI / 2  # Facing the west wall.
	clerk.set_physics_process(true)
	clerk.waypoints = PackedVector3Array()  # Stay put.

	var register: Area3D = get_first_node_in_group("register")
	player.global_position = register.global_position + Vector3(0, -1.15, 1.0)
	await _physics_frames(5)
	_check(player.focused == register, "standing at the counter focuses the register")

	Input.action_press("interact")
	await _physics_frames(60)
	_check(heat.active_crime == &"store_robbery", "holding interact is a crime in progress")
	_check(player.interact_progress > 0.2 and player.interact_progress < 0.5, "the hold shows progress")
	await _physics_frames(130)
	_check(wallet.cash == 200, "emptying the register pays $200 (got %d)" % wallet.cash)
	_check(heat.active_crime == &"", "the crime ends when the register is empty")
	await _physics_frames(60)
	Input.action_release("interact")
	_check(wallet.cash == 200 and player.focused == null, "an emptied register cannot be robbed again")
	await _physics_frames(360)
	_check(heat.heat == 0.0 and heat.stars == 1, "an unseen robbery adds no heat")

	# --- Robbing the display case in front of the clerk. ---
	var display_case: Area3D = get_first_node_in_group("display_case")
	var case_spot := display_case.global_position + Vector3(1.6, -0.55, 0)
	player.global_position = display_case.global_position + Vector3(-1.9, -0.55, 0)
	await _physics_frames(5)
	_check(player.focused == null, "the display case cannot be reached through the outside wall")
	player.global_position = case_spot
	clerk.global_position = case_spot + Vector3(0, 0, -4)
	clerk.rotation.y = PI  # Facing south, straight at the player.
	await _physics_frames(5)
	Input.action_press("interact")
	await _physics_frames(120)
	_check(clerk.state == 1, "a clerk watching the robbery becomes a witness")
	await _physics_frames(200)
	_check(wallet.loot_value == 2000, "clearing the display case gives $2,000 of loot")
	Input.action_release("interact")
	await _physics_frames(60)
	_check(is_equal_approx(heat.heat, 25.0) and heat.stars == 2, "the witness's report adds 25 heat, two stars (heat %.1f)" % heat.heat)

	# --- Selling to the fence. ---
	var fence_counter: Area3D = get_first_node_in_group("fence_counter")
	player.global_position = fence_counter.global_position + Vector3(0, -0.6, -1.2)
	await _physics_frames(5)
	Input.action_press("interact")
	await _physics_frames(70)
	Input.action_release("interact")
	_check(wallet.cash == 2200 and wallet.loot_value == 0, "the fence turns loot into cash (cash %d)" % wallet.cash)
	_check(wallet.total_earned == 2200, "the score is total cash earned")

	# --- Cooling off at the hideout. ---
	var zone: Area3D = get_first_node_in_group("safe_zone")
	player.global_position = zone.global_position + Vector3(0, -1.4, 0)
	await _physics_frames(10)
	_check(heat.in_safe_place, "standing outside the hideout counts as a safe place")
	await _physics_frames(90)
	_check(heat.heat == 0.0 and heat.stars == 0, "heat drains to zero stars in the safe place")
	player.global_position = Vector3(0, 0.1, 35)
	await _physics_frames(10)
	_check(not heat.in_safe_place and heat.stars == 1, "back on the street it is one star again")

	print("Robbery test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
