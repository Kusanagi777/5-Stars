class_name PlayerCombat
extends Node
## The player's attacks. One equipped weapon is drawn at a time, or none for
## fists. Attacks are instant: whatever is under the crosshair within range
## is hit. Guns hold a magazine of rounds and are reloaded when it runs dry
## or on the reload key; spare ammunition is unlimited. Shots from the hip
## stray a little, and aimed shots go exactly where the crosshair is.

## A shot or a punch has hurt someone. `killed` if it finished them.
signal hit_landed(killed: bool, headshot: bool)

## A shot that lands this far up a standing person is a headshot.
const HEAD_HEIGHT := 1.5
const HEADSHOT_DAMAGE := 2.5
## The weapon wheel slows the world to this while it is open.
const WHEEL_TIME_SCALE := 0.25
## Focus: with a gun drawn the world slows to this, for this many real
## seconds on a full bar, which takes this many to fill again.
const FOCUS_TIME_SCALE := 0.35
const FOCUS_TIME := 6.0
const FOCUS_REFILL := 40.0
## The least there must be in the bar to slow time.
const FOCUS_LEAST := 0.15
## How far the mouse must move from the middle of the wheel to pick.
const WHEEL_MOUSE_REACH := 40.0
## Seconds between the two stick clicks for them to count as one.
const CHORD_TIME := 0.25
## Punches: reach, how far off straight ahead still counts, the step in
## towards the target, and how hard the blow pushes them back.
const MELEE_REACH := 2.3
const MELEE_ANGLE := deg_to_rad(70.0)
const MELEE_LUNGE := 3.0
const MELEE_KNOCKBACK := 2.2
## Seconds something swung stays in the hand after the last swing.
const MELEE_SHOWN := 6.0
const COLOR_BLOOD := Color(0.6, 0.05, 0.05)
const COLOR_DUST := Color(0.7, 0.7, 0.68)

## How far a shot throws the view up, in radians.
const RECOIL := 0.012
const RECOIL_HEAVY := 0.03
## Degrees the view jumps wider at each shot.
const FOV_PUNCH := 1.2
const FOV_PUNCH_HEAVY := 2.6
## What the tools for guns do: how far off a suppressed shot is heard, how
## much a laser sight steadies the hip, and what a long magazine holds.
const SUPPRESSED := 0.28
const SUPPRESSIBLE: Array[StringName] = [&"pistol", &"machine_pistol", &"smg", &"rifle", &"sniper_rifle"]
const LASER_SPREAD := 0.5
const LONG_MAGAZINE := 1.5
## Guns holding fewer than this are loaded a shell at a time.
const LONG_FROM := 8
## How fast what a launcher fires leaves it.
const ROCKET_SPEED := 55.0
const LAUNCH_SPEED := 34.0
const LAUNCH_LIFT := 0.09
const FISTS: Dictionary = {"name": "Fists", "damage": 34.0, "interval": 0.5, "range": 2.2, "noise": 0.0}
## How much a punch or a kick does to a dog: enough to see it off.
const DOG_PUNCH := 0.2
const HIT_MASK := 21  # World, NPCs and vehicles.
const SIGHT_RANGE := 100.0
const TRACER_TIME := 0.06
const TRACER_COLOR := Color(1.0, 0.9, 0.5)

## The drawn weapon's item id, or &"" for fists.
var drawn := &""
var is_armed: bool:
	get:
		return drawn != &""
## Only a side arm can be fired from the driver's seat.
var can_fire_from_car: bool:
	get:
		return drawn != &"" and drawn in Loadout.side_arms
var weapon_name: String:
	get:
		return _stats()["name"]

## Rounds left in the drawn weapon's magazine. Fists have none.
var rounds: int:
	get:
		return _rounds.get(drawn, magazine_size)
var magazine_size: int:
	get:
		var holds: int = _stats().get("magazine", 0)
		if holds >= LONG_FROM and Loadout.owns(&"extended_magazines"):
			holds = int(holds * LONG_MAGAZINE)
		return holds
## The view through the drawn weapon's scope, in degrees, or 0 without one.
var zoom: float:
	get:
		return _stats().get("zoom", 0.0)
## True while the bat, or whatever it is, is in the player's hand.
var is_melee_out: bool:
	get:
		return Loadout.melee != &"" and _melee_left > 0.0
var is_reloading: bool:
	get:
		return _reload_left > 0.0

var _cooldown := 0.0
var _melee_left := 0.0
var _reload_left := 0.0
var _reload_age := 0.0
# Rounds left in each weapon that has been fired, by item id.
var _rounds: Dictionary[StringName, int] = {}

## True while the weapon wheel is held open.
var wheel_open := false
## Which of `wheel_choices` is picked.
var wheel_pick := 0
var _wheel_mouse := Vector2.ZERO
## How much is in the Focus bar, from 0 to 1.
var focus := 1.0
## True while Focus is on. It picks out people and things worth using; with
## a gun drawn it also slows time, which is what empties the bar.
var is_focusing := false
## How fast time runs for the world while Focus slows it, or 1.
var time_scale := 1.0
## Reflex: when somebody is about to raise the alarm, the world slows for
## this many real seconds so that they can be stopped first.
const REFLEX_TIME := 2.6
const REFLEX_TIME_SCALE := 0.3
## Real seconds before it can happen again.
const REFLEX_REST := 20.0
var reflex_left := 0.0
var _reflex_rest := 0.0
var _reflex_who: Node

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $"../CameraPivot/SpringArm3D/Camera3D"
@onready var _pivot: Node3D = $"../CameraPivot"


func _ready() -> void:
	Loadout.changed.connect(_on_loadout_changed)


func _unhandled_input(event: InputEvent) -> void:
	if wheel_open and event is InputEventMouseMotion:
		_wheel_mouse = (_wheel_mouse + event.relative).limit_length(WHEEL_MOUSE_REACH * 2.0)
		return
	if event.is_action_pressed("weapon_1"):
		draw(Loadout.side_arms[0] if Loadout.side_arms.size() > 0 else &"")
	elif event.is_action_pressed("weapon_2"):
		draw(Loadout.side_arms[1] if Loadout.side_arms.size() > 1 else &"")
	elif event.is_action_pressed("weapon_3"):
		draw(Loadout.heavy_back)
	elif event.is_action_pressed("weapon_4"):
		draw(Loadout.heavy_hip)
	elif event.is_action_pressed("holster"):
		draw(&"")
	elif _player.vehicle != null and event is InputEventJoypadButton and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
		pass  # At the wheel the bumpers aim and fire.
	elif event is InputEventJoypadButton and (_player.vehicle == null or not Input.is_action_pressed("drive_aim")):
		pass  # The D-pad is for gadgets, except when aiming out of a car.
	elif event.is_action_pressed("weapon_next"):
		cycle(1)
	elif event.is_action_pressed("weapon_previous"):
		cycle(-1)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_melee_left = maxf(_melee_left - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_left = 0.0
			_rounds[drawn] = magazine_size
	# Both sticks clicked together is Focus, not a reload.
	var both_sticks := Input.is_action_pressed("sprint_toggle") and Input.is_action_pressed("reload")
	var sticks_clicked := Input.is_action_just_pressed("sprint_toggle") or Input.is_action_just_pressed("reload")
	if Input.is_action_just_pressed("focus") or (both_sticks and sticks_clicked):
		if _reload_left > 0.0 and _reload_age < CHORD_TIME:
			_reload_left = 0.0  # The first of the two sticks had started one.
		toggle_focus()
	elif Input.is_action_just_pressed("reload"):
		reload()
	_reload_age += delta
	_update_focus(delta)
	# A click that is only there to recapture the mouse is not an attack.
	var stray_click := (
		Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	)
	_update_wheel()
	if wheel_open:
		return
	if Input.is_action_pressed("drive_fire" if _player.vehicle != null else "fire") and not stray_click:
		attack()


## Turns Focus on or off. With a gun drawn it needs something in the bar.
func toggle_focus() -> void:
	if is_focusing:
		end_focus()
	elif not _player.is_riding and not _player.is_stunned and not _player.is_surrendering and (not is_armed or focus >= FOCUS_LEAST):
		is_focusing = true
		Sfx.play(&"ui_open", -6.0, 0.6)


func end_focus() -> void:
	if is_focusing:
		Sfx.play(&"ui_close", -6.0, 0.6)
	is_focusing = false
	_set_time(1.0)


func _update_focus(delta: float) -> void:
	# The bar keeps real time, whatever the world is doing.
	var real := delta / Engine.time_scale
	_reflex_rest = maxf(_reflex_rest - real, 0.0)
	if reflex_left > 0.0:
		reflex_left = maxf(reflex_left - real, 0.0)
		# Over as soon as whoever it was is no longer about to shout.
		var who := _reflex_who
		if not is_instance_valid(who) or who.is_queued_for_deletion() or who.get(&"is_asleep") \
				or (who.get(&"perception") as Perception).awareness < 1.0 and not who.get(&"is_held_up"):
			reflex_left = 0.0
	var slows := is_focusing and is_armed
	if slows:
		focus = maxf(focus - real / FOCUS_TIME, 0.0)
	else:
		focus = minf(focus + real / FOCUS_REFILL, 1.0)
	if is_focusing and (_player.is_stunned or slows and focus <= 0.0):
		end_focus()
	elif not wheel_open:
		_set_time(REFLEX_TIME_SCALE if reflex_left > 0.0 else (FOCUS_TIME_SCALE if slows else 1.0))


## Somebody has seen the player and is about to say so. Time slows for a
## moment, if it has not done so lately.
func start_reflex(who: Node) -> void:
	if _reflex_rest > 0.0 or _player.vehicle != null or _player.is_riding:
		return
	reflex_left = REFLEX_TIME
	_reflex_rest = REFLEX_REST
	_reflex_who = who
	Sfx.play(&"star_up", -2.0, 0.6)
	get_tree().call_group(&"hud", &"say", "Spotted! Stop them before they raise the alarm", 2.5)


## How fast time should be running, leaving aside the instants it is held
## still for a blow.
func wanted_time_scale() -> float:
	return WHEEL_TIME_SCALE if wheel_open else time_scale


## Slows the world down, or puts it back to normal.
func _set_time(scale: float) -> void:
	if scale == time_scale:
		return
	time_scale = scale
	Engine.time_scale = scale


## What the weapon wheel offers, clockwise from the top: fists, the two
## side arms, then the heavy weapons. An empty place is &"none".
func wheel_choices() -> Array[StringName]:
	var choices: Array[StringName] = [&""]
	for slot in 2:
		choices.append(Loadout.side_arms[slot] if Loadout.side_arms.size() > slot else &"none")
	choices.append(Loadout.heavy_back if Loadout.heavy_back != &"" else &"none")
	choices.append(Loadout.heavy_hip if Loadout.heavy_hip != &"" else &"none")
	return choices


## The wheel is open while its button is held. The right stick or the
## mouse points at a weapon, and letting go draws it. Time runs slow
## meanwhile, as it does in the games this borrows from.
func _update_wheel() -> void:
	var held := (
		Input.is_action_pressed("weapon_wheel") and _player.vehicle == null and not _player.is_stunned
		and _player.carried == null
	)
	if held and not wheel_open:
		wheel_open = true
		wheel_pick = wheel_choices().find(drawn)
		_wheel_mouse = Vector2.ZERO
		Engine.time_scale = WHEEL_TIME_SCALE
	elif not held and wheel_open:
		wheel_open = false
		Engine.time_scale = time_scale
		var choice := wheel_choices()[wheel_pick]
		if choice != &"none":
			draw(choice)
	if wheel_open:
		var point := Input.get_vector("look_left", "look_right", "look_up", "look_down")
		if point.length() < 0.5:
			point = _wheel_mouse / WHEEL_MOUSE_REACH if _wheel_mouse.length() > WHEEL_MOUSE_REACH else Vector2.ZERO
		if point.length() >= 0.5:
			# Straight up is the first choice; the rest follow clockwise.
			var turn := fposmod(atan2(point.x, -point.y), TAU)
			wheel_pick = roundi(turn / (TAU / 5.0)) % 5


func _exit_tree() -> void:
	_set_time(1.0)
	Engine.time_scale = 1.0  # The wheel may have been open.


## A puff where a shot lands: blood from a person, dust from anything else.
func _show_impact(at: Vector3, normal: Vector3, on_person: bool) -> void:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = true
	puff.amount = 10
	puff.lifetime = 0.35
	puff.explosiveness = 1.0
	puff.direction = normal
	puff.spread = 35.0
	puff.initial_velocity_min = 1.5
	puff.initial_velocity_max = 3.5
	puff.gravity = Vector3(0, -6.0, 0)
	var mesh := SphereMesh.new()
	mesh.radius = 0.035
	mesh.height = 0.07
	mesh.radial_segments = 6
	mesh.rings = 3
	var material := StandardMaterial3D.new()
	material.albedo_color = COLOR_BLOOD if on_person else COLOR_DUST
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	puff.mesh = mesh
	_player.get_parent().add_child(puff)
	puff.global_position = at
	get_tree().create_timer(0.8).timeout.connect(puff.queue_free)
	if not on_person:
		Juice.sparks(at, normal)


## The nearest person within arm's reach and roughly in front.
func _melee_target() -> Node3D:
	var facing := _player.facing
	var best: Node3D
	var best_distance := maxf(_stats()["range"], MELEE_REACH)
	for target: Node3D in get_tree().get_nodes_in_group(&"witnesses"):
		var to_target := target.global_position - _player.global_position
		if absf(to_target.y) > 1.0:
			continue
		to_target.y = 0.0
		if to_target.length() < best_distance and facing.angle_to(to_target) < MELEE_ANGLE:
			best = target
			best_distance = to_target.length()
	return best


## Draws an equipped weapon, or holsters with &"".
func draw(id: StringName) -> void:
	if _player.is_surrendering and id != &"":
		return
	if (id == &"" or Loadout.is_equipped(id)) and id != drawn:
		drawn = id
		if id != &"":
			Sfx.play(&"draw", -6.0)
		_reload_left = 0.0  # A reload that was not finished starts again.


## Starts refilling the magazine. Returns false if there is nothing to do.
func reload() -> bool:
	if magazine_size == 0 or is_reloading or rounds == magazine_size:
		return false
	_reload_age = 0.0
	_reload_left = _stats()["reload"] * Upgrades.reload_multiplier()
	_player.model.reload(_reload_left)
	Sfx.play(&"reload", -4.0)
	return true


## Steps through fists and every equipped weapon, forward or back.
func cycle(step: int) -> void:
	var choices: Array[StringName] = [&""]
	choices.append_array(Loadout.side_arms)
	for heavy in [Loadout.heavy_back, Loadout.heavy_hip]:
		if heavy != &"":
			choices.append(heavy)
	draw(choices[posmod(choices.find(drawn) + step, choices.size())])


## Attacks with the drawn weapon if it is ready. Returns true if it fired.
func attack() -> bool:
	if _cooldown > 0.0 or _player.is_stunned or _player.carried != null or _player.is_surrendering or _player.is_riding or _player.is_ducking:
		return false
	if _player.vehicle != null and not can_fire_from_car:
		return false
	if _player.sneak.is_boxed or _player.sneak.is_spying:
		# The first press only puts the box or the glasses away.
		_player.sneak.drop_box()
		_player.sneak.is_spying = false
		_cooldown = 0.3
		return false
	if is_reloading:
		return false
	if magazine_size > 0 and rounds == 0:
		reload()
		return false
	var stats := _stats()
	var fires: StringName = stats.get("fires", &"")
	if fires != &"" and not Loadout.use_up(fires):
		_cooldown = 1.0
		Sfx.play(&"click", -4.0)
		get_tree().call_group(&"hud", &"say", "You have no %ss for it" % (Loadout.ITEMS[fires]["name"] as String).to_lower())
		return false
	if magazine_size > 0:
		_rounds[drawn] = rounds - 1
	var weapon_range: float = stats["range"]
	var noise := noise_made()
	_cooldown = stats["interval"]
	_player.sneak.end_camo()

	# Start the ray level with the player so nothing behind them is hit.
	# The crosshair is the middle of the screen, wherever the camera sits.
	# Find what is under it, then attack from the player toward that point,
	# so the camera sitting off to one side does not throw close hits wide.
	var centre := _camera.get_viewport().get_visible_rect().size / 2
	var origin := _camera.project_ray_origin(centre)
	var direction := _camera.project_ray_normal(centre)
	if not _player.is_aiming:
		var steadied := LASER_SPREAD if Loadout.owns(&"laser_sight") else 1.0
		direction = _stray(direction, stats.get("spread", 0.0) * Upgrades.less(&"steady_aim") * steadied)
	var space := _player.get_world_3d().direct_space_state
	var ignored: Array[RID] = [_player.get_rid()]
	if _player.vehicle != null:
		ignored.append(_player.vehicle.get_rid())  # Shots leave through the window.
	var behind := _camera.global_position.distance_to(_pivot.global_position)
	# Look well past the weapon's reach, so that with nothing under the
	# crosshair the attack still goes straight ahead.
	var sight_end := origin + direction * (behind + maxf(SIGHT_RANGE, weapon_range))
	var sight := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		origin + direction * behind, sight_end, HIT_MASK, ignored))
	var target: Vector3 = sight.get("position", sight_end)

	var from := _player.get_aim_point()
	if fires != &"":
		_launch(fires, from, from.direction_to(target), noise)
		return true
	var to := from + from.direction_to(target) * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK, ignored)
	var hit := space.intersect_ray(query)
	var victim := hit.get("collider") as Node
	var melee_target: Node3D
	if not is_armed and _player.vehicle == null:
		# A punch finds the nearest person in front: turn to them, step in.
		melee_target = _melee_target()
		if melee_target != null:
			var to_target := melee_target.global_position - _player.global_position
			to_target.y = 0.0
			_player.face(to_target)
			_player.velocity += to_target.normalized() * MELEE_LUNGE
			if victim == null or not victim.has_method(&"take_damage"):
				victim = melee_target
	if not hit.is_empty() and is_armed:
		_show_impact(hit["position"], hit["normal"], victim is Civilian or victim is Officer)
	if is_armed:
		_show_tracer(from, hit.get("position", to))
		_player.model.shoot()
		var heavy: bool = Loadout.ITEMS[drawn].get("kind") == "heavy"
		_player.kick_camera(RECOIL_HEAVY if heavy else RECOIL)
		_player.punch_fov(FOV_PUNCH_HEAVY if heavy else FOV_PUNCH)
		Juice.shake(0.22 if heavy else 0.1)
		if noise > 0.0:
			if noise >= 20.0:
				Juice.muzzle_flash(from, from.direction_to(target), heavy)
			# A silencer is heard only close by, and sounds like it. No two
			# shots sound quite the same.
			Sfx.play(&"shot_heavy" if heavy else (&"shot_quiet" if noise < 20.0 else &"shot"), -3.0, randf_range(0.94, 1.06))
		else:
			Sfx.play(&"click", -6.0)
	else:
		if Loadout.melee in [&"", &"knuckles"] or _player.vehicle != null:
			_player.model.punch()
		else:
			_player.model.swing(stats["interval"])
			Sfx.play(&"draw", -10.0, 0.7)
		_melee_left = MELEE_SHOWN
		if victim != null:
			Sfx.play(&"punch", -2.0, randf_range(0.9, 1.1))

	if noise > 0.0:
		get_tree().call_group(&"witnesses", &"hear_noise", _player.global_position, noise)
		get_tree().call_group(&"traffic", &"hear_noise", _player.global_position, noise)

	if victim is Civilian and stats.get("tranquilliser", false):
		victim.knock_out(_commit(&"kidnapping"))
	elif victim is Officer and not victim is PoliceDog and stats.get("sleeps", false):
		# A dart. Nobody hears it, but whoever finds them will know.
		victim.dart(not hit.is_empty() and hit["position"].y - (victim as Node3D).global_position.y > HEAD_HEIGHT)
	elif victim is Gangster and stats.get("tranquilliser", false):
		victim.put_down()
	elif victim is PoliceDog and stats.get("tranquilliser", false):
		victim.doze()
	elif victim != null and victim.has_method(&"destroy") and is_armed:
		victim.destroy()  # Something breakable, like a camera.
		if noise > 0.0:
			_commit(&"shots_fired")
	elif victim != null and victim.has_method(&"take_damage"):
		if not is_armed and victim.has_method(&"shove"):
			var push := (victim as Node3D).global_position - _player.global_position
			push.y = 0.0
			victim.shove(push.normalized() * MELEE_KNOCKBACK * stats.get("knockback", 1.0))
		var headshot: bool = (
			is_armed and (victim is Civilian or victim is Officer)
			and not hit.is_empty() and hit["position"].y - (victim as Node3D).global_position.y > HEAD_HEIGHT
		)
		var damage: float = stats["damage"] * (HEADSHOT_DAMAGE if headshot else 1.0)
		if stats.has("backstab") and _is_unseen_by(victim):
			damage *= stats["backstab"]
		resolve_hit(victim, damage, headshot)
		if stats.has("daze") and victim.has_method(&"daze") and not victim.is_queued_for_deletion():
			victim.daze(stats["daze"])
	elif is_armed and noise > 0.0:
		_commit(&"shots_fired")
	return true


## True if whoever it is has no idea the player is there.
func _is_unseen_by(victim: Node) -> bool:
	var eyes := victim.get(&"perception") as Perception
	return eyes != null and not eyes.can_see(_player)


## How far off the drawn weapon is heard.
func noise_made() -> float:
	var quieter := SUPPRESSED if drawn in SUPPRESSIBLE and Loadout.owns(&"suppressors") else 1.0
	return _stats()["noise"] * quieter


## Sends a grenade or a rocket on its way.
func _launch(id: StringName, from: Vector3, direction: Vector3, noise: float) -> void:
	var moving := direction * ROCKET_SPEED
	if id != &"rocket":
		moving = (direction + Vector3.UP * LAUNCH_LIFT).normalized() * LAUNCH_SPEED
	var shell := Throwable.launch(_player, id, from + direction * 0.6, moving)
	shell.on_contact = true
	_player.model.shoot()
	_player.kick_camera(RECOIL_HEAVY)
	_player.punch_fov(FOV_PUNCH_HEAVY)
	Juice.shake(0.3)
	Juice.muzzle_flash(from, direction, true)
	Sfx.play(&"shot_heavy", -2.0, 0.7)
	get_tree().call_group(&"witnesses", &"hear_noise", _player.global_position, noise)
	get_tree().call_group(&"traffic", &"hear_noise", _player.global_position, noise)
	_commit(&"shots_fired")


## Harm done by the player. With `blast_id`, it was done by a blast or a
## fire of theirs, and everyone it only hurts is part of that one crime.
func resolve_hit(victim: Node, damage: float, headshot := false, blast_id := 0) -> void:
	if victim is Civilian and victim.is_thief and not victim.would_die_of(damage):
		# Nobody minds a bag snatcher being stopped, short of killing them.
		victim.take_damage(damage)
		hit_landed.emit(false, headshot)
		return
	if victim is Gangster:
		_hit_gangster(victim as Gangster, damage, headshot, blast_id != 0)
		return
	if victim is PoliceDog:
		_hit_dog(victim as PoliceDog, damage, headshot, blast_id != 0)
		return
	var is_officer := victim is Officer or victim is PoliceHelicopter
	var was_shooting: bool = victim is Officer and (victim as Officer).is_shooting
	var was_helpless: bool = victim is Civilian and ((victim as Civilian).is_held_up or (victim as Civilian).at_gunpoint)
	var started_it: bool = victim is Civilian and (victim as Civilian).is_fighting
	var killed: bool = victim.take_damage(damage)
	if killed or blast_id == 0:
		hit_landed.emit(killed, headshot)
	if is_officer:
		Profile.hurt_officer(killed, was_shooting)
	elif victim is Civilian and not started_it:
		Profile.hurt(killed, was_helpless)
	var crime := &"assault"
	if killed:
		crime = &"murder_officer" if is_officer else &"murder"
	# However many shots it takes, attacking one vehicle is one crime, and
	# so is hurting any number of people with one blast.
	var known_id: int = victim.attack_id if &"attack_id" in victim else blast_id
	var crime_id := _commit(crime, 0 if killed else known_id)
	if is_officer:
		# Officers have radios: an attack on one is always reported.
		Heat.report_crime(crime, crime_id, _player.global_position)
	if killed:
		victim.die(crime, crime_id)
	else:
		victim.witness_instant_crime(crime, crime_id, true)


## What happens to a gang is its own affair. Only the noise is noticed.
func _hit_gangster(gangster: Gangster, damage: float, headshot: bool, by_blast: bool) -> void:
	var killed := gangster.take_damage(damage)
	if killed or not by_blast:
		hit_landed.emit(killed, headshot)
	if killed:
		gangster.die(&"", 0)
	if not by_blast and is_armed and _stats()["noise"] > 0.0:
		_commit(&"shots_fired")


## Seeing off a police dog is nobody's idea of a crime. Killing one is.
func _hit_dog(dog: PoliceDog, damage: float, headshot: bool, by_blast: bool) -> void:
	var bare := not by_blast and not is_armed and _player.vehicle == null and Loadout.melee == &""
	var killed := dog.take_damage(damage * DOG_PUNCH if bare else damage)
	if killed or not by_blast:
		hit_landed.emit(killed, headshot)
	if killed:
		var crime_id := Heat.new_crime_id()
		Heat.report_crime(&"dog_killed", crime_id, _player.global_position)
		dog.die(&"dog_killed", crime_id)
	elif not by_blast and is_armed and _stats()["noise"] > 0.0:
		_commit(&"shots_fired")


## Tilts a shot off line by up to `degrees`, for firing from the hip.
func _stray(direction: Vector3, degrees: float) -> Vector3:
	if degrees <= 0.0:
		return direction
	var side := direction.cross(Vector3.UP).normalized()
	var axis := side.rotated(direction, randf() * TAU)
	return direction.rotated(axis, deg_to_rad(degrees) * sqrt(randf()))


## A brief streak from the player to where the shot landed.
func _show_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, length)
	mesh.material = Greybox.material(TRACER_COLOR)
	var tracer := MeshInstance3D.new()
	tracer.mesh = mesh
	_player.get_parent().add_child(tracer)
	tracer.look_at_from_position(from.lerp(to, 0.5), to)
	get_tree().create_timer(TRACER_TIME).timeout.connect(tracer.queue_free)


## Registers a crime that happens in an instant with everyone who can see
## it, as a new one unless it is part of one with an id already.
func _commit(crime: StringName, known_id := 0) -> int:
	var crime_id := known_id if known_id != 0 else Heat.new_crime_id()
	get_tree().call_group(&"witnesses", &"witness_instant_crime", crime, crime_id)
	return crime_id


func _stats() -> Dictionary:
	if drawn != &"":
		return Loadout.ITEMS[drawn]
	return Loadout.ITEMS[Loadout.melee] if Loadout.melee != &"" else FISTS


func _on_loadout_changed() -> void:
	if drawn != &"" and not Loadout.is_equipped(drawn):
		draw(&"")
