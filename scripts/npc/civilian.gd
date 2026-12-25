class_name Civilian
extends CharacterBody3D
## A member of the public. Follows a loop of waypoints, and if they notice
## the player committing a crime, or find a body, they become a witness:
## after `report_delay` seconds they reach the police and the crime adds
## heat. Killing them first stops the report. How a witness behaves depends
## on their temperament, and gunfire nearby sends most people running.

enum State { ROUTINE, ALARMED, RECOVERING, PANIC }
## RUNNER flees and reports. FREEZER stays rooted to the spot. CALLER backs
## off, phones it in quickly and keeps telling the police where the player
## is. FIGHTER goes for the player with their fists.
enum Temperament { RUNNER, FREEZER, CALLER, FIGHTER }

## Noise at least this loud, in metres of earshot, is taken for gunfire.
const PANIC_NOISE := 30.0
const PANIC_TIME := 6.0
## A caller stops to phone once the player is this far away.
const CALL_DISTANCE := 12.0
## Seconds on the phone before the police know.
const CALL_TIME := 2.5
## Seconds between a caller's updates on where the wanted player is.
const CALL_UPDATE_INTERVAL := 2.0
const PUNCH_RANGE := 1.6
const PUNCH_DAMAGE := 8.0
const PUNCH_INTERVAL := 1.0
## A fighter hurt below this share of their health turns and runs.
const FIGHT_GIVE_UP_HEALTH := 0.5
## Fighters are too busy to report straight away.
const FIGHT_REPORT_DELAY := 2.0

@export var walk_speed := 1.4
@export var flee_speed := 5.0
## Witnesses who flee run from the player; the rest freeze where they are.
@export var flees := true
## Seconds between noticing a crime and the police hearing about it.
@export var report_delay := 4.0
@export var recover_time := 8.0
## Seconds to pause at each waypoint.
@export var wait_time := 0.0
@export var body_color := Color(0.6, 0.6, 0.6)
@export var max_health := 100.0
## Cash found on the body, picked at random in this range.
@export var cash_min := 40
@export var cash_max := 120
## Seconds spent looking toward a noise.
@export var startle_time := 3.0
## Seconds of holding on from behind to knock this person out.
@export var knock_out_time := 2.0

## A mugging: from how near a gun stops someone in their tracks, how long
## before a fighter makes a grab for it, and what that does.
const MUG_DISTANCE := 5.0
## What a dealer pays for a captive from the poorest part of town. Someone
## from a richer one is worth more, see Districts.
const CAPTIVE_WORTH := 2500
const GRAB_TIME := 1.3
const GRAB_REACH := 2.4
const GRAB_STUN := 0.8
const GRAB_DAMAGE := 15.0
## Now and then there is a watch or a phone to hand over as well.
const VALUABLE_CHANCE := 0.3
const VALUABLE_LEAST := 120
const VALUABLE_MOST := 400
## A greeting: how long they stop for, and how long after it they take
## twice as long to think the worst of the player.
const GREET_TIME := 2.5
const GREET_LASTS := 60.0
const SPEECH_TIME := 2.8
const GREETINGS: Array[String] = ["Morning!", "All right?", "Hey there", "Nice to see you", "Hello!"]
const BRUSH_OFFS: Array[String] = ["Leave me alone", "What is your problem?", "Charming", "Get lost"]
## Points to walk between, in world space, in a loop.
## The key id of this person's car, or 0. Whoever searches or carries them
## off gets the key.
const STAGGER_TIME := 0.4
## Metres a second gained or lost each second.
const ACCELERATION := 14.0
const KNOCK_DECAY := 10.0
## A push harder than this from in front, as from a bat, floors them.
const KNOCK_DOWN := 4.0
## Chatting: how near two people must pass, how likely they are to stop,
## how long they talk, and how long before either will stop again.
const CHAT_DISTANCE := 2.2
## People who can see a gun in the player's hand keep this far from it,
## and bolt if it is pointed their way from inside the second distance.
const WARY_DISTANCE := 7.0
const THREAT_DISTANCE := 12.0
## Cosine of how squarely the gun must point at someone to threaten them.
const THREAT_AIM := 0.96
const CLOSE_MISS := 0.7
## How near someone has to be to know a psycho when they see one.
const KNOWN_FACE_RANGE := 6.0
## Having seen a gun, people keep moving off this long without looking back.
const WARY_TIME := 3.0
## Staff watch anyone who comes this close to them in their shop.
const WATCH_DISTANCE := 6.0
## Seconds a gun can be out in front of staff before they take it for a
## hold-up.
const HOLD_UP_TIME := 2.5
## How much sooner staff with a panic button under the counter get word out.
const BUTTON_SPEED := 2.5
## Seconds at gunpoint before staff have emptied the till for a robber.
const HAND_OVER_TIME := 3.5
## Under the gun, staff empty the till for the robber. The robber only has
## to keep it on them; look away and they stop, and think about the phone.
func _empty_till(delta: float) -> void:
	if not at_gunpoint or not hand_over.is_valid():
		_handing = 0.0
		return
	_handing += delta
	if _handing >= HAND_OVER_TIME * Profile.till_time():
		_handing = 0.0
		hand_over.call()
		hand_over = Callable()


## Staff who keep a gun under the counter: how long they wait for their
## moment, and how they shoot.
const STAFF_DRAW_TIME := 1.5
const STAFF_GUN_RANGE := 14.0
const STAFF_GUN_INTERVAL := 1.3
const STAFF_GUN_DAMAGE := 12.0
const STAFF_GUN_ACCURACY := 0.4

## What someone behind a counter does when the shop is robbed. Most do as
## they are told; some have a panic button; a few keep a gun.
enum Nerve { COMPLIES, BUTTON, ARMED }
const CHAT_CHANCE := 0.4
const CHAT_TIME := 7.0
const CHAT_REST := 45.0
const CHAT_CHECK_TIME := 0.5
var _knock := Vector3.ZERO
var _chat_left := 0.0
var _chat_wait := 0.0
## True for someone who works where they stand: shopkeepers, tellers,
## clerks. Staff watch customers, call the guards and answer a robbery
## each in their own way.
var is_staff := false
var nerve := Nerve.COMPLIES
## A bag snatcher, whom nobody minds seeing stopped. They let go of what
## they took the first time they are hurt.
var is_thief := false
signal loses_grip(at: Vector3)
## True for someone shouting for help.
var is_calling_out := false
## True while this person is doing nothing because a gun is on them.
var at_gunpoint := false
## For staff with a till: called when they have been held at gunpoint long
## enough to empty it. Unset once the till is empty.
var hand_over := Callable()
var _handing := 0.0
var _hold_up := 0.0
var _gun_wait := 0.0
var _gun_out := false
var _wary_left := 0.0
var _stagger_left := 0.0
## True while this person stands with their hands up in front of a gun.
var is_held_up := false
## True for someone who has gone for the player, with fists or a gun.
var is_fighting: bool:
	get:
		return _gun_out or state == State.ALARMED and _reaction() == Temperament.FIGHTER
## True once they have handed over what they had.
var was_robbed := false
## True for a witness who has not yet got word to the police.
var is_reporting: bool:
	get:
		return state == State.ALARMED and not _witnessed.is_empty()
var _held_time := 0.0
var _resists := false
var _taunts := 0
var _friendly_left := 0.0
var _speech := ""
var _speech_left := 0.0
var car_key := 0
var waypoints := PackedVector3Array()
## Optional facing (rotation.y) to hold while paused at each waypoint.
var waypoint_yaws := PackedFloat32Array()
var state := State.ROUTINE
var temperament := Temperament.RUNNER
var health := 0.0
## True while a caller is standing still on the phone.
var is_calling := false

var _target_index := 0
var _wait_left := 0.0
var _wait_yaw := NAN
var _state_time := 0.0
var _startle_left := 0.0
var _noise_position := Vector3.ZERO
var _call_time := 0.0
var _call_update_wait := 0.0
var _punch_wait := 0.0
# Crimes this person will report, as [crime, crime id, position] entries.
var _witnessed: Array[Array] = []
var _player: Player

@onready var perception: Perception = $Eyes
@onready var _indicator: Label3D = $Indicator
## Which character model this person is drawn with. Empty picks one.
var model_kind := &""
var _model: CharacterModel


func _ready() -> void:
	add_to_group(&"civilians")
	add_to_group(&"witnesses")
	health = max_health
	if model_kind == &"":
		model_kind = &"civilian" if get_index() % 2 == 0 else &"civilian_b"
	_model = CharacterModel.create(model_kind, CharacterModel.outfit(body_color))
	add_child(_model)

	# Grabbing someone from behind knocks them out. It only works on a
	# person going about their day who cannot see it coming.
	var grab := Interactable.create("knock them out", knock_out_time, &"kidnapping", false, 0.8)
	grab.position = Vector3(0, 0.9, 0.5)
	grab.usable_when = func(player: Player) -> bool:
		return state == State.ROUTINE and not perception.can_see(player)
	grab.completed.connect(func(_player: Player) -> void: knock_out(grab.last_crime_id))
	add_child(grab)


## Something that happens in an instant, such as a shot or a killing. This
## person becomes a witness if they can see the player at that moment, or
## if `certain` (they were the victim).
func witness_instant_crime(crime: StringName, crime_id: int, certain := false) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null and (certain or perception.can_see(_player)):
		_add_witnessed(crime, crime_id, _player.global_position)


## Something wrong has happened somewhere, whoever did it.
func witness_at(crime: StringName, crime_id: int, where: Vector3) -> void:
	if state == State.ROUTINE and perception.can_see_point(where, perception.view_range):
		_add_witnessed(crime, crime_id, where)


## A loud noise within earshot makes people stop and look toward it.
func hear_noise(noise_position: Vector3, radius: float) -> void:
	if state != State.ROUTINE or global_position.distance_to(noise_position) > radius:
		return
	_noise_position = noise_position
	if radius >= PANIC_NOISE and _reaction() in [Temperament.RUNNER, Temperament.CALLER]:
		_enter(State.PANIC)
	else:
		_startle_left = startle_time


## True if this much more harm would kill them.
func would_die_of(amount: float) -> bool:
	return amount >= health


## Returns true if this killed them. The attacker then calls `die`.
func take_damage(amount: float) -> bool:
	health -= amount
	if is_thief:
		loses_grip.emit(global_position)
	_model.flinch()
	_stagger_left = maxf(_stagger_left, STAGGER_TIME)
	Sfx.play_at(&"hurt", global_position)
	return health <= 0.0


## Blinded by a flash. They saw nothing after that.
func daze(seconds: float) -> void:
	perception.blind(seconds)
	_stagger_left = maxf(_stagger_left, seconds)
	_model.flinch()


## Leaves this person unconscious on the ground as a captive. `kidnap_id`
## is the crime witnesses to the attack, or to them being carried, report.
func knock_out(kidnap_id: int) -> Body:
	if is_thief:
		loses_grip.emit(global_position)
	var body := Body.create_captive(body_color, Heat.new_crime_id(), kidnap_id, model_kind)
	body.car_key = car_key
	body.ransom = int(CAPTIVE_WORTH * Districts.at(global_position)["riches"])
	get_parent().add_child(body)
	body.global_position = global_position
	queue_free()
	return body


func die(crime: StringName, crime_id: int) -> void:
	var body := Body.create(body_color, crime, crime_id, randi_range(cash_min, cash_max), model_kind)
	body.pockets = &"civilian"
	body.car_key = car_key
	get_parent().add_child(body)
	body.global_transform = global_transform
	# Thrown the way whatever killed them was going, or crumpling on the spot.
	body.go_limp(get_meta(&"impact", velocity * 0.5))
	queue_free()


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player

	_update_held_up(delta)
	_speech_left = maxf(_speech_left - delta, 0.0)
	if _friendly_left > 0.0:
		_friendly_left -= delta
		if _friendly_left <= 0.0:
			perception.notice_time /= 2.0

	var move := Vector3.ZERO
	match -1 if is_held_up else int(state):
		State.ROUTINE:
			perception.update(delta, _player, Heat.active_crime != &"")
			if perception.awareness >= 1.0:
				_add_witnessed(Heat.active_crime, Heat.active_crime_id, _player.global_position)
			var body := perception.find_body()
			if body != null:
				body.found = true
				_add_witnessed(body.crime, body.crime_id, body.global_position)
			if state == State.ROUTINE:
				move = _wary_move(_routine_move(delta))
			if state == State.ROUTINE and is_staff:
				_staff_watch(delta, move)
		State.PANIC:
			# Running from gunfire. They saw nothing, unless they look back
			# and catch the player at it.
			_state_time += delta
			perception.update(delta, _player, Heat.active_crime != &"")
			if perception.awareness >= 1.0:
				_add_witnessed(Heat.active_crime, Heat.active_crime_id, _player.global_position)
			elif _state_time >= PANIC_TIME:
				_enter(State.ROUTINE)
			else:
				move = _away_from(_noise_position) * flee_speed
		State.ALARMED:
			# Nobody reaches for a phone or a panic button with a gun on
			# them: held at gunpoint, the clock stops.
			at_gunpoint = _held_at_gunpoint()
			if not at_gunpoint:
				_state_time += delta * (BUTTON_SPEED if is_staff and nerve == Nerve.BUTTON else 1.0) / Profile.report_time()
			_empty_till(delta)
			move = _react_move(delta)
			_staff_fight(delta)
			if _ready_to_report():
				for entry in _witnessed:
					Heat.report_crime(entry[0], entry[1], entry[2])
				_witnessed.clear()
				_enter(State.RECOVERING)
		State.RECOVERING:
			at_gunpoint = false
			_state_time += delta
			move = _react_move(delta)
			_staff_fight(delta)
			_update_police(delta)
			if _state_time >= recover_time:
				perception.awareness = 0.0
				is_calling = false
				_enter(State.ROUTINE)

	# People build up speed and slow down rather than snapping between them.
	var ground := Vector2(velocity.x, velocity.z).move_toward(Vector2(move.x, move.z), ACCELERATION * delta)
	velocity.x = ground.x
	velocity.z = ground.y
	if not is_on_floor():
		velocity += get_gravity() * delta

	if not move.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 8.0 * delta)
	elif state != State.ROUTINE and _reaction() in [Temperament.CALLER, Temperament.FIGHTER] and _player != null:
		var to_player := _player.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), 8.0 * delta)
	elif _startle_left > 0.0:
		var to_noise := _noise_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to_noise.x, -to_noise.z), 6.0 * delta)
	elif _wait_left > 0.0 and not is_nan(_wait_yaw):
		rotation.y = lerp_angle(rotation.y, _wait_yaw, 4.0 * delta)

	# Being hit stops anyone in their tracks for a moment.
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	if _stagger_left > 0.0:
		# A blow knocks them back a step.
		_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
		velocity.x = _knock.x
		velocity.z = _knock.z
	move_and_slide()
	_update_chat(delta)
	# Someone who freezes cowers; someone on the phone or chatting talks.
	var cowering := state != State.ROUTINE and _reaction() == Temperament.FREEZER and not is_calling and not _gun_out
	_model.hold_gun(_gun_out)
	_model.idle = &"Idle_Talking" if _chat_left > 0.0 else &"Idle"
	_model.phoning = is_calling
	_model.move(Vector2(velocity.x, velocity.z).length(), delta, false, cowering and not is_held_up, false, false, false, is_held_up)
	_update_indicator()


## Someone with a gun on them from close by puts their hands up and stays
## where they are, whatever they were doing, for as long as it is kept on
## them. A fighter only waits for a chance to grab it.
func _update_held_up(delta: float) -> void:
	var was := is_held_up
	is_held_up = _gun_in_face()
	if not is_held_up:
		_held_time = 0.0
		if was and state == State.ROUTINE:
			_noise_position = _player.global_position
			_enter(State.PANIC)
		return
	_held_time += delta
	var to_player := _player.global_position - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), 8.0 * delta)
	if temperament == Temperament.FIGHTER and _held_time > GRAB_TIME and to_player.length() < GRAB_REACH:
		_resists = true
		is_held_up = false
		_speak("Not today!")
		_model.punch()
		Sfx.play_at(&"punch", global_position)
		_player.stun(GRAB_STUN)
		_player.take_damage(GRAB_DAMAGE)
		_add_witnessed(&"mugging", Heat.new_crime_id(), _player.global_position)


func _gun_in_face() -> bool:
	if is_staff or is_thief or was_robbed or _resists or _player == null or not _player.is_aiming or _player.vehicle != null:
		return false
	var to_me := global_position - _player.global_position
	if absf(to_me.y) > 2.0:
		return false
	to_me.y = 0.0
	var ahead := _player.facing.dot(to_me)
	var miss := to_me.length_squared() - ahead * ahead
	return ahead > 0.0 and to_me.length() < MUG_DISTANCE and miss < CLOSE_MISS * CLOSE_MISS


## Gives a mugger everything they have on them, and remembers who it was.
func hand_over_valuables(crime_id: int) -> void:
	was_robbed = true
	is_held_up = false
	var taken := randi_range(cash_min, cash_max)
	cash_min = 0
	cash_max = 0
	Wallet.add_cash(taken)
	var line := "They hand over $%d" % taken
	if car_key != 0:
		Wallet.add_key(car_key)
		car_key = 0
		line += " and the key to their car"
	elif randf() < VALUABLE_CHANCE and Wallet.has_room():
		var worth := randi_range(VALUABLE_LEAST / 10, VALUABLE_MOST / 10) * 10
		Wallet.add_loot(worth)
		line += " and a watch worth $%d to a fence" % worth
	get_tree().call_group(&"hud", &"say", line)
	_speak("Take it! Just go!")
	_add_witnessed(&"mugging", crime_id, _player.global_position)


## True if this person can be spoken to: they are going about their day, or
## saw something the player would rather they had not.
func will_talk() -> bool:
	return not is_staff and not is_thief and not is_held_up and (state == State.ROUTINE or is_reporting)


## A friendly word. They stop to answer, and for a while afterwards they
## are slower to think the worst of the player.
func greeted() -> void:
	_speak(GREETINGS[randi() % GREETINGS.size()])
	var to_player := _player.global_position - global_position
	_wait_left = GREET_TIME
	_wait_yaw = atan2(-to_player.x, -to_player.z)
	_chat_left = GREET_TIME
	if _friendly_left <= 0.0:
		perception.notice_time *= 2.0
	_friendly_left = GREET_LASTS


## An insult. A fighter answers it with their fists, and starting it is
## not a crime anyone can report. Others put up with it once.
func taunted() -> void:
	_taunts += 1
	if temperament == Temperament.FIGHTER:
		_speak("Say that again!")
		_enter(State.ALARMED)
	elif _taunts < 2:
		_speak(BRUSH_OFFS[randi() % BRUSH_OFFS.size()])
	elif temperament == Temperament.CALLER:
		_speak("I am calling the police!")
		_add_witnessed(&"harassment", Heat.new_crime_id(), _player.global_position)
	else:
		_noise_position = _player.global_position
		_enter(State.PANIC)


## Paid to forget what they saw.
func take_hush_money() -> void:
	calm()
	_speak("I saw nothing")


func _speak(line: String) -> void:
	_speech = line
	_speech_left = SPEECH_TIME


## What someone going about their day does about a gun in the player's
## hand: in earlier games a drawn gun drew no reaction; here people who
## see one give it room, and run if it is levelled at them.
func _wary_move(routine: Vector3) -> Vector3:
	if _player == null or _player.vehicle != null:
		return routine
	if not _player.combat.is_armed:
		if flees and not is_staff and not is_thief and Profile.is_feared() and perception.can_see_point(_player.get_aim_point(), KNOWN_FACE_RANGE):
			# They have seen that face on the news.
			_noise_position = _player.global_position
			_enter(State.PANIC)
			return Vector3.ZERO
		return routine
	var distance := global_position.distance_to(_player.global_position)
	_wary_left -= get_physics_process_delta_time()
	if distance > THREAT_DISTANCE or not perception.can_see_point(_player.get_aim_point(), THREAT_DISTANCE):
		# Turned away from it by now, but they know it is there.
		if _wary_left > 0.0 and distance < WARY_DISTANCE and flees:
			return _away_from(_player.global_position) * walk_speed * 1.3
		return routine
	_wary_left = WARY_TIME
	var to_me := (global_position - _player.global_position).normalized()
	# Staff stay behind the counter; what they do is up to _staff_watch.
	if flees and _player.is_aiming and _player.facing.dot(to_me) > THREAT_AIM:
		_noise_position = _player.global_position
		_enter(State.PANIC)
		return Vector3.ZERO
	if distance < WARY_DISTANCE and flees:
		return _away_from(_player.global_position) * walk_speed * 1.3
	return routine


## Pushed by a blow. Takes effect while staggered.
func shove(push: Vector3) -> void:
	_knock = push
	if push.length() > KNOCK_DOWN and push.dot(global_basis.z) > 0.0:
		_stagger_left = maxf(_stagger_left, _model.knock_down())


## Now and then two people who meet on the pavement stop for a word.
func _update_chat(delta: float) -> void:
	_chat_left = maxf(_chat_left - delta, 0.0)
	_chat_wait = maxf(_chat_wait - delta, 0.0)
	if state != State.ROUTINE:
		_chat_left = 0.0
		return
	if _chat_wait > 0.0 or _wait_left > 0.0 or not flees:
		return
	_chat_wait = CHAT_CHECK_TIME
	for other: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		if other == self or other.state != State.ROUTINE or not other.flees or other._chat_wait > CHAT_CHECK_TIME:
			continue
		if other._wait_left > 0.0 or global_position.distance_to(other.global_position) > CHAT_DISTANCE:
			continue
		if randf() < CHAT_CHANCE:
			_start_chat(other)
			other._start_chat(self)
		else:
			# Not this time: walk on by.
			_chat_wait = CHAT_REST
			other._chat_wait = CHAT_REST
		return


func _start_chat(other: Civilian) -> void:
	var to_other := other.global_position - global_position
	_wait_left = CHAT_TIME
	_wait_yaw = atan2(-to_other.x, -to_other.z)
	_chat_left = CHAT_TIME
	_chat_wait = CHAT_TIME + CHAT_REST


func _add_witnessed(crime: StringName, crime_id: int, where: Vector3) -> void:
	_witnessed.append([crime, crime_id, where])
	if state != State.ALARMED:
		_call_time = 0.0
		_enter(State.ALARMED)
		if is_staff:
			# Staff shout for whoever guards the place.
			get_tree().call_group(&"guards", &"staff_alarm", where)


## True while the player has a gun levelled at this person, who is not
## running and so does exactly nothing. Staff with a gun of their own do
## not count: they are waiting for their moment.
func _held_at_gunpoint() -> bool:
	if _player == null or not _player.is_aiming or _player.vehicle != null:
		return false
	if _reaction() not in [Temperament.FREEZER, Temperament.CALLER] or (is_staff and nerve == Nerve.ARMED):
		return false
	var to_me := global_position - _player.global_position
	if to_me.length() > THREAT_DISTANCE:
		return false
	# Across a counter the crosshair and the way the robber faces are well
	# apart, so close up it is enough that the gun would barely miss.
	to_me.y = 0.0
	var ahead := _player.facing.dot(to_me)
	var miss := to_me.length_squared() - ahead * ahead
	return ahead > THREAT_AIM * to_me.length() or (ahead > 0.0 and miss < CLOSE_MISS * CLOSE_MISS)


## Staff keep an eye on whoever is in the shop: they turn to face a
## customer who comes close, and a gun left out in front of them for a few
## seconds is a hold-up whether or not anything has been taken.
func _staff_watch(delta: float, move: Vector3) -> void:
	if _player == null or _player.vehicle != null:
		return
	var to_player := _player.global_position - global_position
	if absf(to_player.y) > 2.0 or to_player.length() > WATCH_DISTANCE:
		_hold_up = 0.0
		return
	if hand_over.is_valid() and _held_at_gunpoint() and perception.can_see(_player):
		# A gun in the face is a robbery from the first moment.
		_hold_up = 0.0
		_add_witnessed(&"store_robbery", Heat.new_crime_id(), _player.global_position)
		return
	if move.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), 5.0 * delta)
	if _player.combat.is_armed and perception.can_see(_player):
		_hold_up += delta
		if _hold_up >= HOLD_UP_TIME:
			_hold_up = 0.0
			_add_witnessed(&"visible_weapon", Heat.new_crime_id(), _player.global_position)
	else:
		_hold_up = 0.0


## Staff who keep a gun under the counter bring it up once the robber has
## had a moment to look away, and use it.
func _staff_fight(delta: float) -> void:
	if not is_staff or nerve != Nerve.ARMED or _player == null:
		return
	_gun_out = _state_time >= STAFF_DRAW_TIME and state == State.ALARMED or (_gun_out and state == State.RECOVERING)
	if not _gun_out:
		return
	var to_player := _player.global_position - global_position
	var distance := to_player.length()
	if distance > STAFF_GUN_RANGE or not perception.can_see_point(_player.get_aim_point(), STAFF_GUN_RANGE):
		return
	rotation.y = lerp_angle(rotation.y, atan2(-to_player.x, -to_player.z), 8.0 * delta)
	_gun_wait -= delta
	if _gun_wait > 0.0:
		return
	_gun_wait = STAFF_GUN_INTERVAL
	_model.shoot()
	Sfx.play_at(&"shot", global_position, -2.0)
	var chance := STAFF_GUN_ACCURACY * (1.0 - distance / STAFF_GUN_RANGE * 0.6)
	if _player.is_covered_from(global_position):
		chance *= 0.15
	if randf() < chance:
		_player.take_damage(STAFF_GUN_DAMAGE)


## Forgets whatever they saw and goes back to their day.
func calm() -> void:
	_gun_out = false
	at_gunpoint = false
	if state == State.ROUTINE:
		perception.awareness = 0.0
		return
	_witnessed.clear()
	perception.awareness = 0.0
	is_calling = false
	_startle_left = 0.0
	_enter(State.ROUTINE)


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0


func _routine_move(delta: float) -> Vector3:
	if _startle_left > 0.0:
		_startle_left -= delta
		return Vector3.ZERO
	if waypoints.is_empty():
		return Vector3.ZERO
	if _wait_left > 0.0:
		_wait_left -= delta
		return Vector3.ZERO

	var to_target := waypoints[_target_index] - global_position
	to_target.y = 0.0
	if to_target.length() < 0.3:
		_wait_left = wait_time
		_wait_yaw = waypoint_yaws[_target_index] if _target_index < waypoint_yaws.size() else NAN
		_target_index = (_target_index + 1) % waypoints.size()
		return Vector3.ZERO
	return to_target.normalized() * walk_speed


## How this person behaves once alarmed. `flees = false` roots anyone to
## the spot, and a fighter who has taken a beating runs like anyone else.
func _reaction() -> Temperament:
	if not flees:
		return Temperament.FREEZER
	if temperament == Temperament.FIGHTER and health < max_health * FIGHT_GIVE_UP_HEALTH:
		return Temperament.RUNNER
	# With the phone mast down there is nobody to call.
	if temperament == Temperament.CALLER and PhoneMast.is_jammed():
		return Temperament.RUNNER
	return temperament


func _ready_to_report() -> bool:
	match _reaction():
		Temperament.CALLER:
			# Someone cornered next to the player still gets the call out.
			return _call_time >= CALL_TIME or _state_time >= report_delay * 2.0
		Temperament.FIGHTER:
			return _state_time >= report_delay * FIGHT_REPORT_DELAY
	return _state_time >= report_delay


## Movement while alarmed or recovering.
func _react_move(delta: float) -> Vector3:
	is_calling = false
	if _player == null:
		return Vector3.ZERO
	match _reaction():
		Temperament.RUNNER:
			return _away_from(_player.global_position) * flee_speed
		Temperament.CALLER:
			var near := global_position.distance_to(_player.global_position) < CALL_DISTANCE
			if state == State.ALARMED and near:
				return _away_from(_player.global_position) * flee_speed
			is_calling = state == State.ALARMED
			_call_time += delta
		Temperament.FIGHTER:
			_punch_wait = maxf(_punch_wait - delta, 0.0)
			var to_player := _player.global_position - global_position
			to_player.y = 0.0
			if to_player.length() > PUNCH_RANGE:
				return to_player.normalized() * flee_speed
			if _punch_wait <= 0.0:
				_punch_wait = PUNCH_INTERVAL
				_model.punch()
				Sfx.play_at(&"punch", global_position)
				_player.take_damage(PUNCH_DAMAGE)
	return Vector3.ZERO


## A caller who can still see the wanted player keeps the police informed.
func _update_police(delta: float) -> void:
	_call_update_wait = maxf(_call_update_wait - delta, 0.0)
	if _reaction() != Temperament.CALLER or _call_update_wait > 0.0 or Heat.stars < 2:
		return
	if _player == null or not perception.can_see(_player):
		return
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch != null:
		_call_update_wait = CALL_UPDATE_INTERVAL
		is_calling = true
		dispatch.report_sighting(_player.global_position, _player.velocity)


func _away_from(point: Vector3) -> Vector3:
	var away := global_position - point
	away.y = 0.0
	return away.normalized()


func _update_indicator() -> void:
	# The long line is read from across a counter, so it is set smaller.
	_indicator.font_size = 64 if _handing > 0.0 else 160
	_indicator.outline_size = 14 if _handing > 0.0 else 32
	match state:
		_ when _speech_left > 0.0:
			_indicator.text = _speech
			_indicator.font_size = 56
			_indicator.outline_size = 14
			_indicator.modulate = Color.WHITE
		_ when is_held_up:
			_indicator.text = "HANDS UP"
			_indicator.font_size = 64
			_indicator.outline_size = 14
			_indicator.modulate = Color(0.6, 0.8, 1.0)
		State.ALARMED when at_gunpoint:
			_indicator.text = "EMPTYING THE TILL" if _handing > 0.0 else "HANDS UP"
			_indicator.modulate = Color(0.6, 0.8, 1.0)
		_ when _gun_out:
			_indicator.text = "ARMED"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		_ when is_calling:
			_indicator.text = "CALLING"
			_indicator.modulate = Color(1.0, 0.5, 0.2)
		State.ALARMED, State.PANIC:
			_indicator.text = "!"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		State.ROUTINE when is_thief:
			_indicator.text = "THIEF"
			_indicator.font_size = 64
			_indicator.modulate = Color(1.0, 0.5, 0.2)
		State.ROUTINE when is_calling_out:
			_indicator.text = "HELP!"
			_indicator.font_size = 64
			_indicator.modulate = Color(1.0, 0.85, 0.2)
		State.ROUTINE when perception.awareness > 0.05 or _startle_left > 0.0:
			_indicator.text = "?"
			_indicator.modulate = Color(1.0, 0.85, 0.2)
		_:
			_indicator.text = ""
