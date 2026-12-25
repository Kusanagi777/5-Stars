class_name Office
extends Node3D
## An office block that can be burgled, three floors high. The front door
## is locked like a house door. Stairs zigzag up inside, and the best loot
## is at the top: petty cash at reception, laptops on the first floor, and
## a safe and bearer bonds on the second. A guard walks every floor,
## the one at the top with a rifle, and staff work upstairs. A ladder in the alley leads to the roof, where
## a hatch drops onto the top floor, past everyone below.
##
## Being seen inside is a burglary, counted once per visit.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const OFFICER_SCENE := preload("res://scenes/police/officer.tscn")

const FLOORS := 3
const STOREY := 4.0
const WALL := 0.4
const SLAB := 0.3
const DOOR_WIDTH := 3.0
const DOOR_HEIGHT := 2.6
const DOOR_TIME := 6.0
const FORCED_DOOR_NOISE := 18.0
const STAIR_WIDTH := 2.2
## Where the stairs start and stop along the building.
const STAIR_START := -2.0
const STAIR_END := 5.0
const HATCH := 1.8
const RESET_TIME := 600.0
const PETTY_CASH := 500
const LAPTOP_VALUE := 1500
const BONDS_VALUE := 20_000
const SAFE_CASH := 60_000
const SAFE_TIME := 10.0

const COLOR_FLOOR := Color(0.5, 0.5, 0.52)
const COLOR_STAIRS := Color(0.4, 0.4, 0.43)
const COLOR_DOOR := Color(0.2, 0.22, 0.26)
const COLOR_DESK := Color(0.45, 0.36, 0.26)
const COLOR_LAPTOP := Color(0.2, 0.2, 0.22)
const COLOR_CASH := Color(0.3, 0.6, 0.3)
const COLOR_BONDS := Color(0.85, 0.82, 0.6)
const COLOR_SAFE := Color(0.25, 0.27, 0.3)
const COLOR_STAFF := Color(0.75, 0.75, 0.8)

var is_open := false
var guard: Officer
## The guards above the ground floor, the top one armed.
var upstairs: Array[Officer] = []
var staff: Array[Civilian] = []
var valuables: Array[Interactable] = []

var _size := Vector3.ZERO
var _door_sign := -1.0
var _door: Node3D
var _player_inside: Player
var _crime_id := 0


## Height of the roof's surface above the building's floor.
static func roof_height() -> float:
	return FLOORS * STOREY + WALL


## Builds the office centred on this node, with its floor at this node's
## height. `door_side` is "north" or "south".
func build(size: Vector3, color: Color, door_side: String) -> void:
	_size = Vector3(size.x, FLOORS * STOREY, size.z)
	_door_sign = 1.0 if door_side == "south" else -1.0
	add_to_group(&"offices")
	var tint := color.lerp(Color.WHITE, 0.6)
	var brick := Greybox.textured("T_RedBrick_BaseColor", tint, 3.0)
	Greybox.shell(self, _size, color, door_side, DOOR_WIDTH, DOOR_HEIGHT, brick)
	Models.dress_shell(self, _size, door_side, DOOR_WIDTH, 0, tint, false)
	_build_roof(Greybox.textured("T_Concrete_BaseColor", Color(0.5, 0.5, 0.52), 3.0))
	for storey in range(1, FLOORS):
		_build_floor(storey)
	_build_loot()
	_build_lights()
	_build_inside_area()
	_hire_staff()

	# A ladder up the west wall, at the hatch end of the building.
	var ladder := Ladder.create(roof_height())
	ladder.position = Vector3(-_size.x / 2, 0, -_door_sign * (_size.z / 2 - 6.0))
	ladder.rotation.y = -PI / 2
	add_child(ladder)

	var upkeep := Timer.new()
	upkeep.wait_time = RESET_TIME
	upkeep.autostart = true
	upkeep.timeout.connect(_on_upkeep)
	add_child(upkeep)


## Fits and locks the front door. Called once the navigation mesh has been
## baked, so the doorway stays part of it.
func lock() -> void:
	if _door != null:
		return
	is_open = false
	var door_z := _door_sign * (_size.z / 2 - WALL / 2)
	_door = Greybox.box(self, "Door", Vector3(0, DOOR_HEIGHT / 2, door_z),
		Vector3(DOOR_WIDTH, DOOR_HEIGHT, WALL * 0.6), COLOR_DOOR)
	var lock_interaction := Interactable.create("force the door", DOOR_TIME, &"burglary", false, 1.2)
	lock_interaction.tool_tag = &"lock"
	lock_interaction.position.z = _door_sign * 0.6
	lock_interaction.dynamic_prompt = func(_player: Player) -> String:
		return "pick the lock" if Loadout.owns(&"lock_picks") else "force the door"
	lock_interaction.completed.connect(_on_door_opened)
	_door.add_child(lock_interaction)


## Posts a guard on every floor that is without one. Called after the
## navigation mesh is baked, like the store's guard.
func hire_guards() -> void:
	var rounds: Array[Vector3] = [
		Vector3(0, 0, _door_sign * 8), Vector3(-3, 0, 0), Vector3(-3, 0, -_door_sign * 9), Vector3(1, 0, -_door_sign * 9),
	]
	if not is_instance_valid(guard):
		guard = _hire(rounds, false)
	upstairs.resize(FLOORS - 1)
	for storey in range(1, FLOORS):
		if not is_instance_valid(upstairs[storey - 1]):
			var y := storey * STOREY
			upstairs[storey - 1] = _hire([Vector3(-3.0, y, 7.0), Vector3(-3.0, y, -7.0)], storey == FLOORS - 1)


func _hire(rounds: Array[Vector3], armed: bool) -> Officer:
	var hired: Officer = OFFICER_SCENE.instantiate()
	hired.name = "Guard"
	hired.position = rounds[0]
	add_child(hired, true)
	hired.make_guard(armed)
	for point in rounds:
		hired.waypoints.append(to_global(point))
	return hired


func _physics_process(_delta: float) -> void:
	# Anyone who sees the player inside knows they are being burgled.
	if _player_inside != null and Heat.active_crime == &"":
		Heat.resume_crime(&"burglary", _crime_id)


## The shell's roof is replaced by one with a hatch in it, and a ladder
## from the top floor up through the hatch.
func _build_roof(surface: Material) -> void:
	get_node("Roof").free()
	var inner_x := _size.x / 2 - WALL
	# The hatch is against the back wall, on the west side.
	var hatch_far := -_door_sign * (_size.z / 2 - WALL)
	var hatch_near := hatch_far + _door_sign * HATCH
	var hatch_east := -inner_x + HATCH
	var y := _size.y + WALL / 2
	var near_edge := _door_sign * _size.z / 2
	var far_edge := -near_edge
	_slab("Roof", Rect2(-_size.x / 2, minf(near_edge, hatch_near), _size.x, absf(near_edge - hatch_near)), y, WALL, surface)
	_slab("Roof", Rect2(hatch_east, minf(hatch_near, far_edge), _size.x / 2 - hatch_east, absf(far_edge - hatch_near)),
		y, WALL, surface)
	_slab("Roof", Rect2(-_size.x / 2, minf(hatch_near, far_edge), WALL, absf(far_edge - hatch_near)), y, WALL, surface)
	_slab("Roof", Rect2(-inner_x, minf(hatch_far, far_edge), HATCH, WALL), y, WALL, surface)

	# The ladder hangs on a screen at the front edge of the hatch, so the
	# climber comes out facing the middle of the roof.
	var top_floor := (FLOORS - 1) * STOREY
	var screen_z := hatch_near + _door_sign * 0.1
	Greybox.box(self, "HatchScreen", Vector3(-inner_x + HATCH / 2, top_floor + STOREY / 2, screen_z),
		Vector3(HATCH, STOREY, 0.2), COLOR_STAIRS)
	var ladder := Ladder.create(roof_height() - top_floor)
	ladder.position = Vector3(-inner_x + HATCH / 2, top_floor, hatch_near)
	ladder.rotation.y = PI if _door_sign > 0.0 else 0.0
	add_child(ladder)


## One upper floor, with a gap for the stairs that lead up to it. The
## stairs alternate between the east and west walls.
func _build_floor(storey: int) -> void:
	var inner := Vector2(_size.x / 2 - WALL, _size.z / 2 - WALL)
	var side := 1.0 if storey % 2 == 1 else -1.0
	var y := storey * STOREY - SLAB / 2
	var paint := Greybox.textured("T_Concrete_BaseColor", Color(0.7, 0.7, 0.72), 3.0)
	# The floor beside the stairwell, then the strips before and after it.
	var open_width := inner.x * 2 - STAIR_WIDTH
	var open_x := -inner.x if side > 0.0 else -inner.x + STAIR_WIDTH
	var stair_x := inner.x - STAIR_WIDTH if side > 0.0 else -inner.x
	_slab("Floor%d" % storey, Rect2(open_x, -inner.y, open_width, inner.y * 2), y, SLAB, paint)
	_slab("Floor%d" % storey, Rect2(stair_x, -inner.y, STAIR_WIDTH, STAIR_START + inner.y), y, SLAB, paint)
	_slab("Floor%d" % storey, Rect2(stair_x, STAIR_END, STAIR_WIDTH, inner.y - STAIR_END), y, SLAB, paint)

	# The stairs are a ramp. Odd floors are reached climbing south, even
	# ones climbing north.
	var run := STAIR_END - STAIR_START
	var angle := atan2(STOREY, run)
	var ramp := Greybox.box(self, "Stairs%d" % storey,
		Vector3(stair_x + STAIR_WIDTH / 2, (storey - 0.5) * STOREY - 0.1 / cos(angle), (STAIR_START + STAIR_END) / 2),
		Vector3(STAIR_WIDTH - 0.1, 0.2, Vector2(run, STOREY).length()), COLOR_STAIRS)
	ramp.rotation.x = -angle * side
	# A rail keeps people on the floor above from walking into the gap.
	var rail_x := stair_x + (0.0 if side > 0.0 else STAIR_WIDTH)
	Greybox.box(self, "Rail%d" % storey, Vector3(rail_x, storey * STOREY + 0.5, (STAIR_START + STAIR_END) / 2),
		Vector3(0.1, 1.0, run), COLOR_STAIRS)


func _slab(slab_name: String, area: Rect2, y: float, thickness: float, paint: Material) -> void:
	var slab := Greybox.box(self, slab_name, Vector3(area.get_center().x, y, area.get_center().y),
		Vector3(area.size.x, thickness, area.size.y), COLOR_FLOOR)
	Greybox.paint(slab, paint)


## Strip lights on every floor: there are no windows to see by.
func _build_lights() -> void:
	for storey in FLOORS:
		for along: float in [-0.5, 0.5]:
			var light := OmniLight3D.new()
			light.name = "Light"
			light.position = Vector3(0, (storey + 1) * STOREY - SLAB - 0.5, along * _size.z / 2)
			light.omni_range = 9.0
			light.light_energy = 1.6
			light.light_color = Color(1.0, 0.96, 0.88)
			add_child(light)
			Greybox.box(self, "Lamp", light.position + Vector3(0, 0.42, 0), Vector3(0.3, 0.08, 1.6), Color.WHITE, false)


func _build_loot() -> void:
	var inner := Vector2(_size.x / 2 - WALL, _size.z / 2 - WALL)
	var far := -_door_sign
	_add_valuable("PettyCash", "take the petty cash", Vector3(-inner.x + 1.2, 0, _door_sign * (inner.y - 3.0)),
		COLOR_CASH, 1.5, PETTY_CASH, false)
	for i in 2:
		_add_valuable("Laptop%d" % i, "take the laptop", Vector3(1.5, STOREY, -8.5 + i * 17.0),
			COLOR_LAPTOP, 1.5, LAPTOP_VALUE, true)
	_add_valuable("Bonds", "take the bearer bonds", Vector3(inner.x - 1.2, STOREY * 2, far * (inner.y - 6.0)),
		COLOR_BONDS, 1.5, BONDS_VALUE, true)
	var safe := _add_valuable("Safe", "crack the safe", Vector3(inner.x - 1.0, STOREY * 2, _door_sign * (inner.y - 1.0)),
		COLOR_SAFE, SAFE_TIME, SAFE_CASH, false)
	safe.tool_tag = &"lock"
	# A camera across the room from the safe, straight to the police.
	var north := _door_sign < 0.0
	add_child(SecurityCamera.create(Vector3(-inner.x + 0.5, STOREY * 2 + 3.0, _door_sign * (inner.y - 5.0)),
		-PI / 2 - 0.5 if not north else -PI / 2 - 0.2, -PI / 2 + 0.2 if not north else -PI / 2 + 0.5))
	# Somebody on the first floor has the code written down by their laptop.
	var note := SafeCode.create()
	note.position = Vector3(1.15, STOREY + 0.8, -8.15)
	note.learned.connect(SafeCode.unlock.bind(safe))
	add_child(note)


## Something worth taking on a desk. `at` is the desk's place on its floor.
func _add_valuable(
	item_name: String, prompt: String, at: Vector3, color: Color, hold: float, worth: int,
	takes_bag_space: bool
) -> Interactable:
	Greybox.box(self, item_name + "Desk", at + Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 1.0), COLOR_DESK)
	var item := Greybox.box(self, item_name, at + Vector3(0, 0.98, 0), Vector3(0.45, 0.35, 0.45), color, false)
	var take := Interactable.create(prompt, hold, &"", true, 1.0)
	take.dynamic_prompt = func(_player: Player) -> String: return "%s ($%s)" % [take.prompt, UiTheme.grouped(worth)]
	if takes_bag_space:
		take.usable_when = func(_player: Player) -> bool: return Wallet.has_room()
	take.completed.connect(func(_player: Player) -> void:
		if takes_bag_space:
			Wallet.add_loot(worth)
		else:
			Wallet.add_cash(worth)
		item.visible = false)
	take.add_to_group(&"valuables")
	item.add_child(take)
	valuables.append(take)
	return take


func _build_inside_area() -> void:
	var inside := Area3D.new()
	inside.name = "Inside"
	inside.collision_layer = 0
	inside.collision_mask = 2  # Player.
	var shape := BoxShape3D.new()
	shape.size = Vector3(_size.x - WALL * 2, _size.y - 0.2, _size.z - WALL * 2)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	inside.add_child(collision)
	inside.position.y = _size.y / 2 - 0.1
	inside.body_entered.connect(_on_inside_changed.bind(true))
	inside.body_exited.connect(_on_inside_changed.bind(false))
	add_child(inside)


## One member of staff on each upper floor, walking between two desks.
func _hire_staff() -> void:
	for storey in range(1, FLOORS):
		if storey - 1 < staff.size() and is_instance_valid(staff[storey - 1]):
			continue
		var worker: Civilian = CIVILIAN_SCENE.instantiate()
		worker.name = "Staff%d" % storey
		worker.flees = false
		worker.wait_time = 7.0
		worker.body_color = COLOR_STAFF
		var y := storey * STOREY
		var points: Array[Vector3] = [Vector3(-1.5, y, -8.0), Vector3(-1.5, y, 8.0)]
		worker.position = points[0]
		add_child(worker)
		for point in points:
			worker.waypoints.append(to_global(point))
		if storey - 1 < staff.size():
			staff[storey - 1] = worker
		else:
			staff.append(worker)


func _on_door_opened(_player: Player) -> void:
	if not Loadout.owns(&"lock_picks"):
		Sfx.play_at(&"door_break", _door.global_position)
		get_tree().call_group(&"witnesses", &"hear_noise", _door.global_position, FORCED_DOOR_NOISE)
	else:
		Sfx.play_at(&"lock", _door.global_position)
	_door.queue_free()
	_door = null
	is_open = true


func _on_inside_changed(body: Node3D, entered: bool) -> void:
	if body is not Player:
		return
	if entered:
		# Everything seen during this visit is the same burglary.
		_player_inside = body
		_crime_id = Heat.new_crime_id()
	else:
		_player_inside = null
		if Heat.active_crime_id == _crime_id:
			Heat.end_crime()


## Once the burglar has gone: lock up, replace what was taken, and replace
## any staff who were killed.
func _on_upkeep() -> void:
	if _player_inside != null:
		return
	for take in valuables:
		take.enabled = true
		(take.get_parent() as Node3D).visible = true
	lock()
	_hire_staff()
	hire_guards()
