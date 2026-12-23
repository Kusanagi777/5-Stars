class_name Greybox
## Helpers for building placeholder geometry out of plain coloured boxes.

static var _materials: Dictionary[Color, StandardMaterial3D] = {}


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
	return label
