class_name CareerPanel
extends Control
## The player's rank and what the next one costs, on the right of the
## screen, and the banner when they go up in the world. It shows for a
## while whenever their money changes, and for a player who stands
## still, then gets out of the way. The phone always has it.

const SHOW_TIME := 9.0
const START_TIME := 16.0
const BANNER_TIME := 5.0

## Set by the display while the player stands still.
var is_wanted := false

var _shown_left := START_TIME
var _banner_left := 0.0
var _list: VBoxContainer
var _title: Label
var _next: Label
var _have: Label
var _last_funds := 0
var _banner: VBoxContainer
var _banner_title: Label
var _banner_line: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list = VBoxContainer.new()
	_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_list.offset_left = -16.0
	_list.offset_right = -16.0
	# Clear of the notices, which can be wide.
	_list.offset_top = 134.0
	_list.add_theme_constant_override(&"separation", 2)
	add_child(_list)
	_title = _label(_list, 17, UiTheme.GOLD, true)
	_next = _label(_list, 15, Color.WHITE, false)
	_have = _label(_list, 15, Color.WHITE, false)

	_banner = VBoxContainer.new()
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_banner.offset_top = 210.0
	_banner.modulate.a = 0.0
	add_child(_banner)
	_banner_title = _label(_banner, 64, UiTheme.GOLD, true, HORIZONTAL_ALIGNMENT_CENTER)
	_banner_line = _label(_banner, 20, Color.WHITE, false, HORIZONTAL_ALIGNMENT_CENTER)

	Career.changed.connect(_refresh)
	Wallet.changed.connect(_on_wallet_changed)
	_last_funds = Wallet.funds
	Career.ranked_up.connect(_on_ranked_up)
	_refresh()


func _process(delta: float) -> void:
	var real := delta / maxf(Engine.time_scale, 0.05)
	_shown_left = maxf(_shown_left - real, 0.0)
	_banner_left = maxf(_banner_left - real, 0.0)
	_banner.modulate.a = clampf(minf(_banner_left, (BANNER_TIME - _banner_left) * 3.0), 0.0, 1.0)
	_list.modulate.a = move_toward(_list.modulate.a, 1.0 if _shown_left > 0.0 or is_wanted else 0.0, real * 1.5)


func _on_wallet_changed() -> void:
	if Wallet.funds != _last_funds:
		_last_funds = Wallet.funds
		_shown_left = maxf(_shown_left, SHOW_TIME)
		_refresh()


func _refresh() -> void:
	var rank := Career.RANKS[Career.rank]
	_title.text = "%s  -  %s" % [rank["name"], rank["district"]]
	_have.visible = not Career.is_kingpin
	if Career.is_kingpin:
		_next.text = "Your districts pay you $%s a minute" % UiTheme.grouped(Career.cut_rate)
		return
	var home := Career.next_home()
	_next.text = "Next: %s in %s   $%s" % [
		home["name"].to_lower(), Career.RANKS[Career.rank + 1]["district"], UiTheme.grouped(home["price"])]
	var is_enough: bool = Wallet.funds >= home["price"]
	_have.text = "You can afford it. Go and buy it" if is_enough else "You have $%s" % UiTheme.grouped(Wallet.funds)
	_have.modulate = UiTheme.CASH_GREEN if is_enough else Color.WHITE


func _on_ranked_up(rank: int) -> void:
	_banner_title.text = Career.RANKS[rank]["name"]
	_banner_line.text = Career.RANKS[rank]["line"]
	_banner_left = BANNER_TIME
	_shown_left = START_TIME
	Sfx.play(&"cash")


func _label(parent: Node, font_size: int, color: Color, is_title: bool, side := HORIZONTAL_ALIGNMENT_RIGHT) -> Label:
	var label := Label.new()
	label.horizontal_alignment = side
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	label.add_theme_constant_override(&"outline_size", 5 if font_size < 40 else 12)
	if is_title:
		label.add_theme_font_override(&"font", UiTheme.FONT)
	parent.add_child(label)
	return label
