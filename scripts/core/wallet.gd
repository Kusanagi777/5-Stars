extends Node
## Autoload "Wallet". The player's cash and the stolen goods they carry.
## Loot is worth nothing until it is sold to the fence.

signal changed

var cash := 0
var loot_value := 0
## Everything earned so far. This is the score.
var total_earned := 0


func add_cash(amount: int) -> void:
	cash += amount
	total_earned += amount
	changed.emit()


func add_loot(value: int) -> void:
	loot_value += value
	changed.emit()


## Turns all carried loot into cash and returns the amount paid.
func sell_loot() -> int:
	var paid := loot_value
	loot_value = 0
	if paid > 0:
		add_cash(paid)
	return paid


func reset() -> void:
	cash = 0
	loot_value = 0
	total_earned = 0
	changed.emit()
