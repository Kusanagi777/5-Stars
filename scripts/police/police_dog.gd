class_name PoliceDog
extends Officer
## A police dog. It is sent after a suspect on foot from three stars, is
## faster than any runner, and follows a scent: close by it knows where the
## player is whether or not it can see them. It bites and holds on, which
## gives the officers time to catch up. Dogs cannot climb, cannot open a
## car, and run off for a while if they are hit. It gets about the way an
## officer does, and shares nothing else with one.

const RUN_SPEED := 8.6
const PROWL_SPEED := 4.0
const DOG_HEALTH := 60.0
## How far off a dog picks up the scent of someone on foot, and how near it
## has to be to tell its handlers where they are.
const SCENT_RANGE := 32.0
## A dog that has had no scent for this long, this far off, has been led
## the wrong way: it is let loose again from somewhere better.
const ASTRAY_TIME := 22.0
const ASTRAY_RANGE := 50.0
const BARK_RANGE := 11.0
const BARK_EVERY := 1.6
const BITE_RANGE := 1.5
## How far above or below it a dog can still get its teeth into someone.
const BITE_HEIGHT := 1.1
const BITE_DAMAGE := 9.0
const BITE_HOLD := 1.3
const BITE_EVERY := 5.0
## Seconds a dog that has been hit keeps away, and one that has been put
## to sleep lies there.
const COWED_TIME := 14.0
const DOZE_TIME := 60.0
## The hop that takes it up a kerb or a step.
const HOP := 3.4
const COLOR_COAT := Color(0.52, 0.34, 0.16)
const COLOR_SADDLE := Color(0.1, 0.08, 0.07)
const COLOR_VEST := Color(0.08, 0.12, 0.35)

## True while the dog has hold of the player.
var is_biting: bool:
	get:
		return _hold_left > 0.0

var _hold_left := 0.0
var _bite_wait := 0.0
var _bark_wait := 0.0
var _cowed_left := 0.0
var _asleep_left := 0.0
var _astray := 0.0
var _roam := Vector3.ZERO
var _roam_left := 0.0
var _stride := 0.0
var _figure: Node3D
var _head: Node3D
var _tail: Node3D
var _legs: Array[Node3D] = []


func _ready() -> void:
	add_to_group(&"police_dogs")
	# In reach of fists, though a dog bears witness to nothing.
	add_to_group(&"witnesses")
	max_health = DOG_HEALTH
	health = max_health
	_figure = Node3D.new()
	_figure.name = "Figure"
	add_child(_figure)
	_build(_figure)


func _build(figure: Node3D) -> void:
	Greybox.box(figure, "Body", Vector3(0, 0.55, 0.05), Vector3(0.26, 0.28, 0.72), COLOR_COAT, false)
	Greybox.box(figure, "Saddle", Vector3(0, 0.68, 0.12), Vector3(0.28, 0.08, 0.56), COLOR_SADDLE, false)
	Greybox.box(figure, "Vest", Vector3(0, 0.55, -0.12), Vector3(0.3, 0.32, 0.26), COLOR_VEST, false)
	_head = Node3D.new()
	_head.position = Vector3(0, 0.74, -0.36)
	figure.add_child(_head)
	Greybox.box(_head, "Neck", Vector3(0, -0.06, 0.06), Vector3(0.16, 0.24, 0.18), COLOR_COAT, false)
	Greybox.box(_head, "Skull", Vector3(0, 0.08, -0.08), Vector3(0.2, 0.18, 0.22), COLOR_COAT, false)
	Greybox.box(_head, "Muzzle", Vector3(0, 0.03, -0.26), Vector3(0.11, 0.1, 0.18), COLOR_SADDLE, false)
	for side: float in [-1.0, 1.0]:
		Greybox.box(_head, "Ear", Vector3(side * 0.07, 0.23, -0.04), Vector3(0.06, 0.14, 0.04), COLOR_SADDLE, false)
		for end: float in [-0.22, 0.32]:
			var leg := Node3D.new()
			leg.position = Vector3(side * 0.09, 0.48, end)
			figure.add_child(leg)
			Greybox.box(leg, "Leg", Vector3(0, -0.23, 0), Vector3(0.08, 0.48, 0.1), COLOR_COAT.darkened(0.15), false)
			_legs.append(leg)
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.62, 0.4)
	figure.add_child(_tail)
	Greybox.box(_tail, "Tail", Vector3(0, -0.04, 0.18), Vector3(0.07, 0.07, 0.38), COLOR_SADDLE, false)


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	_bite_wait = maxf(_bite_wait - delta, 0.0)
	_bark_wait = maxf(_bark_wait - delta, 0.0)
	_hold_left = maxf(_hold_left - delta, 0.0)
	_cowed_left = maxf(_cowed_left - delta, 0.0)
	_asleep_left = maxf(_asleep_left - delta, 0.0)
	_stagger_left = maxf(_stagger_left - delta, 0.0)

	var move := Vector3.ZERO
	if _asleep_left > 0.0:
		pass
	elif _stagger_left > 0.0:
		_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
		move = _knock
	elif is_biting:
		_face(_player.global_position, delta)
	elif Heat.stars < 2:
		if _flat_distance(exit_point) < 2.0:
			queue_free()
			return
		move = _path_toward(exit_point, PROWL_SPEED)
	elif _cowed_left > 0.0:
		var away := global_position - _player.global_position
		away.y = 0.0
		if away.length() < SCENT_RANGE:
			move = _round_walls(away.normalized()) * RUN_SPEED * 0.8
	else:
		move = _hunt(delta)

	var ground := Vector2(velocity.x, velocity.z).move_toward(Vector2(move.x, move.z), ACCELERATION * 1.5 * delta)
	velocity.x = ground.x
	velocity.z = ground.y
	if not is_on_floor():
		velocity += get_gravity() * delta
	elif is_on_wall() and not move.is_zero_approx() and _wall_ahead(move.normalized()) == Vector3.ZERO:
		# Something low: a kerb, a step, a bench.
		velocity.y = HOP
	if not move.is_zero_approx() and _stagger_left <= 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 12.0 * delta)
	move_and_slide()
	_animate(delta)
	_update_indicator()


## Runs down whoever it can see or smell, and otherwise noses about where
## they were last known to be.
func _hunt(delta: float) -> Vector3:
	if not _has_scent():
		_astray += delta
		if _astray > ASTRAY_TIME and global_position.distance_to(_player.global_position) > ASTRAY_RANGE:
			_astray = 0.0
			global_position = dispatch.dog_arrival()
			reset_physics_interpolation()
			return Vector3.ZERO
		if _flat_distance(dispatch.last_known_position) > SCENT_RANGE * 0.5:
			return _path_toward(dispatch.last_known_position, RUN_SPEED)
		_roam_left -= delta
		if _roam_left <= 0.0 or _flat_distance(_roam) < 1.5:
			_roam_left = 4.0
			_roam = dispatch.last_known_position + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(4.0, SCENT_RANGE * 0.7)
		return _path_toward(_roam, PROWL_SPEED)
	_astray = 0.0
	var distance := _flat_distance(_player.global_position)
	if distance < BARK_RANGE and _bark_wait <= 0.0:
		_bark_wait = BARK_EVERY
		Sfx.play_at(&"bark", global_position, 2.0, randf_range(0.92, 1.08))
		dispatch.report_sighting(_player.global_position, _player.velocity)
	if distance > BITE_RANGE:
		return _path_toward(_player.global_position, RUN_SPEED)
	if _bite_wait <= 0.0 and absf(_player.global_position.y - global_position.y) < BITE_HEIGHT:
		_bite()
	_face(_player.global_position, delta)
	return Vector3.ZERO


func _has_scent() -> bool:
	if _player.vehicle != null or _player.is_riding:
		return false
	return global_position.distance_to(_player.global_position) < SCENT_RANGE or perception.can_see(_player)


func _bite() -> void:
	_bite_wait = BITE_EVERY
	_hold_left = BITE_HOLD
	Sfx.play_at(&"bark", global_position, 2.0, 0.75)
	_player.stun(BITE_HOLD)
	_player.take_damage(BITE_DAMAGE)


## Hurt but alive, it lets go and keeps its distance for a while.
func take_damage(amount: float) -> bool:
	health -= amount
	_stagger_left = STAGGER_TIME
	_hold_left = 0.0
	_cowed_left = COWED_TIME
	Sfx.play_at(&"bark", global_position, 0.0, 1.7)
	return health <= 0.0


## Put to sleep by a dart, which does it no harm.
func doze() -> void:
	_asleep_left = DOZE_TIME
	_hold_left = 0.0


func die(_crime: StringName, _crime_id: int) -> void:
	remove_from_group(&"witnesses")
	remove_from_group(&"police_dogs")
	set_physics_process(false)
	collision_layer = 0
	_indicator.text = ""
	_lie_down(1.0)
	get_tree().create_timer(30.0, false).timeout.connect(queue_free)


func will_talk() -> bool:
	return false


func witness_instant_crime(_crime: StringName, _crime_id: int, _certain := false) -> void:
	pass


func witness_at(_crime: StringName, _crime_id: int, _where: Vector3) -> void:
	pass


func hear_noise(_noise_position: Vector3, _radius: float) -> void:
	pass


## Legs that swing with the ground covered, a head that goes down to follow
## a scent, and a tail.
func _animate(delta: float) -> void:
	_lie_down(1.0 if _asleep_left > 0.0 else 0.0)
	var pace := Vector2(velocity.x, velocity.z).length()
	_stride += pace * delta * 4.2
	var swing := clampf(pace / RUN_SPEED, 0.0, 1.0) * 0.85
	for index in _legs.size():
		# Diagonal pairs at a trot; front and back pairs flat out.
		var phase := PI if index in [1, 2] else 0.0
		if pace > PROWL_SPEED * 1.3:
			phase = PI * 0.85 if index % 2 == 1 else 0.0
		_legs[index].rotation.x = sin(_stride + phase) * swing
	_figure.position.y = absf(sin(_stride)) * 0.08 * swing
	var nose_down := 0.55 if not is_biting and pace > 0.5 and pace < PROWL_SPEED * 1.3 else 0.0
	_head.rotation.x = lerpf(_head.rotation.x, -nose_down, minf(6.0 * delta, 1.0))
	if is_biting:
		_head.rotation.y = sin(Time.get_ticks_msec() * 0.03) * 0.35
	else:
		_head.rotation.y = 0.0
	_tail.rotation.y = sin(Time.get_ticks_msec() * 0.012) * 0.3


func _lie_down(amount: float) -> void:
	_figure.rotation.z = PI / 2 * amount
	_figure.position.x = 0.45 * amount
	_figure.position.y = 0.14 * amount


func _update_indicator() -> void:
	_indicator.text = ""
	if _asleep_left > 0.0:
		_indicator.text = "ASLEEP"
		_indicator.modulate = Color(0.6, 0.8, 1.0)
	elif _cowed_left > 0.0:
		_indicator.text = "BACKING OFF"
		_indicator.modulate = Color(0.6, 0.8, 1.0)
	elif Heat.stars >= 2 and _has_scent():
		_indicator.text = "!"
		_indicator.modulate = Color(1.0, 0.25, 0.2)


## Gas and darts send a dog to sleep where it stands.
func put_to_sleep(_seconds := 0.0) -> Body:
	doze()
	return null


func lure(_point: Vector3) -> bool:
	return false


func hear_steps(_point: Vector3, _reach: float) -> void:
	pass
