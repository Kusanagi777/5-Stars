class_name Buildings
extends RefCounted
## Chongqing's real buildings, read from assets/chongqing/buildings.bin (made
## by tools/make_chongqing.py from real footprints) and raised one terrain
## chunk at a time: each is its outline pushed up from below the ground to
## its height, with a flat roof that can be stood on.

const DATA := "res://assets/chongqing/buildings.bin"
const FAR_KEY := Vector2i(32767, 32767)
const HEADER_BYTES := 10

## Wall colours, picked per building. Tall glass towers use the last two.
const WALLS: Array[Color] = [
	Color(0.62, 0.6, 0.56), Color(0.7, 0.66, 0.58), Color(0.56, 0.56, 0.57), Color(0.66, 0.58, 0.5),
	Color(0.72, 0.7, 0.66), Color(0.5, 0.5, 0.52), Color(0.63, 0.52, 0.47), Color(0.6, 0.63, 0.62),
]
const GLASS_TOWERS: Array[Color] = [Color(0.3, 0.37, 0.43), Color(0.26, 0.3, 0.34)]
const GLASS_TOWER_FROM := 90.0
const COLOR_ROOF := Color(0.3, 0.3, 0.31)

static var _bytes := PackedByteArray()
## Chunk key -> [offset, building count].
static var _table := {}
static var _shader: Shader


## A body holding every building in a terrain chunk, or null if it has none.
static func build(key: Vector2i) -> StaticBody3D:
	load_data()
	if not _table.has(key):
		return null
	var mesh := _mesh(key, true)
	var body := StaticBody3D.new()
	body.name = "Buildings"
	body.collision_layer = 1
	body.collision_mask = 0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = material(0.0)
	body.add_child(instance)
	var collision := CollisionShape3D.new()
	var shape := mesh.create_trimesh_shape()
	shape.backface_collision = true
	collision.shape = shape
	body.add_child(collision)
	return body


## Every tall building in the city as plain blocks, to be seen from far off.
## Give its material the camera's position as "hole_centre" each frame, so
## the blocks near the camera give way to the real buildings.
static func build_far(hole_radius: float) -> MeshInstance3D:
	load_data()
	var instance := MeshInstance3D.new()
	instance.name = "FarBuildings"
	if _table.has(FAR_KEY):
		instance.mesh = _mesh(FAR_KEY, false)
		instance.material_override = material(hole_radius)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


static func count(key: Vector2i) -> int:
	load_data()
	return _table[key][1] if _table.has(key) else 0


static func chunk_count() -> int:
	load_data()
	return _table.size() - 1


static func load_data() -> void:
	if not _bytes.is_empty():
		return
	_bytes = FileAccess.get_file_as_bytes(DATA)
	_shader = Shader.new()
	# Walls carry metres along the wall and metres above the ground in UV,
	# and get a grid of windows from that. Roofs have alpha 0 and stay plain.
	_shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform vec3 hole_centre;
uniform float hole_radius;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	if (distance(world.xz, hole_centre.xz) < hole_radius) { discard; }
	vec2 cell = fract(UV / vec2(3.2, 3.2));
	float glass = step(0.18, cell.x) * step(cell.x, 0.82) * step(0.3, cell.y) * step(cell.y, 0.8);
	float shopfront = step(UV.y, 3.2);
	vec2 pane = floor(UV / vec2(3.2, 3.2));
	float lit = step(0.82, fract(sin(dot(pane, vec2(12.9898, 78.233))) * 43758.5453));
	vec3 window = mix(vec3(0.1, 0.13, 0.17), vec3(0.75, 0.68, 0.45), lit * 0.6);
	vec3 wall = mix(COLOR.rgb, COLOR.rgb * 0.55, shopfront);
	ALBEDO = mix(wall, window, glass * COLOR.a);
	ROUGHNESS = mix(0.95, 0.25, glass * COLOR.a);
}
"""
	if _bytes.size() < 8:
		push_error("Buildings: %s is missing; run tools/make_chongqing.py" % DATA)
		_bytes = PackedByteArray([0])
		return
	for index in _bytes.decode_u32(4):
		var entry := 8 + index * 12
		_table[Vector2i(_bytes.decode_s16(entry), _bytes.decode_s16(entry + 2))] = [
			_bytes.decode_u32(entry + 4), _bytes.decode_u32(entry + 8)]


static func material(hole_radius: float) -> ShaderMaterial:
	load_data()
	var made := ShaderMaterial.new()
	made.shader = _shader
	made.set_shader_parameter(&"hole_radius", hole_radius)
	return made


static func _mesh(key: Vector2i, _near: bool) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var at: int = _table[key][0]
	for building in _table[key][1]:
		var base := _bytes.decode_float(at)
		var top := _bytes.decode_float(at + 4)
		var look := _bytes[at + 8]
		var corners := _bytes[at + 9]
		var outline := PackedVector2Array()
		for index in corners:
			var point := at + HEADER_BYTES + index * 8
			outline.append(Vector2(_bytes.decode_float(point), _bytes.decode_float(point + 4)))
		at += HEADER_BYTES + corners * 8

		var wall := WALLS[look % WALLS.size()]
		if top - base > GLASS_TOWER_FROM:
			wall = GLASS_TOWERS[look % GLASS_TOWERS.size()]
		wall = wall * (0.9 + 0.2 * float(look >> 3 & 7) / 7.0)
		wall.a = 1.0
		# Which side of the first wall is outside decides it for them all.
		var first_side := (outline[1] - outline[0]).normalized()
		var probe := (outline[0] + outline[1]) / 2 + Vector2(first_side.y, -first_side.x) * 0.05
		var outward := -1.0 if Geometry2D.is_point_in_polygon(probe, outline) else 1.0
		var along := 0.0
		for index in corners:
			var a := outline[index]
			var b := outline[(index + 1) % corners]
			var length := a.distance_to(b)
			var side := (b - a) / maxf(length, 0.001)
			var normal := Vector3(side.y, 0.0, -side.x) * outward
			var height := top - base
			var low_a := Vector3(a.x, base, a.y)
			var low_b := Vector3(b.x, base, b.y)
			var high_a := Vector3(a.x, top, a.y)
			var high_b := Vector3(b.x, top, b.y)
			var order := [low_a, high_a, high_b, low_a, high_b, low_b] if outward > 0.0 else [low_a, high_b, high_a, low_a, low_b, high_b]
			for corner: Vector3 in order:
				vertices.append(corner)
				normals.append(normal)
				colors.append(wall)
				var run := along if (corner.x == a.x and corner.z == a.y) else along + length
				uvs.append(Vector2(run, height if corner.y == top else 0.0))
			along += length
		var roof := Color(COLOR_ROOF, 0.0)
		var triangles := Geometry2D.triangulate_polygon(outline)
		for index in triangles:
			var point := outline[index]
			vertices.append(Vector3(point.x, top, point.y))
			normals.append(Vector3.UP)
			colors.append(roof)
			uvs.append(Vector2.ZERO)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
