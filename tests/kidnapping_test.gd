extends SceneTree
## Headless test of kidnapping and carrying bodies: knocking someone out,
## carrying them, witnesses, delivery to the dealer, the tranquilliser,
## waking up, and hiding the dead in a dumpster. Run with:
##   godot --headless --script res://tests/kidnapping_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Body, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"
const ALARMED := 1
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
	var shop: CanvasLayer = _main.get_node("ShopScreen")
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	get_first_node_in_group("police_dispatch").free()
	_player.get_node("CameraPivot/SpringArm3D").rotation.x = 0.0
	Input.action_press("aim")  # So that no shot strays.
	await _physics_frames(10)

	# --- Knocking someone out from behind. ---
	var target := _spawn_civilian(STAGE + Vector3(0, 0, -6))
	target.rotation.y = PI  # Facing south, toward the player.
	_player.global_position = target.global_position + Vector3(0, 0, 1.0)
	await _physics_frames(5)
	_check(_player.focused == null, "someone who can see you cannot be grabbed")
	target.rotation.y = 0.0  # Facing north, back to the player.
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "knock them out", "from behind, they can be knocked out")
	await _hold_interact(130)
	_check(not is_instance_valid(target), "holding on for two seconds takes them down")
	var bodies := get_nodes_in_group("bodies")
	_check(bodies.size() == 1 and bodies[0].alive, "they are left unconscious, not dead")
	_check(heat.heat == 0.0, "a kidnapping nobody sees adds no heat")
	var captive: Node3D = bodies[0]

	# --- Carrying. ---
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "pick up the captive", "the captive can be picked up")
	await _hold_interact(40)
	_check(_player.carried == captive, "the player carries the captive")
	_check(not combat.attack(), "the player cannot attack while carrying")
	var before := _player.global_position
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _physics_frames(60)
	Input.action_release("sprint")
	Input.action_release("move_forward")
	var carried_distance := before.distance_to(_player.global_position)
	_check(carried_distance > 1.5 and carried_distance < 2.8, "carrying is slow and rules out sprinting (%.1f m in 1 s)" % carried_distance)

	# --- Being seen carrying a captive. ---
	var witness := _spawn_civilian(_player.global_position + Vector3(6, 0, 0))
	witness.flees = false
	witness.rotation.y = PI / 2  # Facing west, toward the player.
	await _physics_frames(120)
	_check(witness.state == ALARMED, "a bystander notices someone being carried off")
	await _physics_frames(260)
	_check(is_equal_approx(heat.heat, 35.0), "a witnessed kidnapping is 35 heat (heat %.0f)" % heat.heat)
	witness.free()
	heat.reset()

	# --- Dropping. ---
	Input.action_press("drop")
	await _physics_frames(3)
	Input.action_release("drop")
	_check(_player.carried == null and is_instance_valid(captive) and not captive.carried, "the captive can be put down")
	_check(heat.active_crime == &"", "putting them down ends the crime in progress")
	await _physics_frames(5)
	await _hold_interact(40)
	_check(_player.carried == captive, "and picked up again")

	# --- Delivery to the dealer. ---
	var hatch: Area3D = get_first_node_in_group("dealer_hatch")
	_player.global_position = hatch.global_position + Vector3(1.2, -0.6, 0)
	await _physics_frames(5)
	_check(_player.focused == hatch and hatch.get_prompt(_player) == "hand over the captive for $10,000", "the dealer offers to take the captive")
	var cash_before: int = wallet.cash
	await _hold_interact(40)
	_check(wallet.cash == cash_before + 10000, "the dealer pays $10,000 for a captive from the centre")
	_check(_player.carried == null and not shop.is_open, "the captive is gone and the shop did not open")
	await _physics_frames(5)
	_check(get_nodes_in_group("bodies").is_empty(), "no body is left behind")

	# --- The tranquilliser pistol. ---
	loadout.buy(&"tranquilliser")
	loadout.equip(&"tranquilliser")
	combat.draw(&"tranquilliser")
	_player.global_position = STAGE
	_player.get_node("CameraPivot").rotation.y = 0.0
	target = _spawn_civilian(STAGE + Vector3(0, 0, -8))
	target.set_physics_process(false)
	await _physics_frames(5)
	combat.attack()
	await _physics_frames(3)
	bodies = get_nodes_in_group("bodies")
	_check(bodies.size() == 1 and bodies[0].alive, "a tranquilliser dart knocks a civilian out at range")
	_check(heat.heat == 0.0, "the dart is silent: no heat when nobody is watching")

	# --- A captive left lying wakes up and reports it. ---
	bodies[0].wake_left = 0.2
	await _physics_frames(30)
	var woken := get_nodes_in_group("civilians")
	_check(get_nodes_in_group("bodies").is_empty() and woken.size() == 1 and woken[0].state == ALARMED,
		"a captive who is left alone wakes up alarmed")
	await _physics_frames(260)
	_check(is_equal_approx(heat.heat, 10.0), "and reports the assault: 10 heat (heat %.0f)" % heat.heat)
	woken[0].free()
	heat.reset()

	# --- Hiding a dead body in a dumpster. ---
	combat.draw(&"")
	target = _spawn_civilian(STAGE + Vector3(0, 0, -1.5))
	target.flees = false
	await _physics_frames(5)
	for punch in 3:
		combat.attack()
		await _physics_frames(35)
	var body: Node3D = get_nodes_in_group("bodies")[0]
	_player.global_position = body.global_position + Vector3(0, 0.1, 1.0)
	await _physics_frames(5)
	await _hold_interact(110)  # Search it first.
	await _physics_frames(5)
	await _hold_interact(40)  # Then pick it up.
	_check(_player.carried == body and not body.alive, "a dead body can be searched, then carried")
	var dumpster: Area3D = get_first_node_in_group("dumpsters")
	_player.global_position = dumpster.global_position + Vector3(-1.6, -0.6, 0)
	await _physics_frames(5)
	_check(_player.focused == dumpster, "a dumpster takes a dead body")
	await _hold_interact(70)
	await _physics_frames(5)
	_check(_player.carried == null and get_nodes_in_group("bodies").is_empty(), "the body is hidden for good")
	_check(heat.heat == 0.0, "a hidden body is never reported")

	print("Kidnapping test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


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
