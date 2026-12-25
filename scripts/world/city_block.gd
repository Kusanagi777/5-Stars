extends Node3D
## Builds the greybox city block for the first playable slice: one block of
## buildings split by two alleys, a ring road around it, and a wall of
## facades that closes the map. Everything is plain boxes so the layout can
## be tuned quickly; modular art replaces it later.
##
## Axes: +X is east, +Z is south. The block is centred on the origin.

const BLOCK_HALF := Districts.BLOCK_HALF
## The outer edges of the outermost roads.
const MAP_MIN := Roads.FIRST - Roads.STREET_WIDTH / 2
const MAP_MAX := Roads.LAST + Roads.STREET_WIDTH / 2
const COLOR_MEDIAN := Color(0.62, 0.62, 0.6)
const ROAD_WIDTH := 10.0
const OUTER_WALK_WIDTH := 4.0
const FACADE_DEPTH := 14.0
const KERB_HEIGHT := 0.06

const COLOR_ASPHALT := Color(0.16, 0.16, 0.18)
const COLOR_SIDEWALK := Color(0.55, 0.55, 0.53)
## Keeps the kit's concrete from washing out to white in full sun.
const COLOR_PAVING := Color(0.68, 0.68, 0.66)
## Metres back from a junction that a crossing is painted.
const CROSSING_SETBACK := 2.6
const CROSSING_DEPTH := 3.2
## Turn that lines a straight road tile up with each pair of streets.
const ROAD_YAW_EAST_WEST := PI / 2
## How often an unattended parked car is an expensive one.
const LUXURY_CHANCE := 0.3
const ROAD_YAW_NORTH_SOUTH := 0.0
## Length of one road tile along the road.
const ROAD_TILE := 10.0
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
	# Maple Row.
	{"at": Vector2(18, 52.7), "yaw": PI / 2, "color": Color(0.3, 0.5, 0.3), "owner": true},
	{"at": Vector2(-31.3, 76), "yaw": 0.0, "color": Color(0.8, 0.8, 0.85), "owner": false},
	{"at": Vector2(-12, 115.3), "yaw": -PI / 2, "color": Color(0.6, 0.2, 0.2), "owner": true},
	# Industrial Estate.
	{"at": Vector2(78, -31.3), "yaw": -PI / 2, "color": Color(0.3, 0.3, 0.3), "owner": false},
	{"at": Vector2(115.3, 8), "yaw": PI, "color": Color(0.7, 0.6, 0.2), "owner": false},
	# The Slums.
	{"at": Vector2(72, 115.3), "yaw": -PI / 2, "color": Color(0.4, 0.3, 0.25), "owner": false},
	{"at": Vector2(115.3, 90), "yaw": PI, "color": Color(0.25, 0.3, 0.4), "owner": true},
]
## Seconds between checks that replace cars that have been sold.
const CAR_REPLACE_TIME := 120.0
## Where stolen cars are sold: on the east road, outside the dealer.
const CAR_DROP := Rect2(30.4, -12.5, 4.2, 8)

## Where cars are resprayed: on the east road, outside the garage.
const SPRAY_BAY := Rect2(30.4, 1.0, 4.2, 8)
## Cash machines, against the front walls of buildings: where, and the side
## they face. One in the main block of each district.
const ATMS: Array[Dictionary] = [
	{"at": Vector2(13.3, -27.0), "side": "north"},
	{"at": Vector2(92.0, -27.0), "side": "north"},
	{"at": Vector2(4.0, 111.0), "side": "south"},
	{"at": Vector2(80.0, 57.0), "side": "north"},
]

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const PEDESTRIAN_TEMPERAMENTS: Array[Civilian.Temperament] = [
	Civilian.Temperament.RUNNER, Civilian.Temperament.CALLER, Civilian.Temperament.RUNNER,
	Civilian.Temperament.FIGHTER, Civilian.Temperament.FREEZER,
]
## Seconds between checks that replace pedestrians who have been killed.
const PEDESTRIAN_REPLACE_TIME := 30.0

## The outline of every building here on the ground, for the map to draw.
var footprints: Array[Rect2] = []

## The buildings of every block that gets street dressing, by its middle.
var _dressed: Dictionary[Vector2, Array] = {}
var _parked: Array[Car] = []
var _car_owners: Array[Civilian] = []
var _pedestrians_spawned := 0
var _dispatch: PoliceDispatch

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
	{"name": "GarageEast", "rect": Rect2(2, 2, 25, 10), "height": 5.0, "color": Color(0.4, 0.4, 0.42),
		"ladder": "north", "billboard": "east"},
	{"name": "ApartmentsNorthWest", "rect": Rect2(-15, -27, 13, 25), "height": 12.0, "color": Color(0.55, 0.48, 0.42)},
	{"name": "HouseNorthWest", "rect": Rect2(-27, -15, 12, 13), "height": 4.5,
		"color": Color(0.5, 0.42, 0.5), "group": "house", "door_side": "south", "alarm": true},
	{"name": "OfficeNorthEast", "rect": Rect2(2, -27, 13, 25), "height": 12.0, "color": Color(0.42, 0.5, 0.58),
		"sign": "MERIDIAN TRUST", "sign_side": "north", "group": "office", "door_side": "north"},
	{"name": "WarehouseEast", "rect": Rect2(15, -15, 12, 13), "height": 7.0,
		"color": Color(0.5, 0.5, 0.45), "sign": "WAREHOUSE", "sign_side": "east", "group": "dealer"},
]

## The buildings of the other districts, measured the same way from the
## middle of their own block.
const INDUSTRIAL_BUILDINGS: Array[Dictionary] = [
	{"name": "Foundry", "rect": Rect2(-27, -27, 24, 22), "height": 11.0, "color": Color(0.4, 0.4, 0.42),
		"sign": "FOUNDRY", "sign_side": "north"},
	{"name": "ColdStore", "rect": Rect2(3, -27, 24, 22), "height": 9.0, "color": Color(0.45, 0.45, 0.5)},
	{"name": "Depot", "rect": Rect2(-27, 3, 18, 24), "height": 8.0, "color": Color(0.42, 0.4, 0.38),
		"sign": "DEPOT", "sign_side": "west"},
	{"name": "Works", "rect": Rect2(-3, 3, 30, 10), "height": 12.0, "color": Color(0.38, 0.4, 0.42),
		"ladder": "south", "mast": true},
	{"name": "Sheds", "rect": Rect2(-3, 19, 30, 8), "height": 5.0, "color": Color(0.45, 0.42, 0.4)},
]
const RESIDENTIAL_BUILDINGS: Array[Dictionary] = [
	{"name": "HouseMapleOne", "rect": Rect2(-27, -27, 14, 11), "height": 4.5,
		"color": Color(0.75, 0.62, 0.5), "group": "house", "door_side": "north", "alarm": true},
	{"name": "HouseMapleTwo", "rect": Rect2(-7, -27, 14, 11), "height": 4.5,
		"color": Color(0.6, 0.68, 0.72), "group": "house", "door_side": "north"},
	{"name": "HouseMapleThree", "rect": Rect2(13, -27, 14, 11), "height": 4.5,
		"color": Color(0.72, 0.7, 0.55), "group": "house", "door_side": "north", "alarm": true},
	{"name": "HouseMapleFour", "rect": Rect2(-27, 16, 14, 11), "height": 4.5,
		"color": Color(0.66, 0.55, 0.6), "group": "house", "door_side": "south"},
	{"name": "HouseMapleFive", "rect": Rect2(13, 16, 14, 11), "height": 4.5,
		"color": Color(0.58, 0.66, 0.56), "group": "house", "door_side": "south", "alarm": true},
	{"name": "MapleFlats", "rect": Rect2(-9, -8, 18, 16), "height": 9.0, "color": Color(0.7, 0.62, 0.55)},
	{"name": "MapleGarages", "rect": Rect2(-7, 18, 14, 9), "height": 4.0, "color": Color(0.55, 0.55, 0.55),
		"ladder": "north"},
]
## `style` is what a plain building is made of: a look from the wall kit, or
## "tin" for corrugated sheet. `wash` is the colour its walls have faded to.
const SLUM_BUILDINGS: Array[Dictionary] = [
	{"name": "HouseSlumOne", "rect": Rect2(-27, -27, 11, 10), "height": 4.0,
		"color": Color(0.45, 0.4, 0.36), "group": "house", "door_side": "north"},
	{"name": "HouseSlumTwo", "rect": Rect2(16, 17, 11, 10), "height": 4.0,
		"color": Color(0.42, 0.42, 0.38), "group": "house", "door_side": "south"},
	{"name": "TenementNorth", "rect": Rect2(-12, -27, 16, 12), "height": 9.0, "color": Color(0.45, 0.4, 0.35),
		"style": "brick", "wash": Color(1.0, 0.94, 0.88)},
	{"name": "TenementEast", "rect": Rect2(8, -27, 19, 12), "height": 7.0, "color": Color(0.4, 0.38, 0.35),
		"style": "stone", "wash": Color(0.95, 0.9, 0.8)},
	{"name": "Squat", "rect": Rect2(-27, -11, 12, 14), "height": 5.0, "color": Color(0.5, 0.4, 0.33),
		"ladder": "east", "billboard": "west", "style": "tin"},
	{"name": "Rowhouses", "rect": Rect2(-9, -9, 22, 10), "height": 6.0, "color": Color(0.44, 0.4, 0.37),
		"style": "brick", "wash": Color(0.86, 0.84, 0.8)},
	{"name": "Workshop", "rect": Rect2(17, -9, 10, 20), "height": 5.0, "color": Color(0.45, 0.46, 0.45),
		"style": "tin"},
	{"name": "TenementSouth", "rect": Rect2(-27, 9, 18, 18), "height": 10.0, "color": Color(0.42, 0.38, 0.34),
		"style": "stone", "wash": Color(0.84, 0.9, 0.86)},
	{"name": "Shacks", "rect": Rect2(-5, 7, 16, 20), "height": 4.0, "color": Color(0.55, 0.5, 0.44),
		"style": "tin"},
]
## The other blocks of the City Centre: towers round a pair of alleys.
const DOWNTOWN_BUILDINGS: Array[Dictionary] = [
	{"name": "TowerNorthWest", "rect": Rect2(-27, -27, 25, 25), "height": 22.0, "color": Color(0.5, 0.52, 0.58)},
	{"name": "TowerNorthEast", "rect": Rect2(2, -27, 25, 12), "height": 16.0, "color": Color(0.55, 0.5, 0.45)},
	{"name": "ShopsEast", "rect": Rect2(2, -13, 25, 11), "height": 6.0, "color": Color(0.6, 0.55, 0.45),
		"ladder": "south", "billboard": "east"},
	{"name": "TowerSouthWest", "rect": Rect2(-27, 2, 12, 25), "height": 14.0, "color": Color(0.45, 0.5, 0.55)},
	{"name": "FlatsSouth", "rect": Rect2(-13, 2, 11, 25), "height": 10.0, "color": Color(0.58, 0.52, 0.48)},
	{"name": "TowerSouthEast", "rect": Rect2(2, 2, 25, 25), "height": 26.0, "color": Color(0.42, 0.48, 0.56)},
]
## What each district's blocks are built from: `home` for its main block
## and `plan` for the other three, which are mirrored so no two match.
const DISTRICT_PLANS := {
	"City Centre": {"home": BUILDINGS, "plan": DOWNTOWN_BUILDINGS},
	"Industrial Estate": {"home": INDUSTRIAL_BUILDINGS, "plan": INDUSTRIAL_BUILDINGS},
	"Maple Row": {"home": RESIDENTIAL_BUILDINGS, "plan": RESIDENTIAL_BUILDINGS},
	"The Slums": {"home": SLUM_BUILDINGS, "plan": SLUM_BUILDINGS},
}
## Dumpsters in each district's blocks, measured from the middle of the
## block: (x, z), and 1 in the third place if the long side runs north-south.
const DISTRICT_DUMPSTERS := {
	"City Centre": [
		Vector3(1.2, 18, 1), Vector3(-1.2, 8, 1), Vector3(1.2, -10, 1), Vector3(-1.2, -21, 1),
		Vector3(-20, 1.2, 0), Vector3(-8, -1.2, 0), Vector3(10, 1.2, 0), Vector3(22, -1.2, 0),
	],
	"Industrial Estate": [Vector3(0, -3.5, 0), Vector3(-7, 10, 1), Vector3(12, 15.5, 0), Vector3(26, 16, 0)],
	"Maple Row": [Vector3(-11, 4, 1), Vector3(11, -4, 1)],
	"The Slums": [Vector3(-14, -7, 1), Vector3(14, -10.5, 0), Vector3(-7, 6, 1), Vector3(14, 18, 1)],
}
## Which way a thing on each wall faces, as a turn about the upright axis.
const SIDE_YAW := {"south": 0.0, "east": PI / 2, "north": PI, "west": -PI / 2}
## Billboards on tall posts beside the road: where, and the side they face.
const ROADSIDE_BILLBOARDS: Array[Dictionary] = [
	{"at": Vector2(9, 28.4), "side": "south"},
	{"at": Vector2(-9, 55.6), "side": "north"},
	{"at": Vector2(55.6, 9), "side": "west"},
	{"at": Vector2(55.6, 93), "side": "west"},
]
const ROADSIDE_BILLBOARD_HEIGHT := 6.0
## The tower whose roof is the penthouse, and where its lift opens.
const TOWER := "ApartmentsSouthEast"
const TOWER_LIFT := Vector3(20.0, KERB_HEIGHT, 28.2)
## The car drop of the Industrial Estate, on its east road.
const INDUSTRIAL_CAR_DROP := Rect2(114.4, 14.0, 4.2, 8)
## The middle of the gang's yard in the slums.
const GANG_YARD := Vector2(72.0, 88.5)
## The high-rise garage stands in place of one of the downtown towers.
const GARAGE_BLOCK := Vector2(0.0, -70.0)
const GARAGE_FOR := "TowerSouthEast"
## Districts whose streets are finished by hand rules: see StreetDressing.
const DRESSED_DISTRICTS: Array[String] = ["The Slums"]
const MIRRORED_SIDE := {"east": "west", "west": "east", "north": "south", "south": "north"}


## Which dumpster of each district's main block has a crate beside it, how
## far along from the middle of it, and how good what is in it is.
const ALLEY_CRATES := {"City Centre": 2, "Industrial Estate": 1, "Maple Row": 0, "The Slums": 2}
const ALLEY_CRATE_ASIDE := 1.9
const CRATE_TIERS := {"City Centre": 2, "Industrial Estate": 1, "Maple Row": 1, "The Slums": 0}


func _ready() -> void:
	add_to_group(&"city_block")
	WeaponCrate.town_count = 0
	_build_sky()
	_build_ground()
	_build_buildings()
	_build_homes()
	_build_trades()
	_build_dumpsters()
	_build_billboards()
	_build_atms()
	_spawn_pedestrians()
	_bake_navigation()
	# Doors go on after the bake so the doorways stay walkable for police.
	for house: House in get_tree().get_nodes_in_group(&"houses"):
		house.lock()
		house.hire_guard()
	for office: Office in get_tree().get_nodes_in_group(&"offices"):
		office.lock()
		office.hire_guards()
	_spawn_police()
	# After the bake too: poles and clutter are for the eye, and for the
	# player to bump into, not for the police to plan round.
	for origin: Vector2 in _dressed:
		var dressing := StreetDressing.new()
		dressing.name = "StreetDressing"
		add_child(dressing, true)
		dressing.dress(origin, _dressed[origin], _dressing_gaps(origin))
	_build_car_drop(CAR_DROP)
	_build_car_drop(INDUSTRIAL_CAR_DROP)
	_build_spray_bay()
	for store: Store in get_tree().get_nodes_in_group(&"store"):
		store.hire_guard()
	_spawn_cars()
	_build_gang_yard()
	# After the bake, so police paths stay a quick bake of the centre only.
	var terrain := Terrain.new()
	terrain.name = "Terrain"
	add_child(terrain)
	add_child(Interiors.new(terrain))
	var life := CityLife.new()
	life.name = "CityLife"
	add_child(life)
	add_child(StreetEvents.new())
	add_child(CrateKeeper.new())
	add_child(RoofWays.new(terrain))
	add_child(PublicOuting.new())
	add_child(MilitaryBase.new())
	# A script run from the command line starts where the scene puts it.
	if SaveGame.enabled:
		_start_at_home.call_deferred()


func _build_ground() -> void:
	var low := MAP_MIN - OUTER_WALK_WIDTH - FACADE_DEPTH
	var high := MAP_MAX + OUTER_WALK_WIDTH + FACADE_DEPTH
	var middle := (low + high) / 2
	var asphalt := Greybox.textured("T_Concrete_Asphalt_BaseColor", Color.WHITE, 6.0)
	var paving := Greybox.textured("T_Concrete_BaseColor", COLOR_PAVING, 3.0)
	Greybox.paint(_add_box("Road", Vector3(middle, -0.5, middle), Vector3(high - low, 1, high - low), COLOR_ASPHALT), asphalt)
	for origin in Districts.blocks():
		Greybox.paint(_add_box("BlockSidewalk", Vector3(origin.x, KERB_HEIGHT / 2, origin.y),
			Vector3(BLOCK_HALF * 2, KERB_HEIGHT, BLOCK_HALF * 2), COLOR_SIDEWALK), paving)

	# Outer sidewalk ring, on the far side of the outermost roads.
	var length := MAP_MAX - MAP_MIN
	for edge: float in [MAP_MIN - OUTER_WALK_WIDTH / 2, MAP_MAX + OUTER_WALK_WIDTH / 2]:
		Greybox.paint(_add_box("OuterSidewalk", Vector3(middle, KERB_HEIGHT / 2, edge),
			Vector3(length + OUTER_WALK_WIDTH * 2, KERB_HEIGHT, OUTER_WALK_WIDTH), COLOR_SIDEWALK), paving)
		Greybox.paint(_add_box("OuterSidewalk", Vector3(edge, KERB_HEIGHT / 2, middle),
			Vector3(OUTER_WALK_WIDTH, KERB_HEIGHT, length), COLOR_SIDEWALK), paving)

	_build_road()
	_build_street_furniture()
	_build_block_furniture()


## Lays road tiles over the street grid, stretched wide for the highways.
## The asphalt box underneath still does the colliding.
func _build_road() -> void:
	var tiles := int(BLOCK_HALF * 2 / ROAD_TILE)
	for line in Roads.LINES:
		var width := Roads.width(line)
		var model := "Street_4Lane_noSidewalk" if width > Roads.STREET_WIDTH else "Street_2Lane_noSidewalk"
		for block in Roads.BLOCKS:
			for i in tiles:
				var along := block - BLOCK_HALF + ROAD_TILE * (i + 0.5)
				# The kit's streets run east to west as made.
				_add_model(model, Vector3(along, 0.011, line), Vector3(ROAD_TILE, 0.02, width), 0.0, Models.DOWNTOWN)
				_add_model(model, Vector3(line, 0.011, along), Vector3(width, 0.02, ROAD_TILE), PI / 2, Models.DOWNTOWN)
			if width > Roads.STREET_WIDTH:
				_build_median(block, line)
			# A crossing at each end of the stretch, and a manhole part way along.
			for end: float in [-1.0, 1.0]:
				var stop := block + end * (BLOCK_HALF - CROSSING_SETBACK)
				_add_model("Decal_Crosswalk", Vector3(stop, 0.03, line), Vector3(CROSSING_DEPTH, 0.02, width - 1.0), 0.0, Models.DOWNTOWN)
				_add_model("Decal_Crosswalk", Vector3(line, 0.03, stop), Vector3(width - 1.0, 0.02, CROSSING_DEPTH), PI / 2, Models.DOWNTOWN)
			_add_model("Prop_ManholeCover", Vector3(block + 9.0, 0.03, line + width / 4), Vector3(0.93, 0.03, 0.93), 0.0, Models.DOWNTOWN)
			_add_model("Prop_ManholeCover", Vector3(line - width / 4, 0.03, block - 11.0), Vector3(0.93, 0.03, 0.93), 0.0, Models.DOWNTOWN)
		for cross in Roads.LINES:
			_add_model("Street_Asphalt_6x6", Vector3(line, 0.011, cross),
				Vector3(width, 0.02, Roads.width(cross)), 0.0, Models.DOWNTOWN)


## A raised strip with lamps down the middle of both highways, beside the
## block at `block` along them. It is low enough to walk and drive over.
func _build_median(block: float, line: float) -> void:
	var length := BLOCK_HALF * 2 - 8.0
	var paving := Greybox.textured("T_Concrete_BaseColor", COLOR_PAVING, 3.0)
	Greybox.paint(_add_box("Median", Vector3(block, KERB_HEIGHT / 2, line), Vector3(length, KERB_HEIGHT, 1.2), COLOR_MEDIAN), paving)
	Greybox.paint(_add_box("Median", Vector3(line, KERB_HEIGHT / 2, block), Vector3(1.2, KERB_HEIGHT, length), COLOR_MEDIAN), paving)
	for offset: float in [-18.0, 0.0, 18.0]:
		_add_model("streetlight", Vector3(block + offset, KERB_HEIGHT + 3.0, line), Vector3(0.4, 6.0, 1.7), PI / 2)
		_add_model("streetlight", Vector3(line, KERB_HEIGHT + 3.0, block + offset), Vector3(1.7, 6.0, 0.4), 0.0)


## Street lights, hydrants, benches and bins along the outer pavements.
## They are for show only and nothing collides with them.
func _build_street_furniture() -> void:
	for side: float in [-1.0, 1.0]:
		var edge := MAP_MIN if side < 0 else MAP_MAX
		var kerb := edge + side * 0.6
		var wall := edge + side * (OUTER_WALK_WIDTH - 0.7)
		var along := MAP_MIN + 10.0
		var count := 0
		while along <= MAP_MAX - 6.0:
			# Lamps lean out over the road from the far pavement.
			_add_model("streetlight", Vector3(along, KERB_HEIGHT + 2.6, kerb), Vector3(0.4, 5.2, 1.5),
				PI / 2 * side)
			_add_model("streetlight", Vector3(kerb, KERB_HEIGHT + 2.6, along), Vector3(1.5, 5.2, 0.4),
				PI if side > 0 else 0.0)
			if count % 2 == 0:
				_add_model("bench", Vector3(along + 4, KERB_HEIGHT + 0.25, wall), Vector3(1.8, 0.5, 0.7), 0.0)
				_add_model("firehydrant", Vector3(kerb, KERB_HEIGHT + 0.4, along + 5), Vector3(0.45, 0.8, 0.45), 0.0)
			else:
				_add_model("trash_A", Vector3(wall, KERB_HEIGHT + 0.12, along + 3), Vector3(0.7, 0.25, 0.7), 0.0)
				_add_model("bush", Vector3(along + 4, KERB_HEIGHT + 0.6, wall), Vector3(0.7, 1.2, 0.7), 0.0)
			along += 12.0
			count += 1


## Planters along the kerb of every block and bollards at its corners,
## from the Downtown kit. For show only, like the rest of the furniture.
func _build_block_furniture() -> void:
	var kerb := BLOCK_HALF - 1.1
	for origin in Districts.blocks():
		for side: float in [-1.0, 1.0]:
			for offset: float in [-15.0, 15.0]:
				_add_model("Prop_Planter_Single", Vector3(origin.x + offset, KERB_HEIGHT + 0.25, origin.y + side * kerb),
					Vector3(1.3, 0.5, 1.3), 0.0, Models.DOWNTOWN)
				_add_model("Prop_Planter_Single", Vector3(origin.x + side * kerb, KERB_HEIGHT + 0.25, origin.y + offset),
					Vector3(1.3, 0.5, 1.3), 0.0, Models.DOWNTOWN)
			for corner: float in [-1.0, 1.0]:
				for step: float in [0.0, 1.5]:
					var x := origin.x + side * (BLOCK_HALF - 0.4)
					var z := origin.y + corner * (BLOCK_HALF - 0.4)
					_add_model("Prop_Bollard", Vector3(x - side * step, KERB_HEIGHT + 0.45, z), Vector3(0.22, 0.9, 0.22), 0.0, Models.DOWNTOWN)
					if step > 0.0:
						_add_model("Prop_Bollard", Vector3(x, KERB_HEIGHT + 0.45, z - corner * step), Vector3(0.22, 0.9, 0.22), 0.0, Models.DOWNTOWN)


## Adds a city model stretched to `size` and centred on `centre`.
func _add_model(model: String, centre: Vector3, size: Vector3, yaw: float, kit := Models.CITY) -> Node3D:
	var node := Models.fitted(kit % model, size, yaw)
	node.position += centre
	add_child(node)
	return node


## The edge of its block a building at `centre` (measured from the middle
## of the block) is nearest to.
func _street_side(centre: Vector2) -> String:
	if absf(centre.x) > absf(centre.y):
		return "east" if centre.x > 0 else "west"
	return "south" if centre.y > 0 else "north"


func _build_buildings() -> void:
	for origin in Districts.blocks():
		var district := Districts.at(Vector3(origin.x, 0, origin.y))
		if district["name"] in DRESSED_DISTRICTS:
			_dressed[origin] = []
		var plans: Dictionary = DISTRICT_PLANS[district["name"]]
		var home: Vector2 = district["home"]
		if origin == home:
			for building: Dictionary in plans["home"]:
				_build_building(building, origin, district["tint"])
			continue
		# The other blocks are the district's plan, flipped so that each
		# one is different.
		var flip_x := not is_equal_approx(origin.x, home.x)
		var flip_z := not is_equal_approx(origin.y, home.y)
		for building: Dictionary in plans["plan"]:
			_build_building(_mirrored(building, flip_x, flip_z), origin, district["tint"])


## A copy of a building flipped east-west, north-south or both within its
## block, with a name of its own.
func _mirrored(building: Dictionary, flip_x: bool, flip_z: bool) -> Dictionary:
	var copy := building.duplicate()
	var rect: Rect2 = building["rect"]
	if flip_x:
		rect.position.x = -rect.position.x - rect.size.x
	if flip_z:
		rect.position.y = -rect.position.y - rect.size.y
	copy["rect"] = rect
	for key: String in ["sign_side", "door_side", "ladder", "billboard"]:
		if copy.has(key):
			var side: String = copy[key]
			var flips := flip_x if side == "east" or side == "west" else flip_z
			copy[key] = MIRRORED_SIDE[side] if flips else side
	copy["name"] = "%s%s%s" % [building["name"], "East" if flip_x else "", "South" if flip_z else ""]
	return copy


func _build_building(building: Dictionary, origin: Vector2, tint: Color) -> void:
	var rect: Rect2 = building["rect"]
	if _dressed.has(origin):
		_dressed[origin].append(building)
	var height: float = building["height"]
	var local_centre := rect.get_center()
	var centre := local_centre + origin
	footprints.append(Rect2(rect.position + origin, rect.size))
	var body: Node3D
	if origin == GARAGE_BLOCK and (building["name"] as String).begins_with(GARAGE_FOR):
		var garage := ParkingTower.new()
		garage.position = Vector3(centre.x, KERB_HEIGHT, centre.y)
		add_child(garage)
		garage.build()
		return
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
	elif building.get("group") == "office":
		var office := Office.new()
		office.name = building["name"]
		office.position = Vector3(centre.x, KERB_HEIGHT, centre.y)
		add_child(office)
		office.build(Vector3(rect.size.x, height, rect.size.y), building["color"], building["door_side"])
		Greybox.sign(office, building["sign"], building["sign_side"], rect.size, 3.6)
		body = office
	else:
		var size := Vector3(rect.size.x, height, rect.size.y)
		body = _add_box(building["name"], Vector3(centre.x, height / 2, centre.y), size, building["color"])
		if building.get("style") == "tin":
			Greybox.paint(body, StreetDressing.tin(building["color"]))
		else:
			Models.dress_building(body, size, building.get("sign_side", _street_side(local_centre)),
				int(absf(centre.x * 7 + centre.y * 13)), tint * building.get("wash", Color.WHITE), building.get("style", ""))
		_add_roof_access(body, size, building)
		if building.has("sign"):
			Greybox.sign(body, building["sign"], building["sign_side"], rect.size,
				minf(height / 2 - 0.9, 3.6 - height / 2))
	if building.has("group"):
		body.add_to_group(building["group"])
	match building.get("group"):
		"fence":
			_add_fence_counter(centre, rect.size)
		"dealer":
			_add_dealer_hatch(centre, rect.size)


## What makes a plain building's roof worth reaching: a ladder up one
## wall, and a billboard or a phone mast on top. `body` is the building's
## box, centred on its middle.
func _add_roof_access(body: Node3D, size: Vector3, building: Dictionary) -> void:
	var roof := size.y / 2
	if building.has("ladder"):
		var side: String = building["ladder"]
		var ladder := Ladder.create(size.y)
		ladder.rotation.y = SIDE_YAW[side]
		ladder.position = _wall_point(size, side, 0.0) - Vector3(0, roof, 0)
		body.add_child(ladder)
		_add_crate(body, Vector3(size.x * 0.28, roof, size.z * 0.22))
	if building.has("billboard"):
		var side: String = building["billboard"]
		var billboard := Billboard.create(int(absf(body.position.x + body.position.z)), 0.4)
		billboard.rotation.y = SIDE_YAW[side]
		billboard.position = _wall_point(size, side, -1.0) + Vector3(0, roof, 0)
		body.add_child(billboard)
	if building.get("mast", false):
		var mast := PhoneMast.new()
		mast.name = "PhoneMast"
		mast.position = Vector3(0, roof, 0)
		body.add_child(mast)


## The middle of one wall of a building of this size, measured from the
## middle of the building at ground level, moved `out` metres outwards.
func _wall_point(size: Vector3, side: String, out: float) -> Vector3:
	match side:
		"south":
			return Vector3(0, 0, size.z / 2 + out)
		"north":
			return Vector3(0, 0, -size.z / 2 - out)
		"east":
			return Vector3(size.x / 2 + out, 0, 0)
	return Vector3(-size.x / 2 - out, 0, 0)


func _build_billboards() -> void:
	for i in ROADSIDE_BILLBOARDS.size():
		var spot: Dictionary = ROADSIDE_BILLBOARDS[i]
		var at: Vector2 = spot["at"]
		var billboard := Billboard.create(i, ROADSIDE_BILLBOARD_HEIGHT)
		billboard.name = "RoadsideBillboard%d" % i
		billboard.position = Vector3(at.x, KERB_HEIGHT, at.y)
		billboard.rotation.y = SIDE_YAW[spot["side"]]
		add_child(billboard)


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
	sale.dynamic_prompt = func(_player: Player) -> String: return Wallet.fence_prompt()
	sale.completed.connect(func(player: Player) -> void: Wallet.sell_loot(player.global_position))
	sale.add_to_group(&"fence_counter")
	counter.add_child(sale)


## A hatch on the warehouse's east wall where the black market dealer trades.
func _add_dealer_hatch(centre: Vector2, footprint: Vector2) -> void:
	var hatch := _add_box("DealerHatch",
		Vector3(centre.x + footprint.x / 2 + 0.3, KERB_HEIGHT + 0.6, centre.y), Vector3(0.6, 1.2, 2.0), COLOR_DEALER_HATCH)
	# The dealer buys captives as well as selling gear.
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


## A home for each rank of the player's career, from a shack in the slums
## to the top of the tower. The ground outside its door counts as off the
## street once it is theirs.
func _build_homes() -> void:
	var grounds: Array[Vector2] = [Vector2(14, 3), Vector2(14, 3), Vector2(16, 4), Vector2(12, 3), Vector2(24, 14)]
	var doors: Array[Vector3] = [
		Vector3(0, 1, -1.2), Vector3(0, 1, -1.2), Vector3(0, 1, 1.7), Vector3(0, 1, 1.2), Vector3(7.7, 1, 0),
	]
	for index in Career.HOMES.size():
		var home := Home.create(index, grounds[index], doors[index], index < Career.KINGPIN)
		home.position = Career.HOMES[index]["spot"]
		add_child(home)
		if index < Career.KINGPIN:
			var out := signf(doors[index].z)
			Greybox.box(home, "Door", Vector3(0, 1.1, doors[index].z + out * 0.27), Vector3(1.3, 2.2, 0.06), Color(0.2, 0.3, 0.22), false)
	for building in BUILDINGS:
		if building["name"] == TOWER:
			var rect: Rect2 = building["rect"]
			var penthouse := Penthouse.new()
			penthouse.name = "Penthouse"
			penthouse.position = Vector3(rect.get_center().x, building["height"], rect.get_center().y)
			add_child(penthouse)
			penthouse.build(rect.size, TOWER_LIFT)


## The slums have a fence and a dealer of their own, and the industrial
## estate a dealer, so that a start can be made without crossing the city.
func _build_trades() -> void:
	_add_fence_counter(Vector2(101.5, 63.0), Vector2(19, 12))
	_add_dealer_hatch(Vector2(106, 85), Vector2(10, 20))
	_add_dealer_hatch(Vector2(96, 23), Vector2(30, 8))
	for board: Array in [["PAWN SHOP", Vector3(101.5, 3.4, 56.9), "north"],
			["BLACK MARKET", Vector3(111.1, 3.4, 85), "east"], ["BLACK MARKET", Vector3(111.1, 3.4, 23), "east"]]:
		var post := Node3D.new()
		post.position = board[1]
		add_child(post)
		Greybox.sign(post, board[0], board[2], Vector2.ZERO, 0.0)


func _on_career_changed() -> void:
	_dispatch.respawn_point = Career.home_spot()


func _start_at_home() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		player.global_position = Career.home_spot() + Vector3.UP * 0.1


func _spawn_pedestrians() -> void:
	for origin in Districts.blocks():
		for index in _pedestrians_wanted(origin):
			_spawn_pedestrian(origin, index)
	var arrivals := Timer.new()
	arrivals.wait_time = PEDESTRIAN_REPLACE_TIME
	arrivals.autostart = true
	arrivals.timeout.connect(func() -> void:
		for origin in Districts.blocks():
			if get_tree().get_nodes_in_group(_pedestrian_group(origin)).size() < _pedestrians_wanted(origin):
				_spawn_pedestrian(origin, randi() % 4))
	add_child(arrivals)


## How many people walk round the block at `origin`: the district's full
## number on its main block and half that on the others.
func _pedestrians_wanted(origin: Vector2) -> int:
	var district := Districts.at(Vector3(origin.x, 0, origin.y))
	var count: int = district["pedestrians"]
	return count if origin == district["home"] else maxi(count / 2, 1)


func _pedestrian_group(origin: Vector2) -> StringName:
	return StringName("pedestrians_%d_%d" % [int(origin.x), int(origin.y)])


## A pedestrian who laps the pavement round the edge of their own block.
func _spawn_pedestrian(origin: Vector2, index: int) -> void:
	var lap := BLOCK_HALF - 1.5
	var route := PackedVector3Array()
	for corner: Vector2 in [Vector2(-lap, lap), Vector2(lap, lap), Vector2(lap, -lap), Vector2(-lap, -lap)]:
		route.append(Vector3(origin.x + corner.x, KERB_HEIGHT, origin.y + corner.y))
	if index % 2 == 1:
		route.reverse()
	var pedestrian: Civilian = CIVILIAN_SCENE.instantiate()
	pedestrian.name = "Pedestrian"
	# A fixed mix of temperaments, so every street has runners, a caller,
	# someone who freezes and someone who fights back.
	pedestrian.temperament = PEDESTRIAN_TEMPERAMENTS[_pedestrians_spawned % PEDESTRIAN_TEMPERAMENTS.size()]
	_pedestrians_spawned += 1
	# Start each one at a different corner, walking to the next.
	var start := index % route.size()
	pedestrian.waypoints = route.slice(start + 1) + route.slice(0, start + 1)
	pedestrian.position = route[start]
	pedestrian.add_to_group(&"pedestrians")
	pedestrian.add_to_group(_pedestrian_group(origin))
	add_child(pedestrian, true)


func _build_atms() -> void:
	for spot in ATMS:
		var atm := Atm.create()
		atm.position = Vector3(spot["at"].x, KERB_HEIGHT, spot["at"].y)
		atm.rotation.y = SIDE_YAW[spot["side"]]
		add_child(atm, true)


func _build_spray_bay() -> void:
	var centre := SPRAY_BAY.get_center()
	var bay := SprayShop.create(Vector3(SPRAY_BAY.size.x, 2, SPRAY_BAY.size.y), true)
	bay.position = Vector3(centre.x, 0, centre.y)
	add_child(bay)
	var label := Label3D.new()
	label.text = "RESPRAYS"
	label.font_size = 96
	label.position = Vector3(SPRAY_BAY.position.x - 0.3, 2.6, centre.y)
	label.rotation.y = PI / 2
	label.double_sided = true
	add_child(label)


## A gang's yard between the tenements in the slums: an awning, crates to
## get behind, and the stash on a bench along the wall.
func _build_gang_yard() -> void:
	var yard := GangHideout.new()
	yard.name = "GangYard"
	yard.key = "slum_yard"
	yard.security = 1
	yard.radius = 8.0
	yard.position = Vector3(GANG_YARD.x, KERB_HEIGHT, GANG_YARD.y)
	var bench := Vector3(0, 0, 3.7)
	for index in GangHideout.STASH.size():
		yard.stash_spots.append(yard.position + bench + Vector3(-1.8 + index * 1.2, 0.75, 0))
	for beat: Array in [[Vector3(-1.5, 0, 2), Vector3(2, 0, 1.5)], [Vector3(0, 0, -5), Vector3(0, 0, -11)], [Vector3(-9, 0, 0.5), Vector3(7, 0, 0.5)]]:
		var walk := PackedVector3Array()
		for spot: Vector3 in beat:
			walk.append(yard.position + spot)
		yard.beats.append(walk)
	add_child(yard)
	Greybox.box(yard, "Bench", bench + Vector3(0, 0.37, 0), Vector3(5.0, 0.75, 0.8), Color(0.3, 0.22, 0.16))
	Greybox.box(yard, "Awning", bench + Vector3(0, 2.75, -0.7), Vector3(6.0, 0.08, 2.6), Color(0.55, 0.1, 0.1), false).rotation.x = 0.12
	for side: float in [-1.0, 1.0]:
		Greybox.box(yard, "Post", bench + Vector3(side * 2.9, 1.3, -1.8), Vector3(0.1, 2.6, 0.1), Color(0.25, 0.25, 0.27), false)
		Greybox.box(yard, "Lantern", bench + Vector3(side * 2.2, 2.3, -1.7), Vector3(0.3, 0.4, 0.3), Color(0.95, 0.25, 0.15), false)
	for crate: Vector3 in [Vector3(-2.3, 0, -2.2), Vector3(2.2, 0, -3.4), Vector3(-6.5, 0, 1.8), Vector3(5.6, 0, 2.6)]:
		Greybox.box(yard, "Crate", crate + Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.1), Color(0.42, 0.33, 0.2))


## A painted bay where the dealer takes stolen cars.
func _build_car_drop(area: Rect2) -> void:
	var centre := area.get_center()
	_add_box("CarDropPaint", Vector3(centre.x, 0.01, centre.y),
		Vector3(area.size.x, 0.02, area.size.y), COLOR_CAR_DROP, false)
	var label := Label3D.new()
	label.text = "CAR DROP"
	label.font_size = 96
	label.position = Vector3(area.position.x - 0.3, 2.6, centre.y)
	label.rotation.y = PI / 2
	label.double_sided = true
	add_child(label)

	var drop := Area3D.new()
	drop.name = "CarDrop"
	drop.collision_layer = 0
	drop.collision_mask = Car.LAYER
	var shape := BoxShape3D.new()
	shape.size = Vector3(area.size.x, 2, area.size.y)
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
	# Only a car that nobody is minding has anything special about it.
	car.is_luxury = not spot["owner"] and randf() < LUXURY_CHANCE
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
		# People stand up for their own car.
		owner_civilian.temperament = Civilian.Temperament.FIGHTER
		owner_civilian.car_key = car.key_id
		owner_civilian.body_color = (spot["color"] as Color).lightened(0.3)
		owner_civilian.wait_time = 10.0
		# The pavement is on the side of the car nearest the middle of its block.
		var origin := Districts.block_at(Vector3(at.x, 0, at.y))
		var from_origin := at - origin
		var east_west_road := absf(from_origin.y) > absf(from_origin.x)
		var inward := Vector3(0, 0, -signf(from_origin.y)) if east_west_road else Vector3(-signf(from_origin.x), 0, 0)
		var kerb := Vector3(at.x, KERB_HEIGHT, at.y) + inward * 2.6
		var along := Vector3(4, 0, 0) if east_west_road else Vector3(0, 0, 4)
		owner_civilian.position = kerb
		owner_civilian.waypoints = PackedVector3Array([kerb + along, kerb - along])
		add_child(owner_civilian, true)
		_car_owners[index] = owner_civilian


func _build_dumpsters() -> void:
	for origin in Districts.blocks():
		var district := Districts.at(Vector3(origin.x, 0, origin.y))
		var home: Vector2 = district["home"]
		# Mirrored blocks get their dumpsters mirrored with them.
		var flip := Vector2(1.0 if is_equal_approx(origin.x, home.x) else -1.0,
			1.0 if is_equal_approx(origin.y, home.y) else -1.0)
		var spots: Array = DISTRICT_DUMPSTERS[district["name"]]
		for spot: Vector3 in spots:
			_add_dumpster(origin + Vector2(spot.x, spot.y) * flip, spot.z > 0.0)
		if origin.is_equal_approx(home):
			var by: Vector3 = spots[ALLEY_CRATES[district["name"]]]
			var along := Vector3(0, 0, ALLEY_CRATE_ASIDE) if by.z > 0.0 else Vector3(ALLEY_CRATE_ASIDE, 0, 0)
			_add_crate(self, Vector3(origin.x + by.x, KERB_HEIGHT, origin.y + by.y) + along, PI / 2 if by.z > 0.0 else 0.0)


## Places in a block that clutter has to keep clear of: x and z, and in the
## third place how far to keep away.
func _dressing_gaps(origin: Vector2) -> Array[Vector3]:
	var gaps: Array[Vector3] = []
	var district := Districts.at(Vector3(origin.x, 0, origin.y))
	var home: Vector2 = district["home"]
	var flip := Vector2(1.0 if is_equal_approx(origin.x, home.x) else -1.0,
		1.0 if is_equal_approx(origin.y, home.y) else -1.0)
	for spot: Vector3 in DISTRICT_DUMPSTERS[district["name"]]:
		gaps.append(Vector3(origin.x + spot.x * flip.x, origin.y + spot.y * flip.y, 4.0))
	for atm in ATMS:
		gaps.append(Vector3(atm["at"].x, atm["at"].y, 2.5))
	for spot in ROADSIDE_BILLBOARDS:
		gaps.append(Vector3(spot["at"].x, spot["at"].y, 5.5))
	for rank in Career.HOMES:
		gaps.append(Vector3(rank["spot"].x, rank["spot"].z, 3.5))
	gaps.append(Vector3(GANG_YARD.x, GANG_YARD.y, 10.0))
	# The slums' own fence and dealer.
	gaps.append(Vector3(101.5, 57.0, 3.0))
	gaps.append(Vector3(111.0, 85.0, 3.0))
	return gaps


## A hidden crate of gear, known by where it is.
func _add_crate(parent: Node3D, at: Vector3, yaw := 0.0) -> void:
	var place := at if parent == self else parent.position + at
	var crate := WeaponCrate.create("%s%d,%d" % [WeaponCrate.TOWN, roundi(place.x), roundi(place.z)],
		CRATE_TIERS[Districts.at(place)["name"]])
	crate.position = at
	crate.rotation.y = yaw
	parent.add_child(crate)
	WeaponCrate.town_count += 1


func _add_dumpster(spot: Vector2, north_south: bool) -> void:
	var size := Vector3(1.2, 1.3, 2.0) if north_south else Vector3(2.0, 1.3, 1.2)
	var dumpster := _add_box("Dumpster", Vector3(spot.x, KERB_HEIGHT + size.y / 2, spot.y), size, COLOR_DUMPSTER)
	(dumpster.get_child(1) as MeshInstance3D).visible = false
	dumpster.add_child(Models.fitted(Models.CITY % "dumpster", size, PI / 2 if north_south else 0.0))
	# A dead body dropped in a dumpster is never found.
	var hide := Interactable.create("hide the body in the dumpster", 1.0, &"", false, 1.4)
	hide.usable_when = func(player: Player) -> bool:
		return player.carried != null and not player.carried.alive
	hide.completed.connect(func(player: Player) -> void: player.take_carried())
	hide.add_to_group(&"dumpsters")
	dumpster.add_child(hide)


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
	# Patrols lap the pavement of their district's main block.
	var lap := BLOCK_HALF - 2.0
	for district in Districts.ALL:
		var home: Vector2 = district["home"]
		var beat := PackedVector3Array([
			Vector3(home.x - lap, KERB_HEIGHT, home.y + lap), Vector3(home.x + lap, KERB_HEIGHT, home.y + lap),
			Vector3(home.x + lap, KERB_HEIGHT, home.y - lap), Vector3(home.x - lap, KERB_HEIGHT, home.y - lap),
		])
		for index: int in district["patrols"]:
			# A second patrol on the same block walks the other way round.
			var route := beat if index % 2 == 0 else PackedVector3Array([beat[2], beat[1], beat[0], beat[3]])
			dispatch.patrol_routes.append(route)
	# Reinforcements arrive at the junctions of the street grid.
	dispatch.spawn_points = Roads.junctions()
	add_child(dispatch)
	_dispatch = dispatch
	Career.changed.connect(_on_career_changed)
	_on_career_changed()


func _add_box(box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	return Greybox.box(self, box_name, centre, size, color, solid)


## A painted sky with drifting clouds, in place of the plain one in the
## scene. The shader is from Jacob's asset folder; the clouds are noise.
func _build_sky() -> void:
	var material := ShaderMaterial.new()
	material.shader = preload("res://assets/shaders/sky.gdshader")
	var seeds := {&"cloud_tex_01": 4, &"cloud_tex_02": 11, &"night_noise_01": 23, &"night_noise_02": 31}
	for layer: StringName in seeds:
		var noise := FastNoiseLite.new()
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
		noise.seed = seeds[layer]
		noise.fractal_octaves = 6
		var texture := NoiseTexture2D.new()
		texture.width = 512
		texture.height = 512
		texture.seamless = true
		texture.seamless_blend_skirt = 0.2
		texture.noise = noise
		material.set_shader_parameter(layer, texture)
	material.set_shader_parameter(&"sky_day", Color(0.16, 0.38, 0.72))
	material.set_shader_parameter(&"horizon_day", Color(0.5, 0.63, 0.8))
	# The sun stays high all day, so the sunset tint is left out.
	material.set_shader_parameter(&"horizon_sunset", Color(0.5, 0.63, 0.8))
	material.set_shader_parameter(&"sky_sunset", Color(0.16, 0.38, 0.72))
	material.set_shader_parameter(&"cloud_shape_exponent", 1.2)
	material.set_shader_parameter(&"cloud_tiling", Vector2(0.6, 0.6))
	material.set_shader_parameter(&"cloud_color", Color(0.95, 0.95, 0.93))
	material.set_shader_parameter(&"cloud_density", 1.0)
	material.set_shader_parameter(&"sun_strength", 4.0)
	var sky := Sky.new()
	sky.sky_material = material
	($WorldEnvironment as WorldEnvironment).environment.sky = sky
