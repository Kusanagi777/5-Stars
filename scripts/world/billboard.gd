class_name Billboard
extends Node3D
## An advertising board on posts. Roadside ones stand high over the
## pavement, with a ladder up to a catwalk along the front: a perch with a
## view of the road. Rooftop ones sit low and need no ladder.
##
## The node is on the ground under the middle of the board, which faces +Z.

const WIDTH := 8.0
const BOARD_HEIGHT := 3.2
const CATWALK := 1.1
const COLOR_STEEL := Color(0.3, 0.31, 0.34)
const ADVERTS: Array[Dictionary] = [
	{"text": "SUNNY SODA", "color": Color(0.9, 0.55, 0.1)},
	{"text": "CASH 4 GOLD", "color": Color(0.15, 0.4, 0.25)},
	{"text": "HALE FOR MAYOR", "color": Color(0.15, 0.25, 0.55)},
	{"text": "LUCKY 7 LOANS", "color": Color(0.6, 0.12, 0.15)},
	{"text": "DRIVE SAFE", "color": Color(0.2, 0.2, 0.22)},
]


## `advert` picks the poster. A `post_height` above head height gets a
## catwalk and a ladder.
static func create(advert: int, post_height: float) -> Billboard:
	var billboard := Billboard.new()
	billboard.add_to_group(&"billboards")
	var poster: Dictionary = ADVERTS[advert % ADVERTS.size()]
	for side: float in [-1.0, 1.0]:
		Greybox.box(billboard, "Post", Vector3(side * (WIDTH / 2 - 0.4), post_height / 2, 0),
			Vector3(0.3, post_height, 0.3), COLOR_STEEL)
	Greybox.box(billboard, "Board", Vector3(0, post_height + BOARD_HEIGHT / 2, 0),
		Vector3(WIDTH, BOARD_HEIGHT, 0.25), poster["color"])
	var label := Label3D.new()
	label.text = poster["text"]
	label.font_size = 110
	label.outline_size = 32
	label.pixel_size = 0.0085
	label.position = Vector3(0, post_height + BOARD_HEIGHT / 2, 0.14)
	billboard.add_child(label)
	if post_height > 2.5:
		Greybox.box(billboard, "Catwalk", Vector3(0, post_height - 0.08, 0.125 + CATWALK / 2),
			Vector3(WIDTH, 0.16, CATWALK), COLOR_STEEL)
		var ladder := Ladder.create(post_height)
		ladder.position = Vector3(WIDTH / 2, 0, 0.125 + CATWALK / 2)
		ladder.rotation.y = PI / 2
		billboard.add_child(ladder)
	return billboard
