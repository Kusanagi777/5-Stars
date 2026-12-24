class_name PlayerCombat
extends Node
## The player's attacks. One equipped weapon is drawn at a time, or none for
## fists. Attacks are instant: whatever is under the crosshair within range
## is hit. Guns hold a magazine of rounds and are reloaded when it runs dry
## or on the reload key; spare ammunition is unlimited. Shots from the hip
## stray a little, and aimed shots go exactly where the crosshair is.

## A shot or a punch has hurt someone. `killed` if it finished them.
signal hit_landed(killed: bool)

## How far a shot throws the view up, in radians.
const RECOIL := 0.012
const RECOIL_HEAVY := 0.03
const FISTS: Dictionary = {"name": "Fists", "damage": 34.0, "interval": 0.5, "range": 2.2, "noise": 0.0}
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
		return _stats().get("magazine", 0)
var is_reloading: bool:
	get:
		return _reload_left > 0.0

var _cooldown := 0.0
var _reload_left := 0.0
# Rounds left in each weapon that has been fired, by item id.
var _rounds: Dictionary[StringName, int] = {}

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $"../CameraPivot/SpringArm3D/Camera3D"
@onready var _pivot: Node3D = $"../CameraPivot"


func _ready() -> void:
	Loadout.changed.connect(_on_loadout_changed)


func _unhandled_input(event: InputEvent) -> void:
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
	elif event.is_action_pressed("weapon_next"):
		cycle(1)
	elif event.is_action_pressed("weapon_previous"):
		cycle(-1)



func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	if _reload_left > 0.0:
		_reload_left -= delta
		if _reload_left <= 0.0:
			_reload_left = 0.0
			_rounds[drawn] = magazine_size
	if Input.is_action_just_pressed("reload"):
		reload()
	# A click that is only there to recapture the mouse is not an attack.
	var stray_click := (
		Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	)
	if Input.is_action_pressed("drive_fire" if _player.vehicle != null else "fire") and not stray_click:
		attack()


## Draws an equipped weapon, or holsters with &"".
func draw(id: StringName) -> void:
	if (id == &"" or Loadout.is_equipped(id)) and id != drawn:
		drawn = id
		if id != &"":
			Sfx.play(&"draw", -6.0)
		_reload_left = 0.0  # A reload that was not finished starts again.


## Starts refilling the magazine. Returns false if there is nothing to do.
func reload() -> bool:
	if magazine_size == 0 or is_reloading or rounds == magazine_size:
		return false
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
	if _cooldown > 0.0 or _player.is_stunned or _player.carried != null:
		return false
	if _player.vehicle != null and not can_fire_from_car:
		return false
	if is_reloading:
		return false
	if magazine_size > 0 and rounds == 0:
		reload()
		return false
	var stats := _stats()
	if magazine_size > 0:
		_rounds[drawn] = rounds - 1
	var weapon_range: float = stats["range"]
	var noise: float = stats["noise"]
	_cooldown = stats["interval"]

	# Start the ray level with the player so nothing behind them is hit.
	# The crosshair is the middle of the screen, wherever the camera sits.
	# Find what is under it, then attack from the player toward that point,
	# so the camera sitting off to one side does not throw close hits wide.
	var centre := _camera.get_viewport().get_visible_rect().size / 2
	var origin := _camera.project_ray_origin(centre)
	var direction := _camera.project_ray_normal(centre)
	if not _player.is_aiming:
		direction = _stray(direction, stats.get("spread", 0.0) * Upgrades.less(&"steady_aim"))
	var space := _player.get_world_3d().direct_space_state
	var ignored: Array[RID] = [_player.get_rid()]
	if _player.vehicle != null:
		ignored.append(_player.vehicle.get_rid())  # Shots leave through the window.
	var behind := _camera.global_position.distance_to(_pivot.global_position)
	# Look well past the weapon's reach, so that with nothing under the
	# crosshair the attack still goes straight ahead.
	var sight_end := origin + direction * (behind + SIGHT_RANGE)
	var sight := space.intersect_ray(PhysicsRayQueryParameters3D.create(
		origin + direction * behind, sight_end, HIT_MASK, ignored))
	var target: Vector3 = sight.get("position", sight_end)

	var from := _player.get_aim_point()
	var to := from + from.direction_to(target) * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK, ignored)
	var hit := space.intersect_ray(query)
	var victim := hit.get("collider") as Node
	if is_armed:
		_show_tracer(from, hit.get("position", to))
		_player.model.shoot()
		_player.kick_camera(RECOIL_HEAVY if Loadout.ITEMS[drawn].get("kind") == "heavy" else RECOIL)
		if noise > 0.0:
			var heavy: bool = Loadout.ITEMS[drawn].get("kind") == "heavy"
			# A silencer is heard only close by, and sounds like it.
			Sfx.play(&"shot_heavy" if heavy else (&"shot_quiet" if noise < 20.0 else &"shot"), -3.0)
		else:
			Sfx.play(&"click", -6.0)
	else:
		_player.model.punch()
		if victim != null:
			Sfx.play(&"punch", -2.0)

	if noise > 0.0:
		get_tree().call_group(&"witnesses", &"hear_noise", _player.global_position, noise)

	if victim is Civilian and stats.get("tranquilliser", false):
		victim.knock_out(_commit(&"kidnapping"))
	elif victim != null and victim.has_method(&"destroy") and is_armed:
		victim.destroy()  # Something breakable, like a camera.
		if noise > 0.0:
			_commit(&"shots_fired")
	elif victim != null and victim.has_method(&"take_damage"):
		resolve_hit(victim, stats["damage"])
	elif is_armed and noise > 0.0:
		_commit(&"shots_fired")
	return true


func resolve_hit(victim: Node, damage: float) -> void:
	var is_officer := victim is Officer
	var killed: bool = victim.take_damage(damage)
	hit_landed.emit(killed)
	var crime := &"assault"
	if killed:
		crime = &"murder_officer" if is_officer else &"murder"
	var crime_id := _commit(crime)
	if is_officer:
		# Officers have radios: an attack on one is always reported.
		Heat.report_crime(crime, crime_id, _player.global_position)
	if killed:
		victim.die(crime, crime_id)
	else:
		victim.witness_instant_crime(crime, crime_id, true)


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


## Registers a crime that happens in an instant with everyone who can see it.
func _commit(crime: StringName) -> int:
	var crime_id := Heat.new_crime_id()
	get_tree().call_group(&"witnesses", &"witness_instant_crime", crime, crime_id)
	return crime_id


func _stats() -> Dictionary:
	return Loadout.ITEMS[drawn] if drawn != &"" else FISTS


func _on_loadout_changed() -> void:
	if drawn != &"" and not Loadout.is_equipped(drawn):
		draw(&"")
