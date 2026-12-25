class_name Districts
## The four districts of the city, one in each quarter of the map, split
## by the two highways. Each is four blocks, with its own look, its own
## number of people and police, and its own feeling about calling the
## police: `heat` scales the heat of every crime reported there. `riches`
## scales what its houses hold and what its people are worth as captives.
##
## `home` is the middle of the district's main block, which is laid out by
## hand. Its other three blocks are built from the same plan, mirrored.

const BLOCK_HALF := 30.0

const CENTRE := {
	"name": "City Centre", "home": Vector2(0, 0), "heat": 1.0, "riches": 4.0, "tint": Color.WHITE,
	"pedestrians": 4, "patrols": 2,
}
const INDUSTRIAL := {
	"name": "Industrial Estate", "home": Vector2(84, 0), "heat": 0.85, "riches": 2.0, "tint": Color(0.62, 0.64, 0.68),
	"pedestrians": 1, "patrols": 0,
}
const RESIDENTIAL := {
	"name": "Maple Row", "home": Vector2(0, 84), "heat": 1.25, "riches": 4.0, "tint": Color(1.0, 0.95, 0.85),
	"pedestrians": 3, "patrols": 1,
}
const SLUMS := {
	"name": "The Slums", "home": Vector2(84, 84), "heat": 0.7, "riches": 1.0, "tint": Color(0.84, 0.77, 0.68),
	"pedestrians": 4, "patrols": 0,
}
## Everything outside the ring road: the real city, not one of the four
## hand-built districts, so it is left out of `ALL`.
const YUZHONG := {
	"name": "Yuzhong", "home": Vector2(-900, 100), "heat": 1.0, "riches": 3.0, "tint": Color.WHITE,
	"pedestrians": 0, "patrols": 0,
}
const ALL: Array[Dictionary] = [CENTRE, INDUSTRIAL, RESIDENTIAL, SLUMS]


## The district a point in the world is in: the highways are the borders.
static func at(point: Vector3) -> Dictionary:
	if not StreetGraph.in_centre(point):
		return YUZHONG
	var east := point.x > Roads.HIGHWAY
	var south := point.z > Roads.HIGHWAY
	if east:
		return SLUMS if south else INDUSTRIAL
	return RESIDENTIAL if south else CENTRE


## The middle of the block nearest a point in the world.
static func block_at(point: Vector3) -> Vector2:
	return Vector2(_nearest_block(point.x), _nearest_block(point.z))


## The middle of every block in the city.
static func blocks() -> Array[Vector2]:
	var found: Array[Vector2] = []
	for x in Roads.BLOCKS:
		for z in Roads.BLOCKS:
			found.append(Vector2(x, z))
	return found


static func _nearest_block(value: float) -> float:
	var best := Roads.BLOCKS[0]
	for block in Roads.BLOCKS:
		if absf(value - block) < absf(value - best):
			best = block
	return best
