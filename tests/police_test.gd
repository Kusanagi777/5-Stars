extends SceneTree
## Headless test of the police response: patrols, reinforcements, chase and
## arrest, losing the police, and tasers. Run with:
##   godot --headless --script res://tests/police_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

const PATROL := 0
const LEAVE := 4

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
	var zone: Area3D = get_first_node_in_group("safe_zone")
	# Keep civilians out of it.
	for civilian in get_nodes_in_group("civilians"):
		civilian.set_physics_process(false)
	await _physics_frames(10)

	# --- One star: two officers walking their beats. ---
	var officers := get_nodes_in_group("officers")
	_check(officers.size() == 3, "three patrol officers at one star")
	var beat_start: Vector3 = officers[0].global_position
	await _physics_frames(300)
	var walked: float = officers[0].global_position.distance_to(beat_start)
	_check(walked > 6.0 and walked < 10.0, "a patrol officer walks their beat (%.1f m in 5 s)" % walked)
	_check(officers[0].state == PATROL, "officers patrol while the player is not wanted")

	# --- Two stars, standing in the open: chased down and arrested. ---
	wallet.add_cash(1000)
	wallet.add_loot(600)
	heat.report_crime(&"store_robbery", 9001, player.global_position)
	await _physics_frames(2)
	_check(get_nodes_in_group("officers").size() == 4, "two stars brings two more officers")
	var frames := 0
	while wallet.loot_value > 0 and frames < 3600:
		await physics_frame
		frames += 1
	_check(wallet.loot_value == 0, "a player who stands still is arrested (after %.0f s)" % (frames / 60.0))
	_check(wallet.cash == 500, "being caught costs half the cash you carry (cash %d)" % wallet.cash)
	_check(heat.heat == 0.0, "being caught clears heat")
	await _physics_frames(5)
	_check(player.global_position.distance_to(zone.global_position) < 3.0, "the player restarts at the hideout")
	var standing_down := true
	for officer in get_nodes_in_group("officers"):
		standing_down = standing_down and (officer.state == PATROL or officer.state == LEAVE)
	_check(standing_down, "officers stand down after an arrest")
	await _physics_frames(1500)
	_check(get_nodes_in_group("officers").size() == 3, "reinforcements leave the map afterwards")

	# --- Two stars, out of sight: the police search, then give up. ---
	player.set_physics_process(false)
	player.global_position = Vector3(0, 300, 0)  # Nowhere any officer can see.
	heat.report_crime(&"store_robbery", 9002, Vector3(0, 0, 35))
	await _physics_frames(600)
	_check(heat.stars == 2, "heat holds for the first seconds of a search")
	var dispatch: Node3D = get_first_node_in_group("police_dispatch")
	_check(not dispatch.player_spotted, "no officer can see a hidden player")
	var searching := 0
	for officer in get_nodes_in_group("officers"):
		if officer.global_position.distance_to(Vector3(0, 0, 35)) < 16.0:
			searching += 1
	_check(searching >= 2, "officers converge on the last known position (%d nearby)" % searching)
	await _physics_frames(360)
	_check(heat.stars == 1, "unseen for long enough, the stars drop back to one")
	await _physics_frames(10)
	var patrolling := 0
	for officer in get_nodes_in_group("officers"):
		if officer.state == PATROL:
			patrolling += 1
	_check(patrolling == 3, "patrol officers return to their beats")

	# --- Three stars: six officers, and tasers. ---
	heat.reset()
	await _physics_frames(1500)
	player.global_position = Vector3(0, 0.1, 35)
	player.set_physics_process(true)
	heat.report_crime(&"murder", 9003, player.global_position)
	await _physics_frames(2)
	_check(heat.stars == 3 and get_nodes_in_group("officers").size() == 6, "three stars puts six officers on the map")
	frames = 0
	while not player.is_stunned and frames < 3600:
		await physics_frame
		frames += 1
	_check(player.is_stunned, "at three stars an officer tasers the player (after %.0f s)" % (frames / 60.0))
	var stunned_at := player.global_position
	Input.action_press("move_back")
	await _physics_frames(30)
	Input.action_release("move_back")
	_check(player.global_position.distance_to(stunned_at) < 0.2, "a tasered player cannot move")

	print("Police test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
