class_name UiTheme
extends RefCounted
## The look of the game's screens: a display font, dark plates behind text, and
## buttons and bars to match. Built from Kenney's UI Pack (panels, font)
## and Wenrexa's weapon icons, from the packs Jacob collected.

const FONT := preload("res://assets/ui/kenney_future_narrow.ttf")
const PANEL := preload("res://assets/ui/panel.png")
const BUTTON := preload("res://assets/ui/button.png")
const ICONS := {
	&"star": preload("res://assets/ui/icon_star.png"),
	&"pistol": preload("res://assets/ui/icon_pistol.png"),
	&"shotgun": preload("res://assets/ui/icon_shotgun.png"),
	&"rifle": preload("res://assets/ui/icon_rifle.png"),
	&"ammo": preload("res://assets/ui/icon_ammo.png"),
	&"health": preload("res://assets/ui/icon_health.png"),
}
const INK := Color(0.07, 0.08, 0.1, 0.82)
const GOLD := Color(1.0, 0.82, 0.2)
const CASH_GREEN := Color(0.45, 0.9, 0.5)
const DANGER := Color(0.85, 0.2, 0.18)
const BUTTON_IDLE := Color(0.2, 0.22, 0.27)
const BUTTON_HOT := Color(0.85, 0.65, 0.15)
## How far the corners of the panel picture reach in, in pixels.
const CORNER := 10

static var _theme: Theme


static func theme() -> Theme:
	if _theme != null:
		return _theme
	_theme = Theme.new()
	# The display font is all capitals and wide, so it is kept for short
	# things (buttons, cash, the weapon); sentences stay in the plain font.
	_theme.set_font(&"font", &"Button", FONT)
	_theme.set_font_size(&"font_size", &"Button", 15)
	_theme.set_color(&"font_outline_color", &"Label", Color.BLACK)
	_theme.set_constant(&"outline_size", &"Label", 5)

	_theme.set_stylebox(&"panel", &"PanelContainer", _box(PANEL, Color(0.09, 0.1, 0.13, 0.96), 4, 4))
	_theme.set_stylebox(&"normal", &"Button", _box(BUTTON, BUTTON_IDLE, 14, 8))
	_theme.set_stylebox(&"hover", &"Button", _box(BUTTON, BUTTON_IDLE.lightened(0.15), 14, 8))
	_theme.set_stylebox(&"pressed", &"Button", _box(BUTTON, BUTTON_HOT.darkened(0.2), 14, 8))
	_theme.set_stylebox(&"disabled", &"Button", _box(BUTTON, Color(0.14, 0.15, 0.17, 0.7), 14, 8))
	_theme.set_stylebox(&"focus", &"Button", _box(BUTTON, BUTTON_HOT, 14, 8))
	_theme.set_color(&"font_color", &"Button", Color(0.92, 0.92, 0.9))
	_theme.set_color(&"font_focus_color", &"Button", Color(0.1, 0.08, 0.02))
	_theme.set_color(&"font_hover_color", &"Button", Color.WHITE)
	_theme.set_color(&"font_disabled_color", &"Button", Color(0.6, 0.6, 0.6, 0.6))

	_theme.set_stylebox(&"background", &"ProgressBar", _bar(Color(0.05, 0.05, 0.06, 0.75)))
	_theme.set_stylebox(&"fill", &"ProgressBar", _bar(GOLD))
	return _theme


## The dark plate that sits behind a line of text on the game screen.
## `left` makes room for an icon before the text.
static func plate(left := 12.0) -> StyleBoxTexture:
	var box := _box(PANEL, INK, 12, 5)
	box.content_margin_left = left
	return box


static func _box(texture: Texture2D, tint: Color, side: float, top: float) -> StyleBoxTexture:
	var box := StyleBoxTexture.new()
	box.texture = texture
	box.modulate_color = tint
	for margin in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		box.set_texture_margin(margin, CORNER)
	box.content_margin_left = side
	box.content_margin_right = side
	box.content_margin_top = top
	box.content_margin_bottom = top
	return box


static func _bar(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(4)
	return box


## A number with commas between the thousands.
static func grouped(amount: int) -> String:
	var digits := str(absi(amount))
	var out := ""
	for index in digits.length():
		if index > 0 and (digits.length() - index) % 3 == 0:
			out += ","
		out += digits[index]
	return ("-" if amount < 0 else "") + out


## A bar's fill in another colour, for health and the like.
static func fill(color: Color) -> StyleBoxFlat:
	return _bar(color)
