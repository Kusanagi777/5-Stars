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

const SIGN_RANGE := 70.0
const FURNISH_RANGE := 45.0
const FORGET_RANGE := 110.0
const CHECK_EVERY := 0.4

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
## What an occupant's cash is worth by how well off they are.
const WEALTH_VALUE := [0.5, 1.0, 1.8, 3.0]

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
	var label := Label3D.new()
	label.text = place_name(front)
	var shop: bool = front.occupant in SHOPS
	label.font_size = 64 if shop else 40
	label.outline_size = 12
	label.pixel_size = 0.008
	label.modulate = Color(1.0, 0.9, 0.5) if shop else Color(0.9, 0.9, 0.9)
	add_child(label)
	label.global_position = front.door + front.out * 0.08 + Vector3.UP * minf(2.75, front.height - 0.3)
	label.rotation.y = atan2(front.out.x, front.out.z)
	return label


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
	var plan := {"room": room, "half": front.width / 2 - 0.1, "depth": front.depth - 0.1, "rng": rng, "id": front.id,
		"worth": WEALTH_VALUE[front.wealth], "wealth": front.wealth, "shop": front.occupant in SHOPS}

	match front.occupant:
		FLAT: _flat(plan)
		CORNER_SHOP: _shop(plan, [RED, GOLD, Color(0.2, 0.5, 0.7), WHITE], "empty the till", 120)
		PHARMACY: _shop(plan, [WHITE, Color(0.6, 0.85, 0.8), Color(0.9, 0.9, 0.95)], "empty the till", 160)
		NOODLE_SHOP: _eatery(plan, WOOD, 4, "empty the cash drawer", 90)
		TEAHOUSE: _eatery(plan, DARK_WOOD, 3, "empty the cash box", 110)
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
	if not front.tidy:
		_mess(plan)

	var light := OmniLight3D.new()
	light.light_color = LIGHTS.get(front.occupant, Color(1.0, 0.95, 0.85))
	light.light_energy = 2.6
	light.omni_range = maxf(front.width, front.depth) * 0.9
	light.position = Vector3(0, Buildings.ROOM_HEIGHT - 0.4, front.depth / 2)
	room.add_child(light)
	return room


# --- Rooms by occupant. ---

func _flat(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Bed", Vector3(-half + 1.0, 0.25, depth - 1.1), Vector3(1.9, 0.5, 2.1), FABRIC)
	_box(plan, "Pillow", Vector3(-half + 1.0, 0.56, depth - 0.4), Vector3(1.2, 0.14, 0.45), WHITE, false)
	_box(plan, "Wardrobe", Vector3(half - 0.35, 1.0, depth - 1.0), Vector3(0.6, 2.0, 1.6), DARK_WOOD)
	_box(plan, "Sofa", Vector3(half - 0.5, 0.35, 1.8), Vector3(0.9, 0.7, 2.0), FABRIC.darkened(0.2))
	_box(plan, "TvStand", Vector3(-half + 0.3, 0.3, 1.8), Vector3(0.45, 0.6, 1.4), WOOD)
	_box(plan, "Tv", Vector3(-half + 0.3, 0.95, 1.8), Vector3(0.08, 0.6, 1.0), Color(0.05, 0.05, 0.06), false)
	_table(plan, Vector3(0.6, 0, depth * 0.55), 2, WOOD)
	_loot(plan, "Savings", "take the savings tin", Vector3(half - 0.35, 2.08, depth - 1.0), CASH, 2.0, 140, false)
	if plan.wealth >= 2:
		_loot(plan, "Jewellery", "take the jewellery box", Vector3(-half + 1.9, 0.62, depth - 0.5), GOLD, 1.5, 320, true)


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
	_loot(plan, "Till", prompt, Vector3(0.4, 1.1, depth - 1.3), STEEL, 3.0, till, false)


func _eatery(plan: Dictionary, wood: Color, tables: int, prompt: String, till: int) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var placed := 0
	var z := 1.6
	while z < depth - 2.6 and placed < tables * 2:
		for side: float in [-1.0, 1.0]:
			_table(plan, Vector3(side * (half - 1.1), 0, z), 4, wood)
			placed += 1
		z += 2.2
	_box(plan, "Kitchen", Vector3(0, 0.5, depth - 1.5), Vector3(half * 2 - 0.4, 1.0, 0.6), STEEL)
	_box(plan, "Stove", Vector3(-half + 0.8, 0.5, depth - 0.45), Vector3(1.2, 1.0, 0.7), Color(0.2, 0.2, 0.22))
	_box(plan, "Pot", Vector3(-half + 0.8, 1.12, depth - 0.45), Vector3(0.5, 0.25, 0.5), STEEL.darkened(0.3), false)
	_box(plan, "Menu", Vector3(0, 2.3, depth - 0.02), Vector3(half * 1.2, 0.6, 0.04), RED, false)
	_loot(plan, "Till", prompt, Vector3(half - 0.8, 1.1, depth - 1.5), STEEL, 3.0, till, false)


func _mahjong(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 1.9
	var number := 0
	while z < depth - 1.4:
		for side: float in ([-1.0, 1.0] if half > 2.4 else [0.0]):
			var at := Vector3(side * (half - 1.3), 0, z)
			_table(plan, at, 4, GREEN_FELT)
			if number % 2 == 0:
				_loot(plan, "Pot%d" % number, "sweep up the stakes", at + Vector3(0, 0.82, 0), CASH, 1.0, 60, false)
			number += 1
		z += 2.4
	_box(plan, "TeaUrn", Vector3(half - 0.4, 0.5, 0.6), Vector3(0.5, 1.0, 0.5), STEEL)


func _pawn_shop(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	for side: float in [-1.0, 1.0]:
		_box(plan, "Case", Vector3(side * (half - 0.4), 0.5, depth * 0.4), Vector3(0.7, 1.0, depth * 0.45), Color(0.3, 0.35, 0.4))
	_loot(plan, "Watches", "clear out the watch case", Vector3(-half + 0.4, 1.08, depth * 0.4), GOLD, 4.0, 450, true)
	_loot(plan, "Phones", "clear out the phone case", Vector3(half - 0.4, 1.08, depth * 0.4), SCREEN, 4.0, 300, true)
	_box(plan, "Counter", Vector3(0, 0.55, depth - 1.6), Vector3(half * 2 - 0.2, 1.1, 0.5), DARK_WOOD)
	_box(plan, "Grille", Vector3(0, 1.9, depth - 1.6), Vector3(half * 2 - 0.2, 1.4, 0.06), STEEL.darkened(0.4), false)
	_box(plan, "Safe", Vector3(half - 0.5, 0.5, depth - 0.5), Vector3(0.8, 1.0, 0.8), Color(0.2, 0.22, 0.2))
	_loot(plan, "SafeCash", "crack the safe", Vector3(half - 0.5, 1.05, depth - 0.5), GOLD, 9.0, 1200, false)


func _net_cafe(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 1.6
	while z < depth - 1.0:
		for side: float in [-1.0, 1.0]:
			var x := side * (half - 0.45)
			_box(plan, "Desk", Vector3(x, 0.38, z), Vector3(0.7, 0.76, 1.1), Color(0.15, 0.15, 0.17))
			_box(plan, "Monitor", Vector3(x + side * 0.15, 1.0, z), Vector3(0.06, 0.4, 0.65), SCREEN, false)
			_box(plan, "Chair", Vector3(x - side * 0.75, 0.3, z), Vector3(0.5, 0.6, 0.5), Color(0.1, 0.1, 0.12))
		z += 1.5
	_box(plan, "Counter", Vector3(0, 0.5, 0.9 if half < 2.5 else depth - 0.5), Vector3(1.4, 1.0, 0.5), Color(0.15, 0.15, 0.17))
	_loot(plan, "Takings", "empty the takings jar", Vector3(0.3, 1.08, 0.9 if half < 2.5 else depth - 0.5), CASH, 2.5, 100, false)
	_loot(plan, "Laptop", "take a gaming laptop", Vector3(-half + 0.45, 0.84, depth - 1.0), Color(0.1, 0.1, 0.1), 2.0, 280, true)


func _workshop(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Bench", Vector3(-half + 0.45, 0.45, depth / 2), Vector3(0.8, 0.9, depth - 2.0), WOOD)
	_box(plan, "Vice", Vector3(-half + 0.45, 1.0, depth / 2 - 0.8), Vector3(0.25, 0.2, 0.3), STEEL, false)
	_box(plan, "Scooter", Vector3(0.4, 0.45, depth * 0.55), Vector3(0.5, 0.9, 1.6), RED)
	_crates(plan, Vector3(half - 0.6, 0, depth - 0.7), 3)
	_box(plan, "ToolBoard", Vector3(0, 1.6, depth - 0.03), Vector3(half * 1.3, 1.0, 0.05), DARK_WOOD, false)
	_loot(plan, "Tools", "take the power tools", Vector3(-half + 0.45, 1.02, depth / 2 + 0.6), Color(0.9, 0.6, 0.1), 2.5, 220, true)
	_loot(plan, "CashTin", "take the cash tin", Vector3(-half + 0.45, 1.0, 1.4), CASH, 2.0, 80, false)


func _office(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 2.0
	var number := 0
	while z < depth - 1.2:
		for side: float in [-1.0, 1.0]:
			var x := side * (half - 0.9)
			_box(plan, "Desk", Vector3(x, 0.38, z), Vector3(1.5, 0.76, 0.75), WOOD)
			_box(plan, "Chair", Vector3(x, 0.3, z + 0.75), Vector3(0.5, 0.6, 0.5), Color(0.1, 0.1, 0.12))
			if number % 3 == 0:
				_loot(plan, "Laptop%d" % number, "take the laptop", Vector3(x, 0.84, z), Color(0.6, 0.6, 0.62), 2.0, 350, true)
			number += 1
		z += 2.3
	_box(plan, "Cabinet", Vector3(0, 0.7, depth - 0.3), Vector3(1.8, 1.4, 0.5), STEEL)
	_loot(plan, "PettyCash", "take the petty cash", Vector3(0.5, 1.48, depth - 0.3), CASH, 2.0, 200, false)


func _lobby(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Reception", Vector3(half - 1.3, 0.55, depth * 0.45), Vector3(0.6, 1.1, 2.4), DARK_WOOD if plan.wealth >= 2 else WOOD)
	_box(plan, "Sofa", Vector3(-half + 0.5, 0.35, depth * 0.35), Vector3(0.9, 0.7, 2.2), FABRIC)
	_box(plan, "Plant", Vector3(-half + 0.4, 0.6, 0.5), Vector3(0.4, 1.2, 0.4), Color(0.2, 0.45, 0.25))
	_box(plan, "Mailboxes", Vector3(-half + 0.12, 1.3, depth - 1.6), Vector3(0.2, 1.0, 2.0), STEEL, false)
	for side: float in [-0.9, 0.9]:
		_box(plan, "LiftDoor", Vector3(side, 1.1, depth - 0.03), Vector3(1.2, 2.2, 0.05), STEEL.darkened(0.15), false)
	_loot(plan, "Parcels", "take the parcels", Vector3(half - 1.3, 1.25, depth * 0.45 + 0.7), CARDBOARD, 2.0, 160, true)
	_loot(plan, "KeyCard", "pocket the desk float", Vector3(half - 1.3, 1.16, depth * 0.45 - 0.6), CASH, 1.5, 90, false)


func _warehouse(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	var z := 2.0
	while z < depth - 0.8:
		for side: float in [-1.0, 1.0]:
			_crates(plan, Vector3(side * (half - 0.7), 0, z), 2 + plan.rng.randi() % 3)
		z += 2.0
	_box(plan, "Desk", Vector3(0.9, 0.38, 0.8), Vector3(1.2, 0.76, 0.6), STEEL)
	_loot(plan, "Manifest", "take the cash box", Vector3(0.9, 0.84, 0.8), CASH, 2.0, 150, false)
	_loot(plan, "Goods", "take a crate of electronics", Vector3(0, 0.35, depth - 0.8), CARDBOARD.lightened(0.15), 4.0, 500, true)
	_box(plan, "GoodsCrate", Vector3(0, 0.0, depth - 0.8), Vector3(0.9, 0.3, 0.9), CARDBOARD.darkened(0.2))


func _clinic(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Reception", Vector3(half - 1.0, 0.5, 1.8), Vector3(1.6, 1.0, 0.6), WHITE)
	for index in 3:
		_box(plan, "Seat%d" % index, Vector3(-half + 0.4, 0.25, 1.2 + index * 0.7), Vector3(0.5, 0.5, 0.55), Color(0.3, 0.55, 0.6))
	_box(plan, "Screen", Vector3(0, 1.0, depth * 0.55), Vector3(half * 1.2, 2.0, 0.06), Color(0.75, 0.85, 0.85))
	_box(plan, "ExamBed", Vector3(-half + 1.0, 0.4, depth - 1.0), Vector3(1.9, 0.8, 0.8), WHITE)
	_box(plan, "Cabinet", Vector3(half - 0.35, 0.9, depth - 0.8), Vector3(0.5, 1.8, 1.2), WHITE.darkened(0.1))
	_loot(plan, "Medicine", "empty the medicine cabinet", Vector3(half - 0.75, 1.2, depth - 0.8), Color(0.9, 0.5, 0.2), 4.0, 380, true)
	_loot(plan, "Till", "take the day's fees", Vector3(half - 1.0, 1.08, 1.8), CASH, 2.5, 130, false)


func _bank(plan: Dictionary) -> void:
	var half: float = plan.half
	var depth: float = plan.depth
	_box(plan, "Tellers", Vector3(0, 0.6, depth * 0.55), Vector3(half * 2 - 0.2, 1.2, 0.6), DARK_WOOD)
	_box(plan, "Glass", Vector3(0, 1.9, depth * 0.55), Vector3(half * 2 - 0.2, 1.4, 0.05), Color(0.6, 0.8, 0.85, 0.35), false)
	for side: float in [-1.0, 1.0]:
		_box(plan, "Rope", Vector3(side * 1.2, 0.5, depth * 0.3), Vector3(0.08, 1.0, 1.6), GOLD)
	_box(plan, "Vault", Vector3(0, 1.1, depth - 0.3), Vector3(1.8, 2.2, 0.5), STEEL.darkened(0.3))
	_box(plan, "VaultWheel", Vector3(0, 1.2, depth - 0.6), Vector3(0.6, 0.6, 0.1), GOLD, false)
	_loot(plan, "Drawer", "empty a teller's drawer", Vector3(-half * 0.5, 1.26, depth * 0.55), CASH, 4.0, 600, false)
	_loot(plan, "VaultCash", "crack the vault", Vector3(0.0, 1.2, depth - 0.75), GOLD, 14.0, 4000, false)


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


## The clutter of someone who does not tidy up.
func _mess(plan: Dictionary) -> void:
	var rng: RandomNumberGenerator = plan.rng
	for index in 5 + rng.randi() % 5:
		var at := Vector3(rng.randf_range(-plan.half + 0.3, plan.half - 0.3), 0.04, rng.randf_range(0.4, plan.depth - 0.4))
		var litter := _box(plan, "Litter%d" % index, at, Vector3(rng.randf_range(0.12, 0.4), 0.08, rng.randf_range(0.12, 0.3)),
			[CARDBOARD, WHITE.darkened(0.2), RED.darkened(0.3), FABRIC][rng.randi() % 4], false)
		litter.rotation.y = rng.randf() * TAU


# --- Furniture. ---

func _box(plan: Dictionary, box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	return Greybox.box(plan.room, box_name, centre, size, color, solid)


func _table(plan: Dictionary, at: Vector3, stools: int, top: Color) -> void:
	_box(plan, "Table", at + Vector3(0, 0.72, 0), Vector3(0.9, 0.06, 0.9), top)
	_box(plan, "TableLeg", at + Vector3(0, 0.35, 0), Vector3(0.12, 0.7, 0.12), DARK_WOOD)
	var seats := [Vector3(0.75, 0, 0), Vector3(-0.75, 0, 0), Vector3(0, 0, 0.75), Vector3(0, 0, -0.75)]
	for index in stools:
		_box(plan, "Stool", at + seats[index] + Vector3(0, 0.22, 0), Vector3(0.32, 0.44, 0.32), WOOD.lightened(0.1))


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


## Something worth taking. Cash goes straight in the pocket; goods take bag
## space and have to be fenced.
func _loot(plan: Dictionary, item_name: String, prompt: String, at: Vector3, color: Color, hold: float, value: int, goods: bool) -> void:
	var key := "%s/%s" % [plan.id, item_name]
	if _taken.has(key):
		return
	var item := _box(plan, item_name, at, Vector3(0.3, 0.16, 0.24), color, false)
	var worth := int(value * plan.worth)
	var take := Interactable.create(prompt, hold, &"store_robbery" if plan.shop else &"burglary", true, 0.9)
	if goods:
		take.usable_when = func(_player: Player) -> bool: return Wallet.has_room()
	take.completed.connect(func(_player: Player) -> void:
		if goods:
			Wallet.add_loot(worth)
		else:
			Wallet.add_cash(worth)
		_taken[key] = true
		item.visible = false)
	take.add_to_group(&"valuables")
	item.add_child(take)
