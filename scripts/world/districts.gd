class_name Districts
## The four districts of the city, one per block. Each has its own look,
## its own number of people and police, and its own feeling about calling
## the police: `heat` scales the heat of every crime reported there.

const BLOCK_HALF := 30.0
## Distance between the centres of neighbouring blocks.
const PITCH := 70.0

const CENTRE := {
	"name": "City Centre", "origin": Vector2(0, 0), "heat": 1.0, "tint": Color.WHITE,
	"pedestrians": 4, "patrols": 2,
}
const INDUSTRIAL := {
	"name": "Industrial Estate", "origin": Vector2(PITCH, 0), "heat": 0.85, "tint": Color(0.62, 0.64, 0.68),
	"pedestrians": 1, "patrols": 0,
}
const RESIDENTIAL := {
	"name": "Maple Row", "origin": Vector2(0, PITCH), "heat": 1.25, "tint": Color(1.0, 0.95, 0.85),
	"pedestrians": 3, "patrols": 1,
}
const SLUMS := {
	"name": "The Slums", "origin": Vector2(PITCH, PITCH), "heat": 0.7, "tint": Color(0.6, 0.52, 0.45),
	"pedestrians": 4, "patrols": 0,
}
const ALL: Array[Dictionary] = [CENTRE, INDUSTRIAL, RESIDENTIAL, SLUMS]


## The district a point in the world is in. Roads belong to the nearest block.
static func at(point: Vector3) -> Dictionary:
	var best := CENTRE
	var best_distance := INF
	for district in ALL:
		var origin: Vector2 = district["origin"]
		var distance := maxf(absf(point.x - origin.x), absf(point.z - origin.y))
		if distance < best_distance:
			best = district
			best_distance = distance
	return best
