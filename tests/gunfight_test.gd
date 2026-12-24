extends SceneTree
## Headless test of gunfight feel: taking cover, the weapon wheel, and
## people staggering when they are hit. Run with:
##   godot --headless --script res://tests/gunfight_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D
var _hits: Array = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	get_first_node_in_group("police_dispatch").free()
	for guard in get_nodes_in_group("guards"):
		guard.free()
	await _physics_frames(10)

	# --- Cover. The garage's north wall runs along z = 2. ---
	_player.global_position = Vector3(0, 0.1, 48)
	await _physics_frames(5)
	_check(not _player.take_cover(), "there is no cover in the middle of the road")
	_player.global_position = Vector3(4, 0.1, 1.0)
	await _physics_frames(5)
	_check(_player.take_cover() and _player.in_cover, "a wall within reach can be taken as cover")
	await _physics_frames(20)
	_check(absf(_player.global_position.z - 1.55) < 0.1, "the player presses up against it (z %.2f)" % _player.global_position.z)
	_check(not _player.is_crouching, "a tall wall is stood behind")
	_check(_player.is_covered_from(Vector3(8, 1, 12)), "it covers the player from the far side")
	_check(not _player.is_covered_from(Vector3(8, 1, -12)), "but not from their own side")
	# Sliding along it. The camera looks north, so right is east.
	_player.get_node("CameraPivot").rotation.y = 0.0
	Input.action_press("move_right")
	await _physics_frames(60)
	Input.action_release("move_right")
	_check(_player.global_position.x > 5.5 and absf(_player.global_position.z - 1.55) < 0.15 and _player.in_cover,
		"the player slides along the cover (x %.1f)" % _player.global_position.x)
	# Pulling away lets go.
	Input.action_press("move_forward")
	await _physics_frames(40)
	Input.action_release("move_forward")
	_check(not _player.in_cover and _player.global_position.z < 1.2, "pulling away from cover lets go of it")
	_check(not _player.is_covered_from(Vector3(8, 1, 12)), "out of cover there is no protection")
	# The button takes cover and leaves it again.
	_player.global_position = Vector3(4, 0.1, 1.0)
	await _physics_frames(5)
	await _tap("cover")
	_check(_player.in_cover, "the cover button takes cover")
	await _tap("cover")
	_check(not _player.in_cover, "and pressing it again steps out")

	# --- Low cover: a dumpster in the alley. ---
	# This one stands at (1.2, 18), against the east wall of the alley.
	_player.global_position = Vector3(-0.2, 0.1, 18)
	await _physics_frames(5)
	_check(_player.take_cover(), "a dumpster is cover too")
	await _physics_frames(30)
	_check(_player.is_crouching, "low cover is crouched behind")
	_player.leave_cover()
	await _physics_frames(30)
	_check(not _player.is_crouching, "leaving it stands up again")

	# --- The weapon wheel. ---
	var combat: Node = _player.combat
	_player.global_position = Vector3(0, 0.1, 48)
	combat.draw(&"")
	await _physics_frames(5)
	var choices: Array = combat.wheel_choices()
	_check(choices.size() == 5 and choices[0] == &"" and choices[1] == &"pistol" and choices[2] == &"none",
		"the wheel offers fists, the pistol and the empty places")
	Input.action_press("weapon_wheel")
	await _physics_frames(3)
	_check(combat.wheel_open and Engine.time_scale < 0.5, "holding the button opens the wheel and slows time")
	# The second place is 72 degrees round from the top.
	Input.action_press("look_right", 0.95)
	Input.action_press("look_up", 0.31)
	await _physics_frames(3)
	_check(combat.wheel_pick == 1, "the stick points at a weapon")
	Input.action_release("look_right")
	Input.action_release("look_up")
	Input.action_release("weapon_wheel")
	await _physics_frames(3)
	_check(not combat.wheel_open and is_equal_approx(Engine.time_scale, 1.0), "letting go closes it")
	_check(combat.drawn == &"pistol", "and draws what was picked")
	Input.action_press("weapon_wheel")
	await _physics_frames(3)
	Input.action_press("look_down", 1.0)
	await _physics_frames(3)
	Input.action_release("look_down")
	Input.action_release("weapon_wheel")
	await _physics_frames(3)
	_check(combat.drawn == &"pistol", "picking an empty place changes nothing")

	# --- Being hit. ---
	var civilian: Node3D = load(CIVILIAN_SCENE).instantiate()
	civilian.position = Vector3(0, 0.1, 42)
	_main.add_child(civilian)
	await _physics_frames(5)
	combat.hit_landed.connect(func(killed: bool, headshot: bool) -> void: _hits.append([killed, headshot]))
	combat.resolve_hit(civilian, 5.0, true)
	_check(_hits == [[false, true]], "a hit is announced, with whether it was a headshot")
	_check(civilian._stagger_left > 0.0, "someone who is hit staggers")
	await _physics_frames(5)
	_check(Vector2(civilian.velocity.x, civilian.velocity.z).length() < 0.01, "and stops moving for a moment")

	print("Gunfight test: ", "PASSED" if _failures == 0 else "%d FAILED" % _failures)
	quit(_failures)


func _tap(action: String) -> void:
	Input.action_press(action)
	await _physics_frames(2)
	Input.action_release(action)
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
