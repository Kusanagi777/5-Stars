extends SceneTree
## Headless test of combat and killing: fists and guns, health, bodies,
## witnesses, gunshot noise, attacking officers, and police gunfire. Run with:
##   godot --headless --script res://tests/combat_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"
const ALARMED := 1
const INVESTIGATE := 5
## An open stretch of the south road to stage things on.
const STAGE := Vector3(0, 0.1, 35)

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D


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
	var combat: Node = _player.get_node("Combat")
	var dispatch: Node3D = get_first_node_in_group("police_dispatch")
	# Clear the stage: no bystanders, and no police until they are wanted.
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	dispatch.process_mode = Node.PROCESS_MODE_DISABLED
	for officer in get_nodes_in_group("officers"):
		officer.global_position = Vector3(0, 0.1, -40)
	# Aim down the sights throughout, so no shot strays, level and north.
	Input.action_press("aim")
	_player.get_node("CameraPivot/SpringArm3D").rotation.x = 0.0
	await _physics_frames(10)

	# --- Fists. ---
	var victim := _spawn_civilian(STAGE + Vector3(0, 0, -1.5))
	victim.flees = false  # Stand and take it, so every punch lands.
	await _physics_frames(5)
	_check(combat.weapon_name == "Fists" and not _player.is_armed, "the player starts unarmed")
	_check(combat.attack(), "a punch lands")
	_check(not combat.attack(), "attacks have a cooldown")
	_check(is_equal_approx(victim.health, 66.0), "a punch does 34 damage")
	_check(victim.state == ALARMED, "someone who is punched becomes a witness")
	await _physics_frames(35)
	combat.attack()
	await _physics_frames(35)
	combat.attack()
	await _physics_frames(2)
	_check(not is_instance_valid(victim), "three punches kill a civilian")
	var bodies := get_nodes_in_group("bodies")
	_check(bodies.size() == 1, "a body is left behind")
	await _physics_frames(400)
	_check(heat.heat == 0.0, "killing a witness before they report stops the report")

	# --- Searching the body. ---
	_player.global_position = bodies[0].global_position + Vector3(0, 0.1, 1.0)
	await _physics_frames(5)
	Input.action_press("interact")
	await _physics_frames(110)
	Input.action_release("interact")
	_check(wallet.cash >= 40 and wallet.cash <= 120, "searching the body pays $40 to $120 (got %d)" % wallet.cash)

	# --- Someone finds the body. ---
	_player.global_position = Vector3(40, 0.1, 40)
	var passer_by := _spawn_civilian(bodies[0].global_position + Vector3(0, 0, 6))
	passer_by.rotation.y = 0.0  # Facing north, toward the body.
	await _physics_frames(20)
	_check(passer_by.state == ALARMED and bodies[0].found, "a passer-by who sees the body is alarmed")
	await _physics_frames(260)
	_check(is_equal_approx(heat.heat, 40.0), "the body being found reports the murder: 40 heat")
	passer_by.free()
	bodies[0].free()
	heat.reset()

	# --- A shooting in front of a witness. ---
	wallet.add_cash(10000)
	for id: StringName in [&"pistol", &"silenced_pistol", &"shotgun", &"rifle"]:
		loadout.buy(id)
		loadout.equip(id)
	combat.draw(&"pistol")
	_check(_player.is_armed and combat.weapon_name == "Pistol", "drawing the pistol arms the player")
	_player.global_position = STAGE
	victim = _spawn_civilian(STAGE + Vector3(0, 0, -8))
	victim.set_physics_process(false)
	var witness := _spawn_civilian(STAGE + Vector3(6, 0, 0))
	witness.flees = false
	witness.rotation.y = PI / 2  # Facing west, toward the player.
	await _physics_frames(5)
	combat.attack()
	await _physics_frames(30)
	_check(is_instance_valid(victim) and is_equal_approx(victim.health, 50.0), "one pistol shot does 50 damage at range")
	_check(witness.state == ALARMED, "a bystander who sees the shot is a witness")
	combat.attack()
	await _physics_frames(2)
	_check(not is_instance_valid(victim), "two pistol shots kill")
	await _physics_frames(260)
	_check(is_equal_approx(heat.heat, 50.0) and heat.stars == 3,
		"the witness reports the assault and the murder: 50 heat, three stars (heat %.0f)" % heat.heat)
	witness.free()
	for body in get_nodes_in_group("bodies"):
		body.free()
	heat.reset()

	# --- Noise. ---
	dispatch.process_mode = Node.PROCESS_MODE_INHERIT
	var officer: CharacterBody3D = get_nodes_in_group("officers")[0]
	officer.global_position = STAGE + Vector3(30, 0, 0)
	officer.rotation.y = PI / 2  # Facing west... with the player beyond view range.
	await _physics_frames(3)
	combat.draw(&"silenced_pistol")
	combat.attack()
	await _physics_frames(3)
	_check(officer.state != INVESTIGATE, "a silenced shot is not heard 30 m away")
	await _physics_frames(30)
	combat.draw(&"pistol")
	combat.attack()
	await _physics_frames(3)
	_check(officer.state == INVESTIGATE, "an officer who hears a gunshot comes to investigate")
	_check(heat.heat == 0.0, "a shot nobody sees adds no heat")

	# --- Attacking an officer. ---
	officer.set_physics_process(false)
	officer.global_position = STAGE + Vector3(0, 0, -12)
	for other in get_nodes_in_group("officers"):
		if other != officer:
			other.set_physics_process(false)
	await _physics_frames(30)
	combat.draw(&"rifle")
	combat.attack()
	_check(is_equal_approx(heat.heat, 10.0), "shooting an officer is always reported: 10 heat")
	await _physics_frames(20)
	combat.attack()
	await _physics_frames(2)
	_check(not is_instance_valid(officer), "two rifle shots kill an officer")
	_check(is_equal_approx(heat.heat, 70.0) and heat.stars == 4, "killing an officer adds 60 heat (heat %.0f)" % heat.heat)

	# --- Being shot. ---
	# Four stars brings armed response and police cars; hold them all back.
	for unit in get_nodes_in_group("officers") + get_nodes_in_group("police_cars"):
		unit.set_physics_process(false)
	_player.take_damage(40.0)
	_check(is_equal_approx(_player.health, 60.0), "the player takes damage")
	await _physics_frames(420)
	_check(_player.health > 60.0, "health comes back after a few seconds unhurt")

	# --- Police gunfire and being shot down. ---
	for unit in get_nodes_in_group("officers") + get_nodes_in_group("police_cars"):
		unit.set_physics_process(true)
	wallet.add_loot(500)
	var cash_before: int = wallet.cash
	var frames := 0
	var was_shot := false
	while wallet.loot_value > 0 and frames < 5400:
		await physics_frame
		frames += 1
		was_shot = was_shot or _player.health < 60.0
	_check(was_shot, "at three stars or more, officers shoot an armed player")
	_check(wallet.loot_value == 0 and wallet.cash < cash_before, "going down costs loot and cash (after %.0f s)" % (frames / 60.0))
	_check(is_equal_approx(_player.health, 100.0) and heat.heat == 0.0, "the player restarts healthy with no heat")

	# --- Losses are replaced. ---
	await _physics_frames(700)
	var patrolling := 0
	for other in get_nodes_in_group("officers"):
		if other.state == 0:
			patrolling += 1
	_check(patrolling == 3, "a killed patrol officer is replaced (%d on patrol)" % patrolling)

	# --- Magazines and reloading. ---
	combat.draw(&"pistol")
	combat.reload()
	await _physics_frames(80)
	_check(combat.rounds == 12 and combat.magazine_size == 12, "a pistol holds twelve rounds")
	for shot in 12:
		combat.attack()
		await _physics_frames(24)
	_check(combat.rounds == 0, "twelve shots empty the magazine")
	_check(not combat.attack() and combat.is_reloading, "firing on empty starts a reload instead")
	await _physics_frames(40)
	_check(not combat.attack(), "nothing fires during a reload")
	await _physics_frames(40)
	_check(combat.rounds == 12 and not combat.is_reloading, "the reload refills the magazine")
	combat.attack()
	Input.action_press("reload")
	await _physics_frames(2)
	Input.action_release("reload")
	_check(combat.is_reloading, "the reload button tops up a part-used magazine")
	await _physics_frames(80)

	# --- Aiming. ---
	var camera: Camera3D = _player.get_node("CameraPivot/SpringArm3D/Camera3D")
	_check(_player.is_aiming and camera.fov < 55.0, "holding aim with a gun drawn zooms in")
	Input.action_release("aim")
	await _physics_frames(40)
	_check(not _player.is_aiming and camera.fov > 65.0 and camera.h_offset > 0.4,
		"letting go returns to the over-the-shoulder view")
	combat.draw(&"")
	Input.action_press("aim")
	await _physics_frames(2)
	_check(not _player.is_aiming, "there is nothing to aim without a gun")
	Input.action_release("aim")

	# --- Police reload too. ---
	var shooter: CharacterBody3D = get_nodes_in_group("officers")[0]
	shooter.gun_damage = 0.0
	shooter.rounds = shooter.magazine_size
	shooter._reload_left = 0.0
	for shot in shooter.magazine_size:
		shooter._gun_wait = 0.0
		shooter._update_gun(true, 5.0)
	_check(shooter.is_reloading, "an officer who empties their magazine has to reload")
	shooter._gun_wait = 0.0
	shooter._update_gun(true, 5.0)
	_check(shooter.rounds == 0, "an officer cannot fire while reloading")
	await _physics_frames(150)
	_check(shooter.rounds == shooter.magazine_size and not shooter.is_reloading, "after a pause they are loaded again")

	print("Combat test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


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
