extends SceneTree
## Headless test of the shop and loadout: buying, the equipment slots, what
## each item does, the dealer's shop screen and restocking. Run with:
##   godot --headless --script res://tests/loadout_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	var wallet: Node = root.get_node("Wallet")
	var loadout: Node = root.get_node("Loadout")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	# Store security has a test of its own.
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	var player: CharacterBody3D = main.get_node("Player")
	var shop: CanvasLayer = main.get_node("ShopScreen")
	for civilian in get_nodes_in_group("civilians"):
		civilian.set_physics_process(false)
		civilian.global_position = Vector3(0, 0.1, -50)
	await _physics_frames(10)

	# --- Buying. ---
	_check(loadout.costume == &"street" and loadout.owns(&"street"), "the player starts in street clothes")
	_check(not loadout.buy(&"hoodie"), "nothing can be bought without cash")
	wallet.add_cash(6000)
	_check(loadout.buy(&"hoodie") and wallet.cash == 5700, "buying the hoodie costs $300")
	_check(not loadout.buy(&"hoodie") and wallet.cash == 5700, "an owned item cannot be bought twice")
	_check(wallet.total_earned == 6000, "spending does not lower the score")
	loadout.equip(&"rifle")
	_check(not loadout.carrying_heavy, "an item that is not owned cannot be equipped")

	# --- Costumes. ---
	_check(is_equal_approx(player.visibility, 1.0), "street clothes are noticed at the normal rate")
	loadout.equip(&"hoodie")
	_check(is_equal_approx(player.visibility, 0.75), "the hoodie is noticed 25% slower")
	loadout.buy(&"ski_mask")
	loadout.equip(&"ski_mask")
	heat.report_crime(&"store_robbery", 9001)
	_check(is_equal_approx(heat.heat, 15.0), "in the ski mask a robbery report is 15 heat, not 25")
	heat.reset()

	# --- Changing costume to shake the police description. ---
	var dispatch: Node3D = get_first_node_in_group("police_dispatch")
	dispatch.process_mode = Node.PROCESS_MODE_DISABLED  # No officers for this part.
	loadout.equip(&"street")
	heat.report_crime(&"store_robbery", 9002)
	loadout.equip(&"hoodie")
	_check(is_equal_approx(heat.heat, 25.0), "changing costume straight after being reported does nothing")
	loadout.equip(&"street")
	await _physics_frames(150)
	loadout.equip(&"hoodie")
	_check(is_equal_approx(heat.heat, 10.0), "changing into a fresh costume unseen removes 15 heat")
	loadout.equip(&"street")
	_check(is_equal_approx(heat.heat, 10.0), "the costume worn during the crime does not work")
	loadout.equip(&"hoodie")
	_check(is_equal_approx(heat.heat, 10.0), "each costume only works once per chase")
	heat.reset()

	# --- Crowbar. ---
	var register: Area3D = get_first_node_in_group("register")
	_check(register.restock_time > 0.0, "the register restocks after a robbery")
	loadout.buy(&"crowbar")
	var clerk: Node3D = main.get_node("CityBlock/Store/Clerk")
	clerk.set_physics_process(false)
	clerk.global_position = Vector3(0, 0.1, -50)
	player.global_position = register.global_position + Vector3(0, -1.15, 1.0)
	await _physics_frames(5)
	var cash_before: int = wallet.cash
	Input.action_press("interact")
	await _physics_frames(100)
	Input.action_release("interact")
	_check(wallet.cash == cash_before + 200, "with a crowbar the register opens in half the time")

	# --- Weapon slots. ---
	for id: StringName in [&"pistol", &"silenced_pistol", &"shotgun", &"rifle"]:
		loadout.buy(id)
		loadout.equip(id)
	_check(loadout.side_arms.size() == 2, "two side arms fit")
	_check(loadout.heavy_back == &"shotgun" and loadout.heavy_hip == &"rifle", "one heavy weapon on the back, one on the hip")
	_check(player.get_node("Visual/BackWeapon").visible and player.get_node("Visual/HipWeapon").visible, "heavy weapons show on the player")
	loadout.unequip(&"rifle")
	_check(loadout.heavy_hip == &"" and not player.get_node("Visual/HipWeapon").visible, "unequipping clears the slot")

	# --- Gadgets are counted and used up. ---
	wallet.add_cash(5000)
	var most: int = loadout.ITEMS[&"smoke"]["most"]
	for i in most:
		_check(loadout.buy(&"smoke"), "smoke grenade %d of %d can be bought" % [i + 1, most])
	_check(loadout.count(&"smoke") == most and not loadout.buy(&"smoke"), "no more than that can be carried")
	loadout.use_up(&"smoke")
	_check(loadout.count(&"smoke") == most - 1, "using one takes it away")

	# --- A visible heavy weapon in front of an officer. ---
	dispatch.process_mode = Node.PROCESS_MODE_INHERIT
	var officer: CharacterBody3D = get_nodes_in_group("officers")[0]
	loadout.unequip(&"shotgun")
	player.global_position = officer.global_position - officer.global_basis.z * 5.0
	await _physics_frames(120)
	_check(heat.heat == 0.0, "an officer ignores a player with only concealed weapons")
	loadout.equip(&"shotgun")
	player.global_position = officer.global_position - officer.global_basis.z * 5.0
	# Time runs slow for the moment before the officer calls it in.
	await _physics_frames(300)
	# The beat runs along the edge of Maple Row, where reports count for more.
	var districts: Script = load("res://scripts/world/districts.gd")
	var expected: float = 5.0 * districts.at(player.global_position)["heat"]
	_check(is_equal_approx(heat.heat, expected),
		"an officer who sees a heavy weapon adds 5 heat, scaled by the district (heat %.1f)" % heat.heat)

	# --- The shop screen. ---
	var hatch: Area3D = get_first_node_in_group("dealer_hatch")
	player.global_position = hatch.global_position + Vector3(1.2, -0.6, 0)
	await _physics_frames(5)
	Input.action_press("interact")
	await _physics_frames(40)
	Input.action_release("interact")
	_check(shop.is_open and paused, "trading with the dealer opens the shop and pauses the game")
	await process_frame
	var upgrades: Node = root.get_node("Upgrades")
	var listed := 0
	for page in shop.SECTIONS.size():
		shop.show_section(page)
		listed += shop._rows.get_child_count()
	_check(listed == loadout.ITEMS.size() + upgrades.STATS.size(),
		"the pages of the shop list every item and every upgrade (%d)" % listed)
	shop.close()
	_check(not shop.is_open and not paused, "closing the shop resumes the game")
	shop.open_loadout()
	await process_frame
	await process_frame
	shop.show_section(0)
	var guns: Array = loadout.owned.filter(func(id: StringName) -> bool: return loadout.ITEMS[id]["kind"] in ["side_arm", "heavy"])
	_check(shop._rows.get_child_count() == guns.size(), "the loadout screen lists only what is owned")
	shop.close()

	print("Loadout test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
