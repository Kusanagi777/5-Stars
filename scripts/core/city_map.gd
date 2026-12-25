extends Node
## Autoload "CityMap". What the player knows of the city: the ground they
## have explored (everything else is under fog on the map), the shops and
## other useful places they have come across, and the markers they have put
## down themselves. Saved with the rest of the game.

signal changed
## The set of markers changed, or which one is being tracked.
signal markers_changed

## A marker the player has placed. `at` is (x, z) in the world.
class Marker:
	extends RefCounted
	var at := Vector2.ZERO
	var kind := &"point"

## What a marker can stand for, in the order they are offered.
const MARKER_KINDS := {
	&"point": {"name": "Point", "sign": "", "color": Color(1.0, 0.82, 0.2)},
	&"money": {"name": "Money", "sign": "$", "color": Color(0.4, 0.88, 0.45)},
	&"danger": {"name": "Danger", "sign": "!", "color": Color(0.95, 0.32, 0.26)},
	&"vehicle": {"name": "Vehicle", "sign": "V", "color": Color(0.36, 0.68, 1.0)},
	&"safe": {"name": "Safe spot", "sign": "S", "color": Color(0.35, 0.9, 0.85)},
	&"target": {"name": "Target", "sign": "X", "color": Color(0.8, 0.5, 1.0)},
}
## Useful places, each found by the group its node is in.
const PLACE_KINDS := {
	&"hideout": {"name": "Hideout", "sign": "H", "color": Color(0.25, 0.7, 0.35), "group": &"safe_zone"},
	&"fence": {"name": "Fence", "sign": "F", "color": Color(0.8, 0.6, 0.2), "group": &"fence_counter"},
	&"dealer": {"name": "Dealer", "sign": "D", "color": Color(0.6, 0.35, 0.75), "group": &"dealer_hatch"},
	&"car_drop": {"name": "Car drop", "sign": "C", "color": Color(0.35, 0.5, 0.85), "group": &"car_drops"},
	&"atm": {"name": "ATM", "sign": "$", "color": Color(0.25, 0.55, 0.65), "group": &"atms"},
	&"respray": {"name": "Respray", "sign": "R", "color": Color(0.85, 0.45, 0.1), "group": &"spray_shops"},
	&"gang": {"name": "Gang hideout", "sign": "G", "color": Color(0.7, 0.12, 0.15), "group": &"gang_hideouts"},
	&"heist": {"name": "Final job", "sign": "X", "color": Color(0.1, 0.1, 0.12), "group": &"heist_places"},
	&"store": {"name": "Store", "sign": "S", "color": Color(0.2, 0.62, 0.62), "group": &"store"},
}
const MAX_MARKERS := 50
## Metres across one square of the fog, and how far round the player it
## lifts. Its edge is softened over the last few metres.
const SQUARE := 16.0
const SIGHT := 110.0
const SIGHT_EDGE := 32.0
## How far the player moves before the fog is looked at again.
const STEP := 5.0
## Places closer together than this are the same one.
const SAME_PLACE := 6.0
## Getting this close to the tracked marker counts as arriving.
const ARRIVED := 10.0
## Exploring is saved at most this often, in seconds, as it never stops.
const SAVE_EVERY := 10.0

var markers: Array[Marker] = []
## The marker shown in the world and pointed to on the minimap, or null.
var tracked: Marker = null
## Each {"at": Vector2, "kind": StringName}.
var places: Array[Dictionary] = []
## Terrain chunks with any explored ground in them, as a set.
var chunks: Dictionary[Vector2i, bool] = {}
## How explored each fog square is, for the map's shader: white is clear.
var fog: ImageTexture
## True if there is exploring that has not been handed to SaveGame yet.
var unsaved := false

var _seen := PackedByteArray()
var _columns := 0
var _rows := 0
var _corner := Vector2.ZERO
var _last := Vector2.INF
var _save_wait := 0.0


func _ready() -> void:
	_prepare()


func _process(delta: float) -> void:
	_save_wait = maxf(_save_wait - delta, 0.0)
	if unsaved and _save_wait <= 0.0:
		unsaved = false
		_save_wait = SAVE_EVERY
		changed.emit()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	var here := flat(player.global_position)
	if tracked != null and here.distance_to(tracked.at) < ARRIVED:
		track(null)
	if here.distance_to(_last) >= STEP:
		_last = here
		explore(here)


## A point in the world as a point on the map.
static func flat(point: Vector3) -> Vector2:
	return Vector2(point.x, point.z)


## The terrain chunk a point on the map is in.
static func chunk_at(at: Vector2) -> Vector2i:
	return Vector2i(((at / Terrain.CELL + Terrain.ORIGIN) / Terrain.CHUNK_CELLS).floor())


## Lifts the fog round a point and notes any useful places there.
func explore(at: Vector2) -> void:
	var low := _square_at(at - Vector2(SIGHT, SIGHT)).max(Vector2i.ZERO)
	var high := _square_at(at + Vector2(SIGHT, SIGHT)).min(Vector2i(_columns - 1, _rows - 1))
	var cleared := false
	for row in range(low.y, high.y + 1):
		for column in range(low.x, high.x + 1):
			var middle := _corner + (Vector2(column, row) + Vector2(0.5, 0.5)) * SQUARE
			var clear := int(clampf((SIGHT - middle.distance_to(at)) / SIGHT_EDGE, 0.0, 1.0) * 255.0)
			var index := row * _columns + column
			if clear > _seen[index]:
				_seen[index] = clear
				cleared = true
	if cleared:
		_note_chunks(at)
		_draw_fog()
		unsaved = true
	_note_places(at)


## How well a point on the map is known, from 0 (under fog) to 1.
func explored(at: Vector2) -> float:
	var square := _square_at(at)
	if square.x < 0 or square.y < 0 or square.x >= _columns or square.y >= _rows:
		return 0.0
	return _seen[square.y * _columns + square.x] / 255.0


## Puts down a marker and tracks it. Returns null if the map is full of
## them or the point is off the edge of the map.
func add_marker(at: Vector2, kind: StringName) -> Marker:
	if markers.size() >= MAX_MARKERS or not MARKER_KINDS.has(kind) or not Terrain.bounds().has_point(at):
		return null
	var marker := Marker.new()
	marker.at = at
	marker.kind = kind
	markers.append(marker)
	track(marker)
	return marker


func remove_marker(marker: Marker) -> void:
	markers.erase(marker)
	if tracked == marker:
		tracked = null
	markers_changed.emit()
	changed.emit()


## Tracks a marker, or none.
func track(marker: Marker) -> void:
	tracked = marker
	markers_changed.emit()
	changed.emit()


func to_save() -> Dictionary:
	var saved_markers := []
	for marker in markers:
		saved_markers.append([marker.at.x, marker.at.y, String(marker.kind)])
	var saved_places := []
	for place in places:
		saved_places.append([place.at.x, place.at.y, String(place.kind)])
	return {
		"seen": Marshalls.raw_to_base64(_seen.compress(FileAccess.COMPRESSION_ZSTD)),
		"markers": saved_markers,
		"tracked": markers.find(tracked),
		"places": saved_places,
	}


func from_save(data: Dictionary) -> void:
	_clear()
	var seen: Variant = data.get("seen")
	if seen is String and seen != "":
		var bytes := Marshalls.base64_to_raw(seen).decompress(_columns * _rows, FileAccess.COMPRESSION_ZSTD)
		# A map of another size is from a version with different land.
		if bytes.size() == _columns * _rows:
			_seen = bytes
			_find_chunks()
			_draw_fog()
	for entry: Array in _entries(data.get("markers"), MARKER_KINDS):
		var marker := Marker.new()
		marker.at = Vector2(entry[0], entry[1])
		marker.kind = StringName(entry[2])
		markers.append(marker)
	for entry: Array in _entries(data.get("places"), PLACE_KINDS):
		places.append({"at": Vector2(entry[0], entry[1]), "kind": StringName(entry[2])})
	var index := int(data.get("tracked", -1))
	if index >= 0 and index < markers.size():
		tracked = markers[index]
	markers_changed.emit()


func reset() -> void:
	_clear()
	markers_changed.emit()
	changed.emit()


## The well-formed [x, z, kind] entries of a saved list.
func _entries(list: Variant, kinds: Dictionary) -> Array:
	if list is not Array:
		return []
	return list.filter(func(entry: Variant) -> bool:
		return entry is Array and entry.size() == 3 and entry[0] is float and entry[1] is float \
			and entry[2] is String and kinds.has(StringName(entry[2])))


func _prepare() -> void:
	if _columns > 0:
		return
	var land := Terrain.bounds()
	_corner = land.position
	_columns = ceili(land.size.x / SQUARE)
	_rows = ceili(land.size.y / SQUARE)
	_clear()


func _clear() -> void:
	_prepare()
	_seen.resize(_columns * _rows)
	_seen.fill(0)
	chunks.clear()
	markers.clear()
	places.clear()
	tracked = null
	unsaved = false
	_last = Vector2.INF
	_draw_fog()


func _square_at(at: Vector2) -> Vector2i:
	return Vector2i(((at - _corner) / SQUARE).floor())


func _draw_fog() -> void:
	var image := Image.create_from_data(_columns, _rows, false, Image.FORMAT_L8, _seen)
	if fog == null:
		fog = ImageTexture.create_from_image(image)
	else:
		fog.update(image)


## The size of the fog's grid on the ground, a little more than the land.
func fog_area() -> Rect2:
	return Rect2(_corner, Vector2(_columns, _rows) * SQUARE)


func _note_chunks(at: Vector2) -> void:
	# A little further than can be seen: a building belongs to the chunk its
	# middle is in, and can stick out over the edge of it.
	var reach := Vector2(SIGHT, SIGHT) * 1.4
	var low := chunk_at(at - reach)
	var high := chunk_at(at + reach)
	for column in range(low.x, high.x + 1):
		for row in range(low.y, high.y + 1):
			chunks[Vector2i(column, row)] = true


func _find_chunks() -> void:
	for row in _rows:
		for column in _columns:
			if _seen[row * _columns + column] > 0:
				var middle := _corner + (Vector2(column, row) + Vector2(0.5, 0.5)) * SQUARE
				for side: Vector2 in [Vector2(-44, -44), Vector2(44, -44), Vector2(-44, 44), Vector2(44, 44)]:
					chunks[chunk_at(middle + side)] = true


func _note_places(at: Vector2) -> void:
	for kind: StringName in PLACE_KINDS:
		for node: Node3D in get_tree().get_nodes_in_group(PLACE_KINDS[kind]["group"]):
			var spot := flat(node.global_position)
			if spot.distance_to(at) < SIGHT and not _knows_place(kind, spot):
				places.append({"at": spot, "kind": kind})
				unsaved = true


## Takes a place off the map that is no longer what it was.
func forget_place(kind: StringName, spot: Vector2) -> void:
	places = places.filter(func(place: Dictionary) -> bool:
		return place.kind != kind or spot.distance_to(place.at) >= SAME_PLACE)


## Tracks a point on the map, with the marker already there if there is one.
func track_point(at: Vector2, kind := &"target") -> void:
	for marker in markers:
		if marker.at.distance_to(at) < SAME_PLACE:
			track(marker)
			return
	add_marker(at, kind)


func _knows_place(kind: StringName, spot: Vector2) -> bool:
	for place in places:
		if place.kind == kind and spot.distance_to(place.at) < SAME_PLACE:
			return true
	return false
