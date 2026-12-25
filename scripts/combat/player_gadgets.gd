class_name PlayerGadgets
extends Node
## Using what the player carries by number: throwing it, laying it down or
## taking it. One button uses the gadget that is picked, another moves on
## to the next.

const COOLDOWN := 0.7
const THROW_SPEED := 17.0
## Throws go up a little from where the camera looks.
const THROW_LIFT := 0.16
const CHARGE_SPEED := 9.0
const JAM_TIME := 45.0
const JAM_REACH := 40.0
const JAM_EVERY := 0.5
const THROWN: Array[StringName] = [&"grenade", &"molotov", &"smoke", &"flashbang", &"decoy", &"charge", &"magazine", &"sleep_gas"]
## Things there is no using from behind the wheel.
const ON_FOOT: Array[StringName] = [&"box", &"binoculars", &"balloon", &"camo"]

## The charge that is waiting to be set off, or null.
var charge: Throwable
## Seconds of jamming left.
var jam_left := 0.0

var _cooldown := 0.0
var _jam_wait := 0.0

@onready var _player: Player = get_parent()


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	_update_jammer(delta)
	if _player.is_riding:
		return
	if _player.combat.wheel_open:
		if Input.is_action_just_pressed("gadget_next"):
			Loadout.cycle_gadget(1)
		return
	# Leaning out of a car to aim, the D-pad picks a side arm instead.
	if _player.vehicle != null and Input.is_action_pressed("drive_aim") and _player.is_on_controller():
		return
	if Input.is_action_just_pressed("gadget"):
		use()
	elif Input.is_action_just_pressed("gadget_next"):
		Loadout.cycle_gadget(1)


## True while a charge is out: the button sets it off.
func has_charge_out() -> bool:
	return is_instance_valid(charge) and not charge.is_queued_for_deletion()


## Uses the gadget that is picked. Returns false if it could not be.
func use() -> bool:
	if _cooldown > 0.0 or _player.is_stunned or _player.is_surrendering or _player.is_mantling:
		return false
	if has_charge_out():
		if not charge.is_stuck:
			return false  # Still in the air.
		_cooldown = COOLDOWN
		Sfx.play(&"click")
		charge.detonate()
		charge = null
		return true
	var id := Loadout.gadget
	if id == &"" or _player.carried != null and id in THROWN:
		return false
	if _player.vehicle != null and id in ON_FOOT:
		return _refuse("Not from behind the wheel")
	if (_player.sneak.is_boxed or _player.sneak.is_spying) and id not in [&"box", &"binoculars"]:
		_player.sneak.drop_box()
		_player.sneak.is_spying = false
	if not _apply(id):
		return false
	_cooldown = COOLDOWN
	if not Loadout.ITEMS[id].get("keeps", false):
		Loadout.use_up(id)
	return true


## Does what the gadget does. Returns false if there is no call for it now.
func _apply(id: StringName) -> bool:
	if id in THROWN:
		_throw(id)
		return true
	match id:
		&"medkit":
			if _player.health >= _player.max_health:
				return _refuse("You are not hurt")
			_player.health = _player.max_health
			Sfx.play(&"pickup", 0.0, 0.7)
		&"armour_plates":
			if not Loadout.wear_armour():
				return _refuse("Your body armour is still whole")
			Sfx.play(&"reload", -2.0, 0.7)
		&"adrenaline":
			_player.take_adrenaline()
			_player.combat.focus = 1.0
			Sfx.play(&"star_up", -4.0, 1.3)
		&"jammer":
			if jam_left > 0.0:
				return _refuse("The jammer is already running")
			jam_left = JAM_TIME
			PhoneMast.jam_left = maxf(PhoneMast.jam_left, JAM_TIME)
			Sfx.play(&"star_down", -4.0, 1.4)
			get_tree().call_group(&"hud", &"say", "Cameras and phones nearby are out for %d seconds" % int(JAM_TIME))
		&"spikes":
			if not _lay_spikes():
				return _refuse("There is no room for spikes here")
		&"box":
			return _player.sneak.toggle_box() or _refuse("There is no getting into a box just now")
		&"binoculars":
			return _player.sneak.toggle_spy()
		&"sonar":
			if not _player.sneak.ping():
				return _refuse("The sonar is still recharging")
			return true
		&"camo":
			if not _player.sneak.start_camo():
				return _refuse("The camouflage is already on")
		&"balloon":
			var why_not := _player.sneak.send_up()
			if why_not != "":
				return _refuse(why_not)
	if _player.vehicle == null:
		_player.model.reach()
	return true


func _refuse(why: String) -> bool:
	get_tree().call_group(&"hud", &"say", why)
	return false


func _throw(id: StringName) -> void:
	var camera := _player.get_viewport().get_camera_3d()
	var ahead := -camera.global_basis.z
	var moving := (ahead + Vector3.UP * THROW_LIFT).normalized() * (CHARGE_SPEED if id == &"charge" else THROW_SPEED)
	var from := _player.get_aim_point() + Vector3.UP * 0.4
	if _player.vehicle != null:
		moving += _player.vehicle.velocity
	else:
		moving += _player.velocity * 0.5
		_player.face(ahead)
		_player.model.throw()
	Sfx.play(&"draw", -4.0, 0.8)
	var thing := Throwable.launch(_player, id, from, moving)
	if id == &"charge":
		charge = thing


## Across the road behind the player, or behind the car.
func _lay_spikes() -> bool:
	var car := _player.vehicle
	var ahead := -car.global_basis.z if car != null else _player.facing
	ahead = (ahead * Vector3(1, 0, 1)).normalized()
	var spot := _player.global_position - ahead * (3.6 if car != null else 1.2)
	var space := _player.get_world_3d().direct_space_state
	var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.5, spot + Vector3.DOWN * 3.0, 1))
	if ground.is_empty():
		return false
	_player.get_parent().add_child(SpikeStrip.lay(ground["position"], atan2(-ahead.x, -ahead.z)))
	Sfx.play_at(&"reload", ground["position"], 0.0, 0.6)
	return true


func _update_jammer(delta: float) -> void:
	if jam_left <= 0.0:
		return
	jam_left = maxf(jam_left - delta, 0.0)
	_jam_wait -= delta
	if _jam_wait > 0.0:
		return
	_jam_wait = JAM_EVERY
	for camera: SecurityCamera in get_tree().get_nodes_in_group(&"cameras"):
		if camera.global_position.distance_to(_player.global_position) < JAM_REACH:
			camera.switch_off(JAM_EVERY * 2.0)
