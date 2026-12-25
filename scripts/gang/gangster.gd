class_name Gangster
extends Gunman
## Guards a gang's hideout. Anyone who wanders in is told once to leave;
## anyone who stays, has a gun out, or is caught at the stash gets shot at.
## They shoot at the police as well, and the police shoot back. One who has
## their back turned can be put down quietly.

const WARN_TIME := 5.0
const TAKE_DOWN_TIME := 1.6
const HOLD_DISTANCE := 11.0
const PACE := 1.5
const RUN := 4.8
const LINES: Array[String] = ["This is private", "Wrong door, friend", "Nothing for you here"]
## How far off one notices another lying on the ground.
const BODY_RANGE := 11.0
## How far outside the hideout they will chase someone.
const LEASH := 26.0
const TOUGH_HEALTH := 190.0

var hideout: GangHideout
var is_tough := false
## If above zero this is the boss: how much they can take.
var boss_health := 0.0
var is_warning: bool:
	get:
		return _warned > 0.0

var _warned := 0.0


func _ready() -> void:
	add_to_group(&"gangsters")
	# In reach of fists and in earshot of shots, though no use as a witness.
	add_to_group(&"witnesses")
	max_health = TOUGH_HEALTH if is_tough else 100.0
	if boss_health > 0.0:
		is_tough = true
		max_health = boss_health
		color = Color(0.85, 0.83, 0.78)
	gun_damage = 13.0 if is_tough else 9.0
	gun_interval = 0.5 if is_tough else 0.95
	gun_accuracy = 0.55
	gun_range = 20.0
	weapon = &"smg" if is_tough else &"pistol"
	cash_min = 80
	cash_max = 260
	super()
	perception.view_range = 14.0
	var grab := Interactable.create("take them down quietly", TAKE_DOWN_TIME, &"", false, 0.8)
	grab.position = Vector3(0, 0.9, 0.5)
	grab.usable_when = func(player: Player) -> bool:
		return not hideout.is_hostile and not perception.can_see(player)
	grab.completed.connect(func(_who: Player) -> void: put_down())
	add_child(grab)


func _think(delta: float) -> Vector3:
	if not hideout.is_hostile:
		gun_out = false
		return _keep_watch(delta)
	gun_out = true
	_warned = 0.0
	var foes: Array[Node3D] = [_player]
	if _player.is_riding or _player.is_hidden:
		foes.clear()
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		if officer.global_position.distance_to(hideout.global_position) < hideout.radius + LEASH:
			foes.append(officer)
	var foe := _nearest_foe(foes)
	if foe == null:
		if _flat_distance(hideout.last_seen) > 2.0 and hideout.last_seen.distance_to(hideout.global_position) < hideout.radius + LEASH:
			return _path_toward(hideout.last_seen, RUN * 0.7)
		return Vector3.ZERO
	hideout.saw(foe)
	_shoot_at(foe, delta)
	if _flat_distance(foe.global_position) > HOLD_DISTANCE:
		return _path_toward(foe.global_position, RUN)
	return Vector3.ZERO


## Walks the beat, with an eye on who comes in.
func _keep_watch(delta: float) -> Vector3:
	for body: Node3D in get_tree().get_nodes_in_group(&"gang_fallen"):
		if perception.can_see_point(body.global_position + Vector3.UP * 0.4, BODY_RANGE):
			hideout.raise_alarm(self)
			return Vector3.ZERO
	var inside := hideout.holds(_player)
	perception.update(delta, _player, inside)
	if inside and perception.can_see(_player) and (hideout.is_being_robbed(_player) or perception.awareness >= 1.0 and _player.is_armed):
		hideout.raise_alarm(self)
		return Vector3.ZERO
	if perception.awareness < 1.0 and _warned <= 0.0:
		return _walk_beat()
	if not inside:
		_warned = 0.0
		return _walk_beat()
	if _warned <= 0.0:
		_speak(LINES[randi() % LINES.size()])
	_warned += delta
	_face(_player.global_position, delta)
	if _warned > WARN_TIME:
		hideout.raise_alarm(self)
	elif _warned > WARN_TIME * 0.6:
		_speak("Last chance. Out!")
	return Vector3.ZERO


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
	_fall()


func _fall() -> Body:
	var body := super()
	body.found = true  # Nobody who sees them calls the police.
	body.add_to_group(&"gang_fallen")
	remove_from_group(&"gangsters")
	hideout.lost_one()
	return body


func _update_indicator() -> void:
	super()
	if _speech_left <= 0.0 and not is_reloading:
		if hideout.is_hostile:
			_indicator.text = "!"
			_indicator.modulate = Color(1.0, 0.25, 0.2)
		elif perception.awareness <= 0.05 and not is_warning:
			_indicator.text = ""
