class_name Gangster
extends Gunman
## Guards a gang's hideout. Anyone who wanders in is told once to leave;
## anyone who stays, has a gun out, or is caught at the stash gets shot at.
## They shoot at the police as well, and the police shoot back. One who has
## their back turned can be put down quietly.

const TAKE_DOWN_TIME := 1.6
const HOLD_DISTANCE := 11.0
const PACE := 1.5
const RUN := 4.8
## How far off one notices another lying on the ground.
const BODY_RANGE := 11.0
const TOUGH_HEALTH := 190.0

var hideout: Stronghold
var is_tough := false
var is_warning: bool:
	get:
		return _warned > 0.0

var _warned := 0.0
## Seconds they will spend on a noise before giving it up.
const CURIOUS_TIME := 10.0
var _curious_left := 0.0
var _curious_point := Vector3.ZERO


func _ready() -> void:
	add_to_group(&"gangsters")
	# In reach of fists and in earshot of shots, though no use as a witness.
	add_to_group(&"witnesses")
	max_health = TOUGH_HEALTH if is_tough else 100.0
	gun_damage = 13.0 if is_tough else 9.0
	gun_interval = 0.5 if is_tough else 0.95
	gun_accuracy = 0.55
	gun_range = 20.0
	weapon = &"smg" if is_tough else &"pistol"
	cash_min = 80
	cash_max = 260
	super()
	perception.view_range = 14.0
	_add_grab("take them down quietly", TAKE_DOWN_TIME)


func _can_be_grabbed() -> bool:
	return not hideout.is_hostile


func _is_calm() -> bool:
	return not hideout.is_hostile


func is_alert() -> bool:
	return hideout.is_hostile


func is_curious() -> bool:
	return _curious_left > 0.0 or is_warning


## Goes to see what the noise was, then back to the beat.
func lure(point: Vector3) -> bool:
	if is_asleep or is_held_up or hideout.is_hostile:
		return false
	_curious_point = point
	_curious_left = CURIOUS_TIME
	if _speech_left <= 0.0:
		_speak(CURIOUS_LINES.pick_random())
	return true


func put_to_sleep(seconds := SLEEP_TIME) -> Body:
	var was_calm := not hideout.is_hostile
	var body := super(seconds)
	if body != null:
		body.found = true  # Nobody who sees them calls the police.
		body.add_to_group(&"gang_fallen")
		hideout.lost_one()
		if was_calm:
			hideout.went_quiet(body.global_position)
	return body


func _woke(_was_found: bool) -> void:
	_speak("Somebody is in here!")
	if hideout.holds(_player):
		hideout.raise_alarm(self)


func _held_broke() -> void:
	hideout.raise_alarm(self)


func _think(delta: float) -> Vector3:
	if not hideout.is_hostile:
		gun_out = false
		return _keep_watch(delta)
	gun_out = true
	_warned = 0.0
	var foe := _nearest_foe(_foes())
	if foe == null:
		if _flat_distance(hideout.last_seen) > 2.0 and hideout.last_seen.distance_to(hideout.global_position) < hideout.radius + Stronghold.LEASH:
			return _path_toward(hideout.last_seen, RUN * 0.7)
		return Vector3.ZERO
	hideout.saw(foe)
	_shoot_at(foe, delta)
	if _flat_distance(foe.global_position) > HOLD_DISTANCE:
		return _path_toward(foe.global_position, RUN)
	return Vector3.ZERO


## Everyone they would shoot at: the player, and any police about.
func _foes() -> Array[Node3D]:
	var foes: Array[Node3D] = [_player]
	if _player.is_riding or _player.is_hidden:
		foes.clear()
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		if officer.global_position.distance_to(hideout.global_position) < hideout.radius + Stronghold.LEASH:
			foes.append(officer)
	return foes


## Walks the beat, with an eye on who comes in.
func _keep_watch(delta: float) -> Vector3:
	for body: Node3D in get_tree().get_nodes_in_group(&"gang_fallen"):
		if perception.can_see_point(body.global_position + Vector3.UP * 0.4, BODY_RANGE):
			if is_instance_valid((body as Body).sleeper):
				(body as Body).wake_left = minf((body as Body).wake_left, WAKE_BY_FRIEND)
			hideout.raise_alarm(self)
			return Vector3.ZERO
	# Someone who went quiet a while ago is missed.
	if hideout.is_radio_due():
		lure(hideout.answer_radio())
		_speak("No answer on the radio. Going to look")
	var inside := hideout.holds(_player)
	perception.update(delta, _player, inside)
	_note_glimpse()
	if inside and perception.can_see(_player) and (hideout.is_being_robbed(_player) or perception.awareness >= 1.0 and hideout.shoots_on_sight(_player)):
		_face(_player.global_position, delta)
		if _spotted(delta):
			hideout.raise_alarm(self)
		return Vector3.ZERO
	_spot_left = -1.0
	if _turn_left > 0.0:
		_turn_left -= delta
		_face(_turn_point, delta)
		return Vector3.ZERO
	if perception.awareness < 1.0 and _warned <= 0.0:
		if _curious_left > 0.0:
			if _flat_distance(_curious_point) > 1.6:
				_curious_left -= delta * 0.5
				return _path_toward(_curious_point, PACE * 1.4)
			_curious_left -= delta * 2.0
			return Vector3.ZERO
		return _walk_beat()
	if not inside:
		_warned = 0.0
		return _walk_beat()
	if _warned <= 0.0:
		_speak(hideout.warnings.pick_random())
	_warned += delta
	_face(_player.global_position, delta)
	var patience := _patience()
	if _warned > patience:
		hideout.raise_alarm(self)
	elif _warned > patience * 0.6:
		_speak("Last chance. Out!")
	return Vector3.ZERO


## How long somebody gets to leave.
func _patience() -> float:
	return hideout.patience


func take_damage(amount: float) -> bool:
	var dead := super(amount)
	if not dead:
		hideout.raise_alarm(self)
	return dead


func hear_noise(noise_position: Vector3, radius: float) -> void:
	if global_position.distance_to(noise_position) <= radius and noise_position.distance_to(hideout.global_position) < hideout.radius * 1.5:
		hideout.raise_alarm(self)


## Out cold, without a sound.
func put_down() -> void:
	Sfx.play_at(&"punch", global_position, -6.0)
	put_to_sleep()


func _fall() -> Body:
	if not hideout.is_hostile:
		hideout.went_quiet(global_position)
	var body := super()
	body.found = true  # Nobody who sees them calls the police.
	body.add_to_group(&"gang_fallen")
	remove_from_group(&"gangsters")
	hideout.lost_one()
	return body


func _pockets() -> StringName:
	return &"tough" if is_tough else &"gangster"


func _update_indicator() -> void:
	super()
	if _speech_left <= 0.0 and not is_reloading:
		if hideout.is_hostile:
			_indicator.text = "!"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		elif perception.awareness <= 0.05 and not is_warning:
			_indicator.text = ""
