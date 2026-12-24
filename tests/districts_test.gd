extends SceneTree
## Headless test of the bigger city: the four districts, what is in them,
## how each feels about crime, and police cars crossing the street grid.
## Run with:
##   godot --headless --script res://tests/districts_test.gd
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
	var districts: Script = load("res://scripts/world/districts.gd")
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	for extra in get_nodes_in_group("guards") + get_nodes_in_group("cameras"):
		extra.free()
	_player = _main.get_node("Player")
	var hud: Node = _main.find_child("HUD", true, false)
	await _physics_frames(10)

	# --- Four districts, each a block of its own. ---
	_check(districts.ALL.size() == 4, "the city has four districts")
	var names := {
		Vector3(0, 0, 0): "City Centre", Vector3(70, 0, 0): "Industrial Estate",
		Vector3(0, 0, 70): "Maple Row", Vector3(70, 0, 70): "The Slums",
		Vector3(100, 0, 104): "The Slums", Vector3(-38, 0, 80): "Maple Row",
	}
	var named := true
	for point: Vector3 in names:
		named = named and districts.at(point)["name"] == names[point]
	_check(named, "every point in the city belongs to the right district")

	# --- What is in them. ---
	_check(get_nodes_in_group("houses").size() == 9, "there are nine houses (%d)" % get_nodes_in_group("houses").size())
	_check(_main.get_node_or_null("CityBlock/HouseMapleOne") != null
		and _main.get_node_or_null("CityBlock/HouseSlumTwo") != null, "Maple Row and the Slums have houses to burgle")
	_check(get_nodes_in_group("pedestrians_The Slums").size() == 4
		and get_nodes_in_group("pedestrians_Industrial Estate").size() == 1,
		"the Slums are busy and the Industrial Estate is nearly empty")
	_check(get_nodes_in_group("cars").size() == 11, "eleven cars are parked round the city (%d)" % get_nodes_in_group("cars").size())
	var beats := 0
	for officer in get_nodes_in_group("officers"):
		beats += 1
	_check(beats == 3, "three officers walk a beat, one of them in Maple Row (%d)" % beats)

	# --- The player can walk the new streets, and the HUD says where. ---
	_player.global_position = Vector3(70, 1.0, 105)
	await _physics_frames(60)
	_check(_player.is_on_floor() and absf(_player.global_position.y) < 0.2, "the player stands on the far road")
	_check(hud != null and hud.district == "The Slums", "the HUD names the district")
	_player.global_position = Vector3(70, 1.0, 40.5)
	await _physics_frames(60)
	_check(absf(_player.global_position.y - 0.06) < 0.05, "the new blocks have pavements")
	Input.action_press("move_forward")
	_player.get_node("CameraPivot").rotation.y = PI / 2  # Facing west along the pavement.
	await _physics_frames(120)
	Input.action_release("move_forward")
	_check(_player.global_position.x < 64.0, "and they can be walked along (x %.1f)" % _player.global_position.x)

	# --- Each district feels differently about crime. ---
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	for officer in get_nodes_in_group("officers"):
		officer.set_physics_process(false)
	_player.set_physics_process(false)
	_player.global_position = Vector3(0, 300, 0)  # Nowhere anyone can see.
	heat.reset()
	heat.report_crime(&"assault", 8001, Vector3(70, 0, 70))
	var slum_heat: float = heat.heat
	heat.reset()
	heat.report_crime(&"assault", 8002, Vector3(0, 0, 70))
	var maple_heat: float = heat.heat
	heat.reset()
	heat.report_crime(&"assault", 8003, Vector3(0, 0, 0))
	var centre_heat: float = heat.heat
	_check(slum_heat < centre_heat and centre_heat < maple_heat,
		"an assault adds %.1f heat in the Slums, %.1f in the centre and %.1f in Maple Row"
			% [slum_heat, centre_heat, maple_heat])

	# --- A police car crosses the city to a crime in the Slums. ---
	heat.reset()
	var scene := Vector3(80, 0, 105)
	heat.report_crime(&"store_robbery", 8004, scene)
	heat.report_crime(&"assault", 8005, scene)
	await _physics_frames(5)
	var cars := get_nodes_in_group("police_cars")
	_check(heat.stars >= 2 and cars.size() == 1, "a wanted player in the Slums gets a police car (%d stars)" % heat.stars)
	if cars.size() == 1:
		var car: CharacterBody3D = cars[0]
		_check(car.global_position.distance_to(scene) >= 60.0, "it starts out of sight")
		var frames := 0
		while not car.crew_deployed and frames < 1800:
			await physics_frame
			frames += 1
		var flat := Vector3(car.global_position.x, 0, car.global_position.z)
		_check(car.crew_deployed and flat.distance_to(scene) < 12.0,
			"it drives through the streets to the scene (%.0f m away after %.0f s)" % [flat.distance_to(scene), frames / 60.0])

	print("Districts test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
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
