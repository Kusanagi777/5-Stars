extends Control
## Draws the five wanted stars, lit up to the current star count.

const COLOR_LIT := Color(1.0, 0.82, 0.2)
const COLOR_DIM := Color(1.0, 1.0, 1.0, 0.2)
const STAR_SIZE := 16.0
const STAR_SPACING := 40.0

var stars := 1:
	set(value):
		stars = value
		queue_redraw()


func _draw() -> void:
	for index in Heat.MAX_STARS:
		var centre := Vector2(STAR_SPACING * (index + 0.5), size.y / 2)
		draw_colored_polygon(_star_points(centre), COLOR_LIT if index < stars else COLOR_DIM)


func _star_points(centre: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for corner in 10:
		var radius := STAR_SIZE if corner % 2 == 0 else STAR_SIZE * 0.45
		points.append(centre + Vector2.UP.rotated(corner * TAU / 10) * radius)
	return points
