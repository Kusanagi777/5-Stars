class_name StreetDressing
extends Node3D
## Finishes the streets of one hand-built block: kerbstones and gutters,
## dirt where walls meet the ground, stains and patches on the road, power
## lines, awnings, washing lines, doors and windows for the tin buildings,
## and the clutter that gathers against walls.
##
## Everything is placed by rule from the block's own buildings, so mirrored
## blocks come out different, and everything of one material in a block is
## one mesh. Poles and the bigger clutter can be bumped into; the rest is
## for show.

const HALF := Districts.BLOCK_HALF
const GROUND := 0.06
const KERB_WIDTH := 0.3
const KERB_TOP := 0.11
const GUTTER := 0.8
## How far out from a wall clutter may stand, so the pavement stays clear.
const CLUTTER_DEPTH := 0.7
## Clutter stays off a wall this close to the one opposite.
const ALLEY_CLEAR := 3.2
const POLE_HEIGHT := 7.5
const POLE_INSET := 0.55
const POLES_ALONG: Array[float] = [-22.0, 0.0, 22.0]
## Washing lines are strung between walls this far apart.
const LINE_SPANS := Vector2(2.5, 9.5)

const COLOR_KERB := Color(0.6, 0.59, 0.56)
const COLOR_DIRT := Color(0.09, 0.08, 0.07)
const COLOR_OIL := Color(0.04, 0.04, 0.05)
const COLOR_DUST := Color(0.5, 0.46, 0.4)
const COLOR_POLE := Color(0.33, 0.25, 0.18)
const COLOR_CABLE := Color(0.05, 0.05, 0.06)
const COLOR_STEEL := Color(0.3, 0.31, 0.33)
const COLOR_WOOD := Color(0.5, 0.39, 0.26)
const COLOR_GLASS := Color(0.1, 0.13, 0.16)
const CLOTH: Array[Color] = [
	Color(0.78, 0.76, 0.7), Color(0.62, 0.3, 0.26), Color(0.3, 0.42, 0.55), Color(0.72, 0.6, 0.3),
	Color(0.36, 0.5, 0.4), Color(0.8, 0.8, 0.82), Color(0.55, 0.36, 0.5), Color(0.25, 0.27, 0.32),
]
const AWNINGS: Array[Color] = [
	Color(0.55, 0.22, 0.18), Color(0.2, 0.38, 0.36), Color(0.62, 0.5, 0.24), Color(0.25, 0.32, 0.5), Color(0.5, 0.48, 0.44),
]
const DOORS: Array[Color] = [
	Color(0.2, 0.34, 0.4), Color(0.45, 0.2, 0.16), Color(0.24, 0.36, 0.26), Color(0.5, 0.42, 0.3), Color(0.3, 0.3, 0.32),
]
const DRUMS: Array[Color] = [Color(0.2, 0.33, 0.45), Color(0.5, 0.2, 0.14), Color(0.3, 0.32, 0.3), Color(0.6, 0.5, 0.2)]
const LITTER: Array[Color] = [
	Color(0.8, 0.79, 0.74), Color(0.7, 0.66, 0.52), Color(0.4, 0.5, 0.62), Color(0.65, 0.3, 0.25), Color(0.55, 0.55, 0.5),
]
const SHOPS: Array[String] = [
	"NOODLES", "PHONE REPAIR", "CASH LOANS", "TYRES", "BARBER", "MAHJONG", "TEA", "KEYS CUT", "LAUNDRY", "ROOMS",
]

static var _shared: Dictionary[String, Material] = {}

var _tools: Dictionary[String, SurfaceTool] = {}
var _materials: Dictionary[String, Material] = {}
var _solid: StaticBody3D
var _random := RandomNumberGenerator.new()
var _origin := Vector2.ZERO
## Every building's outline on the ground, in the world.
var _rects: Array[Rect2] = []
var _gaps: Array[Vector3] = []


## Corrugated sheet of a colour, for a whole building made of it.
static func tin(colour := Color.WHITE) -> Material:
	var key := "tin:" + colour.to_html()
	if not _shared.has(key):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/tin.gdshader")
		material.set_shader_parameter(&"base", colour)
		_shared[key] = material
	return _shared[key]


## Anything painted or bare, coloured by its vertices.
static func paint() -> Material:
	if not _shared.has("paint"):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/paint.gdshader")
		material.set_shader_parameter(&"grain", preload("res://assets/textures/wall_concrete.png"))
		_shared["paint"] = material
	return _shared["paint"]


static func grime() -> Material:
	if not _shared.has("grime"):
		var material := ShaderMaterial.new()
		material.shader = preload("res://assets/shaders/grime.gdshader")
		_shared["grime"] = material
	return _shared["grime"]


## Dresses the block whose middle is `origin`. `buildings` are measured
## from there, as in CityBlock. `gaps` are places in the world to keep
## clutter away from: x, z and a radius.
func dress(origin: Vector2, buildings: Array, gaps: Array[Vector3]) -> void:
	_origin = origin
	_gaps = gaps
	_random.seed = hash(origin)
	_solid = StaticBody3D.new()
	_solid.name = "Solid"
	add_child(_solid)
	for building: Dictionary in buildings:
		var rect: Rect2 = building["rect"]
		_rects.append(Rect2(rect.position + origin, rect.size))
	_kerbs()
	_ground_wear()
	for index in buildings.size():
		_building(buildings[index], _rects[index])
	_washing_lines(buildings)
	_power_lines()
	for key in _tools:
		var mesh := MeshInstance3D.new()
		mesh.name = key.capitalize()
		mesh.mesh = _tools[key].commit()
		mesh.material_override = _materials[key]
		if key == "grime":
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mesh)
	_tools.clear()


# --- Ground ---------------------------------------------------------------

## A raised kerbstone round the block, a dirty gutter outside it, and a
## drain every so often.
func _kerbs() -> void:
	for side in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
		var along := Vector3.UP.cross(out)
		var edge := _flat(_origin) + out * HALF
		_box("paint", edge - out * KERB_WIDTH / 2 + Vector3.UP * KERB_TOP / 2, Basis(along, Vector3.UP, out),
			Vector3(HALF * 2, KERB_TOP, KERB_WIDTH), COLOR_KERB)
		_strip(edge + Vector3.UP * 0.045, along, out, HALF * 2, GUTTER, Color(COLOR_DIRT, 0.75))
		# Dust drifts up against the kerb on the pavement side.
		_strip(edge - out * KERB_WIDTH + Vector3.UP * (GROUND + 0.012), along, -out, HALF * 2, 0.7, Color(COLOR_DUST, 0.35))
		for at: float in [-19.0, 6.0, 26.0]:
			var drain := Basis(along, Vector3.UP, out).scaled(Vector3(1.1, 1.0, 0.8))
			Models._add_piece(_tools, _materials, "Prop_Drain", Transform3D(drain, edge + along * at + out * 0.3 + Vector3.UP * 0.03), Color(0.7, 0.7, 0.7))


## Oil, patches and tyre dirt on the roads round the block, stains and
## scraps of litter on its pavements.
func _ground_wear() -> void:
	for side in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
		var along := Vector3.UP.cross(out)
		var edge := _flat(_origin) + out * HALF
		for index in 7:
			# A patch where the road was dug up and filled in.
			var at := edge + along * _random.randf_range(-27.0, 27.0) + out * _random.randf_range(1.6, 4.2)
			var size := Vector2(_random.randf_range(1.8, 5.5), _random.randf_range(1.0, 2.4))
			var colour := Color(COLOR_OIL, _random.randf_range(0.2, 0.34)) if index % 3 > 0 else Color(0.34, 0.33, 0.32, 0.3)
			_patch(at + Vector3.UP * 0.047, along, out, size, colour, false)
		for index in 9:
			# Oil where cars stand, by the kerb.
			var at := edge + along * _random.randf_range(-27.0, 27.0) + out * _random.randf_range(0.9, 2.2)
			var across := _random.randf_range(0.7, 1.8)
			_patch(at + Vector3.UP * 0.05, along, out, Vector2(across, across * _random.randf_range(0.7, 1.3)),
				Color(COLOR_OIL, _random.randf_range(0.5, 0.8)), true)
	var pavement := GROUND + 0.014
	for index in 46:
		var at := _flat(_origin) + Vector3(_random.randf_range(-HALF + 1, HALF - 1), 0, _random.randf_range(-HALF + 1, HALF - 1))
		if _inside_any(at, 0.2):
			continue
		var across := _random.randf_range(1.2, 4.5)
		var colour := Color(COLOR_DIRT, _random.randf_range(0.3, 0.6)) if index % 4 > 0 else Color(COLOR_DUST, 0.4)
		_patch(at + Vector3.UP * pavement, Vector3.RIGHT, Vector3.BACK, Vector2(across, across * _random.randf_range(0.6, 1.4)), colour, true)
	for index in 110:
		var at := _flat(_origin) + Vector3(_random.randf_range(-HALF - 1.5, HALF + 1.5), 0, _random.randf_range(-HALF - 1.5, HALF + 1.5))
		if _inside_any(at, 0.15):
			continue
		var on_road := absf(at.x - _origin.x) > HALF or absf(at.z - _origin.y) > HALF
		var scrap := Vector3(_random.randf_range(0.1, 0.28), 0.012, _random.randf_range(0.08, 0.2))
		_box("paint", at + Vector3.UP * ((0.03 if on_road else GROUND) + 0.01), Basis(Vector3.UP, _random.randf() * TAU), scrap,
			LITTER[_random.randi() % LITTER.size()])


# --- Buildings ------------------------------------------------------------

func _building(building: Dictionary, rect: Rect2) -> void:
	var height: float = building["height"]
	var is_tin: bool = building.get("style") == "tin"
	var is_house: bool = building.get("group") == "house"
	var centre := _flat(rect.get_center())
	for side in 4:
		var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
		var along := Vector3.UP.cross(out)
		var depth := rect.size.y if side % 2 == 0 else rect.size.x
		var length := rect.size.x if side % 2 == 0 else rect.size.y
		var foot := centre + out * depth / 2
		var side_name: String = ["south", "east", "north", "west"][side]
		var clear := _clear_beyond(foot, out, along, length)
		var on_street := absf((foot + out).x - _origin.x) > HALF - 3.5 or absf((foot + out).z - _origin.y) > HALF - 3.5
		# Dirt on the ground along the foot of the wall, and up it.
		_strip(foot + out * 0.02 + Vector3.UP * (GROUND + 0.016), along, out, length, 1.1, Color(COLOR_DIRT, 0.8))
		if is_tin:
			_wall_strip(foot + out * 0.03, along, out, length, 1.3, Color(COLOR_DIRT, 0.7))
		# Whatever is fixed to this wall already has the middle of it.
		var taken := side_name in [building.get("ladder", ""), building.get("door_side", ""), building.get("billboard", "")]
		if is_tin:
			_tin_wall(foot, along, out, length, height, taken, on_street)
		elif not is_house:
			_kit_wall(building, foot, along, out, length, height, on_street, clear)
		if not taken or length > 9.0:
			_pipe(foot, along, out, length, height)
		if clear > ALLEY_CLEAR:
			_clutter(foot, along, out, length, taken)
	if is_tin:
		_tin_roof(centre, rect, height)
	elif not is_house and height > 5.5:
		_roof_tank(centre, rect, height)


## A sheet roof that overhangs the walls, held down the usual way.
func _tin_roof(centre: Vector3, rect: Rect2, height: float) -> void:
	_box("tin", centre + Vector3.UP * (height + 0.05), Basis.IDENTITY, Vector3(rect.size.x + 0.9, 0.07, rect.size.y + 0.9), Color(0.62, 0.6, 0.58))
	for index in int(rect.get_area() / 28.0):
		var at := centre + Vector3(_random.randf_range(-0.42, 0.42) * rect.size.x, height + 0.09, _random.randf_range(-0.42, 0.42) * rect.size.y)
		if index % 2 == 0:
			_cylinder("paint", at + Vector3.UP * 0.1, Basis.IDENTITY, 0.33, 0.2, Color(0.07, 0.07, 0.08))
		else:
			_box("paint", at + Vector3.UP * 0.09, Basis(Vector3.UP, _random.randf() * TAU), Vector3(0.4, 0.18, 0.2), Color(0.52, 0.5, 0.47))


## Doors, shuttered windows, odd sheets nailed over holes, and a lean-to.
func _tin_wall(foot: Vector3, along: Vector3, out: Vector3, length: float, height: float, taken: bool, on_street: bool) -> void:
	var wall := Basis(along, Vector3.UP, out)
	var at := -length / 2 + _random.randf_range(1.0, 2.2)
	var count := 0
	while at < length / 2 - 1.2:
		var here := foot + along * at
		var in_middle := taken and absf(at) < 2.6
		if not in_middle and not _in_gap(here + out * 0.5):
			match count % 3:
				0:
					var colour := DOORS[_random.randi() % DOORS.size()]
					_box("paint", here + Vector3.UP * (GROUND + 1.0) + out * 0.03, wall, Vector3(0.95, 2.0, 0.07), colour)
					_box("paint", here + Vector3.UP * (GROUND + 2.06) + out * 0.04, wall, Vector3(1.15, 0.1, 0.1), COLOR_WOOD)
					for jamb: float in [-1.0, 1.0]:
						_box("paint", here + along * jamb * 0.53 + Vector3.UP * (GROUND + 1.0) + out * 0.04, wall, Vector3(0.1, 2.05, 0.1), COLOR_WOOD)
					_box("paint", here + Vector3.UP * (GROUND + 0.05) + out * 0.3, wall, Vector3(1.2, 0.1, 0.55), Color(0.5, 0.49, 0.46))
				1:
					var sill := here + Vector3.UP * (GROUND + 1.55)
					_box("paint", sill + out * 0.02, wall, Vector3(1.0, 0.85, 0.06), COLOR_GLASS)
					_frame(sill + out * 0.05, wall, Vector2(1.0, 0.85), 0.08, COLOR_WOOD)
					if _random.randf() < 0.6:
						# A shutter propped open from the top.
						var prop := wall * Basis(Vector3.RIGHT, -0.9)
						_box("tin", sill + Vector3.UP * 0.6 + out * 0.36, prop, Vector3(1.05, 0.9, 0.03), Color(0.75, 0.72, 0.68))
				2:
					var sheet := Vector3(_random.randf_range(1.1, 1.9), _random.randf_range(0.9, 1.7), 0.03)
					_box("tin", here + Vector3.UP * _random.randf_range(1.2, height - 1.0) + out * 0.03, wall * Basis(Vector3.BACK, _random.randf_range(-0.05, 0.05)),
						sheet, [Color(0.9, 0.86, 0.8), Color(0.7, 0.72, 0.72), Color(0.85, 0.62, 0.5)][_random.randi() % 3])
		count += 1
		at += _random.randf_range(2.4, 3.8)
	if on_street and not taken and length > 8.0:
		_lean_to(foot + along * _random.randf_range(-0.2, 0.2) * length, along, out, minf(height - 1.2, 2.9))


## A sheet roof over the pavement on brackets.
func _lean_to(at: Vector3, along: Vector3, out: Vector3, height: float) -> void:
	var wall := Basis(along, Vector3.UP, out)
	var width := _random.randf_range(3.2, 4.6)
	_box("tin", at + Vector3.UP * (GROUND + height - 0.16) + out * 0.85, wall * Basis(Vector3.RIGHT, 0.2), Vector3(width, 0.04, 1.75), Color(0.7, 0.66, 0.62))
	for end: float in [-1.0, 1.0]:
		var bracket := at + along * end * (width / 2 - 0.2)
		_beam(bracket + Vector3.UP * (GROUND + height - 1.0) + out * 0.03, bracket + Vector3.UP * (GROUND + height - 0.3) + out * 1.5, 0.06, COLOR_WOOD)
		_beam(bracket + Vector3.UP * (GROUND + height - 0.02) + out * 0.03, bracket + Vector3.UP * (GROUND + height - 0.34) + out * 1.65, 0.06, COLOR_WOOD)


## What people add to a brick or plaster building: awnings and a painted
## board over the shopfronts, air conditioners and their drips higher up.
func _kit_wall(
	building: Dictionary, foot: Vector3, along: Vector3, out: Vector3, length: float, height: float, on_street: bool, clear: float
) -> void:
	var wall := Basis(along, Vector3.UP, out)
	var floors := maxi(roundi(height / Models.FLOOR_HEIGHT), 1)
	var storey := height / floors
	if on_street and clear > 5.0:
		var bays := maxi(int(length / 6.5), 1)
		for bay in bays:
			var at := foot + along * ((bay + 0.5) / bays - 0.5) * length
			if _random.randf() < 0.25 or _in_gap(at + out):
				continue
			var width := minf(length / bays - 1.4, _random.randf_range(3.0, 4.6))
			var colour := AWNINGS[_random.randi() % AWNINGS.size()]
			var top := GROUND + minf(storey - 0.15, 2.95)
			_box("paint", at + Vector3.UP * (top - 0.2) + out * 0.75, wall * Basis(Vector3.RIGHT, 0.32), Vector3(width, 0.04, 1.5), colour)
			_box("paint", at + Vector3.UP * (top - 0.55) + out * 1.44, wall, Vector3(width, 0.24, 0.03), colour.darkened(0.15))
			for end: float in [-1.0, 1.0]:
				_beam(at + along * end * (width / 2 - 0.05) + Vector3.UP * (top - 0.75) + out * 0.1, at + along * end * (width / 2 - 0.05) + Vector3.UP * (top - 0.45) + out * 1.42, 0.035, COLOR_STEEL)
			if floors > 1 and not building.has("sign"):
				_shop_board(at + Vector3.UP * (top + 0.42) + out * 0.2, wall, minf(width, 3.4))
	for level in range(1, floors):
		var at := -length / 2 + _random.randf_range(1.0, 3.0)
		while at < length / 2 - 1.0:
			if _random.randf() < 0.45:
				var here := foot + along * at + Vector3.UP * (level * storey + _random.randf_range(0.25, 0.6))
				Models._add_piece(_tools, _materials, "Prop_ACUnit", Transform3D(wall, here + out * 0.06), Color(0.82, 0.8, 0.76))
				# Years of drips down the wall under it.
				_wall_patch(here + out * 0.1 + Vector3.DOWN * 0.9, along, out, Vector2(0.5, 1.9), Color(COLOR_DIRT, 0.55))
			at += _random.randf_range(2.0, 4.5)


## A hand-painted board with a trade on it.
func _shop_board(at: Vector3, wall: Basis, width: float) -> void:
	var text: String = SHOPS[_random.randi() % SHOPS.size()]
	var colour := AWNINGS[_random.randi() % AWNINGS.size()].darkened(0.35)
	_box("paint", at, wall, Vector3(width, 0.62, 0.07), colour)
	_frame(at + wall.z * 0.02, wall, Vector2(width, 0.62), 0.05, Color(0.72, 0.68, 0.58))
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.outline_size = 0
	label.pixel_size = minf(0.0062, (width - 0.3) / (text.length() * 40.0))
	label.modulate = Color(0.86, 0.82, 0.7)
	label.shaded = true
	label.basis = wall
	label.position = at + wall.z * 0.045
	add_child(label)


## A drainpipe down the wall near one end.
func _pipe(foot: Vector3, along: Vector3, out: Vector3, length: float, height: float) -> void:
	var at := foot + along * (length / 2 - _random.randf_range(0.35, 0.9)) * (1.0 if _random.randf() < 0.5 else -1.0)
	_cylinder("paint", at + out * 0.09 + Vector3.UP * (height / 2 + GROUND), Basis.IDENTITY, 0.055, height - 0.1, Color(0.2, 0.2, 0.21), 6)
	var level := 1.1
	while level < height:
		_box("paint", at + out * 0.07 + Vector3.UP * level, Basis(along, Vector3.UP, out), Vector3(0.2, 0.05, 0.14), COLOR_STEEL)
		level += 2.2


## A water tank on legs on a flat roof.
func _roof_tank(centre: Vector3, rect: Rect2, height: float) -> void:
	var at := centre + Vector3(_random.randf_range(-0.25, 0.25) * rect.size.x, height + 0.3, _random.randf_range(-0.25, 0.25) * rect.size.y)
	for leg in 4:
		var corner := Vector3(0.5, 0, 0.5).rotated(Vector3.UP, leg * PI / 2)
		_box("paint", at + corner + Vector3.UP * 0.45, Basis.IDENTITY, Vector3(0.08, 0.9, 0.08), COLOR_STEEL)
	_cylinder("paint", at + Vector3.UP * 1.55, Basis.IDENTITY, 0.75, 1.3, Color(0.2, 0.22, 0.24), 12)
	_cylinder("paint", at + Vector3.UP * 2.24, Basis.IDENTITY, 0.8, 0.08, Color(0.14, 0.15, 0.17), 12)


## Things left against the wall: drums, crates, pallets, sacks and tyres,
## in a few groups along it.
func _clutter(foot: Vector3, along: Vector3, out: Vector3, length: float, taken: bool) -> void:
	var wall := Basis(along, Vector3.UP, out)
	var at := -length / 2 + _random.randf_range(0.8, 4.0)
	while at < length / 2 - 0.9:
		var here := foot + along * at + Vector3.UP * GROUND
		if (taken and absf(at) < 3.0) or _in_gap(here + out * 0.5) or _random.randf() < 0.35:
			at += _random.randf_range(2.5, 5.0)
			continue
		match _random.randi() % 5:
			0:  # Drums, one maybe on its side.
				var count := _random.randi_range(1, 3)
				for index in count:
					_cylinder("paint", here + along * index * 0.66 + out * 0.36 + Vector3.UP * 0.45, Basis.IDENTITY, 0.29, 0.9,
						DRUMS[_random.randi() % DRUMS.size()], 10)
				_block(here + along * (count - 1) * 0.33 + out * 0.36, wall, Vector3(count * 0.66, 0.9, 0.6))
			1:  # Crates, stacked.
				var size := _random.randf_range(0.5, 0.68)
				_box("paint", here + out * 0.37 + Vector3.UP * size / 2, wall, Vector3(size, size, size), COLOR_WOOD)
				_box("paint", here + along * (size + 0.06) + out * 0.37 + Vector3.UP * size * 0.4, wall, Vector3(size, size * 0.8, size), COLOR_WOOD.darkened(0.15))
				if _random.randf() < 0.5:
					_box("paint", here + along * 0.3 + out * 0.37 + Vector3.UP * (size + 0.24), wall * Basis(Vector3.UP, 0.3), Vector3(0.48, 0.48, 0.48), COLOR_WOOD.lightened(0.1))
				_block(here + along * size / 2 + out * 0.37, wall, Vector3(size * 2 + 0.06, size, size))
			2:  # A pallet leant on the wall.
				var lean := wall * Basis(Vector3.RIGHT, -0.24)
				for slat in 5:
					_box("paint", here + out * 0.2 + Vector3.UP * (0.12 + slat * 0.24) + out * (0.2 - slat * 0.045), lean, Vector3(1.1, 0.14, 0.03), COLOR_WOOD.lightened(0.12))
				for runner: float in [-0.5, 0.0, 0.5]:
					_box("paint", here + along * runner + out * 0.21 + Vector3.UP * 0.6, lean, Vector3(0.09, 1.16, 0.09), COLOR_WOOD)
			3:  # Rubbish sacks.
				for index in _random.randi_range(2, 4):
					var sack := Vector3(_random.randf_range(0.45, 0.62), _random.randf_range(0.36, 0.5), _random.randf_range(0.42, 0.55))
					_ball("sack", here + along * index * 0.42 + out * _random.randf_range(0.28, 0.42) + Vector3.UP * sack.y * 0.42, sack)
			4:  # Old tyres.
				for index in _random.randi_range(2, 4):
					_cylinder("paint", here + out * 0.38 + Vector3.UP * (0.1 + index * 0.2), Basis(Vector3.UP, index * 0.5), 0.33, 0.19, Color(0.06, 0.06, 0.07), 12)
				_block(here + out * 0.38, wall, Vector3(0.66, 0.6, 0.66))
		at += _random.randf_range(3.0, 6.5)


## Washing strung between buildings that face each other across an alley.
func _washing_lines(buildings: Array) -> void:
	for first in _rects.size():
		for second in range(first + 1, _rects.size()):
			var a := _rects[first]
			var b := _rects[second]
			var lowest: float = minf(buildings[first]["height"], buildings[second]["height"])
			for axis in 2:
				var other := 1 - axis
				var gap_from := minf(a.end[axis], b.end[axis])
				var gap_to := maxf(a.position[axis], b.position[axis])
				var shared_from := maxf(a.position[other], b.position[other])
				var shared_to := minf(a.end[other], b.end[other])
				var gap := gap_to - gap_from
				if gap < LINE_SPANS.x or gap > LINE_SPANS.y or shared_to - shared_from < 3.0 or lowest < 3.4:
					continue
				var lines := clampi(int((shared_to - shared_from) / 5.0), 1, 3)
				for index in lines:
					var across := lerpf(shared_from, shared_to, (index + 0.5) / lines) + _random.randf_range(-0.6, 0.6)
					var level := minf(lowest - 0.5, _random.randf_range(3.2, 4.6))
					var from := Vector3.ZERO
					var to := Vector3.ZERO
					from[axis * 2] = gap_from
					to[axis * 2] = gap_to
					from[other * 2] = across
					to[other * 2] = across + _random.randf_range(-0.8, 0.8)
					from.y = level
					to.y = level + _random.randf_range(-0.3, 0.3)
					_washing(from, to)


func _washing(from: Vector3, to: Vector3) -> void:
	var points := _hang(from, to, 0.12 + from.distance_to(to) * 0.03, 0.012, Color(0.7, 0.7, 0.66))
	var run := (to - from).normalized()
	var face := Basis(run, Vector3.UP, run.cross(Vector3.UP))
	var along := 0.5
	var length := from.distance_to(to)
	while along < length - 0.6:
		var width := _random.randf_range(0.35, 0.8)
		var drop := _random.randf_range(0.45, 0.95)
		var at := _on_line(points, (along + width / 2) / length)
		if _random.randf() < 0.8:
			_box("cloth", at + Vector3.DOWN * drop / 2, face * Basis(Vector3.RIGHT, _random.randf_range(-0.08, 0.08)), Vector3(width, drop, 0.015),
				CLOTH[_random.randi() % CLOTH.size()])
		along += width + _random.randf_range(0.08, 0.5)


## Wooden poles along the south and east kerbs, wires from one to the
## next and across to the buildings, and a lamp on every other one.
func _power_lines() -> void:
	var tops: Array[Vector3] = []
	for side: int in [0, 1]:
		var out := Vector3.BACK.rotated(Vector3.UP, side * PI / 2)
		var along := Vector3.UP.cross(out)
		for index in POLES_ALONG.size():
			var foot := _flat(_origin) + out * (HALF - POLE_INSET) + along * POLES_ALONG[index] * (1.0 if side == 0 else -1.0)
			_pole(foot, along, out, index % 2 == 1)
			tops.append(foot + Vector3.UP * (GROUND + POLE_HEIGHT - 0.55))
	# The line runs round the corner and on towards the next block.
	var last := tops.size() - 1
	var south := Vector3.UP.cross(Vector3.BACK)
	tops.push_front(tops[0] - south * 26.0)
	tops.append(tops[last + 1] + Vector3.FORWARD * 26.0)
	for index in tops.size() - 1:
		var run := (tops[index + 1] - tops[index]).normalized()
		var arm := Vector3.UP.cross(run)
		for wire: float in [-0.55, 0.0, 0.55]:
			_hang(tops[index] + arm * wire + Vector3.UP * (0.07 if wire == 0.0 else 0.0), tops[index + 1] + arm * wire + Vector3.UP * (0.07 if wire == 0.0 else 0.0),
				0.5 + _random.randf_range(0.0, 0.25), 0.022, COLOR_CABLE)
	# A wire down to each building near a pole.
	for index in range(1, tops.size() - 1):
		var nearest := -1
		for candidate in _rects.size():
			var away := _away(_rects[candidate], tops[index])
			if away < 9.0 and (nearest < 0 or away < _away(_rects[nearest], tops[index])):
				nearest = candidate
		if nearest >= 0:
			var rect := _rects[nearest]
			var end := Vector3(clampf(tops[index].x, rect.position.x, rect.end.x), minf(tops[index].y - 2.2, 4.2), clampf(tops[index].z, rect.position.y, rect.end.y))
			_hang(tops[index] + Vector3.DOWN * 0.5, end, 0.35, 0.018, COLOR_CABLE)


func _pole(foot: Vector3, along: Vector3, out: Vector3, with_lamp: bool) -> void:
	var wall := Basis(along, Vector3.UP, out)
	_cylinder("paint", foot + Vector3.UP * (GROUND + POLE_HEIGHT / 2), Basis.IDENTITY, 0.13, POLE_HEIGHT, COLOR_POLE, 8)
	_box("paint", foot + Vector3.UP * (GROUND + POLE_HEIGHT - 0.6), Basis(out, Vector3.UP, -along), Vector3(1.5, 0.1, 0.12), COLOR_POLE.darkened(0.15))
	for wire: float in [-0.55, 0.0, 0.55]:
		_cylinder("paint", foot + out * wire + Vector3.UP * (GROUND + POLE_HEIGHT - 0.5 + (0.63 if wire == 0.0 else 0.0)), Basis.IDENTITY, 0.04, 0.12, Color(0.75, 0.74, 0.7), 6)
	if with_lamp:
		_beam(foot + Vector3.UP * (GROUND + 5.6), foot + Vector3.UP * (GROUND + 6.0) + out * 1.5, 0.05, COLOR_STEEL)
		_box("paint", foot + Vector3.UP * (GROUND + 5.97) + out * 1.6, wall, Vector3(0.28, 0.1, 0.55), COLOR_STEEL)
		_box("lamp", foot + Vector3.UP * (GROUND + 5.9) + out * 1.6, wall, Vector3(0.2, 0.04, 0.42), Color(1.0, 0.93, 0.75))
	else:
		# A transformer, and the tangle that goes with it.
		_cylinder("paint", foot + along * 0.3 + Vector3.UP * (GROUND + POLE_HEIGHT - 1.7), Basis.IDENTITY, 0.24, 0.75, Color(0.36, 0.38, 0.4), 10)
		_box("paint", foot + along * 0.15 + Vector3.UP * (GROUND + POLE_HEIGHT - 1.7), wall, Vector3(0.2, 0.08, 0.08), COLOR_STEEL)
	# Flyers, pasted and half torn off.
	for index in 2:
		var turn := Basis(Vector3.UP, _random.randf() * TAU)
		_box("paint", foot + turn.z * 0.125 + Vector3.UP * (GROUND + 1.2 + index * 0.4), turn * Basis(Vector3.BACK, _random.randf_range(-0.15, 0.15)), Vector3(0.2, 0.28, 0.012),
			LITTER[_random.randi() % 2])
	_block(foot, Basis.IDENTITY, Vector3(0.26, 4.0, 0.26))


# --- Checks ---------------------------------------------------------------

func _flat(at: Vector2) -> Vector3:
	return Vector3(at.x, 0, at.y)


func _inside_any(at: Vector3, margin: float) -> bool:
	for rect in _rects:
		if rect.grow(margin).has_point(Vector2(at.x, at.z)):
			return true
	return false


func _in_gap(at: Vector3) -> bool:
	for gap in _gaps:
		if Vector2(at.x - gap.x, at.z - gap.y).length() < gap.z:
			return true
	return false


## How far a point is from a building's outline.
func _away(rect: Rect2, at: Vector3) -> float:
	var nearest := Vector2(clampf(at.x, rect.position.x, rect.end.x), clampf(at.z, rect.position.y, rect.end.y))
	return nearest.distance_to(Vector2(at.x, at.z))


## The room in front of a wall before the next building, at its tightest.
func _clear_beyond(foot: Vector3, out: Vector3, along: Vector3, length: float) -> float:
	var clear := 99.0
	for step in 5:
		var from := foot + along * (step / 4.0 - 0.5) * (length - 0.4)
		for reach in 24:
			var at := from + out * (0.5 + reach * 0.4)
			if _inside_any(at, 0.0):
				clear = minf(clear, 0.5 + reach * 0.4)
				break
	return clear


# --- Making things --------------------------------------------------------

func _tool(key: String) -> SurfaceTool:
	if not _tools.has(key):
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[key] = tool
		match key:
			"tin":
				_materials[key] = tin()
			"grime":
				_materials[key] = grime()
			"sack":
				var sack := StandardMaterial3D.new()
				sack.albedo_color = Color(0.05, 0.05, 0.06)
				sack.roughness = 0.35
				_materials[key] = sack
			"lamp":
				var lamp := StandardMaterial3D.new()
				lamp.albedo_color = Color(0.9, 0.88, 0.8)
				lamp.emission_enabled = true
				lamp.emission = Color(1.0, 0.9, 0.7)
				lamp.emission_energy_multiplier = 0.6
				_materials[key] = lamp
			"cloth":
				# Washing is seen from both sides.
				var cloth: ShaderMaterial = paint().duplicate()
				cloth.set_shader_parameter(&"metres", 0.7)
				cloth.set_shader_parameter(&"rough", 1.0)
				_materials[key] = cloth
			_:
				_materials[key] = paint()
	return _tools[key]


## A box of `size` turned by `turn`, its middle at `centre`.
func _box(key: String, centre: Vector3, turn: Basis, size: Vector3, colour: Color) -> void:
	var tool := _tool(key)
	var half := size / 2
	for axis in 3:
		for way: float in [-1.0, 1.0]:
			var normal := Vector3.ZERO
			normal[axis] = way
			var u := Vector3.ZERO
			var v := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			v[(axis + 2) % 3] = 1.0
			if way < 0.0:
				var swap := u
				u = v
				v = swap
			var corners: Array[Vector3] = []
			for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				corners.append(centre + turn * ((normal + u * corner.x + v * corner.y) * half))
			tool.set_color(colour)
			tool.set_normal(turn * normal)
			tool.set_uv(Vector2(0.5, 0.5))
			for index: int in [0, 2, 1, 0, 3, 2]:
				tool.add_vertex(corners[index])


## A square bar from one point to another.
func _beam(from: Vector3, to: Vector3, thick: float, colour: Color) -> void:
	var run := to - from
	if run.length() < 0.01:
		return
	var up := Vector3.UP if absf(run.normalized().y) < 0.95 else Vector3.RIGHT
	_box("paint", (from + to) / 2, Basis.looking_at(run, up), Vector3(thick, thick, run.length()), colour)


## A cable that sags between two points. Returns the points along it.
func _hang(from: Vector3, to: Vector3, sag: float, thick: float, colour: Color) -> PackedVector3Array:
	var points := PackedVector3Array()
	const PARTS := 8
	for part in PARTS + 1:
		var t := part / float(PARTS)
		points.append(from.lerp(to, t) + Vector3.DOWN * sag * 4.0 * t * (1.0 - t))
	for part in PARTS:
		_beam(points[part], points[part + 1], thick, colour)
	return points


func _on_line(points: PackedVector3Array, t: float) -> Vector3:
	var along := clampf(t, 0.0, 0.999) * (points.size() - 1)
	return points[int(along)].lerp(points[int(along) + 1], fposmod(along, 1.0))


## An upright cylinder, or one turned by `turn`, its middle at `centre`.
func _cylinder(key: String, centre: Vector3, turn: Basis, radius: float, height: float, colour: Color, sides := 10) -> void:
	var tool := _tool(key)
	tool.set_color(colour)
	tool.set_uv(Vector2(0.5, 0.5))
	for side in sides:
		var a := side * TAU / sides
		var b := (side + 1) * TAU / sides
		var na := Vector3(cos(a), 0, sin(a))
		var nb := Vector3(cos(b), 0, sin(b))
		var top := Vector3.UP * height / 2
		var ring: Array[Vector3] = [na * radius - top, nb * radius - top, nb * radius + top, na * radius + top]
		var normals: Array[Vector3] = [na, nb, nb, na]
		for index: int in [0, 2, 1, 0, 3, 2]:
			tool.set_normal(turn * normals[index])
			tool.add_vertex(centre + turn * ring[index])
		tool.set_normal(turn * Vector3.UP)
		for point: Vector3 in [top, nb * radius + top, na * radius + top]:
			tool.add_vertex(centre + turn * point)


## A squashed ball, for a full sack.
func _ball(key: String, centre: Vector3, size: Vector3) -> void:
	var tool := _tool(key)
	const RINGS := 5
	const SIDES := 8
	tool.set_color(Color.WHITE)
	tool.set_uv(Vector2(0.5, 0.5))
	for ring in RINGS:
		for side in SIDES:
			var corners: Array[Vector3] = []
			for corner: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var across := (side + corner.x) * TAU / SIDES
				var down := (ring + corner.y) * PI / RINGS
				corners.append(Vector3(sin(down) * cos(across), cos(down), sin(down) * sin(across)))
			for index: int in [0, 1, 2, 0, 2, 3]:
				tool.set_normal(corners[index])
				tool.add_vertex(centre + corners[index] * size / 2)


## Something to bump into, of `size`, standing on `foot`.
func _block(foot: Vector3, turn: Basis, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(turn, foot + Vector3.UP * size.y / 2)
	_solid.add_child(collision)


## A flat mark on the ground. `soft` ones fade out all round.
func _patch(centre: Vector3, along: Vector3, out: Vector3, size: Vector2, colour: Color, soft: bool) -> void:
	var tool := _tool("grime")
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	tool.set_color(colour)
	tool.set_normal(Vector3.UP)
	for index: int in [0, 1, 2, 0, 2, 3]:
		var corner := corners[index]
		tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5) if soft else Vector2(0.5, 0.5) + corner * 0.12)
		tool.add_vertex(centre + along * corner.x * size.x / 2 + out * corner.y * size.y / 2)


## A band on the ground along a line, strongest on it and fading `out`.
func _strip(middle: Vector3, along: Vector3, out: Vector3, length: float, width: float, colour: Color) -> void:
	_band(middle, along, out, Vector3.UP, length, width, colour)


## The same up a wall from its foot.
func _wall_strip(foot: Vector3, along: Vector3, out: Vector3, length: float, height: float, colour: Color) -> void:
	_band(foot + Vector3.UP * GROUND, along, Vector3.UP, out, length, height, colour)


## A stain on a wall that fades out all round.
func _wall_patch(centre: Vector3, along: Vector3, out: Vector3, size: Vector2, colour: Color) -> void:
	var tool := _tool("grime")
	var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	tool.set_color(colour)
	tool.set_normal(out)
	for index: int in [0, 2, 1, 0, 3, 2]:
		var corner := corners[index]
		tool.set_uv(corner * 0.5 + Vector2(0.5, 0.5))
		tool.add_vertex(centre + along * corner.x * size.x / 2 + Vector3.UP * corner.y * size.y / 2)


func _band(middle: Vector3, along: Vector3, away: Vector3, normal: Vector3, length: float, width: float, colour: Color) -> void:
	var tool := _tool("grime")
	tool.set_color(colour)
	tool.set_normal(normal)
	var corners: Array[Vector2] = [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 1)]
	# Wound so that it faces along `normal`.
	var order: Array[int] = [0, 2, 1, 0, 3, 2]
	if along.cross(away).dot(normal) < 0.0:
		order = [0, 1, 2, 0, 2, 3]
	for index in order:
		var corner := corners[index]
		tool.set_uv(Vector2(0.5, 0.5 + corner.y * 0.5))
		tool.add_vertex(middle + along * corner.x * length / 2 + away * corner.y * width)


## Four bars round a rectangle on a wall.
func _frame(centre: Vector3, wall: Basis, size: Vector2, thick: float, colour: Color) -> void:
	for side: float in [-1.0, 1.0]:
		_box("paint", centre + wall.y * side * size.y / 2, wall, Vector3(size.x + thick, thick, thick), colour)
		_box("paint", centre + wall.x * side * size.x / 2, wall, Vector3(thick, size.y + thick, thick), colour)
