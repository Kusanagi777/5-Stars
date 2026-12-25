extends Control
## Draws the five wanted stars, lit up to the current star count.

const COLOR_LIT := Color(1.0, 0.82, 0.2)
const COLOR_DIM := Color(1.0, 1.0, 1.0, 0.2)
const STAR_SIZE := 17.0
const STAR_SPACING := 40.0
const POP_TIME := 0.45

## True while the police are wanted-level hunting but have lost sight of
## the player: the lit stars pulse, as they do while a search is on.
var searching := false:
	set(value):
		searching = value
		set_process(true)
		queue_redraw()

var stars := 1:
	set(value):
		# A star gained lands with a bounce; one lost shrinks away.
		for index in Heat.MAX_STARS:
			if index >= stars and index < value:
				_pop[index] = POP_TIME
			elif index < stars and index >= value:
				_pop[index] = -POP_TIME
		stars = value
		set_process(true)
		queue_redraw()

## Seconds left of each star's bounce (above zero) or fade (below).
var _pop: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]


func _ready() -> void:
	set_process(false)


func _process(delta: float) -> void:
	var moving := false
	for index in _pop.size():
		_pop[index] = move_toward(_pop[index], 0.0, delta / maxf(Engine.time_scale, 0.05))
		moving = moving or _pop[index] != 0.0
	if not moving and not searching:
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var lit := COLOR_LIT
	if searching:
		lit.a = 0.45 + 0.55 * absf(sin(Time.get_ticks_msec() / 280.0))
	var star: Texture2D = UiTheme.ICONS[&"star"]
	var box := Vector2(STAR_SIZE, STAR_SIZE) * 2
	for index in Heat.MAX_STARS:
		var middle := Vector2(STAR_SPACING * (index + 0.5), size.y / 2)
		var color := lit if index < stars else COLOR_DIM
		var grown := 1.0
		if _pop[index] > 0.0:
			# Lands big and white, overshoots, settles.
			var t := 1.0 - _pop[index] / POP_TIME
			grown = 1.0 + 1.3 * (1.0 - t) * (1.0 - t) + 0.18 * sin(t * PI * 3.0) * (1.0 - t)
			color = COLOR_LIT.lerp(Color.WHITE, (1.0 - t) * 0.8)
		elif _pop[index] < 0.0:
			var t := -_pop[index] / POP_TIME
			grown = 1.0 + 0.25 * t
			color = COLOR_DIM.lerp(COLOR_LIT, t)
		var sized := box * grown
		var corner := middle - sized / 2
		# A shadow first, so the stars read against a bright sky.
		draw_texture_rect(star, Rect2(corner + Vector2(2, 2), sized), false, Color(0, 0, 0, 0.55 if index < stars else 0.25))
		draw_texture_rect(star, Rect2(corner, sized), false, color)
