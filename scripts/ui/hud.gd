extends CanvasLayer
## On-screen display: wanted stars, cash and loot, how close witnesses are to
## noticing a crime, and the prompt for whatever the player can interact with.

@onready var _stars: Control = $Stars
@onready var _money: Label = $Money
@onready var _detection: ProgressBar = $Detection
@onready var _notice: Label = $Notice
@onready var _prompt: Label = $Prompt
@onready var _progress: ProgressBar = $Progress
@onready var _scanner: Label = $Scanner
## The name of the district the player is standing in.
var district := ""
var _district: Label
var _description: HBoxContainer
var _outfit_tag: Label
var _car_tag: Label
var _face_tag: Label
var _focus: ProgressBar
var _said := ""
var _said_left := 0.0
var _warning := ""
var _warning_left := 0.0
@onready var _health: ProgressBar = $Health
@onready var _weapon: Label = $Weapon
@onready var _crosshair: ColorRect = $Crosshair
@onready var _controls: Label = $Controls

const KEYBOARD_HINT := "WASD move   Shift sprint   Ctrl crouch   Space jump or climb   E interact   Tab loadout   M map   P phone   H bandana   Click attack   Right-click aim   R reload   V focus   1-4 draw weapon   Q holster   F cover (hold to surrender, E knocks on the wall)   Hold X weapon wheel   Z use gadget   5 next gadget   G drop"
const KEYBOARD_DRIVING_HINT := "W accelerate   S brake and reverse   A/D steer   Space handbrake   Right-click aim   Click fire   R reload   1-2 draw side arm   V focus   Z use gadget   Hold Ctrl duck when stopped   Click (no gun) shove door   T auto-drive   H bandana   M map   E get out, or jump out at speed"
const CONTROLLER_DRIVING_HINT := "RT accelerate   LT brake and reverse   Left stick steer   A handbrake   LB aim   RB fire or shove door   R3 reload   L3+R3 focus   Hold B duck when stopped   D-pad right use gadget, left next gadget (LB held: side arm), down bandana   L3 auto-drive   View map   X get out, or jump out at speed"
const CONTROLLER_HINT := "Left stick move (click to sprint)   Right stick look   A jump or climb   B crouch   X interact   Y loadout   View map   LT aim   RT attack   R3 reload   L3+R3 focus   RB cover (hold to surrender, X knocks on the wall)   Hold LB weapon wheel   D-pad right use gadget, left next gadget, up phone, down bandana"

## True once the last thing the player touched was a controller.
const HIT_MARKER_TIME := 0.25
## Seconds the screen stays dark after being caught or shot down.
const VERDICT_TIME := 2.2
const WHEEL_RADIUS := 170.0
## The minimap: its size on screen, and pixels to a metre on foot and at
## speed in a car, when it draws back to show more road ahead.
## Seconds the list of controls stays up after it changes, and how long
## the player stands still before it comes back.
const HINT_TIME := 14.0
const HINT_STILL := 5.0
## The counters close this share of the gap each second, and never slower
## than `COUNT_LEAST` dollars a second.
const COUNT_RATE := 5.0
const COUNT_LEAST := 60.0
const MONEY_SWELL := 0.16
const POPUP_TIME := 1.5
## Below this share of full health the edges of the screen pulse red.
const LOW_HEALTH := 0.35
const MINIMAP_SIZE := Vector2(256, 164)
const MINIMAP_ZOOM := 1.05
const MINIMAP_ZOOM_FAST := 0.45
const MINIMAP_FAST := 25.0
var using_controller := false

var _busted_time := 0.0
var _shown_cash := -1.0
var _shown_loot := 0.0
var _money_pop := 0.0
var _hurt := 0.0
var _last_health := INF
var _hurt_edges: ColorRect
var _hints_left := 0.0
var _still_for := 0.0
var _hit_left := 0.0
var _hit_marker: Label
var _verdict: ColorRect
var _verdict_label: Label
var _verdict_left := 0.0
var _gear: GearDisplay
var _wheel: Control
var _wheel_labels: Array[Label] = []
var _wheel_gadget: Label
var _busted_text := ""
var _weapon_icon: TextureRect
var _health_icon: TextureRect
var _minimap: MapView
var _career: CareerPanel
var _plate := UiTheme.plate()
var _plate_with_icon := UiTheme.plate(52.0)


func _ready() -> void:
	if Loadout.refunded > 0:
		say("Some of your gear is no longer sold. $%s has been paid into your bank" % UiTheme.grouped(Loadout.refunded), 8.0)
		Loadout.refunded = 0
	# The control hints sit along the bottom, small and out of the way of
	# the stars, and wrap rather than run off the screen.
	_controls.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_controls.offset_left = 260.0
	_controls.offset_right = -260.0
	_controls.offset_top = -72.0
	_controls.offset_bottom = -8.0
	_controls.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_controls.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_controls.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_controls.add_theme_font_size_override(&"font_size", 13)
	_controls.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_controls.add_theme_constant_override(&"outline_size", 4)
	_controls.modulate.a = 0.8
	# A cross that flashes over the crosshair when an attack lands.
	_hit_marker = Label.new()
	_hit_marker.text = "x"
	_hit_marker.add_theme_font_size_override(&"font_size", 30)
	_hit_marker.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_hit_marker.add_theme_constant_override(&"outline_size", 4)
	_hit_marker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hit_marker.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hit_marker.size = Vector2(40, 40)
	_hit_marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hit_marker.visible = false
	add_child(_hit_marker)
	Heat.stars_changed.connect(func(stars: int) -> void: _stars.stars = stars)
	Wallet.changed.connect(_update_money)
	Loadout.changed.connect(_update_money)
	_stars.stars = Heat.stars
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch != null:
		dispatch.busted.connect(_on_busted)
	_update_money()
	# The name of the district the player is in, under the cash.
	_district = Label.new()
	_district.name = "District"
	_district.position = Vector2(16, 104)
	_district.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_district.add_theme_constant_override(&"outline_size", 6)
	_district.modulate = Color(1, 1, 1, 0.8)
	add_child(_district)
	# Under the stars: what the police know the suspect by. A tag is amber
	# while the player still fits it and fades once they have shed it.
	_description = HBoxContainer.new()
	_description.name = "Description"
	_description.alignment = BoxContainer.ALIGNMENT_END
	_description.add_theme_constant_override(&"separation", 14)
	_description.anchor_left = 1.0
	_description.anchor_right = 1.0
	_description.offset_left = -436.0
	_description.offset_right = -16.0
	_description.offset_top = 54.0
	_description.offset_bottom = 76.0
	_description.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_description)
	_face_tag = _description_tag()
	_outfit_tag = _description_tag()
	_car_tag = _description_tag()
	_add_focus_bar()
	_add_hurt_edges()
	_gear = GearDisplay.new()
	add_child(_gear)
	move_child(_gear, 2)
	add_child(ThreatRing.new())
	Juice.popup.connect(_on_popup)
	_dress()
	_career = CareerPanel.new()
	add_child(_career)
	_add_minimap()
	# Under the whole display, so that Focus leaves it in colour.
	var focus_view := FocusView.new()
	add_child(focus_view)
	move_child(focus_view, 0)
	add_to_group(&"hud")


## The minimap sits over the health bar, turned so that the way the player
## is looking is up. The pin of the tracked marker goes over the world.
func _add_minimap() -> void:
	var pin := MarkerPin.new()
	add_child(pin)
	move_child(pin, 0)
	var frame := Panel.new()
	var edge := StyleBoxFlat.new()
	edge.bg_color = MapView.COLOR_FOG
	edge.border_color = Color(0.03, 0.03, 0.04, 0.9)
	edge.set_border_width_all(3)
	frame.add_theme_stylebox_override(&"panel", edge)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	frame.offset_left = 16.0
	frame.offset_right = 16.0 + MINIMAP_SIZE.x
	frame.offset_bottom = -50.0
	frame.offset_top = -50.0 - MINIMAP_SIZE.y
	add_child(frame)
	_minimap = MapView.new()
	_minimap.is_minimap = true
	_minimap.zoom = MINIMAP_ZOOM
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	frame.add_child(_minimap)


## A thin bar under the health bar for how much Focus is left.
func _add_focus_bar() -> void:
	_focus = ProgressBar.new()
	_focus.show_percentage = false
	_focus.max_value = 1.0
	_focus.step = 0.001
	_focus.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_focus.custom_minimum_size = Vector2(220, 5)
	_focus.offset_left = 52.0
	_focus.offset_right = 272.0
	_focus.offset_top = -12.0
	_focus.offset_bottom = -7.0
	add_child(_focus)
	_focus.add_theme_stylebox_override(&"fill", UiTheme.fill(UiTheme.GOLD))


## Shows a line at the top of the screen for a few seconds, unless
## something more urgent has it.
## What to say about a car's tyres, if anything.
func _tyres(car: Car) -> String:
	if car.tyres_flat:
		return "Burst tyres   "
	return "Tyres going: %d s   " % ceili(car.run_flat_left) if car.run_flat_left > 0.0 else ""


func say(text: String, seconds := 4.0) -> void:
	_said = text
	_said_left = seconds


## The same for something the player has to act on at once, which goes
## above the police notices.
func warn(text: String, seconds := 4.0) -> void:
	_warning = text
	_warning_left = seconds


## Blinds the player for a moment, as a flashbang does.
func white_out(strength: float) -> void:
	_gear.white_out(strength)


func _update_minimap(player: Player, delta: float) -> void:
	_minimap.centre = CityMap.flat(player.global_position)
	_minimap.turn = player.camera_yaw()
	var pace := absf(player.vehicle.speed) / MINIMAP_FAST if player.vehicle != null else 0.0
	var wanted := lerpf(MINIMAP_ZOOM, MINIMAP_ZOOM_FAST, clampf(pace, 0.0, 1.0))
	_minimap.zoom = lerpf(_minimap.zoom, wanted, minf(delta * 2.0, 1.0))



## Gives the display its look: the font, dark plates behind the text that
## has to be read against the city, and icons for the weapon and health.
func _dress() -> void:
	for child in get_children():
		if child is Control:
			child.theme = UiTheme.theme()
	for label: Label in [_money, _prompt, _notice, _weapon, _scanner]:
		label.add_theme_stylebox_override(&"normal", _plate)
	for label: Label in [_money, _weapon, _district]:
		label.add_theme_font_override(&"font", UiTheme.FONT)
	_money.add_theme_color_override(&"font_color", UiTheme.CASH_GREEN)
	_controls.offset_left = 300.0
	_controls.offset_right = -345.0
	_district.position.y = 124.0
	_scanner.position.y = 92.0
	_health.add_theme_stylebox_override(&"fill", UiTheme.fill(UiTheme.DANGER))
	_health.offset_left = 52.0
	_health.offset_right = 272.0
	_detection.add_theme_stylebox_override(&"fill", UiTheme.fill(Color(0.95, 0.95, 0.95)))
	_health_icon = _icon(&"health", 28.0)
	_health_icon.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_health_icon.position = Vector2(16, get_viewport().get_visible_rect().size.y - 40)
	_weapon_icon = _icon(&"pistol", 34.0)
	_weapon_icon.visible = false


func _icon(icon: StringName, across: float) -> TextureRect:
	var made := TextureRect.new()
	made.texture = UiTheme.ICONS[icon]
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.size = Vector2(across, across)
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(made)
	return made


## Shrinks a plated label to its text and puts it where it belongs: `at`
## is the point its `anchor` corner sits on, as fractions of its size.
func _place(label: Label, at: Vector2, anchor: Vector2) -> void:
	label.reset_size()
	label.position = at - label.size * anchor


## The picture for the weapon in hand, or none for fists and tools.
func _weapon_picture(weapon_name: String) -> StringName:
	var lower := weapon_name.to_lower()
	if lower.contains("shotgun"):
		return &"shotgun"
	if lower.contains("rifle") or lower.contains("submachine") or lower.contains("machine gun"):
		return &"rifle"
	if lower.contains("pistol") or lower.contains("revolver") or lower.contains("stun gun"):
		return &"pistol"
	return &""


func _input(event: InputEvent) -> void:
	# Prompts follow whichever device was used last.
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		using_controller = true
	elif event is InputEventKey or event is InputEventMouseButton:
		using_controller = false
	_controls.text = CONTROLLER_HINT if using_controller else KEYBOARD_HINT


## The weapon wheel: five names in a ring round the middle of the screen,
## with the one that is picked lit up.
func _update_wheel(combat: PlayerCombat) -> void:
	if _wheel == null:
		_wheel = Control.new()
		_wheel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_wheel)
		var shade := ColorRect.new()
		shade.color = Color(0, 0, 0, 0.45)
		shade.set_anchors_preset(Control.PRESET_FULL_RECT)
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wheel.add_child(shade)
		_wheel.set_anchors_preset(Control.PRESET_FULL_RECT)
		for i in 5:
			var label := Label.new()
			label.add_theme_font_size_override(&"font_size", 22)
			label.add_theme_color_override(&"font_outline_color", Color.BLACK)
			label.add_theme_constant_override(&"outline_size", 5)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.size = Vector2(220, 60)
			_wheel.add_child(label)
			_wheel_labels.append(label)
		_wheel_gadget = Label.new()
		_wheel_gadget.add_theme_font_size_override(&"font_size", 16)
		_wheel_gadget.add_theme_color_override(&"font_outline_color", Color.BLACK)
		_wheel_gadget.add_theme_constant_override(&"outline_size", 5)
		_wheel_gadget.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_wheel_gadget.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_wheel_gadget.size = Vector2(180, 60)
		_wheel_gadget.modulate = Color(0.75, 0.9, 1.0)
		_wheel.add_child(_wheel_gadget)
	_wheel.visible = combat.wheel_open
	if not combat.wheel_open:
		return
	var centre := get_viewport().get_visible_rect().size / 2
	var choices := combat.wheel_choices()
	for i in 5:
		var label := _wheel_labels[i]
		var turn := i * TAU / 5.0
		label.position = centre + Vector2(sin(turn), -cos(turn)) * WHEEL_RADIUS - label.size / 2
		var id := choices[i]
		label.text = (String(Loadout.ITEMS[Loadout.melee]["name"]) if Loadout.melee != &"" else "Fists") if id == &"" else ("Empty" if id == &"none" else String(Loadout.ITEMS[id]["name"]))
		var picked := i == combat.wheel_pick
		label.modulate = Color(1.0, 0.85, 0.2) if picked else (Color(1, 1, 1, 0.35) if id == &"none" else Color.WHITE)
		label.scale = Vector2.ONE * (1.25 if picked else 1.0)
		label.pivot_offset = label.size / 2
	# The gadget sits in the middle, and its button steps through them.
	_wheel_gadget.visible = Loadout.gadget != &""
	if _wheel_gadget.visible:
		_wheel_gadget.text = "%s (%d)\n%s for the next" % [Loadout.ITEMS[Loadout.gadget]["name"], Loadout.count(Loadout.gadget),
			"D-pad left" if using_controller else "5"]
		_wheel_gadget.position = centre - _wheel_gadget.size / 2


## White for a hit, red for one that finished them.
func _on_hit_landed(killed: bool, headshot: bool) -> void:
	_hit_left = HIT_MARKER_TIME * (1.6 if headshot else 1.0)
	_hit_marker.text = "X" if headshot else "x"
	_hit_marker.add_theme_color_override(&"font_color", Color(1.0, 0.25, 0.2) if killed else Color.WHITE)


func _process(delta: float) -> void:
	_busted_time = maxf(_busted_time - delta, 0.0)
	_said_left = maxf(_said_left - delta, 0.0)
	_warning_left = maxf(_warning_left - delta, 0.0)
	if _verdict != null:
		_verdict_left = maxf(_verdict_left - delta, 0.0)
		_verdict.visible = _verdict_left > 0.0
		# Solid at first, fading out over the last second.
		_verdict.color = Color(0, 0, 0, clampf(_verdict_left, 0.0, 1.0))
		_verdict_label.modulate.a = clampf(_verdict_left, 0.0, 1.0)
	_update_witnesses()
	_update_prompt()
	_update_counting(delta / maxf(Engine.time_scale, 0.05))


func _update_money() -> void:
	var bank := "     Bank $%s" % UiTheme.grouped(Wallet.banked) if Wallet.banked > 0 else ""
	var marked := "     Marked $%s" % UiTheme.grouped(Wallet.marked) if Wallet.marked > 0 else ""
	if _shown_cash < 0.0:
		_shown_cash = Wallet.cash
		_shown_loot = Wallet.loot_value
	elif roundi(_shown_cash) != Wallet.cash or roundi(_shown_loot) != Wallet.loot_value:
		_money_pop = 1.0
	_money.text = "$%s%s%s     Loot $%s  (%d of %d)" % [
		UiTheme.grouped(roundi(_shown_cash)), bank, marked, UiTheme.grouped(roundi(_shown_loot)), Wallet.loot_count, Loadout.loot_capacity]
	_money.reset_size()


## The cash and loot on show count up or down to what is really held, and
## the plate swells for a moment when either changes.
func _update_counting(real: float) -> void:
	var cash_off := Wallet.cash - _shown_cash
	var loot_off := Wallet.loot_value - _shown_loot
	if cash_off != 0.0 or loot_off != 0.0:
		_shown_cash = move_toward(_shown_cash, Wallet.cash, maxf(absf(cash_off) * COUNT_RATE, COUNT_LEAST) * real)
		_shown_loot = move_toward(_shown_loot, Wallet.loot_value, maxf(absf(loot_off) * COUNT_RATE, COUNT_LEAST) * real)
		_update_money()
	_money_pop = move_toward(_money_pop, 0.0, real * 3.0)
	_money.pivot_offset = Vector2(0.0, _money.size.y / 2)
	_money.scale = Vector2.ONE * (1.0 + MONEY_SWELL * _money_pop * _money_pop)


## A line that floats up from under the cash and fades: money made or lost.
func _on_popup(text: String, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.theme = UiTheme.theme()
	label.add_theme_font_override(&"font", UiTheme.FONT)
	label.add_theme_font_size_override(&"font_size", 22)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 6)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Several at once line up under each other instead of piling up.
	var waiting := get_tree().get_nodes_in_group(&"money_popups").size()
	label.position = Vector2(28.0, 196.0 + 26.0 * waiting)
	label.add_to_group(&"money_popups")
	add_child(label)
	label.pivot_offset = Vector2(0.0, 14.0)
	label.scale = Vector2.ONE * 1.5
	var rise := label.create_tween()
	rise.set_ignore_time_scale(true)
	rise.set_parallel(true)
	rise.tween_property(label, ^"scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(label, ^"position:y", label.position.y - 34.0, POPUP_TIME).set_ease(Tween.EASE_OUT)
	rise.tween_property(label, ^"modulate:a", 0.0, 0.4).set_delay(POPUP_TIME - 0.4)
	rise.chain().tween_callback(label.queue_free)


## Red at the edges of the screen: a flash when hurt, and a slow pulse when
## nearly dead.
func _add_hurt_edges() -> void:
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
uniform float strength = 0.0;
void fragment() {
	vec2 from_middle = (UV - 0.5) * vec2(1.0, 0.8);
	float edge = smoothstep(0.36, 0.72, length(from_middle));
	COLOR = vec4(0.75, 0.04, 0.03, edge * strength);
}
"""
	_hurt_edges = ColorRect.new()
	_hurt_edges.name = "HurtEdges"
	_hurt_edges.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_edges.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = shader
	_hurt_edges.material = material
	add_child(_hurt_edges)
	move_child(_hurt_edges, 1)


func _update_hurt_edges(player: Player, real: float) -> void:
	if player.health < _last_health - 0.5:
		_hurt = minf(_hurt + 0.35 + (_last_health - player.health) / 60.0, 1.0)
	_last_health = player.health
	_hurt = move_toward(_hurt, 0.0, real * 1.6)
	var low := clampf(1.0 - player.health / (player.max_health * LOW_HEALTH), 0.0, 1.0)
	var pulse := low * (0.22 + 0.13 * sin(Time.get_ticks_msec() / 260.0))
	(_hurt_edges.material as ShaderMaterial).set_shader_parameter(&"strength", clampf(maxf(_hurt * 0.7, pulse), 0.0, 1.0))


## The list of controls is in the way once it is known. It shows for a
## while whenever it changes (on foot, at the wheel, another device), and
## comes back for a player who stands still as if wondering what to press.
func _update_hints(player: Player) -> void:
	var delta := get_process_delta_time()
	var hints := CONTROLLER_HINT if using_controller else KEYBOARD_HINT
	if player.vehicle != null:
		hints = CONTROLLER_DRIVING_HINT if using_controller else KEYBOARD_DRIVING_HINT
	if hints != _controls.text:
		_controls.text = hints
		_hints_left = HINT_TIME
	var still := player.velocity.length() < 0.2 and (player.vehicle == null or absf(player.vehicle.speed) < 0.2)
	_still_for = _still_for + delta if still else 0.0
	_career.is_wanted = _still_for > HINT_STILL
	if _still_for > HINT_STILL:
		_hints_left = maxf(_hints_left, 1.0)
	_hints_left = maxf(_hints_left - delta, 0.0)
	_controls.modulate.a = move_toward(_controls.modulate.a, 0.8 if _hints_left > 0.0 else 0.0, delta * 1.5)


func _description_tag() -> Label:
	var tag := Label.new()
	tag.add_theme_font_size_override(&"font_size", 13)
	tag.add_theme_color_override(&"font_outline_color", Color.BLACK)
	tag.add_theme_constant_override(&"outline_size", 5)
	_description.add_child(tag)
	return tag


## Shows which parts of the suspect's description the police hold, and
## whether the player still fits each.
func _update_description(dispatch: PoliceDispatch) -> void:
	_description.visible = Heat.stars >= 2 and Heat.has_description
	_stars.searching = Heat.stars >= 2 and dispatch != null and not dispatch.player_spotted
	if not _description.visible:
		return
	var fits := Color(1.0, 0.62, 0.2)
	var shed := Color(1, 1, 1, 0.4)
	_face_tag.text = "FACE KNOWN" if Heat.known_face else "FACE NOT SEEN"
	_face_tag.modulate = fits if Heat.known_face else shed
	_outfit_tag.visible = Heat.known_outfit != &""
	_outfit_tag.text = "OUTFIT KNOWN" if Heat.fits_outfit else "OUTFIT CHANGED"
	_outfit_tag.modulate = fits if Heat.fits_outfit else shed
	_car_tag.visible = Heat.known_car != 0
	_car_tag.text = "CAR KNOWN" if Heat.fits_car else "CAR DITCHED"
	_car_tag.modulate = fits if Heat.fits_car else shed


func _update_witnesses() -> void:
	var awareness := 0.0
	var reporting := false
	for civilian: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		match civilian.state:
			Civilian.State.ROUTINE:
				awareness = maxf(awareness, civilian.perception.awareness)
			Civilian.State.ALARMED:
				reporting = reporting or (civilian.is_reporting and not civilian.is_held_up)

	var upload_left := INF
	for cctv: Cctv in get_tree().get_nodes_in_group(&"cctv"):
		upload_left = minf(upload_left, cctv.upload_left)
	var recorded := false
	for camera: SecurityCamera in get_tree().get_nodes_in_group(&"cameras"):
		awareness = maxf(awareness, camera.perception.awareness)
		recorded = recorded or camera.since_recorded < 3.0

	var arrest := 0.0
	var taser_aimed := false
	var shooting := false
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		awareness = maxf(awareness, officer.perception.awareness)
		arrest = maxf(arrest, officer.arrest_progress)
		taser_aimed = taser_aimed or officer.is_aiming_taser
		shooting = shooting or (officer.is_shooting and officer.state == Officer.State.CHASE)

	var player := get_tree().get_first_node_in_group(&"player") as Player
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	_update_scanner(player)
	_update_description(dispatch)
	if player != null:
		_update_minimap(player, get_process_delta_time())
		district = Districts.at(player.global_position)["name"]
		_district.text = district
		_update_hurt_edges(player, get_process_delta_time() / maxf(Engine.time_scale, 0.05))
		_health.max_value = player.max_health
		_health.value = player.health
		_focus.value = player.combat.focus
		var combat := player.combat
		_weapon.text = combat.weapon_name
		if combat.is_reloading:
			_weapon.text += "   Reloading..."
		elif combat.magazine_size > 0:
			_weapon.text += "   %d / %d" % [combat.rounds, combat.magazine_size]
		# The crosshair tightens to a point when aiming.
		var size := 4.0 if player.is_aiming or not combat.is_armed else 12.0
		_crosshair.size = Vector2(size, size)
		_crosshair.position = get_viewport().get_visible_rect().size / 2 - _crosshair.size / 2
		_crosshair.color.a = 1.0 if player.is_aiming or not combat.is_armed else 0.45
		_crosshair.visible = (player.vehicle == null or combat.can_fire_from_car) and not player.is_scoped
		if not combat.hit_landed.is_connected(_on_hit_landed):
			combat.hit_landed.connect(_on_hit_landed)
		_hit_left = maxf(_hit_left - get_process_delta_time(), 0.0)
		_hit_marker.visible = _hit_left > 0.0
		_hit_marker.modulate.a = _hit_left / HIT_MARKER_TIME
		_hit_marker.position = get_viewport().get_visible_rect().size / 2 - _hit_marker.size / 2
		_update_wheel(combat)
		_update_hints(player)
		if player.vehicle != null:
			_weapon.text = "%s   %d km/h   %s%s%s" % ["Auto" if player.vehicle.auto != null else "Driving", roundi(absf(player.vehicle.speed) * 3.6), _tyres(player.vehicle),
				{&"plain": "Tracker   ", &"live": "Live tracker   "}.get(player.vehicle.tracker, ""), _weapon.text]
		elif player.carried != null:
			_weapon.text = "Carrying a %s (%s to drop)" % [
				"captive" if player.carried.alive else "body", "D-pad down" if using_controller else "G"]

	if player != null:
		var screen := get_viewport().get_visible_rect().size
		var picture := _weapon_picture(player.combat.weapon_name) if player.vehicle == null and player.carried == null else &""
		_weapon.add_theme_stylebox_override(&"normal", _plate_with_icon if picture != &"" else _plate)
		_place(_weapon, screen - Vector2(16, 16), Vector2.ONE)
		_weapon_icon.visible = picture != &""
		if picture != &"":
			_weapon_icon.texture = UiTheme.ICONS[picture]
			_weapon_icon.position = _weapon.position + Vector2(10, (_weapon.size.y - _weapon_icon.size.y) / 2)
		_gear.refresh(player, _weapon.position + Vector2(_weapon.size.x, 0), using_controller)
		_health_icon.position = Vector2(16, screen.y - 40)

	# Show the most urgent thing only.
	var notice := ""
	var alarm_left := 0.0
	for house: House in get_tree().get_nodes_in_group(&"houses"):
		alarm_left = maxf(alarm_left, house.alarm_left)
	var meter := 0.0
	if _busted_time > 0.0:
		notice = _busted_text
	elif player != null and player.is_surrendering:
		notice = "Hands up. Jump or sprint to break away"
	elif player != null and player.surrender_progress > 0.0:
		notice = "Keep holding to give yourself up"
	elif player != null and player.is_stunned and _dog_has_hold():
		notice = "A police dog has hold of you!"
		meter = arrest
	elif player != null and player.is_stunned:
		notice = "Tasered!"
		meter = arrest
	elif _warning_left > 0.0:
		notice = _warning
	elif shooting:
		notice = "The police are shooting at you!"
	elif arrest > 0.0:
		notice = "You are being arrested. Get away!"
		meter = arrest
	elif taser_aimed:
		notice = "An officer is aiming a taser. Break line of sight!"
	elif player != null and player.is_ducking and not player.is_hidden:
		notice = "They know you are in the car!"
	elif _in_helicopter_light():
		notice = "The helicopter has you in its light. Get under cover!"
	elif player != null and player.vehicle != null and player.vehicle.tracker_left < 6.0:
		notice = "%s The tracker calls the police in %d s" % [
			"Speed up!" if player.vehicle.tracker == &"live" else "Keep moving!", ceili(player.vehicle.tracker_left)]
	elif dispatch != null and dispatch.player_spotted:
		notice = "The police can see you"
	elif upload_left < INF:
		notice = "You are on camera. Wipe the recorder: footage uploads in %d s" % ceili(upload_left)
	elif player != null and player.is_hidden:
		notice = "Keeping your head down"
	elif Heat.stars >= 2:
		notice = "The police are searching for you"
	elif recorded and upload_left == INF:
		notice = "A camera recorded you!"
	elif reporting:
		notice = "A witness is calling the police!"
	elif alarm_left > 0.0:
		notice = "Alarm! Switch it off at the panel: %d s" % ceili(alarm_left)
	elif _said_left > 0.0:
		notice = _said
	elif Heat.stars == 1 and player != null and Heat.in_zone(player.global_position):
		notice = "Heat zone: police here remember you"
	elif Heat.in_safe_place:
		notice = "Safe: heat is cooling off"
	else:
		meter = awareness

	_notice.visible = notice != ""
	_notice.text = notice
	_place(_notice, Vector2(get_viewport().get_visible_rect().size.x / 2, 90), Vector2(0.5, 0))
	# Jacob asked for the bar that shows a witness noticing a crime to go.
	# The written notices above still say when someone has seen it.
	_detection.visible = false
	_detection.value = meter
	# Under a notice the meter moves down a line so the two do not overlap.
	_detection.position.y = 112.0 if notice != "" else 70.0


func _dog_has_hold() -> bool:
	for dog: PoliceDog in get_tree().get_nodes_in_group(&"police_dogs"):
		if dog.is_biting:
			return true
	return false


func _in_helicopter_light() -> bool:
	for helicopter: PoliceHelicopter in get_tree().get_nodes_in_group(&"police_helicopters"):
		if helicopter.sees_player:
			return true
	return false


func _update_scanner(player: Player) -> void:
	_scanner.visible = Loadout.owns(&"scanner") and player != null
	if not _scanner.visible:
		return
	var nearest := INF
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		nearest = minf(nearest, officer.global_position.distance_to(player.global_position))
	_scanner.text = "Scanner: nearest officer %d m" % int(nearest) if nearest < INF else "Scanner: no officers nearby"
	_scanner.reset_size()


func _on_busted(cash_lost: int, loot_lost: int, killed: bool) -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	var headline := "SHOT DOWN!" if killed else "BUSTED!"
	_busted_text = "%s You lost $%s in cash and $%s of loot." % [headline, UiTheme.grouped(cash_lost), UiTheme.grouped(loot_lost)]
	if dispatch != null and dispatch.gave_up:
		_busted_text = "You gave yourself up and lost $%s in cash and $%s of loot." % [UiTheme.grouped(cash_lost), UiTheme.grouped(loot_lost)]
	_busted_time = 5.0
	# The screen cuts to black with the verdict, then clears.
	if _verdict == null:
		_verdict = ColorRect.new()
		_verdict.set_anchors_preset(Control.PRESET_FULL_RECT)
		_verdict.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_verdict)
		_verdict_label = Label.new()
		_verdict_label.set_anchors_preset(Control.PRESET_FULL_RECT)
		_verdict_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_verdict_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_verdict_label.add_theme_font_size_override(&"font_size", 96)
		_verdict.add_child(_verdict_label)
	_verdict_label.text = headline.trim_suffix("!")
	_verdict_label.add_theme_color_override(&"font_color", Color(0.8, 0.1, 0.1) if killed else Color(0.2, 0.45, 0.95))
	_verdict_left = VERDICT_TIME
	Sfx.play(&"door_break" if killed else &"lock", -4.0)


func _update_prompt() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var focused := player.focused if player != null else null
	_prompt.visible = focused != null
	_progress.visible = focused != null and player.interact_progress > 0.0
	if player != null and player.talk.is_busy:
		_prompt.visible = true
		_prompt.text = player.talk.prompt(using_controller)
		_progress.visible = player.talk.progress > 0.0
		_progress.value = player.talk.progress
	elif focused != null:
		_prompt.text = "Hold %s to %s" % ["X" if using_controller else "E", focused.get_prompt(player)]
		_progress.value = player.interact_progress
	elif player != null and player.vehicle != null:
		var action := player.vehicle.driver_prompt()
		_prompt.visible = action != ""
		_prompt.text = "Press %s to %s" % ["X" if using_controller else "E", action]
	if _prompt.visible:
		var screen := get_viewport().get_visible_rect().size
		_place(_prompt, Vector2(screen.x / 2, screen.y - 92), Vector2(0.5, 1))
