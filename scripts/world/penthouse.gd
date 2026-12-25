class_name Penthouse
extends Node3D
## The top of the tower in the City Centre, reached only by its lift. The
## man who runs the city lives here until the player buys him out at the
## street door, which is the end of the climb: then the place is the
## player's, and so is the name on the roof.
##
## The node sits in the middle of the roof, level with it.

const OWNER := "QIU"
## Half the roof, less the thickness of its wall.
const PARAPET := 1.15
const PARAPET_WIDTH := 0.4
const DECK := 0.3
const LIFT_FADE := 0.35
const COLOR_DECK := Color(0.34, 0.25, 0.18)
const COLOR_WALL := Color(0.75, 0.73, 0.7)
const COLOR_DARK := Color(0.1, 0.1, 0.12)
const COLOR_GOLD := Color(0.85, 0.65, 0.2)
const COLOR_SOFA := Color(0.45, 0.07, 0.09)
const COLOR_RUG := Color(0.35, 0.05, 0.1)
const COLOR_LEAF := Color(0.16, 0.36, 0.18)
const LIFT_TOP := Vector3(-8.0, 0, 0)

var _half := Vector2.ZERO
## Where the lift lets people out on the street, in the world.
var _street := Vector3.ZERO
var _price: Label3D
var _names: Array[Label3D] = []
var _dark: ColorRect
var _is_moving := false


## `size` is the roof's. `street` is the ground in front of the lift door
## at the bottom, in the world.
func build(size: Vector2, street: Vector3) -> void:
	_half = size / 2
	_street = street
	_build_roof()
	_build_lounge()
	_build_lift()
	_build_names()
	Career.changed.connect(_refresh)
	_refresh()


func _build_roof() -> void:
	_box("Deck", Vector3(0, DECK / 2, 0), Vector3(_half.x * 2, DECK, _half.y * 2), COLOR_DECK)
	for side: float in [-1.0, 1.0]:
		_box("Parapet", Vector3(0, DECK + PARAPET / 2, side * (_half.y - PARAPET_WIDTH / 2)),
			Vector3(_half.x * 2, PARAPET, PARAPET_WIDTH), COLOR_WALL)
		_box("Parapet", Vector3(side * (_half.x - PARAPET_WIDTH / 2), DECK + PARAPET / 2, 0),
			Vector3(PARAPET_WIDTH, PARAPET, _half.y * 2), COLOR_WALL)
	# Planters to get behind on the way across.
	for spot: Vector3 in [Vector3(-4.8, 0, 3.4), Vector3(-4.8, 0, -3.4), Vector3(0.8, 0, 3.6), Vector3(0.8, 0, -3.6)]:
		_box("Planter", spot + Vector3(0, DECK + 0.45, 0), Vector3(2.0, 0.9, 0.8), COLOR_DARK)
		_box("Hedge", spot + Vector3(0, DECK + 1.1, 0), Vector3(1.8, 0.5, 0.6), COLOR_LEAF, false)


## A room at the east end, open on the side that looks over the terrace.
func _build_lounge() -> void:
	var y := DECK
	_box("BackWall", Vector3(_half.x - 0.6, y + 1.6, 0), Vector3(0.3, 3.2, 11.0), COLOR_WALL)
	_box("Canopy", Vector3(8.8, y + 3.3, 0), Vector3(6.6, 0.2, 11.6), COLOR_DARK)
	for side: float in [-1.0, 1.0]:
		_box("Column", Vector3(5.8, y + 1.6, side * 5.4), Vector3(0.35, 3.2, 0.35), COLOR_GOLD)
	_box("Rug", Vector3(8.4, y + 0.02, 0), Vector3(5.0, 0.03, 7.0), COLOR_RUG, false)
	_box("Desk", Vector3(8.6, y + 0.4, 0), Vector3(1.1, 0.8, 2.8), COLOR_DARK)
	_box("DeskTop", Vector3(8.6, y + 0.83, 0), Vector3(1.3, 0.06, 3.0), COLOR_GOLD, false)
	_box("Chair", Vector3(10.7, y + 0.3, 0), Vector3(0.8, 0.6, 0.9), COLOR_SOFA)
	_box("ChairBack", Vector3(11.1, y + 0.95, 0), Vector3(0.2, 1.4, 0.9), COLOR_SOFA)
	for side: float in [-1.0, 1.0]:
		_box("Sofa", Vector3(8.4, y + 0.25, side * 4.7), Vector3(3.0, 0.5, 0.9), COLOR_SOFA)
		_box("SofaBack", Vector3(8.4, y + 0.7, side * 5.1), Vector3(3.0, 0.7, 0.2), COLOR_SOFA)
	var light := OmniLight3D.new()
	light.position = Vector3(8.4, y + 2.7, 0)
	light.omni_range = 9.0
	light.light_energy = 1.4
	light.light_color = Color(1.0, 0.86, 0.65)
	add_child(light)


func _build_lift() -> void:
	_box("LiftHouse", Vector3(-10.6, DECK + 1.4, 0), Vector3(2.6, 2.8, 2.8), COLOR_WALL)
	_box("LiftDoor", Vector3(-9.27, DECK + 1.1, 0), Vector3(0.06, 2.2, 1.6), COLOR_GOLD, false)
	var down := Interactable.create("take the lift down", 0.6, &"", false, 1.0)
	down.position = Vector3(-9.0, DECK + 1.0, 0)
	down.completed.connect(func(player: Player) -> void: _travel(player, false))
	add_child(down)
	# The door on the street, in the wall below.
	var door := to_local(_street)
	_box("StreetDoor", door + Vector3(0, 1.2, -0.97), Vector3(2.0, 2.4, 0.1), COLOR_GOLD, false)
	var up := Interactable.create("take the lift to the penthouse", 0.8, &"", false, 1.1)
	up.position = door + Vector3(0, 1.0, -0.7)
	up.dynamic_prompt = func(_player: Player) -> String:
		if Career.is_kingpin:
			return "take the lift to your penthouse"
		if _is_for_sale():
			return "buy the penthouse and move in ($%s)" % UiTheme.grouped(Career.next_home()["price"])
		return "ring for the lift"
	up.completed.connect(_on_lift_called)
	add_child(up)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	_dark = ColorRect.new()
	_dark.color = Color.BLACK
	_dark.modulate.a = 0.0
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_dark)


## The name of whoever holds the city, over the street door and across
## the roof for all of it to read.
func _build_names() -> void:
	var door := to_local(_street)
	for board: Array in [[door + Vector3(0, 3.7, -0.9), 0.012], [Vector3(0, DECK + 5.0, _half.y - 0.3), 0.05]]:
		var label := Label3D.new()
		label.font = UiTheme.FONT
		label.font_size = 96
		label.outline_size = 20
		label.pixel_size = board[1]
		label.position = board[0]
		label.modulate = UiTheme.GOLD
		label.double_sided = true
		add_child(label)
		_names.append(label)
	_price = Label3D.new()
	_price.font_size = 72
	_price.outline_size = 18
	_price.pixel_size = 0.01
	_price.position = door + Vector3(0, 2.75, -0.85)
	_price.modulate = Color.WHITE
	add_child(_price)
	for side: float in [-1.0, 1.0]:
		_box("SignPost", Vector3(side * 5.0, DECK + 1.9, _half.y - 0.45), Vector3(0.15, 3.8, 0.15), COLOR_DARK, false)
	_box("SignRail", Vector3(0, DECK + 3.8, _half.y - 0.45), Vector3(13.0, 0.15, 0.15), COLOR_DARK, false)


func _refresh() -> void:
	_names[0].text = "YOUR TOWER" if Career.is_kingpin else "%s TOWER" % OWNER
	_names[1].text = "KINGPIN" if Career.is_kingpin else OWNER
	_price.visible = _is_for_sale()
	if _price.visible:
		_price.text = "FOR SALE  $%s" % UiTheme.grouped(Career.next_home()["price"])


## Qiu only deals with whoever is next in line.
func _is_for_sale() -> bool:
	return Career.rank == Career.KINGPIN - 1


func _on_lift_called(player: Player) -> void:
	if _is_for_sale() and not Career.move_up():
		get_tree().call_group(&"hud", &"say", "You need $%s. Money in the bank counts" % UiTheme.grouped(Career.next_home()["price"]))
	elif Career.is_kingpin:
		_travel(player, true)
	else:
		get_tree().call_group(&"hud", &"say", "Nobody answers. Qiu only talks to whoever holds the hideout in the City Centre", 5.0)


func _travel(player: Player, up: bool) -> void:
	if _is_moving:
		return
	_is_moving = true
	player.start_ride()
	Sfx.play(&"lock", -8.0)
	await _fade(1.0)
	var to := to_global(LIFT_TOP + Vector3(0, DECK, 0)) if up else _street
	# Up top the lift opens towards the lounge; below, onto the street.
	player.end_ride(to - Vector3.UP * 0.4, -PI / 2 if up else PI)
	await _fade(0.0)
	_is_moving = false


func _fade(to: float) -> void:
	var fade := create_tween()
	fade.tween_property(_dark, ^"modulate:a", to, LIFT_FADE)
	await fade.finished


func _box(box_name: String, at: Vector3, size: Vector3, color: Color, solid := true) -> void:
	Greybox.box(self, box_name, at, size, color, solid)
