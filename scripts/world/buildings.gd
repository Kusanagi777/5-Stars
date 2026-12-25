class_name Buildings
extends RefCounted
## Chongqing's real buildings, read from assets/chongqing/buildings.bin (made
## by tools/make_chongqing.py from real footprints) and raised one terrain
## chunk at a time: each is its outline pushed up from below the ground to
## its height, with a flat roof that can be stood on. Every building has a
## door on the wall nearest a street. About one in five doors is open, with
## the shell of a room behind it; Interiors furnishes those as the player
## comes near.

const DATA := "res://assets/chongqing/buildings.bin"
const FAR_KEY := Vector2i(32767, 32767)
const HEADER_BYTES := 26
const NO_DOOR := 255
## Walls start this far under the lowest ground their building stands on.
const BURIED := 2.0
const DOOR_WIDTH := 1.6
const DOOR_HEIGHT := 2.3
const ROOM_HEIGHT := 3.2
const ROOM_INSET := 0.25
## A room gets a second storey, up a stair along its left wall, when the
## building is tall enough and the room is big enough to spare the space.
const UPSTAIRS_MIN_WIDTH := 5.5
const UPSTAIRS_MIN_DEPTH := 6.5
const SLAB := 0.12
## The ramp up to a doorway: this much wider than the door each side, and
## this many metres long for each metre it has to climb, within limits.
const RAMP_WIDER := 0.3
const RAMP_RUN := 3.5
const RAMP_SHORTEST := 1.2
const RAMP_LONGEST := 2.6
const STAIR_WIDTH := 1.1
const STAIR_START := 1.4
const STAIR_END := 5.8
## Where the hole in the floor above the stair begins: the point on the
## way up where a head would meet the ceiling.
const STAIRWELL_START := 2.7
const COLOR_DOOR := Color(0.16, 0.13, 0.11)
const COLOR_FRAME := Color(0.3, 0.29, 0.28)

## Wall colours, picked per building. Tall glass towers use the last two.
const WALLS: Array[Color] = [
	Color(0.62, 0.6, 0.56), Color(0.7, 0.66, 0.58), Color(0.56, 0.56, 0.57), Color(0.66, 0.58, 0.5),
	Color(0.72, 0.7, 0.66), Color(0.5, 0.5, 0.52), Color(0.63, 0.52, 0.47), Color(0.6, 0.63, 0.62),
]
const GLASS_TOWERS: Array[Color] = [Color(0.3, 0.37, 0.43), Color(0.26, 0.3, 0.34)]
const GLASS_TOWER_FROM := 90.0
## Surface textures from Jacob's packs, shrunk and greyed by tools so they
## only add detail. Vertex alpha picks which the shader uses.
const TEXTURES: Array[StringName] = [&"wall_brick", &"wall_brick_red", &"wall_plaster", &"wall_concrete", &"wall_tiles",
	&"wall_stone", &"roof", &"floor_wood", &"floor_tiles", &"floor_stone", &"floor_carpet"]
const KIND_ROOF := 0.2
const KIND_ROOM_WALL := 0.4
const KIND_FLOOR := 0.6
const COLOR_ROOF := Color(0.3, 0.3, 0.31)
const INTERIOR_WALLS: Array[Color] = [
	Color(0.78, 0.76, 0.7), Color(0.7, 0.74, 0.7), Color(0.8, 0.72, 0.62), Color(0.66, 0.7, 0.76), Color(0.74, 0.68, 0.66),
]
const INTERIOR_FLOORS: Array[Color] = [
	Color(0.42, 0.36, 0.3), Color(0.5, 0.5, 0.48), Color(0.36, 0.38, 0.4), Color(0.55, 0.47, 0.38),
]

static var _bytes := PackedByteArray()
## Chunk key -> [offset, building count].
static var _table := {}
static var _shader: Shader


## A body holding every building in a terrain chunk, or null if it has none.
static func build(key: Vector2i) -> StaticBody3D:
	load_data()
	if not _table.has(key):
		return null
	var fronts: Array[Dictionary] = []
	var roofs: Array[Dictionary] = []
	var mesh := _mesh(key, true, fronts, roofs)
	var body := StaticBody3D.new()
	body.name = "Buildings"
	# Every building's door, for Interiors to hang signs on and furnish behind.
	body.set_meta(&"fronts", fronts)
	# Every roof low enough to climb to, for RoofWays to put pipes up to.
	body.set_meta(&"roofs", roofs)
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
		instance.mesh = _mesh(FAR_KEY, false, [])
		instance.material_override = material(hole_radius)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## The outline on the ground of every building in a chunk, for the map.
static func outlines(key: Vector2i) -> Array[PackedVector2Array]:
	load_data()
	var found: Array[PackedVector2Array] = []
	if not _table.has(key):
		return found
	var at: int = _table[key][0]
	for building in _table[key][1]:
		var bytes := _bytes[at + 9] * 8
		found.append(_bytes.slice(at + HEADER_BYTES, at + HEADER_BYTES + bytes).to_vector2_array())
		at += HEADER_BYTES + bytes
	return found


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
uniform sampler2D wall_brick : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_brick_red : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_plaster : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_concrete : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_tiles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D wall_stone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_wood : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_tiles : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_stone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D floor_carpet : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ground_heights : filter_nearest, repeat_disable;
// The land's grid: which sample is at the world's origin, and metres apart.
uniform vec3 ground_grid;
varying vec3 world;
varying vec3 facing;
varying vec3 outward;
varying flat float pick;
// Walls start this far under the lowest ground their building stands on.
const float BURIED = 2.0;
float ground_at(vec2 place) {
	vec2 at = place / ground_grid.z + ground_grid.xy;
	ivec2 cell = ivec2(floor(at));
	vec2 part = at - vec2(cell);
	float a = texelFetch(ground_heights, cell, 0).r;
	float b = texelFetch(ground_heights, cell + ivec2(1, 0), 0).r;
	float c = texelFetch(ground_heights, cell + ivec2(0, 1), 0).r;
	float d = texelFetch(ground_heights, cell + ivec2(1, 1), 0).r;
	return mix(mix(a, b, part.x), mix(c, d, part.x), part.y);
}
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	outward = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	facing = abs(outward);
	// The same for every corner of a building, so each keeps one material.
	pick = fract(dot(COLOR.rgb, vec3(37.0, 57.0, 91.0)));
}
void fragment() {
	if (distance(world.xz, hole_centre.xz) < hole_radius) { discard; }
	// Alpha says what the surface is: 1 outside wall, 0.2 roof, 0.4 room
	// wall, 0.6 room floor, anything else plain. The textures are mid grey
	// on average, so they add detail without changing the colours.
	float kind = COLOR.a;
	float outside = step(0.9, kind);
	vec3 detail = vec3(0.5);
	if (kind > 0.9) {
		vec2 uv = UV / 2.4;
		if (pick < 0.2) { detail = texture(wall_brick, uv).rgb; }
		else if (pick < 0.32) { detail = texture(wall_brick_red, uv).rgb; }
		else if (pick < 0.52) { detail = texture(wall_plaster, uv / 1.5).rgb; }
		else if (pick < 0.7) { detail = texture(wall_concrete, uv / 1.5).rgb; }
		else if (pick < 0.88) { detail = texture(wall_tiles, uv).rgb; }
		else { detail = texture(wall_stone, uv).rgb; }
	} else if (kind > 0.5) {
		vec2 uv = world.xz / 2.2;
		if (pick < 0.35) { detail = texture(floor_wood, uv).rgb; }
		else if (pick < 0.65) { detail = texture(floor_tiles, uv).rgb; }
		else if (pick < 0.9) { detail = texture(floor_stone, uv).rgb; }
		else { detail = texture(floor_carpet, uv / 1.4).rgb; }
	} else if (kind > 0.3) {
		vec2 uv = facing.x > facing.z ? world.zy : world.xy;
		detail = mix(vec3(0.5), texture(wall_concrete, uv / 2.5).rgb, 0.5);
	} else if (kind > 0.1) {
		detail = texture(roof, world.xz / 4.0).rgb;
	}
	// Storeys are counted from the lowest ground the building stands on, and
	// a window shows only if all of it is clear of the ground beside it.
	vec2 storey_uv = vec2(UV.x, UV.y - BURIED) / 3.2;
	vec2 cell = fract(storey_uv);
	vec2 pane = floor(storey_uv);
	float chance = fract(sin(dot(pane, vec2(12.9898, 78.233))) * 43758.5453);
	float above = world.y - ground_at(world.xz);
	// Each bay goes by the ground at its middle, so none is half shop.
	vec2 bay_middle = world.xz + vec2(-outward.z, outward.x) * (0.5 - cell.x) * 3.2;
	float storey_above = world.y - cell.y * 3.2 - ground_at(bay_middle);
	// Only upright walls have windows: not canopies, nor what is buried.
	float windowed = outside * step(facing.y, 0.5) * step(-0.6, storey_above);
	float shopfront = step(storey_above, 1.0) * windowed;
	float footing = outside * step(facing.y, 0.5) * step(above, 0.45);
	vec4 hole = mix(vec4(0.18, 0.82, 0.3, 0.8), vec4(0.07, 0.93, 0.1, 0.74), shopfront);
	float opening = step(hole.x - 0.035, cell.x) * step(cell.x, hole.y + 0.035) * step(hole.z - 0.035, cell.y) * step(cell.y, hole.w + 0.035) * windowed;
	float glass = step(hole.x, cell.x) * step(cell.x, hole.y) * step(hole.z, cell.y) * step(cell.y, hole.w) * windowed;
	glass *= 1.0 - step(abs(cell.x - 0.5), 0.012) * (1.0 - shopfront);
	float sill = step(hole.z - 0.075, cell.y) * step(cell.y, hole.z - 0.035) * step(hole.x - 0.06, cell.x) * step(cell.x, hole.y + 0.06) * windowed * (1.0 - shopfront);
	float fascia = step(0.8, cell.y) * step(cell.y, 0.97) * shopfront;
	float band = step(cell.y, 0.035) * windowed * (1.0 - shopfront);
	float lit = step(0.82, chance);
	// Glass darkens towards the foot, as if the sky showed in the top of it,
	// and some rooms have blinds drawn.
	vec3 window = mix(vec3(0.07, 0.09, 0.12), vec3(0.2, 0.26, 0.33), smoothstep(hole.z, hole.w, cell.y));
	window = mix(window, vec3(0.5, 0.48, 0.42), step(chance, 0.14) * step(0.45 + chance, cell.y) * (1.0 - shopfront));
	window = mix(window, vec3(0.75, 0.68, 0.45), lit * 0.6);
	vec3 wall = COLOR.rgb * detail * 2.0;
	vec3 trim = mix(wall * 0.45, vec3(0.62, 0.61, 0.58) * detail * 2.0, step(0.5, pick));
	wall = mix(wall, wall * 0.78, band);
	wall = mix(wall, wall * 0.6, shopfront);
	wall = mix(wall, trim, max(opening, sill));
	wall = mix(wall, vec3(0.3, 0.3, 0.29) * detail * 2.0, footing);
	// Each shop's fascia has its own colour.
	vec3 sign_color = 0.22 + 0.26 * fract(vec3(chance * 7.3, chance * 13.7 + pick, chance * 29.1 + pick * 3.0));
	wall = mix(wall, sign_color * mix(0.8, 1.0, detail.r), fascia);
	glass *= 1.0 - footing;
	ALBEDO = mix(wall, window, glass);
	EMISSION = vec3(0.75, 0.62, 0.38) * lit * glass * 0.18;
	SPECULAR = mix(0.5, 0.9, glass);
	ROUGHNESS = mix(0.95, 0.12, glass);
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
	for texture in TEXTURES:
		made.set_shader_parameter(texture, load("res://assets/textures/%s.png" % texture))
	made.set_shader_parameter(&"ground_heights", Terrain.height_texture())
	made.set_shader_parameter(&"ground_grid", Vector3(Terrain.ORIGIN.x, Terrain.ORIGIN.y, Terrain.CELL))
	return made


static func _mesh(key: Vector2i, near: bool, fronts: Array[Dictionary], roofs: Array[Dictionary] = []) -> ArrayMesh:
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
		var occupant := _bytes[at + 10]
		var flags := _bytes[at + 11]
		var door_edge := _bytes[at + 12]
		var room := Vector3(_bytes.decode_float(at + 14), _bytes.decode_float(at + 18), _bytes.decode_float(at + 22))
		var outline := PackedVector2Array()
		for index in corners:
			var point := at + HEADER_BYTES + index * 8
			outline.append(Vector2(_bytes.decode_float(point), _bytes.decode_float(point + 4)))
		at += HEADER_BYTES + corners * 8
		var enterable := flags & 1 != 0
		if near and top - base - BURIED <= RoofWays.TALLEST:
			roofs.append({"id": Vector3i(key.x, key.y, building), "outline": outline, "top": top,
				"occupant": occupant, "door_edge": door_edge})

		var wall := WALLS[look % WALLS.size()]
		if top - base > GLASS_TOWER_FROM:
			wall = GLASS_TOWERS[look % GLASS_TOWERS.size()]
		wall = wall * (0.9 + 0.2 * float(look >> 3 & 7) / 7.0)
		wall.a = 1.0
		var height := top - base
		var along := 0.0
		for index in corners:
			var a := outline[index]
			var b := outline[(index + 1) % corners]
			var length := a.distance_to(b)
			var side := (b - a) / maxf(length, 0.001)
			# Outlines run anticlockwise on the map, so outside is to the right.
			var out := Vector3(side.y, 0.0, -side.x)
			var from := Vector3(a.x, base, a.y)
			var step := Vector3(side.x, 0.0, side.y)
			if near and index == door_edge:
				var middle := length / 2
				var threshold := room.z if enterable else Terrain.height_at(a.x + side.x * middle + out.x * 0.6, a.y + side.y * middle + out.z * 0.6) + 0.05
				var sill := threshold - base
				var left := middle - DOOR_WIDTH / 2
				var right := middle + DOOR_WIDTH / 2
				_wall(vertices, normals, colors, uvs, from, step, out, 0.0, left, 0.0, height, wall, along)
				_wall(vertices, normals, colors, uvs, from, step, out, right, length, 0.0, height, wall, along)
				_wall(vertices, normals, colors, uvs, from, step, out, left, right, sill + DOOR_HEIGHT, height, wall, along)
				_wall(vertices, normals, colors, uvs, from, step, out, left, right, 0.0, sill, Color(COLOR_FRAME, 0.0), along)
				var centre := Vector3(a.x + side.x * middle, threshold, a.y + side.y * middle)
				var storeys := 1
				if enterable and top - threshold >= ROOM_HEIGHT * 2 + 0.4 and room.x >= UPSTAIRS_MIN_WIDTH and room.y >= UPSTAIRS_MIN_DEPTH:
					storeys = 2
				if enterable:
					_room(vertices, normals, colors, uvs, centre, step, -out, room.x, room.y, look, storeys)
					_ramp(vertices, normals, colors, uvs, centre, step, out)
				else:
					# A shut door, set a little into the wall.
					_wall(vertices, normals, colors, uvs, from - out * 0.12, step, out, left, right, sill, sill + DOOR_HEIGHT, Color(COLOR_DOOR, 0.0), along)
				fronts.append({"id": Vector3i(key.x, key.y, building), "door": centre, "along": step, "out": out,
					"occupant": occupant, "wealth": flags >> 1 & 3, "tidy": flags & 8 != 0, "enterable": enterable,
					"width": room.x, "depth": room.y, "look": look, "height": top - threshold, "storeys": storeys})
			else:
				_wall(vertices, normals, colors, uvs, from, step, out, 0.0, length, 0.0, height, wall, along)
			along += length
		var roof := Color(COLOR_ROOF, KIND_ROOF)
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


## A rectangle of wall: from `from` it runs along `step` between two
## distances and up between two heights, facing `out`.
static func _wall(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		from: Vector3, step: Vector3, out: Vector3, start: float, end: float, low: float, high: float, color: Color, along: float) -> void:
	if end - start < 0.01 or high - low < 0.01:
		return
	for corner: Vector2 in [Vector2(start, low), Vector2(start, high), Vector2(end, high), Vector2(start, low), Vector2(end, high), Vector2(end, low)]:
		vertices.append(from + step * corner.x + Vector3.UP * corner.y)
		normals.append(out)
		colors.append(color)
		uvs.append(Vector2(along + corner.x, corner.y))


## The shell of a room behind a door: floor, ceiling and walls, with the
## doorway left open in the front. `centre` is the middle of the threshold.
## With two storeys the walls run up through both, and the floor between
## them has a hole over where Interiors puts the stair.
static func _room(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		centre: Vector3, step: Vector3, inward: Vector3, width: float, depth: float, look: int, storeys: int) -> void:
	var paint := Color(INTERIOR_WALLS[look % INTERIOR_WALLS.size()], KIND_ROOM_WALL)
	var floor_color := Color(INTERIOR_FLOORS[(look >> 2) % INTERIOR_FLOORS.size()], KIND_FLOOR)
	var ceiling_color := Color(0.8, 0.8, 0.78, 0.0)
	var front := centre + inward * ROOM_INSET - step * width / 2
	var back := front + inward * depth
	var half_door := DOOR_WIDTH / 2
	var top := ROOM_HEIGHT * storeys
	# Front wall either side of the doorway and over it, then the other three.
	_wall(vertices, normals, colors, uvs, front, step, inward, 0.0, width / 2 - half_door, 0.0, top, paint, 0.0)
	_wall(vertices, normals, colors, uvs, front, step, inward, width / 2 + half_door, width, 0.0, top, paint, 0.0)
	_wall(vertices, normals, colors, uvs, front, step, inward, width / 2 - half_door, width / 2 + half_door, DOOR_HEIGHT, top, paint, 0.0)
	_wall(vertices, normals, colors, uvs, back, step, -inward, 0.0, width, 0.0, top, paint, 0.0)
	_wall(vertices, normals, colors, uvs, front, inward, step, 0.0, depth, 0.0, top, paint, 0.0)
	_wall(vertices, normals, colors, uvs, front + step * width, inward, -step, 0.0, depth, 0.0, top, paint, 0.0)
	# The door frame through the thickness of the outer wall.
	for side: float in [-1.0, 1.0]:
		_wall(vertices, normals, colors, uvs, centre + step * half_door * side - inward * 0.02, inward, -step * side, 0.0, ROOM_INSET + 0.02, 0.0, DOOR_HEIGHT, Color(COLOR_FRAME, 0.0), 0.0)
	_slab(vertices, normals, colors, uvs, front, step, inward, Rect2(0, 0, width, depth), Vector3.UP, floor_color)
	_slab(vertices, normals, colors, uvs, front + Vector3.UP * top, step, inward, Rect2(0, 0, width, depth), Vector3.DOWN, ceiling_color)
	if storeys == 2:
		# The floor between, in three pieces around the stairwell, with a
		# ceiling just under it and the edge of the hole closed off.
		var pieces: Array[Rect2] = [
			Rect2(0, 0, width, STAIRWELL_START), Rect2(STAIR_WIDTH, STAIRWELL_START, width - STAIR_WIDTH, STAIR_END - STAIRWELL_START),
			Rect2(0, STAIR_END, width, depth - STAIR_END)]
		for piece in pieces:
			_slab(vertices, normals, colors, uvs, front + Vector3.UP * ROOM_HEIGHT, step, inward, piece, Vector3.UP, floor_color)
			_slab(vertices, normals, colors, uvs, front + Vector3.UP * (ROOM_HEIGHT - SLAB), step, inward, piece, Vector3.DOWN, ceiling_color)
		var low := ROOM_HEIGHT - SLAB
		_wall(vertices, normals, colors, uvs, front + inward * STAIRWELL_START, step, inward, 0.0, STAIR_WIDTH, low, ROOM_HEIGHT, ceiling_color, 0.0)
		_wall(vertices, normals, colors, uvs, front + step * STAIR_WIDTH, inward, -step, STAIRWELL_START, STAIR_END, low, ROOM_HEIGHT, ceiling_color, 0.0)
	# The threshold between the street and the floor.
	var sill_a := centre - step * half_door - inward * 0.05
	for corner: Vector3 in [sill_a, sill_a + step * DOOR_WIDTH, sill_a + step * DOOR_WIDTH + inward * 0.4, sill_a, sill_a + step * DOOR_WIDTH + inward * 0.4, sill_a + inward * 0.4]:
		vertices.append(corner)
		normals.append(Vector3.UP)
		colors.append(Color(COLOR_FRAME, 0.0))
		uvs.append(Vector2.ZERO)


## A flat piece of floor or ceiling: `area` is measured from `origin`, x
## along `step` and y along `inward`.
static func _slab(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		origin: Vector3, step: Vector3, inward: Vector3, area: Rect2, normal: Vector3, color: Color) -> void:
	var a := origin + step * area.position.x + inward * area.position.y
	var b := a + step * area.size.x
	var c := b + inward * area.size.y
	var d := a + inward * area.size.y
	for corner: Vector3 in [a, b, c, a, c, d]:
		vertices.append(corner)
		normals.append(normal)
		colors.append(color)
		uvs.append(Vector2.ZERO)


## A ramp from the street up to a doorway. A room's floor stands a little
## above the ground outside, and nobody can step up that; the ramp runs
## from the threshold out to wherever the ground is.
static func _ramp(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		centre: Vector3, step: Vector3, out: Vector3) -> void:
	var half := DOOR_WIDTH / 2 + RAMP_WIDER
	var probe := centre + out * 1.2
	var rise := absf(centre.y - Terrain.height_at(probe.x, probe.z))
	var reach := clampf(rise * RAMP_RUN, RAMP_SHORTEST, RAMP_LONGEST)
	var top_left := centre - step * half - out * 0.02
	var top_right := centre + step * half - out * 0.02
	var foot_left := top_left + out * reach
	var foot_right := top_right + out * reach
	# The foot is sunk a little, so it never stands proud of the ground.
	foot_left.y = Terrain.height_at(foot_left.x, foot_left.z) - 0.04
	foot_right.y = Terrain.height_at(foot_right.x, foot_right.z) - 0.04
	var slope := (top_right - top_left).cross(foot_left - top_left).normalized()
	if slope.y < 0.0:
		slope = -slope
	var color := Color(COLOR_FRAME, 0.0)
	var under_left := Vector3(top_left.x, foot_left.y, top_left.z)
	var under_right := Vector3(top_right.x, foot_right.y, top_right.z)
	var faces := [
		[top_left, top_right, foot_right, slope], [top_left, foot_right, foot_left, slope],
		[top_left, foot_left, under_left, -step], [top_right, under_right, foot_right, step]]
	for face: Array in faces:
		for index in 3:
			vertices.append(face[index])
			normals.append(face[3])
			colors.append(color)
			uvs.append(Vector2.ZERO)
