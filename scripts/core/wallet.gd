extends Node
## Autoload "Wallet". The player's cash and the stolen goods they carry.
## Loot is worth nothing until it is sold to the fence.

signal changed

var cash := 0
var loot_value := 0
## How many pieces of loot are being carried. The bag only holds so many.
var loot_count := 0
## Keys taken from car owners, by the car's key id.
var car_keys: Dictionary[int, bool] = {}
## Everything earned so far. This is the score.
var total_earned := 0


func add_key(key_id: int) -> void:
	car_keys[key_id] = true
	changed.emit()


func has_key(key_id: int) -> bool:
	return car_keys.has(key_id)


func add_cash(amount: int) -> void:
	cash += amount
	total_earned += amount
	changed.emit()


func has_room() -> bool:
	return loot_count < Loadout.loot_capacity


func add_loot(value: int) -> void:
	loot_count += 1
	loot_value += value
	changed.emit()


## Turns all carried loot into cash and returns the amount paid.
func sell_loot() -> int:
	var paid := loot_value
	loot_value = 0
	loot_count = 0
	if paid > 0:
		add_cash(paid)
	return paid


## Pays for something if there is enough cash. Returns true on success.
func spend(amount: int) -> bool:
	if amount > cash:
		return false
	cash -= amount
	changed.emit()
	return true


## Being caught: all carried loot is taken along with a share of cash.
## Returns the cash lost.
func confiscate(cash_share: float) -> int:
	var cash_lost := int(cash * cash_share)
	cash -= cash_lost
	loot_value = 0
	loot_count = 0
	changed.emit()
	return cash_lost


## What the save file keeps. Car keys are not kept: the cars they fit are
## gone when the game closes.
func to_save() -> Dictionary:
	return {"cash": cash, "loot_value": loot_value, "loot_count": loot_count, "total_earned": total_earned}


func from_save(data: Dictionary) -> void:
	cash = maxi(int(data.get("cash", 0)), 0)
	loot_value = maxi(int(data.get("loot_value", 0)), 0)
	loot_count = maxi(int(data.get("loot_count", 0)), 0)
	total_earned = maxi(int(data.get("total_earned", 0)), 0)
	changed.emit()


func reset() -> void:
	car_keys.clear()
	cash = 0
	loot_value = 0
	loot_count = 0
	total_earned = 0
	changed.emit()
