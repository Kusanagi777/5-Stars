class_name GearDisplay
extends Control
## The part of the display for what the player carries: the gadget that is
## picked, what is left of their body armour, the view down a scope, and
## the white of a flashbang.

const COLOR_ARMOUR := Color(0.35, 0.62, 0.95)
const COLOR_READY := Color(1.0, 0.45, 0.3)
## Seconds a full white-out takes to clear.
const BLIND_TIME := 4.0

var _gadget: Label
var _armour: ProgressBar
var _scope: ColorRect
var _white: ColorRect
var _white_left := 0.0


func _ready() -> void:
	name = "Gear"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = UiTheme.theme()
	_scope = _screen("""
shader_type canvas_item;
uniform float wide = 1.78;
void fragment() {
	vec2 at = (UV - 0.5) * vec2(wide, 1.0);
	float away = length(at);
	float line = 0.0014;
	float cross = (abs(at.x) < line || abs(at.y) < line) && away > 0.012 ? 0.9 : 0.0;
	// Marks to judge a drop or a lead by.
	float along = max(abs(at.x), abs(at.y));
	float aside = min(abs(at.x), abs(at.y));
	if (aside < 0.007 && along > 0.03 && along < 0.4 && fract(along / 0.05 + 0.5) < 0.03 / 0.5 * 1.0) { cross = 0.9; }
	float tube = smoothstep(0.43, 0.445, away);
	COLOR = vec4(0.0, 0.0, 0.0, max(tube, cross * (1.0 - tube)));
}
""")
	_white = ColorRect.new()
	_white.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_white.mouse_filter = MOUSE_FILTER_IGNORE
	_white.visible = false
	add_child(_white)

	_gadget = Label.new()
	_gadget.add_theme_font_override(&"font", UiTheme.FONT)
	_gadget.add_theme_stylebox_override(&"normal", UiTheme.plate())
	add_child(_gadget)
	_armour = ProgressBar.new()
	_armour.show_percentage = false
	_armour.max_value = Loadout.MAX_ARMOUR
	_armour.mouse_filter = MOUSE_FILTER_IGNORE
	_armour.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_armour.custom_minimum_size = Vector2(220, 7)
	_armour.offset_left = 52.0
	_armour.offset_right = 272.0
	_armour.offset_top = -46.0
	_armour.offset_bottom = -39.0
	_armour.add_theme_stylebox_override(&"fill", UiTheme.fill(COLOR_ARMOUR))
	add_child(_armour)


## Blinds the player: all white at a strength of 1, clearing slowly.
func white_out(strength: float) -> void:
	_white_left = maxf(_white_left, strength * BLIND_TIME)


## Called each frame. `beside` is the top right corner of the weapon plate's
## own place, which this one sits on top of.
func refresh(player: Player, beside: Vector2, using_controller: bool) -> void:
	var real := get_process_delta_time() / maxf(Engine.time_scale, 0.05)
	_white_left = maxf(_white_left - real, 0.0)
	_white.visible = _white_left > 0.0
	_white.color = Color(1, 1, 1, clampf(_white_left / BLIND_TIME * 1.6, 0.0, 1.0))
	_scope.visible = player.is_scoped
	if _scope.visible:
		(_scope.material as ShaderMaterial).set_shader_parameter(&"wide", size.x / maxf(size.y, 1.0))
	_armour.value = Loadout.armour
	_armour.visible = Loadout.armour > 0.0

	var button := "D-pad right" if using_controller else "Z"
	var words := ""
	var color := Color.WHITE
	if player.gadgets.has_charge_out():
		words = "Charge set   %s to set it off" % button
		color = COLOR_READY
	elif Loadout.gadget != &"":
		words = "%s   %d" % [Loadout.ITEMS[Loadout.gadget]["name"], Loadout.count(Loadout.gadget)]
		if Catalogue.is_kept(Loadout.gadget):
			words = Loadout.ITEMS[Loadout.gadget]["name"]
			if Loadout.gadget == &"sonar" and player.sneak.sonar_wait > 0.0:
				words += "   %d s" % ceili(player.sneak.sonar_wait)
	if player.sneak.camo_left > 0.0:
		words = "Camouflaged %d s%s" % [ceili(player.sneak.camo_left), "   " + words if words != "" else ""]
	if player.sneak.is_boxed:
		words = "In the box: keep still   %s to get out" % button
		color = COLOR_READY
	if player.gadgets.jam_left > 0.0:
		words = "Jamming %d s%s" % [ceili(player.gadgets.jam_left), "   " + words if words != "" else ""]
	if player.combat.drawn == &"rocket_launcher":
		words = "Rockets  %d%s" % [Loadout.count(&"rocket"), "   " + words if words != "" else ""]
	if player.sneak.is_spying:
		words = "Binoculars: look at someone to mark them   %s to lower" % button
	_gadget.visible = words != "" and (not player.is_scoped or player.sneak.is_spying)
	_gadget.text = words
	_gadget.add_theme_color_override(&"font_color", color)
	_gadget.reset_size()
	_gadget.position = beside - Vector2(_gadget.size.x, _gadget.size.y + 8.0)


## A sheet over the whole screen, drawn by a shader.
func _screen(code: String) -> ColorRect:
	var shader := Shader.new()
	shader.code = code
	var sheet := ColorRect.new()
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	var material_of := ShaderMaterial.new()
	material_of.shader = shader
	sheet.material = material_of
	sheet.visible = false
	add_child(sheet)
	return sheet
