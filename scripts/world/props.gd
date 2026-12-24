class_name Props
extends RefCounted
## Small household things built from plain shapes, for the rooms of the
## city: the kind of clutter that says who lives or works somewhere. Each
## stands on its own origin and faces +Z, like the furniture models.
## Modelled on reference pictures Jacob collected (plastic chairs, a
## boombox, enamelware, water cans, swivel chairs, a chess set, a grill).

const RED := Color(0.8, 0.12, 0.1)
const CREAM := Color(0.92, 0.9, 0.82)
const BLACK := Color(0.08, 0.08, 0.09)
const STEEL := Color(0.6, 0.62, 0.65)
const CAN_BLUE := Color(0.15, 0.4, 0.75)
const LEAF := Color(0.2, 0.5, 0.25)
const TERRACOTTA := Color(0.7, 0.4, 0.28)
const OFFICE_BLUE := Color(0.15, 0.25, 0.55)


## The moulded plastic chair of every street restaurant.
static func plastic_chair(color := RED) -> Node3D:
	var chair := Node3D.new()
	chair.name = "PlasticChair"
	_box(chair, Vector3(0, 0.43, 0), Vector3(0.44, 0.04, 0.42), color)
	_box(chair, Vector3(0, 0.66, -0.2), Vector3(0.42, 0.44, 0.03), color).rotation.x = -0.14
	for x: float in [-0.2, 0.2]:
		for z: float in [-0.18, 0.18]:
			_box(chair, Vector3(x, 0.21, z), Vector3(0.04, 0.42, 0.04), color)
		_box(chair, Vector3(x, 0.6, 0.0), Vector3(0.03, 0.03, 0.4), color)
		_box(chair, Vector3(x, 0.52, 0.18), Vector3(0.03, 0.16, 0.03), color)
	return chair


## A swivel chair on a five-star base.
static func office_chair(color := OFFICE_BLUE) -> Node3D:
	var chair := Node3D.new()
	chair.name = "OfficeChair"
	for index in 5:
		var leg := _box(chair, Vector3.ZERO, Vector3(0.05, 0.04, 0.3), BLACK)
		leg.rotation.y = TAU * index / 5
		leg.position = Vector3(sin(leg.rotation.y), 0, cos(leg.rotation.y)) * 0.15 + Vector3(0, 0.05, 0)
	_cylinder(chair, Vector3(0, 0.25, 0), 0.03, 0.4, STEEL)
	_box(chair, Vector3(0, 0.48, 0), Vector3(0.46, 0.08, 0.44), color)
	_box(chair, Vector3(0, 0.82, -0.2), Vector3(0.42, 0.5, 0.07), color).rotation.x = -0.1
	_box(chair, Vector3(0, 0.55, -0.2), Vector3(0.05, 0.14, 0.03), BLACK)
	return chair


## A twin-speaker radio cassette player.
static func boombox(color := RED) -> Node3D:
	var box := Node3D.new()
	box.name = "Boombox"
	_box(box, Vector3(0, 0.13, 0), Vector3(0.6, 0.26, 0.14), color)
	for x: float in [-0.19, 0.19]:
		_cylinder(box, Vector3(x, 0.12, 0.071), 0.09, 0.012, BLACK).rotation.x = PI / 2
		_cylinder(box, Vector3(x, 0.12, 0.078), 0.035, 0.012, STEEL).rotation.x = PI / 2
	_box(box, Vector3(0, 0.11, 0.072), Vector3(0.14, 0.09, 0.01), BLACK)
	_box(box, Vector3(0, 0.215, 0.072), Vector3(0.5, 0.04, 0.01), STEEL)
	_box(box, Vector3(0, 0.31, 0), Vector3(0.4, 0.02, 0.03), BLACK)
	for x: float in [-0.2, 0.2]:
		_box(box, Vector3(x, 0.28, 0), Vector3(0.02, 0.06, 0.03), BLACK)
	_cylinder(box, Vector3(0.27, 0.42, -0.05), 0.006, 0.34, STEEL).rotation.z = -0.3
	return box


## A plastic water can, as carried up every stair street.
static func water_can(color := CAN_BLUE) -> Node3D:
	var can := Node3D.new()
	can.name = "WaterCan"
	_box(can, Vector3(0, 0.2, 0), Vector3(0.28, 0.4, 0.2), color)
	_box(can, Vector3(0.02, 0.44, 0), Vector3(0.14, 0.03, 0.05), color.darkened(0.15))
	for x: float in [-0.05, 0.09]:
		_box(can, Vector3(x, 0.42, 0), Vector3(0.03, 0.05, 0.05), color.darkened(0.15))
	_cylinder(can, Vector3(-0.1, 0.43, 0), 0.035, 0.06, CREAM)
	return can


## An enamel kettle with a painted band.
static func kettle(color := CREAM) -> Node3D:
	var pot := Node3D.new()
	pot.name = "Kettle"
	_cylinder(pot, Vector3(0, 0.09, 0), 0.1, 0.18, color)
	_cylinder(pot, Vector3(0, 0.1, 0), 0.102, 0.04, RED)
	_cylinder(pot, Vector3(0, 0.19, 0), 0.07, 0.02, color.darkened(0.1))
	_cylinder(pot, Vector3(0, 0.215, 0), 0.015, 0.03, BLACK)
	_cylinder(pot, Vector3(0.14, 0.13, 0), 0.015, 0.14, color).rotation.z = -0.9
	_box(pot, Vector3(0, 0.27, 0), Vector3(0.16, 0.012, 0.02), BLACK)
	for x: float in [-0.08, 0.08]:
		_box(pot, Vector3(x, 0.23, 0), Vector3(0.012, 0.09, 0.02), BLACK)
	return pot


## A cup on its saucer.
static func tea_cup() -> Node3D:
	var cup := Node3D.new()
	cup.name = "TeaCup"
	_cylinder(cup, Vector3(0, 0.006, 0), 0.07, 0.012, CREAM)
	_cylinder(cup, Vector3(0, 0.045, 0), 0.04, 0.07, CREAM)
	_cylinder(cup, Vector3(0, 0.078, 0), 0.034, 0.006, Color(0.45, 0.28, 0.12))
	return cup


## A broad-leaved plant in a clay pot.
static func plant(height := 0.9) -> Node3D:
	var made := Node3D.new()
	made.name = "Plant"
	_cylinder(made, Vector3(0, 0.14, 0), 0.16, 0.28, TERRACOTTA)
	_cylinder(made, Vector3(0, 0.28 + (height - 0.28) / 2, 0), 0.015, height - 0.28, LEAF.darkened(0.3))
	for index in 7:
		var turn := index * 2.4
		var leaf := _box(made, Vector3(sin(turn), 0, cos(turn)) * 0.16 + Vector3(0, 0.4 + (height - 0.45) * index / 6.0, 0),
			Vector3(0.2, 0.015, 0.26), LEAF if index % 2 == 0 else LEAF.lightened(0.12))
		leaf.rotation = Vector3(-0.5, turn, 0)
	return made


## A chess board mid-game.
static func chess_set() -> Node3D:
	var board := Node3D.new()
	board.name = "ChessSet"
	_box(board, Vector3(0, 0.012, 0), Vector3(0.44, 0.024, 0.44), Color(0.45, 0.3, 0.18))
	for index in 32:
		var x := index % 8
		var z := index / 8 * 2 + x % 2
		_box(board, Vector3((x - 3.5) * 0.05, 0.026, (z - 3.5) * 0.05), Vector3(0.05, 0.004, 0.05), CREAM)
	for index in 10:
		var dark := index % 2 == 0
		_cylinder(board, Vector3(((index * 5) % 8 - 3.5) * 0.05, 0.05, ((index * 3) % 8 - 3.5) * 0.05), 0.014, 0.045,
			BLACK if dark else CREAM.darkened(0.05))
	return board


## A charcoal grill on legs, for skewers.
static func grill() -> Node3D:
	var made := Node3D.new()
	made.name = "Grill"
	_box(made, Vector3(0, 0.72, 0), Vector3(0.8, 0.14, 0.3), BLACK)
	_box(made, Vector3(0, 0.795, 0), Vector3(0.76, 0.01, 0.26), Color(0.9, 0.35, 0.1))
	for x: float in [-0.36, 0.36]:
		for z: float in [-0.12, 0.12]:
			_box(made, Vector3(x, 0.33, z), Vector3(0.03, 0.66, 0.03), BLACK)
	for index in 4:
		_box(made, Vector3(-0.24 + index * 0.16, 0.81, 0.02), Vector3(0.015, 0.012, 0.42), Color(0.55, 0.3, 0.15))
	return made


static func _box(parent: Node3D, centre: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _add(parent, mesh, centre, color)


static func _cylinder(parent: Node3D, centre: Vector3, radius: float, height: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 12
	mesh.rings = 1
	return _add(parent, mesh, centre, color)


static func _add(parent: Node3D, mesh: PrimitiveMesh, centre: Vector3, color: Color) -> MeshInstance3D:
	mesh.material = Greybox.material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = centre
	parent.add_child(instance)
	return instance
