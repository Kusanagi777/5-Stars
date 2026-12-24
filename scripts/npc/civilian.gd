class_name Civilian
extends CharacterBody3D
## A member of the public. Follows a loop of waypoints, and if they notice
## the player committing a crime, or find a body, they become a witness:
## after `report_delay` seconds they reach the police and the crime adds
## heat. Killing them first stops the report.

enum State { ROUTINE, ALARMED, RECOVERING }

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
var car_key := 0
var waypoints := PackedVector3Array()
## Optional facing (rotation.y) to hold while paused at each waypoint.
var waypoint_yaws := PackedFloat32Array()
var state := State.ROUTINE
var health := 0.0

var _target_index := 0
var _wait_left := 0.0
var _wait_yaw := NAN
var _state_time := 0.0
var _startle_left := 0.0
var _noise_position := Vector3.ZERO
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
	if state == State.ROUTINE and global_position.distance_to(noise_position) <= radius:
		_startle_left = startle_time
		_noise_position = noise_position


## Returns true if this killed them. The attacker then calls `die`.
func take_damage(amount: float) -> bool:
	health -= amount
	_model.flinch()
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
	body.global_position = global_position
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
				move = _routine_move(delta)
		State.ALARMED:
			_state_time += delta
			move = _flee_move()
			if _state_time >= report_delay:
				for entry in _witnessed:
					Heat.report_crime(entry[0], entry[1], entry[2])
				_witnessed.clear()
				_enter(State.RECOVERING)
		State.RECOVERING:
			_state_time += delta
			move = _flee_move()
			if _state_time >= recover_time:
				perception.awareness = 0.0
				_enter(State.ROUTINE)

	velocity.x = move.x
	velocity.z = move.z
	if not is_on_floor():
		velocity += get_gravity() * delta

	if not move.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 8.0 * delta)
	elif _startle_left > 0.0:
		var to_noise := _noise_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to_noise.x, -to_noise.z), 6.0 * delta)
	elif _wait_left > 0.0 and not is_nan(_wait_yaw):
		rotation.y = lerp_angle(rotation.y, _wait_yaw, 4.0 * delta)

	move_and_slide()
	_model.move(Vector2(velocity.x, velocity.z).length(), delta)
	_update_indicator()


func _add_witnessed(crime: StringName, crime_id: int, where: Vector3) -> void:
	_witnessed.append([crime, crime_id, where])
	if state != State.ALARMED:
		_enter(State.ALARMED)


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


func _flee_move() -> Vector3:
	if not flees or _player == null:
		return Vector3.ZERO
	var away := global_position - _player.global_position
	away.y = 0.0
	return away.normalized() * flee_speed


func _update_indicator() -> void:
	match state:
		State.ALARMED:
			_indicator.text = "!"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		State.ROUTINE when perception.awareness > 0.05 or _startle_left > 0.0:
			_indicator.text = "?"
			_indicator.modulate = Color(1.0, 0.85, 0.2)
		_:
			_indicator.text = ""
