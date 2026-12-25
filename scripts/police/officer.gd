class_name Officer
extends CharacterBody3D
## A police officer on foot. Walks a beat at one star and reports any crime
## they see at once. From two stars they run to the player's last known
## position, chase on sight, and arrest by staying within reach. From three
## stars they also fire tasers, or their guns if the player is armed.
## Armed response officers, sent from four stars, are tougher and shoot
## whether the player is armed or not. At five stars every officer does.
##
## Officers work together. In a chase one runs straight at the player while
## the others swing out to either side and aim ahead of where the player is
## running. In a gunfight they keep their distance and duck behind something
## to reload. When the player is lost each officer searches their own slice
## of ground, starting the way the player was heading and spreading out.

enum State { PATROL, RESPOND, CHASE, SEARCH, LEAVE, INVESTIGATE }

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
@export var max_health := 150.0
@export var gun_range := 22.0
@export var gun_damage := 15.0
@export var gun_interval := 0.9
## Chance to hit at point-blank range; it falls away with distance.
@export var gun_accuracy := 0.75
## Shots before the officer has to stop and reload.
@export var magazine_size := 8
@export var reload_time := 2.2
## Seconds spent looking around where a noise came from.
@export var investigate_time := 4.0
@export var cash_min := 60
@export var cash_max := 150

const UNIFORM_COLOR := Color(0.08, 0.12, 0.35)
const GUARD_COLOR := Color(0.45, 0.4, 0.3)
const GUARD_HEALTH := 120.0
const ARMED_RESPONSE_COLOR := Color(0.1, 0.1, 0.1)
const ARMED_RESPONSE_HEALTH := 300.0
const ARMED_RESPONSE_DAMAGE := 20.0
const ARMED_RESPONSE_INTERVAL := 0.45
const ARMED_RESPONSE_MAGAZINE := 20
## Flankers swing this far out to the side of the player.
const FLANK_OFFSET := 6.0
## Closer than this everyone just runs straight in.
const FLANK_MIN_DISTANCE := 7.0
## Most seconds ahead of a running player a flanker aims.
const LEAD_TIME := 1.5
## An officer trading shots with an armed player holds at this distance.
const STAND_OFF_DISTANCE := 10.0
## How far an officer will go to get behind something while reloading.
const COVER_DISTANCES: Array[float] = [3.0, 6.0]
## Insults an officer on the beat puts up with before making an arrest,
## and how long before they have forgotten about it.
const PATIENCE := 3
const FORGIVES := 30.0
const SPEECH_TIME := 2.8
const WARNINGS: Array[String] = ["Move along", "Last warning"]
## Metres a second the searched area grows by, up to the limit.
const SEARCH_GROWTH := 0.8
const SEARCH_MAX_RADIUS := 40.0
## Slices the ground round the last known position is split into.
const SEARCH_SECTORS := 6

## Seconds a hit stops an officer moving and shooting.
const STAGGER_TIME := 0.4
## Seconds between looks round for a gang to shoot at.
const RIVAL_EVERY := 0.35
## How much of an officer's aim is left against someone behind cover.
const COVER_HIT_CHANCE := 0.15
## A point further than this from the navigation mesh is off it.
const OFF_MESH := 4.0
## Someone who fits no part of the description is only known by their
## face, from this close.
const FACE_RANGE := 6.0
## A guard watches anyone sneaking or with a gun out inside this distance,
## walks after them to stay this close, and gives an armed one this long
## to put it away before calling it in.
const SHADOW_RANGE := 12.0
const SHADOW_KEEP := 4.0
const SHADOW_MEMORY := 3.0
const CHALLENGE_TIME := 4.0
## How far a guard will come when staff shout.
const STAFF_CALL_RANGE := 30.0
## How far ahead an officer off the navigation mesh feels for a wall, and
## how long they keep to one side of it once they have picked.
const FEEL_AHEAD := 2.2
const SIDE_TIME := 2.5
## Seconds of getting nowhere before they try the other way round.
const STALL_TIME := 1.2
## Off the mesh, an officer further than this from where they are going
## follows the streets there, looking the way up again every so often.
const STREET_FROM := 22.0
const STREET_EVERY := 2.0
const ACCELERATION := 18.0
const KNOCK_DECAY := 10.0
## A push harder than this from in front, as from a bat, floors them.
const KNOCK_DOWN := 4.0
## Seconds to choke somebody out from behind.
const CHOKE_TIME := 2.2
## How long someone put to sleep stays down, unless a friend finds them.
const SLEEP_TIME := 90.0
const WAKE_BY_FRIEND := 4.0
## A dart anywhere but the head takes this long to work.
const DART_TIME := 3.5
## The moment between being sure of what they see and calling it in. Put
## them down inside it and nobody hears a word.
const SPOT_TIME := 0.8
const HOLD_UP_RANGE := 6.5
## How near the gun has to stay to keep their hands up, and how long they
## wait once it is gone before they do something about it.
const HOLD_UP_KEEPS := 14.0
const HOLD_UP_UNWATCHED := 5.0
const QUESTION_TIME := 1.0
## Nobody is arrested by an officer standing further below them than this.
const ARREST_HEIGHT := 2.2
## Below a player on a roof an officer stands this far out from the foot
## of a way down, or this far round the building if there is none, and
## this far from the next officer.
const POST_OUT := 5.0
const POST_ROUND := 14.0
const POST_APART := 2.5
const CLOSE_BY := 2.5
## Seconds between looks for a new path round the buildings.
const ROUND_EVERY := 1.5
## The hop that takes an officer over something low.
const VAULT_SPEED := 5.0
## Armed response climbs after the player, this fast, one at a time.
const CLIMB_FROM_STARS := 4
const LADDER_SPEED := 1.6
const LADDER_ROOM := 3.0
const LADDER_STEP_IN := 0.9
const LADDER_OVER := 0.4
## Knocked off from higher than this, an officer is slow to get up.
const LADDER_FALL := 2.5
const LADDER_FALL_TIME := 3.5
## The deepest drop an officer walks off, up on a roof.
const ROOF_DROP := 1.2
## Seconds at the edge, with the player across a gap, before going back
## down to come up after them again.
const EDGE_TIME := 6.0
## Seconds spent looking round at the sound of footsteps.
const TURN_TIME := 2.2
## From this sure, someone who loses sight of the player goes to look.
const GLIMPSE := 0.5
const CURIOUS_LINES: Array[String] = ["What was that?", "Huh?", "Who is there?", "Did you hear that?"]

## True while out cold. The body on the ground stands in for them.
var is_asleep := false
## True while they stand with their hands up and a gun at their back.
var is_held_up := false
## True for those a dart to the body, gas or a gun in the back will not
## stop: they are armoured, masked and trained for it.
var gas_proof: bool:
	get:
		return _is_hardened()
var _questioned := false
var _held_unwatched := 0.0
var _dart_left := 0.0
var _spot_left := -1.0
var _turn_left := 0.0
var _turn_point := Vector3.ZERO
var _glimpse_point := Vector3.ZERO
var _awareness_was := 0.0
var _was_groups: Array[StringName] = []
var _layer := 0
var _grab: Interactable
var _grab_time := 0.0
var _knock := Vector3.ZERO
var _insults := 0
var _insult_left := 0.0
var _speech := ""
var _speech_left := 0.0
var _stagger_left := 0.0
var _dazed_left := 0.0
# The ladder being climbed and which way, and the one that led up here.
var _way: Ladder
var _going_up := false
var _came_by: Ladder
# The path round the buildings being followed, and where it goes.
var _round := PackedVector2Array()
var _round_target := Vector3.INF
var _round_wait := 0.0
var _edge_time := 0.0
var dispatch: PoliceDispatch
## Set by dispatch. Decides this officer's side in a chase and their slice
## of a search, so that officers spread out instead of bunching up.
var squad_index := 0
## True while the officer is behind something, or heading there, to reload.
var in_cover: bool:
	get:
		return _has_cover and is_reloading
## Beat to walk at one star, in world space, in a loop.
var waypoints := PackedVector3Array()
## Reinforcements walk off the map when the heat dies down.
var is_reinforcement := false
## Armed response: body armour, a rifle, and no tasers.
var is_armed_response := false
## A private security guard: keeps to their rounds, reports what they see,
## and goes after the player only on sight. Not part of the police response.
var is_guard := false
## A guard of something worth a lot: a rifle, and leave to use it.
var is_armed_guard := false
var exit_point := Vector3.ZERO
var state := State.PATROL
## How close this officer is to completing an arrest, from 0 to 1.
var arrest_progress := 0.0
var is_aiming_taser: bool:
	get:
		return _taser_aim > 0.0
var is_shooting: bool:
	get:
		return _since_shot < 1.5
var health := 0.0
var rounds := 0
var is_reloading: bool:
	get:
		return _reload_left > 0.0

var _waypoint_index := 0
var _lost_time := 0.0
var _search_origin := Vector3.ZERO
var _search_point := Vector3.ZERO
var _search_time := 0.0
var _search_elapsed := 0.0
var _cover_point := Vector3.ZERO
var _has_cover := false
var _taser_aim := 0.0
var _taser_wait := 0.0
var _weapon_report_wait := 0.0
var _gun_wait := 0.0
var _reload_left := 0.0
var _model: CharacterModel
var _since_shot := INF
var _investigate_point := Vector3.ZERO
var _investigate_left := 0.0
var _player: Player
var _street := PackedInt32Array()
var _street_wait := 0.0
var _side := 0.0
var _shadow_left := 0.0
var _shadow_point := Vector3.ZERO
## Seconds a guard has been telling the player to put a gun away.
var challenge := 0.0
var _side_left := 0.0
var _rival: Node3D
var _rival_wait := 0.0
var _stalled := 0.0
var _stall_from := Vector3.ZERO

@onready var perception: Perception = $Eyes
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _indicator: Label3D = $Indicator


func _ready() -> void:
	add_to_group(&"officers")
	add_to_group(&"witnesses")
	health = max_health
	rounds = magazine_size
	_model = CharacterModel.create(&"police", CharacterModel.outfit(UNIFORM_COLOR))
	_model.walk = &"Walk_Formal"  # The measured pace of someone on the beat.
	add_child(_model)
	_add_grab("choke them out", CHOKE_TIME, &"assault")


## Lets the player deal with them from behind: put them out, or, with
## their hands up, ask them what they know first.
func _add_grab(words: String, seconds: float, crime := &"") -> void:
	_grab_time = seconds
	_grab = Interactable.create(words, seconds, crime, false, 0.8)
	_grab.position = Vector3(0, 0.9, 0.5)
	_grab.usable_when = func(player: Player) -> bool:
		return is_held_up or (_can_be_grabbed() and not perception.can_see(player))
	_grab.dynamic_prompt = func(_who: Player) -> String:
		return "question them" if is_held_up and not _questioned else words
	_grab.completed.connect(func(_who: Player) -> void:
		if is_held_up and not _questioned:
			_questioned = true
			_grab.hold_time = _grab_time
			get_tree().call_group(&"hud", &"say", Stealth.interrogate(self), 6.0)
		else:
			Sfx.play_at(&"punch", global_position, -6.0)
			put_to_sleep())
	add_child(_grab)


func _is_hardened() -> bool:
	return is_armed_response or is_armed_guard


## True unless they are after the player already.
func _can_be_grabbed() -> bool:
	return state != State.CHASE


## True while they have nothing on their mind but the beat.
func _is_calm() -> bool:
	return state in [State.PATROL, State.INVESTIGATE]


## True while they are after the player.
func is_alert() -> bool:
	return state == State.CHASE


func is_curious() -> bool:
	return state in [State.INVESTIGATE, State.SEARCH, State.RESPOND]


## What their body looks like: its colour, and the kind of figure.
func _body_look() -> Array:
	if is_guard:
		return [GUARD_COLOR, &"police"]
	return [ARMED_RESPONSE_COLOR if is_armed_response else UNIFORM_COLOR, &"police"]


## A sound worth a look: they walk over to it. Returns false if they have
## better things to do.
func lure(point: Vector3) -> bool:
	if is_asleep or is_held_up or state != State.PATROL:
		return false
	state = State.INVESTIGATE
	_investigate_point = point
	_investigate_left = investigate_time
	if _speech_left <= 0.0:
		_speak(CURIOUS_LINES.pick_random())
	return true


## Footsteps close behind make them look round.
func hear_steps(point: Vector3, reach: float) -> void:
	if is_asleep or is_held_up or not _is_calm() or global_position.distance_to(point) > reach:
		return
	if perception.can_see_point(point + Vector3.UP, reach):
		return  # They are looking that way already.
	_turn_point = point
	_turn_left = TURN_TIME


## Out cold, without a mark on them. They come round after a while, sooner
## if a friend finds them, and then they have something to say about it.
func put_to_sleep(seconds := SLEEP_TIME) -> Body:
	if is_asleep or health <= 0.0 or is_queued_for_deletion():
		return null
	_went_quiet()
	is_asleep = true
	is_held_up = false
	_dart_left = 0.0
	_spot_left = -1.0
	_was_groups.clear()
	for group in get_groups():
		if not String(group).begins_with("_"):
			_was_groups.append(group)
			remove_from_group(group)
	_layer = collision_layer
	collision_layer = 0
	visible = false
	velocity = Vector3.ZERO
	set_physics_process(false)
	if _grab != null:
		_grab.enabled = false
	var looks := _body_look()
	var body := Body.create_captive(looks[0], Heat.new_crime_id(), Heat.new_crime_id(), looks[1])
	body.wake_left = seconds
	body.sleeper = self
	get_parent().add_child(body)
	body.global_transform = global_transform
	return body


## Back on their feet where the body lay.
func wake_up(at: Vector3, was_found: bool) -> void:
	is_asleep = false
	for group in _was_groups:
		add_to_group(group)
	collision_layer = _layer
	global_position = at
	visible = true
	health = max_health
	perception.awareness = 0.0
	_awareness_was = 0.0
	if _grab != null:
		_grab.enabled = true
		_grab.hold_time = _grab_time
	_questioned = false
	set_physics_process(true)
	daze(2.0)
	_woke(was_found)


## What they do about having been put out.
func _woke(was_found: bool) -> void:
	state = State.LEAVE if is_reinforcement else State.PATROL
	_speak("Someone jumped me!")
	if not was_found and _player != null:
		Heat.report_crime(&"assault", Heat.new_crime_id(), global_position)


## Somebody on the beat has stopped answering. The others will wonder.
func _went_quiet() -> void:
	if not is_guard and dispatch != null and _is_calm():
		dispatch.officer_quiet(global_position)


## Hit by a tranquilliser dart. In the head it works at once; anywhere
## else it takes a few seconds, and does nothing through armour.
func dart(in_head: bool) -> void:
	if is_asleep:
		return
	if in_head:
		put_to_sleep()
	elif _is_hardened():
		_model.flinch()
		_speak("Something hit my vest")
	else:
		_model.flinch()
		_dart_left = DART_TIME if _dart_left <= 0.0 else _dart_left


## The moment before they call it in. Returns true once it is up; anything
## that stops them seeing the player first starts it again.
func _spotted(delta: float) -> bool:
	if _spot_left < 0.0:
		_spot_left = SPOT_TIME
		_player.combat.start_reflex(self)
		if _speech_left <= 0.0:
			_speak("Hey! You!")
	_spot_left -= delta
	if _spot_left > 0.0:
		return false
	_spot_left = -1.0
	return true


## Keeps track of where the player was last glimpsed. Someone half sure
## who loses sight of them goes over to look.
func _note_glimpse() -> void:
	var sure := perception.awareness
	if sure > _awareness_was:
		_glimpse_point = _player.global_position
	elif sure < _awareness_was and sure >= GLIMPSE and sure < 1.0:
		lure(_glimpse_point)
	_awareness_was = sure


## True if the player has a gun on them from behind and close by.
func _gun_at_back() -> bool:
	if _grab == null or not _player.is_aiming or not _player.combat.is_armed or _player.vehicle != null or _is_hardened():
		return false
	if not _can_be_grabbed() or _flat_distance(_player.global_position) > HOLD_UP_RANGE:
		return false
	var camera := get_viewport().get_camera_3d()
	var chest := global_position + Vector3.UP * 1.2
	if camera == null or (-camera.global_basis.z).dot(camera.global_position.direction_to(chest)) < 0.97:
		return false
	return not perception.can_see(_player) and _open_to_player(chest)


func _open_to_player(from: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, _player.get_aim_point(), 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Everything that being sneaked up on does to them: a dart taking hold,
## and standing with their hands up. Returns true while they can do
## nothing else.
func _update_sneaked(delta: float) -> bool:
	if _dart_left > 0.0:
		_dart_left -= delta
		if _dart_left <= 0.0:
			put_to_sleep()
			return true
	if not is_held_up:
		if not _gun_at_back():
			return false
		is_held_up = true
		_questioned = false
		_held_unwatched = 0.0
		_grab.hold_time = QUESTION_TIME
		perception.awareness = 0.0
		_spot_left = -1.0
		arrest_progress = 0.0
		_speak("Don't shoot!")
		Sfx.play_at(&"hurt", global_position, -8.0, 1.2)
	var watched: bool = _player.combat.is_armed and _flat_distance(_player.global_position) < HOLD_UP_KEEPS \
		and _open_to_player(global_position + Vector3.UP * 1.2)
	_held_unwatched = 0.0 if watched else _held_unwatched + delta
	if _held_unwatched > HOLD_UP_UNWATCHED:
		is_held_up = false
		_grab.hold_time = _grab_time
		_held_broke()
		return false
	_speech_left = maxf(_speech_left - delta, 0.0)
	velocity.x = 0.0
	velocity.z = 0.0
	if not is_on_floor():
		velocity += get_gravity() * delta
	move_and_slide()
	_model.hold_gun(false)
	_model.move(0.0, delta, false, false, false, false, false, true)
	_indicator.font_size = 56
	_indicator.outline_size = 14
	_indicator.text = _speech if _speech_left > 0.0 else "HANDS UP"
	_indicator.modulate = Color.WHITE
	return true


## Left alone with their hands up for too long, they call it in.
func _held_broke() -> void:
	_speak("Suspect is armed!")
	Heat.report_crime(&"assault", Heat.new_crime_id(), _player.global_position)


## Turns this officer into a security guard. An armed one carries a rifle
## and is as hard to put down as armed response.
func make_guard(armed := false) -> void:
	is_guard = true
	is_armed_guard = armed
	add_to_group(&"guards")
	max_health = ARMED_RESPONSE_HEALTH if armed else GUARD_HEALTH
	health = max_health
	if armed:
		gun_damage = ARMED_RESPONSE_DAMAGE
		gun_interval = ARMED_RESPONSE_INTERVAL
		magazine_size = ARMED_RESPONSE_MAGAZINE
		rounds = magazine_size
	_model.tint(CharacterModel.outfit(GUARD_COLOR))


## Turns this officer into an armed response officer.
func make_armed_response() -> void:
	is_armed_response = true
	max_health = ARMED_RESPONSE_HEALTH
	health = max_health
	gun_damage = ARMED_RESPONSE_DAMAGE
	gun_interval = ARMED_RESPONSE_INTERVAL
	magazine_size = ARMED_RESPONSE_MAGAZINE
	rounds = magazine_size
	_model.tint(CharacterModel.outfit(ARMED_RESPONSE_COLOR))


## An officer who sees a crime that happens in an instant reports it at once.
func witness_instant_crime(crime: StringName, crime_id: int, certain := false) -> void:
	if is_held_up or is_asleep:
		return
	if _player != null and (certain or perception.can_see(_player)):
		Heat.report_crime(crime, crime_id, _player.global_position)


## Something wrong has happened somewhere, whoever did it.
func witness_at(crime: StringName, crime_id: int, where: Vector3) -> void:
	if not is_held_up and not is_asleep and perception.can_see_point(where, perception.view_range):
		Heat.report_crime(crime, crime_id, where)


## Officers on the beat go and look at where a loud noise came from.
func hear_noise(noise_position: Vector3, radius: float) -> void:
	if state == State.PATROL and global_position.distance_to(noise_position) <= radius:
		state = State.INVESTIGATE
		_investigate_point = noise_position
		_investigate_left = investigate_time


## Returns true if this killed them. The attacker then calls `die`.
## Pushed by a blow. Takes effect while staggered.
func shove(push: Vector3) -> void:
	_knock = push
	if _model != null and push.length() > KNOCK_DOWN and push.dot(global_basis.z) > 0.0:
		var down := _model.knock_down()
		_stagger_left = maxf(_stagger_left, down)
		_dazed_left = maxf(_dazed_left, down)
		_gun_wait = maxf(_gun_wait, down)
		_taser_aim = 0.0
		arrest_progress = 0.0


func take_damage(amount: float) -> bool:
	health -= amount
	is_held_up = false
	_model.flinch()
	_stagger_left = maxf(_stagger_left, STAGGER_TIME)
	_gun_wait = maxf(_gun_wait, STAGGER_TIME)
	_taser_aim = 0.0
	Sfx.play_at(&"hurt", global_position)
	return health <= 0.0


## Blind and helpless for a while: a flash in the eyes, or a shock.
func daze(seconds: float) -> void:
	_dazed_left = maxf(_dazed_left, seconds)
	_stagger_left = maxf(_stagger_left, seconds)
	_gun_wait = maxf(_gun_wait, seconds)
	_taser_aim = 0.0
	arrest_progress = 0.0
	perception.blind(seconds)
	_model.flinch()


func die(crime: StringName, crime_id: int) -> void:
	_went_quiet()
	_leave_body(UNIFORM_COLOR, crime, crime_id)


## Shot by someone other than the player, which is nothing the player can
## be blamed for.
func hit_by(damage: float) -> void:
	if health > 0.0 and take_damage(damage):
		_fall()


## Goes down, leaving a body that nobody has to report.
func _fall() -> Body:
	var looks := _body_look()
	var body := _leave_body(looks[0], &"assault", Heat.new_crime_id(), looks[1])
	body.found = true
	return body


func _leave_body(color: Color, crime: StringName, crime_id: int, kind := &"police") -> Body:
	health = 0.0
	if kind == &"police":
		color = _body_look()[0]
	var body := Body.create(color, crime, crime_id, randi_range(cash_min, cash_max), kind)
	body.pockets = _pockets()
	get_parent().add_child(body)
	body.global_transform = global_transform
	# Thrown the way whatever killed them was going, or crumpling on the spot.
	body.go_limp(get_meta(&"impact", velocity * 0.5))
	queue_free()
	return body


## What might be found on them, as a table in `Catalogue.FINDS`.
func _pockets() -> StringName:
	if is_armed_response or is_armed_guard:
		return &"armed_response"
	return &"guard" if is_guard else &"officer"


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
	if dispatch == null:
		# Guards are hired by their building, not sent by dispatch.
		dispatch = get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
		if dispatch == null:
			return
	if _update_sneaked(delta):
		return

	var wanted := Heat.stars >= 2
	var sees_player := perception.can_see(_player) and _recognises()
	_taser_wait = maxf(_taser_wait - delta, 0.0)
	_gun_wait = maxf(_gun_wait - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_left = 0.0
			rounds = magazine_size
	_since_shot += delta
	_speech_left = maxf(_speech_left - delta, 0.0)
	_insult_left = maxf(_insult_left - delta, 0.0)
	if state != State.CHASE:
		arrest_progress = 0.0
		_taser_aim = 0.0

	var move := Vector3.ZERO
	var rival := _find_rival(delta)
	match int(state) if rival == null else -1:
		-1:
			_shoot_at(rival, delta)
		State.PATROL:
			move = _patrol(delta, wanted)
		State.RESPOND:
			if not wanted:
				stand_down()
			elif sees_player:
				state = State.CHASE
			elif is_guard:
				move = _walk_beat()  # A guard does not leave their post to search.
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
		State.INVESTIGATE:
			move = _investigate(delta, wanted)
		State.LEAVE:
			if wanted:
				state = State.RESPOND
			elif _flat_distance(exit_point) < 1.5:
				queue_free()
			else:
				move = _path_toward(exit_point, respond_speed)
	if rival == null and not is_guard:
		move = _roof_move(move, wanted, delta)

	# Being hit stops an officer in their tracks for a moment.
	_stagger_left = maxf(_stagger_left - delta, 0.0)
	if _stagger_left > 0.0:
		_knock = _knock.move_toward(Vector3.ZERO, KNOCK_DECAY * delta)
		move = _knock
	# Officers build up speed and slow down rather than snapping between them.
	var ground := Vector2(velocity.x, velocity.z).move_toward(Vector2(move.x, move.z), ACCELERATION * delta)
	velocity.x = ground.x
	velocity.z = ground.y
	if _way != null:
		_climb_way(delta)
	elif not is_on_floor():
		velocity += get_gravity() * delta
	if not move.is_zero_approx() and _way == null:
		rotation.y = lerp_angle(rotation.y, atan2(-move.x, -move.z), 10.0 * delta)
	move_and_slide()
	_model.hold_gun(is_shooting or is_reloading, &"rifle" if is_armed_response or is_armed_guard else &"pistol")
	_model.move(Vector2(velocity.x, velocity.z).length(), delta, is_shooting, false, false, is_shooting,
		arrest_progress > 0.0 or _way != null)
	_update_indicator()


## A gang in the middle of a shooting is trouble enough for any officer who
## is not already after the player. The nearest of them in view, or null.
func _find_rival(delta: float) -> Node3D:
	if state == State.CHASE or is_guard:
		return null
	_rival_wait -= delta
	if _rival_wait <= 0.0:
		_rival_wait = RIVAL_EVERY
		_rival = null
		var best := gun_range
		for gangster: Gangster in get_tree().get_nodes_in_group(&"gangsters"):
			var distance := global_position.distance_to(gangster.global_position)
			if not gangster.hideout.is_hostile or distance > best:
				continue
			var query := PhysicsRayQueryParameters3D.create(perception.global_position, gangster.global_position + Vector3.UP * 1.3, 1)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				_rival = gangster
				best = distance
	if not is_instance_valid(_rival) or _rival.is_queued_for_deletion():
		_rival = null
	return _rival


## True if this officer would know the player for the suspect. Police
## hunt a description: anyone dressed as reported or in the reported car
## is picked out across the street, but a suspect who has changed both is
## only known up close, by doing something criminal, or by an officer who
## never lost sight of them. Up close it is the face they know, so someone
## whose face was never seen gets by, unless it is still covered.
func _recognises() -> bool:
	if Heat.fits_description or Heat.active_crime != &"" or state == State.CHASE or _player.is_armed:
		return true
	return (Heat.known_face or Loadout.face_covered) and _flat_distance(_player.global_position) < FACE_RANGE


func _patrol(delta: float, wanted: bool) -> Vector3:
	_patrol_watch(delta, wanted)
	if state != State.PATROL:
		return Vector3.ZERO
	if _turn_left > 0.0:
		_turn_left -= delta
		_face(_turn_point, delta)
		return Vector3.ZERO
	if is_guard and _shadow(delta):
		if _flat_distance(_shadow_point) > SHADOW_KEEP:
			return _path_toward(_shadow_point, patrol_speed)
		_face(_shadow_point, delta)
		return Vector3.ZERO
	return _walk_beat()


## A guard's eye for trouble before it starts. Someone creeping about, or
## with a gun in their hand, is watched and followed round the shop; an
## armed one is told to put it away and reported if they do not. Returns
## true while the guard has left the beat to do it.
func _shadow(delta: float) -> bool:
	var armed: bool = _player.combat.is_armed
	# Nobody wonders what someone in work clothes is doing down there.
	var suspect: bool = armed or (_player.is_crouching and not Loadout.ITEMS[Loadout.costume].get("belongs", false))
	if suspect and _player.vehicle == null and _flat_distance(_player.global_position) < SHADOW_RANGE and perception.can_see(_player):
		_shadow_left = SHADOW_MEMORY
		_shadow_point = _player.global_position
		challenge = challenge + delta if armed else 0.0
		if challenge >= CHALLENGE_TIME:
			challenge = 0.0
			Heat.report_crime(&"visible_weapon", Heat.new_crime_id(), _player.global_position)
	else:
		_shadow_left -= delta
		challenge = 0.0
	return _shadow_left > 0.0


## An officer walking the beat has a moment for the public.
func will_talk() -> bool:
	return state == State.PATROL


func greeted() -> void:
	_speak("Stay out of trouble")


## Officers take a couple of insults, and then make something of it.
func taunted() -> void:
	_insults = _insults + 1 if _insult_left > 0.0 else 1
	_insult_left = FORGIVES
	if _insults < PATIENCE:
		_speak(WARNINGS[_insults - 1])
		return
	_insults = 0
	_speak("Right, that is it!")
	Heat.report_crime(&"insulting_officer", Heat.new_crime_id(), _player.global_position)


func _speak(line: String) -> void:
	_speech = line
	_speech_left = SPEECH_TIME


## Staff have shouted: a guard on the beat goes to see.
func staff_alarm(where: Vector3) -> void:
	if is_guard and state == State.PATROL and global_position.distance_to(where) <= STAFF_CALL_RANGE:
		state = State.INVESTIGATE
		_investigate_point = where
		_investigate_left = investigate_time


func _walk_beat() -> Vector3:
	if waypoints.is_empty():
		return Vector3.ZERO
	if _flat_distance(waypoints[_waypoint_index]) < 1.0:
		_waypoint_index = (_waypoint_index + 1) % waypoints.size()
	return _path_toward(waypoints[_waypoint_index], patrol_speed)


## What an officer who is not yet chasing anyone looks out for. Switches to
## RESPOND if the player is, or becomes, wanted.
func _patrol_watch(delta: float, wanted: bool) -> Vector3:
	# On the beat an officer is a witness like anyone else, but with a radio:
	# what they see is reported the moment they are sure of it.
	# A heavy weapon on show is suspicious in itself.
	_weapon_report_wait = maxf(_weapon_report_wait - delta, 0.0)
	var armed := Loadout.carrying_heavy and _weapon_report_wait <= 0.0
	# So is a face from the last chase, back where it happened.
	var remembered := Heat.is_remembered(_player.global_position)
	perception.update(delta, _player, Heat.active_crime != &"" or armed or remembered)
	_note_glimpse()
	if perception.awareness < 1.0:
		_spot_left = -1.0
	elif _spotted(delta):
		perception.awareness = 0.0
		if Heat.active_crime != &"":
			Heat.report_crime(Heat.active_crime, Heat.active_crime_id, _player.global_position)
		elif remembered:
			Heat.rekindle(_player.global_position)
		else:
			Heat.report_crime(&"visible_weapon", Heat.new_crime_id(), _player.global_position)
			_weapon_report_wait = weapon_report_cooldown
	var body := perception.find_body()
	if body != null:
		body.found = true
		if is_instance_valid(body.sleeper):
			body.wake_left = minf(body.wake_left, WAKE_BY_FRIEND)
			_speak("Officer down! Wake up!")
		Heat.report_crime(body.crime, body.crime_id, body.global_position)
	if wanted and (Heat.fits_description or dispatch.player_spotted or perception.can_see(_player) and _recognises()):
		state = State.RESPOND
	return Vector3.ZERO


func _chase(delta: float, wanted: bool, sees_player: bool) -> Vector3:
	if not wanted:
		stand_down()
		return Vector3.ZERO

	if sees_player:
		_lost_time = 0.0
		dispatch.report_sighting(_player.global_position, _player.velocity)
	else:
		_lost_time += delta
		if _lost_time >= lose_sight_time:
			state = State.RESPOND
			return Vector3.ZERO

	var distance := _flat_distance(_player.global_position)
	var is_level := absf(_player.global_position.y - global_position.y) <= ARREST_HEIGHT
	if sees_player and distance <= arrest_range and is_level and (_way == null or global_position.y >= _way.top):
		arrest_progress += delta / arrest_time
		if arrest_progress >= 1.0:
			dispatch.bust()
			return Vector3.ZERO
	else:
		arrest_progress = maxf(arrest_progress - delta / arrest_time, 0.0)

	var shoots := not _player.is_surrendering and (
		(Heat.stars >= 3 and _player.is_armed)
		or (Heat.stars >= 2 and _player.combat.is_armed and Profile.level == Profile.Level.PSYCHO)
		or (Heat.stars >= 4 and is_armed_response)
		or (Heat.stars >= 2 and is_armed_guard)
		or Heat.stars >= 5
	)
	if _way != null:
		_taser_aim = 0.0  # Both hands are on the ladder.
	elif shoots:
		_taser_aim = 0.0
		_update_gun(sees_player and distance <= gun_range, distance)
	else:
		_update_taser(delta, sees_player and global_position.distance_to(_player.global_position) <= taser_range
			and not _player.is_surrendering)

	if distance <= arrest_range * 0.6 and is_level:
		return Vector3.ZERO  # Close enough; hold position and make the arrest.
	var speed := chase_speed_three_stars if Heat.stars >= 3 else chase_speed
	if shoots and is_reloading:
		if _has_cover:
			return _path_toward(_cover_point, speed) if _flat_distance(_cover_point) > 0.6 else Vector3.ZERO
	else:
		_has_cover = false
	if shoots and sees_player and _player.is_armed and distance <= STAND_OFF_DISTANCE:
		_face(_player.global_position, delta)
		return Vector3.ZERO  # Trade shots from here instead of running onto the gun.
	return _path_toward(_chase_point(sees_player, distance, speed), speed)


## What an officer does about a player on a roof, in place of `move`: wait
## where they have to come down, or go up after them.
func _roof_move(move: Vector3, wanted: bool, delta: float) -> Vector3:
	if _way != null:
		return Vector3.ZERO
	var target := dispatch.last_known_position
	var hunting := wanted and state in [State.CHASE, State.RESPOND, State.SEARCH]
	if _came_by != null and not is_instance_valid(_came_by):
		# The way back down has gone with the street it was on.
		_came_by = null
		if is_reinforcement:
			queue_free()
		return Vector3.ZERO
	if _came_by != null:
		if global_position.y < _came_by.top - 1.0:
			_came_by = null  # Down again, one way or another.
			_edge_time = 0.0
			return move
		if hunting and dispatch.on_roof and target.y > global_position.y - ARREST_HEIGHT and _edge_time < EDGE_TIME:
			return _along_roof(target, delta)
		return _to_way(_came_by, false)
	if not hunting or not dispatch.on_roof or target.y - global_position.y <= ARREST_HEIGHT:
		return move
	var ways := dispatch.ways_down.filter(func(way: Variant) -> bool: return is_instance_valid(way))
	if is_armed_response and Heat.stars >= CLIMB_FROM_STARS and not ways.is_empty():
		return _to_way(ways[0], true)
	var post := target + Vector3.RIGHT.rotated(Vector3.UP, squad_index * 2.4) * POST_ROUND
	if not ways.is_empty():
		var way: Ladder = ways[squad_index % ways.size()]
		var row := squad_index / ways.size()
		var aside := (row + 1) / 2 * (1 if row % 2 == 1 else -1) * POST_APART
		post = way.global_position + way.global_basis.z * POST_OUT + way.global_basis.x * aside
	if _flat_distance(post) < 1.5:
		_face(target, delta)
		return Vector3.ZERO
	return _path_round(post, respond_speed)


## Goes to the foot of a way up, or to the top of it, and takes it once
## there is nobody just ahead on it.
func _to_way(way: Ladder, up: bool) -> Vector3:
	var start := way.line if up else way.global_position + way.into_wall * LADDER_STEP_IN
	var off := start - global_position
	off.y = 0.0
	var feet := global_position.y - way.global_position.y
	if off.length() < 0.6 and (not up or feet < 1.5):
		for other: Officer in get_tree().get_nodes_in_group(&"officers"):
			if other != self and other._way == way and absf(other.global_position.y - global_position.y) < LADDER_ROOM:
				return Vector3.ZERO
		_way = way
		_going_up = up
		return Vector3.ZERO
	if not up or off.length() < CLOSE_BY:
		return off.normalized() * minf(respond_speed, off.length() * 4.0)
	return _path_round(start, respond_speed)


## A way there that goes round the buildings, out in the real city.
func _path_round(target: Vector3, speed: float) -> Vector3:
	var streets := dispatch.streets_round
	if streets == null or not streets.covers(global_position) or not streets.covers(target):
		return _path_toward(target, speed)
	_round_wait -= get_physics_process_delta_time()
	if _round_wait <= 0.0 or _round_target.distance_to(target) > 2.0:
		_round_wait = ROUND_EVERY
		_round_target = target
		_round = streets.path(global_position, target)
	var here := Vector2(global_position.x, global_position.z)
	while _round.size() > 1 and here.distance_to(_round[0]) < 1.0:
		_round.remove_at(0)
	if _round.is_empty():
		return _path_toward(target, speed)
	var to_next := _round[0] - here
	if to_next.length() < 0.4:
		return Vector3.ZERO
	var heading := Vector3(to_next.x, 0.0, to_next.y).normalized()
	if is_on_floor() and is_on_wall() and get_wall_normal().dot(heading) < -0.3 and _wall_ahead(heading) == Vector3.ZERO:
		# A kerb wall or the bank beside a road: over it.
		velocity.y = VAULT_SPEED
	return heading * speed


## Hand over hand, and over the edge at the top.
func _climb_way(delta: float) -> void:
	if not is_instance_valid(_way):
		_way = null
		return
	var feet := global_position.y - _way.global_position.y
	if _stagger_left > 0.0:
		# Hit while climbing: off they come.
		velocity = -_way.into_wall * 2.0
		_way = null
		if feet > LADDER_FALL:
			daze(LADDER_FALL_TIME)
		return
	var into := _way.into_wall
	var hold := _way.line - global_position
	hold.y = 0.0
	velocity = hold.limit_length(0.4) * 6.0
	if _going_up:
		if global_position.y < _way.top + 0.05:
			velocity.y = LADDER_SPEED
		elif (-hold).dot(into) < LADDER_OVER + Ladder.STAND_OFF:
			velocity = into * 2.0
		else:
			_came_by = _way
			_way = null
	elif hold.length() > 0.2 and feet > _way.height - 0.5:
		velocity = hold.normalized() * 1.5  # Out over the edge first.
	elif feet <= 0.1 or (is_on_floor() and feet < _way.height - 1.0):
		_came_by = null
		_edge_time = 0.0
		_way = null
	else:
		velocity.y = -LADDER_SPEED
	rotation.y = lerp_angle(rotation.y, atan2(-into.x, -into.z), 10.0 * delta)


## Straight for a place on the roofs, stopping at the edge of a drop.
func _along_roof(target: Vector3, delta: float) -> Vector3:
	var straight := target - global_position
	straight.y = 0.0
	if straight.length() < 0.8:
		return Vector3.ZERO
	var heading := _round_walls(straight.normalized())
	var ahead := global_position + heading * 1.0 + Vector3.UP * 0.5
	var floor_ahead := PhysicsRayQueryParameters3D.create(ahead, ahead + Vector3.DOWN * (ROOF_DROP + 0.5), 1)
	if get_world_3d().direct_space_state.intersect_ray(floor_ahead).is_empty():
		_edge_time += delta
		_face(target, delta)
		return Vector3.ZERO
	_edge_time = 0.0
	return heading * chase_speed


## Where to run to in a chase. The first officer of every three goes
## straight for the player. The other two aim to either side and ahead of
## the player, so someone running away runs into them.
func _chase_point(sees_player: bool, distance: float, speed: float) -> Vector3:
	var role := squad_index % 3
	if role == 0 or _player.is_surrendering or not sees_player or distance < FLANK_MIN_DISTANCE:
		return dispatch.last_known_position
	var to_player := _player.global_position - global_position
	to_player.y = 0.0
	var side := to_player.normalized().cross(Vector3.UP) * (1.0 if role == 1 else -1.0)
	var lead := dispatch.last_known_heading * minf(distance / speed, LEAD_TIME)
	var point := _player.global_position + lead + side * minf(FLANK_OFFSET, distance * 0.5)
	return _on_mesh(point)


## The nearest spot the player cannot see, or false if there is none close.
func _find_cover() -> bool:
	var space := get_world_3d().direct_space_state
	var eye := _player.get_aim_point()
	var best := INF
	_has_cover = false
	for reach in COVER_DISTANCES:
		for step in 8:
			var offset := Vector3.RIGHT.rotated(Vector3.UP, TAU * step / 8.0) * reach
			var point := _on_mesh(global_position + offset)
			var query := PhysicsRayQueryParameters3D.create(point + Vector3.UP * 1.2, eye, 1)
			if space.intersect_ray(query).is_empty():
				continue  # The player can see this spot.
			var cost := global_position.distance_to(point)
			if cost < best:
				best = cost
				_cover_point = point
				_has_cover = true
	return _has_cover


func _face(point: Vector3, delta: float) -> void:
	var to_point := point - global_position
	rotation.y = lerp_angle(rotation.y, atan2(-to_point.x, -to_point.z), 10.0 * delta)


func _update_taser(delta: float, in_range: bool) -> void:
	if Heat.stars < 3 or not in_range or _taser_wait > 0.0 or _player.is_stunned:
		_taser_aim = 0.0
		return
	_taser_aim += delta
	if _taser_aim >= taser_aim_time:
		_taser_aim = 0.0
		_taser_wait = taser_cooldown
		Sfx.play_at(&"click", global_position, 4.0, 0.6)
		_player.stun(taser_stun_time)


func _update_gun(in_range: bool, distance: float) -> void:
	if not in_range or _gun_wait > 0.0 or is_reloading:
		return
	_pull_trigger()
	if is_reloading:
		# An officer changing magazines is a chance to move or shoot back.
		_find_cover()
	var chance := gun_accuracy * (1.0 - distance / gun_range * 0.7)
	if _player.is_sprinting:
		chance *= 0.6
	if _player.is_covered_from(global_position):
		chance *= COVER_HIT_CHANCE
	if randf() < chance:
		_player.take_damage(gun_damage)


## Turns to somebody and shoots at them whenever the gun is ready.
func _shoot_at(target: Node3D, delta: float) -> void:
	_face(target.global_position, delta)
	if _gun_wait > 0.0 or is_reloading:
		return
	_pull_trigger()
	var chance := gun_accuracy * (1.0 - global_position.distance_to(target.global_position) / gun_range * 0.7)
	var player := target as Player
	if player != null and player.is_covered_from(global_position):
		chance *= COVER_HIT_CHANCE
	if randf() >= chance:
		return
	if player != null:
		player.take_damage(gun_damage)
	else:
		(target as Officer).hit_by(gun_damage)


## One round out of the magazine, and a new magazine after the last.
func _pull_trigger() -> void:
	rounds -= 1
	if rounds <= 0:
		_reload_left = reload_time
		_model.reload(reload_time)
		Sfx.play_at(&"reload", global_position)
	else:
		_model.shoot()
	Sfx.play_at(&"shot", global_position, -2.0, randf_range(0.92, 1.05))
	Juice.muzzle_flash(global_position + Vector3.UP * 1.35 - global_basis.z * 0.5, -global_basis.z)
	_gun_wait = gun_interval
	_since_shot = 0.0


## Walk to where a noise came from, look around, then go back to the beat.
## Anything seen on the way is handled as it would be on patrol.
func _investigate(delta: float, wanted: bool) -> Vector3:
	var move := _patrol_watch(delta, wanted)
	if state != State.INVESTIGATE:
		return move
	if _flat_distance(_investigate_point) > 2.0:
		return _path_toward(_investigate_point, respond_speed * 0.7)
	_investigate_left -= delta
	if _investigate_left <= 0.0:
		state = State.PATROL
	return Vector3.ZERO


func _start_search() -> void:
	state = State.SEARCH
	_search_origin = dispatch.last_known_position
	_search_elapsed = 0.0
	_pick_search_point()


func _search(delta: float) -> Vector3:
	_search_time -= delta
	_search_elapsed += delta
	if _search_time <= 0.0 or _flat_distance(_search_point) < 1.0:
		_pick_search_point()
	return _path_toward(_search_point, patrol_speed * 2.0)


func _pick_search_point() -> void:
	var offset := Vector3.RIGHT.rotated(Vector3.UP, search_angle() + randf_range(-0.5, 0.5))
	offset *= randf_range(3.0, minf(search_radius + _search_elapsed * SEARCH_GROWTH, SEARCH_MAX_RADIUS))
	_search_point = _on_mesh(_search_origin + offset)
	_search_time = 5.0


## The middle of this officer's slice of a search, as an angle round the
## last known position. Slices are counted from the way the player was
## heading, so the first officers look there first.
func search_angle() -> float:
	var heading := dispatch.last_known_heading
	var base := atan2(-heading.z, heading.x) if heading.length() > 0.5 else 0.0
	# 0, +1, -1, +2, -2, 3 slices from the heading.
	var slot := squad_index % SEARCH_SECTORS
	var step := (slot + 1) / 2 * (1 if slot % 2 == 1 else -1)
	return base + TAU * step / SEARCH_SECTORS


## The nearest walkable spot to a point, where the navigation mesh covers
## it. Only the old centre has a mesh; out in the real city the point
## stands as it is.
func _on_mesh(point: Vector3) -> Vector3:
	var nearest := NavigationServer3D.map_get_closest_point(_agent.get_navigation_map(), point)
	return nearest if nearest.distance_to(point) < OFF_MESH else point


## Horizontal velocity that follows the navigation mesh toward `target`.
## Away from the mesh, out in the real city, the officer heads straight
## for it and slides round whatever is in the way.
func _path_toward(target: Vector3, speed: float) -> Vector3:
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO  # The navigation map has not synchronised yet.
	if _on_mesh(global_position) == global_position or _on_mesh(target) == target:
		var aim := target
		if _flat_distance(target) > STREET_FROM:
			# A long way off: keep to the streets, which lead round the
			# buildings, and cut straight across only for the last stretch.
			_street_wait -= get_physics_process_delta_time()
			if _street_wait <= 0.0:
				_street_wait = STREET_EVERY
				_street = StreetGraph.route(StreetGraph.nearest(global_position), StreetGraph.nearest(target))
			while _street.size() > 1 and _flat_distance(StreetGraph.point(_street[0])) < 4.0:
				_street.remove_at(0)
			if not _street.is_empty():
				aim = StreetGraph.point(_street[0])
		var straight := aim - global_position
		straight.y = 0.0
		if straight.length() < 0.5:
			return Vector3.ZERO
		return _round_walls(straight.normalized()) * speed
	if _agent.target_position.distance_squared_to(target) > 0.25:
		_agent.target_position = target
	if _agent.is_navigation_finished():
		return Vector3.ZERO
	var direction := _agent.get_next_path_position() - global_position
	direction.y = 0.0
	return direction.normalized() * speed


## The way to walk to head along `heading` without pressing into a
## building: straight on while the way is clear, otherwise along the wall,
## keeping to one side of it for a while and trying the other if that gets
## nowhere.
func _round_walls(heading: Vector3) -> Vector3:
	var delta := get_physics_process_delta_time()
	_side_left -= delta
	_stalled += delta
	if _stalled >= STALL_TIME:
		# Barely moved in that time: whichever side this was, try the other.
		if global_position.distance_to(_stall_from) < STALL_TIME * 0.8 and _side != 0.0:
			_side = -_side
			_side_left = SIDE_TIME * 2
		_stalled = 0.0
		_stall_from = global_position
	var wall := _wall_ahead(heading)
	if wall == Vector3.ZERO:
		if _side_left <= 0.0:
			_side = 0.0
			return heading
		# Still passing the corner: keep along the wall a little longer.
		var along := heading.rotated(Vector3.UP, _side * PI / 2)
		return along if _wall_ahead(along) == Vector3.ZERO else heading
	if _side == 0.0 or _side_left <= 0.0:
		# The side that turns least from where they want to go.
		_side = 1.0 if wall.cross(Vector3.UP).dot(heading) < 0.0 else -1.0
		_side_left = SIDE_TIME
	var slide := wall.rotated(Vector3.UP, _side * PI / 2)
	if _wall_ahead(slide) != Vector3.ZERO:
		# Boxed into a corner: back out the other way.
		_side = -_side
		_side_left = SIDE_TIME
		slide = -slide
	return slide


## The flat normal of a wall within reach along `heading`, or zero.
func _wall_ahead(heading: Vector3) -> Vector3:
	var from := global_position + Vector3.UP * 1.1
	var query := PhysicsRayQueryParameters3D.create(from, from + heading * FEEL_AHEAD, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit["normal"] as Vector3).y > 0.5:
		return Vector3.ZERO  # Nothing, or only the slope of the hill.
	var normal: Vector3 = hit["normal"]
	normal.y = 0.0
	return normal.normalized()


func _flat_distance(point: Vector3) -> float:
	var offset := point - global_position
	offset.y = 0.0
	return offset.length()


func _update_indicator() -> void:
	_indicator.font_size = 56 if _speech_left > 0.0 else 160
	_indicator.outline_size = 14 if _speech_left > 0.0 else 32
	if _speech_left > 0.0:
		_indicator.text = _speech
		_indicator.modulate = Color.WHITE
	elif in_cover:
		_indicator.text = "IN COVER"
		_indicator.modulate = Color(0.6, 0.8, 1.0)
	elif is_reloading:
		_indicator.text = "RELOADING"
		_indicator.modulate = Color(0.6, 0.8, 1.0)
	elif is_aiming_taser:
		_indicator.text = "TASER"
		_indicator.modulate = Color(1.0, 0.9, 0.2)
	elif state == State.CHASE:
		_indicator.text = "!"
		_indicator.modulate = Color(1.0, 0.25, 0.2)
	elif challenge > 0.0:
		_indicator.text = "PUT IT AWAY"
		_indicator.modulate = Color(1.0, 0.6, 0.2)
	elif state in [State.SEARCH, State.RESPOND, State.INVESTIGATE] or perception.awareness > 0.05 or _shadow_left > 0.0:
		_indicator.text = "?"
		_indicator.modulate = Color(1.0, 0.85, 0.2)
	else:
		_indicator.text = ""
