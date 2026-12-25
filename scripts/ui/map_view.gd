class_name MapView
extends Control
## A window onto the map of the city: the land, streets and buildings the
## player has explored, fog over the rest, and on top the places, markers,
## police and the player, all where they are right now. Used full size by
## the map screen and small by the minimap.

const COLOR_FOG := Color(0.125, 0.14, 0.17)
const POLICE_COLOR := Color(0.3, 0.5, 1.0)
## Roads never get thinner than this many pixels each side of their middle.
const ROAD_MIN_PIXELS := 0.7
const CASING_PIXELS := 1.0
## Buildings and footpaths are left out when zoomed out past this, in
## pixels to a metre, where they would only be noise.
const DETAIL_FROM := 0.22
## The scanner shows officers this near, in metres.
const SCANNER_RANGE := 150.0
const PIN_HEIGHT := 26.0
## Zoomed out past this only the hideout is shown of the places, as the
## rest would pile up on top of each other.
const PLACES_FROM := 0.5
const ROUTE_COLOR := Color(0.76, 0.4, 1.0)
const ROUTE_WIDTH := 4.0

const LAND_SHADER := """
shader_type canvas_item;
uniform sampler2D heights : filter_nearest;
uniform sampler2D fog : filter_linear, repeat_disable;
uniform vec2 origin;
uniform float cell;
uniform float water_level;
uniform vec4 fog_area;
uniform vec4 fog_color : source_color;
// 0 draws the land, 1 the fog over it.
uniform bool is_fog;
varying vec2 world;

float sample_height(ivec2 at) {
	at = clamp(at, ivec2(0), textureSize(heights, 0) - 1);
	vec2 packed_height = floor(texelFetch(heights, at, 0).rg * 255.0 + 0.5);
	return (packed_height.r * 256.0 + packed_height.g) / HEIGHT_SCALE - HEIGHT_OFFSET;
}

float height_at(vec2 place) {
	vec2 at = place / cell + origin;
	ivec2 base = ivec2(floor(at));
	vec2 part = fract(at);
	return mix(
		mix(sample_height(base), sample_height(base + ivec2(1, 0)), part.x),
		mix(sample_height(base + ivec2(0, 1)), sample_height(base + ivec2(1, 1)), part.x), part.y);
}

float hash(vec2 at) {
	return fract(sin(dot(at, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 at) {
	vec2 base = floor(at);
	vec2 part = smoothstep(0.0, 1.0, fract(at));
	return mix(mix(hash(base), hash(base + vec2(1, 0)), part.x),
		mix(hash(base + vec2(0, 1)), hash(base + vec2(1, 1)), part.x), part.y);
}

void vertex() {
	world = VERTEX;
}

void fragment() {
	float height = height_at(world);
	float water = 1.0 - smoothstep(water_level - 0.6, water_level + 0.6, height);
	if (is_fog) {
		// Slow drifting cloud, with the rivers just showing through so
		// there is something to steer by.
		vec2 drift = vec2(TIME * 6.0, TIME * 2.0);
		float cloud = noise((world + drift) / 700.0) * 0.6 + noise((world - drift) / 240.0) * 0.4;
		vec3 color = fog_color.rgb * (0.6 + cloud * 0.9) + vec3(-0.01, 0.025, 0.06) * water;
		float known = texture(fog, (world - fog_area.xy) / fog_area.zw).r;
		COLOR = vec4(color, 1.0 - smoothstep(0.15, 0.85, known + (cloud - 0.5) * 0.25));
	} else {
		// Lit from the north-west, as maps are.
		float east = height_at(world + vec2(cell, 0.0)) - height;
		float south = height_at(world + vec2(0.0, cell)) - height;
		float light = clamp(1.0 + (east + south) / cell * 0.7, 0.6, 1.5);
		vec3 land = mix(vec3(0.17, 0.205, 0.19), vec3(0.27, 0.27, 0.24), smoothstep(water_level, water_level + 220.0, height));
		COLOR = vec4(mix(land * light, vec3(0.13, 0.27, 0.37), water), 1.0);
	}
}
"""

const ROAD_SHADER := """
shader_type canvas_item;
// All in metres.
uniform float least_half;
uniform float casing;
uniform float footpaths;
varying float shown;

void vertex() {
	bool foot = COLOR.a < 0.9;
	float half_width = length(UV);
	VERTEX += UV / max(half_width, 0.001) * (max(half_width, foot ? 0.0 : least_half) + casing);
	shown = foot ? footpaths : 1.0;
}

void fragment() {
	COLOR = vec4(casing > 0.0 ? vec3(0.1, 0.11, 0.13) : COLOR.rgb, shown);
}
"""

## The point on the map in the middle of the window, as world (x, z).
var centre := Vector2.ZERO
## Pixels to a metre.
var zoom := 1.0
## How far the map is turned; 0 has north at the top.
var turn := 0.0
## The minimap points to the tracked marker and north from its edge.
var is_minimap := false
## The marker under the cursor, drawn larger.
var hovered: CityMap.Marker = null

var _world: Node2D
var _layers: Array[Layer] = []
var _road_materials: Array[ShaderMaterial] = []
var _overlay: Control
var _drawn_range := Rect2i()
var _drawn_state := Vector3i(-1, -1, -1)


## One sheet of the map: every visible chunk's buildings or roads.
class Layer:
	extends Node2D
	var part := 0
	var keys: Array[Vector2i] = []

	func _draw() -> void:
		for key in keys:
			var shapes := MapChart.shapes(key)
			if not shapes.is_empty() and shapes[part] != null:
				draw_mesh(shapes[part], null)


func _ready() -> void:
	clip_contents = true
	_world = Node2D.new()
	add_child(_world)
	_add_sheet(false)
	_add_layer(0, null)
	# Roads twice: a dark edge under all of them, then the roads themselves.
	for pass_index in 2:
		var shader := Shader.new()
		shader.code = ROAD_SHADER
		var material := ShaderMaterial.new()
		material.shader = shader
		_road_materials.append(material)
		_add_layer(1, material)
	_add_sheet(true)
	_overlay = Control.new()
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), COLOR_FOG)


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	MapChart.work(get_tree())
	refresh()


## Lines everything up with `centre`, `zoom` and `turn`.
func refresh() -> void:
	_world.transform = Transform2D(turn, Vector2(zoom, zoom), 0.0, size / 2 - centre.rotated(turn) * zoom)
	_road_materials[0].set_shader_parameter(&"casing", CASING_PIXELS / zoom)
	_road_materials[1].set_shader_parameter(&"casing", 0.0)
	for material in _road_materials:
		material.set_shader_parameter(&"least_half", ROAD_MIN_PIXELS / zoom)
		material.set_shader_parameter(&"footpaths", smoothstep(DETAIL_FROM, DETAIL_FROM * 3.0, zoom))
	_layers[0].visible = zoom > DETAIL_FROM
	_choose_chunks()
	_overlay.queue_redraw()


func to_screen(at: Vector2) -> Vector2:
	return size / 2 + (at - centre).rotated(turn) * zoom


func to_map(point: Vector2) -> Vector2:
	return centre + ((point - size / 2) / zoom).rotated(-turn)


func shows_place(place: Dictionary) -> bool:
	return is_minimap or zoom >= PLACES_FROM or place.kind == &"hideout"


## The marker drawn at a point in the window, or null.
func marker_at(point: Vector2) -> CityMap.Marker:
	var best: CityMap.Marker = null
	var best_distance := 18.0
	for marker in CityMap.markers:
		# Aim for the head of the pin as well as its tip.
		var tip := to_screen(marker.at)
		var distance := minf(point.distance_to(tip), point.distance_to(tip - Vector2(0, PIN_HEIGHT * 0.65)))
		if distance < best_distance:
			best = marker
			best_distance = distance
	return best


## Redraws the sheets when the chunks in view, or what is known of them,
## have changed.
func _choose_chunks() -> void:
	var reach := Vector2.ONE * size.length() / 2 / zoom if turn != 0.0 else size / 2 / zoom
	var low := CityMap.chunk_at(centre - reach) - Vector2i.ONE
	var high := CityMap.chunk_at(centre + reach) + Vector2i.ONE
	var seen := Rect2i(low, high - low + Vector2i.ONE)
	var state := Vector3i(MapChart.revision, CityMap.chunks.size(), 1 if _layers[0].visible else 0)
	if seen == _drawn_range and state == _drawn_state:
		return
	_drawn_range = seen
	_drawn_state = state
	var keys: Array[Vector2i] = [MapChart.CENTRE_KEY]
	for key: Vector2i in CityMap.chunks:
		if seen.has_point(key):
			keys.append(key)
	for layer in _layers:
		layer.keys = keys
		layer.queue_redraw()


func _add_layer(part: int, material: Material) -> void:
	var layer := Layer.new()
	layer.part = part
	layer.material = material
	_world.add_child(layer)
	_layers.append(layer)


## The land, or the fog: one rectangle over the whole city.
func _add_sheet(is_fog: bool) -> void:
	var shader := Shader.new()
	shader.code = LAND_SHADER.replace("HEIGHT_SCALE", "%.1f" % Terrain.HEIGHT_SCALE).replace("HEIGHT_OFFSET", "%.1f" % Terrain.HEIGHT_OFFSET)
	var material := ShaderMaterial.new()
	material.shader = shader
	var area := CityMap.fog_area()
	material.set_shader_parameter(&"heights", Terrain.HEIGHTS)
	material.set_shader_parameter(&"fog", CityMap.fog)
	material.set_shader_parameter(&"origin", Terrain.ORIGIN)
	material.set_shader_parameter(&"cell", Terrain.CELL)
	material.set_shader_parameter(&"water_level", Terrain.WATER_LEVEL)
	material.set_shader_parameter(&"fog_area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	material.set_shader_parameter(&"fog_color", COLOR_FOG)
	material.set_shader_parameter(&"is_fog", is_fog)
	var sheet := Node2D.new()
	sheet.material = material
	sheet.draw.connect(func() -> void: sheet.draw_rect(area, Color.WHITE))
	_world.add_child(sheet)


func _draw_overlay() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	_draw_heat()
	_draw_route()
	for place in CityMap.places:
		_draw_place(place)
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		if car.trunk_count > 0:
			_draw_stash(to_screen(CityMap.flat(car.global_position)))
	_draw_happenings()
	if player != null:
		_draw_last_car(player)
		_draw_police(player)
	for marker in CityMap.markers:
		if marker != CityMap.tracked:
			_draw_marker(marker)
	if CityMap.tracked != null:
		_draw_marker(CityMap.tracked)
	if player != null:
		_draw_player(player)
	if is_minimap:
		var north := _edge_point(size / 2 + Vector2(0, -10000).rotated(turn), 12.0)
		_text(north, "N", 14, Color.WHITE)


## Where the police are looking for the player, or will still know them.
func _draw_heat() -> void:
	var at := Vector2.ZERO
	var radius := 0.0
	var strength := 1.0
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if Heat.stars >= 2 and dispatch != null and not dispatch.player_spotted:
		at = CityMap.flat(Heat.last_seen)
		radius = Heat.search_radius(Heat.stars)
		strength = 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)
	elif Heat.zone_left > 0.0:
		at = CityMap.flat(Heat.zone_centre)
		radius = Heat.zone_radius
		# Fades over its last half minute.
		strength = clampf(Heat.zone_left / 30.0, 0.25, 1.0)
	else:
		return
	_overlay.draw_circle(to_screen(at), radius * zoom, Color(UiTheme.DANGER, 0.22 * strength))
	_overlay.draw_arc(to_screen(at), radius * zoom, 0, TAU, 64, Color(UiTheme.DANGER, 0.8 * strength), 2.0, true)


## The way by road to the tracked marker.
func _draw_route() -> void:
	if Gps.path.size() < 2:
		return
	var line := Transform2D(turn, Vector2(zoom, zoom), 0.0, size / 2 - centre.rotated(turn) * zoom) * Gps.path
	_overlay.draw_polyline(line, Color.BLACK, ROUTE_WIDTH + 2.5, true)
	_overlay.draw_polyline(line, ROUTE_COLOR, ROUTE_WIDTH, true)


## The car the player left somewhere, unless it is marked for its loot.
func _draw_last_car(player: Player) -> void:
	if not is_instance_valid(player.last_car):
		return
	var car := player.last_car
	if car == player.vehicle or car.trunk_count > 0:
		return
	var at := to_screen(CityMap.flat(car.global_position))
	_overlay.draw_circle(at, 9.5, Color.BLACK)
	_overlay.draw_circle(at, 8.0, CityMap.MARKER_KINDS[&"vehicle"]["color"])
	draw_sign(_overlay, at, "V", 13, Color.BLACK, false)


## Armoured trucks, police helicopters and whatever is going on in the
## street.
func _draw_happenings() -> void:
	for truck: ArmouredTruck in get_tree().get_nodes_in_group(&"armoured_trucks"):
		if truck.bags_left > 0:
			_draw_badge(truck.global_position, "$", CityMap.MARKER_KINDS[&"money"]["color"])
	for outing: PublicOuting in get_tree().get_nodes_in_group(&"heists").filter(func(job: Heist) -> bool: return job is PublicOuting and job.is_awake):
		_draw_badge(outing.global_position, "X", CityMap.MARKER_KINDS[&"target"]["color"])
	for events: StreetEvents in get_tree().get_nodes_in_group(&"street_events"):
		if events.place.is_finite():
			_draw_badge(events.place, "!", UiTheme.GOLD)
	for strip: SpikeStrip in get_tree().get_nodes_in_group(&"spike_strips"):
		_draw_badge(strip.global_position, "x", UiTheme.DANGER)
	for helicopter: PoliceHelicopter in get_tree().get_nodes_in_group(&"police_helicopters"):
		if helicopter.state == PoliceHelicopter.State.WRECK:
			continue
		var light := to_screen(CityMap.flat(helicopter.light_at))
		var at := to_screen(CityMap.flat(helicopter.global_position))
		_overlay.draw_line(at, light, Color(PoliceHelicopter.COLOR_BEAM, 0.5), 2.0, true)
		_overlay.draw_circle(light, maxf(PoliceHelicopter.BEAM_RADIUS * zoom, 4.0), Color(PoliceHelicopter.COLOR_BEAM, 0.35))
		var turned := Transform2D(Time.get_ticks_msec() / 150.0, at)
		for blade: Vector2 in [Vector2(9, 0), Vector2(0, 9)]:
			_overlay.draw_line(turned * blade, turned * -blade, Color.BLACK, 4.5, true)
			_overlay.draw_line(turned * blade, turned * -blade, POLICE_COLOR, 2.5, true)
		_overlay.draw_circle(at, 4.0, POLICE_COLOR)


func _draw_badge(place: Vector3, text: String, color: Color) -> void:
	var at := to_screen(CityMap.flat(place))
	_overlay.draw_circle(at, 9.5, Color.BLACK)
	_overlay.draw_circle(at, 8.0, color)
	draw_sign(_overlay, at, text, 13, Color.BLACK, false)


## A car with loot in its trunk, so it can be found again.
func _draw_stash(at: Vector2) -> void:
	_overlay.draw_circle(at, 9.5, Color.BLACK)
	_overlay.draw_circle(at, 8.0, UiTheme.CASH_GREEN)
	draw_sign(_overlay, at, "T", 13, Color.BLACK, false)


func _draw_place(place: Dictionary) -> void:
	var at := to_screen(place.at)
	if not shows_place(place) or not Rect2(Vector2.ZERO, size).grow(20).has_point(at):
		return
	draw_place(_overlay, at, place.kind, 9.0 if not is_minimap else 7.0)


## Officers show while they are hunting the player, or when the scanner
## picks them up nearby.
func _draw_police(player: Player) -> void:
	var here := CityMap.flat(player.global_position)
	var scanner := Loadout.owns(&"scanner")
	var flash := fmod(Time.get_ticks_msec() / 1000.0, 0.6) < 0.3
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		var spot := CityMap.flat(officer.global_position)
		var hunting := Heat.stars >= 2 and officer.state != Officer.State.PATROL
		if not hunting and not (scanner and spot.distance_to(here) < SCANNER_RANGE):
			continue
		var at := to_screen(spot)
		if Rect2(Vector2.ZERO, size).grow(8).has_point(at):
			_overlay.draw_circle(at, 5.5, Color.BLACK)
			_overlay.draw_circle(at, 4.0, UiTheme.DANGER if hunting and flash else POLICE_COLOR)
	for dog: PoliceDog in get_tree().get_nodes_in_group(&"police_dogs"):
		var at := to_screen(CityMap.flat(dog.global_position))
		if Rect2(Vector2.ZERO, size).grow(8).has_point(at):
			_overlay.draw_circle(at, 4.5, Color.BLACK)
			_overlay.draw_circle(at, 3.0, UiTheme.GOLD if flash else POLICE_COLOR)


func _draw_marker(marker: CityMap.Marker) -> void:
	var at := to_screen(marker.at)
	var is_tracked := marker == CityMap.tracked
	if is_minimap and is_tracked and not Rect2(Vector2.ZERO, size).grow(-14).has_point(at):
		# Off the minimap: a dot on the edge in the marker's direction.
		var edge := _edge_point(at, 10.0)
		_overlay.draw_circle(edge, 7.0, Color.BLACK)
		_overlay.draw_circle(edge, 5.5, CityMap.MARKER_KINDS[marker.kind]["color"])
		return
	if not Rect2(Vector2.ZERO, size).grow(40).has_point(at):
		return
	if is_tracked:
		var pulse := 10.0 + 4.0 * sin(Time.get_ticks_msec() / 250.0)
		_overlay.draw_arc(at, pulse, 0, TAU, 32, CityMap.MARKER_KINDS[marker.kind]["color"], 2.0, true)
	draw_pin(_overlay, at, marker.kind, (0.75 if is_minimap else 1.0) * (1.25 if marker == hovered else 1.0))


func _draw_player(player: Player) -> void:
	var yaw := player.vehicle.global_rotation.y if player.vehicle != null else player.camera_yaw()
	var at := to_screen(CityMap.flat(player.global_position))
	var shape := PackedVector2Array([Vector2(0, -11), Vector2(8, 9), Vector2(0, 4.5), Vector2(-8, 9)])
	var placed := Transform2D(turn - yaw, at) * shape
	_overlay.draw_colored_polygon(placed, Color.WHITE)
	placed.append(placed[0])
	_overlay.draw_polyline(placed, Color.BLACK, 1.5, true)


## Where the line from the middle of the window to a point leaves it.
func _edge_point(point: Vector2, inset: float) -> Vector2:
	var half := size / 2 - Vector2(inset, inset)
	var away := point - size / 2
	var over := maxf(absf(away.x) / half.x, absf(away.y) / half.y)
	return size / 2 + away / maxf(over, 1.0)


func _text(at: Vector2, text: String, font_size: int, color: Color) -> void:
	draw_sign(_overlay, at, text, font_size, color, true)


## A pin with its tip on a point, in the colour and with the sign of a kind
## of marker.
static func draw_pin(on: CanvasItem, tip: Vector2, kind: StringName, scale_by := 1.0) -> void:
	var look: Dictionary = CityMap.MARKER_KINDS[kind]
	var head := tip - Vector2(0, PIN_HEIGHT * 0.65) * scale_by
	for ring: Array in [[2.0, Color.BLACK], [0.0, look["color"]]]:
		var radius: float = 9.0 * scale_by + ring[0]
		on.draw_colored_polygon(PackedVector2Array([head + Vector2(-radius * 0.86, radius * 0.5),
			head + Vector2(radius * 0.86, radius * 0.5), tip + Vector2(0, ring[0])]), ring[1])
		on.draw_circle(head, radius, ring[1], true, -1.0, true)
	if look["sign"] == "":
		on.draw_circle(head, 3.5 * scale_by, Color.BLACK, true, -1.0, true)
	else:
		draw_sign(on, head, look["sign"], roundi(14 * scale_by), Color.BLACK, false)


## The square badge of a useful place.
static func draw_place(on: CanvasItem, at: Vector2, kind: StringName, half: float) -> void:
	var look: Dictionary = CityMap.PLACE_KINDS[kind]
	on.draw_rect(Rect2(at - Vector2(half, half) - Vector2(1.5, 1.5), Vector2(half, half) * 2 + Vector2(3, 3)), Color.BLACK)
	on.draw_rect(Rect2(at - Vector2(half, half), Vector2(half, half) * 2), look["color"])
	draw_sign(on, at, look["sign"], roundi(half * 1.6), Color.WHITE, false)


## A short piece of text centred on a point.
static func draw_sign(on: CanvasItem, at: Vector2, text: String, font_size: int, color: Color, outlined: bool) -> void:
	# The plain font: in the display font an X looks like an H.
	var font := ThemeDB.fallback_font
	var across := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var from := at + Vector2(-across / 2, font_size * 0.36)
	if outlined:
		on.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color.BLACK)
	on.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)
