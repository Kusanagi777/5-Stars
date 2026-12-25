extends CanvasLayer
## The full map of the city. The map key opens it anywhere; the game is
## paused while it is open. The player can look around, zoom, and put down,
## track and take away markers of their own.

const ZOOM_MAX := 5.0
const ZOOM_START := 0.9
## How far the west edge of the land can be pulled in, in pixels, to clear
## the panel that covers that side of the map.
const PANEL_ROOM := 230.0
## One notch of the mouse wheel.
const ZOOM_STEP := 1.2
## How fast the triggers zoom: this many times closer each second.
const ZOOM_RATE := 4.0
## Pixels a second the stick or the movement keys slide the map.
const PAN_SPEED := 700.0
## A press that moves the mouse further than this is a drag, not a click.
const DRAG_FROM := 6.0
const KEYBOARD_HELP := "Click: place a marker, or track one   Right-click: remove   Drag or WASD: move   Wheel: zoom   1-6: marker type   R: find me   M or Esc: close"
const CONTROLLER_HELP := "A: place a marker, or track one   X: remove   Left stick: move   Triggers: zoom   LB / RB: marker type   R3: find me   B: close"

var is_open := false
## The kind of marker put down next.
var kind := &"point"

var _root: Control
var _view: MapView
var _cursor: Control
var _tip: Label
var _help: Label
var _count: Label
var _kind_buttons: Dictionary[StringName, Button] = {}
var _using_controller := false
var _pressed_at := Vector2.INF
var _dragging := false
var _message := ""
var _message_left := 0.0


func _ready() -> void:
	layer = 3
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group(&"map_screen")
	_build()
	_root.visible = false
	CityMap.markers_changed.connect(_refresh)


func _input(event: InputEvent) -> void:
	if not is_open:
		if event.is_action_pressed("map") and not get_tree().paused:
			open()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_using_controller = true
	elif event is InputEventKey or event is InputEventMouse:
		_using_controller = false
	if event.is_action_pressed("map") or event.is_action_pressed("ui_cancel"):
		close()
	elif event is InputEventKey and event.pressed and not event.echo:
		var number: int = event.physical_keycode - KEY_1
		if number >= 0 and number < CityMap.MARKER_KINDS.size():
			_choose(CityMap.MARKER_KINDS.keys()[number])
		elif event.physical_keycode == KEY_R:
			_find_player()
		else:
			return
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_A:
				_use(_view.size / 2)
			JOY_BUTTON_X:
				_remove(_view.size / 2)
			JOY_BUTTON_LEFT_SHOULDER:
				_cycle(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_cycle(1)
			JOY_BUTTON_RIGHT_STICK:
				_find_player()
	else:
		return
	get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not is_open:
		return
	# Moving and zooming by stick, trigger or key, about the middle.
	var slide := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	_view.centre += slide * PAN_SPEED * delta / _view.zoom
	var squeeze := Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT)
	if absf(squeeze) > 0.1:
		_zoom_by(pow(ZOOM_RATE, squeeze * delta), _view.size / 2)
	_keep_on_land()
	var at := _view.size / 2 if _using_controller else _view.get_local_mouse_position()
	_view.hovered = _view.marker_at(at)
	_message_left = maxf(_message_left - delta, 0.0)
	_update_tip(at)
	_help.text = CONTROLLER_HELP if _using_controller else KEYBOARD_HELP
	_cursor.visible = _using_controller


func open() -> void:
	is_open = true
	_root.visible = true
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var hud := get_tree().get_first_node_in_group(&"hud")
	_using_controller = hud != null and hud.get(&"using_controller")
	_pressed_at = Vector2.INF
	_dragging = false
	_message_left = 0.0
	_view.zoom = ZOOM_START
	Sfx.play(&"ui_open", -6.0)
	_find_player()
	_refresh()


func close() -> void:
	is_open = false
	_root.visible = false
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Sfx.play(&"ui_close", -6.0)


## Puts a marker down at a point in the window or, on top of one that is
## there already, starts or stops tracking it.
func _use(at: Vector2) -> void:
	var marker := _view.marker_at(at)
	if marker != null:
		CityMap.track(null if CityMap.tracked == marker else marker)
	elif CityMap.markers.size() >= CityMap.MAX_MARKERS:
		_say("The map is full. Remove a marker first.")
		return
	elif CityMap.add_marker(_view.to_map(at), kind) == null:
		return
	Sfx.play(&"ui_click", -4.0)


func _remove(at: Vector2) -> void:
	var marker := _view.marker_at(at)
	if marker != null:
		CityMap.remove_marker(marker)
		Sfx.play(&"ui_move", -6.0)


func _choose(chosen: StringName) -> void:
	kind = chosen
	Sfx.play(&"ui_move", -10.0)
	_refresh()


func _cycle(by: int) -> void:
	var kinds := CityMap.MARKER_KINDS.keys()
	_choose(kinds[posmod(kinds.find(kind) + by, kinds.size())])


func _find_player() -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		_view.centre = CityMap.flat(player.global_position)


## Zooms while keeping the ground under a point in the window still.
func _zoom_by(factor: float, about: Vector2) -> void:
	var held := _view.to_map(about)
	_view.zoom = clampf(_view.zoom * factor, _zoom_least(), ZOOM_MAX)
	_view.centre += held - _view.to_map(about)
	_keep_on_land()


## Zoomed right out, the land just fills the window.
func _zoom_least() -> float:
	var fit := _view.size / Terrain.bounds().size
	return maxf(fit.x, fit.y)


func _keep_on_land() -> void:
	var land := Terrain.bounds()
	var half := _view.size / 2 / _view.zoom
	var low := land.position + half - Vector2(PANEL_ROOM / _view.zoom, 0.0)
	_view.centre = _view.centre.clamp(low, land.end - half)


func _on_view_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if event.pressed:
					_pressed_at = event.position
					_dragging = false
				else:
					if _pressed_at != Vector2.INF and not _dragging:
						_use(event.position)
					_pressed_at = Vector2.INF
			MOUSE_BUTTON_RIGHT:
				if event.pressed:
					_remove(event.position)
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					_zoom_by(ZOOM_STEP, event.position)
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					_zoom_by(1.0 / ZOOM_STEP, event.position)
	elif event is InputEventMouseMotion and _pressed_at != Vector2.INF:
		if not _dragging and event.position.distance_to(_pressed_at) > DRAG_FROM:
			_dragging = true
			# Catch up with the distance it took to become a drag.
			_view.centre -= (event.position - _pressed_at - event.relative) / _view.zoom
		if _dragging:
			_view.centre -= event.relative / _view.zoom
			_keep_on_land()


func _say(text: String) -> void:
	_message = text
	_message_left = 2.5


## The line by the cursor: what is there and how far off it is.
func _update_tip(at: Vector2) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var text := ""
	if _message_left > 0.0:
		text = _message
	elif player != null and _view.hovered != null:
		text = "%s   %s%s" % [CityMap.MARKER_KINDS[_view.hovered.kind]["name"],
			MarkerPin.distance_text(_view.hovered.at.distance_to(CityMap.flat(player.global_position))),
			_tracked_text() if _view.hovered == CityMap.tracked else ""]
	else:
		for place in CityMap.places:
			if _view.shows_place(place) and _view.to_screen(place.at).distance_to(at) < 13.0:
				text = CityMap.PLACE_KINDS[place.kind]["name"]
				if place.kind == &"gang" and GangHideout.note_at(place.at) != "":
					text += "   " + GangHideout.note_at(place.at)
	_tip.visible = text != ""
	if text != "":
		_tip.text = text
		_tip.reset_size()
		_tip.position = (at + Vector2(18, 14)).min(_view.size - _tip.size)


func _tracked_text() -> String:
	return "   Tracked" + ("   %s by road" % MarkerPin.distance_text(Gps.length) if Gps.length > 0.0 else "")


func _refresh() -> void:
	if not is_open:
		return
	for id in _kind_buttons:
		_kind_buttons[id].set_pressed_no_signal(id == kind)
	_count.text = "%d of %d placed" % [CityMap.markers.size(), CityMap.MAX_MARKERS]


func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)

	_view = MapView.new()
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.gui_input.connect(_on_view_input)
	_root.add_child(_view)

	# Where the controller's A button would put a marker.
	_cursor = Control.new()
	_cursor.set_anchors_preset(Control.PRESET_CENTER)
	_cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cursor.draw.connect(func() -> void:
		for style: Array in [[Color.BLACK, 5.0], [Color.WHITE, 2.0]]:
			for way: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
				_cursor.draw_line(way * 6, way * 16, style[0], style[1]))
	_root.add_child(_cursor)

	_tip = Label.new()
	_tip.add_theme_stylebox_override(&"normal", UiTheme.plate())
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_tip)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	_root.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	panel.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	_heading(column, "Markers")
	for id: StringName in CityMap.MARKER_KINDS:
		column.add_child(_kind_button(id))
	_count = Label.new()
	_count.add_theme_font_size_override("font_size", 13)
	column.add_child(_count)
	column.add_child(HSeparator.new())
	_heading(column, "Places")
	for id: StringName in CityMap.PLACE_KINDS:
		column.add_child(_legend_row(CityMap.PLACE_KINDS[id]["name"],
			func(on: Control) -> void: MapView.draw_place(on, Vector2(11, 12), id, 8.0)))

	_help = Label.new()
	_help.add_theme_stylebox_override(&"normal", UiTheme.plate())
	_help.add_theme_font_size_override("font_size", 14)
	_help.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	_help.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_help.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_help)


func _heading(column: Control, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_font_override("font", UiTheme.FONT)
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", UiTheme.GOLD)
	column.add_child(label)


func _kind_button(id: StringName) -> Button:
	var button := Button.new()
	button.text = CityMap.MARKER_KINDS[id]["name"]
	button.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	button.custom_minimum_size = Vector2(168, 34)
	button.toggle_mode = true
	# Never takes the focus, so A and the arrow keys stay with the map.
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(_choose.bind(id))
	button.draw.connect(func() -> void: MapView.draw_pin(button, Vector2(20, 29), id, 0.9))
	_kind_buttons[id] = button
	return button


func _legend_row(text: String, picture: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(22, 24)
	icon.draw.connect(picture.bind(icon))
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	row.add_child(label)
	return row
