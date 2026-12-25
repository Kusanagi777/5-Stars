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
## A ragdoll that drops this far below where it started has left the world.
const FALL_LIMIT := 60.0
const CIVILIAN_SCENE_PATH := "res://scenes/npc/civilian.tscn"

## What finding this body lying around is reported as.
var crime := &"murder"
var crime_id := 0
## What being seen carrying it is reported as.
var carry_crime := &"murder"
var carry_crime_id := 0
## What a dealer pays for them alive.
var ransom := 0
## True for someone knocked out rather than killed.
var alive := false
## Set once somebody has found the body, so it is only reported once.
var found := false
var carried := false
var wake_left := WAKE_TIME
## The key id of this person's car, or 0 if they have none on them.
var car_key := 0

## What might be found on them besides cash: a table in `Catalogue.FINDS`.
var pockets := &""
## Whoever this is, if they are only asleep: an officer, a guard or a
## gangster, waiting out of the way to get back up.
var sleeper: Officer

var _color := Color.GRAY
var _kind := &"civilian"
var _cash := 0
var _searched := false
var _use: Interactable
var _figure: CharacterModel
# The ragdoll's hips while the body is still falling or lying as it fell.
var _hips: PhysicalBone3D
var _fell_from := 0.0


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
	body._figure = figure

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


func _notification(what: int) -> void:
	# Taken away for good, whoever it was goes with the body.
	if what == NOTIFICATION_PREDELETE and is_instance_valid(sleeper) and sleeper.is_asleep:
		sleeper.queue_free()


func _process(delta: float) -> void:
	if alive and not carried:
		wake_left -= delta
		if wake_left <= 0.0:
			_wake()


## Drops the body as a ragdoll moving at `velocity`: thrown by a car, or
## simply crumpling where it stood. Call once the body is in the world and
## in place. The body itself follows the ragdoll, so it is searched, found
## and picked up wherever it comes to rest.
func go_limp(velocity: Vector3) -> void:
	_fell_from = global_position.y
	_figure.top_level = true
	_figure.global_transform = global_transform
	_hips = _figure.go_limp(velocity)


func _physics_process(_delta: float) -> void:
	if _hips == null:
		return
	var at := _hips.global_position
	if at.y < _fell_from - FALL_LIMIT:
		# Fell out of the world: lay it out where it started instead.
		_stiffen()
		return
	global_position = at - Vector3.UP * 0.12


## Ends the ragdoll and lays the body out flat where it lies.
func _stiffen() -> void:
	if _hips == null:
		return
	_hips = null
	_figure.stiffen()
	_figure.top_level = false
	_figure.transform = Transform3D.IDENTITY


## Called by the player when lifting or putting down this body.
func set_carried(value: bool) -> void:
	if value:
		_stiffen()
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
		var found_id := Catalogue.on_body(pockets)
		if found_id != &"":
			get_tree().call_group(&"hud", &"say", Loadout.find(found_id))
		_offer_pick_up("pick up the body")


func _offer_pick_up(prompt: String) -> void:
	_searched = true
	_use.prompt = prompt
	_use.hold_time = PICK_UP_TIME


## Back on their feet, and going straight to the police.
func _wake() -> void:
	if is_instance_valid(sleeper):
		sleeper.wake_up(global_position, found)
		sleeper = null
		queue_free()
		return
	var civilian: Civilian = load(CIVILIAN_SCENE_PATH).instantiate()
	civilian.body_color = _color
	civilian.model_kind = _kind
	civilian.car_key = car_key
	civilian.position = global_position
	get_parent().add_child(civilian)
	if not found:
		civilian.witness_instant_crime.call_deferred(crime, crime_id, true)
	queue_free()
