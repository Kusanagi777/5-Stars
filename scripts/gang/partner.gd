class_name Partner
extends Gunman
## A partner in crime, called from the phone. They follow the player on
## foot and ride along, keep a gun on anybody about to call the police,
## shoot back at whoever is shooting, and carry some of the loot. When the
## police are close they can be sent off to draw them away.

const SCENE := "res://scenes/gang/partner.tscn"
const PRICE := 200
const DECOY_PRICE := 250
const HEALTH := 220.0
const JOG := 5.2
const RUN := 7.8
const FOLLOW_AT := 3.2
const HURRY_AT := 8.0
## This far behind for this long, they turn up again close by.
const LOST_AT := 45.0
const LOST_TIME := 5.0
const GET_IN_AT := 4.0
const GET_IN_BY := 5.0
## How near a witness has to be to them, and to the player, to be kept
## quiet, and how close they stand.
const COVER_RANGE := 11.0
const COVER_FROM_PLAYER := 16.0
const COVER_STAND := 2.8
## From this many stars they shoot at the police without being shot at.
const SHOOTS_FROM := 3
const STRAY_CHANCE := 0.3
const HEALS := 3.0
const DECOY_TIME := 35.0
const DECOY_NEAR := 110.0
const DECOY_FAR := 190.0
## Seconds before one can be called again after being shot down, and after
## leading the police away.
const DOWN_FOR := 180.0
const LOW_FOR := 75.0

## Game time, in milliseconds, before which nobody will come.
static var _back_at := 0

var is_decoy := false
## Who they are keeping from the phone, or null.
var covering: Civilian

var _riding: Car
var _waited := 0.0
var _behind := 0.0
var _decoy_left := 0.0
var _decoy_to := Vector3.ZERO
var _tell_wait := 0.0
# Where the player has walked lately, oldest first.
var _trail: Array[Vector3] = []


static func find(tree: SceneTree) -> Partner:
	return tree.get_first_node_in_group(&"partners") as Partner


## Why nobody will come now, or nothing.
static func refusal(player: Player) -> String:
	if player.is_riding:
		return "Not now"
	var wait := (_back_at - Time.get_ticks_msec()) / 1000
	return "They are lying low for another %d s" % wait if wait > 0 else ""


## Pays a partner to come. They walk up from the nearest street.
static func call_for(player: Player) -> Partner:
	if refusal(player) != "" or find(player.get_tree()) != null or not Wallet.spend(PRICE):
		return null
	var partner: Partner = (load(SCENE) as PackedScene).instantiate()
	partner.position = _arrival(player) + Vector3.UP * 0.4
	player.get_parent().add_child(partner, true)
	Wallet.changed.emit()
	partner._speak("I am with you")
	return partner


static func _arrival(player: Player) -> Vector3:
	var camera := player.get_viewport().get_camera_3d()
	var spots := Kerb.spots(player.global_position, 10.0, 40.0)
	for spot in spots:
		if camera == null or camera.is_position_behind(spot.at):
			return spot.at
	return spots[-1].at if not spots.is_empty() else player.global_position + player.facing * -2.0


func _ready() -> void:
	add_to_group(&"partners")
	max_health = HEALTH
	gun_accuracy = 0.55
	gun_damage = 24.0
	gun_interval = 0.6
	magazine_size = 12
	look = &"civilian_b"
	color = Color(0.16, 0.3, 0.36)
	super()


func _physics_process(delta: float) -> void:
	health = minf(health + HEALS * delta, max_health)
	if _riding == null:
		super(delta)
		return
	# Along for the ride, with the window down.
	if not is_instance_valid(_riding) or _player.vehicle != _riding:
		_get_out()
		return
	global_position = _riding.global_position
	rotation.y = _riding.rotation.y
	_gun_wait = maxf(_gun_wait - delta, 0.0)
	_since_shot += delta
	_reload_left = maxf(_reload_left - delta, 0.0)
	if is_reloading == false and rounds <= 0:
		rounds = magazine_size
	var foe := _nearest_foe(_foes())
	if foe != null:
		_shoot_at(foe, delta)


func _think(delta: float) -> Vector3:
	gun_out = false
	if is_decoy:
		return _lead_away(delta)
	_leave_trail()
	if _player.vehicle != null:
		return _get_to_car(delta)
	_waited = 0.0
	var foe := _nearest_foe(_foes())
	if foe != null:
		covering = null
		gun_out = true
		_shoot_at(foe, delta)
		return _path_toward(_player.global_position, RUN) if _flat_distance(_player.global_position) > 14.0 else Vector3.ZERO
	covering = _loose_tongue()
	if covering != null:
		gun_out = true
		covering.covered_left = 0.3
		_face(covering.global_position, delta)
		if _speech_left <= 0.0 and randf() < delta * 0.4:
			_speak("Phone down!")
		if _flat_distance(covering.global_position) > COVER_STAND:
			return _path_toward(covering.global_position, JOG)
		return Vector3.ZERO
	return _keep_up(delta)


func _keep_up(delta: float) -> Vector3:
	var distance := _flat_distance(_player.global_position)
	_behind = _behind + delta if distance > LOST_AT else 0.0
	if _behind > LOST_TIME and not _trail.is_empty():
		_behind = 0.0
		global_position = _trail[0] + Vector3.UP * 0.2
		reset_physics_interpolation()
		return Vector3.ZERO
	if distance < FOLLOW_AT:
		return Vector3.ZERO
	return _path_toward(_player.global_position, RUN if distance > HURRY_AT or _player.is_sprinting else JOG)


## Remembers the last dozen or so metres the player walked, to turn up on.
func _leave_trail() -> void:
	if _player.vehicle != null or _player.is_riding or not _player.is_on_floor():
		return
	if _trail.is_empty() or _trail[-1].distance_to(_player.global_position) > 2.0:
		_trail.append(_player.global_position)
		if _trail.size() > 7:
			_trail.pop_front()


## Anyone they would shoot at: police in a real chase or already firing,
## and a gang that has turned on them.
func _foes() -> Array[Node3D]:
	var foes: Array[Node3D] = []
	if not _player.is_surrendering and Heat.stars >= 2:
		for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
			if officer.is_shooting or Heat.stars >= SHOOTS_FROM and officer.state == State.CHASE:
				foes.append(officer)
	for gangster: Gangster in get_tree().get_nodes_in_group(&"gangsters"):
		if gangster.hideout.is_hostile:
			foes.append(gangster)
	return foes


## The nearest witness on their way to the phone who can be stopped.
func _loose_tongue() -> Civilian:
	var best: Civilian
	var best_distance := COVER_RANGE
	for civilian: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		if not civilian.is_reporting or civilian.global_position.distance_to(_player.global_position) > COVER_FROM_PLAYER:
			continue
		var distance := global_position.distance_to(civilian.global_position)
		if distance < best_distance and _clear_shot(civilian):
			best = civilian
			best_distance = distance
	return best


func _get_to_car(delta: float) -> Vector3:
	_waited += delta
	var near := _flat_distance(_player.vehicle.global_position) < GET_IN_AT and absf(_player.vehicle.speed) < 6.0
	if near or _waited > GET_IN_BY:
		_riding = _player.vehicle
		visible = false
		collision_layer = 0
		covering = null
		if near:
			Sfx.play_at(&"click", global_position)
		return Vector3.ZERO
	return _path_toward(_player.vehicle.global_position, RUN)


func _get_out() -> void:
	var side := _player.global_position
	if is_instance_valid(_riding):
		# The passenger's side, if there is room to stand there.
		var across := _riding.global_position * 2.0 - _player.global_position
		across.y = _player.global_position.y
		var query := PhysicsRayQueryParameters3D.create(_riding.global_position + Vector3.UP, across + Vector3.UP, 1)
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			side = across
	_riding = null
	_waited = 0.0
	_trail.clear()
	global_position = side + Vector3.UP * 0.3
	velocity = Vector3.ZERO
	visible = true
	collision_layer = 4
	reset_physics_interpolation()


## Sends them off with the police behind them. Returns false, and charges
## nothing, if it makes no sense now.
func draw_away() -> bool:
	if decoy_refusal() != "" or not Wallet.spend(DECOY_PRICE):
		return false
	if _riding != null:
		_get_out()
	is_decoy = true
	covering = null
	_decoy_left = DECOY_TIME
	var spots := Kerb.spots(_player.global_position, DECOY_NEAR, DECOY_FAR)
	_decoy_to = spots[randi() % spots.size()].at if not spots.is_empty() \
		else _player.global_position + _player.facing * -DECOY_NEAR
	_speak("Over here!")
	get_tree().call_group(&"hud", &"say", "They are drawing the police off. Stay out of sight and go the other way", 6.0)
	return true


func decoy_refusal() -> String:
	if is_decoy:
		return "They are already at it"
	return "Nobody is after you" if Heat.stars < 2 else ""


## Makes a noise and keeps moving, so that police who have lost the player
## come here instead.
func _lead_away(delta: float) -> Vector3:
	gun_out = true
	_decoy_left -= delta
	_tell_wait -= delta
	if _decoy_left <= 0.0 or Heat.stars < 2:
		_go_home(LOW_FOR)
		return Vector3.ZERO
	if _tell_wait <= 0.0:
		_tell_wait = 1.0
		var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
		if dispatch != null and not dispatch.player_spotted:
			dispatch.last_known_position = global_position
			dispatch.last_known_heading = Vector3(velocity.x, 0.0, velocity.z)
		if fmod(_decoy_left, 6.0) < 1.0:
			Sfx.play_at(&"shot", global_position)
	return _path_toward(_decoy_to, RUN) if _flat_distance(_decoy_to) > 3.0 else Vector3.ZERO


## Off home, and out of the player's pay.
func dismiss() -> void:
	_go_home(0.0)


func _go_home(rest: float) -> void:
	_back_at = Time.get_ticks_msec() + int(rest * 1000.0)
	remove_from_group(&"partners")
	Wallet.changed.emit()
	queue_free()


## A shot meant for the player that went wide.
func stray_shot(from: Officer, damage: float) -> void:
	if visible and _riding == null and randf() < STRAY_CHANCE and from.global_position.distance_to(global_position) < from.gun_range:
		hit_by(damage)


func _fall() -> Body:
	var body := super()
	body.found = true
	_go_home(DOWN_FOR)
	get_tree().call_group(&"hud", &"warn", "Your partner is down", 5.0)
	return body


func _update_indicator() -> void:
	super()
	if _speech_left <= 0.0 and not is_reloading:
		_indicator.font_size = 64
		_indicator.outline_size = 14
		_indicator.text = "PARTNER"
		_indicator.modulate = Color(0.5, 0.9, 0.75)
