extends SceneTree
## Headless test of interiors and verticality: the office block's floors,
## stairs and loot, ladders, falling, billboards and the phone mast. Run with:
##   godot --headless --script res://tests/verticality_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Office, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"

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
	var office: Node3D = _main.get_node("CityBlock/OfficeNorthEast")
	_check(get_nodes_in_group("offices").size() == 1, "there is one office block")
	_check(office.valuables.size() == 5, "the office has five things to take")
	_check(is_instance_valid(office.guard) and office.staff.size() == 2, "it has a guard and two staff")
	get_first_node_in_group("police_dispatch").free()
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	heat.crime_reported.connect(func(crime: StringName, _position: Vector3) -> void: _reports.append(crime))
	await _physics_frames(10)

	# --- Being seen upstairs. Staff walk the line x = -1.5 on each floor. ---
	var worker: Node3D = office.staff[1]
	_player.global_position = worker.global_position + Vector3(0, 0.1, 3.0)
	worker.look_at(_player.global_position * Vector3(1, 0, 1) + Vector3(0, worker.global_position.y, 0))
	await _physics_frames(20)
	_check(absf(_player.global_position.y - (office.global_position.y + 8.0)) < 0.2 and _player.is_on_floor(),
		"the second floor holds the player up")
	await _physics_frames(600)
	_check(&"burglary" in _reports, "staff who see the player inside report a burglary")
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	heat.reset()
	await _physics_frames(5)

	# --- The stairs. The first flight climbs south along the east wall. ---
	_player.global_position = office.global_position + Vector3(5.0, 0.1, -3.5)
	_face(Vector3(0, 0, 1))
	Input.action_press("move_forward")
	await _physics_frames(170)
	Input.action_release("move_forward")
	await _physics_frames(10)
	_check(absf(_player.global_position.y - (office.global_position.y + 4.0)) < 0.2 and _player.is_on_floor(),
		"the stairs lead up to the first floor")

	# --- Loot. ---
	_player.global_position = office.global_position + Vector3(0.6, 4.1, -8.5)
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "take the laptop", "a laptop can be taken upstairs")
	await _hold_interact(110)
	_check(wallet.loot_value == 1500, "the laptop is $1,500 of loot")
	var cash_before: int = wallet.cash
	_player.global_position = office.global_position + Vector3(4.2, 8.1, -11.1)
	await _physics_frames(5)
	_check(_player.focused != null and _player.focused.prompt == "crack the safe", "the safe is on the top floor")
	Input.action_press("interact")
	await _physics_frames(300)
	_check(wallet.cash == cash_before, "cracking the safe takes more than five seconds")
	await _hold_interact(320)
	_check(wallet.cash == cash_before + 60000, "the safe holds $60,000")

	# --- Ladders. ---
	var ladders := get_nodes_in_group("ladders")
	_check(ladders.size() > 20, "there are ladders around the city (%d)" % ladders.size())
	var ladder: Area3D
	for candidate: Area3D in office.get_children().filter(func(child: Node) -> bool: return child.is_in_group("ladders")):
		if candidate.height > 10.0:
			ladder = candidate
	_player.global_position = ladder.line + Vector3(0, 0.1, 0)
	_face(ladder.into_wall)
	await _physics_frames(10)
	_check(not _player.is_climbing, "standing at the foot of a ladder is not climbing")
	Input.action_press("move_forward")
	await _physics_frames(60)
	_check(_player.is_climbing and _player.global_position.y > 1.5, "pushing towards the wall climbs it")
	Input.action_release("move_forward")
	var hang_height := _player.global_position.y
	await _physics_frames(30)
	_check(absf(_player.global_position.y - hang_height) < 0.05, "letting go of the stick hangs on")
	Input.action_press("move_forward")
	await _physics_frames(300)
	Input.action_release("move_forward")
	await _physics_frames(10)
	_check(_player.is_on_floor() and absf(_player.global_position.y - ladder.top) < 0.2, "the ladder comes out on the roof")
	# Back down: walk off the edge onto the ladder.
	_player.global_position = ladder.global_position + Vector3(0, ladder.height + 0.1, 0) + ladder.into_wall
	await _physics_frames(10)
	Input.action_press("move_back")
	await _physics_frames(90)
	_check(_player.is_climbing and _player.global_position.y < ladder.top - 0.5, "pulling away climbs down")
	await _physics_frames(300)
	Input.action_release("move_back")
	_check(_player.is_on_floor() and _player.global_position.y < 0.5 and _player.health == _player.max_health,
		"the ladder leads back to the ground unhurt")

	# --- The hatch: a ladder inside, from the top floor to the roof. ---
	var hatch: Area3D
	for candidate: Area3D in office.get_children().filter(func(child: Node) -> bool: return child.is_in_group("ladders")):
		if candidate.height < 10.0:
			hatch = candidate
	_player.global_position = hatch.line + Vector3(0, 0.1, 0)
	_face(hatch.into_wall)
	Input.action_press("move_forward")
	await _physics_frames(200)
	Input.action_release("move_forward")
	await _physics_frames(10)
	_check(_player.is_on_floor() and absf(_player.global_position.y - hatch.top) < 0.2, "the hatch ladder reaches the roof")

	# --- Falling. ---
	_player.global_position = Vector3(0, 5.0, 48)
	await _physics_frames(120)
	_check(_player.health == _player.max_health, "a five metre drop does no harm")
	_player.global_position = Vector3(0, 20.0, 48)
	await _physics_frames(200)
	_check(_player.health < _player.max_health and _player.health > 0.0, "a twenty metre drop hurts (%d left)" % _player.health)

	# --- Billboards and the phone mast. ---
	_check(get_nodes_in_group("billboards").size() >= 8, "there are billboards on roofs and by the road")
	var masts := get_nodes_in_group("phone_masts")
	_check(masts.size() == 4, "each industrial block has a phone mast")
	var mast: Node3D = masts[0]
	var caller: Node = load(CIVILIAN_SCENE).instantiate()
	caller.temperament = 2  # Caller.
	caller.position = Vector3(0, 0.1, 60)
	_main.add_child(caller)
	_check(caller._reaction() == 2, "a caller calls while the phones work")
	_player.revive()
	_player.global_position = mast.global_position + Vector3(0, 14.1, -0.2)
	await _physics_frames(10)
	_check(_player.is_on_floor(), "the mast's platform can be stood on")
	_check(_player.focused != null and _player.focused.prompt == "cut the phone mast's power", "the power can be cut at the top")
	await _hold_interact(280)
	_check(mast.is_jammed(), "cutting the power takes the phones down")
	_check(caller._reaction() == 0, "with the phones down a caller runs instead")

	print("Verticality test: ", "PASSED" if _failures == 0 else "%d FAILED" % _failures)
	quit(_failures)


## Turns the camera so that pushing the stick forward moves this way.
func _face(direction: Vector3) -> void:
	var pivot: Node3D = _player.get_node("CameraPivot")
	pivot.rotation.y = atan2(-direction.x, -direction.z)


func _hold_interact(frames: int) -> void:
	Input.action_press("interact")
	await _physics_frames(frames)
	Input.action_release("interact")
	await _physics_frames(3)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
