class_name Atm
extends Node3D
## A cash machine. Cash paid in is safe from the police, and the shops take
## it from the bank once the player's pockets are empty.

const SIZE := Vector3(0.8, 1.7, 0.4)
const DEPOSIT_TIME := 1.5
const COLOR_CASE := Color(0.18, 0.28, 0.4)
const COLOR_SCREEN := Color(0.35, 0.75, 0.9)


## A machine whose front faces +Z and whose back is on this node's origin.
static func create() -> Atm:
	var atm := Atm.new()
	atm.name = "Atm"
	Greybox.box(atm, "Case", Vector3(0, SIZE.y / 2, SIZE.z / 2), SIZE, COLOR_CASE)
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
	var deposit := Interactable.create("bank your cash", DEPOSIT_TIME, &"", false, 1.0)
	deposit.position = Vector3(0, 1.0, SIZE.z + 0.2)
	deposit.usable_when = func(_player: Player) -> bool: return Wallet.cash > 0
	deposit.dynamic_prompt = func(_player: Player) -> String: return "bank your $%d" % Wallet.cash
	deposit.completed.connect(func(_player: Player) -> void:
		Wallet.deposit()
		Sfx.play(&"cash", -4.0))
	atm.add_child(deposit)
	atm.add_to_group(&"atms")
	return atm
