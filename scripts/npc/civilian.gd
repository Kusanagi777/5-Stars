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

## Points to walk between, in world space, in a loop.
## The key id of this person's car, or 0. Whoever searches or carries them
## off gets the key.
const STAGGER_TIME := 0.4
## Metres a second gained or lost each second.
const ACCELERATION := 14.0
const KNOCK_DECAY := 10.0
## Chatting: how near two people must pass, how likely they are to stop,
## how long they talk, and how long before either will stop again.
const CHAT_DISTANCE := 2.2
## People who can see a gun in the player's hand keep this far from it,
## and bolt if it is pointed their way from inside the second distance.
const WARY_DISTANCE := 7.0
const THREAT_DISTANCE := 12.0
## Cosine of how squarely the gun must point at someone to threaten them.
const THREAT_AIM := 0.96
## Having seen a gun, people keep moving off this long without looking back.
const WARY_TIME := 3.0
const CHAT_CHANCE := 0.4
const CHAT_TIME := 7.0
const CHAT_REST := 45.0
const CHAT_CHECK_TIME := 0.5
var _knock := Vector3.ZERO
var _chat_left := 0.0
var _chat_wait := 0.0
var _wary_left := 0.0
var _stagger_left := 0.0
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


## A loud noise within earshot makes people stop and look toward it.
func hear_noise(noise_position: Vector3, radius: float) -> void:
	if state != State.ROUTINE or global_position.distance_to(noise_position) > radius:
		return
	_noise_position = noise_position
	if radius >= PANIC_NOISE and _reaction() in [Temperament.RUNNER, Temperament.CALLER]:
		_enter(State.PANIC)
	else:
		_startle_left = startle_time


## Returns true if this killed them. The attacker then calls `die`.
func take_damage(amount: float) -> bool:
	health -= amount
	_model.flinch()
	_stagger_left = STAGGER_TIME
	Sfx.play_at(&"hurt", global_position)
	return health <= 0.0


## Leaves this person unconscious on the ground as a captive. `kidnap_id`
## is the crime witnesses to the attack, or to them being carried, report.
func knock_out(kidnap_id: int) -> Body:
	var body := Body.create_captive(body_color, Heat.new_crime_id(), kidnap_id, model_kind)
	body.car_key = car_key
	get_parent().add_child(body)
	body.global_position = global_position
	queue_free()
	return body


func die(crime: StringName, crime_id: int) -> void:
	var body := Body.create(body_color, crime, crime_id, randi_range(cash_min, cash_max), model_kind)
	body.car_key = car_key
	get_parent().add_child(body)
	body.global_transform = global_transform
	# Thrown the way whatever killed them was going, or crumpling on the spot.
	body.go_limp(get_meta(&"impact", velocity * 0.5))
	queue_free()


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player

	var move := Vector3.ZERO
	match state:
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
			_state_time += delta
			move = _react_move(delta)
			if _ready_to_report():
				for entry in _witnessed:
					Heat.report_crime(entry[0], entry[1], entry[2])
				_witnessed.clear()
				_enter(State.RECOVERING)
		State.RECOVERING:
			_state_time += delta
			move = _react_move(delta)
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
	var cowering := state != State.ROUTINE and _reaction() == Temperament.FREEZER and not is_calling
	_model.idle = &"Idle_Talking" if is_calling or _chat_left > 0.0 else &"Idle"
	_model.move(Vector2(velocity.x, velocity.z).length(), delta, false, cowering)
	_update_indicator()


## What someone going about their day does about a gun in the player's
## hand: in earlier games a drawn gun drew no reaction; here people who
## see one give it room, and run if it is levelled at them.
func _wary_move(routine: Vector3) -> Vector3:
	if _player == null or _player.vehicle != null or not _player.combat.is_armed:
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
	if _player.is_aiming and _player.facing.dot(to_me) > THREAT_AIM:
		_noise_position = _player.global_position
		_enter(State.PANIC)
		return Vector3.ZERO
	if distance < WARY_DISTANCE and flees:
		return _away_from(_player.global_position) * walk_speed * 1.3
	return routine


## Pushed by a blow. Takes effect while staggered.
func shove(push: Vector3) -> void:
	_knock = push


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


## Forgets whatever they saw and goes back to their day.
func calm() -> void:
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
	match state:
		_ when is_calling:
			_indicator.text = "CALLING"
			_indicator.modulate = Color(1.0, 0.5, 0.2)
		State.ALARMED, State.PANIC:
			_indicator.text = "!"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		State.ROUTINE when perception.awareness > 0.05 or _startle_left > 0.0:
			_indicator.text = "?"
			_indicator.modulate = Color(1.0, 0.85, 0.2)
		_:
			_indicator.text = ""
