class_name Streets
extends RefCounted
## Chongqing's real roads and bridges, read from assets/chongqing/roads.bin
## (made by tools/make_chongqing.py from OpenStreetMap data) and turned into
## road surfaces one terrain chunk at a time.
##
## A road is a run of points down its middle, each with a height and the
## direction across the road. Ground roads are a strip of asphalt lying on
## the graded land, with lane lines and pavements. Bridges are a deck with
## sides, parapets and piers. Tunnels are a tube with a portal at each mouth.
## Footpaths and stair streets are narrow paved strips.

const DATA := "res://assets/chongqing/roads.bin"
const FAR_KEY := Vector2i(32767, 32767)
const POINT_BYTES := 24
const LIFT := 0.08
const DECK_DEPTH := 1.2
const PARAPET_HEIGHT := 1.0
const PIER_EVERY := 4
## A ground road this far above the land beside it gets a retaining wall,
## and with a longer drop than RAIL_FROM, a parapet along the top of it.
const WALL_FROM := 0.8
const RAIL_FROM := 2.5
const PIER_WIDTH := 2.2
const PIER_MIN_HEIGHT := 4.0

const TUBE_HEIGHT := 5.5
const ROOF_REACH := 10.0
const PORTAL_REACH := 14.0
const PORTAL_RISE := 8.0
## The least concrete over the mouth, how far the wings stand above the
## hill behind them, and how many lengths each wing is built in.
const PORTAL_CROWN := 1.4
const PORTAL_PARAPET := 0.7
const PORTAL_PARTS := 4
const PORTAL_LEAST := 1.2
const KERB_HEIGHT := 0.14
const PAVEMENT_WIDTH := 2.0
## Sides of the round end put on each run of road.
const CAP_SLICES := 10
const FOOT_DECK_DEPTH := 0.5
const FOOT_PIER_WIDTH := 0.8
## Road classes up to this one (motorway, trunk) have no pavements.
const LAST_FAST_ROAD := 1

## Bits of a run's flags, and of each point's marks.
const BRIDGE := 1
const TUNNEL := 2
const STEPS := 4
const FOOT := 8
const TWO_WAY := 16
const OPEN := 1
const TUBE := 2
const ROOFED := 4
## A ground road or path carried over an open road, so it needs a deck there.
const DECKED := 8
## Another road lies level against this edge, so nothing stands between them.
const SHARED_LEFT := 16
const SHARED_RIGHT := 32
## A pier here would stand in a road below.
const NO_PIER := 64
## Above those, four bits each: metres of clear ground to the left and right.
const ROOM_LEFT_AT := 7
const ROOM_RIGHT_AT := 11

## What the shader paints on a surface, carried in vertex alpha.
const PAINT_NONE := 0.0
const PAINT_TUBE_WALL := 0.06
const PAINT_TUBE_ROOF := 0.09
## How far up a tunnel wall the sloped haunch begins, as a share of its
## height, and how far in the haunch reaches at most.
const TUBE_SHOULDER := 0.62
const TUBE_HAUNCH := 2.2
const PAINT_STEPS := 0.25
const PAINT_ONE_WAY := 0.5
const PAINT_TWO_WAY := 1.0

const COLOR_ASPHALT := Color(0.15, 0.15, 0.17)
const COLOR_DECK := Color(0.2, 0.2, 0.22)
const COLOR_CONCRETE := Color(0.4, 0.4, 0.39)
const COLOR_PAVING := Color(0.39, 0.385, 0.37)
const COLOR_KERB := Color(0.44, 0.44, 0.43)
## Over a tunnel mouth, the colour of the worn earth beside a road.
const COLOR_EARTH := Color(0.3, 0.28, 0.24)
const COLOR_TUBE := Color(0.34, 0.33, 0.31)

static var _bytes := PackedByteArray()
## Chunk key -> [offset, run count].
static var _table := {}
static var _material: ShaderMaterial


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
		found.append({"bridge": _bytes[at + 1] & BRIDGE != 0, "tunnel": _bytes[at + 1] & TUNNEL != 0,
			"foot": _bytes[at + 1] & FOOT != 0, "half_width": _bytes.decode_float(at + 2), "points": points})
		at += 8 + count * POINT_BYTES
	return found


static func _load() -> void:
	if not _bytes.is_empty():
		return
	_bytes = FileAccess.get_file_as_bytes(DATA)
	var shader := Shader.new()
	# UV is metres from the middle of the road and metres along it.
	shader.code = """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D paving : filter_linear_mipmap_anisotropic, repeat_enable;
void fragment() {
	// Both sides are drawn, and each is lit as the side it was built to
	// be: a road seen from above is lit from above whichever way it winds.
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// Mid-grey textures over the road's own colour: slabs on pavements and
	// paths (the paler surfaces), tarmac on the carriageway.
	float pale = smoothstep(0.34, 0.375, dot(COLOR.rgb, vec3(0.333)));
	vec3 color = COLOR.rgb * mix(texture(tarmac, UV / 4.0).rgb, texture(paving, UV / 2.0).rgb, pale) * 2.0;
	float paint = COLOR.a;
	float side = abs(UV.x);
	if (paint > 0.4) {
		float dash = step(fract(UV.y / 9.0), 0.45);
		float nearest_lane = abs(mod(side + 1.75, 3.5) - 1.75);
		if (paint > 0.9) {
			// Two-way: a solid yellow middle line and dashed lane lines.
			color = mix(color, vec3(0.8, 0.68, 0.2), step(side, 0.09));
			color = mix(color, vec3(0.78), step(nearest_lane, 0.07) * step(2.0, side) * dash);
		} else {
			// One-way: a dashed line down the middle.
			color = mix(color, vec3(0.78), step(side, 0.07) * dash);
		}
	} else if (paint > 0.1) {
		color *= mix(1.0, 0.55, step(fract(UV.y / 0.45), 0.2));
	} else if (paint > 0.04) {
		// Tunnel lining. Lamps run down the middle of the roof and light
		// the walls in pools; the foot of each wall is tiled, under a
		// yellow band.
		vec3 lamp_light = vec3(1.0, 0.85, 0.55);
		float pool = 0.55 + 0.45 * cos(UV.y / 6.0 * 6.2832);
		if (paint < 0.075) {
			vec2 tile = fract(vec2(UV.y / 0.6, UV.x / 0.4));
			float grout = clamp(step(tile.x, 0.05) + step(tile.y, 0.08), 0.0, 1.0);
			vec3 tiles = vec3(0.7, 0.72, 0.68) * (1.0 - 0.3 * grout);
			color = mix(color, tiles, step(UV.x, 1.6));
			color = mix(color, vec3(0.75, 0.58, 0.12), step(1.6, UV.x) * step(UV.x, 1.78));
			EMISSION = color * lamp_light * pool * 0.35;
		} else {
			float lamp = step(abs(UV.x), 0.3) * step(fract(UV.y / 6.0 + 0.25), 0.5);
			EMISSION = mix(color * lamp_light * pool * 0.2, lamp_light * 2.5, lamp);
		}
	}
	ALBEDO = color;
	ROUGHNESS = 0.95;
}
"""
	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter(&"tarmac", load("res://assets/textures/wall_concrete.png"))
	_material.set_shader_parameter(&"paving", load("res://assets/textures/paving.png"))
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
	var uvs := PackedVector2Array()
	var at: int = _table[key][0]
	for run in _table[key][1]:
		var kind := _bytes[at]
		var flags := _bytes[at + 1]
		var bridge := flags & BRIDGE != 0
		var foot := flags & FOOT != 0
		var half_width := _bytes.decode_float(at + 2)
		var count := _bytes.decode_u16(at + 6)
		# What the road shader paints on the surface, carried in alpha.
		var paint := PAINT_NONE
		if flags & STEPS != 0:
			paint = PAINT_STEPS
		elif not foot:
			paint = PAINT_TWO_WAY if flags & TWO_WAY != 0 else PAINT_ONE_WAY
		var surface := COLOR_PAVING if foot else (COLOR_DECK if bridge else COLOR_ASPHALT)
		surface.a = paint
		var paved := detailed and not foot and not bridge and kind > LAST_FAST_ROAD and half_width >= 3.0
		var tube_height := TUBE_HEIGHT
		# A wider road sits a hair higher, so overlapping roads never flicker.
		var lift := LIFT + half_width * 0.004
		var left := Vector3.ZERO
		var right := Vector3.ZERO
		var out := Vector3.ZERO
		var was := 0
		var along := 0.0
		# The road's middle line first, so each cross-section can face the
		# way the road runs through it and the surface shades smoothly.
		var middles := PackedVector3Array()
		for index in count:
			var point := at + 8 + index * POINT_BYTES
			middles.append(Vector3(_bytes.decode_float(point), _bytes.decode_float(point + 4) + lift, _bytes.decode_float(point + 8)))
		var facing := Vector3.UP
		for index in count:
			var point := at + 8 + index * POINT_BYTES
			var middle := middles[index]
			var next_out := Vector3(_bytes.decode_float(point + 12), 0.0, _bytes.decode_float(point + 16))
			var marks := int(_bytes.decode_float(point + 20))
			var next_left := middle - next_out * half_width
			var next_right := middle + next_out * half_width
			var forward := middles[mini(index + 1, count - 1)] - middles[maxi(index - 1, 0)]
			var next_facing := next_out.cross(forward).normalized()
			if next_facing.y < 0.0:
				next_facing = -next_facing
			if next_facing.y < 0.7:
				# Too steep to be real: two points all but on top of each other.
				next_facing = Vector3.UP
			if not foot and not bridge and (index == 0 or index == count - 1):
				# A round end, so roads meet at a junction or a bend
				# without a wedge of bare ground between them.
				_cap(vertices, normals, colors, uvs, middle, half_width, Color(surface, PAINT_NONE), next_facing)
			if index > 0:
				var step := ((left + right) / 2).distance_to(middle)
				var open := (marks | was) & OPEN != 0
				# No lane lines through a junction.
				var shown := Color(surface, PAINT_NONE) if open and not foot else surface
				_strip(vertices, normals, colors, uvs, left, right, next_right, next_left, shown, half_width, along, step, facing, next_facing)
				var tube := marks & was & TUBE != 0
				if tube:
					var up := Vector3.UP * tube_height
					_tube(vertices, normals, colors, uvs, left, right, next_left, next_right, out, next_out, half_width, tube_height, along, step)
					if marks & was & ROOFED != 0:
						# Over a tunnel mouth the land is holed; this is what is stood on there.
						var over := up + Vector3.UP * 0.4
						# It stops short of any road alongside.
						var wide_left := minf(ROOF_REACH, _room(marks, was, ROOM_LEFT_AT))
						var wide_right := minf(ROOF_REACH, _room(marks, was, ROOM_RIGHT_AT))
						var slab := [left - out * wide_left + over, right + out * wide_right + over,
							next_right + next_out * wide_right + over, next_left - next_out * wide_left + over]
						_quad(vertices, normals, colors, uvs, slab[0], slab[1], slab[2], slab[3], COLOR_EARTH)
						# Banked down to the land at its edges, so there is no
						# seeing in under it.
						_wall(vertices, normals, colors, uvs, slab[0], slab[3], COLOR_EARTH)
						_wall(vertices, normals, colors, uvs, slab[2], slab[1], COLOR_EARTH)
				elif (marks ^ was) & TUBE != 0 and detailed:
					_portal(vertices, normals, colors, uvs, middle if marks & TUBE != 0 else (left + right) / 2,
						next_out if marks & TUBE != 0 else out, half_width, tube_height,
						_room(marks, was, ROOM_LEFT_AT), _room(marks, was, ROOM_RIGHT_AT))
				var shares_left := (marks | was) & SHARED_LEFT != 0
				var shares_right := (marks | was) & SHARED_RIGHT != 0
				var decked := not bridge and not tube and (marks | was) & DECKED != 0
				var paves_left := paved and not open and not tube and not shares_left
				var paves_right := paved and not open and not tube and not shares_right
				if paves_left:
					_pavement(vertices, normals, colors, uvs, left, next_left, -out, -next_out)
				if paves_right:
					_pavement(vertices, normals, colors, uvs, right, next_right, out, next_out)
				if not bridge and not tube and not decked and detailed:
					# Where the land falls away beside a road, a retaining wall,
					# out at the far edge of the pavement if there is one.
					var wide_left := PAVEMENT_WIDTH if paves_left else 0.0
					var wide_right := PAVEMENT_WIDTH if paves_right else 0.0
					_wall(vertices, normals, colors, uvs, left - out * wide_left, next_left - next_out * wide_left, COLOR_CONCRETE,
						not open and not foot and not shares_left)
					_wall(vertices, normals, colors, uvs, next_right + next_out * wide_right, right + out * wide_right, COLOR_CONCRETE,
						not open and not foot and not shares_right)
				if bridge or decked:
					var drop := Vector3.DOWN * (DECK_DEPTH if not foot else FOOT_DECK_DEPTH)
					_quad(vertices, normals, colors, uvs, left + drop, left, next_left, next_left + drop, COLOR_CONCRETE)
					_quad(vertices, normals, colors, uvs, right, right + drop, next_right + drop, next_right, COLOR_CONCRETE)
					_quad(vertices, normals, colors, uvs, right + drop, left + drop, next_left + drop, next_right + drop, COLOR_CONCRETE)
					if detailed and not open:
						var rise := Vector3.UP * PARAPET_HEIGHT
						if not shares_left:
							_quad(vertices, normals, colors, uvs, left, left + rise, next_left + rise, next_left, COLOR_CONCRETE)
						if not shares_right:
							_quad(vertices, normals, colors, uvs, right + rise, right, next_right, next_right + rise, COLOR_CONCRETE)
				along += step
			if bridge and index % PIER_EVERY == PIER_EVERY / 2 and marks & NO_PIER == 0:
				_pier(vertices, normals, colors, uvs, middle + Vector3.DOWN * DECK_DEPTH, PIER_WIDTH if not foot else FOOT_PIER_WIDTH)
			left = next_left
			right = next_right
			out = next_out
			facing = next_facing
			was = marks
		at += 8 + count * POINT_BYTES
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A length of road surface. UV carries metres from the middle and metres
## along, for the shader to paint lines by.
static func _strip(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		left: Vector3, right: Vector3, next_right: Vector3, next_left: Vector3, color: Color,
		half_width: float, along: float, step: float, facing: Vector3, next_facing: Vector3) -> void:
	var corners := [left, right, next_right, left, next_right, next_left]
	var across := [-half_width, half_width, half_width, -half_width, half_width, -half_width]
	var run := [along, along, along + step, along, along + step, along + step]
	var faces := [facing, facing, next_facing, facing, next_facing, next_facing]
	for index in 6:
		vertices.append(corners[index])
		normals.append(faces[index])
		colors.append(color)
		uvs.append(Vector2(across[index], run[index]))


## A disc of road surface at the end of a run, lying in the road's own slope.
static func _cap(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		centre: Vector3, radius: float, color: Color, facing: Vector3) -> void:
	for slice in CAP_SLICES:
		var from := TAU * slice / CAP_SLICES
		var to := TAU * (slice + 1) / CAP_SLICES
		for spoke: Vector3 in [Vector3.ZERO, Vector3(cos(to), 0, sin(to)) * radius, Vector3(cos(from), 0, sin(from)) * radius]:
			vertices.append(centre + spoke + Vector3.DOWN * spoke.dot(facing) / facing.y)
			normals.append(facing)
			colors.append(color)
			uvs.append(Vector2.ZERO)


## A raised pavement along one edge of a road.
static func _pavement(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		edge: Vector3, next_edge: Vector3, out: Vector3, next_out: Vector3) -> void:
	var up := Vector3.UP * KERB_HEIGHT
	var far := edge + out * PAVEMENT_WIDTH
	var next_far := next_edge + next_out * PAVEMENT_WIDTH
	_quad(vertices, normals, colors, uvs, edge, edge + up, next_edge + up, next_edge, COLOR_KERB)
	_quad(vertices, normals, colors, uvs, edge + up, far + up, next_far + up, next_edge + up, COLOR_PAVING)
	_quad(vertices, normals, colors, uvs, far + up, far, next_far, next_far + up, COLOR_KERB)


## The least clear ground to one side at either end of a length of road.
static func _room(marks: int, was: int, at: int) -> float:
	return minf((marks >> at) & 15, (was >> at) & 15)


## The concrete face around a tunnel mouth: a panel either side and one above.
static func _portal(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		middle: Vector3, out: Vector3, half_width: float, tube_height: float, room_left: float, room_right: float) -> void:
	var low := Vector3.DOWN * 2.0
	var lintel := Vector3.UP * tube_height
	var crown := tube_height + PORTAL_CROWN
	# Each wing is only as tall as the hill behind it and stops where the
	# hill has come down to the road, so nothing stands up on its own.
	# Nor does it reach into a road alongside.
	for side: float in [-1.0, 1.0]:
		var reach := minf(PORTAL_REACH, room_left if side < 0.0 else room_right)
		if reach < 0.5:
			continue
		var inner: Vector3 = middle + out * half_width * side
		var hill_inner := Terrain.height_at(inner.x, inner.z) + PORTAL_PARAPET - inner.y
		for part in PORTAL_PARTS:
			var outer: Vector3 = middle + out * (half_width + reach * (part + 1) / PORTAL_PARTS) * side
			var hill_outer := Terrain.height_at(outer.x, outer.z) + PORTAL_PARAPET - outer.y
			# Level-topped lengths that step down with the hill.
			var top := clampf(maxf(hill_inner, hill_outer), 0.0, tube_height + PORTAL_RISE)
			if part == 0:
				top = maxf(top, crown)
			elif top < PORTAL_LEAST:
				break
			_quad(vertices, normals, colors, uvs, inner + low, inner + Vector3.UP * top, outer + Vector3.UP * top, outer + low, COLOR_CONCRETE)
			inner = outer
			hill_inner = hill_outer
	var a := middle - out * half_width
	var b := middle + out * half_width
	var over_a := maxf(crown, minf(Terrain.height_at(a.x, a.z) + PORTAL_PARAPET - a.y, tube_height + PORTAL_RISE))
	var over_b := maxf(crown, minf(Terrain.height_at(b.x, b.z) + PORTAL_PARAPET - b.y, tube_height + PORTAL_RISE))
	_quad(vertices, normals, colors, uvs, a + lintel, a + Vector3.UP * over_a, b + Vector3.UP * over_b, b + lintel, COLOR_CONCRETE)


## One length of tunnel lining: two walls, a sloped haunch above each, and
## the roof between. UV carries metres up the wall (or from the middle of
## the roof) and metres along, for the shader's tiles and lamps.
static func _tube(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		left: Vector3, right: Vector3, next_left: Vector3, next_right: Vector3, out: Vector3, next_out: Vector3,
		half_width: float, height: float, along: float, step: float) -> void:
	var shoulder := height * TUBE_SHOULDER
	var haunch := minf(half_width * 0.45, TUBE_HAUNCH)
	var wall := Color(COLOR_TUBE, PAINT_TUBE_WALL)
	var roof := Color(COLOR_TUBE, PAINT_TUBE_ROOF)
	var up := Vector3.UP
	# Each side from the road up: foot, shoulder, then in to the roof.
	for side: float in [-1.0, 1.0]:
		var foot: Vector3 = left if side < 0.0 else right
		var next_foot: Vector3 = next_left if side < 0.0 else next_right
		var top := foot + up * height - out * haunch * side
		var next_top := next_foot + up * height - next_out * haunch * side
		_lining(vertices, normals, colors, uvs, foot, foot + up * shoulder, next_foot + up * shoulder, next_foot,
			[0.0, shoulder, shoulder, 0.0], along, step, wall, side < 0.0)
		_lining(vertices, normals, colors, uvs, foot + up * shoulder, top, next_top, next_foot + up * shoulder,
			[shoulder, height, height, shoulder], along, step, wall, side < 0.0)
	var a := left + up * height + out * haunch
	var b := right + up * height - out * haunch
	var next_a := next_left + up * height + next_out * haunch
	var next_b := next_right + up * height - next_out * haunch
	var reach := half_width - haunch
	_lining(vertices, normals, colors, uvs, a, b, next_b, next_a, [-reach, reach, reach, -reach], along, step, roof, true)


## A quad of tunnel lining. `across` is the first UV value at each corner;
## corners a and b are at `along`, c and d a step further on.
static func _lining(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, across: Array, along: float, step: float, color: Color, flip: bool) -> void:
	var normal := (c - a).cross(b - a).normalized() * (1.0 if flip else -1.0)
	var runs := [along, along, along + step, along + step]
	var corners := [a, b, c, d]
	for index: int in [0, 1, 2, 0, 2, 3]:
		vertices.append(corners[index])
		normals.append(normal)
		colors.append(color)
		uvs.append(Vector2(across[index], runs[index]))


static func _wall(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, a: Vector3, b: Vector3, color := COLOR_CONCRETE, railed := false) -> void:
	var foot_a := Terrain.height_at(a.x, a.z)
	var foot_b := Terrain.height_at(b.x, b.z)
	if a.y - foot_a < WALL_FROM and b.y - foot_b < WALL_FROM:
		return
	_quad(vertices, normals, colors, uvs, a, b, Vector3(b.x, foot_b - 0.5, b.z), Vector3(a.x, foot_a - 0.5, a.z), color)
	if railed and maxf(a.y - foot_a, b.y - foot_b) > RAIL_FROM:
		var rise := Vector3.UP * PARAPET_HEIGHT
		_quad(vertices, normals, colors, uvs, a + rise, b + rise, b, a, color)


## A square column from under the deck down into the ground or the river bed.
static func _pier(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array, top: Vector3, width: float) -> void:
	var foot := Terrain.height_at(top.x, top.z) - 1.0
	if top.y - foot < PIER_MIN_HEIGHT:
		return
	var half := width / 2
	var corners := [Vector3(-half, 0, -half), Vector3(half, 0, -half), Vector3(half, 0, half), Vector3(-half, 0, half)]
	for side in 4:
		var a: Vector3 = top + corners[side]
		var b: Vector3 = top + corners[(side + 1) % 4]
		_quad(vertices, normals, colors, uvs, a, b, Vector3(b.x, foot, b.z), Vector3(a.x, foot, a.z), COLOR_CONCRETE)


static func _quad(vertices: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, uvs: PackedVector2Array,
		a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var plain := Color(color, PAINT_NONE)
	# Metres across and up (or across and along, if it lies flat), so the
	# concrete shows its slabs instead of one flat colour.
	var flat := absf(normal.y) > 0.7
	var across := Vector3.RIGHT if flat else Vector3.UP.cross(normal).normalized()
	for corner: Vector3 in [a, b, c, a, c, d]:
		vertices.append(corner)
		normals.append(normal)
		colors.append(plain)
		uvs.append(Vector2(corner.dot(across), corner.z if flat else corner.y))
