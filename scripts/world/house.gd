class_name House
extends Node3D
## A home that can be burgled. The door is locked: it can be forced, which
## is slow and loud, or picked quietly with lock picks. Inside are valuables
## and a resident. Being seen inside is a burglary, counted once per
## break-in. A house can also have an alarm: once the door is open there
## are a few seconds to reach the panel inside before it calls the police.
## Some time after the player leaves, the door is locked again
## and the valuables are replaced.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")

const WALL := 0.4
const DOOR_WIDTH := 3.0
const DOOR_HEIGHT := 2.6
## Seconds to get through the door with no tools.
const DOOR_TIME := 6.0
## How far away a forced door is heard.
const FORCED_DOOR_NOISE := 18.0
## Seconds between checks that reset an empty, burgled house.
const RESET_TIME := 120.0
## An alarmed house takes longer to replace what it lost.
const ALARMED_RESET_TIME := 300.0
## Seconds between the door opening and the alarm calling the police.
const ALARM_DELAY := 20.0
## What is inside in the poorest district. Richer ones scale it, and so does
## having an alarm.
const ALARMED_WORTH := 3.0
const JEWELLERY_VALUE := 500
const LAPTOP_VALUE := 350
const CASH_STASH := 250

const COLOR_DOOR := Color(0.3, 0.2, 0.12)
const COLOR_FURNITURE := Color(0.45, 0.33, 0.22)
const COLOR_JEWELLERY := Color(0.95, 0.8, 0.3)
const COLOR_LAPTOP := Color(0.2, 0.2, 0.22)
const COLOR_CASH := Color(0.3, 0.6, 0.3)
const COLOR_ALARM_IDLE := Color(0.2, 0.7, 0.3)
const COLOR_ALARM_ARMED := Color(0.9, 0.15, 0.1)
const COLOR_RESIDENT := Color(0.75, 0.6, 0.35)

## True from the moment the door is opened until the house resets.
var is_open := false
var resident: Civilian
var has_alarm := false
## Seconds until the alarm goes off, or zero when it is not counting down.
var alarm_left := 0.0
var valuables: Array[Interactable] = []

## A house with that much in it has someone walking up and down outside.
var guard: Officer

var _size := Vector3.ZERO
## +1 if the door is on the south wall, -1 if it is on the north wall.
var _door_sign := 1.0
var _door: Node3D
var _inside: Area3D
var _player_inside: Player
var _crime_id := 0
var _alarm_panel: MeshInstance3D
var _alarm_switch: Interactable
var _alarm_sound: AudioStreamPlayer3D


## Builds the house centred on this node, with its floor at this node's
## height. `door_side` is "north" or "south".
func build(size: Vector3, color: Color, door_side: String, alarmed := false) -> void:
	_size = size
	has_alarm = alarmed
	_door_sign = 1.0 if door_side == "south" else -1.0
	add_to_group(&"houses")
	var tint := color.lerp(Color.WHITE, 0.6)
	Greybox.shell(self, size, color, door_side, DOOR_WIDTH, DOOR_HEIGHT, Greybox.textured("T_RedBrick_BaseColor", tint, 3.0))
	Models.dress_shell(self, size, door_side, DOOR_WIDTH, int(absf(position.x * 7 + position.z * 13)), tint)
	_build_interior()
	_move_in_resident()

	var upkeep := Timer.new()
	upkeep.wait_time = ALARMED_RESET_TIME if alarmed else RESET_TIME
	upkeep.autostart = true
	upkeep.timeout.connect(_on_upkeep)
	add_child(upkeep)


## Posts a guard in front of an alarmed house. Called after the navigation
## mesh is baked, like the store's guard.
func hire_guard() -> void:
	if not has_alarm or is_instance_valid(guard):
		return
	guard = (load("res://scenes/police/officer.tscn") as PackedScene).instantiate()
	guard.name = "Guard"
	var out := _door_sign * (_size.z / 2 + 1.4)
	guard.position = Vector3(-_size.x / 2, 0, out)
	add_child(guard)
	guard.make_guard()
	for x: float in [-_size.x / 2, _size.x / 2]:
		guard.waypoints.append(to_global(Vector3(x, 0, out)))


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
	lock_interaction.add_to_group(&"house_doors")
	_door.add_child(lock_interaction)


func _physics_process(delta: float) -> void:
	# The alarm rings from the moment the door opens until it is switched
	# off or has brought the police.
	if _alarm_sound != null and _alarm_sound.playing != (alarm_left > 0.0):
		_alarm_sound.playing = alarm_left > 0.0
	if alarm_left > 0.0:
		alarm_left -= delta
		if alarm_left <= 0.0:
			alarm_left = 0.0
			_alarm_switch.enabled = false
			Heat.report_crime(&"burglary", _crime_id, global_position)
	# Anyone who sees the player inside knows they are being burgled.
	if _player_inside != null and Heat.active_crime == &"":
		Heat.resume_crime(&"burglary", _crime_id)


func _build_interior() -> void:
	var half := _size / 2
	var far := -_door_sign  # Direction of the room away from the door.

	# A wall across the middle, open at the east end, makes two rooms.
	var gap := 2.4
	var partition_length := _size.x - WALL * 2 - gap
	Greybox.box(self, "Partition", Vector3(-half.x + WALL + partition_length / 2, _size.y / 2, 0),
		Vector3(partition_length, _size.y, WALL), COLOR_FURNITURE.lightened(0.3))

	_add_valuable("Jewellery", "take the jewellery", Vector3(-half.x + 1.3, 0, far * (half.z - 1.2)),
		COLOR_JEWELLERY, JEWELLERY_VALUE, true)
	_add_valuable("Laptop", "take the laptop", Vector3(half.x - 1.3, 0, far * (half.z - 1.2)),
		COLOR_LAPTOP, LAPTOP_VALUE, true)
	_add_valuable("CashStash", "take the cash", Vector3(-half.x + 1.3, 0, _door_sign * (half.z - 1.4)),
		COLOR_CASH, CASH_STASH, false)

	if has_alarm:
		_build_alarm()

	_inside = Area3D.new()
	_inside.name = "Inside"
	_inside.collision_layer = 0
	_inside.collision_mask = 2  # Player.
	var shape := BoxShape3D.new()
	shape.size = Vector3(_size.x - WALL * 2, _size.y, _size.z - WALL * 2)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	_inside.add_child(collision)
	_inside.position.y = _size.y / 2
	_inside.body_entered.connect(_on_inside_changed.bind(true))
	_inside.body_exited.connect(_on_inside_changed.bind(false))
	add_child(_inside)


## The alarm panel sits on the wall just inside the door.
func _build_alarm() -> void:
	var wall_z := _door_sign * (_size.z / 2 - WALL - 0.06)
	var panel := Greybox.box(self, "AlarmPanel", Vector3(DOOR_WIDTH / 2 + 0.8, 1.4, wall_z),
		Vector3(0.4, 0.5, 0.12), COLOR_ALARM_IDLE, false)
	_alarm_panel = panel as MeshInstance3D
	_alarm_sound = Sfx.loop_on(panel, &"alarm", -8.0)
	_alarm_switch = Interactable.create("switch off the alarm", 2.0, &"", false, 1.0)
	_alarm_switch.enabled = false
	_alarm_switch.completed.connect(func(_player: Player) -> void:
		alarm_left = 0.0
		_alarm_switch.enabled = false
		_alarm_panel.material_override = Greybox.material(COLOR_ALARM_IDLE))
	_alarm_switch.add_to_group(&"alarm_switches")
	panel.add_child(_alarm_switch)

	# A box on the outside wall warns that the house is alarmed.
	Greybox.box(self, "AlarmBox", Vector3(DOOR_WIDTH / 2 + 0.8, 3.2, _door_sign * (_size.z / 2 + 0.1)),
		Vector3(0.5, 0.5, 0.2), COLOR_ALARM_ARMED, false)


## A side table with something worth taking on it. `value` is what it would
## be worth in the slums.
func _add_valuable(
	item_name: String, prompt: String, at: Vector3, color: Color, value: int, takes_bag_space: bool
) -> void:
	Greybox.box(self, item_name + "Table", at + Vector3(0, 0.4, 0), Vector3(0.9, 0.8, 0.9), COLOR_FURNITURE)
	var item := Greybox.box(self, item_name, at + Vector3(0, 0.95, 0), Vector3(0.4, 0.3, 0.4), color, false)
	var worth := int(value * Districts.at(global_position)["riches"] * (ALARMED_WORTH if has_alarm else 1.0))
	var take := Interactable.create(prompt, 1.5, &"", true, 1.0)
	take.dynamic_prompt = func(_player: Player) -> String: return "%s ($%s)" % [prompt, UiTheme.grouped(worth)]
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


## The resident drifts between the two rooms.
func _move_in_resident() -> void:
	resident = CIVILIAN_SCENE.instantiate()
	resident.name = "Resident"
	resident.flees = false
	resident.wait_time = 8.0
	resident.body_color = COLOR_RESIDENT
	var far_room := Vector3(0, 0, -_door_sign * _size.z * 0.28)
	var near_room := Vector3(_size.x * 0.2, 0, _door_sign * _size.z * 0.28)
	resident.position = far_room
	add_child(resident)
	# Through the gap at the east end of the partition.
	var gap_point := Vector3(_size.x / 2 - 1.6, 0, 0)
	resident.waypoints = PackedVector3Array([
		to_global(far_room), to_global(gap_point), to_global(near_room), to_global(gap_point),
	])


func _on_door_opened(_player: Player) -> void:
	if not Loadout.owns(&"lock_picks"):
		Sfx.play_at(&"door_break", _door.global_position)
		get_tree().call_group(&"witnesses", &"hear_noise", _door.global_position, FORCED_DOOR_NOISE)
	else:
		Sfx.play_at(&"lock", _door.global_position)
	_door.queue_free()
	_door = null
	is_open = true
	# Everything seen during this break-in is the same burglary.
	_crime_id = Heat.new_crime_id()
	if has_alarm:
		alarm_left = ALARM_DELAY
		_alarm_switch.enabled = true
		_alarm_panel.material_override = Greybox.material(COLOR_ALARM_ARMED)


func _on_inside_changed(body: Node3D, entered: bool) -> void:
	if body is not Player:
		return
	_player_inside = body if entered else null
	if not entered and Heat.active_crime_id == _crime_id:
		Heat.end_crime()


## Once the burglar has gone: lock up, replace what was taken, and replace
## the resident if they were killed.
func _on_upkeep() -> void:
	if _player_inside != null:
		return
	hire_guard()
	if is_open:
		reset()
	if not is_instance_valid(resident):
		_move_in_resident()


func reset() -> void:
	for take in valuables:
		take.enabled = true
		(take.get_parent() as Node3D).visible = true
	lock()
