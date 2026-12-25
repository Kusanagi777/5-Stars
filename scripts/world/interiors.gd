class_name Interiors
extends Node3D
## Brings the city's building fronts to life around the player: a sign over
## every nearby door, and, behind the doors that open, a room furnished for
## whoever occupies it.
##
## Each room is laid out from the occupant, not picked from a list of rooms:
## what they do there decides the furniture, how well off they are decides
## what is worth taking, and whether they are tidy decides the mess. Every
## room also gets one small scene that says something about them.
##
## Buildings builds the empty shell of each room with the building. This
## only adds what goes inside, and only while the player is close, so the
## city's seven thousand rooms cost nothing until someone walks up to one.
##
## What goes inside is furniture (KayKit models where there is one, plain
## boxes for the rest), the people who belong there, and, where the shell
## has a second storey, the stair up to it and whatever the occupant keeps
## above: shopkeepers live over the shop, firms keep a back office.

const SIGN_RANGE := 70.0
const FURNISH_RANGE := 45.0
const FORGET_RANGE := 110.0
const CHECK_EVERY := 0.4
## How far along the wall from the door a fence or dealer hatch stands.
const HATCH_ASIDE := 1.9
## The space in front of a warehouse where a stolen car can be sold.
const CAR_DROP_SIZE := Vector3(9.0, 4.0, 10.0)
## What is in an ordinary shop's till for a robber with a gun.
const HOLD_UP_CASH := 160
## One mahjong parlour in this many belongs to a gang.
const DEN_EVERY := 3

enum { FLAT, CORNER_SHOP, NOODLE_SHOP, TEAHOUSE, MAHJONG_PARLOUR, PAWN_SHOP, PHARMACY, NET_CAFE, WORKSHOP, OFFICE,
	TOWER_LOBBY, WAREHOUSE, CLINIC, BANK }
const SHOPS := [CORNER_SHOP, NOODLE_SHOP, TEAHOUSE, MAHJONG_PARLOUR, PAWN_SHOP, PHARMACY, NET_CAFE, BANK]
const SURNAMES := ["WANG", "LI", "ZHANG", "LIU", "CHEN", "YANG", "ZHAO", "HUANG", "ZHOU", "WU", "XU", "HE"]
const WORDS := ["GOLDEN", "LUCKY", "JADE", "RED", "NINE DRAGONS", "MOUNTAIN", "TWO RIVERS", "FORTUNE", "EVERGREEN", "PHOENIX"]
## How an occupant names their place. %s is a surname or a word, %d a number.
const NAMES := {
	FLAT: "No. %d", CORNER_SHOP: "%s FAMILY STORE", NOODLE_SHOP: "LAO %s NOODLES", TEAHOUSE: "%s TEAHOUSE",
	MAHJONG_PARLOUR: "%s MAHJONG", PAWN_SHOP: "%s PAWN & LOAN", PHARMACY: "%s PHARMACY", NET_CAFE: "%s NET CAFE",
	WORKSHOP: "%s REPAIRS", OFFICE: "%s TRADING CO.", TOWER_LOBBY: "%s MANSIONS", WAREHOUSE: "%s STORAGE",
	CLINIC: "DR %s CLINIC", BANK: "%s COMMERCIAL BANK",
}
const NAMED_BY_WORD := [TEAHOUSE, MAHJONG_PARLOUR, NET_CAFE, TOWER_LOBBY, BANK]
const LIGHTS := {
	FLAT: Color(1.0, 0.85, 0.65), NOODLE_SHOP: Color(1.0, 0.8, 0.55), TEAHOUSE: Color(1.0, 0.82, 0.6),
	MAHJONG_PARLOUR: Color(0.85, 1.0, 0.8), NET_CAFE: Color(0.6, 0.7, 1.0), CLINIC: Color(0.85, 1.0, 0.95),
	PHARMACY: Color(0.95, 1.0, 1.0), WORKSHOP: Color(1.0, 0.9, 0.7), WAREHOUSE: Color(0.9, 0.9, 0.8),
}
## What an occupant has worth taking, by how well off they are. The best
## off are banks and offices in towers, which are guarded to match.
const WEALTH_VALUE := [0.5, 1.5, 5.0, 15.0]
## How many rooms have some gear in them, and which list in
## `Catalogue.FINDS` it comes off for each occupant.
const GEAR_CHANCE := 0.45
## Metres there must be between it and the middle of any furniture.
const GEAR_ROOM := 0.75
const GEAR_OF := {
	FLAT: &"home", CORNER_SHOP: &"store_room", PHARMACY: &"medical", CLINIC: &"medical", NOODLE_SHOP: &"kitchen",
	TEAHOUSE: &"kitchen", MAHJONG_PARLOUR: &"civilian", PAWN_SHOP: &"pawn", NET_CAFE: &"office", WORKSHOP: &"workshop",
	OFFICE: &"office", TOWER_LOBBY: &"security", WAREHOUSE: &"store_room", BANK: &"security",
}
## Seconds to crack a bank's vault, by how rich the bank is.
const VAULT_TIME: Array[float] = [14.0, 14.0, 20.0, 30.0]

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const FURNITURE := "res://assets/furniture/%s.gltf"
## The furniture models are drawn chunky; this brings them to life size.
const MODEL_SCALE := Vector3(0.7, 0.7, 0.7)
const STOOL_SCALE := Vector3(0.55, 0.85, 0.55)
## Which way to turn a model so its front faces into the room from a wall.
const FROM_FRONT := 0.0
const FROM_BACK := PI
const FROM_LEFT := PI / 2
const FROM_RIGHT := -PI / 2
## In a room with a stair, the furniture keeps this far clear of the stair
## wall, by laying the room out as if it were that much narrower.
const STAIR_CLEAR := 1.3
const STAIR_STEPS := 16
## A room at least this wide is split, with a partition this far to the
## right of the middle of the door.
const SPLIT_FROM := 9.2
const SPLIT_AT := 2.0
const PARTITION := 0.12
## The doorway in a partition, from and to, measured from the front wall.
const PARTITION_DOOR := Vector2(0.9, 2.1)
const UPSTAIRS_WIDEST := 7.5
const BLACK_SEAT := Color(0.1, 0.1, 0.12)
const RUGS := ["rug_rectangle_A", "rug_rectangle_B", "rug_rectangle_stripes_A", "rug_rectangle_stripes_B", "rug_oval_A", "rug_oval_B"]
const PICTURES := ["pictureframe_large_A", "pictureframe_large_B", "pictureframe_medium", "pictureframe_small_A"]
const HOMELY := [FLAT, TEAHOUSE, PAWN_SHOP, OFFICE, TOWER_LOBBY, CLINIC, BANK]
const STAFF_COLORS := {
	CORNER_SHOP: Color(0.75, 0.3, 0.25), PHARMACY: Color(0.9, 0.9, 0.92), NOODLE_SHOP: Color(0.92, 0.9, 0.85),
	TEAHOUSE: Color(0.3, 0.4, 0.3), MAHJONG_PARLOUR: Color(0.45, 0.4, 0.5), PAWN_SHOP: Color(0.3, 0.3, 0.35),
	NET_CAFE: Color(0.2, 0.2, 0.25), WORKSHOP: Color(0.25, 0.3, 0.45), OFFICE: Color(0.8, 0.82, 0.88),
	TOWER_LOBBY: Color(0.2, 0.22, 0.3), WAREHOUSE: Color(0.85, 0.55, 0.15), CLINIC: Color(0.95, 0.95, 0.97),
	BANK: Color(0.15, 0.18, 0.3),
}
const PLAIN_CLOTHES := [Color(0.5, 0.45, 0.4), Color(0.35, 0.45, 0.55), Color(0.6, 0.35, 0.35), Color(0.4, 0.5, 0.4), Color(0.55, 0.5, 0.6)]

const WOOD := Color(0.4, 0.28, 0.18)
const DARK_WOOD := Color(0.24, 0.17, 0.12)
const STEEL := Color(0.5, 0.52, 0.55)
const WHITE := Color(0.85, 0.85, 0.83)
const FABRIC := Color(0.35, 0.4, 0.5)
const RED := Color(0.65, 0.15, 0.12)
const GOLD := Color(0.85, 0.7, 0.25)
const GREEN_FELT := Color(0.15, 0.4, 0.25)
const CARDBOARD := Color(0.55, 0.43, 0.28)
const SCREEN := Color(0.3, 0.5, 0.8)
const CASH := Color(0.3, 0.6, 0.35)

## Loot already taken this session, so a room does not refill when the
## player walks away and back.
static var _taken := {}

var _terrain: Terrain
var _wait := 0.0
## Front id -> the sign over its door.
var _signs := {}
## Front id -> the furnished inside of its room.
var _rooms := {}
## Front id -> the safes in its room, and the ids of those whose code the
## player has.
var _safes := {}
var _codes := {}


func _init(terrain: Terrain) -> void:
	_terrain = terrain
	name = "Interiors"


func _physics_process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = CHECK_EVERY
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	refresh(player.global_position)


## Puts up signs and furnishes rooms around a point, and clears away the
## ones left far behind.
func refresh(point: Vector3) -> void:
	for front in _terrain.fronts_near(point, SIGN_RANGE):
		var id: Vector3i = front.id
		if not _signs.has(id):
			_signs[id] = _hang_sign(front)
		if front.enterable and not _rooms.has(id) and front.door.distance_to(point) < FURNISH_RANGE:
			_rooms[id] = _furnish(front)
	for made: Dictionary in [_signs, _rooms]:
		for id: Vector3i in made.keys():
			var node: Node3D = made[id]
			if node.global_position.distance_to(point) > FORGET_RANGE:
				node.queue_free()
				made.erase(id)
				if made == _rooms:
					_safes.erase(id)


func room_count() -> int:
	return _rooms.size()


## What an occupant calls their place.
static func place_name(front: Dictionary) -> String:
	var seed_value: int = front.look * 7919 + front.id.z * 104729 + front.id.x * 31 + front.id.y
	var pattern: String = NAMES[front.occupant]
	if front.occupant == FLAT:
		return pattern % (1 + absi(seed_value) % 180)
	var words := WORDS if front.occupant in NAMED_BY_WORD else SURNAMES
	return pattern % words[absi(seed_value) % words.size()]


func _hang_sign(front: Dictionary) -> Node3D:
	# Everything on the front hangs off one node at the door, facing out:
	# x along the wall, z out into the street.
	var holder := Node3D.new()
	add_child(holder)
	holder.global_position = front.door
	holder.rotation.y = atan2(front.out.x, front.out.z)
	var label := Label3D.new()
	label.text = place_name(front)
	var shop: bool = front.occupant in SHOPS
	label.font_size = 64 if shop else 40
	label.outline_size = 12
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.9, 0.5) if shop else Color(0.9, 0.9, 0.9)
	label.position = Vector3(0, minf(2.75, front.height - 0.3), 0.08)
	holder.add_child(label)
	if front.occupant == PAWN_SHOP:
		_fence_counter(holder)
	elif front.occupant == WAREHOUSE:
		_dealer_hatch(holder)
	elif front.occupant == WORKSHOP:
		_spray_bay(holder)
	elif front.occupant == BANK or front.occupant == CORNER_SHOP:
		var atm := Atm.create()
		atm.position = Vector3(HATCH_ASIDE, 0, 0)
		holder.add_child(atm)
	return holder


## Every pawn shop buys loot at a counter beside its door, as the one in
## the old centre does.
func _fence_counter(holder: Node3D) -> void:
	var counter := Greybox.box(holder, "FenceCounter", Vector3(HATCH_ASIDE, 0.6, 0.3), Vector3(1.4, 1.2, 0.6), Color(0.3, 0.22, 0.1))
	var sale := Interactable.create("sell your loot", 1.0, &"", false, 1.0)
	sale.dynamic_prompt = func(_player: Player) -> String: return Wallet.fence_prompt()
	sale.completed.connect(func(player: Player) -> void: Wallet.sell_loot(player.global_position))
	sale.add_to_group(&"fence_counter")
	counter.add_child(sale)
	_tag(holder, "WE BUY ANYTHING", Vector3(HATCH_ASIDE, 1.6, 0.1))


## Every warehouse has a black market dealer at a hatch beside its door,
## who sells gear and buys captives, and a bay in front that takes cars.
func _dealer_hatch(holder: Node3D) -> void:
	var hatch := Greybox.box(holder, "DealerHatch", Vector3(HATCH_ASIDE, 0.6, 0.3), Vector3(1.4, 1.2, 0.6), Color(0.25, 0.12, 0.3))
	var trade := Interactable.create("trade with the dealer", 0.5, &"", false, 1.0)
	trade.dynamic_prompt = func(player: Player) -> String:
		var ransom := CaptiveTrade.worth(player, trade.global_position)
		return "hand over the captive for $%s" % UiTheme.grouped(ransom) if ransom > 0 else trade.prompt
	trade.completed.connect(func(player: Player) -> void:
		if CaptiveTrade.worth(player, trade.global_position) > 0:
			CaptiveTrade.hand_over(player, trade.global_position)
		else:
			get_tree().call_group(&"shop_screen", &"open_shop"))
	trade.add_to_group(&"dealer_hatch")
	hatch.add_child(trade)
	_tag(holder, "CAR DROP", Vector3(0, 3.4, 0.1))
	var drop := Area3D.new()
	drop.name = "CarDrop"
	drop.collision_layer = 0
	drop.collision_mask = Car.LAYER
	var shape := BoxShape3D.new()
	shape.size = CAR_DROP_SIZE
	var collision := CollisionShape3D.new()
	collision.shape = shape
	drop.add_child(collision)
	drop.position = Vector3(0, 1.0, CAR_DROP_SIZE.z / 2 + 0.5)
	drop.add_to_group(&"car_drops")
	holder.add_child(drop)


## Repair shops respray cars, no questions asked, in the space out front.
func _spray_bay(holder: Node3D) -> void:
	var bay := SprayShop.create(CAR_DROP_SIZE, false)
	bay.position = Vector3(0, -1.0, CAR_DROP_SIZE.z / 2 + 0.5)
	holder.add_child(bay)
	_tag(holder, "RESPRAYS", Vector3(0, 3.4, 0.1))


func _tag(holder: Node3D, text: String, at: Vector3) -> void:
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 36
	tag.outline_size = 8
	tag.pixel_size = 0.008
	tag.modulate = Color(0.95, 0.75, 0.3)
	tag.position = at
	holder.add_child(tag)


## Builds the inside of a room. Furniture is placed in the room's own space:
## x along the front wall from its middle, z from the front wall to the
## back, y up from the floor.
func _furnish(front: Dictionary) -> Node3D:
	var room := Node3D.new()
	room.name = "Room"
	add_child(room)
	var inward: Vector3 = -front.out
	room.global_transform = Transform3D(Basis(front.along, Vector3.UP, inward), front.door + inward * Buildings.ROOM_INSET)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(front.id)
	var upstairs: bool = front.storeys == 2
	var wall_left: float = -front.width / 2
	var wall_right: float = front.width / 2
	var left := wall_left + (STAIR_CLEAR if upstairs else 0.0)
	# A wide room is two rooms: the one the door opens on, and a side room
	# through a partition.
	var split: bool = front.width >= SPLIT_FROM
	var right := SPLIT_AT if split else wall_right
	# People stand in the world's own space, so the way they face does not
	# pick up the turn of the room.
	var people := Node3D.new()
	people.name = "People"
	people.top_level = true
	room.add_child(people)
	people.global_transform = Transform3D.IDENTITY
	var plan := {"room": room, "root": room, "people": people, "half": 0.0, "depth": front.depth - 0.1,
		"rng": rng, "id": front.id, "floor": "", "out": front.out, "occupant": front.occupant, "worth": WEALTH_VALUE[front.wealth],
		"wealth": front.wealth, "shop": front.occupant in SHOPS}
	var paint := Buildings.INTERIOR_WALLS[front.look % Buildings.INTERIOR_WALLS.size()]

	_section(plan, front, "Ground", left, right, 0.0)
	match front.occupant:
		FLAT: _flat(plan)
		CORNER_SHOP: _shop(plan, [RED, GOLD, Color(0.2, 0.5, 0.7), WHITE], "empty the till", 120)
		PHARMACY: _shop(plan, [WHITE, Color(0.6, 0.85, 0.8), Color(0.9, 0.9, 0.95)], "empty the till", 160)
		NOODLE_SHOP: _eatery(plan, "plastic", 4, "empty the cash drawer", 90)
		TEAHOUSE: _eatery(plan, "chair_A_wood", 3, "empty the cash box", 110)
		MAHJONG_PARLOUR when _is_den(front): _den(plan)
		MAHJONG_PARLOUR: _mahjong(plan)
		PAWN_SHOP: _pawn_shop(plan)
		NET_CAFE: _net_cafe(plan)
		WORKSHOP: _workshop(plan)
		OFFICE: _office(plan)
		TOWER_LOBBY: _lobby(plan)
		WAREHOUSE: _warehouse(plan)
		CLINIC: _clinic(plan)
		BANK: _bank(plan)
	_scene(plan)
	_gear(plan, front)
	if front.occupant in HOMELY:
		_pictures(plan)
	if not front.tidy:
		_mess(plan)

	if split:
		_partition(room, SPLIT_AT, front.depth, 0.0, paint, true)
		_section(plan, front, "Side", SPLIT_AT + PARTITION, wall_right, 0.0)
		plan.floor = "Side/"
		match front.occupant:
			FLAT: _kitchen(plan)
			OFFICE, TOWER_LOBBY, CLINIC, BANK: _meeting_room(plan)
			_: _store_room(plan)

	if upstairs:
		_stairs(room, front.width)
		# Upstairs is one room of a liveable size; past that is next door's.
		var end := minf(wall_right, left + UPSTAIRS_WIDEST)
		if end < wall_right:
			_partition(room, end, front.depth, Buildings.ROOM_HEIGHT, paint, false)
		_section(plan, front, "Upstairs", left, end, Buildings.ROOM_HEIGHT)
		plan.floor = "Up/"
		plan.shop = false
		match front.occupant:
			FLAT: _bedrooms(plan)
			OFFICE, TOWER_LOBBY, CLINIC, BANK: _back_office(plan)
			WAREHOUSE, NET_CAFE, PAWN_SHOP: _stock_room(plan)
			_: _home_above(plan)
		if not front.tidy:
			_mess(plan)
	return room


## Points the plan at one part of the room, between `left` and `right`
## along the front wall and `up` above the ground floor, and lights it.
## Whatever is placed next goes there, measured from the middle of it.
func _section(plan: Dictionary, front: Dictionary, section_name: String, left: float, right: float, up: float) -> void:
	var section := Node3D.new()
	section.name = section_name
	section.position = Vector3((left + right) / 2, up, 0)
	plan.root.add_child(section)
	plan.room = section
	plan.half = (right - left) / 2 - 0.1
	var light := OmniLight3D.new()
	light.light_color = LIGHTS.get(front.occupant, Color(1.0, 0.95, 0.85))
	light.light_energy = 3.2
	light.omni_range = maxf(right - left, front.depth) * 1.1
	light.omni_attenuation = 0.6
	light.position = Vector3(0, Buildings.ROOM_HEIGHT - 0.5, front.depth / 2)
	section.add_child(light)


## A wall across the room from front to back at `x`, with a doorway near
## the front if asked for.
func _partition(room: Node3D, x: float, depth: float, up: float, paint: Color, doorway: bool) -> void:
	var middle := x + PARTITION / 2
	var height := Buildings.ROOM_HEIGHT
	var start := 0.0
	if doorway:
		Greybox.box(room, "Partition", Vector3(middle, up + height / 2, PARTITION_DOOR.x / 2), Vector3(PARTITION, height, PARTITION_DOOR.x), paint)
		Greybox.box(room, "Lintel", Vector3(middle, up + (height + Buildings.DOOR_HEIGHT) / 2, (PARTITION_DOOR.x + PARTITION_DOOR.y) / 2),
			Vector3(PARTITION, height - Buildings.DOOR_HEIGHT, PARTITION_DOOR.y - PARTITION_DOOR.x), paint, false)
		start = PARTITION_DOOR.y
	Greybox.box(room, "Partition", Vector3(middle, up + height / 2, (start + depth) / 2), Vector3(PARTITION, height, depth - start), paint)


## The stair up the left wall, to the hole Buildings left in the floor
## above: a smooth ramp to walk on, with steps drawn over it and a rail
## round the hole upstairs.
func _stairs(room: Node3D, width: float) -> void:
	var run := Buildings.STAIR_END - Buildings.STAIR_START
	var rise := Buildings.ROOM_HEIGHT
	var x := -width / 2 + Buildings.STAIR_WIDTH / 2
	var slope := atan2(rise, run)
	var ramp := Greybox.box(room, "Stair", Vector3.ZERO, Vector3(Buildings.STAIR_WIDTH, 0.2, Vector2(run, rise).length()), DARK_WOOD)
	ramp.rotation.x = -slope
	# Sunk by half its thickness, so its top meets both floors exactly.
	ramp.position = Vector3(x, rise / 2, Buildings.STAIR_START + run / 2) - Vector3(0, cos(slope), -sin(slope)) * 0.1
	for index in STAIR_STEPS:
		var tread := run / STAIR_STEPS
		var height := rise / STAIR_STEPS
		Greybox.box(room, "Step", Vector3(x, height * (index + 0.5), Buildings.STAIR_START + tread * (index + 0.5)),
			Vector3(Buildings.STAIR_WIDTH, height, tread), WOOD if index % 2 == 0 else WOOD.darkened(0.12), false)
	var rail_x := -width / 2 + Buildings.STAIR_WIDTH + 0.04
	var well := Buildings.STAIR_END - Buildings.STAIRWELL_START
	Greybox.box(room, "Rail", Vector3(rail_x, rise + 0.5, Buildings.STAIRWELL_START + well / 2), Vector3(0.08, 1.0, well), DARK_WOOD)
	Greybox.box(room, "RailEnd", Vector3(x, rise + 0.5, Buildings.STAIRWELL_START - 0.04), Vector3(Buildings.STAIR_WIDTH, 1.0, 0.08), DARK_WOOD)


# --- Rooms by occupant. ---

func _flat(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var rich: bool = plan.wealth >= 2
	var bed_width := 2.17 if rich else 1.12
	_model(plan, "bed_double_A" if rich else "bed_single_B", Vector3(-half + bed_width / 2 + 0.05, 0, depth - 1.1), FROM_BACK)
	_box(plan, "Wardrobe", Vector3(half - 0.35, 1.0, depth - 1.0), Vector3(0.6, 2.0, 1.6), DARK_WOOD)
	var bedside := -half + bed_width + 0.5
	if bedside < half - 1.1:
		_model(plan, "cabinet_small", Vector3(bedside, 0, depth - 0.4), FROM_BACK)
		_model(plan, "lamp_table", Vector3(bedside, 0.7, depth - 0.4), 0.0, MODEL_SCALE * 0.6, false)
		if rich:
			_loot(plan, "Jewellery", "take the jewellery box", Vector3(bedside, 0.78, depth - 0.65), GOLD, 1.5, 320, true)
	_model(plan, "couch_pillows" if rich else "couch", Vector3(half - 0.6, 0, 2.3), FROM_RIGHT)
	_model(plan, _pick(plan, RUGS), Vector3(half - 1.9, 0, 2.3), FROM_RIGHT, MODEL_SCALE, false)
	_model(plan, "table_low", Vector3(half - 1.8, 0, 2.3), FROM_RIGHT, MODEL_SCALE * 0.8)
	_model(plan, "cabinet_medium", Vector3(-half + 0.4, 0, 2.3), FROM_LEFT)
	_box(plan, "Tv", Vector3(-half + 0.4, 1.05, 2.3), Vector3(0.08, 0.6, 1.0), Color(0.05, 0.05, 0.06), false)
	_model(plan, "lamp_standing", Vector3(-half + 0.35, 0, 0.45), 0.0, MODEL_SCALE, false)
	_prop(plan, Props.kettle(), Vector3(half - 1.8, 0.29, 2.6))
	_prop(plan, Props.tea_cup(), Vector3(half - 1.8, 0.29, 2.1))
	if plan.rng.randf() < 0.5:
		_prop(plan, Props.boombox(), Vector3(-half + 0.4, 0.7, 3.0), FROM_LEFT)
	if not rich:
		_prop(plan, Props.water_can(), Vector3(-half + 0.3, 0, 1.2))
	else:
		_prop(plan, Props.plant(1.2), Vector3(half - 0.35, 0, 0.9))
	if depth >= 8.0:
		_table(plan, Vector3(0.2, 0, depth * 0.55), 2, "chair_A_wood")
	_loot(plan, "Savings", "take the savings tin", Vector3(half - 0.35, 2.08, depth - 1.0), CASH, 2.0, 140, false)
	if plan.rng.randf() < 0.5:
		_person(plan, "Resident", [Vector3(-0.2, 0, minf(depth - 2.6, 4.0)), Vector3(0.0, 0, 1.2)], 7.0, _pick(plan, PLAIN_CLOTHES), true)


func _shop(plan: Dictionary, stock: Array, prompt: String, till: int) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	for side: float in [-1.0, 1.0]:
		var run := 1.5
		while run < depth - 2.2:
			_shelf(plan, Vector3(side * (half - 0.25), 0, run + 0.6), stock, true)
			run += 1.5
	if half > 2.6:
		_shelf(plan, Vector3(0, 0, depth * 0.45), stock, false)
	_box(plan, "Counter", Vector3(0, 0.5, depth - 1.3), Vector3(minf(half * 1.4, 3.6), 1.0, 0.6), WOOD)
	_prop(plan, Props.plastic_chair(Props.CREAM), Vector3(-0.6, 0, depth - 0.45), FROM_BACK)
	_loot(plan, "Till", prompt, Vector3(0.4, 1.1, depth - 1.3), STEEL, 3.0, till, false)
	_person(plan, "Keeper", [Vector3(0.3, 0, depth - 0.6)], 5.0, STAFF_COLORS[plan.occupant], false)


func _eatery(plan: Dictionary, seat: String, tables: int, prompt: String, till: int) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var placed := 0
	var z := 1.7
	while z < depth - 2.7 and placed < tables * 2:
		for side: float in [-1.0, 1.0]:
			_table(plan, Vector3(side * (half - 1.15), 0, z), 4, seat)
			placed += 1
		z += 2.3
	_box(plan, "Kitchen", Vector3(0, 0.5, depth - 1.6), Vector3(half * 2 - 0.4, 1.0, 0.6), STEEL)
	_box(plan, "Stove", Vector3(-half + 0.8, 0.5, depth - 0.4), Vector3(1.2, 1.0, 0.6), Color(0.2, 0.2, 0.22))
	_box(plan, "Pot", Vector3(-half + 0.8, 1.12, depth - 0.4), Vector3(0.5, 0.25, 0.5), STEEL.darkened(0.3), false)
	_box(plan, "Menu", Vector3(0, 2.3, depth - 0.02), Vector3(half * 1.2, 0.6, 0.04), RED, false)
	_prop(plan, Props.kettle(), Vector3(0.3, 1.0, depth - 1.6))
	if seat == "plastic":
		_prop(plan, Props.grill(), Vector3(half - 0.6, 0, depth - 0.45))
		_prop(plan, Props.water_can(), Vector3(half - 1.5, 0, depth - 0.3))
	else:
		_prop(plan, Props.chess_set(), Vector3(half - 1.15, 0.75, 1.7))
		_prop(plan, Props.tea_cup(), Vector3(-half + 1.15, 0.75, 1.9))
		_prop(plan, Props.plant(1.1), Vector3(-half + 0.3, 0, 0.4))
	_loot(plan, "Till", prompt, Vector3(half - 0.8, 1.1, depth - 1.6), STEEL, 3.0, till, false)
	_person(plan, "Cook", [Vector3(0.6, 0, depth - 0.75)], 5.0, STAFF_COLORS[plan.occupant], false)
	_person(plan, "Customer", [Vector3(0, 0, depth - 2.6), Vector3(0, 0, 1.3)], 9.0, _pick(plan, PLAIN_CLOTHES), true)


func _mahjong(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 1.9
	var number := 0
	var wide := half > 2.4
	while z < depth - 1.4:
		for side: float in ([-1.0, 1.0] if wide else [0.0]):
			var at := Vector3(side * (half - 1.3), 0, z)
			_table(plan, at, 4, "chair_B_wood", GREEN_FELT)
			if number % 2 == 0:
				_loot(plan, "Pot%d" % number, "sweep up the stakes", at + Vector3(0, 0.82, 0), CASH, 1.0, 60, false)
			number += 1
		z += 2.4
	_box(plan, "TeaUrn", Vector3(half - 0.4, 0.5, 0.6), Vector3(0.5, 1.0, 0.5), STEEL)
	if wide:
		# Onlookers in the aisle, as at any game worth watching.
		_person(plan, "Onlooker", [Vector3(0, 0, 1.9)], 5.0, STAFF_COLORS[plan.occupant], true)
		if depth > 6.0:
			_person(plan, "Onlooker", [Vector3(0.1, 0, 4.3), Vector3(-0.1, 0, 3.2)], 12.0, _pick(plan, PLAIN_CLOTHES), true)


## One parlour in three is a front, with a gang and its takings inside.
static func _is_den(front: Dictionary) -> bool:
	return absi(hash(front.id)) % DEN_EVERY == 0


## A few tables for show, and the stash along the back wall.
func _den(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var room: Node3D = plan.room
	_table(plan, Vector3(half - 1.2, 0, 2.0), 4, "chair_B_wood", GREEN_FELT)
	_crates(plan, Vector3(-half + 0.6, 0, 1.2), 2)
	var den := GangHideout.new()
	den.key = str(plan.id)
	den.security = clampi(int(plan.wealth), 0, 2)
	den.radius = depth / 2 + 0.3
	den.worth = 2.0 if int(plan.wealth) > 2 else 1.0
	var width := minf(half - 0.5, 2.0)
	for index in GangHideout.STASH.size():
		var x := lerpf(-width, width, index / 3.0)
		_box(plan, "StashTable", Vector3(x, 0.35, depth - 0.5), Vector3(0.75, 0.7, 0.6), DARK_WOOD)
		den.stash_spots.append(room.to_global(Vector3(x, 0.7, depth - 0.5)))
	for beat: Array in [[Vector3(0, 0, depth - 1.7), Vector3(0, 0, depth * 0.45)], [Vector3(-half + 0.8, 0, depth * 0.5), Vector3(-half + 0.8, 0, depth - 1.7)],
			[Vector3(half - 0.8, 0, depth - 1.6), Vector3(half - 0.8, 0, depth * 0.55)],
			[Vector3(0, 0, 1.4), Vector3(0, 0, 2.9)], [Vector3(0.6, 0, depth * 0.6), Vector3(-0.8, 0, depth * 0.6)]]:
		var walk := PackedVector3Array()
		for spot: Vector3 in beat:
			walk.append(room.to_global(spot))
		den.beats.append(walk)
	_prop(plan, den, Vector3(0, 0, depth / 2))


func _pawn_shop(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	# The better-off pawnbrokers pay for a man on the door.
	if int(plan.wealth) >= 2:
		_guard(plan, [Vector3(-half * 0.5, 0, 1.2), Vector3(half * 0.5, 0, 1.2)])
	for side: float in [-1.0, 1.0]:
		_box(plan, "Case", Vector3(side * (half - 0.4), 0.5, depth * 0.4), Vector3(0.7, 1.0, depth * 0.45), Color(0.3, 0.35, 0.4))
		_model(plan, "shelf_B_large_decorated", Vector3(side * (half - 0.02), 1.7, depth * 0.4), FROM_LEFT if side < 0 else FROM_RIGHT, MODEL_SCALE, false)
	_loot(plan, "Watches", "clear out the watch case", Vector3(-half + 0.4, 1.08, depth * 0.4), GOLD, 4.0, 450, true)
	_loot(plan, "Phones", "clear out the phone case", Vector3(half - 0.4, 1.08, depth * 0.4), SCREEN, 4.0, 300, true)
	_box(plan, "Counter", Vector3(0, 0.55, depth - 1.6), Vector3(half * 2 - 0.2, 1.1, 0.5), DARK_WOOD)
	_box(plan, "Grille", Vector3(0, 1.9, depth - 1.6), Vector3(half * 2 - 0.2, 1.4, 0.06), STEEL.darkened(0.4), false)
	_box(plan, "Safe", Vector3(half - 0.5, 0.5, depth - 0.5), Vector3(0.8, 1.0, 0.8), Color(0.2, 0.22, 0.2))
	_safe(plan, "crack the safe", Vector3(half - 0.5, 1.05, depth - 0.5), 9.0, 5000)
	_code_note(plan, Vector3(-half * 0.5, 1.1, depth - 1.6))
	_cameras(plan, Vector3(-half + 0.45, 0, depth - 0.45))
	_person(plan, "Broker", [Vector3(-0.3, 0, depth - 0.7)], 5.0, STAFF_COLORS[plan.occupant], false)


func _net_cafe(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 1.6
	while z < depth - 1.0:
		for side: float in [-1.0, 1.0]:
			var x := side * (half - 0.45)
			_box(plan, "Desk", Vector3(x, 0.38, z), Vector3(0.7, 0.76, 1.1), Color(0.15, 0.15, 0.17))
			_box(plan, "Monitor", Vector3(x + side * 0.15, 1.0, z), Vector3(0.06, 0.4, 0.65), SCREEN, false)
			_prop(plan, Props.office_chair(BLACK_SEAT), Vector3(x - side * 0.8, 0, z), FROM_LEFT if side > 0 else FROM_RIGHT)
		z += 1.5
	var counter_z := 0.9 if half < 2.5 else depth - 0.5
	_box(plan, "Counter", Vector3(0, 0.5, counter_z), Vector3(1.4, 1.0, 0.5), Color(0.15, 0.15, 0.17))
	_loot(plan, "Takings", "empty the takings jar", Vector3(0.3, 1.08, counter_z), CASH, 2.5, 100, false)
	_loot(plan, "Laptop", "take a gaming laptop", Vector3(-half + 0.45, 0.84, depth - 1.0), Color(0.1, 0.1, 0.1), 2.0, 280, true)
	_person(plan, "Attendant", [Vector3(0, 0, depth * 0.5), Vector3(0, 0, 1.8)], 10.0, STAFF_COLORS[plan.occupant], false)


func _workshop(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Bench", Vector3(-half + 0.45, 0.45, depth / 2), Vector3(0.8, 0.9, depth - 2.0), WOOD)
	_box(plan, "Vice", Vector3(-half + 0.45, 1.0, depth / 2 - 0.8), Vector3(0.25, 0.2, 0.3), STEEL, false)
	_box(plan, "Scooter", Vector3(0.6, 0.45, depth * 0.55), Vector3(0.5, 0.9, 1.6), RED)
	_crates(plan, Vector3(half - 0.6, 0, depth - 0.7), 3)
	_box(plan, "ToolBoard", Vector3(0, 1.6, depth - 0.03), Vector3(half * 1.3, 1.0, 0.05), DARK_WOOD, false)
	_prop(plan, Props.plastic_chair(Props.CREAM), Vector3(half - 0.5, 0, 1.6), FROM_RIGHT)
	_prop(plan, Props.boombox(Color(0.2, 0.2, 0.22)), Vector3(-half + 0.45, 0.9, depth / 2 - 1.6), FROM_LEFT)
	for index in 2:
		_prop(plan, Props.water_can(), Vector3(half - 0.4, 0, 2.6 + index * 0.4), 0.3 * index)
	_loot(plan, "Tools", "take the power tools", Vector3(-half + 0.45, 1.02, depth / 2 + 0.6), Color(0.9, 0.6, 0.1), 2.5, 220, true)
	_loot(plan, "CashTin", "take the cash tin", Vector3(-half + 0.45, 1.0, 1.4), CASH, 2.0, 80, false)
	_person(plan, "Mechanic", [Vector3(-half + 1.35, 0, depth / 2), Vector3(-half + 1.35, 0, 2.0)], 8.0, STAFF_COLORS[plan.occupant], false)


func _office(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 2.0
	var number := 0
	while z < depth - 1.2:
		for side: float in [-1.0, 1.0]:
			var x := side * (half - 0.9)
			_model(plan, "table_small", Vector3(x, 0, z), 0.0, Vector3(1.5, 0.76, 0.75))
			_prop(plan, Props.office_chair(), Vector3(x, 0, z + 0.8), FROM_BACK)
			if number % 3 == 0:
				_loot(plan, "Laptop%d" % number, "take the laptop", Vector3(x, 0.84, z), Color(0.6, 0.6, 0.62), 2.0, 350, true)
			elif number % 3 == 1:
				_model(plan, "book_set", Vector3(x + 0.4, 0.94, z), 0.0, MODEL_SCALE, false)
			number += 1
		z += 2.3
	_model(plan, "cabinet_medium_decorated", Vector3(0, 0, depth - 0.4), FROM_BACK)
	_loot(plan, "PettyCash", "take the petty cash", Vector3(0.9, 0.2, depth - 0.4), CASH, 2.0, 200, false)
	_prop(plan, Props.plant(1.3), Vector3(half - 0.4, 0, depth - 0.4))
	_person(plan, "Clerk", [Vector3(0, 0, 2.0), Vector3(0, 0, depth - 1.4)], 9.0, STAFF_COLORS[plan.occupant], true)


func _lobby(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Reception", Vector3(half - 1.3, 0.55, depth * 0.45), Vector3(0.6, 1.1, 2.4), DARK_WOOD if plan.wealth >= 2 else WOOD)
	_model(plan, "couch", Vector3(-half + 0.6, 0, depth * 0.35), FROM_LEFT)
	_prop(plan, Props.plant(1.4), Vector3(-half + 0.4, 0, 0.5))
	if plan.wealth >= 2:
		_model(plan, _pick(plan, RUGS), Vector3(0, 0, depth * 0.35), FROM_LEFT, MODEL_SCALE * 1.2, false)
		_model(plan, "lamp_standing", Vector3(-half + 0.4, 0, depth * 0.35 + 1.5), 0.0, MODEL_SCALE, false)
	_box(plan, "Mailboxes", Vector3(-half + 0.12, 1.3, depth - 1.6), Vector3(0.2, 1.0, 2.0), STEEL, false)
	for side: float in [-0.9, 0.9]:
		_box(plan, "LiftDoor", Vector3(side, 1.1, depth - 0.03), Vector3(1.2, 2.2, 0.05), STEEL.darkened(0.15), false)
	_loot(plan, "Parcels", "take the parcels", Vector3(half - 1.3, 1.25, depth * 0.45 + 0.7), CARDBOARD, 2.0, 160, true)
	_loot(plan, "KeyCard", "pocket the desk float", Vector3(half - 1.3, 1.16, depth * 0.45 - 0.6), CASH, 1.5, 90, false)
	_person(plan, "Concierge", [Vector3(half - 0.45, 0, depth * 0.45)], 5.0, STAFF_COLORS[plan.occupant], false)


func _warehouse(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 2.0
	while z < depth - 0.8:
		for side: float in [-1.0, 1.0]:
			_crates(plan, Vector3(side * (half - 0.7), 0, z), 2 + plan.rng.randi() % 3)
		z += 2.0
	_model(plan, "table_small", Vector3(0.9, 0, 0.8), 0.0, Vector3(1.2, 0.76, 0.6))
	_loot(plan, "Manifest", "take the cash box", Vector3(0.9, 0.84, 0.8), CASH, 2.0, 150, false)
	_loot(plan, "Goods", "take a crate of electronics", Vector3(0, 0.35, depth - 0.8), CARDBOARD.lightened(0.15), 4.0, 500, true)
	_box(plan, "GoodsCrate", Vector3(0, 0.0, depth - 0.8), Vector3(0.9, 0.3, 0.9), CARDBOARD.darkened(0.2))
	_person(plan, "Storeman", [Vector3(0, 0, depth - 2.0), Vector3(0, 0, 2.0)], 12.0, STAFF_COLORS[plan.occupant], true)


func _clinic(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Reception", Vector3(half - 1.0, 0.5, 1.8), Vector3(1.6, 1.0, 0.6), WHITE)
	for index in 3:
		_model(plan, "chair_A", Vector3(-half + 0.4, 0, 1.2 + index * 0.7), FROM_LEFT, MODEL_SCALE, false)
	_box(plan, "Screen", Vector3(0, 1.0, depth * 0.55), Vector3(half * 1.2, 2.0, 0.06), Color(0.75, 0.85, 0.85))
	_model(plan, "bed_single_A", Vector3(-half + 0.65, 0, depth - 1.1), FROM_BACK)
	_box(plan, "Cabinet", Vector3(half - 0.35, 0.9, depth - 0.8), Vector3(0.5, 1.8, 1.2), WHITE.darkened(0.1))
	_loot(plan, "Medicine", "empty the medicine cabinet", Vector3(half - 0.75, 1.2, depth - 0.8), Color(0.9, 0.5, 0.2), 4.0, 380, true)
	_loot(plan, "Till", "take the day's fees", Vector3(half - 1.0, 1.08, 1.8), CASH, 2.5, 130, false)
	_person(plan, "Doctor", [Vector3(half - 1.0, 0, 2.6)], 5.0, STAFF_COLORS[plan.occupant], false)
	_person(plan, "Patient", [Vector3(-half + 1.2, 0, 1.9)], 5.0, _pick(plan, PLAIN_CLOTHES), true)


func _bank(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	# A bank always has a guard on the floor. The richer it is the more
	# there are, and the better they are armed.
	var wealth := int(plan.wealth)
	for index in maxi(wealth, 1):
		var z := 1.4 + index * 0.9
		var ends: Array[Vector3] = [Vector3(-half * 0.6, 0, z), Vector3(half * 0.6, 0, z)]
		if index % 2 == 1:
			ends.reverse()
		_guard(plan, ends, wealth >= 2)
	_box(plan, "Tellers", Vector3(0, 0.6, depth * 0.55), Vector3(half * 2 - 0.2, 1.2, 0.6), DARK_WOOD)
	_box(plan, "Glass", Vector3(0, 1.9, depth * 0.55), Vector3(half * 2 - 0.2, 1.4, 0.05), Color(0.6, 0.8, 0.85, 0.35), false)
	for side: float in [-1.0, 1.0]:
		_box(plan, "Rope", Vector3(side * 1.2, 0.5, depth * 0.3), Vector3(0.08, 1.0, 1.6), GOLD)
	if half > 3.0:
		_model(plan, "armchair", Vector3(-half + 0.6, 0, depth * 0.3), FROM_LEFT)
		_model(plan, "cactus_medium_A", Vector3(half - 0.45, 0, depth * 0.3), 0.0, MODEL_SCALE * 1.4, false)
	_box(plan, "Vault", Vector3(0, 1.1, depth - 0.3), Vector3(1.8, 2.2, 0.5), STEEL.darkened(0.3))
	_box(plan, "VaultWheel", Vector3(0, 1.2, depth - 0.6), Vector3(0.6, 0.6, 0.1), GOLD, false)
	_cameras(plan, Vector3(-half + 0.45, 0, depth - 0.45))
	_loot(plan, "Drawer", "empty a teller's drawer", Vector3(-half * 0.5, 1.26, depth * 0.55), CASH, 4.0, 2000, false, true)
	var vault := _loot(plan, "VaultCash", "crack the vault", Vector3(0.0, 1.2, depth - 0.75), GOLD, VAULT_TIME[wealth], 40000, false, true)
	if vault != null:
		vault.tool_tag = &"safe"
	if vault != null and wealth >= 2:
		# The rich ones are wired straight to the police.
		vault.completed.connect(func(player: Player) -> void:
			Heat.report_crime(&"store_robbery", vault.last_crime_id, player.global_position)
			get_tree().call_group(&"hud", &"warn", "The vault was wired to the police", 4.0))
	_person(plan, "Teller", [Vector3(half * 0.4, 0, depth * 0.55 + 0.9)], 5.0, STAFF_COLORS[plan.occupant], false)
	_person(plan, "Customer", [Vector3(0, 0, depth * 0.55 - 1.0), Vector3(0, 0, 1.2)], 10.0, _pick(plan, PLAIN_CLOTHES), true)


# --- Upstairs. Everything stands along the right and back walls, so the
# --- way from the top of the stair into the room stays clear.

## Over a shop: where the people who run it live.
func _home_above(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_model(plan, "bed_double_B", Vector3(half - 1.15, 0, depth - 1.1), FROM_BACK)
	_model(plan, "cabinet_small_decorated", Vector3(half - 2.75, 0, depth - 0.4), FROM_BACK)
	_model(plan, "armchair_pillows", Vector3(half - 0.6, 0, 2.6), FROM_RIGHT)
	_model(plan, _pick(plan, RUGS), Vector3(half - 1.9, 0, 2.6), FROM_RIGHT, MODEL_SCALE, false)
	_model(plan, "cabinet_medium_decorated", Vector3(half - 1.0, 0, 0.4), FROM_FRONT)
	_model(plan, "lamp_standing", Vector3(half - 0.35, 0, 1.4), 0.0, MODEL_SCALE, false)
	_model(plan, _pick(plan, PICTURES), Vector3(half * 0.3, 1.7, depth - 0.03), FROM_BACK, MODEL_SCALE, false)
	# The shop's real money is kept up here, not in the till.
	_loot(plan, "Savings", "take the family savings", Vector3(half - 2.75, 0.82, depth - 0.6), CASH, 3.0, 420, false)
	if plan.wealth >= 1:
		_loot(plan, "Heirloom", "take the jade bracelet", Vector3(half - 1.0, 0.82, 0.4), Color(0.3, 0.7, 0.5), 2.0, 380, true)


## Over a flat: the bedrooms.
func _bedrooms(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_model(plan, "bed_double_A", Vector3(half - 1.15, 0, depth - 1.1), FROM_BACK)
	_model(plan, "bed_single_A", Vector3(half - 1.1, 0, 0.65), FROM_RIGHT)
	_model(plan, "cabinet_small", Vector3(half - 2.75, 0, depth - 0.4), FROM_BACK)
	_box(plan, "Wardrobe", Vector3(half - 0.35, 1.0, depth * 0.5), Vector3(0.6, 2.0, 1.4), DARK_WOOD)
	_model(plan, _pick(plan, RUGS), Vector3(half - 2.0, 0, depth * 0.5), FROM_RIGHT, MODEL_SCALE, false)
	_model(plan, "pictureframe_standing_A", Vector3(half - 2.75, 0.7, depth - 0.4), FROM_BACK, MODEL_SCALE, false)
	_loot(plan, "Watch", "take the watch", Vector3(half - 2.55, 0.74, depth - 0.6), GOLD, 1.5, 260, true)
	_loot(plan, "Envelope", "take the envelope of cash", Vector3(half - 0.35, 2.08, depth * 0.5), CASH, 2.0, 180, false)


## Over an office, a clinic or a bank: where the boss sits and the books
## and the safe are kept.
func _back_office(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_model(plan, "table_small", Vector3(half - 1.6, 0, depth - 1.7), 0.0, Vector3(1.8, 0.76, 0.85))
	_prop(plan, Props.office_chair(BLACK_SEAT), Vector3(half - 1.6, 0, depth - 0.8), FROM_BACK)
	_model(plan, "chair_B", Vector3(half - 1.6, 0, depth - 2.7), FROM_FRONT, MODEL_SCALE, false)
	_model(plan, "cabinet_medium_decorated", Vector3(half - 0.4, 0, 2.2), FROM_RIGHT)
	_model(plan, "couch", Vector3(half - 1.4, 0, 0.6), FROM_FRONT)
	_model(plan, _pick(plan, PICTURES), Vector3(half - 1.6, 1.8, depth - 0.03), FROM_BACK, MODEL_SCALE, false)
	_box(plan, "Safe", Vector3(half - 0.5, 0.5, depth - 0.5), Vector3(0.8, 1.0, 0.8), Color(0.2, 0.22, 0.2))
	_safe(plan, "crack the office safe", Vector3(half - 0.5, 1.05, depth - 0.5), 8.0, 3000)
	_code_note(plan, Vector3(half - 2.2, 0.77, depth - 1.7))
	if int(plan.wealth) >= 3:
		_guard(plan, [Vector3(half * 0.2, 0, depth - 3.2), Vector3(half * 0.2, 0, 1.6)], true)
	_loot(plan, "Laptop", "take the boss's laptop", Vector3(half - 1.6, 0.84, depth - 1.7), Color(0.6, 0.6, 0.62), 2.0, 400, true)


## Over a warehouse, a pawn shop or a net cafe: the stock nobody is meant
## to see.
func _stock_room(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 0.8
	while z < depth - 0.6:
		_crates(plan, Vector3(half - 0.7, 0, z), 2 + plan.rng.randi() % 3)
		z += 1.6
	_crates(plan, Vector3(half - 2.2, 0, depth - 0.7), 2)
	_model(plan, "table_small", Vector3(half - 2.3, 0, 1.0), 0.0, Vector3(1.2, 0.76, 0.7))
	_loot(plan, "Ledger", "take the cash from the ledger", Vector3(half - 2.3, 0.84, 1.0), CASH, 2.0, 220, false)
	_loot(plan, "Stock", "take the boxed phones", Vector3(half - 2.2, 0.2, depth - 1.7), CARDBOARD.lightened(0.15), 4.0, 650, true)


# --- Side rooms, through the partition of a wide room. The doorway is at
# --- the front of the left wall, so that corner stays clear.

## Behind a shop: the stock, and where the staff sit down.
func _store_room(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 0.8
	while z < depth - 0.6:
		_crates(plan, Vector3(half - 0.6, 0, z), 1 + plan.rng.randi() % 3)
		z += 1.5
	_crates(plan, Vector3(-half + 0.6, 0, depth - 0.7), 2)
	_prop(plan, Props.plastic_chair(Props.CREAM), Vector3(-half + 0.5, 0, 3.2), FROM_LEFT)
	_prop(plan, Props.water_can(), Vector3(-half + 0.4, 0, 4.0))
	_prop(plan, Props.boombox(), Vector3(-half + 0.6, 0, depth - 1.6), FROM_LEFT)
	_loot(plan, "Stock", "take a box of stock", Vector3(half - 1.4, 0.1, depth - 0.6), CARDBOARD.lightened(0.15), 3.0, 240, true)


## Beside a flat's main room: the kitchen.
func _kitchen(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Worktop", Vector3(half - 0.3, 0.45, depth / 2 + 0.4), Vector3(0.6, 0.9, depth - 1.6), WHITE.darkened(0.1))
	_box(plan, "Hob", Vector3(half - 0.3, 0.92, depth / 2), Vector3(0.5, 0.04, 0.7), Color(0.12, 0.12, 0.13), false)
	_box(plan, "Fridge", Vector3(half - 0.35, 0.9, 0.5), Vector3(0.65, 1.8, 0.7), WHITE)
	_prop(plan, Props.kettle(), Vector3(half - 0.3, 0.9, depth / 2 + 1.0))
	_prop(plan, Props.tea_cup(), Vector3(half - 0.3, 0.9, depth / 2 + 1.5))
	_table(plan, Vector3(-half + 1.0, 0, depth - 1.3), 2, "chair_stool_wood")
	_prop(plan, Props.water_can(), Vector3(-half + 0.3, 0, depth - 0.3))
	_loot(plan, "Housekeeping", "take the housekeeping money", Vector3(half - 0.35, 1.84, 0.5), CASH, 1.5, 70, false)


## Beside an office or a waiting room: where the meetings happen.
func _meeting_room(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := depth / 2 + 0.5
	_model(plan, "table_medium_long", Vector3(0, 0, z), FROM_LEFT, Vector3(0.8, 0.74, 0.5))
	for side: float in [-1.0, 1.0]:
		for along: float in [-0.7, 0.7]:
			_prop(plan, Props.office_chair(), Vector3(side * 0.85, 0, z + along), FROM_LEFT if side > 0 else FROM_RIGHT)
	_prop(plan, Props.plant(1.3), Vector3(half - 0.35, 0, 0.4))
	_model(plan, _pick(plan, PICTURES), Vector3(0, 1.7, depth - 0.03), FROM_BACK, MODEL_SCALE, false)
	_prop(plan, Props.tea_cup(), Vector3(0, 0.75, z - 0.4))
	_loot(plan, "Projector", "take the projector", Vector3(0, 0.8, z + 0.5), Color(0.85, 0.85, 0.88), 2.0, 260, true)


# --- One small scene per room that says something about who is here. ---

func _scene(plan: Dictionary) -> void:
	var half: float = plan.half
	var corner := Vector3(half - 0.5, 0, 0.5)
	match plan.rng.randi() % 6:
		0:  # A shrine by the door, with offerings.
			_box(plan, "Shrine", corner + Vector3(0, 0.35, 0), Vector3(0.5, 0.7, 0.4), RED)
			_box(plan, "Offering", corner + Vector3(0, 0.76, 0), Vector3(0.2, 0.1, 0.2), Color(0.95, 0.6, 0.1), false)
		1:  # Someone left in a hurry: an open case, clothes half in it.
			_box(plan, "Suitcase", corner + Vector3(0, 0.12, 0.2), Vector3(0.7, 0.24, 0.45), Color(0.25, 0.2, 0.3))
			_box(plan, "Clothes", corner + Vector3(-0.2, 0.28, 0.25), Vector3(0.4, 0.1, 0.3), FABRIC.lightened(0.2), false)
		2:  # Money hidden where a tidy thief would not look.
			_box(plan, "LooseBoard", corner + Vector3(0, 0.02, 0), Vector3(0.5, 0.04, 0.5), WOOD.darkened(0.3), false)
			_loot(plan, "Stash", "lift the loose board", corner + Vector3(0, 0.08, 0), CASH, 3.0, 260, false)
		3:  # Boxes packed and stacked: moving out, or being moved on.
			_crates(plan, corner, 3)
		4:  # Last night's dinner still on a stool by the door.
			_box(plan, "Stool", corner + Vector3(0, 0.22, 0), Vector3(0.35, 0.44, 0.35), WOOD)
			_box(plan, "Bowl", corner + Vector3(0, 0.48, 0), Vector3(0.2, 0.08, 0.2), WHITE, false)
		5:  # A caged songbird, the old Chongqing way.
			_box(plan, "Cage", corner + Vector3(0, 1.9, 0), Vector3(0.35, 0.45, 0.35), GOLD.darkened(0.2), false)
			_box(plan, "Bird", corner + Vector3(0, 1.85, 0), Vector3(0.1, 0.1, 0.14), Color(0.9, 0.8, 0.2), false)


## The place along the walls with the most room round it, or INF if every
## one of them is taken. The doorway is kept clear.
func _bare_spot(plan: Dictionary) -> Vector3:
	var x: float = plan.half - 0.45
	var z: float = plan.depth - 0.4
	var best := Vector3.INF
	var most := GEAR_ROOM
	for spot: Vector3 in [Vector3(-x, 0, 0.5), Vector3(x, 0, 0.5), Vector3(-x, 0, z / 2), Vector3(x, 0, z / 2),
			Vector3(-x, 0, z), Vector3(x, 0, z), Vector3(0, 0, z)]:
		var space := INF
		for thing in (plan.room as Node3D).get_children():
			if thing is Node3D and thing != plan.people:
				space = minf(space, Vector2(thing.position.x - spot.x, thing.position.z - spot.z).length())
		if space > most:
			most = space
			best = spot
	return best


## Something the player can use, left lying about, in some rooms. What it
## is depends on who the place belongs to.
func _gear(plan: Dictionary, front: Dictionary) -> void:
	var chance := RandomNumberGenerator.new()
	chance.seed = hash(front.id) + 7
	var key := "%s/Gear" % plan.id
	if chance.randf() > GEAR_CHANCE or _taken.has(key):
		return
	var at := _bare_spot(plan)
	if at == Vector3.INF:
		return
	var id := Catalogue.pick(&"gangster" if _is_den(front) else GEAR_OF[front.occupant])
	_box(plan, "GearBox", at + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.45), CARDBOARD)
	var item := Arms.model(id) if Arms.is_known(id) else Arms.parcel()
	item.position = at + Vector3(0, 0.67, 0)
	item.rotation = Vector3(0, PI / 2, PI / 2) if Loadout.ITEMS[id]["kind"] in ["melee", "side_arm", "heavy"] else Vector3.ZERO
	plan.room.add_child(item)
	var take := Interactable.create("take the %s" % (Loadout.ITEMS[id]["name"] as String).to_lower(), 0.6,
		&"store_robbery" if plan.shop else &"burglary", true, 0.9)
	take.position = item.position
	take.completed.connect(func(_player: Player) -> void:
		_taken[key] = true
		item.visible = false
		get_tree().call_group(&"hud", &"say", Loadout.find(id)))
	plan.room.add_child(take)


## The clutter of someone who does not tidy up.
func _mess(plan: Dictionary) -> void:
	var rng: RandomNumberGenerator = plan.rng
	for index in 5 + rng.randi() % 5:
		var at := Vector3(rng.randf_range(-plan.half + 0.3, plan.half - 0.3), 0.04, rng.randf_range(0.4, plan.depth - 0.4))
		var litter := _box(plan, "Litter%d" % index, at, Vector3(rng.randf_range(0.12, 0.4), 0.08, rng.randf_range(0.12, 0.3)),
			[CARDBOARD, WHITE.darkened(0.2), RED.darkened(0.3), FABRIC][rng.randi() % 4], false)
		litter.rotation.y = rng.randf() * TAU


# --- Furniture and people. ---

func _box(plan: Dictionary, box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	return Greybox.box(plan.room, box_name, centre, size, color, solid)


func _pick(plan: Dictionary, from: Array) -> Variant:
	return from[plan.rng.randi() % from.size()]


## A furniture model standing at `at`, turned by `yaw` (see FROM_BACK and
## the rest). Solid ones are in the way; chairs, rugs and ornaments are not.
func _model(plan: Dictionary, model: String, at: Vector3, yaw := 0.0, size := MODEL_SCALE, solid := true) -> Node3D:
	var path := FURNITURE % model
	var made: Node3D = (load(path) as PackedScene).instantiate()
	made.scale = size
	var holder := made
	if solid:
		var bounds := Models.bounds(path)
		var shape := BoxShape3D.new()
		shape.size = bounds.size * size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		collision.position = bounds.get_center() * size
		holder = StaticBody3D.new()
		holder.add_child(collision)
		holder.add_child(made)
	holder.name = model
	holder.position = at
	holder.rotation.y = yaw
	plan.room.add_child(holder, true)
	return holder


## One of the hand-built Props, standing at `at`.
func _prop(plan: Dictionary, prop: Node3D, at: Vector3, yaw := 0.0) -> void:
	prop.position = at
	prop.rotation.y = yaw
	plan.room.add_child(prop, true)


## A table with seats drawn up to it, and a cloth on it if given a colour.
func _table(plan: Dictionary, at: Vector3, seats: int, seat := "chair_stool_wood", cloth := Color.TRANSPARENT) -> void:
	_model(plan, "table_small", at, 0.0, Vector3(0.9, 0.74, 0.9))
	if cloth.a > 0.0:
		_box(plan, "Cloth", at + Vector3(0, 0.75, 0), Vector3(0.82, 0.02, 0.82), cloth, false)
	var around := [Vector3(-0.78, 0, 0), Vector3(0, 0, -0.78), Vector3(0.78, 0, 0), Vector3(0, 0, 0.78)]
	var stool := seat.begins_with("chair_stool")
	for index in seats:
		var offset: Vector3 = around[index]
		var turn := atan2(-offset.x, -offset.z)
		if seat == "plastic":
			_prop(plan, Props.plastic_chair(Props.RED if plan.id.z % 2 == 0 else Props.CREAM), at + offset, turn)
		else:
			_model(plan, seat, at + offset, turn, STOOL_SCALE if stool else MODEL_SCALE, false)


## Pictures on the front wall, either side of the door.
func _pictures(plan: Dictionary) -> void:
	var half: float = plan.half
	if half < 2.2:
		return
	for side: float in [-1.0, 1.0]:
		if plan.rng.randf() < 0.7:
			_model(plan, _pick(plan, PICTURES), Vector3(side * (half + 0.8) / 2, 1.7, 0.03), FROM_FRONT, MODEL_SCALE, false)


## Someone who belongs in the room. They walk between `spots`, given in
## the room's own space, pausing `wait` seconds at each; with one spot
## they stay put. Staff stand their ground, and so see everything.
func _person(plan: Dictionary, person_name: String, spots: Array, wait: float, clothes: Color, flees: bool) -> void:
	var person: Civilian = CIVILIAN_SCENE.instantiate()
	person.name = person_name
	person.flees = flees
	# Whoever stands their ground here works here. Most do as a robber
	# says, some have a panic button, and a few keep a gun; the richer the
	# place, the likelier the last two.
	person.is_staff = not flees
	var rng: RandomNumberGenerator = plan.rng
	var roll := rng.randf() - float(plan.wealth) * 0.1
	person.nerve = Civilian.Nerve.ARMED if roll < 0.15 else (Civilian.Nerve.BUTTON if roll < 0.5 else Civilian.Nerve.COMPLIES)
	if person.is_staff and plan.shop:
		_fill_till(plan, person)
	person.wait_time = wait
	person.body_color = clothes
	var room: Node3D = plan.room
	plan.people.add_child(person, true)
	person.global_position = room.to_global(spots[0] + Vector3(0, 0.05, 0))
	# Staff face the door; everyone else whichever way they happen to.
	var out: Vector3 = plan.out
	person.rotation.y = plan.rng.randf() * TAU if flees else atan2(-out.x, -out.z)
	for spot: Vector3 in spots:
		person.waypoints.append(room.to_global(spot))


## What whoever is behind the counter hands over to a robber, once.
func _fill_till(plan: Dictionary, person: Civilian) -> void:
	var key := "%s/till" % plan.id
	if _taken.has(key):
		return
	var worth := int(HOLD_UP_CASH * plan.worth)
	person.hand_over = func() -> void:
		# Someone else behind the same counter may have got there first.
		if _taken.has(key):
			return
		_taken[key] = true
		Wallet.add_cash(worth)
		if _safes.has(plan.id) and not _codes.has(plan.id):
			_learn_code(plan.id)
			get_tree().call_group(&"hud", &"say", "They told you the code to the safe as well")


## A security guard who walks between `spots`, given in the room's own
## space. Does nothing where there are no police to hire one from.
func _guard(plan: Dictionary, spots: Array, armed := false) -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch == null:
		return
	var room: Node3D = plan.room
	var guard := dispatch.make_officer(Vector3.ZERO)
	guard.name = "Guard"
	plan.people.add_child(guard, true)
	guard.global_position = room.to_global(spots[0] + Vector3(0, 0.05, 0))
	guard.make_guard(armed)
	for spot: Vector3 in spots:
		guard.waypoints.append(room.to_global(spot))


## A camera over the front door watching the counter, and the recorder it
## feeds on a cabinet at `at`, on the staff's side.
func _cameras(plan: Dictionary, at: Vector3) -> void:
	_box(plan, "Cabinet", at + Vector3(0, 0.5, 0), Vector3(0.6, 1.0, 0.5), STEEL.darkened(0.2))
	var cctv := Cctv.create()
	_prop(plan, cctv, at + Vector3(0, 1.0, 0))
	var camera := SecurityCamera.create(Vector3.ZERO, PI - 0.45, PI + 0.45)
	_prop(plan, camera, Vector3(0, 2.6, 0.3))
	cctv.connect_camera(camera)


func _shelf(plan: Dictionary, at: Vector3, stock: Array, against_wall: bool) -> void:
	var size := Vector3(0.4, 1.8, 1.3) if against_wall else Vector3(1.6, 1.4, 0.5)
	_box(plan, "Shelf", at + Vector3(0, size.y / 2, 0), size, STEEL.lightened(0.1))
	var rng: RandomNumberGenerator = plan.rng
	for level in 3:
		var goods := Vector3(size.x + 0.04, 0.22, size.z * 0.85)
		_box(plan, "Stock", at + Vector3(0, 0.45 + level * 0.5, 0), goods, stock[rng.randi() % stock.size()], false)


func _crates(plan: Dictionary, at: Vector3, count: int) -> void:
	var rng: RandomNumberGenerator = plan.rng
	var height := 0.0
	for index in count:
		var size := rng.randf_range(0.5, 0.75)
		var crate := _box(plan, "Crate", at + Vector3(rng.randf_range(-0.08, 0.08), height + size / 2, rng.randf_range(-0.08, 0.08)),
			Vector3(size, size, size), CARDBOARD.darkened(rng.randf_range(0.0, 0.25)))
		crate.rotation.y = rng.randf_range(-0.3, 0.3)
		height += size


## A safe of cash. It can be cracked, which takes a while, or opened with
## its code: from a note left lying about, or from whoever works here.
func _safe(plan: Dictionary, prompt: String, at: Vector3, hold: float, value: int) -> void:
	var take := _loot(plan, "SafeCash", prompt, at, GOLD, hold, value, false)
	if take == null:
		return
	take.tool_tag = &"safe"
	_safes.get_or_add(plan.id, []).append(take)
	if _codes.has(plan.id):
		SafeCode.unlock(take)


## The code to the safe, on a scrap of paper.
func _code_note(plan: Dictionary, at: Vector3) -> void:
	if _codes.has(plan.id) or not _safes.has(plan.id):
		return
	var note := SafeCode.create()
	note.learned.connect(_learn_code.bind(plan.id))
	_prop(plan, note, at)


func _learn_code(id: Vector3i) -> void:
	_codes[id] = true
	for safe: Interactable in _safes.get(id, []):
		SafeCode.unlock(safe)


## Something worth taking. Cash goes straight in the pocket; goods take bag
## space and have to be fenced. Marked cash has to be fenced as well. Gives
## back what is used to take it, or null if it is already gone.
func _loot(plan: Dictionary, item_name: String, prompt: String, at: Vector3, color: Color, hold: float, value: int, goods: bool,
		is_marked := false) -> Interactable:
	var key := "%s/%s%s" % [plan.id, plan.floor, item_name]
	if _taken.has(key):
		return null
	var item := _box(plan, item_name, at, Vector3(0.3, 0.16, 0.24), color, false)
	var worth := int(value * plan.worth)
	var take := Interactable.create(prompt, hold, &"store_robbery" if plan.shop else &"burglary", true, 0.9)
	take.dynamic_prompt = func(_player: Player) -> String: return "%s ($%s)" % [take.prompt, UiTheme.grouped(worth)]
	if goods:
		take.usable_when = func(_player: Player) -> bool: return Wallet.has_room()
	take.completed.connect(func(_player: Player) -> void:
		if goods:
			Wallet.add_loot(worth)
		elif is_marked:
			Wallet.add_marked(worth)
		else:
			Wallet.add_cash(worth)
		_taken[key] = true
		item.visible = false)
	take.add_to_group(&"valuables")
	item.add_child(take)
	return take
