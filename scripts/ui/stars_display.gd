extends Control
## Draws the five wanted stars, lit up to the current star count.

const COLOR_LIT := Color(1.0, 0.82, 0.2)
const COLOR_DIM := Color(1.0, 1.0, 1.0, 0.2)
const STAR_SIZE := 17.0
const STAR_SPACING := 40.0

var stars := 1:
	set(value):
		stars = value
		queue_redraw()


func _draw() -> void:
	var star: Texture2D = UiTheme.ICONS[&"star"]
	var box := Vector2(STAR_SIZE, STAR_SIZE) * 2
	for index in Heat.MAX_STARS:
		var corner := Vector2(STAR_SPACING * (index + 0.5), size.y / 2) - box / 2
		# A shadow first, so the stars read against a bright sky.
		draw_texture_rect(star, Rect2(corner + Vector2(2, 2), box), false, Color(0, 0, 0, 0.55 if index < stars else 0.25))
		draw_texture_rect(star, Rect2(corner, box), false, COLOR_LIT if index < stars else COLOR_DIM)
