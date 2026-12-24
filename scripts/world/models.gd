class_name Models
## Helpers for dressing the grey-box world in models. Collision stays with
## the boxes; these only add what is seen.

const CITY := "res://assets/city/%s.gltf"
## Models face south (+Z) as made. Yaw that turns one to face each way.
const FACING := {"south": 0.0, "east": PI / 2, "north": PI, "west": -PI / 2}
## Buildings by how many storeys they have, for boxes of different heights.
const LOW_BUILDINGS: Array[String] = ["building_A_withoutBase", "building_B_withoutBase"]
const MID_BUILDINGS: Array[String] = ["building_E_withoutBase", "building_F_withoutBase"]
const TALL_BUILDINGS: Array[String] = [
	"building_C_withoutBase", "building_D_withoutBase", "building_G_withoutBase", "building_H_withoutBase",
]
## Metres per model unit that keeps doors and windows a believable size.
const MIN_BUILDING_SCALE := 3.2
const MAX_BUILDING_SCALE := 5.0

static var _bounds: Dictionary[String, AABB] = {}
static var _tinted: Dictionary[String, BaseMaterial3D] = {}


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
	holder.scale = size / box.size
	holder.position = -box.get_center() * holder.scale
	holder.add_child(model)
	return holder


## Fills a box-shaped building with a row of building models facing `side`.
## `body` is the box, centred on its own origin; its plain mesh is hidden.
static func dress_building(
	body: Node3D, size: Vector3, side: String, seed_value: int, tint := Color.WHITE
) -> void:
	for mesh: MeshInstance3D in body.find_children("*", "MeshInstance3D", false, false):
		mesh.visible = false
	var choices := LOW_BUILDINGS
	if size.y > 10.0:
		choices = TALL_BUILDINGS
	elif size.y > 6.5:
		choices = MID_BUILDINGS
	var yaw: float = FACING[side]
	var sideways := side == "east" or side == "west"
	var front := size.z if sideways else size.x
	var depth := size.x if sideways else size.z
	var sample := bounds(CITY % choices[0])
	var unit := clampf(size.y / sample.size.y, MIN_BUILDING_SCALE, MAX_BUILDING_SCALE)
	var across := maxi(roundi(front / (sample.size.x * unit)), 1)
	var deep := maxi(roundi(depth / (sample.size.z * unit)), 1)
	var tile := Vector3(front / across, size.y, depth / deep)
	for i in across:
		for j in deep:
			var along := -front / 2 + tile.x * (i + 0.5)
			var back := -depth / 2 + tile.z * (j + 0.5)
			var model := choices[posmod(seed_value + i * 3 + j, choices.size())]
			var tile_size := Vector3(tile.z, tile.y, tile.x) if sideways else tile
			var part := fitted(CITY % model, tile_size, yaw)
			part.position += Vector3(back, 0, along) if sideways else Vector3(along, 0, back)
			if tint != Color.WHITE:
				_tint(part, tint)
			body.add_child(part)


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
