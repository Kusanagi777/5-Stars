extends CanvasLayer
## The black market shop and the loadout screen. The dealer opens it as a
## shop; the loadout key opens it anywhere to change what is equipped. The
## game is paused while it is open.

const KIND_LABELS := {
	"costume": "Costume", "tool": "Tool", "side_arm": "Side arm", "heavy": "Heavy weapon", "melee": "Melee weapon",
	"gadget": "Gadget", "ammo": "Ammunition",
}
## The pages of the list, and the kinds of item on each. The last holds the
## upgrades, which are not items.
const SECTIONS: Array[Dictionary] = [
	{"name": "Guns", "kinds": ["side_arm", "heavy", "ammo"]},
	{"name": "Melee", "kinds": ["melee"]},
	{"name": "Gadgets", "kinds": ["gadget"]},
	{"name": "Tools", "kinds": ["tool"]},
	{"name": "Clothes", "kinds": ["costume"]},
	{"name": "Upgrades", "kinds": []},
]

var is_open := false

var _shop_mode := false
var _panel: PanelContainer
var _title: Label
var _summary: Label
var _rows: VBoxContainer
var _scroll: ScrollContainer
var _tabs: Array[Button] = []
## Which of SECTIONS is showing.
var section := 0
var _new_game: Button
var _new_game_armed := false
## True while the list is being rebuilt, so moving the focus back to where
## it was does not sound like the player moving it.
var _rebuilding := false


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"shop_screen")
	_build()
	_panel.visible = false
	Loadout.changed.connect(_refresh)
	Wallet.changed.connect(_refresh)
	Upgrades.changed.connect(_refresh)


func _input(event: InputEvent) -> void:
	if is_open:
		if event.is_action_pressed("loadout") or event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			turn_page(1 if event.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1)
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_Q, KEY_E]:
			turn_page(1 if event.physical_keycode == KEY_E else -1)
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("loadout") and not get_tree().paused:
		open_loadout()
		get_viewport().set_input_as_handled()


func open_shop() -> void:
	_open(true)


func open_loadout() -> void:
	_open(false)


func close() -> void:
	if is_open:
		Sfx.play(&"ui_close", -6.0)
	is_open = false
	_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func turn_page(step: int) -> void:
	show_section(posmod(section + step, SECTIONS.size()))


func show_section(index: int) -> void:
	section = index
	Sfx.play(&"ui_move", -8.0)
	# Start at the top of the page, not where the last one was left.
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	_scroll.scroll_vertical = 0
	_refresh()


func _open(shop_mode: bool) -> void:
	_shop_mode = shop_mode
	_new_game_armed = false
	is_open = true
	_panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play(&"ui_open", -6.0)
	_refresh()


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.theme()
	_panel.custom_minimum_size = Vector2(840, 620)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	add_child(_panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	_panel.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 30)
	_title.add_theme_color_override("font_color", UiTheme.GOLD)
	_title.add_theme_font_override("font", UiTheme.FONT)
	column.add_child(_title)

	_summary = Label.new()
	column.add_child(_summary)
	column.add_child(HSeparator.new())

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	column.add_child(tabs)
	for index in SECTIONS.size():
		var tab := Button.new()
		tab.text = SECTIONS[index]["name"]
		tab.toggle_mode = true
		tab.focus_mode = Control.FOCUS_NONE  # The bumpers turn the pages.
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(show_section.bind(index))
		tabs.add_child(tab)
		_tabs.append(tab)

	var scroll := ScrollContainer.new()
	_scroll = scroll
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows)

	var footer := HBoxContainer.new()
	column.add_child(footer)
	# Starting again takes two presses, so it cannot happen by accident.
	_new_game = Button.new()
	_new_game.pressed.connect(_on_new_game_pressed)
	_voice(_new_game)
	footer.add_child(_new_game)
	var hint := Label.new()
	hint.text = "Progress saves by itself.   Tab or Esc to close, Q and E to turn the page\nController: Y or B to close, A to choose, LB and RB to turn the page"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)


func _refresh() -> void:
	if not is_open:
		return
	_title.text = "Black market" if _shop_mode else "Loadout"
	_new_game.visible = not _shop_mode
	_new_game.text = "Press again to erase everything" if _new_game_armed else "New game"
	_summary.text = "Cash $%s    Bank $%s\nCostume: %s    Side arms: %s\nBack: %s    Hip: %s    Melee: %s    Gadget: %s" % [
		UiTheme.grouped(Wallet.cash), UiTheme.grouped(Wallet.banked), _item_name(Loadout.costume), _side_arm_names(),
		_item_name(Loadout.heavy_back), _item_name(Loadout.heavy_hip), _item_name(Loadout.melee), _item_name(Loadout.gadget),
	]
	_rebuilding = true
	# Rebuild the rows, keeping the controller's place in the list.
	var focused_row := 0
	var focus_owner := get_viewport().gui_get_focus_owner()
	if focus_owner != null and focus_owner.get_parent().get_parent() == _rows:
		focused_row = focus_owner.get_parent().get_index()
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	for index in _tabs.size():
		_tabs[index].set_pressed_no_signal(index == section)
	for id: StringName in Loadout.ITEMS:
		if Loadout.ITEMS[id]["kind"] in SECTIONS[section]["kinds"] and (_shop_mode or Loadout.owns(id) or Loadout.count(id) > 0):
			_rows.add_child(_build_row(id))
	# Upgrades have the last page, and are in the loadout once bought.
	for id: StringName in Upgrades.STATS:
		if section == SECTIONS.size() - 1 and (_shop_mode or Upgrades.level(id) > 0):
			_rows.add_child(_build_upgrade_row(id))
	if _rows.get_child_count() == 0:
		var nothing := Label.new()
		nothing.text = "Nothing here yet. The black market sells some, and there is more to be found around the city."
		nothing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_rows.add_child(nothing)
	else:
		var row := _rows.get_child(mini(focused_row, _rows.get_child_count() - 1))
		(row.get_child(1) as Button).grab_focus()
	_rebuilding = false


## Gives a button its sounds: a tick as the choice moves onto it, a click
## when it is pressed.
func _voice(button: Button) -> void:
	button.focus_entered.connect(func() -> void:
		if not _rebuilding:
			Sfx.play(&"ui_move", -10.0)
		# The words on a greyed-out button are lost on the bright one.
		button.add_theme_color_override(&"font_disabled_color", Color(0.12, 0.1, 0.05)))
	button.focus_exited.connect(func() -> void: button.remove_theme_color_override(&"font_disabled_color"))
	button.pressed.connect(func() -> void: Sfx.play(&"ui_click", -4.0))


func _on_new_game_pressed() -> void:
	if not _new_game_armed:
		_new_game_armed = true
		_refresh()
		_new_game.grab_focus()
		return
	close()
	SaveGame.new_game()


func _build_row(id: StringName) -> Control:
	var item: Dictionary = Loadout.ITEMS[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var text := Label.new()
	text.text = "%s  (%s)\n%s" % [item["name"], KIND_LABELS[item["kind"]], item["description"]]
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	if Catalogue.is_stock(id):
		_offer_stock(button, id)
	elif not Loadout.owns(id):
		button.text = "Buy  $%s" % UiTheme.grouped(item["price"])
		button.disabled = Wallet.funds < item["price"]
		_lock(button, Career.sale_refusal(id))
		button.pressed.connect(Loadout.buy.bind(id))
	elif item["kind"] == "tool":
		button.text = "Owned"
		button.disabled = true
	elif Loadout.is_equipped(id):
		button.text = "Unequip"
		button.disabled = id == Loadout.DEFAULT_COSTUME
		button.pressed.connect(Loadout.unequip.bind(id))
	else:
		button.text = "Equip"
		button.pressed.connect(Loadout.equip.bind(id))
	_voice(button)
	row.add_child(button)
	return row


## Things that are used up are sold one at a time. In the loadout they can
## be picked as the gadget to use.
func _offer_stock(button: Button, id: StringName) -> void:
	var item: Dictionary = Loadout.ITEMS[id]
	var carried := "%d of %d" % [Loadout.count(id), item["most"]]
	if Catalogue.is_kept(id):
		carried = "yours" if Loadout.count(id) > 0 else "kept for good"
	if not _shop_mode:
		button.text = ("In hand  (%s)" if Loadout.gadget == id or item["kind"] == "ammo" else "Pick  (%s)") % carried
		button.disabled = Loadout.gadget == id or item["kind"] == "ammo"
		button.pressed.connect(Loadout.equip.bind(id))
		return
	button.text = ("Yours" if Catalogue.is_kept(id) else "Full  (%s)" % carried) if Loadout.is_full(id) else "Buy  $%s\n%s" % [UiTheme.grouped(item["price"]), carried]
	button.disabled = Loadout.is_full(id) or Wallet.funds < item["price"]
	_lock(button, Career.sale_refusal(id))
	button.pressed.connect(Loadout.buy.bind(id))


## Greys out what the dealer will not sell to somebody of the player's
## standing yet, with the rank it takes. `rank` is empty if they will.
func _lock(button: Button, rank: String) -> void:
	if rank != "":
		button.text = "%s only" % rank
		button.disabled = true


func _build_upgrade_row(id: StringName) -> Control:
	var stat: Dictionary = Upgrades.STATS[id]
	var level := Upgrades.level(id)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)

	var text := Label.new()
	text.text = "%s  (Upgrade, level %d of %d)\n%s" % [stat["name"], level, Upgrades.MAX_LEVEL, stat["description"]]
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(text)

	var button := Button.new()
	button.custom_minimum_size = Vector2(150, 0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.focus_mode = Control.FOCUS_ALL
	if level >= Upgrades.MAX_LEVEL:
		button.text = "Maxed"
		button.disabled = true
	elif not _shop_mode:
		button.text = "Level %d" % level
		button.disabled = true
	else:
		button.text = "Upgrade  $%d" % Upgrades.price(id)
		button.disabled = Wallet.funds < Upgrades.price(id)
		_lock(button, Career.sale_refusal(id, level + 1))
		button.pressed.connect(Upgrades.buy.bind(id))
	_voice(button)
	row.add_child(button)
	return row


func _item_name(id: StringName) -> String:
	return Loadout.ITEMS[id]["name"] if id != &"" else "empty"


func _side_arm_names() -> String:
	if Loadout.side_arms.is_empty():
		return "empty"
	var names := PackedStringArray()
	for id in Loadout.side_arms:
		names.append(_item_name(id))
	return ", ".join(names)
