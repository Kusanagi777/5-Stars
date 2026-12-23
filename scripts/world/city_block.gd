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
const COLOR_LINE := Color(0.85, 0.8, 0.45)
const COLOR_DUMPSTER := Color(0.15, 0.35, 0.2)

## Buildings on the central block. `rect` is (x, z, width, depth) of the
## footprint's north-west corner. `sign_side` is the wall the sign hangs on.
const BUILDINGS: Array[Dictionary] = [
	{"name": "Store", "rect": Rect2(-27, 12, 15, 15), "height": 5.0,
		"color": Color(0.2, 0.6, 0.6), "sign": "CORNER STORE", "sign_side": "south", "group": "store"},
	{"name": "Hideout", "rect": Rect2(-27, -27, 12, 12), "height": 6.0,
		"color": Color(0.45, 0.3, 0.25), "sign": "HIDEOUT", "sign_side": "north", "group": "hideout"},
	{"name": "Fence", "rect": Rect2(15, -27, 12, 12), "height": 5.0,
		"color": Color(0.7, 0.55, 0.2), "sign": "PAWN SHOP", "sign_side": "north", "group": "fence"},
	{"name": "OfficeSouthWest", "rect": Rect2(-12, 2, 10, 25), "height": 14.0, "color": Color(0.5, 0.52, 0.58)},
	{"name": "HouseWest", "rect": Rect2(-27, 2, 15, 10), "height": 7.0, "color": Color(0.62, 0.45, 0.4)},
	{"name": "ApartmentsSouthEast", "rect": Rect2(2, 12, 25, 15), "height": 18.0, "color": Color(0.6, 0.58, 0.5)},
	{"name": "GarageEast", "rect": Rect2(2, 2, 25, 10), "height": 5.0, "color": Color(0.4, 0.4, 0.42)},
	{"name": "ApartmentsNorthWest", "rect": Rect2(-15, -27, 13, 25), "height": 12.0, "color": Color(0.55, 0.48, 0.42)},
	{"name": "HouseNorthWest", "rect": Rect2(-27, -15, 12, 13), "height": 8.0, "color": Color(0.5, 0.42, 0.5)},
	{"name": "OfficeNorthEast", "rect": Rect2(2, -27, 13, 25), "height": 20.0, "color": Color(0.42, 0.5, 0.58)},
	{"name": "WarehouseEast", "rect": Rect2(15, -15, 12, 13), "height": 7.0, "color": Color(0.5, 0.5, 0.45)},
]

## Cover in the alleys: (x, z) of each dumpster.
const DUMPSTERS: Array[Vector2] = [
	Vector2(1.2, 18), Vector2(-1.2, 8), Vector2(1.2, -10), Vector2(-1.2, -21),
	Vector2(-20, 1.2), Vector2(-8, -1.2), Vector2(10, 1.2), Vector2(22, -1.2),
]

var _materials: Dictionary[Color, StandardMaterial3D] = {}


func _ready() -> void:
	_build_ground()
	_build_buildings()
	_build_dumpsters()
	_build_facades()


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

	# Dashed centre line down each of the four streets.
	var lane := BLOCK_HALF + ROAD_WIDTH / 2
	var dash := -BLOCK_HALF
	while dash <= BLOCK_HALF:
		for side: float in [-1.0, 1.0]:
			_add_box("LaneDash", Vector3(dash, 0.01, side * lane), Vector3(2, 0.02, 0.2), COLOR_LINE, false)
			_add_box("LaneDash", Vector3(side * lane, 0.01, dash), Vector3(0.2, 0.02, 2), COLOR_LINE, false)
		dash += 6.0


func _build_buildings() -> void:
	for building in BUILDINGS:
		var rect: Rect2 = building["rect"]
		var height: float = building["height"]
		var centre := rect.get_center()
		var body := _add_box(building["name"], Vector3(centre.x, height / 2, centre.y),
			Vector3(rect.size.x, height, rect.size.y), building["color"])
		if building.has("group"):
			body.add_to_group(building["group"])
		if building.has("sign"):
			_add_sign(body, building["sign"], building["sign_side"], rect.size, height)


func _add_sign(building: Node3D, text: String, side: String, footprint: Vector2, height: float) -> void:
	var label := Label3D.new()
	label.name = "Sign"
	label.text = text
	label.font_size = 96
	label.outline_size = 24
	label.pixel_size = 0.012
	var y := minf(height / 2 - 0.9, 3.6 - height / 2)
	const GAP := 0.05
	match side:
		"south":
			label.position = Vector3(0, y, footprint.y / 2 + GAP)
		"north":
			label.position = Vector3(0, y, -footprint.y / 2 - GAP)
			label.rotation.y = PI
		"east":
			label.position = Vector3(footprint.x / 2 + GAP, y, 0)
			label.rotation.y = PI / 2
		"west":
			label.position = Vector3(-footprint.x / 2 - GAP, y, 0)
			label.rotation.y = -PI / 2
	building.add_child(label)


func _build_dumpsters() -> void:
	for spot in DUMPSTERS:
		# Long side runs along whichever alley the dumpster sits in.
		var in_north_south_alley := absf(spot.x) < absf(spot.y)
		var size := Vector3(1.2, 1.3, 2.0) if in_north_south_alley else Vector3(2.0, 1.3, 1.2)
		_add_box("Dumpster", Vector3(spot.x, KERB_HEIGHT + size.y / 2, spot.y), size, COLOR_DUMPSTER)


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
			_add_box("Facade", Vector3(along, height / 2, side * mid),
				Vector3(width, height, FACADE_DEPTH), _facade_color(rng)))
		_build_facade_row(rng, -inner, inner, func(along: float, width: float, height: float) -> void:
			_add_box("Facade", Vector3(side * mid, height / 2, along),
				Vector3(FACADE_DEPTH, height, width), _facade_color(rng)))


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


func _add_box(box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = _material(color)
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.mesh = mesh

	var node: Node3D = mesh_instance
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var collision := CollisionShape3D.new()
		collision.shape = shape
		node = StaticBody3D.new()
		node.add_child(collision)
		node.add_child(mesh_instance)
	node.name = box_name
	node.position = centre
	add_child(node, true)
	return node


func _material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var material := StandardMaterial3D.new()
		material.albedo_color = color
		_materials[color] = material
	return _materials[color]
