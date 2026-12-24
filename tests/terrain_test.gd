extends SceneTree
## Headless test of the Chongqing terrain: the real size and height of the
## land, the rivers, ground appearing around the player, the way out of the
## hand-built centre, and cars on slopes. Run with:
##   godot --headless --script res://tests/terrain_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes (Player, Terrain, ...) or autoloads as types.

const TERRAIN := "res://scripts/world/terrain.gd"

var _failures := 0
var _main: Node3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_main = load("res://scenes/main.tscn").instantiate()
	root.add_child(_main)
	_player = _main.get_node("Player")
	var terrain: Node3D = _main.get_node("CityBlock/Terrain")
	var land: GDScript = load(TERRAIN)
	get_first_node_in_group("police_dispatch").free()
	for civilian in get_nodes_in_group("civilians"):
		civilian.free()
	await _physics_frames(5)

	# --- Size and height. ---
	var bounds: Rect2 = land.bounds()
	_check(bounds.size.x > 12000.0 and bounds.size.y > 6000.0, "the land is over twelve kilometres by six")
	_check(absf(land.height_at(40.0, 40.0)) < 0.5, "the hand-built centre sits on level ground")
	var highest := -INF
	for x in range(-4500, 0, 50):
		for z in range(-500, 1200, 50):
			highest = maxf(highest, land.height_at(x, z))
	_check(highest - land.WATER_LEVEL > 180.0, "the ridge stands more than 180 metres above the rivers")

	# --- Rivers on both sides of the peninsula, meeting at its eastern tip. ---
	var north_bank := _first_water(land, Vector2(0, -1))
	var south_bank := _first_water(land, Vector2(0, 1))
	var tip := _first_water(land, Vector2(1, 0))
	_check(north_bank > 0.0 and north_bank < 2500.0, "a river lies north of the centre")
	_check(south_bank > 0.0 and south_bank < 2500.0, "a river lies south of the centre")
	_check(tip > 0.0 and tip < 2500.0, "the rivers meet east of the centre")
	_check(not land.is_water(-4000.0, 600.0), "the peninsula runs on west for four kilometres")

	# --- Ground is built around the player wherever they are. ---
	var far := Vector3(-3000.0, 0.0, -200.0)
	far.y = land.height_at(far.x, far.z) + 1.0
	_player.global_position = far
	terrain.build_around(far)
	await _physics_frames(40)
	_check(_player.is_on_floor() and absf(_player.global_position.y - land.height_at(far.x, far.z)) < 0.3,
		"three kilometres out, the ground holds the player up")
	var before := terrain.get_child_count()
	_player.global_position = Vector3(40.0, 0.2, 48.0)
	await _physics_frames(60)
	_check(terrain.get_child_count() <= before, "ground left far behind is let go")
	_check(_player.is_on_floor(), "back in the centre the ground is there again")

	# --- The highway leaves the centre through a gap in the facades. ---
	_player.global_position = Vector3(42.0, 0.2, 180.0)
	_face(Vector3(0, 0, 1))
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _physics_frames(420)
	Input.action_release("move_forward")
	Input.action_release("sprint")
	_check(_player.global_position.z > 230.0, "the player can walk out of the centre onto the hills")

	# --- A car climbs a slope and lies along it. ---
	var car: CharacterBody3D = get_first_node_in_group("cars")
	var start := Vector3(42.0, 0.0, 330.0)
	var slope := Vector3(land.height_at(start.x + 20.0, start.z) - land.height_at(start.x - 20.0, start.z), 0,
		land.height_at(start.x, start.z + 20.0) - land.height_at(start.x, start.z - 20.0))
	var uphill := Vector3(slope.x, 0, slope.z).normalized()
	car.global_position = Vector3(start.x, land.height_at(start.x, start.z) + 0.5, start.z)
	car.rotation.y = atan2(-uphill.x, -uphill.z)
	car.is_started = true
	car._on_door_used(_player)
	var from_height := car.global_position.y
	Input.action_press("accelerate")
	await _physics_frames(120)
	Input.action_release("accelerate")
	Input.action_press("handbrake")
	await _physics_frames(240)
	Input.action_release("handbrake")
	_check(car.global_position.y > from_height + 2.0, "a car drives up a hillside")
	_check(car.is_grounded and absf(car.speed) < 0.5, "and comes to rest with its wheels on the ground")

	print("Terrain test: ", "PASSED" if _failures == 0 else "%d FAILED" % _failures)
	quit(_failures)


## How far from the centre the first water is in a direction, or -1.
func _first_water(land: GDScript, direction: Vector2) -> float:
	var distance := 300.0
	while distance < 4000.0:
		if land.is_water(direction.x * distance, direction.y * distance):
			return distance
		distance += 25.0
	return -1.0


func _face(direction: Vector3) -> void:
	var pivot: Node3D = _player.get_node("CameraPivot")
	pivot.rotation.y = atan2(-direction.x, -direction.z)


func _physics_frames(count: int) -> void:
	for i in count:
		await physics_frame


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
