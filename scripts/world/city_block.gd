extends Node3D
## Builds the greybox city block for the first playable slice: one block of
## buildings split by two alleys, a ring road around it, and a wall of
## facades that closes the map. Everything is plain boxes so the layout can
## be tuned quickly; modular art replaces it later.
##
## Axes: +X is east, +Z is south. The block is centred on the origin.

const BLOCK_HALF := 30.0
const ROAD_WIDTH := 10.0
const OUTER_WALK_WIDTH := 4.0
const FACADE_DEPTH := 14.0
const KERB_HEIGHT := 0.06
const FACADE_SEED := 5

const COLOR_ASPHALT := Color(0.16, 0.16, 0.18)
const COLOR_SIDEWALK := Color(0.55, 0.55, 0.53)
## Turn that lines a straight road tile up with each pair of streets.
const ROAD_YAW_EAST_WEST := PI / 2
const ROAD_YAW_NORTH_SOUTH := 0.0
const COLOR_DUMPSTER := Color(0.15, 0.35, 0.2)
const COLOR_FENCE_COUNTER := Color(0.3, 0.22, 0.1)
const COLOR_DEALER_HATCH := Color(0.25, 0.12, 0.3)
const COLOR_SAFE_ZONE := Color(0.25, 0.7, 0.35)

const COLOR_CAR_DROP := Color(0.55, 0.25, 0.6)
## Parked cars: position, heading in radians (0 faces north), colour, and
## whether the owner is standing nearby with the key.
const PARKED_CARS: Array[Dictionary] = [
	{"at": Vector2(-10, 31.3), "yaw": -PI / 2, "color": Color(0.7, 0.15, 0.15), "owner": true},
	{"at": Vector2(14, 31.3), "yaw": -PI / 2, "color": Color(0.85, 0.85, 0.8), "owner": false},
	{"at": Vector2(-31.3, -6), "yaw": 0.0, "color": Color(0.15, 0.3, 0.6), "owner": true},
	{"at": Vector2(31.3, 14), "yaw": PI, "color": Color(0.2, 0.2, 0.22), "owner": false},
]
## Seconds between checks that replace cars that have been sold.
const CAR_REPLACE_TIME := 120.0
## Where stolen cars are sold: on the east road, outside the dealer.
const CAR_DROP := Rect2(30.4, -12.5, 4.2, 8)

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const PEDESTRIAN_COUNT := 4
## What the dealer pays for a captive delivered alive.
const CAPTIVE_PAYOUT := 1500
## Seconds between checks that replace pedestrians who have been killed.
const PEDESTRIAN_REPLACE_TIME := 30.0

var _hideout_spawn := Vector3.ZERO
var _parked: Array[Car] = []
var _car_owners: Array[Civilian] = []

## Buildings on the central block. `rect` is (x, z, width, depth) of the
## footprint's north-west corner. `sign_side` is the wall the sign hangs on.
const BUILDINGS: Array[Dictionary] = [
	{"name": "Store", "rect": Rect2(-27, 12, 15, 15), "height": 4.5,
		"color": Color(0.2, 0.6, 0.6), "sign": "CORNER STORE", "sign_side": "south", "group": "store"},
	{"name": "Hideout", "rect": Rect2(-27, -27, 12, 12), "height": 6.0,
		"color": Color(0.45, 0.3, 0.25), "sign": "HIDEOUT", "sign_side": "north", "group": "hideout"},
	{"name": "Fence", "rect": Rect2(15, -27, 12, 12), "height": 5.0,
		"color": Color(0.7, 0.55, 0.2), "sign": "PAWN SHOP", "sign_side": "north", "group": "fence"},
	{"name": "OfficeSouthWest", "rect": Rect2(-12, 2, 10, 25), "height": 14.0, "color": Color(0.5, 0.52, 0.58)},
	{"name": "HouseWest", "rect": Rect2(-27, 2, 15, 10), "height": 4.5,
		"color": Color(0.62, 0.45, 0.4), "group": "house", "door_side": "north"},
	{"name": "ApartmentsSouthEast", "rect": Rect2(2, 12, 25, 15), "height": 18.0, "color": Color(0.6, 0.58, 0.5)},
	{"name": "GarageEast", "rect": Rect2(2, 2, 25, 10), "height": 5.0, "color": Color(0.4, 0.4, 0.42)},
	{"name": "ApartmentsNorthWest", "rect": Rect2(-15, -27, 13, 25), "height": 12.0, "color": Color(0.55, 0.48, 0.42)},
	{"name": "HouseNorthWest", "rect": Rect2(-27, -15, 12, 13), "height": 4.5,
		"color": Color(0.5, 0.42, 0.5), "group": "house", "door_side": "south", "alarm": true},
	{"name": "OfficeNorthEast", "rect": Rect2(2, -27, 13, 25), "height": 20.0, "color": Color(0.42, 0.5, 0.58)},
	{"name": "WarehouseEast", "rect": Rect2(15, -15, 12, 13), "height": 7.0,
		"color": Color(0.5, 0.5, 0.45), "sign": "WAREHOUSE", "sign_side": "east", "group": "dealer"},
]

## Cover in the alleys: (x, z) of each dumpster.
const DUMPSTERS: Array[Vector2] = [
	Vector2(1.2, 18), Vector2(-1.2, 8), Vector2(1.2, -10), Vector2(-1.2, -21),
	Vector2(-20, 1.2), Vector2(-8, -1.2), Vector2(10, 1.2), Vector2(22, -1.2),
]

func _ready() -> void:
	_build_ground()
	_build_buildings()
	_build_dumpsters()
	_build_facades()
	_spawn_pedestrians()
	_bake_navigation()
	# Doors go on after the bake so the doorways stay walkable for police.
	for house: House in get_tree().get_nodes_in_group(&"houses"):
		house.lock()
	_spawn_police()
	_build_car_drop()
	for store: Store in get_tree().get_nodes_in_group(&"store"):
		store.hire_guard()
	_spawn_cars()


func _build_ground() -> void:
	var map_half := BLOCK_HALF + ROAD_WIDTH + OUTER_WALK_WIDTH + FACADE_DEPTH
	_add_box("Road", Vector3(0, -0.5, 0), Vector3(map_half * 2, 1, map_half * 2), COLOR_ASPHALT)
	_add_box("BlockSidewalk", Vector3(0, KERB_HEIGHT / 2, 0),
		Vector3(BLOCK_HALF * 2, KERB_HEIGHT, BLOCK_HALF * 2), COLOR_SIDEWALK)

	# Outer sidewalk ring, on the far side of the road.
	var inner := BLOCK_HALF + ROAD_WIDTH
	var mid := inner + OUTER_WALK_WIDTH / 2
	var length := (inner + OUTER_WALK_WIDTH) * 2
	for side: float in [-1.0, 1.0]:
		_add_box("OuterSidewalk", Vector3(0, KERB_HEIGHT / 2, side * mid),
			Vector3(length, KERB_HEIGHT, OUTER_WALK_WIDTH), COLOR_SIDEWALK)
		_add_box("OuterSidewalk", Vector3(side * mid, KERB_HEIGHT / 2, 0),
			Vector3(OUTER_WALK_WIDTH, KERB_HEIGHT, inner * 2), COLOR_SIDEWALK)

	_build_road()
	_build_street_furniture()


## Lays road tiles over the ring road. The asphalt box underneath still does
## the colliding.
func _build_road() -> void:
	var lane := BLOCK_HALF + ROAD_WIDTH / 2
	var tile := Vector3(ROAD_WIDTH, 0.02, ROAD_WIDTH)
	var tiles := int(BLOCK_HALF * 2 / ROAD_WIDTH)
	for side: float in [-1.0, 1.0]:
		for i in tiles:
			var along := -BLOCK_HALF + ROAD_WIDTH * (i + 0.5)
			var crossing := i == 0 or i == tiles - 1
			var model := "road_straight_crossing" if crossing else "road_straight"
			_add_model(model, Vector3(along, 0.011, side * lane), tile, ROAD_YAW_EAST_WEST)
			_add_model(model, Vector3(side * lane, 0.011, along), tile, ROAD_YAW_NORTH_SOUTH)
		for other: float in [-1.0, 1.0]:
			_add_model("road_junction", Vector3(side * lane, 0.011, other * lane), tile, 0.0)


## Street lights, hydrants, benches and bins along the pavements. They are
## for show only and nothing collides with them.
func _build_street_furniture() -> void:
	var kerb := BLOCK_HALF + ROAD_WIDTH + 0.6
	var wall := BLOCK_HALF + ROAD_WIDTH + OUTER_WALK_WIDTH - 0.7
	for side: float in [-1.0, 1.0]:
		var along := -BLOCK_HALF + 6.0
		var count := 0
		while along <= BLOCK_HALF:
			# Lamps lean out over the road from the far pavement.
			_add_model("streetlight", Vector3(along, KERB_HEIGHT + 2.6, side * kerb), Vector3(0.4, 5.2, 1.5),
				PI / 2 * side)
			_add_model("streetlight", Vector3(side * kerb, KERB_HEIGHT + 2.6, along), Vector3(1.5, 5.2, 0.4),
				PI if side > 0 else 0.0)
			if count % 2 == 0:
				_add_model("bench", Vector3(along + 4, KERB_HEIGHT + 0.25, side * wall), Vector3(1.8, 0.5, 0.7), 0.0)
				_add_model("firehydrant", Vector3(side * kerb, KERB_HEIGHT + 0.4, along + 5), Vector3(0.45, 0.8, 0.45), 0.0)
			else:
				_add_model("trash_A", Vector3(side * wall, KERB_HEIGHT + 0.12, along + 3), Vector3(0.7, 0.25, 0.7), 0.0)
				_add_model("bush", Vector3(along + 4, KERB_HEIGHT + 0.6, side * wall), Vector3(0.7, 1.2, 0.7), 0.0)
			along += 12.0
			count += 1


## Adds a city model stretched to `size` and centred on `centre`.
func _add_model(model: String, centre: Vector3, size: Vector3, yaw: float) -> Node3D:
	var node := Models.fitted(Models.CITY % model, size, yaw)
	node.position += centre
	add_child(node)
	return node


## The side of the central block a building at `centre` is nearest to.
func _street_side(centre: Vector2) -> String:
	if absf(centre.x) > absf(centre.y):
		return "east" if centre.x > 0 else "west"
	return "south" if centre.y > 0 else "north"


func _build_buildings() -> void:
	for building in BUILDINGS:
		var rect: Rect2 = building["rect"]
		var height: float = building["height"]
		var centre := rect.get_center()
		var body: Node3D
		if building.get("group") == "store":
			body = _build_store(centre, Vector3(rect.size.x, height, rect.size.y), building["color"])
		elif building.get("group") == "house":
			var house := House.new()
			house.name = building["name"]
			house.position = Vector3(centre.x, KERB_HEIGHT, centre.y)
			add_child(house)
			house.build(Vector3(rect.size.x, height, rect.size.y), building["color"], building["door_side"],
				building.get("alarm", false))
			body = house
		else:
			body = _add_box(building["name"], Vector3(centre.x, height / 2, centre.y),
				Vector3(rect.size.x, height, rect.size.y), building["color"])
			Models.dress_building(body, Vector3(rect.size.x, height, rect.size.y),
				building.get("sign_side", _street_side(centre)), BUILDINGS.find(building))
			if building.has("sign"):
				Greybox.sign(body, building["sign"], building["sign_side"], rect.size,
					minf(height / 2 - 0.9, 3.6 - height / 2))
		if building.has("group"):
			body.add_to_group(building["group"])
		match building.get("group"):
			"fence":
				_add_fence_counter(centre, rect.size)
			"hideout":
				_add_hideout_zone(centre, rect.size)
			"dealer":
				_add_dealer_hatch(centre, rect.size)


func _build_store(centre: Vector2, size: Vector3, color: Color) -> Store:
	var store := Store.new()
	store.name = "Store"
	store.position = Vector3(centre.x, KERB_HEIGHT, centre.y)
	add_child(store)
	store.build(size, color)
	return store


## A hatch on the pawn shop's north wall where loot is sold.
func _add_fence_counter(centre: Vector2, footprint: Vector2) -> void:
	var counter := _add_box("FenceCounter",
		Vector3(centre.x, KERB_HEIGHT + 0.6, centre.y - footprint.y / 2 - 0.3), Vector3(2.0, 1.2, 0.6), COLOR_FENCE_COUNTER)
	var sale := Interactable.create("sell your loot", 1.0, &"", false, 1.0)
	sale.completed.connect(func(_player: Player) -> void: Wallet.sell_loot())
	sale.add_to_group(&"fence_counter")
	counter.add_child(sale)


## A hatch on the warehouse's east wall where the black market dealer trades.
func _add_dealer_hatch(centre: Vector2, footprint: Vector2) -> void:
	var hatch := _add_box("DealerHatch",
		Vector3(centre.x + footprint.x / 2 + 0.3, KERB_HEIGHT + 0.6, centre.y), Vector3(0.6, 1.2, 2.0), COLOR_DEALER_HATCH)
	# The dealer buys captives as well as selling gear.
	var trade := Interactable.create("trade with the dealer", 0.5, &"", false, 1.0)
	trade.dynamic_prompt = func(player: Player) -> String:
		return "hand over the captive" if _has_captive(player) else trade.prompt
	trade.completed.connect(func(player: Player) -> void:
		if _has_captive(player):
			player.take_carried()
			Wallet.add_cash(CAPTIVE_PAYOUT)
		else:
			get_tree().call_group(&"shop_screen", &"open_shop"))
	trade.add_to_group(&"dealer_hatch")
	hatch.add_child(trade)


func _has_captive(player: Player) -> bool:
	return player.carried != null and player.carried.alive


## The strip of pavement outside the hideout's north wall counts as off the
## street until the hideout has an interior.
func _add_hideout_zone(centre: Vector2, footprint: Vector2) -> void:
	var depth := BLOCK_HALF + centre.y - footprint.y / 2
	var zone_centre := Vector3(centre.x, KERB_HEIGHT, centre.y - footprint.y / 2 - depth / 2)
	_add_box("HideoutPad", zone_centre + Vector3(0, 0.01, 0), Vector3(footprint.x, 0.02, depth), COLOR_SAFE_ZONE, false)
	var zone := SafeZone.create(Vector3(footprint.x, 3.0, depth))
	zone.name = "HideoutZone"
	zone.position = zone_centre + Vector3(0, 1.5, 0)
	zone.add_to_group(&"safe_zone")
	add_child(zone)
	_hideout_spawn = zone_centre


## Passers-by who walk laps of the block's pavement in both directions.
## Anyone killed is replaced a little later.
func _spawn_pedestrians() -> void:
	for index in PEDESTRIAN_COUNT:
		_spawn_pedestrian(index)
	var arrivals := Timer.new()
	arrivals.wait_time = PEDESTRIAN_REPLACE_TIME
	arrivals.autostart = true
	arrivals.timeout.connect(func() -> void:
		if get_tree().get_nodes_in_group(&"pedestrians").size() < PEDESTRIAN_COUNT:
			_spawn_pedestrian(randi() % PEDESTRIAN_COUNT))
	add_child(arrivals)


func _spawn_pedestrian(index: int) -> void:
	var lap := BLOCK_HALF - 1.5
	var route := PackedVector3Array([
		Vector3(-lap, KERB_HEIGHT, lap), Vector3(lap, KERB_HEIGHT, lap),
		Vector3(lap, KERB_HEIGHT, -lap), Vector3(-lap, KERB_HEIGHT, -lap),
	])
	if index % 2 == 1:
		route.reverse()
	var pedestrian: Civilian = CIVILIAN_SCENE.instantiate()
	pedestrian.name = "Pedestrian"
	# Start each one at a different corner, walking to the next.
	var start := index % route.size()
	pedestrian.waypoints = route.slice(start + 1) + route.slice(0, start + 1)
	pedestrian.position = route[start]
	pedestrian.add_to_group(&"pedestrians")
	add_child(pedestrian, true)


## A painted bay where the dealer takes stolen cars.
func _build_car_drop() -> void:
	var centre := CAR_DROP.get_center()
	_add_box("CarDropPaint", Vector3(centre.x, 0.01, centre.y),
		Vector3(CAR_DROP.size.x, 0.02, CAR_DROP.size.y), COLOR_CAR_DROP, false)
	var label := Label3D.new()
	label.text = "CAR DROP"
	label.font_size = 96
	label.position = Vector3(CAR_DROP.position.x - 0.3, 2.6, centre.y)
	label.rotation.y = PI / 2
	label.double_sided = true
	add_child(label)

	var drop := Area3D.new()
	drop.name = "CarDrop"
	drop.collision_layer = 0
	drop.collision_mask = Car.LAYER
	var shape := BoxShape3D.new()
	shape.size = Vector3(CAR_DROP.size.x, 2, CAR_DROP.size.y)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	drop.add_child(collision)
	drop.position = Vector3(centre.x, 1, centre.y)
	drop.add_to_group(&"car_drops")
	add_child(drop)


## Cars are parked after the navigation mesh is baked, so that the mesh has
## no holes where a car used to be.
func _spawn_cars() -> void:
	_parked.resize(PARKED_CARS.size())
	_car_owners.resize(PARKED_CARS.size())
	for index in PARKED_CARS.size():
		_park_car(index)
	var deliveries := Timer.new()
	deliveries.wait_time = CAR_REPLACE_TIME
	deliveries.autostart = true
	deliveries.timeout.connect(func() -> void:
		for index in PARKED_CARS.size():
			if not is_instance_valid(_parked[index]):
				_park_car(index))
	add_child(deliveries)


func _park_car(index: int) -> void:
	var spot: Dictionary = PARKED_CARS[index]
	var at: Vector2 = spot["at"]
	var car := Car.create(spot["color"], Heat.new_crime_id())
	car.model = Car.MODELS[index % Car.MODELS.size()]
	car.name = "Car"
	car.position = Vector3(at.x, 0, at.y)
	car.rotation.y = spot["yaw"]
	add_child(car, true)
	_parked[index] = car
	if spot["owner"] and is_instance_valid(_car_owners[index]):
		# The owner of the car that was taken has bought another.
		_car_owners[index].car_key = car.key_id
	elif spot["owner"]:
		# The owner waits on the pavement next to the car, key in pocket.
		var owner_civilian: Civilian = CIVILIAN_SCENE.instantiate()
		owner_civilian.name = "CarOwner"
		owner_civilian.car_key = car.key_id
		owner_civilian.body_color = (spot["color"] as Color).lightened(0.3)
		owner_civilian.wait_time = 10.0
		var kerb := Vector3(at.x, KERB_HEIGHT, at.y).move_toward(Vector3(0, KERB_HEIGHT, 0), 2.6)
		var along := Vector3(4, 0, 0) if absf(at.y) > absf(at.x) else Vector3(0, 0, 4)
		owner_civilian.position = kerb
		owner_civilian.waypoints = PackedVector3Array([kerb + along, kerb - along])
		add_child(owner_civilian, true)
		_car_owners[index] = owner_civilian


func _build_dumpsters() -> void:
	for spot in DUMPSTERS:
		# Long side runs along whichever alley the dumpster sits in.
		var in_north_south_alley := absf(spot.x) < absf(spot.y)
		var size := Vector3(1.2, 1.3, 2.0) if in_north_south_alley else Vector3(2.0, 1.3, 1.2)
		var dumpster := _add_box("Dumpster", Vector3(spot.x, KERB_HEIGHT + size.y / 2, spot.y), size, COLOR_DUMPSTER)
		(dumpster.get_child(1) as MeshInstance3D).visible = false
		dumpster.add_child(Models.fitted(Models.CITY % "dumpster", size, PI / 2 if in_north_south_alley else 0.0))
		# A dead body dropped in a dumpster is never found.
		var hide := Interactable.create("hide the body in the dumpster", 1.0, &"", false, 1.4)
		hide.usable_when = func(player: Player) -> bool:
			return player.carried != null and not player.carried.alive
		hide.completed.connect(func(player: Player) -> void: player.take_carried())
		hide.add_to_group(&"dumpsters")
		dumpster.add_child(hide)


## A closed ring of buildings around the map, so the player cannot walk off it.
func _build_facades() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = FACADE_SEED
	var inner := BLOCK_HALF + ROAD_WIDTH + OUTER_WALK_WIDTH
	var outer := inner + FACADE_DEPTH
	var mid := (inner + outer) / 2
	for side: float in [-1.0, 1.0]:
		# North and south rows span the full width; east and west fill between them.
		_build_facade_row(rng, -outer, outer, func(along: float, width: float, height: float) -> void:
			var size := Vector3(width, height, FACADE_DEPTH)
			var facade := _add_box("Facade", Vector3(along, height / 2, side * mid), size, _facade_color(rng))
			Models.dress_building(facade, size, "north" if side > 0 else "south", rng.randi()))
		_build_facade_row(rng, -inner, inner, func(along: float, width: float, height: float) -> void:
			var size := Vector3(FACADE_DEPTH, height, width)
			var facade := _add_box("Facade", Vector3(side * mid, height / 2, along), size, _facade_color(rng))
			Models.dress_building(facade, size, "west" if side > 0 else "east", rng.randi()))


func _build_facade_row(rng: RandomNumberGenerator, from: float, to: float, place: Callable) -> void:
	var cursor := from
	while cursor < to:
		var width := minf(rng.randf_range(10.0, 20.0), to - cursor)
		if to - cursor - width < 6.0:
			width = to - cursor
		place.call(cursor + width / 2, width, rng.randf_range(8.0, 26.0))
		cursor += width


func _facade_color(rng: RandomNumberGenerator) -> Color:
	return Color.from_hsv(rng.randf_range(0.05, 0.12), rng.randf_range(0.1, 0.3), rng.randf_range(0.4, 0.65))


## Builds the navigation mesh police use to path around the buildings, from
## every static collider in the block.
func _bake_navigation() -> void:
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navigation_mesh.geometry_collision_mask = 1  # World.
	navigation_mesh.cell_size = 0.25
	navigation_mesh.cell_height = 0.25
	navigation_mesh.agent_radius = 0.5
	navigation_mesh.agent_height = 1.75
	navigation_mesh.agent_max_climb = 0.25

	var source_geometry := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navigation_mesh, source_geometry, self)
	NavigationServer3D.bake_from_source_geometry_data(navigation_mesh, source_geometry)

	var region := NavigationRegion3D.new()
	region.name = "Navigation"
	region.navigation_mesh = navigation_mesh
	add_child(region)


func _spawn_police() -> void:
	var dispatch := PoliceDispatch.new()
	dispatch.name = "PoliceDispatch"
	# Patrols lap the pavement on the far side of the road, one each way.
	var lap := BLOCK_HALF + ROAD_WIDTH + OUTER_WALK_WIDTH / 2
	var beat := PackedVector3Array([
		Vector3(-lap, KERB_HEIGHT, lap), Vector3(lap, KERB_HEIGHT, lap),
		Vector3(lap, KERB_HEIGHT, -lap), Vector3(-lap, KERB_HEIGHT, -lap),
	])
	var reverse_beat := PackedVector3Array([beat[2], beat[1], beat[0], beat[3]])
	dispatch.patrol_routes = [beat, reverse_beat]
	# Reinforcements arrive from the corners of the ring road.
	var corner := BLOCK_HALF + ROAD_WIDTH / 2
	dispatch.spawn_points = PackedVector3Array([
		Vector3(-corner, 0, -corner), Vector3(corner, 0, -corner),
		Vector3(corner, 0, corner), Vector3(-corner, 0, corner),
	])
	dispatch.respawn_point = _hideout_spawn
	add_child(dispatch)


func _add_box(box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	return Greybox.box(self, box_name, centre, size, color, solid)
