class_name Gunman
extends Officer
## Someone with a gun who is not the police. They get about and shoot the
## way an officer does and share nothing else with one: each kind decides
## for itself what to do in `_think`.

## The hop that takes them up a kerb or a step.
const HOP_UP := 3.0
const CHEST := Vector3(0, 1.2, 0)

var color := Color(0.2, 0.2, 0.2)
var look := &"civilian"
var weapon := &"pistol"
## True while the gun is in their hand.
var gun_out := false


func _ready() -> void:
	health = max_health
	rounds = magazine_size
	_model = CharacterModel.create(look, CharacterModel.outfit(color))
	add_child(_model)


## Where to go this moment, as a velocity.
func _think(_delta: float) -> Vector3:
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	if _update_sneaked(delta):
		return
	_gun_wait = maxf(_gun_wait - delta, 0.0)
	_dazed_left = maxf(_dazed_left - delta, 0.0)
	_since_shot += delta
	_speech_left = maxf(_speech_left - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left = maxf(_reload_left - delta, 0.0)
		if _reload_left == 0.0:
			rounds = magazine_size
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	var move := _think(delta)
	if _stagger_left > 0.0:
		_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
		move = _knock
	var ground := Vector2(velocity.x, velocity.z).move_toward(Vector2(move.x, move.z), ACCELERATION * delta)
	velocity.x = ground.x
	velocity.z = ground.y
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif is_on_wall() and not move.is_zero_approx() and _wall_ahead(move.normalized()) == Vector3.ZERO:
		velocity.y = HOP_UP
	if not move.is_zero_approx() and _stagger_left <= 0.0 and not is_shooting:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 10.0 * delta)
	move_and_slide()
	_model.hold_gun(gun_out, weapon)
	_model.move(ground.length(), delta, gun_out, false, false, is_shooting)
	_update_indicator()


## True if nothing solid is between their gun and someone in reach of it.
func _clear_shot(target: Node3D) -> bool:
	var from := global_position + CHEST + Vector3.UP * 0.3
	var to := (target as Player).get_aim_point() if target is Player else target.global_position + CHEST
	if from.distance_to(to) > gun_range or _dazed_left > 0.0 or SmokeCloud.blocks(from, to):
		return false
	if target is Player and from.distance_to(to) > (target as Player).hidden_range:
		return false
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The nearest of these they could shoot at now, or null.
func _nearest_foe(among: Array[Node3D]) -> Node3D:
	var best: Node3D
	var best_distance := gun_range
	for foe in among:
		var distance := global_position.distance_to(foe.global_position)
		if distance < best_distance and _clear_shot(foe):
			best = foe
			best_distance = distance
	return best


func die(_crime: StringName, _crime_id: int) -> void:
	_fall()


func _body_look() -> Array:
	return [color, look]


func _is_hardened() -> bool:
	return false


func _went_quiet() -> void:
	pass


func _woke(_was_found: bool) -> void:
	pass


func _held_broke() -> void:
	pass


func lure(_point: Vector3) -> bool:
	return false


func will_talk() -> bool:
	return false


func stand_down() -> void:
	pass


func witness_instant_crime(_crime: StringName, _crime_id: int, _certain := false) -> void:
	pass


func witness_at(_crime: StringName, _crime_id: int, _where: Vector3) -> void:
	pass


func hear_noise(_noise_position: Vector3, _radius: float) -> void:
	pass
