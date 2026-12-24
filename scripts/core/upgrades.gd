extends Node
## Autoload "Upgrades". Lasting improvements to the player, bought with
## cash at the black market. Each has three levels, and each level costs
## more than the last. Other scripts ask for the effect by name.

signal changed

const MAX_LEVEL := 3
const PRICES: Array[int] = [500, 1200, 2500]

## Every upgrade, in shop order. `step` is what one level adds: a share of
## the base value, except where the description says otherwise.
const STATS: Dictionary[StringName, Dictionary] = {
	&"running": {"name": "Running", "step": 0.08, "description": "Sprint 8% faster per level."},
	&"toughness": {"name": "Toughness", "step": 20.0, "description": "20 more health per level."},
	&"quick_hands": {"name": "Quick hands", "step": 0.12,
		"description": "Locks, registers, hot-wiring and every other job take 12% less time per level."},
	&"low_profile": {"name": "Low profile", "step": 0.1, "description": "Witnesses notice you 10% slower per level."},
	&"strong_back": {"name": "Strong back", "step": 1.0, "description": "Carry one more piece of loot per level."},
	&"driving": {"name": "Driving", "step": 0.06, "description": "Cars you drive are 6% faster per level."},
	&"steady_aim": {"name": "Steady aim", "step": 0.25,
		"description": "Shots from the hip stray 25% less per level, and reloads are 10% quicker."},
}
## Share of the reload time one level of steady aim takes off.
const RELOAD_STEP := 0.1

var levels: Dictionary[StringName, int] = {}


func level(id: StringName) -> int:
	return levels.get(id, 0)


## What the next level costs, or 0 when there is none.
func price(id: StringName) -> int:
	return PRICES[level(id)] if level(id) < MAX_LEVEL else 0


## Buys the next level if there is one and the cash for it.
func buy(id: StringName) -> bool:
	if not STATS.has(id) or level(id) >= MAX_LEVEL or not Wallet.spend(price(id)):
		return false
	levels[id] = level(id) + 1
	changed.emit()
	return true


## Number to multiply a speed by: 1 with no levels, more with each one.
func faster(id: StringName) -> float:
	return 1.0 + _gain(id)


## Number to multiply a time or a chance by: 1 with no levels, less with each.
func less(id: StringName) -> float:
	return maxf(1.0 - _gain(id), 0.1)


## A plain amount to add, such as health or loot.
func bonus(id: StringName) -> float:
	return _gain(id)


func reload_multiplier() -> float:
	return 1.0 - RELOAD_STEP * level(&"steady_aim")


func to_save() -> Dictionary:
	var saved := {}
	for id in levels:
		saved[String(id)] = levels[id]
	return saved


func from_save(data: Dictionary) -> void:
	levels.clear()
	for id: String in data:
		if STATS.has(StringName(id)):
			levels[StringName(id)] = clampi(int(data[id]), 0, MAX_LEVEL)
	changed.emit()


func reset() -> void:
	levels.clear()
	changed.emit()


func _gain(id: StringName) -> float:
	return STATS[id]["step"] * level(id)
