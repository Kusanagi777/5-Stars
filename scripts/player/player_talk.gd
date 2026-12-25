class_name PlayerTalk
extends Node
## Words with whoever the player is facing. Holding aim with empty hands
## picks out the person ahead: greet them, taunt them, or pay a witness to
## forget what they saw. Holding aim with a gun close to somebody stops
## them where they stand, and holding interact then takes their money.

## How far away someone can be spoken to, and robbed.
const TALK_RANGE := 6.0
## Cosine of how squarely the player has to face them.
const TALK_AIM := 0.9
const MUG_TIME := 1.6
const PAY_TIME := 0.8
## What a witness wants for forgetting it all, from someone with no
## particular name for themselves.
const HUSH_MONEY := 150

## Who the player is dealing with, or null.
var target: Node3D
## How far through holding interact the player is, from 0 to 1.
var progress := 0.0
var is_busy: bool:
	get:
		return is_instance_valid(target)

var _latched := false
var _crime_id := 0

@onready var _player: Player = get_parent()


## Runs once a physics frame while the player is on foot. Returns true
## while there is somebody to deal with, which puts anything else that
## interact would do on hold.
func update(delta: float) -> bool:
	var found := _find_target()
	if found != target:
		_stop()
		target = found
	var holding := Input.is_action_pressed("interact")
	if not holding:
		_latched = false
	if target == null:
		return false
	if not _player.is_aiming:
		# Nothing in the player's hands: they turn to who they talk to.
		var to_target := target.global_position - _player.global_position
		if _player.velocity.length() < 0.5:
			_player.face(to_target)
		if Input.is_action_just_pressed("reload"):
			_taunt()
			return true
	var needed := _hold_time()
	if not holding or _latched:
		_stop()
		return true
	if progress == 0.0 and _player.is_aiming:
		_crime_id = Heat.begin_crime(&"mugging")
	progress += delta / maxf(needed, 0.01)
	if progress >= 1.0:
		_latched = true
		var crime_id := _crime_id
		_stop()
		if _player.is_aiming:
			(target as Civilian).hand_over_valuables(crime_id)
		elif _is_witness(target):
			if Wallet.spend(Profile.hush_money(HUSH_MONEY)):
				(target as Civilian).take_hush_money()
				Sfx.play(&"cash", -6.0)
		else:
			target.call(&"greeted")
	return true


## What the buttons do right now, for the HUD.
func prompt(on_controller: bool) -> String:
	if not is_busy:
		return ""
	var use := "X" if on_controller else "E"
	var taunt := "R3" if on_controller else "R"
	if _player.is_aiming:
		return "Hold %s to take their money" % use
	if _is_witness(target):
		var price := Profile.hush_money(HUSH_MONEY)
		if Wallet.funds < price:
			return "They want $%d to forget what they saw" % price
		return "Hold %s to pay them $%d to forget what they saw" % [use, price]
	return "%s to greet     %s to taunt" % [use, taunt]


func cancel() -> void:
	_stop()
	target = null


func _stop() -> void:
	if _crime_id != 0:
		Heat.end_crime()
		_crime_id = 0
	progress = 0.0


func _hold_time() -> float:
	if _player.is_aiming:
		return MUG_TIME * Upgrades.less(&"quick_hands")
	return PAY_TIME if _is_witness(target) else 0.0


func _taunt() -> void:
	if not _is_witness(target):
		target.call(&"taunted")


func _is_witness(who: Node3D) -> bool:
	return who is Civilian and (who as Civilian).is_reporting


## The nearest person the player is facing and can deal with.
func _find_target() -> Node3D:
	if _player.vehicle != null or _player.carried != null or _player.is_surrendering or not Input.is_action_pressed("aim"):
		return null
	var ahead := -Basis(Vector3.UP, _player.camera_yaw()).z
	var best: Node3D
	var best_distance := TALK_RANGE
	for person: Node3D in get_tree().get_nodes_in_group(&"witnesses"):
		var to_person := person.global_position - _player.global_position
		if absf(to_person.y) > 2.0:
			continue
		to_person.y = 0.0
		var distance := to_person.length()
		if distance > best_distance or ahead.dot(to_person) < TALK_AIM * distance:
			continue
		if _player.is_aiming:
			if not person is Civilian or not (person as Civilian).is_held_up:
				continue
		elif not person.has_method(&"will_talk") or not person.call(&"will_talk"):
			continue
		var query := PhysicsRayQueryParameters3D.create(_player.get_aim_point(), person.global_position + Vector3.UP * 1.3, 1)
		if _player.get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			best = person
			best_distance = distance
	return best
