class_name Body
extends Node3D
## Someone lying on the ground: dead, or knocked out and alive. A dead body
## is searched for cash first; after that, or straight away for a captive,
## it can be picked up and carried. Anyone who sees it lying there reports
## it, and a captive who is left alone wakes up and reports the attack.

const LIFETIME := 180.0
const SEARCH_TIME := 1.5
const PICK_UP_TIME := 0.5
## Seconds a knocked-out person stays down when left alone.
const WAKE_TIME := 90.0
const CIVILIAN_SCENE_PATH := "res://scenes/npc/civilian.tscn"

## What finding this body lying around is reported as.
var crime := &"murder"
var crime_id := 0
## What being seen carrying it is reported as.
var carry_crime := &"murder"
var carry_crime_id := 0
## True for someone knocked out rather than killed.
var alive := false
## Set once somebody has found the body, so it is only reported once.
var found := false
var carried := false
var wake_left := WAKE_TIME
## The key id of this person's car, or 0 if they have none on them.
var car_key := 0

var _color := Color.GRAY
var _kind := &"civilian"
var _cash := 0
var _searched := false
var _use: Interactable


static func create(
	color: Color, crime_name: StringName, id: int, cash: int, kind := &"civilian", dead := true
) -> Body:
	var body := Body.new()
	body.crime = crime_name
	body.crime_id = id
	body.carry_crime = crime_name
	body.carry_crime_id = id
	body._color = color

	body._kind = kind
	# The dead are drawn a shade darker than someone only knocked out.
	var tint := CharacterModel.outfit(color)
	var figure := CharacterModel.create(kind, tint.darkened(0.35) if dead else tint)
	figure.lie_down()
	body.add_child(figure)

	body._cash = cash
	body._use = Interactable.create("search the body", SEARCH_TIME, &"", false, 1.0)
	body._use.position.y = 0.4
	body._use.usable_when = func(player: Player) -> bool: return player.carried == null
	body._use.completed.connect(body._on_used)
	body.add_child(body._use)
	return body


## Someone knocked out: nothing to search, worth money alive, and they wake.
static func create_captive(color: Color, discovery_id: int, kidnap_id: int, kind := &"civilian") -> Body:
	var body := create(color, &"assault", discovery_id, 0, kind, false)
	body.alive = true
	body.carry_crime = &"kidnapping"
	body.carry_crime_id = kidnap_id
	body._color = color
	body._offer_pick_up("pick up the captive")
	return body


func _ready() -> void:
	add_to_group(&"bodies")
	if not alive:
		get_tree().create_timer(LIFETIME, false).timeout.connect(func() -> void:
			if not carried:
				queue_free())


func _process(delta: float) -> void:
	if alive and not carried:
		wake_left -= delta
		if wake_left <= 0.0:
			_wake()


## Called by the player when lifting or putting down this body.
func set_carried(value: bool) -> void:
	carried = value
	_use.enabled = not value


func _on_used(player: Player) -> void:
	if car_key != 0:
		Wallet.add_key(car_key)
		car_key = 0
	if _searched:
		player.pick_up(self)
	else:
		Wallet.add_cash(_cash)
		_offer_pick_up("pick up the body")


func _offer_pick_up(prompt: String) -> void:
	_searched = true
	_use.prompt = prompt
	_use.hold_time = PICK_UP_TIME


## Back on their feet, and going straight to the police.
func _wake() -> void:
	var civilian: Civilian = load(CIVILIAN_SCENE_PATH).instantiate()
	civilian.body_color = _color
	civilian.model_kind = _kind
	civilian.car_key = car_key
	civilian.position = global_position
	get_parent().add_child(civilian)
	if not found:
		civilian.witness_instant_crime.call_deferred(crime, crime_id, true)
	queue_free()
