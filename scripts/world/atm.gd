class_name Atm
extends Node3D
## A cash machine. Cash paid in is safe from the police, and the shops take
## it from the bank once the player's pockets are empty. With a winch and a
## car parked by it the whole machine can be torn out of the wall.

const SIZE := Vector3(0.8, 1.7, 0.4)
const DEPOSIT_TIME := 1.5
const COLOR_CASE := Color(0.18, 0.28, 0.4)
const COLOR_SCREEN := Color(0.35, 0.75, 0.9)
## How close the player has to be for a new machine not to appear.
const OUT_OF_SIGHT := 60.0

var deposit: Interactable
var hook: Interactable
## What has been done with the machine, or null while it is in its wall.
var tow: AtmTow
var _case: StaticBody3D
var _gone_left := 0.0


## A machine whose front faces +Z and whose back is on this node's origin.
static func create() -> Atm:
	var atm := Atm.new()
	atm.name = "Atm"
	atm._case = Greybox.box(atm, "Case", Vector3(0, SIZE.y / 2, SIZE.z / 2), SIZE, COLOR_CASE)
	Greybox.box(atm, "Screen", Vector3(0, 1.25, SIZE.z), Vector3(0.45, 0.3, 0.04), COLOR_SCREEN, false)
	Greybox.box(atm, "Shelf", Vector3(0, 0.95, SIZE.z + 0.06), Vector3(0.6, 0.06, 0.16), COLOR_CASE.lightened(0.3), false)
	var label := Label3D.new()
	label.text = "ATM"
	label.font_size = 48
	label.outline_size = 8
	label.pixel_size = 0.006
	label.modulate = COLOR_SCREEN
	label.position = Vector3(0, SIZE.y + 0.15, SIZE.z / 2)
	atm.add_child(label)
	atm.deposit = Interactable.create("bank your cash", DEPOSIT_TIME, &"", false, 1.0)
	atm.deposit.position = Vector3(0, 1.0, SIZE.z + 0.2)
	atm.deposit.usable_when = func(_player: Player) -> bool: return Wallet.cash > 0
	atm.deposit.dynamic_prompt = func(_player: Player) -> String: return "bank your $%s" % UiTheme.grouped(Wallet.cash)
	atm.deposit.completed.connect(func(_player: Player) -> void:
		Wallet.deposit()
		Sfx.play(&"cash", -4.0))
	atm.add_child(atm.deposit)
	# Round the side of it, so it does not get in the way of banking.
	atm.hook = Interactable.create("hook your car's winch to the cash machine", AtmTow.HOOK_TIME, &"atm_robbery", false, 1.0)
	atm.hook.position = Vector3(SIZE.x / 2 + 0.5, 1.0, SIZE.z + 0.2)
	atm.hook.usable_when = func(player: Player) -> bool: return atm._can_hook(player)
	atm.hook.completed.connect(func(player: Player) -> void:
		AtmTow.hook_up(atm, player.last_car, atm.hook.last_crime_id)
		Sfx.play_at(&"lock", atm.global_position)
		atm.get_tree().call_group(&"hud", &"say", "Hooked up. Take a run at it to tear it out of the wall", 6.0))
	atm.add_child(atm.hook)
	atm.add_to_group(&"atms")
	return atm


func _can_hook(player: Player) -> bool:
	if not Loadout.owns(&"winch") or tow != null or not is_instance_valid(player.last_car):
		return false
	var car := player.last_car
	return car.driver == null and AtmTow.behind(car) == null \
		and car.to_global(Vector3(0, 0.55, Car.SIZE.z / 2)).distance_to(global_position) < AtmTow.REACH


func taken_by(new_tow: AtmTow) -> void:
	tow = new_tow


func _physics_process(delta: float) -> void:
	if _gone_left > 0.0:
		_gone_left -= delta
		if _gone_left <= 0.0:
			var player := get_tree().get_first_node_in_group(&"player") as Player
			if player != null and player.global_position.distance_to(global_position) < OUT_OF_SIGHT:
				_gone_left = 5.0
			else:
				_show(true)
				tow = null
		return
	if tow == null:
		return
	if not is_instance_valid(tow):
		tow = null
	elif tow.is_out:
		_gone_left = AtmTow.REPLACED_AFTER
		_show(false)


## Puts the machine in its wall or takes it out.
func _show(there: bool) -> void:
	visible = there
	deposit.enabled = there
	hook.enabled = there
	_case.collision_layer = 1 if there else 0
