class_name Streets
extends RefCounted
## Chongqing's real roads and bridges, read from assets/chongqing/roads.bin
## (made by tools/make_chongqing.py from OpenStreetMap data) and turned into
## road surfaces one terrain chunk at a time.
##
## A road is a run of points down its middle, each with a height and the
## direction across the road. Ground roads are a strip of asphalt lying on
## the graded land. Bridges are a deck with sides, parapets and piers.

const DATA := "res://assets/chongqing/roads.bin"
const FAR_KEY := Vector2i(32767, 32767)
const POINT_BYTES := 24
const LIFT := 0.08
const DECK_DEPTH := 1.2
const PARAPET_HEIGHT := 1.0
const PIER_EVERY := 4
## A ground road this far above the land beside it gets a retaining wall.
const WALL_FROM := 0.8
const PIER_WIDTH := 2.2
const PIER_MIN_HEIGHT := 4.0

const COLOR_ASPHALT := Color(0.15, 0.15, 0.17)
const COLOR_DECK := Color(0.2, 0.2, 0.22)
const COLOR_CONCRETE := Color(0.5, 0.5, 0.48)

static var _bytes := PackedByteArray()
## Chunk key -> [offset, run count].
static var _table := {}
static var _material: StandardMaterial3D


## A body holding every road in a terrain chunk, or null if it has none.
static func build(key: Vector2i) -> StaticBody3D:
	_load()
	if not _table.has(key):
		return null
	var mesh := _mesh(key, true)
	var body := StaticBody3D.new()
	body.name = "Roads"
	body.collision_layer = 1
	body.collision_mask = 0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	body.add_child(instance)
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	return body


## The big bridges of the whole city in one mesh, to be seen from far off.
static func build_far() -> MeshInstance3D:
	_load()
	var instance := MeshInstance3D.new()
	instance.name = "FarBridges"
	if _table.has(FAR_KEY):
		instance.mesh = _mesh(FAR_KEY, false)
		instance.material_override = _material
	return instance


## How many chunks have roads in them.
static func chunk_count() -> int:
	_load()
	return _table.size() - 1


## Every run in a chunk: {"bridge": bool, "half_width": float,
## "points": PackedVector3Array}. For tests and for placing things on roads.
static func runs(key: Vector2i) -> Array[Dictionary]:
	_load()
	var found: Array[Dictionary] = []
	if not _table.has(key):
		return found
	var at: int = _table[key][0]
	for run in _table[key][1]:
		var count := _bytes.decode_u16(at + 6)
		var points := PackedVector3Array()
		for index in count:
			var point := at + 8 + index * POINT_BYTES
			points.append(Vector3(_bytes.decode_float(point), _bytes.decode_float(point + 4), _bytes.decode_float(point + 8)))
		found.append({"bridge": _bytes[at + 1] & 1 == 1, "half_width": _bytes.decode_float(at + 2), "points": points})
		at += 8 + count * POINT_BYTES
	return found


static func _load() -> void:
	if not _bytes.is_empty():
		return
	_bytes = FileAccess.get_file_as_bytes(DATA)
	_material = StandardMaterial3D.new()
	_material.vertex_color_use_as_albedo = true
	_material.roughness = 0.95
	_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if _bytes.size() < 8:
		push_error("Streets: %s is missing; run tools/make_chongqing.py" % DATA)
		_bytes = PackedByteArray([0])
		return
	for index in _bytes.decode_u32(4):
		var entry := 8 + index * 12
		_table[Vector2i(_bytes.decode_s16(entry), _bytes.decode_s16(entry + 2))] = [
			_bytes.decode_u32(entry + 4), _bytes.decode_u32(entry + 8)]


static func _mesh(key: Vector2i, detailed: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var at: int = _table[key][0]
	for run in _table[key][1]:
		var bridge := _bytes[at + 1] & 1 == 1
		var half_width := _bytes.decode_float(at + 2)
		var count := _bytes.decode_u16(at + 6)
		# A wider road sits a hair higher, so overlapping roads never flicker.
		var lift := LIFT + half_width * 0.004
		var left := Vector3.ZERO
		var right := Vector3.ZERO
		var was_open := true
		for index in count:
			var point := at + 8 + index * POINT_BYTES
			var middle := Vector3(_bytes.decode_float(point), _bytes.decode_float(point + 4) + lift, _bytes.decode_float(point + 8))
			var across := Vector3(_bytes.decode_float(point + 12), 0.0, _bytes.decode_float(point + 16)) * half_width
			var open := _bytes.decode_float(point + 20) > 0.5
			var next_left := middle - across
			var next_right := middle + across
			if index > 0:
				_quad(vertices, normals, colors, left, right, next_right, next_left, COLOR_DECK if bridge else COLOR_ASPHALT)
				if not bridge and detailed:
					# Where the land falls away beside a road, a retaining wall.
					_wall(vertices, normals, colors, left, next_left)
					_wall(vertices, normals, colors, next_right, right)
				if bridge:
					var drop := Vector3.DOWN * DECK_DEPTH
					_quad(vertices, normals, colors, left + drop, left, next_left, next_left + drop, COLOR_CONCRETE)
					_quad(vertices, normals, colors, right, right + drop, next_right + drop, next_right, COLOR_CONCRETE)
					_quad(vertices, normals, colors, right + drop, left + drop, next_left + drop, next_right + drop, COLOR_CONCRETE)
					if detailed and not (open or was_open):
						var rise := Vector3.UP * PARAPET_HEIGHT
						_quad(vertices, normals, colors, left, left + rise, next_left + rise, next_left, COLOR_CONCRETE)
						_quad(vertices, normals, colors, right + rise, right, next_right, next_right + rise, COLOR_CONCRETE)
			if bridge and index % PIER_EVERY == PIER_EVERY / 2:
				_pier(vertices, normals, colors, middle + Vector3.DOWN * DECK_DEPTH)
			left = next_left
			right = next_right
			was_open = open
		at += 8 + count * POINT_BYTES
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func _wall(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, a: Vector3, b: Vector3) -> void:
	var foot_a := Terrain.height_at(a.x, a.z)
	var foot_b := Terrain.height_at(b.x, b.z)
	if a.y - foot_a < WALL_FROM and b.y - foot_b < WALL_FROM:
		return
	_quad(vertices, normals, colors, a, b, Vector3(b.x, foot_b - 0.5, b.z), Vector3(a.x, foot_a - 0.5, a.z), COLOR_CONCRETE)


## A square column from under the deck down into the ground or the river bed.
static func _pier(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, top: Vector3) -> void:
	var foot := Terrain.height_at(top.x, top.z) - 1.0
	if top.y - foot < PIER_MIN_HEIGHT:
		return
	var half := PIER_WIDTH / 2
	var corners := [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]
	for side in 4:
		var a: Vector3 = top + corners[side]
		var b: Vector3 = top + corners[(side + 1) % 4]
		_quad(vertices, normals, colors, a, b, Vector3(b.x, foot, b.z), Vector3(a.x, foot, a.z), COLOR_CONCRETE)


static func _quad(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.y < -0.01 and color != COLOR_CONCRETE:
		normal = -normal
	for corner: Vector3 in [a, b, c, a, c, d]:
		vertices.append(corner)
		normals.append(normal)
		colors.append(color)
