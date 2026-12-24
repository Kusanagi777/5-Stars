extends SceneTree
## Headless test of the heavier police response: police cars and their
## crews, armed response officers, and roadblocks. Run with:
##   godot --headless --script res://tests/pursuit_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, PoliceCar, ...) or autoloads as types.

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var heat: Node = root.get_node("Heat")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	# Store security has a test of its own.
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	_player = _main.get_node("Player")
	var dispatch: Node3D = get_first_node_in_group("police_dispatch")
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	await _physics_frames(10)
	_check(get_nodes_in_group("police_cars").is_empty(), "no police cars are out at one star")

	# --- Two stars: a police car drives to the scene and its crew gets out. ---
	_player.set_physics_process(false)
	_player.global_position = Vector3(0, 300, 0)  # Nowhere anyone can see.
	var scene := Vector3(0, 0, 35)
	heat.report_crime(&"store_robbery", 9001, scene)
	await _physics_frames(5)
	var cars := get_nodes_in_group("police_cars")
	_check(heat.stars == 2 and cars.size() == 1, "two stars sends one police car")
	var car: CharacterBody3D = cars[0]
	var start := car.global_position
	_check(start.distance_to(scene) > 30.0, "it starts well away from the scene")
	var officers_before := get_nodes_in_group("officers").size()
	var frames := 0
	while not car.crew_deployed and frames < 1500:
		await physics_frame
		frames += 1
	var flat := Vector3(car.global_position.x, 0, car.global_position.z)
	_check(car.crew_deployed and flat.distance_to(scene) < 12.0,
		"it drives round the block to the scene (%.0f m away after %.0f s)" % [flat.distance_to(scene), frames / 60.0])
	_check(get_nodes_in_group("officers").size() == officers_before + 2, "two officers get out")
	await _physics_frames(1300)
	_check(not is_instance_valid(car) or get_nodes_in_group("police_cars").size() == 1,
		"the empty car is cleared away and replaced")

	# --- The street grid finds its way between districts. ---
	var roads: Script = load("res://scripts/world/roads.gd")
	var way: PackedVector3Array = roads.route(Vector3(0, 0, 40), Vector3(118, 0, 84))
	var on_roads := true
	for index in range(1, way.size()):
		# Every leg runs along one road: straight north-south or east-west.
		var leg := way[index] - way[index - 1]
		on_roads = on_roads and (is_zero_approx(leg.x) or is_zero_approx(leg.z))
	_check(on_roads and way[way.size() - 1].distance_to(Vector3(119, 0, 84)) < 0.1,
		"a route across the city keeps to the roads (%d points)" % way.size())
	_check(is_equal_approx(roads.distance(Vector3(0, 0, 42), Vector3(119, 0, 84)), 161.0),
		"and is as long as the streets it follows")

	# --- Four stars: armed response and a roadblock. ---
	heat.report_crime(&"murder_officer", 9002, scene)
	await _physics_frames(5)
	_check(heat.stars == 4, "the test reaches four stars (heat %.0f)" % heat.heat)
	for unit in get_nodes_in_group("officers") + get_nodes_in_group("police_cars"):
		unit.set_physics_process(false)
	var armed_response := 0
	for officer in get_nodes_in_group("officers"):
		if officer.is_armed_response:
			armed_response += 1
	_check(get_nodes_in_group("officers").size() >= 8 and armed_response >= 2,
		"four stars brings armed response (%d of %d officers)" % [armed_response, get_nodes_in_group("officers").size()])
	var blocking: Array[Node] = []
	for police_car in get_nodes_in_group("police_cars"):
		if police_car.is_roadblock:
			blocking.append(police_car)
	_check(blocking.size() >= 2, "a roadblock of %d cars goes up" % blocking.size())
	var block_centre := Vector3.ZERO
	for part in blocking:
		block_centre += part.global_position / blocking.size()
	var from_player := block_centre.distance_to(scene)
	_check(from_player > 30.0 and from_player < 80.0,
		"it is on a nearby street, not the one the player is on (%.0f m away)" % from_player)

	# --- A roadblock stops a car. ---
	var across: Vector3 = (blocking[1].global_position - blocking[0].global_position).normalized()
	var along := Vector3(across.z, 0, -across.x)
	var stolen: CharacterBody3D = get_nodes_in_group("cars")[0]
	stolen.global_position = block_centre - along * 20.0
	stolen.rotation.y = atan2(-along.x, -along.z)  # Facing the roadblock.
	stolen.is_started = true
	_player.set_physics_process(true)
	stolen._on_door_used(_player)
	Input.action_press("move_forward")
	await _physics_frames(240)
	Input.action_release("move_forward")
	var past := (stolen.global_position - block_centre).dot(along)
	_check(_player.vehicle == stolen and past < 0.0,
		"a car driven at the roadblock does not get through (%.1f m short)" % -past)
	_player.leave_vehicle()

	# --- Armed response shoots an unarmed player. ---
	var shooter: CharacterBody3D
	for officer in get_nodes_in_group("officers"):
		if officer.is_armed_response:
			shooter = officer
	_player.global_position = Vector3(0, 0.1, 35)
	shooter.global_position = Vector3(8, 0.1, 35)
	shooter.rotation.y = PI / 2  # Facing west, at the player.
	shooter.set_physics_process(true)
	_check(not _player.is_armed, "the player has no weapon out")
	frames = 0
	while _player.health >= 100.0 and frames < 600:
		await physics_frame
		frames += 1
	_check(_player.health < 100.0, "armed response opens fire anyway (after %.1f s)" % (frames / 60.0))
	shooter.set_physics_process(false)

	# --- Five stars: a second roadblock. ---
	heat.report_crime(&"murder_officer", 9003, scene)
	await _physics_frames(5)
	var blocks := 0
	for police_car in get_nodes_in_group("police_cars"):
		police_car.set_physics_process(false)
		if police_car.is_roadblock:
			blocks += 1
	_check(heat.stars == 5 and blocks > blocking.size(), "five stars adds a second roadblock (%d cars blocking)" % blocks)

	# --- Being caught clears the road. ---
	dispatch.bust()
	await _physics_frames(5)
	_check(get_nodes_in_group("police_cars").is_empty(), "after an arrest the police cars and roadblocks go")

	print("Pursuit test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
