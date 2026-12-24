extends SceneTree
## Headless test of how people and police react: bystander temperaments,
## panic at gunfire, callers keeping the police informed, and officers
## flanking, taking cover and splitting up a search. Run with:
##   godot --headless --script res://tests/reactions_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Officer, ...) or autoloads as types.

const CIVILIAN_SCENE := "res://scenes/npc/civilian.tscn"
const ROUTINE := 0
const ALARMED := 1
const PANIC := 3
const RUNNER := 0
const FREEZER := 1
const CALLER := 2
const FIGHTER := 3
## The south half of the highway: wide, open and empty.
const STAGE := Vector3(0, 0.1, 48)

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D
var _heat: Node


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_heat = root.get_node("Heat")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras") + get_nodes_in_group("civilians"):
		extra.free()
	_player = _main.get_node("Player")
	var dispatch: Node3D = get_first_node_in_group("police_dispatch")
	dispatch.process_mode = Node.PROCESS_MODE_DISABLED
	var officers := get_nodes_in_group("officers")
	for officer in officers:
		officer.global_position = Vector3(-70, 0.1, -70)
	_player.global_position = STAGE
	await _physics_frames(10)

	# --- A runner flees and reports after four seconds. ---
	var runner := _witness(RUNNER, 4.0)
	await _physics_frames(120)
	_check(_distance(runner) > 8.0, "a runner flees from the player (%.0f m away)" % _distance(runner))
	_check(_heat.heat == 0.0, "a runner has not reported after two seconds")
	await _physics_frames(150)
	_check(_heat.heat > 0.0, "a runner reports after four seconds")
	await _reset(runner)

	# --- A freezer stays where they are. ---
	var freezer := _witness(FREEZER, 4.0)
	var start: Vector3 = freezer.global_position
	await _physics_frames(120)
	_check(freezer.global_position.distance_to(start) < 0.2, "someone who freezes stays rooted to the spot")
	await _reset(freezer)

	# --- A caller backs off, phones, and reports sooner. ---
	var caller := _witness(CALLER, 9.0)
	await _physics_frames(60)
	_check(_distance(caller) >= 11.5 and caller.is_calling, "a caller backs off and gets their phone out (%.0f m away)" % _distance(caller))
	_check(_heat.heat == 0.0, "the call takes a moment to go through")
	await _physics_frames(150)
	_check(_heat.heat > 0.0, "a caller reports faster than a runner")
	# Once the player is wanted, a caller who can see them keeps talking.
	_heat.report_crime(&"murder", _heat.new_crime_id(), Vector3(-70, 0, -70))
	_player.global_position = STAGE + Vector3(3, 0, 0)
	await _physics_frames(30)
	_check(_heat.stars >= 2 and dispatch.last_known_position.distance_to(_player.global_position) < 1.0,
			"a caller tells the police where the wanted player is")
	_player.global_position = STAGE
	await _reset(caller)

	# --- A fighter attacks, and gives up when hurt. ---
	var fighter := _witness(FIGHTER, 5.0)
	await _physics_frames(150)
	_check(_distance(fighter) < 2.0, "a fighter runs at the player")
	_check(_player.health < _player.max_health, "a fighter's punches hurt (health %.0f)" % _player.health)
	fighter.take_damage(60.0)
	await _physics_frames(90)
	_check(_distance(fighter) > 5.0, "a fighter who is badly hurt runs away")
	await _reset(fighter)

	# --- Gunfire. ---
	var bystander := _spawn(RUNNER, 15.0)
	var brawler := _spawn(FIGHTER, -15.0)
	await _physics_frames(5)
	bystander.hear_noise(STAGE, 40.0)
	brawler.hear_noise(STAGE, 40.0)
	await _physics_frames(90)
	_check(bystander.state == PANIC and _distance(bystander) > 20.0, "gunfire sends a bystander running")
	_check(brawler.state == ROUTINE and _distance(brawler) < 16.0, "a fighter stands their ground and looks")
	await _physics_frames(330)
	_check(bystander.state == ROUTINE, "the panic passes")
	_check(_heat.heat == 0.0, "someone who only heard a shot has nothing to report")
	bystander.hear_noise(STAGE, 8.0)
	await _physics_frames(5)
	_check(bystander.state == ROUTINE, "a quiet noise does not cause panic")
	bystander.free()
	brawler.free()

	# --- Officers split up a search, starting the way the player ran. ---
	dispatch.last_known_position = STAGE
	dispatch.last_known_heading = Vector3(0, 0, -6)
	var officer: CharacterBody3D = officers[0]
	officer.process_mode = Node.PROCESS_MODE_ALWAYS  # Dispatch is switched off.
	await _physics_frames(5)
	var angles := {}
	for index in 6:
		officer.squad_index = index
		angles[snappedf(wrapf(officer.search_angle(), 0.0, TAU), 0.01)] = true
	_check(angles.size() == 6, "six officers search six different slices")
	officer.squad_index = 0
	var first := Vector3.RIGHT.rotated(Vector3.UP, officer.search_angle())
	_check(first.dot(Vector3(0, 0, -1)) > 0.99, "the first officer searches the way the player was heading")

	# --- Flanking. ---
	officer.global_position = STAGE + Vector3(20, 0, 0)
	dispatch.last_known_heading = Vector3.ZERO
	await _physics_frames(5)
	_check(officer._chase_point(true, 20.0, 6.0).distance_to(STAGE) < 0.1, "the lead officer runs straight at the player")
	officer.squad_index = 1
	var left: Vector3 = officer._chase_point(true, 20.0, 6.0)
	officer.squad_index = 2
	var right: Vector3 = officer._chase_point(true, 20.0, 6.0)
	_check(left.distance_to(STAGE) > 4.0 and right.distance_to(STAGE) > 4.0 and left.distance_to(right) > 8.0,
			"the next two swing out to either side (%.0f m apart)" % left.distance_to(right))
	dispatch.last_known_heading = Vector3(0, 0, 6)
	var ahead: Vector3 = officer._chase_point(true, 20.0, 6.0)
	_check(ahead.z > right.z + 4.0, "a flanker aims ahead of a running player")
	_check(officer._chase_point(true, 5.0, 6.0).distance_to(STAGE) < 0.1, "close in, everyone goes straight for the player")

	# --- Cover: a wall between the player and part of the road. ---
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = Vector3(0.5, 3.0, 6.0)
	wall.add_child(shape)
	wall.position = STAGE + Vector3(-6, 1.5, 0)
	_main.add_child(wall)
	_player.global_position = STAGE + Vector3(-14, 0, 0)
	officer.global_position = STAGE + Vector3(-3, 0, 5)
	await _physics_frames(10)
	_check(officer._find_cover(), "an officer in the open finds cover nearby")
	var space := officer.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(officer._cover_point + Vector3.UP * 1.2, _player.get_aim_point(), 1)
	_check(not space.intersect_ray(query).is_empty(), "the player cannot see the cover they pick")
	# Out of ammunition in a gunfight, they go there to reload.
	_heat.reset()
	for i in 6:
		_heat.report_crime(&"murder_officer", _heat.new_crime_id(), _player.global_position)
	officer.squad_index = 0
	officer.state = 2  # CHASE
	officer.rotation.y = atan2(11.0, -5.0)
	officer.rounds = 1
	await _physics_frames(40)
	_check(officer.is_reloading and officer.in_cover, "an officer who runs dry heads for cover to reload")
	await _physics_frames(60)
	_check(officer.global_position.distance_to(officer._cover_point) < 1.5, "they reach it (%.1f m away)" % officer.global_position.distance_to(officer._cover_point))

	print("Reactions test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


## A civilian `distance` metres east of the player, facing them.
func _spawn(temperament: int, distance: float) -> CharacterBody3D:
	var civilian: CharacterBody3D = load(CIVILIAN_SCENE).instantiate()
	civilian.temperament = temperament
	civilian.position = STAGE + Vector3(distance, 0, 0)
	civilian.rotation.y = PI / 2 if distance > 0.0 else -PI / 2
	_main.add_child(civilian)
	return civilian


## A civilian who has just seen the player commit an assault.
func _witness(temperament: int, distance: float) -> CharacterBody3D:
	var civilian := _spawn(temperament, distance)
	civilian.witness_instant_crime(&"assault", _heat.new_crime_id(), true)
	return civilian


func _reset(civilian: Node) -> void:
	civilian.free()
	_heat.reset()
	_player.revive()
	await _physics_frames(5)


func _distance(node: Node3D) -> float:
	return node.global_position.distance_to(_player.global_position)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
