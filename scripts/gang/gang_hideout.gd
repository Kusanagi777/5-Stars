class_name GangHideout
extends Node3D
## Somewhere a gang keeps its takings, with people to look after them.
## Better guarded ones hold more. It can be cleaned out quietly, or shot
## up, which brings the police; they and the gang then fight each other as
## well as the player. A hideout that has been emptied fills up again after
## a while, with more in it than before.

## Nobody is left to guard the place.
signal cleared

## Loaded when needed: officers know of gangs, and gangsters are built on
## officers, so neither can wait for the other.
const GANGSTER_SCENE := "res://scenes/gang/gangster.tscn"
const SECURITY: Array[String] = ["low", "medium", "high"]
const GUARDS: Array[int] = [2, 3, 5]
## What the stash is, richest last: how long each piece takes to get and
## what it is worth at low security.
const STASH: Array[Dictionary] = [
	{"name": "Takings", "prompt": "take the week's takings", "hold": 1.2, "value": 350, "goods": false, "color": Color(0.3, 0.6, 0.35)},
	{"name": "Packets", "prompt": "take the packets", "hold": 1.5, "value": 420, "goods": true, "color": Color(0.8, 0.78, 0.7)},
	{"name": "Watches", "prompt": "take the tray of watches", "hold": 1.5, "value": 560, "goods": true, "color": Color(0.85, 0.7, 0.25)},
	{"name": "Strongbox", "prompt": "break open the strongbox", "hold": 7.0, "value": 1100, "goods": false, "color": Color(0.3, 0.32, 0.36)},
]
const SECURITY_WORTH: Array[float] = [1.0, 1.4, 2.0]
## Seconds until an emptied one is back in business, how much more it then
## holds, and the most that can grow to.
const RESTOCK := 480.0
const RESTOCK_AWAY := 60.0
const GROWS := 0.25
const GROWS_MOST := 2.0
## After the first shot: when the police turn up, and how many.
const POLICE_AFTER := 22.0
const POLICE := 3
## How long after they last saw anyone the gang calms down.
const CALMS := 18.0
const FORGET := 75.0
const TOLD_FROM := 14.0

## What is known of every hideout met so far, by its key: when it was
## emptied, in milliseconds, how often, and what has been taken since.
static var _records := {}
## The line for the map about each, by where it is.
static var _notes: Dictionary[Vector2i, String] = {}

var key := ""
## 0 to 2, see SECURITY.
var security := 0
## How far from the middle a visitor is trespassing.
var radius := 8.0
var worth := 1.0
## If set, the first of the guards is the boss, and takes this much.
var boss_health := 0.0
## Where each guard walks and where the stash lies, in the world.
var beats: Array[PackedVector3Array] = []
var stash_spots := PackedVector3Array()
var is_hostile := false
var last_seen := Vector3.ZERO

var _since_seen := 0.0
var _police_wait := 0.0
var _told := false
var _people: Node3D
var _stash: Array[Interactable] = []
var _police: Array[Officer] = []
var _player: Player


func _ready() -> void:
	add_to_group(&"gang_hideouts")
	# People stand in the world's own space, whichever way this is turned.
	_people = Node3D.new()
	_people.top_level = true
	add_child(_people)
	_people.global_transform = Transform3D.IDENTITY
	if not _is_empty():
		_fill()
	_note()


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var away := _player.global_position.distance_to(global_position)
	if is_hostile:
		_since_seen += delta
		if _police_wait > 0.0:
			_police_wait -= delta
			if _police_wait <= 0.0:
				_call_police()
		if _since_seen > CALMS or away > FORGET:
			settle()
	elif away > FORGET and not _police.is_empty():
		_dismiss_police()
	if _is_empty():
		if _ready_again() and away > RESTOCK_AWAY:
			_record().erase("emptied")
			_record().erase("taken")
			for person in _people.get_children():
				person.queue_free()
			_fill()
			_note()
	elif not _told and not stash_spots.is_empty() and away < radius + TOLD_FROM:
		_told = true
		get_tree().call_group(&"hud", &"say", "A gang runs this place. Security: %s. About $%d inside" % [SECURITY[security], estimate()], 6.0)


## About what is left to take, in dollars.
func estimate() -> int:
	var total := 0
	for index in STASH.size():
		if not _is_taken(index):
			total += _value(index)
	return roundi(total / 100.0) * 100


## The line the map shows for the hideout at a point on it.
static func note_at(at: Vector2) -> String:
	return _notes.get(Vector2i(at.round()), "")


func holds(player: Player) -> bool:
	if player.vehicle != null or player.is_riding:
		return false
	var offset := player.global_position - global_position
	return absf(offset.y) < 3.0 and Vector2(offset.x, offset.z).length() < radius


func is_being_robbed(player: Player) -> bool:
	return player.focused in _stash and player.interact_progress > 0.0


func saw(who: Node3D) -> void:
	_since_seen = 0.0
	last_seen = who.global_position


## One of them has seen enough. Everyone here now shoots on sight.
func raise_alarm(by: Gangster) -> void:
	if is_hostile:
		return
	is_hostile = true
	_since_seen = 0.0
	last_seen = _player.global_position if _player != null else by.global_position
	_police_wait = POLICE_AFTER
	by._speak("Get them!")
	get_tree().call_group(&"hud", &"warn", "The gang is on to you! The shooting will bring the police")


## A guard is down. With nobody left there is no more fight.
func lost_one() -> void:
	for person in _people.get_children():
		if person is Gangster and not person.is_queued_for_deletion() and person.health > 0.0 and person.is_in_group(&"gangsters"):
			return
	if is_hostile:
		is_hostile = false
		# The shots were still heard.
		if _police_wait > 0.0:
			get_tree().create_timer(_police_wait, false).timeout.connect(_call_police)
			_police_wait = 0.0
	if not stash_spots.is_empty():
		get_tree().call_group(&"hud", &"say", "Nobody is left guarding the stash")
	cleared.emit()


## Back to business as usual.
func settle() -> void:
	is_hostile = false
	_police_wait = 0.0
	_since_seen = 0.0
	for person in _people.get_children():
		if person is Gangster:
			person.perception.awareness = 0.0


func _call_police() -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch == null or Heat.stars >= 3:
		return  # There are plenty about already.
	_police.append_array(dispatch.send_patrol(global_position, POLICE))


func _dismiss_police() -> void:
	for officer: Variant in _police:
		if is_instance_valid(officer) and officer.state == Officer.State.PATROL:
			officer.queue_free()
	_police.clear()


func _record() -> Dictionary:
	return _records.get_or_add(key, {})


func _is_empty() -> bool:
	return _record().has("emptied")


func _ready_again() -> bool:
	return Time.get_ticks_msec() - int(_record().get("emptied", 0)) > RESTOCK * 1000.0


func _is_taken(index: int) -> bool:
	return _record().get("taken", {}).has(index)


func _value(index: int) -> int:
	var grown := minf(1.0 + GROWS * int(_record().get("times", 0)), GROWS_MOST)
	return roundi(STASH[index]["value"] * SECURITY_WORTH[security] * worth * grown / 10.0) * 10


func _fill() -> void:
	_told = false
	for index in mini(GUARDS[security], beats.size()):
		var guard: Gangster = (load(GANGSTER_SCENE) as PackedScene).instantiate()
		guard.hideout = self
		guard.is_tough = security == 2 and index % 2 == 0
		guard.boss_health = boss_health if index == 0 else 0.0
		guard.look = &"civilian" if index % 3 != 2 else &"civilian_b"
		guard.color = [Color(0.5, 0.08, 0.08), Color(0.12, 0.12, 0.13), Color(0.35, 0.05, 0.08)][index % 3]
		guard.squad_index = index
		guard.waypoints = beats[index]
		guard.position = beats[index][0] + Vector3.UP * 0.1
		guard.rotation.y = randf() * TAU
		_people.add_child(guard, true)
	for piece in _stash:
		if is_instance_valid(piece):
			piece.get_parent().queue_free()
	_stash.clear()
	for index in mini(STASH.size(), stash_spots.size()):
		if not _is_taken(index):
			_lay_out(index)


func _lay_out(index: int) -> void:
	var piece := STASH[index]
	var size := Vector3(0.55, 0.36, 0.4) if piece["name"] == "Strongbox" else Vector3(0.38, 0.16, 0.28)
	var box := Greybox.box(self, piece["name"], Vector3.ZERO, size, piece["color"], false)
	box.global_position = stash_spots[index] + Vector3.UP * size.y / 2
	var take := Interactable.create(piece["prompt"], piece["hold"], &"", true, 1.0)
	if piece["name"] == "Strongbox":
		take.tool_tag = &"smash"
	take.usable_when = func(_who: Player) -> bool: return not piece["goods"] or Wallet.has_room()
	take.dynamic_prompt = func(_who: Player) -> String: return "%s ($%d)" % [piece["prompt"], _value(index)]
	take.completed.connect(func(_who: Player) -> void:
		if piece["goods"]:
			Wallet.add_loot(_value(index))
		else:
			Wallet.add_cash(_value(index))
			Sfx.play(&"cash", -4.0)
		box.visible = false
		_took(index))
	box.add_child(take)
	_stash.append(take)


func _took(index: int) -> void:
	_record().get_or_add("taken", {})[index] = true
	if _record()["taken"].size() >= mini(STASH.size(), stash_spots.size()):
		_record()["emptied"] = Time.get_ticks_msec()
		Career.did(&"gang", global_position)
		_record()["times"] = int(_record().get("times", 0)) + 1
		get_tree().call_group(&"hud", &"say", "You have cleaned the gang out. In a while they will have more", 6.0)
	_note()


func _note() -> void:
	_notes[Vector2i(CityMap.flat(global_position).round())] = "Cleaned out for now" if _is_empty() \
		else "Security %s, about $%d" % [SECURITY[security], estimate()]
