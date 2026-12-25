extends SceneTree
## Headless test of sneaking: choking out and waking, hold-ups and
## questioning, darts, lures, footsteps, the moment before a report, the
## cardboard box, sonar, camouflage and the extraction balloon. Run with:
##   godot --headless --script res://tests/stealth_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

const PATROL := 0
const INVESTIGATE := 5

var _failures := 0
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	var wallet: Node = root.get_node("Wallet")
	var loadout: Node = root.get_node("Loadout")
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	_player = main.get_node("Player")
	await _physics_frames(30)
	wallet.add_cash(100_000)
	var stealth: Script = load("res://scripts/core/stealth.gd")
	var officers: Array = get_nodes_in_group("officers").filter(func(officer: Node) -> bool: return not officer.is_guard)
	var combat: Node = _player.get_node("Combat")

	# --- Choked out from behind, and waking. ---
	var officer: CharacterBody3D = officers[0]
	officer.set_physics_process(false)
	_player.global_position = officer.global_position + officer.global_basis.z
	await _physics_frames(3)
	_check(officer._grab.is_usable(_player) and officer._grab.get_prompt(_player) == "choke them out",
		"an officer who has not seen the player can be choked out from behind")
	officer.set_physics_process(true)
	var body: Node3D = officer.put_to_sleep()
	await _physics_frames(5)
	_check(officer.is_asleep and not officer.visible and not officer.is_in_group("officers") and body.alive,
		"they lie asleep, out of the way of everything")
	body.wake_left = 0.3
	await _physics_frames(40)
	_check(not officer.is_asleep and officer.visible and officer.is_in_group("officers") and not is_instance_valid(body),
		"and get back up where they lay")
	_check(heat.heat > 0.0, "an officer who wakes reports having been attacked (heat %.0f)" % heat.heat)
	heat.reset()
	await _physics_frames(150)

	# --- Hands up, questions, and being left alone. ---
	officer = officers[1]
	officer.state = PATROL
	officer.set_physics_process(false)
	_player.global_position = officer.global_position + officer.global_basis.z * 3.5
	combat.draw(&"pistol")
	_aim_at(officer.global_position)
	Input.action_press("aim")
	await _physics_frames(8)
	_aim_at(officer.global_position)
	officer.set_physics_process(true)
	await _physics_frames(6)
	_check(officer.is_held_up and officer._grab.get_prompt(_player) == "question them",
		"a gun aimed at an officer's back puts their hands up")
	officer._grab.complete(_player)
	await _physics_frames(2)
	var marked: int = get_nodes_in_group("officers").filter(func(other: Node) -> bool: return other.has_node("StealthMark")).size()
	_check(marked >= 1, "questioned, they give away where the others are (%d marked)" % marked)
	Input.action_release("aim")
	combat.draw(&"")
	await _physics_frames(330)
	_check(not officer.is_held_up and heat.heat > 0.0, "left alone, they call it in")
	heat.reset()
	await _physics_frames(5)

	# --- A dart, a noise and footsteps. ---
	officer = officers[2]
	officer.dart(false)
	await _physics_frames(int(3.7 * 60))
	_check(officer.is_asleep, "a dart in the body puts an officer to sleep after a few seconds")
	officer = officers[0]
	officer.state = PATROL
	_check(stealth.lure(self, officer.global_position + Vector3(3, 0, 3), 12.0, true) == 1 and officer.state == INVESTIGATE,
		"a noise nearby brings one officer over")
	officer.state = PATROL
	stealth.steps(self, officer.global_position + officer.global_basis.z * 2.0, 3.0)
	_check(officer._turn_left > 0.0, "footsteps close behind make them look round")

	# --- The moment before a report. ---
	officer = officers[1]
	officer.state = PATROL
	officer.set_physics_process(false)
	_player.global_position = officer.global_position - officer.global_basis.z * 5.0
	await _physics_frames(3)
	heat.begin_crime(&"store_robbery")
	officer.perception.awareness = 0.99
	officer.set_physics_process(true)
	await _physics_frames(4)
	_check(combat.reflex_left > 0.0 and Engine.time_scale < 1.0 and heat.heat == 0.0,
		"an officer who is sure slows time for a moment before reporting")
	officer.put_to_sleep()
	await _physics_frames(30)
	_check(combat.reflex_left == 0.0 and Engine.time_scale == 1.0 and heat.heat == 0.0,
		"put down in that moment, they report nothing")
	heat.end_crime()
	heat.reset()

	# --- The box, the sonar and the camouflage. ---
	officer = officers[0]
	officer.set_physics_process(false)
	_player.global_position = officer.global_position - officer.global_basis.z * 9.0
	await _physics_frames(5)
	for id: StringName in [&"box", &"sonar", &"camo", &"balloon"]:
		loadout.buy(id)
	_check(loadout.gadget == &"magazine" and loadout.count(&"magazine") == 1, "everybody has empty magazines to throw")
	_check(_use(loadout, &"box") and _player.sneak.is_boxed, "the box can be got into")
	await _physics_frames(20)
	_check(not officer.perception.can_see(_player), "nobody sees a still box from across the street")
	_use(loadout, &"box")
	await _physics_frames(5)
	_check(not _player.sneak.is_boxed and officer.perception.can_see(_player), "out of it, they do")
	_check(_use(loadout, &"sonar") and officer.has_node("StealthMark") and loadout.count(&"sonar") == 1,
		"a ping marks whoever is near, and the sonar is kept")
	_check(_use(loadout, &"camo") and not officer.perception.can_see(_player) and loadout.count(&"camo") == 0,
		"camouflage hides the player, and is used up")
	_player.sneak.end_camo()

	# --- The balloon. ---
	var civilian: Node3D = get_nodes_in_group("witnesses").filter(
		func(person: Node) -> bool: return person.has_method("knock_out") and person.get("is_staff") == false)[0]
	_player.global_position = Vector3(0, 0.2, 30)
	await _physics_frames(3)
	civilian.global_position = _player.global_position + Vector3(1, 0, 0)
	await _physics_frames(2)
	body = civilian.knock_out(heat.new_crime_id())
	await _physics_frames(5)
	var cash: int = wallet.cash
	var ransom: int = body.ransom
	_check(_use(loadout, &"balloon"), "a captive at the player's feet can be sent up")
	await _physics_frames(int(6.5 * 60))
	_check(wallet.cash - cash == int(ransom * 0.6) and not is_instance_valid(body),
		"the dealer pays 60%% for them ($%d)" % (wallet.cash - cash))

	print("Stealth test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


func _use(loadout: Node, id: StringName) -> bool:
	loadout.equip(id)
	_player.gadgets._cooldown = 0.0
	return _player.gadgets.use()


func _aim_at(point: Vector3) -> void:
	var to := point - _player.global_position
	_player.get_node("CameraPivot").global_rotation.y = atan2(-to.x, -to.z)
	_player.get_node("CameraPivot/SpringArm3D").rotation.x = 0.0


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
