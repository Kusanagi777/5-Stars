class_name Civilian
extends CharacterBody3D
## A member of the public. Follows a loop of waypoints, and if they notice
## the player committing a crime they become a witness: after `report_delay`
## seconds they reach the police and the crime adds heat.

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

## Points to walk between, in world space, in a loop.
var waypoints := PackedVector3Array()
## Optional facing (rotation.y) to hold while paused at each waypoint.
var waypoint_yaws := PackedFloat32Array()
var state := State.ROUTINE

var _target_index := 0
var _wait_left := 0.0
var _wait_yaw := NAN
var _state_time := 0.0
var _witnessed_crime := &""
var _witnessed_crime_id := 0
var _witnessed_position := Vector3.ZERO
var _player: Player

@onready var perception: Perception = $Eyes
@onready var _indicator: Label3D = $Indicator
@onready var _body_mesh: MeshInstance3D = $Body


func _ready() -> void:
	add_to_group(&"civilians")
	_body_mesh.material_override = Greybox.material(body_color)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player

	var move := Vector3.ZERO
	match state:
		State.ROUTINE:
			perception.update(delta, _player, Heat.active_crime != &"")
			if perception.awareness >= 1.0:
				_become_witness()
			else:
				move = _routine_move(delta)
		State.ALARMED:
			_state_time += delta
			move = _flee_move()
			if _state_time >= report_delay:
				Heat.report_crime(_witnessed_crime, _witnessed_crime_id, _witnessed_position)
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
	elif _wait_left > 0.0 and not is_nan(_wait_yaw):
		rotation.y = lerp_angle(rotation.y, _wait_yaw, 4.0 * delta)

	move_and_slide()
	_update_indicator()


func _become_witness() -> void:
	_witnessed_crime = Heat.active_crime
	_witnessed_crime_id = Heat.active_crime_id
	_witnessed_position = _player.global_position
	_enter(State.ALARMED)


func _enter(new_state: State) -> void:
	state = new_state
	_state_time = 0.0


func _routine_move(delta: float) -> Vector3:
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
		State.ROUTINE when perception.awareness > 0.05:
			_indicator.text = "?"
			_indicator.modulate = Color(1.0, 0.85, 0.2)
		_:
			_indicator.text = ""
