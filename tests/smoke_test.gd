extends SceneTree
## Headless smoke test: loads the main scene and drives the player with
## simulated input. Run with:
##   godot --headless --script res://tests/smoke_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Civilian, ...) or autoloads as types.

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var player: CharacterBody3D = main.get_node("Player")
	var block: Node3D = main.get_node("CityBlock")

	_check(get_nodes_in_group("store").size() == 1, "the block has one store")
	_check(get_nodes_in_group("hideout").size() == 1, "the block has one hideout")
	_check(get_nodes_in_group("fence").size() == 1, "the block has one fence")
	_check(block.get_child_count() > 40, "the block is built")

	await _physics_frames(30)
	_check(player.is_on_floor(), "player lands on the road")

	# Walk north off the road, over the kerb and into the alley.
	var start := player.global_position
	Input.action_press("move_forward")
	await _physics_frames(180)
	var walked := start.z - player.global_position.z
	_check(walked > 9.0 and walked < 13.5, "walking covers about 12 m in 3 s (got %.1f)" % walked)
	_check(player.global_position.y > 0.04, "player steps up the kerb (y = %.2f)" % player.global_position.y)

	Input.action_press("sprint")
	var before_sprint := player.global_position.z
	await _physics_frames(60)
	var sprinted := before_sprint - player.global_position.z
	_check(player.is_sprinting and sprinted > 6.0, "sprinting is faster (got %.1f m in 1 s)" % sprinted)
	Input.action_release("sprint")

	Input.action_press("crouch")
	await _physics_frames(30)
	_check(player.is_crouching, "crouch key crouches")
	var before_crouch := player.global_position.z
	await _physics_frames(60)
	var crouched := before_crouch - player.global_position.z
	_check(crouched > 1.5 and crouched < 2.5, "crouch-walking is slow (got %.1f m in 1 s)" % crouched)
	Input.action_release("crouch")
	await _physics_frames(30)
	_check(not player.is_crouching, "releasing crouch stands up")
	Input.action_release("move_forward")

	Input.action_press("jump")
	await _physics_frames(10)
	Input.action_release("jump")
	_check(not player.is_on_floor(), "jump leaves the ground")
	await _physics_frames(90)
	_check(player.is_on_floor(), "player lands again")

	# Run east into the wall of the alley: buildings must stop the player.
	Input.action_press("move_right")
	await _physics_frames(120)
	Input.action_release("move_right")
	_check(player.global_position.x < 2.0, "buildings block the player (x = %.2f)" % player.global_position.x)

	print("Smoke test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
