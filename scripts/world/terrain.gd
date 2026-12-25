class_name Terrain
extends Node3D
## The ground of the whole city: central Chongqing's real hills and rivers,
## read from a height image made by tools/make_chongqing_heightmap.py.
##
## The land near the player is built in square chunks with collision as they
## move; everything further off is one coarse mesh with a hole cut around the
## player, so the two never show through each other.

const HEIGHTS := preload("res://assets/chongqing/height.png")
## Where ground roads run, painted onto the land so they show from far off.
const ROADS := preload("res://assets/chongqing/roads.png")
## Metres between height samples, and which sample the world origin sits on.
## Both come from the tool's output.
const CELL := 8.31108
const ORIGIN := Vector2(1218.05, 461.65)
const WATER_LEVEL := -88.4
const HEIGHT_OFFSET := 200.0
const HEIGHT_SCALE := 64.0

const CHUNK_CELLS := 32
const CHUNK_SIZE := CHUNK_CELLS * CELL
## Chunks are kept within this many chunks of the player.
const NEAR_CHUNKS := 3
const CHUNKS_PER_FRAME := 1
const FAR_STEP := 4
const HOLE_RADIUS := (NEAR_CHUNKS - 0.6) * CHUNK_SIZE

const COLOR_GRASS := Color(0.17, 0.215, 0.14)
const COLOR_EARTH := Color(0.33, 0.3, 0.25)
const COLOR_ROCK := Color(0.36, 0.35, 0.34)
const COLOR_SHORE := Color(0.42, 0.39, 0.32)
const COLOR_RIVER_BED := Color(0.2, 0.19, 0.15)
const COLOR_WATER := Color(0.36, 0.33, 0.22, 0.9)

static var _heights := PackedFloat32Array()
## 1 where the land is holed for a tunnel mouth.
static var _holes := PackedByteArray()
static var _columns := 0
static var _height_texture: ImageTexture
static var _rows := 0

var _chunks := {}
var _queue: Array[Vector2i] = []
var _centre := Vector2i(999999, 999999)
var _material: ShaderMaterial
var _far_material: ShaderMaterial
var _far_buildings: ShaderMaterial


## How high the ground is at a point, in metres. Works without a Terrain in
## the scene, so anything can ask where to stand.
static func height_at(x: float, z: float) -> float:
	_load()
	var u := clampf(x / CELL + ORIGIN.x, 0.0, _columns - 1.001)
	var v := clampf(z / CELL + ORIGIN.y, 0.0, _rows - 1.001)
	var column := int(u)
	var row := int(v)
	var fx := u - column
	var fz := v - row
	var index := row * _columns + column
	# The same split as the mesh's two triangles, so feet meet the ground.
	var a := _heights[index]
	var b := _heights[index + 1]
	var c := _heights[index + _columns]
	var d := _heights[index + _columns + 1]
	if fx + fz <= 1.0:
		return a + (b - a) * fx + (c - a) * fz
	return d + (c - d) * (1.0 - fx) + (b - d) * (1.0 - fz)


## The point on the ground under or over a point.
static func on_ground(point: Vector3, lift := 0.0) -> Vector3:
	return Vector3(point.x, height_at(point.x, point.z) + lift, point.z)


static func is_water(x: float, z: float) -> bool:
	return height_at(x, z) < WATER_LEVEL


## The corners of the land, in metres: position is the north-west corner.
static func bounds() -> Rect2:
	_load()
	return Rect2(-ORIGIN.x * CELL, -ORIGIN.y * CELL, (_columns - 1) * CELL, (_rows - 1) * CELL)


static func _load() -> void:
	if _columns > 0:
		return
	var image := HEIGHTS.get_image()
	image.convert(Image.FORMAT_RGB8)
	_columns = image.get_width()
	_rows = image.get_height()
	var bytes := image.get_data()
	_heights.resize(_columns * _rows)
	_holes.resize(_columns * _rows)
	for index in _columns * _rows:
		_heights[index] = (bytes[index * 3] * 256 + bytes[index * 3 + 1]) / HEIGHT_SCALE - HEIGHT_OFFSET
		_holes[index] = 1 if bytes[index * 3 + 2] > 127 else 0


## The heights as a texture, one float a sample, for shaders that need to
## know where the ground is.
static func height_texture() -> ImageTexture:
	_load()
	if _height_texture == null:
		_height_texture = ImageTexture.create_from_image(
			Image.create_from_data(_columns, _rows, false, Image.FORMAT_RF, _heights.to_byte_array()))
	return _height_texture


static func _sample(column: int, row: int) -> float:
	return _heights[clampi(row, 0, _rows - 1) * _columns + clampi(column, 0, _columns - 1)]


## True once all the ground round the camera has been built.
var is_settled: bool:
	get:
		return _queue.is_empty()


func _ready() -> void:
	add_to_group(&"terrain")
	_load()
	_material = _ground_material(0.0)
	_far_material = _ground_material(HOLE_RADIUS)
	_build_far()
	_build_water()
	_follow(Vector3.ZERO, true)


func _physics_process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		_follow(camera.global_position, false)
	for count in CHUNKS_PER_FRAME:
		if _queue.is_empty():
			break
		_build_chunk(_queue.pop_front())


## Every building front (see Buildings) within a distance of a point.
func fronts_near(point: Vector3, distance: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for body: Node in _chunks.values():
		var buildings := body.get_node_or_null(^"Buildings")
		if buildings == null:
			continue
		for front: Dictionary in buildings.get_meta(&"fronts"):
			if front.door.distance_to(point) < distance:
				found.append(front)
	return found


## The piece of land a place on the map is in.
static func chunk_at(place: Vector2) -> Vector2i:
	return Vector2i(((place / CELL + ORIGIN) / CHUNK_CELLS).floor())


## Every roof low enough to climb to (see Buildings) in the pieces of land
## within a distance of a point.
func roofs_near(point: Vector3, distance: float) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for body: Node in _chunks.values():
		var buildings := body.get_node_or_null(^"Buildings")
		if buildings == null:
			continue
		for roof: Dictionary in buildings.get_meta(&"roofs"):
			var corner: Vector2 = roof.outline[0]
			if absf(corner.x - point.x) < distance and absf(corner.y - point.z) < distance:
				found.append(roof)
	return found


## Makes sure the ground exists around a point right now. Call after moving
## something a long way in one step.
func build_around(point: Vector3) -> void:
	_follow(point, true)


func _follow(point: Vector3, at_once: bool) -> void:
	_far_material.set_shader_parameter(&"hole_centre", point)
	if _far_buildings != null:
		_far_buildings.set_shader_parameter(&"hole_centre", point)
	var centre := chunk_at(Vector2(point.x, point.z))
	if centre == _centre and not at_once:
		return
	_centre = centre
	for key: Vector2i in _chunks.keys():
		if maxi(absi(key.x - centre.x), absi(key.y - centre.y)) > NEAR_CHUNKS + 1:
			_chunks[key].queue_free()
			_chunks.erase(key)
	_queue.clear()
	for dz in range(-NEAR_CHUNKS, NEAR_CHUNKS + 1):
		for dx in range(-NEAR_CHUNKS, NEAR_CHUNKS + 1):
			var key := centre + Vector2i(dx, dz)
			if _chunks.has(key) or key.x < 0 or key.y < 0:
				continue
			if key.x * CHUNK_CELLS >= _columns - 1 or key.y * CHUNK_CELLS >= _rows - 1:
				continue
			_queue.append(key)
	# Nearest first, so the ground underfoot is never the one still waiting.
	_queue.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return (a - centre).length_squared() < (b - centre).length_squared())
	if at_once:
		for key in _queue:
			_build_chunk(key)
		_queue.clear()


func _build_chunk(key: Vector2i) -> void:
	var mesh := _grid_mesh(key.x * CHUNK_CELLS, key.y * CHUNK_CELLS, CHUNK_CELLS, CHUNK_CELLS, 1)
	var body := StaticBody3D.new()
	body.name = "Ground_%d_%d" % [key.x, key.y]
	body.collision_layer = 1
	body.collision_mask = 0
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _material
	body.add_child(instance)
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	var roads := Streets.build(key)
	if roads != null:
		body.add_child(roads)
	var buildings := Buildings.build(key)
	if buildings != null:
		body.add_child(buildings)
	add_child(body)
	_chunks[key] = body


## The land's material: its vertex colours with the roads painted over, and
## a hole of the given radius cut around the camera.
func _ground_material(hole: float) -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
uniform vec3 hole_centre;
uniform float hole_radius;
uniform sampler2D roads : filter_linear, repeat_disable;
uniform vec4 land;
uniform vec3 asphalt : source_color;
uniform sampler2D grass : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tarmac : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 world;
varying float steep;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	steep = 1.0 - NORMAL.y;
}
void fragment() {
	if (distance(world.xz, hole_centre.xz) < hole_radius) { discard; }
	float road = smoothstep(0.3, 0.6, texture(roads, (world.xz - land.xy) / land.zw).r);
	// Mid-grey textures laid over the land's own colours: grass on the
	// flat, rock on the slopes, and each again at a larger size so the
	// repeat does not show from far off.
	vec3 turf = texture(grass, world.xz / 5.0).rgb * texture(grass, world.xz / 37.0).rgb * 3.5;
	vec3 stone = texture(rock, world.xz / 6.0).rgb * texture(rock, world.xz / 41.0).rgb * 4.0;
	vec3 ground = COLOR.rgb * mix(turf, stone, smoothstep(0.08, 0.3, steep));
	// Under and beside a road the land is worn earth. The road itself is
	// its own surface laid on top, so nothing here pretends to be tarmac.
	vec3 verge = vec3(0.3, 0.28, 0.24) * texture(tarmac, world.xz / 4.0).rgb * 2.0;
	ALBEDO = mix(ground, verge, road * 0.85);
	ROUGHNESS = 1.0;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	var area := bounds()
	material.set_shader_parameter(&"hole_radius", hole)
	material.set_shader_parameter(&"roads", ROADS)
	material.set_shader_parameter(&"land", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	material.set_shader_parameter(&"asphalt", Streets.COLOR_ASPHALT)
	material.set_shader_parameter(&"grass", preload("res://assets/textures/grass.png"))
	material.set_shader_parameter(&"rock", preload("res://assets/textures/rock.png"))
	material.set_shader_parameter(&"tarmac", preload("res://assets/textures/wall_concrete.png"))
	return material


func _build_far() -> void:
	add_child(Streets.build_far())
	var skyline := Buildings.build_far(HOLE_RADIUS)
	_far_buildings = skyline.material_override
	add_child(skyline)
	var instance := MeshInstance3D.new()
	instance.name = "FarGround"
	instance.mesh = _grid_mesh(0, 0, (_columns - 1) / FAR_STEP, (_rows - 1) / FAR_STEP, FAR_STEP)
	instance.material_override = _far_material
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _build_water() -> void:
	var land := bounds()
	var plane := PlaneMesh.new()
	plane.size = land.size
	# Two layers of ripples sliding across each other, a paler tint where
	# the view grazes the surface, and a slow drift downstream.
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
// The sky's own reflection washes the river out to white, so the shader
// leaves it off and paints a paler tint at grazing angles instead.
render_mode ambient_light_disabled;
uniform vec4 tint : source_color;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 drift = vec2(TIME * 0.6, TIME * 0.15);
	vec3 one = texture(ripples, (world.xz + drift) / 23.0).rgb;
	vec3 two = texture(ripples, (world.zx - drift * 1.7) / 9.0).rgb;
	NORMAL_MAP = normalize(one + two - vec3(1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.55;
	float grazing = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = mix(tint.rgb, tint.rgb * 1.5 + vec3(0.1, 0.13, 0.16), grazing);
	EMISSION = ALBEDO * 0.25;
	ALPHA = mix(tint.a, 1.0, grazing);
	ROUGHNESS = 0.3;
	METALLIC = 0.0;
	SPECULAR = 0.25;
}
"""
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.02
	var ripples := NoiseTexture2D.new()
	ripples.width = 256
	ripples.height = 256
	ripples.seamless = true
	ripples.as_normal_map = true
	ripples.bump_strength = 6.0
	ripples.noise = noise
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter(&"tint", COLOR_WATER)
	material.set_shader_parameter(&"ripples", ripples)
	plane.material = material
	var instance := MeshInstance3D.new()
	instance.name = "Rivers"
	instance.mesh = plane
	instance.position = Vector3(land.get_center().x, WATER_LEVEL, land.get_center().y)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


## A grid of ground starting at a height sample, `step` samples per cell.
func _grid_mesh(column: int, row: int, cells_x: int, cells_z: int, step: int) -> ArrayMesh:
	var across := cells_x + 1
	var count := across * (cells_z + 1)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	vertices.resize(count)
	normals.resize(count)
	colors.resize(count)
	var reach := CELL * step
	for z in cells_z + 1:
		for x in across:
			var c := column + x * step
			var r := row + z * step
			var height := _sample(c, r)
			var slope_x := (_sample(c + step, r) - _sample(c - step, r)) / (2.0 * reach)
			var slope_z := (_sample(c, r + step) - _sample(c, r - step)) / (2.0 * reach)
			var index := z * across + x
			vertices[index] = Vector3((c - ORIGIN.x) * CELL, height, (r - ORIGIN.y) * CELL)
			normals[index] = Vector3(-slope_x, 1.0, -slope_z).normalized()
			colors[index] = _ground_color(height, Vector2(slope_x, slope_z).length(), c, r)
	var indices := PackedInt32Array()
	indices.resize(cells_x * cells_z * 6)
	var at := 0
	for z in cells_z:
		for x in cells_x:
			var corner := z * across + x
			if step == 1 and _holed(column + x, row + z):
				continue
			indices[at] = corner
			indices[at + 1] = corner + 1
			indices[at + 2] = corner + across
			indices[at + 3] = corner + 1
			indices[at + 4] = corner + across + 1
			indices[at + 5] = corner + across
			at += 6
	indices.resize(at)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Whether the square of land whose north-west corner is this sample is cut
## away for a tunnel mouth.
func _holed(column: int, row: int) -> bool:
	if column + 1 >= _columns or row + 1 >= _rows:
		return false
	var index := row * _columns + column
	return _holes[index] + _holes[index + 1] + _holes[index + _columns] + _holes[index + _columns + 1] > 0


func _ground_color(height: float, slope: float, column: int, row: int) -> Color:
	if height < WATER_LEVEL - 1.0:
		return COLOR_RIVER_BED
	if height < WATER_LEVEL + 3.0:
		return COLOR_SHORE
	# A little patchiness so big hillsides do not read as one flat colour.
	var patch := float((column * 73856093 ^ row * 19349663) & 255) / 255.0
	var ground := COLOR_GRASS.lerp(COLOR_EARTH, patch * 0.5)
	return ground.lerp(COLOR_ROCK, smoothstep(0.45, 0.9, slope))
