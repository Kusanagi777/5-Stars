class_name Officer
extends CharacterBody3D
## A police officer on foot. Walks a beat at one star and reports any crime
## they see at once. From two stars they run to the player's last known
## position, chase on sight, and arrest by staying within reach. From three
## stars they also fire tasers.

enum State { PATROL, RESPOND, CHASE, SEARCH, LEAVE }

@export var patrol_speed := 1.6
@export var respond_speed := 5.0
## Slower than the player's sprint, faster than their walk.
@export var chase_speed := 5.5
@export var chase_speed_three_stars := 6.5
@export var arrest_range := 1.7
## Seconds within reach needed to complete an arrest.
@export var arrest_time := 1.5
@export var taser_range := 9.0
@export var taser_aim_time := 1.2
@export var taser_stun_time := 2.0
@export var taser_cooldown := 7.0
@export var search_radius := 12.0
## Seconds out of sight before a chasing officer falls back to searching.
@export var lose_sight_time := 1.5
## Seconds before the same officer reports a visible heavy weapon again.
@export var weapon_report_cooldown := 20.0

var dispatch: PoliceDispatch
## Beat to walk at one star, in world space, in a loop.
var waypoints := PackedVector3Array()
## Reinforcements walk off the map when the heat dies down.
var is_reinforcement := false
var exit_point := Vector3.ZERO
var state := State.PATROL
## How close this officer is to completing an arrest, from 0 to 1.
var arrest_progress := 0.0
var is_aiming_taser: bool:
	get:
		return _taser_aim > 0.0

var _waypoint_index := 0
var _lost_time := 0.0
var _search_origin := Vector3.ZERO
var _search_point := Vector3.ZERO
var _search_time := 0.0
var _taser_aim := 0.0
var _taser_wait := 0.0
var _weapon_report_wait := 0.0
var _player: Player

@onready var perception: Perception = $Eyes
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _indicator: Label3D = $Indicator


func _ready() -> void:
	add_to_group(&"officers")


## Drop whatever the officer was doing, after the player has been caught.
func stand_down() -> void:
	arrest_progress = 0.0
	_taser_aim = 0.0
	perception.awareness = 0.0
	state = State.LEAVE if is_reinforcement else State.PATROL


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return

	var wanted := Heat.stars >= 2
	var sees_player := perception.can_see(_player)
	_taser_wait = maxf(_taser_wait - delta, 0.0)
	if state != State.CHASE:
		arrest_progress = 0.0
		_taser_aim = 0.0

	var move := Vector3.ZERO
	match state:
		State.PATROL:
			move = _patrol(delta, wanted)
		State.RESPOND:
			if not wanted:
				stand_down()
			elif sees_player:
				state = State.CHASE
			elif _flat_distance(dispatch.last_known_position) < 2.5:
				_start_search()
			else:
				move = _path_toward(dispatch.last_known_position, respond_speed)
		State.CHASE:
			move = _chase(delta, wanted, sees_player)
		State.SEARCH:
			if not wanted:
				stand_down()
			elif sees_player:
				state = State.CHASE
			elif dispatch.last_known_position.distance_to(_search_origin) > 3.0:
				state = State.RESPOND  # Someone else has found them.
			else:
				move = _search(delta)
		State.LEAVE:
			if wanted:
				state = State.RESPOND
			elif _flat_distance(exit_point) < 1.5:
				queue_free()
			else:
				move = _path_toward(exit_point, respond_speed)

	velocity.x = move.x
	velocity.z = move.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	if not move.is_zero_approx():
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 10.0 * delta)
	move_and_slide()
	_update_indicator()


func _patrol(delta: float, wanted: bool) -> Vector3:
	# On the beat an officer is a witness like anyone else, but with a radio:
	# what they see is reported the moment they are sure of it.
	# A heavy weapon on show is suspicious in itself.
	_weapon_report_wait = maxf(_weapon_report_wait - delta, 0.0)
	var armed := Loadout.carrying_heavy and _weapon_report_wait <= 0.0
	perception.update(delta, _player, Heat.active_crime != &"" or armed)
	if perception.awareness >= 1.0:
		perception.awareness = 0.0
		if Heat.active_crime != &"":
			Heat.report_crime(Heat.active_crime, Heat.active_crime_id, _player.global_position)
		else:
			Heat.report_crime(&"visible_weapon", Heat.new_crime_id(), _player.global_position)
			_weapon_report_wait = weapon_report_cooldown
		wanted = Heat.stars >= 2
	if wanted:
		state = State.RESPOND
		return Vector3.ZERO
	if waypoints.is_empty():
		return Vector3.ZERO
	if _flat_distance(waypoints[_waypoint_index]) < 1.0:
		_waypoint_index = (_waypoint_index + 1) % waypoints.size()
	return _path_toward(waypoints[_waypoint_index], patrol_speed)


func _chase(delta: float, wanted: bool, sees_player: bool) -> Vector3:
	if not wanted:
		stand_down()
		return Vector3.ZERO

	if sees_player:
		_lost_time = 0.0
		dispatch.report_sighting(_player.global_position)
	else:
		_lost_time += delta
		if _lost_time >= lose_sight_time:
			state = State.RESPOND
			return Vector3.ZERO

	var distance := _flat_distance(_player.global_position)
	if sees_player and distance <= arrest_range:
		arrest_progress += delta / arrest_time
		if arrest_progress >= 1.0:
			dispatch.bust()
			return Vector3.ZERO
	else:
		arrest_progress = maxf(arrest_progress - delta / arrest_time, 0.0)

	_update_taser(delta, sees_player and distance <= taser_range)

	if distance <= arrest_range * 0.6:
		return Vector3.ZERO  # Close enough; hold position and make the arrest.
	var speed := chase_speed_three_stars if Heat.stars >= 3 else chase_speed
	return _path_toward(dispatch.last_known_position, speed)


func _update_taser(delta: float, in_range: bool) -> void:
	if Heat.stars < 3 or not in_range or _taser_wait > 0.0 or _player.is_stunned:
		_taser_aim = 0.0
		return
	_taser_aim += delta
	if _taser_aim >= taser_aim_time:
		_taser_aim = 0.0
		_taser_wait = taser_cooldown
		_player.stun(taser_stun_time)


func _start_search() -> void:
	state = State.SEARCH
	_search_origin = dispatch.last_known_position
	_pick_search_point()


func _search(delta: float) -> Vector3:
	_search_time -= delta
	if _search_time <= 0.0 or _flat_distance(_search_point) < 1.0:
		_pick_search_point()
	return _path_toward(_search_point, patrol_speed * 2.0)


func _pick_search_point() -> void:
	var offset := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(3.0, search_radius)
	_search_point = NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), _search_origin + offset)
	_search_time = 5.0


## Horizontal velocity that follows the navigation mesh toward `target`.
func _path_toward(target: Vector3, speed: float) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO  # The navigation map has not synchronised yet.
	if _agent.target_position.distance_squared_to(target) > 0.25:
		_agent.target_position = target
	if _agent.is_navigation_finished():
		return Vector3.ZERO
	var direction := _agent.get_next_path_position() - global_position
	direction.y = 0.0
	return direction.normalized() * speed


func _flat_distance(point: Vector3) -> float:
	var offset := point - global_position
	offset.y = 0.0
	return offset.length()


func _update_indicator() -> void:
	if is_aiming_taser:
		_indicator.text = "TASER"
		_indicator.modulate = Color(1.0, 0.9, 0.2)
	elif state == State.CHASE:
		_indicator.text = "!"
		_indicator.modulate = Color(1.0, 0.25, 0.2)
	elif state == State.SEARCH or state == State.RESPOND or perception.awareness > 0.05:
		_indicator.text = "?"
		_indicator.modulate = Color(1.0, 0.85, 0.2)
	else:
		_indicator.text = ""
