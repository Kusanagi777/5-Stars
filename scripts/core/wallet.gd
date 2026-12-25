extends Node
## Autoload "Wallet". The player's cash and the stolen goods they carry.
## Loot is worth nothing until it is sold to the fence.

signal changed

## How near a car must be parked for the fence to unload its trunk.
const FENCE_REACH := 20.0
## What a fence pays on the dollar for marked money.
const MARKED_RATE := 0.65

## Cash in the player's pockets, part of which is lost on being caught.
var cash := 0
## Cash paid in at an ATM, which is not.
var banked := 0
## Money with its numbers on a list, from banks and armoured trucks. No
## shop or cash machine takes it; a fence swaps it for less than its face.
var marked := 0
## Everything the player can spend.
var funds: int:
	get:
		return cash + banked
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


## Marked money, which is not worth anything until it is swapped.
func add_marked(amount: int) -> void:
	marked += amount
	Sfx.play(&"cash", -4.0)
	changed.emit()


## What a fence would pay for the marked money carried.
var marked_worth: int:
	get:
		return int(marked * MARKED_RATE)


func has_room() -> bool:
	return loot_count < Loadout.loot_capacity


func add_loot(value: int) -> void:
	loot_count += 1
	loot_value += value
	changed.emit()


## Takes up to `count` pieces out of the bag, at their average worth, and
## returns what they are worth together.
func take_loot(count: int) -> int:
	var taken := mini(count, loot_count)
	if taken <= 0:
		return 0
	var value := loot_value * taken / loot_count
	loot_count -= taken
	loot_value -= value
	changed.emit()
	return value


## Hands over one piece worth this much.
func give_up(value: int) -> void:
	loot_count = maxi(loot_count - 1, 0)
	loot_value = maxi(loot_value - value, 0)
	changed.emit()


## Puts pieces back in the bag from where they were stashed.
func return_loot(count: int, value: int) -> void:
	loot_count += count
	loot_value += value
	changed.emit()


## Pays all the cash carried into the bank.
func deposit() -> void:
	banked += cash
	cash = 0
	changed.emit()


## Turns all carried loot and marked money into cash and returns the amount paid. With the
## place it is sold at, loot in the trunk of a car parked by goes too.
func sell_loot(at := Vector3.INF) -> int:
	var goods := loot_value
	if at.is_finite():
		for car: Car in get_tree().get_nodes_in_group(&"cars"):
			if car.trunk_count > 0 and car.global_position.distance_to(at) < FENCE_REACH:
				goods += car.empty_trunk()
	# What a fence will pay depends on who they think they are dealing with.
	var paid := roundi(goods * Profile.fence_rate()) + marked_worth
	marked = 0
	loot_value = 0
	loot_count = 0
	if paid > 0:
		add_cash(paid)
	return paid


## What a fence's counter offers.
func fence_prompt() -> String:
	if marked <= 0:
		return "sell your loot"
	var swap := "swap $%s of marked money for $%s" % [UiTheme.grouped(marked), UiTheme.grouped(marked_worth)]
	return "sell your loot and " + swap if loot_value > 0 else swap


## Pays for something if there is enough money, from the pocket first and
## then the bank. Returns true on success.
func spend(amount: int) -> bool:
	if amount > funds:
		return false
	var from_pocket := mini(amount, cash)
	cash -= from_pocket
	banked -= amount - from_pocket
	changed.emit()
	return true


## Gives back money that was spent on something that did not happen.
func refund(amount: int) -> void:
	cash += amount
	changed.emit()


## Being caught: all carried loot and marked money is taken along with a share of the cash
## carried. The bank, and loot stashed in a car, are left alone.
## Returns the cash lost.
func confiscate(cash_share: float) -> int:
	var cash_lost := int(cash * cash_share)
	cash -= cash_lost
	marked = 0
	loot_value = 0
	loot_count = 0
	changed.emit()
	return cash_lost


## What the save file keeps. Car keys are not kept: the cars they fit are
## gone when the game closes. For the same reason loot left in a trunk is
## saved as if it were in the bag.
func to_save() -> Dictionary:
	var value := loot_value
	var count := loot_count
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		value += car.trunk_value
		count += car.trunk_count
	return {"cash": cash, "banked": banked, "marked": marked, "loot_value": value, "loot_count": count, "total_earned": total_earned}


func from_save(data: Dictionary) -> void:
	cash = maxi(int(data.get("cash", 0)), 0)
	banked = maxi(int(data.get("banked", 0)), 0)
	marked = maxi(int(data.get("marked", 0)), 0)
	loot_value = maxi(int(data.get("loot_value", 0)), 0)
	loot_count = maxi(int(data.get("loot_count", 0)), 0)
	total_earned = maxi(int(data.get("total_earned", 0)), 0)
	changed.emit()


func reset() -> void:
	for car: Car in get_tree().get_nodes_in_group(&"cars"):
		car.empty_trunk()
	car_keys.clear()
	cash = 0
	banked = 0
	marked = 0
	loot_value = 0
	loot_count = 0
	total_earned = 0
	changed.emit()
