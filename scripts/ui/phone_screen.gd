extends CanvasLayer
## The phone: sends for the player's car or a taxi to the marker
## they are tracking or a place they know, and shows how far they have
## climbed and their criminal profile. The game is paused while it is out.

const WIDTH := 330.0
## The places a taxi can be asked for, nearest of each.
const TAXI_PLACES: Array[StringName] = [&"hideout", &"fence", &"dealer", &"atm", &"store"]

var is_open := false

var _panel: PanelContainer
var _funds: Label
var _rows: VBoxContainer
var _taxi: Taxi
var _delivery: CarDelivery


func _ready() -> void:
	layer = 2
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"phone_screen")
	_taxi = Taxi.new()
	add_child(_taxi)
	_delivery = CarDelivery.new()
	_delivery.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_delivery)
	_build()
	_panel.visible = false


func _input(event: InputEvent) -> void:
	if is_open:
		if event.is_action_pressed("phone") or event.is_action_pressed("ui_cancel"):
			close()
			get_viewport().set_input_as_handled()
	elif event.is_action_pressed("phone") and not get_tree().paused:
		open()
		get_viewport().set_input_as_handled()


func open() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null or player.is_stunned or player.is_surrendering or player.is_riding or player.combat.wheel_open:
		return
	is_open = true
	_panel.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	Sfx.play(&"ui_open", -6.0)
	_fill(player)


func close() -> void:
	is_open = false
	_panel.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play(&"ui_close", -6.0)


## Where a taxi can go: {"name", "at"}, the tracked marker first.
func destinations(player: Player) -> Array[Dictionary]:
	var here := CityMap.flat(player.global_position)
	var found: Array[Dictionary] = []
	if CityMap.tracked != null:
		found.append({"name": "Marker: %s" % CityMap.MARKER_KINDS[CityMap.tracked.kind]["name"], "at": CityMap.tracked.at})
	for kind in TAXI_PLACES:
		var best := {}
		for place in CityMap.places:
			if place.kind == kind and (best.is_empty() or here.distance_to(place.at) < here.distance_to(best.at)):
				best = {"name": CityMap.PLACE_KINDS[kind]["name"], "at": place.at}
		if not best.is_empty():
			found.append(best)
	return found


func _fill(player: Player) -> void:
	_funds.text = "Cash $%s    Bank $%s" % [UiTheme.grouped(Wallet.cash), UiTheme.grouped(Wallet.banked)]
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	var here := CityMap.flat(player.global_position)

	_heading("%s of %s" % [Career.RANKS[Career.rank]["name"], Career.RANKS[Career.rank]["district"]])
	if Career.is_kingpin:
		_note("The whole city is yours.")
	else:
		var home := Career.next_home()
		_note("Next: the %s in %s, for $%s." % [
			home["name"].to_lower(), Career.RANKS[Career.rank + 1]["district"], UiTheme.grouped(home["price"])])
		_note("Worth robbing now: %s." % Career.RANKS[Career.rank]["jobs"])
	var next := Career.next_place()
	if next.is_finite():
		_row("Show me where", 0, "", CityMap.track_point.bind(next))
	_heading("Final jobs")
	for job: Heist in get_tree().get_nodes_in_group(&"heists"):
		_note(job.brief)
		_row("%s: $%s" % [job.title, UiTheme.grouped(job.prize)], 0, "" if job.is_ready() else "Taken. There will be another before long",
			CityMap.track_point.bind(CityMap.flat(job.global_position)))
	_heading("Your car")
	var refusal := _delivery.refusal(player)
	_row("Bring it to me", CarDelivery.PRICE, refusal, func() -> void:
		if _delivery.send_for(player):
			get_tree().call_group(&"hud", &"say", "Your car is on its way"))
	_heading("Taxi")
	refusal = Taxi.refusal(player)
	if refusal != "":
		_note(refusal)
	else:
		for place in destinations(player):
			var away := here.distance_to(place.at)
			var problem := ""
			if away < 30.0:
				continue  # Already there.
			if Taxi.stop_near(place.at).is_empty():
				problem = "No road goes near it"
			_row("%s   %s" % [place.name, MarkerPin.distance_text(away)], Taxi.fare(here, place.at), problem,
				_taxi.ride.bind(player, place.at))
		if CityMap.tracked == null:
			_note("Track a marker on the map to be taken there.")

	_heading("Criminal profile: %s" % Profile.NAMES[Profile.level])
	_note(Profile.NOTES[Profile.level])

	for row in _rows.get_children():
		if row is Button and not row.disabled:
			row.grab_focus()
			break


## A button that closes the phone and does something for a price, greyed
## out with the reason under it if it cannot be done.
func _row(text: String, price: int, refusal: String, action: Callable) -> void:
	if refusal == "" and Wallet.funds < price:
		refusal = "You cannot afford it"
	var button := Button.new()
	button.text = "%s   $%d" % [text, price] if price > 0 else text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = refusal != ""
	button.focus_entered.connect(func() -> void: Sfx.play(&"ui_move", -14.0))
	button.pressed.connect(func() -> void:
		Sfx.play(&"ui_click", -4.0)
		close()
		action.call())
	_rows.add_child(button)
	if refusal != "":
		_note(refusal)


func _heading(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.FONT)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiTheme.GOLD)
	_rows.add_child(label)


func _note(text: String) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", 13)
	label.modulate = Color(1, 1, 1, 0.75)
	_rows.add_child(label)


func _build() -> void:
	_panel = PanelContainer.new()
	_panel.theme = UiTheme.theme()
	_panel.custom_minimum_size = Vector2(WIDTH, 600)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 24)
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	_panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	_funds = Label.new()
	_funds.add_theme_color_override("font_color", UiTheme.CASH_GREEN)
	column.add_child(_funds)
	column.add_child(HSeparator.new())
	# With many places to go the list is longer than the phone.
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_rows)
	var hint := Label.new()
	hint.text = "P or Esc to put it away      Controller: B"
	hint.add_theme_font_size_override("font_size", 12)
	hint.modulate = Color(1, 1, 1, 0.6)
	column.add_child(hint)
