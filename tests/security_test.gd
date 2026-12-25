extends SceneTree
## Headless test of store security: cameras that record crimes, the security
## box that switches them off, shooting a camera out, and the guard. Run with:
##   godot --headless --script res://tests/security_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Store, ...) or autoloads as types.

const CHASE := 2

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D
var _reports: Array[StringName] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	var wallet: Node = root.get_node("Wallet")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	var combat: Node = _player.get_node("Combat")
	var store: Node3D = get_first_node_in_group("store")
	var dispatch: Node = get_first_node_in_group("police_dispatch")
	var guard: CharacterBody3D = store.guard
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	for officer in get_nodes_in_group("officers"):
		if not officer.is_guard:
			officer.free()
	dispatch.process_mode = Node.PROCESS_MODE_DISABLED
	heat.crime_reported.connect(func(crime: StringName, _position: Vector3) -> void: _reports.append(crime))
	await _physics_frames(10)

	_check(store.cameras.size() == 2, "the store has two cameras")
	_check(is_instance_valid(guard) and guard.is_guard, "the store has a security guard")

	# --- The guard walks his rounds and stays in the store. ---
	var guard_start := guard.global_position
	var farthest := 0.0
	var stayed_inside := true
	for i in 600:
		await physics_frame
		farthest = maxf(farthest, guard.global_position.distance_to(guard_start))
		var local: Vector3 = store.to_local(guard.global_position)
		stayed_inside = stayed_inside and absf(local.x) < 7.5 and absf(local.z) < 7.5
	_check(farthest > 4.0, "the guard walks his rounds (%.1f m from where he started)" % farthest)
	_check(stayed_inside, "he stays inside the store")
	guard.set_physics_process(false)
	guard.global_position = Vector3(0, 300, 0)

	# --- A camera records a robbery. ---
	var display_case: Area3D = store.display_case
	var case_spot := display_case.global_position + Vector3(1.6, -0.55, 0)
	_player.global_position = case_spot
	# Catch the camera at the end of its sweep that covers the display case.
	store.cameras[1]._head.rotation.y = PI / 2
	store.cameras[1]._pause_left = 4.0
	await _physics_frames(5)
	Input.action_press("interact")
	var frames := 0
	while store.cctv.upload_left == INF and frames < 280:
		await physics_frame
		frames += 1
	Input.action_release("interact")
	_check(_reports.is_empty() and store.cctv.upload_left < INF, "a camera that sees a robbery puts it on the recorder first")
	store.cctv.upload_left = 0.1
	await _physics_frames(12)
	_check(_reports == [&"store_robbery"], "a camera that sees a robbery reports it (after %.1f s: %s)" % [frames / 60.0, _reports])
	_check(is_equal_approx(heat.heat, 25.0), "the recording adds the robbery's 25 heat")

	# --- Cutting the feed. ---
	heat.reset()
	_reports.clear()
	_player.global_position = store.to_global(Vector3(-8.3, 0.1, -3))
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "cut the camera feed", "the security box is on the outside wall")
	await _hold_interact(250)
	_check(not store.cameras[0].is_working and not store.cameras[1].is_working, "cutting the feed switches both cameras off")
	_check(_player.focused == null, "there is nothing more to cut while they are off")
	_player.global_position = case_spot
	await _physics_frames(5)
	await _hold_interact(310)
	_check(wallet.loot_value == 2000 and _reports.is_empty(), "with the cameras off the display case can be cleared unseen")
	for camera in store.cameras:
		camera._off_left = 0.1
	await _physics_frames(10)
	_check(store.cameras[0].is_working, "the cameras come back on by themselves")

	# --- Shooting a camera out. ---
	var camera: Node3D = store.cameras[1]
	_player.global_position = store.to_global(Vector3(4.5, 0.1, 1.5))
	combat.draw(&"pistol")
	Input.action_press("aim")
	var pivot: Node3D = _player.get_node("CameraPivot")
	var arm: Node3D = _player.get_node("CameraPivot/SpringArm3D")
	var to_camera := camera.global_position - pivot.global_position
	var yaw := atan2(-to_camera.x, -to_camera.z)
	arm.rotation.x = atan2(to_camera.y, Vector2(to_camera.x, to_camera.z).length())
	# The crosshair sits a little off the player's own line, so sweep it
	# across the camera the way someone lining up a shot would.
	for step in 60:
		pivot.rotation.y = yaw + (step - 30) * 0.01
		await _physics_frames(3)
		combat._cooldown = 0.0
		combat._rounds.clear()
		combat.attack()
		if camera.is_destroyed:
			break
	Input.action_release("aim")
	_check(camera.is_destroyed and not camera.is_working, "a camera can be shot out")
	combat.draw(&"")
	heat.reset()
	_reports.clear()

	# --- The guard sees a robbery, and gives chase once you are wanted. ---
	var register: Area3D = store.register
	_player.global_position = register.global_position + Vector3(0, -1.05, 0.9)
	store.cameras[0].switch_off(60.0)
	for officer in get_nodes_in_group("officers"):
		if not officer.is_guard:
			officer.free()
	# Stood still and looking the right way, as when he pauses on his rounds.
	guard.waypoints = PackedVector3Array()
	guard.global_position = _player.global_position + Vector3(0, 0, 3)
	guard.rotation = Vector3.ZERO  # Facing north, at the player.
	guard.set_physics_process(true)
	await _physics_frames(5)
	Input.action_press("interact")
	frames = 0
	while _reports.is_empty() and frames < 170:
		await physics_frame
		frames += 1
	Input.action_release("interact")
	_check(_reports.has(&"store_robbery"), "a guard who sees a robbery reports it (after %.1f s)" % (frames / 60.0))
	await _physics_frames(20)
	_check(heat.stars >= 2 and guard.state == CHASE,
		"once you are wanted the guard gives chase (stars %d, state %d, reports %s)" % [heat.stars, guard.state, _reports])
	var police := 0
	for officer in get_nodes_in_group("officers"):
		if not officer.is_guard:
			police += 1
	_check(police == 4, "the guard is extra: the police still send their own four (%d)" % police)

	print("Security test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
