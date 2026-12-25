class_name Models
## Helpers for dressing the grey-box world in models. Collision stays with
## the boxes; these only add what is seen.

const CITY := "res://assets/city/%s.gltf"
## Models face south (+Z) as made. Yaw that turns one to face each way.
const FACING := {"south": 0.0, "east": PI / 2, "north": PI, "west": -PI / 2}
## Wall panels, cornices and roofs from Quaternius's Downtown City MegaKit.
const DOWNTOWN := "res://assets/downtown/%s.gltf"
## Kit panels are this wide and tall; they are stretched a little to fit.
const PANEL_WIDTH := 2.0
const FLOOR_HEIGHT := 3.0
const STYLE_NAMES: Array[String] = ["brick", "stone", "metal"]
const STYLES := {
	"brick": {
		"ground_wall": "Brick_BottomTrim", "ground_window": "Trim_FirstFloor_Window_001",
		"wall": "Brick_Plain_3", "window": "Brick_Window_Square_Single", "cornice": "Cornice_Brick_Center",
	},
	"stone": {
		"ground_wall": "Trim_FirstFloor_Wall", "ground_window": "Trim_FirstFloor_Window_001",
		"wall": "Trim_Plain_3", "window": "Brick_Window_Square_Single", "cornice": "Cornice_Trim_Center",
	},
	"metal": {
		"ground_wall": "Metal_FirstFloor_Wall", "ground_window": "Metal_FirstFloor_Window",
		"wall": "Metal_Plain_3", "window": "Metal_FullWindow", "cornice": "Cornice_Metal_Center",
	},
}
## Panels on a hollow building stand just proud of its own walls and roof.
const SHELL_OUTSET := 0.03
const SHELL_ROOF_LIFT := 0.65
## Passed as the roof's lift for a building that makes its own roof.
const NO_ROOF := -1.0
const HIDDEN_MATERIALS: Array[String] = ["MI_InteriorWall", "MI_Glass"]
## The free kit ships these materials untinted.
const MATERIAL_COLORS := {
	"MI_FakeInterior": Color(0.13, 0.17, 0.23),
	"MI_Trim_Green": Color(0.6, 0.78, 0.66),
	"MI_Trim_Dark": Color(0.5, 0.5, 0.55),
	"MI_RedBrick_Pale": Color(1.0, 0.92, 0.85),
}

static var _bounds: Dictionary[String, AABB] = {}
static var _tinted: Dictionary[String, BaseMaterial3D] = {}
static var _facades: Dictionary[String, ArrayMesh] = {}
static var _pieces: Dictionary[String, Mesh] = {}


## A new copy of a city model.
static func city(model: String) -> Node3D:
	return (load(CITY % model) as PackedScene).instantiate()


## The box around everything drawn in the model at `path`.
static func bounds(path: String) -> AABB:
	if not _bounds.has(path):
		var scene: Node3D = (load(path) as PackedScene).instantiate()
		var box := AABB()
		var first := true
		for mesh: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var transform := mesh.transform
			var parent := mesh.get_parent() as Node3D
			while parent != null and parent != scene:
				transform = parent.transform * transform
				parent = parent.get_parent() as Node3D
			var mesh_box := transform * mesh.get_aabb()
			box = mesh_box if first else box.merge(mesh_box)
			first = false
		scene.free()
		_bounds[path] = box
	return _bounds[path]


## A copy of the model at `path`, turned by `yaw` (a multiple of a quarter
## turn) and stretched to fill a box of `size` centred on the returned node.
static func fitted(path: String, size: Vector3, yaw := 0.0) -> Node3D:
	var model: Node3D = (load(path) as PackedScene).instantiate()
	model.rotation.y = yaw
	var box := Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * bounds(path)
	var holder := Node3D.new()
	# Flat models, such as road tiles, keep the thickness they have.
	var scale := Vector3.ONE
	for axis in 3:
		if box.size[axis] > 0.001:
			scale[axis] = size[axis] / box.size[axis]
	holder.scale = scale
	holder.position = -box.get_center() * holder.scale
	holder.add_child(model)
	return holder


## Covers a box-shaped building in wall panels from the Downtown kit: a
## ground floor, storeys of windows, a cornice and a flat roof. `body` is the
## box, centred on its own origin; its plain mesh is hidden. The panels of
## one building are merged into a single mesh, and buildings of the same
## size and look share it.
static func dress_building(
	body: Node3D, size: Vector3, _side: String, seed_value: int, tint := Color.WHITE, style_name := ""
) -> void:
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", false, false):
		mesh.visible = false
	# A building can ask for a look; otherwise where it stands picks one.
	var style: String = style_name if STYLES.has(style_name) else STYLE_NAMES[posmod(seed_value, STYLE_NAMES.size())]
	var windows := posmod(seed_value / 3, 2)
	var key := "%s:%s:%d:%s" % [size.snappedf(0.1), style, windows, tint.to_html()]
	if not _facades.has(key):
		_facades[key] = _build_facade(size, STYLES[style], windows, tint)
	var facade := MeshInstance3D.new()
	facade.name = "Facade"
	facade.mesh = _facades[key]
	body.add_child(facade)


## Covers the outside of a hollow building, one the player can walk into,
## in the same wall panels. `parent` is at the middle of its floor. Panels
## are left out where they would block the doorway.
static func dress_shell(
	parent: Node3D, size: Vector3, door_side: String, door_width: float, seed_value: int, tint := Color.WHITE,
	with_roof := true
) -> void:
	var door := {"face": 0 if door_side == "south" else 2, "width": door_width}
	var key := "shell:%s:%s:%d:%s:%s" % [size.snappedf(0.1), door, seed_value % 2, tint.to_html(), with_roof]
	if not _facades.has(key):
		_facades[key] = _build_facade(size, STYLES["brick"], seed_value % 2, tint, door, SHELL_OUTSET,
			SHELL_ROOF_LIFT if with_roof else NO_ROOF)
	var facade := MeshInstance3D.new()
	facade.name = "Facade"
	facade.mesh = _facades[key]
	facade.position.y = size.y / 2
	parent.add_child(facade)


static func _build_facade(
	size: Vector3, style: Dictionary, windows: int, tint: Color,
	door := {}, outset := 0.0, roof_lift := 0.25
) -> ArrayMesh:
	var tools: Dictionary[String, SurfaceTool] = {}
	var materials: Dictionary[String, Material] = {}
	var floors := maxi(roundi(size.y / FLOOR_HEIGHT), 1)
	for face in 4:
		var sideways := face % 2 == 1
		var width := size.z if sideways else size.x
		var depth := size.x if sideways else size.z
		var count := maxi(roundi(width / PANEL_WIDTH), 1)
		var stretch := Vector3(width / (count * PANEL_WIDTH), size.y / (floors * FLOOR_HEIGHT), 1.0)
		var turn := Basis(Vector3.UP, face * PI / 2)
		for storey in floors + 1:
			for column in count:
				var middle := -width / 2 + (column + 0.5) * width / count
				var half_panel := width / count / 2
				if (
					storey == 0 and door.get("face", -1) == face
					and absf(middle) - half_panel < door["width"] / 2 - 0.05
				):
					continue  # The doorway.
				var has_window := column % 2 == windows
				var piece: String = style["window"] if has_window else style["wall"]
				var scale := stretch
				if storey == floors:
					piece = style["cornice"]
					scale.y = 1.0
				elif storey == 0:
					piece = style["ground_window"] if has_window else style["ground_wall"]
				var at := Vector3(
					-width / 2 + (column + 0.5) * width / count,
					-size.y / 2 + storey * FLOOR_HEIGHT * stretch.y,
					depth / 2 + outset)
				_add_piece(tools, materials, piece, Transform3D(turn * Basis.from_scale(scale), turn * at), tint)
	if roof_lift != NO_ROOF:
		var roof := Transform3D(Basis.from_scale(Vector3(size.x / 4.0, 1.0, size.z / 4.0)), Vector3(0, size.y / 2 + roof_lift, 0))
		_add_piece(tools, materials, "Roof_4x4", roof, tint)
	var mesh := ArrayMesh.new()
	for material_name in tools:
		tools[material_name].commit(mesh)
		mesh.surface_set_material(mesh.get_surface_count() - 1, materials[material_name])
	return mesh


## Adds one kit piece to the mesh being built, a surface per material.
static func _add_piece(
	tools: Dictionary[String, SurfaceTool], materials: Dictionary[String, Material],
	piece: String, transform: Transform3D, tint: Color
) -> void:
	if not _pieces.has(piece):
		var scene: Node3D = (load(DOWNTOWN % piece) as PackedScene).instantiate()
		_pieces[piece] = (scene.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		scene.free()
	var source: Mesh = _pieces[piece]
	for surface in source.get_surface_count():
		var base := source.surface_get_material(surface) as BaseMaterial3D
		var material_name := base.resource_name
		if material_name in HIDDEN_MATERIALS:
			continue  # The backs of walls, and glass that would need sorting.
		if not tools.has(material_name):
			tools[material_name] = SurfaceTool.new()
			tools[material_name].begin(Mesh.PRIMITIVE_TRIANGLES)
			materials[material_name] = _downtown_material(base, tint)
		tools[material_name].append_from(source, surface, transform)


## The kit's material, recoloured where the free kit leaves it plain.
static func _downtown_material(base: BaseMaterial3D, tint: Color) -> Material:
	var key := "%s:%s" % [base.resource_name, tint.to_html()]
	if not _tinted.has(key):
		var material: BaseMaterial3D = base.duplicate()
		material.albedo_color = MATERIAL_COLORS.get(base.resource_name, Color.WHITE) * tint
		material.cull_mode = BaseMaterial3D.CULL_BACK
		# The kit's roughness maps are left out to keep the download small.
		material.metallic = 0.0
		material.roughness = 0.9
		if base.resource_name == "MI_FakeInterior":
			material.roughness = 0.15
			material.metallic = 0.4
		_tinted[key] = material
	return _tinted[key]


## Colours every surface of a model, sharing one material per colour.
static func _tint(model: Node3D, color: Color) -> void:
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var base := mesh.mesh.surface_get_material(surface) as BaseMaterial3D
			if base == null:
				continue
			var key := "%d:%s" % [base.get_instance_id(), color.to_html()]
			if not _tinted.has(key):
				var material: BaseMaterial3D = base.duplicate()
				material.albedo_color = color
				_tinted[key] = material
			mesh.set_surface_override_material(surface, _tinted[key])
