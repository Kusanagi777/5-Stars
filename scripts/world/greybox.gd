class_name Greybox
## Helpers for building placeholder geometry out of plain coloured boxes.

const COLOR_SIGN_BOARD := Color(0.1, 0.12, 0.13)
const COLOR_SIGN_TRIM := Color(0.55, 0.5, 0.4)

static var _materials: Dictionary[Color, StandardMaterial3D] = {}
static var _textured: Dictionary[String, StandardMaterial3D] = {}


## Adds a box to `parent`, centred on `centre` in the parent's space. Solid
## boxes get a StaticBody3D so the player and NPCs collide with them.
static func box(
	parent: Node3D, box_name: String, centre: Vector3, size: Vector3, color: Color, solid := true
) -> Node3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material(color)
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
	parent.add_child(node, true)
	return node


## Adds four walls and a roof around `parent`'s origin, with a doorway in
## the middle of the north or south wall.
static func shell(
	parent: Node3D, size: Vector3, color: Color, door_side: String, door_width := 3.0, door_height := 2.6,
	wall_material: Material = null
) -> void:
	const WALL := 0.4
	var half := size / 2
	var wall_y := size.y / 2
	var door_sign := 1.0 if door_side == "south" else -1.0
	box(parent, "WallBack", Vector3(0, wall_y, -door_sign * (half.z - WALL / 2)), Vector3(size.x, size.y, WALL), color)
	box(parent, "WallEast", Vector3(half.x - WALL / 2, wall_y, 0), Vector3(WALL, size.y, size.z), color)
	box(parent, "WallWest", Vector3(-half.x + WALL / 2, wall_y, 0), Vector3(WALL, size.y, size.z), color)
	box(parent, "Roof", Vector3(0, size.y + WALL / 2, 0), Vector3(size.x, WALL, size.z), color)

	var side_width := (size.x - door_width) / 2
	var side_x := door_width / 2 + side_width / 2
	var front_z := door_sign * (half.z - WALL / 2)
	for side: float in [-1.0, 1.0]:
		box(parent, "WallFront", Vector3(side * side_x, wall_y, front_z), Vector3(side_width, size.y, WALL), color)
	var lintel_height := size.y - door_height
	box(parent, "Lintel", Vector3(0, door_height + lintel_height / 2, front_z),
		Vector3(door_width, lintel_height, WALL), color)
	if wall_material != null:
		for wall: Node3D in parent.get_children():
			if wall.name.begins_with("Wall") or wall.name.begins_with("Lintel") or wall.name.begins_with("Roof"):
				paint(wall, wall_material)


## A tiling texture from the Downtown kit, laid on by position in the world
## so it lines up across boxes of any size. It repeats every `metres`.
static func textured(texture: String, tint := Color.WHITE, metres := 4.0) -> StandardMaterial3D:
	var key := "%s:%s:%s" % [texture, tint.to_html(), metres]
	if not _textured.has(key):
		var new_material := StandardMaterial3D.new()
		new_material.albedo_texture = load("res://assets/downtown/%s.jpg" % texture)
		new_material.albedo_color = tint
		new_material.uv1_triplanar = true
		new_material.uv1_world_triplanar = true
		new_material.uv1_scale = Vector3.ONE / metres
		new_material.roughness = 0.9
		_textured[key] = new_material
	return _textured[key]


## Gives a box made by `box` a different material.
static func paint(node: Node3D, new_material: Material) -> void:
	var mesh_instance := node as MeshInstance3D
	if mesh_instance == null:
		mesh_instance = node.find_children("*", "MeshInstance3D", false, false)[0]
	(mesh_instance.mesh as BoxMesh).material = new_material


static func material(color: Color) -> StandardMaterial3D:
	if not _materials.has(color):
		var new_material := StandardMaterial3D.new()
		new_material.albedo_color = color
		_materials[color] = new_material
	return _materials[color]


## Adds a sign to one wall of a box-shaped building centred on `building`.
static func sign(building: Node3D, text: String, side: String, footprint: Vector2, y: float) -> Label3D:
	var label := Label3D.new()
	label.name = "Sign"
	label.text = text
	label.font_size = 96
	label.outline_size = 24
	label.pixel_size = 0.012
	# The lettering is painted on a board, proud of whatever the wall is made of.
	const GAP := 0.2
	var board := box(building, "SignBoard", Vector3.ZERO, Vector3(text.length() * 0.6 + 0.8, 1.5, 0.14), COLOR_SIGN_BOARD, false)
	for edge: float in [-1.0, 1.0]:
		box(board, "Trim", Vector3(0, edge * 0.78, 0), Vector3(text.length() * 0.6 + 0.96, 0.08, 0.2), COLOR_SIGN_TRIM, false)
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
	board.rotation = label.rotation
	board.position = label.position - label.basis.z * 0.09
	return label
