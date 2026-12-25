class_name Home
extends Node3D
## Somewhere the player can live, one for each rank of their career (see
## Career.HOMES). Until it is theirs it is just a door. Once they have
## bought it, it is off the street: heat drains there, they come back to it
## after being caught, and the cut from their districts waits there.

const COLOR_PAD := Color(0.25, 0.7, 0.35)
const COLOR_FOR_SALE := Color(1.0, 0.82, 0.2)
const ZONE_HEIGHT := 3.0

var index := 0

var _zone: SafeZone
var _pad: Node3D
var _label: Label3D


## `size` is how much ground belongs to it, `door` where its door is,
## measured from the middle of that ground.
static func create(home: int, size: Vector2, door: Vector3, has_pad := true) -> Home:
	var made := Home.new()
	made.index = home
	made.name = "Home%d" % home
	made._zone = SafeZone.create(Vector3(size.x, ZONE_HEIGHT, size.y))
	made._zone.position.y = ZONE_HEIGHT / 2
	made.add_child(made._zone)
	made._pad = Greybox.box(made, "Pad", Vector3(0, 0.01, 0), Vector3(size.x, 0.02, size.y), COLOR_PAD, false)
	made._pad.set_meta(&"wanted", has_pad)

	var use := Interactable.create("collect your cut", 0.8, &"", false, 1.1)
	use.position = door
	use.usable_when = func(_player: Player) -> bool: return made._is_for_sale() or (made._is_owned() and Career.cut >= 1.0)
	use.dynamic_prompt = func(_player: Player) -> String:
		return "collect your cut ($%s)" % UiTheme.grouped(int(Career.cut)) if made._is_owned() \
			else "buy the %s and move in ($%s)" % [made._title().to_lower(), UiTheme.grouped(Career.HOMES[home]["price"])]
	use.completed.connect(func(_player: Player) -> void: made._on_used())
	made.add_child(use)

	made._label = Label3D.new()
	made._label.font_size = 72
	made._label.outline_size = 18
	made._label.pixel_size = 0.01
	# Flat to the wall the door is in, facing whoever comes up to it.
	made._label.rotation.y = -PI / 2 if is_zero_approx(door.z) else (PI if door.z > 0.0 else 0.0)
	# In front of the wall and under any sign on it.
	made._label.position = door + Vector3(0, 1.6, -signf(door.z) * 0.1)
	made.add_child(made._label)
	return made


func _ready() -> void:
	Career.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	var is_owned := _is_owned()
	# This can be called from inside a physics step.
	_zone.set_deferred(&"monitoring", is_owned)
	_pad.visible = is_owned and _pad.get_meta(&"wanted")
	# The map finds hideouts by this group. A place that is not the
	# player's is not on it, even if it was before there were ranks.
	if is_owned:
		_zone.add_to_group(&"safe_zone")
	elif _zone.is_in_group(&"safe_zone"):
		_zone.remove_from_group(&"safe_zone")
	if not is_owned:
		CityMap.forget_place(&"hideout", CityMap.flat(global_position))
	_label.visible = _is_for_sale() or (is_owned and Career.cut >= 1.0 and index == Career.rank)
	if _is_for_sale():
		_label.text = "FOR SALE  $%s" % UiTheme.grouped(Career.HOMES[index]["price"])
		_label.modulate = COLOR_FOR_SALE
	else:
		_label.text = "YOUR CUT  $%s" % UiTheme.grouped(int(Career.cut / 100.0) * 100) if Career.cut >= 100.0 else "HOME"
		_label.modulate = UiTheme.CASH_GREEN


func _title() -> String:
	return Career.HOMES[index]["name"]


func _is_owned() -> bool:
	return Career.owns_home(index)


func _is_for_sale() -> bool:
	return index == Career.rank + 1 and not Career.HOMES[index].has("sold_at")


func _on_used() -> void:
	if _is_owned():
		if Career.collect() > 0:
			Sfx.play(&"cash", -4.0)
	elif not Career.move_up():
		get_tree().call_group(&"hud", &"say", "You need $%s. Money in the bank counts" % UiTheme.grouped(Career.HOMES[index]["price"]))
