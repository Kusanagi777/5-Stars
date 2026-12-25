extends Node
## Autoload "Loadout". What the player owns and what they have equipped: one
## costume, two side arms, a heavy weapon on the back and one on the hip,
## and something to hit people with. Tools work from the moment they are
## bought and take no slot. Gadgets are carried by number and used up.

signal changed

const MAX_SIDE_ARMS := 2
## Heat removed by changing into a fresh costume while nobody is watching.
const DESCRIPTION_HEAT := 15.0
## How much quicker people notice someone with a bandana over their face.
const MASK_NOTICE := 1.25
const COLOR_BANDANA := Color(0.5, 0.06, 0.07)

const ITEMS := Catalogue.ITEMS

const DEFAULT_COSTUME := &"street"
## The player starts with this for now, so shooting can be tried at once.
const STARTING_WEAPON := &"pistol"
const BASE_LOOT_CAPACITY := 3
const MAX_ARMOUR := 100.0
## What a spare fetches when something found is already owned, as a share
## of its price, and the most that can be.
const SPARE_WORTH := 0.1
const SPARE_MOST := 1500
## Minutes before a crate that has been emptied has gadgets in it again.
const CRATE_REFILL := 20.0
## Each piece of loot past what fits in the pockets takes this much off a
## sprint, up to the most it can take, and from this many there is no
## climbing with it.
const LOAD_SLOWS := 0.025
const LOAD_SLOWS_MOST := 0.3
const LOAD_NO_CLIMB := 9

var owned: Dictionary[StringName, bool] = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
var costume := DEFAULT_COSTUME
var side_arms: Array[StringName] = [STARTING_WEAPON]
var heavy_back := &""
var heavy_hip := &""
## What the player hits people with when no gun is drawn, or &"" for fists.
var melee := &""
## How many of each gadget, and of each kind of ammunition, are carried.
var stock: Dictionary[StringName, int] = {}
## The gadget the use button uses, or &"" with none to use.
var gadget := &""
## Damage the armour being worn can still take.
var armour := 0.0
## True while the bandana is pulled up over the player's face.
var mask_on := false
## True while nobody could describe the player's face.
var face_covered: bool:
	get:
		return mask_on or ITEMS[costume].get("covers_face", false)

## A heavy weapon cannot be concealed.
var carrying_heavy: bool:
	get:
		return heavy_back != &"" or heavy_hip != &""
var visibility_multiplier: float:
	get:
		# One covered face draws the eye as much as another.
		var multiplier: float = ITEMS[costume].get("visibility", 1.0)
		if mask_on and not ITEMS[costume].get("covers_face", false):
			multiplier *= MASK_NOTICE
		return multiplier
var loot_capacity: int:
	get:
		var capacity := BASE_LOOT_CAPACITY
		for id in owned:
			capacity = maxi(capacity, ITEMS[id].get("loot_capacity", 0))
		return capacity + int(Upgrades.bonus(&"strong_back"))

## How much faster the player sprints for what they wear.
var pace: float:
	get:
		var faster: float = ITEMS[costume].get("pace", 1.0)
		for id in owned:
			if ITEMS[id]["kind"] == "tool":
				faster *= ITEMS[id].get("pace", 1.0)
		return faster * (1.0 - minf(maxi(Wallet.loot_count - BASE_LOOT_CAPACITY, 0) * LOAD_SLOWS, LOAD_SLOWS_MOST))

## True with too much loot on the player's back to climb.
var is_laden: bool:
	get:
		return Wallet.loot_count >= LOAD_NO_CLIMB

## What was paid back for things that are no longer in the game when the
## save was loaded, for the display to mention once.
var refunded := 0

# When each hidden crate was last emptied, in seconds, by its key.
var _crates: Dictionary[String, int] = {}
# Costumes the police already have a description of. Cleared with the heat.
var _burned_costumes: Dictionary[StringName, bool] = {}


func _ready() -> void:
	Heat.crime_reported.connect(func(_crime: StringName, _position: Vector3) -> void:
		_burned_costumes[costume] = true)
	Heat.heat_changed.connect(func(heat: float) -> void:
		if heat <= 0.0:
			_burned_costumes.clear())


## How much quicker the player's tools make a job of the given kind. The
## best single tool counts, leaving out noisy ones if it is to be done
## quietly.
func time_multiplier(tool_tag: StringName, quietly := false) -> float:
	var tool := best_tool(tool_tag, quietly)
	return ITEMS[tool]["speeds"][tool_tag] if tool != &"" else 1.0


## The tool the player would use for a job, or &"" for bare hands.
func best_tool(tool_tag: StringName, quietly := false) -> StringName:
	var best := &""
	var best_speed := 1.0
	for id in owned:
		if quietly and ITEMS[id].has("noisy"):
			continue
		var speed: float = (ITEMS[id].get("speeds", {}) as Dictionary).get(tool_tag, 1.0)
		if speed < best_speed:
			best = id
			best_speed = speed
	return best


func owns(id: StringName) -> bool:
	return owned.has(id)


func is_equipped(id: StringName) -> bool:
	return id == costume or id in side_arms or id == heavy_back or id == heavy_hip or id == melee or id == gadget


## How many of a gadget are carried.
func count(id: StringName) -> int:
	return stock.get(id, 0)


## True if there is no use for another: it is owned already, or no more of
## them can be carried.
func is_full(id: StringName) -> bool:
	return count(id) >= ITEMS[id]["most"] if Catalogue.is_stock(id) else owns(id)


## Buys an item if the player can afford it. Returns true on success.
func buy(id: StringName) -> bool:
	if is_full(id) or not Wallet.spend(ITEMS[id]["price"]):
		return false
	_gain(id)
	return true


## Picks something up for nothing. Returns the line that says what became
## of it: a spare of something already owned is worth a little cash.
func find(id: StringName) -> String:
	var item_name: String = ITEMS[id]["name"]
	if is_full(id):
		var worth := clampi(int(ITEMS[id]["price"] * SPARE_WORTH), 10, SPARE_MOST)
		Wallet.add_cash(worth)
		return "%s: you have enough of those. Worth $%s" % [item_name, UiTheme.grouped(worth)]
	_gain(id)
	Juice.popup.emit("+ %s" % item_name, Juice.COLOR_LOOT)
	Sfx.play(&"pickup", -4.0, 0.85)
	return "Found: %s" % item_name


func _gain(id: StringName) -> void:
	if Catalogue.is_stock(id):
		stock[id] = count(id) + 1
		if gadget == &"":
			_pick_gadget()
	else:
		owned[id] = true
		# Something better than bare hands goes straight into them.
		if ITEMS[id]["kind"] == "melee" and melee == &"":
			melee = id
	changed.emit()


## Uses up one of a gadget. Returns false if there are none.
func use_up(id: StringName) -> bool:
	if count(id) <= 0:
		return false
	stock[id] -= 1
	if stock[id] == 0:
		stock.erase(id)
		if gadget == id:
			_pick_gadget()
	changed.emit()
	return true


## The gadgets carried, in shop order.
func gadgets() -> Array[StringName]:
	var carried: Array[StringName] = []
	for id: StringName in ITEMS:
		if ITEMS[id]["kind"] == "gadget" and count(id) > 0:
			carried.append(id)
	return carried


## Moves on to the next gadget carried, or back to the last.
func cycle_gadget(step: int) -> void:
	var carried := gadgets()
	if carried.is_empty():
		return
	gadget = carried[posmod(carried.find(gadget) + step, carried.size())]
	changed.emit()


func _pick_gadget() -> void:
	var carried := gadgets()
	gadget = carried[0] if not carried.is_empty() else &""


## Puts on fresh plates. Returns false if those worn are still whole.
func wear_armour() -> bool:
	if armour >= MAX_ARMOUR:
		return false
	armour = MAX_ARMOUR
	changed.emit()
	return true


## Takes harm on the armour first. Returns what gets through.
func absorb(amount: float) -> float:
	var harm: float = amount * ITEMS[costume].get("protection", 1.0)
	var taken := minf(armour, harm)
	if taken > 0.0:
		armour -= taken
		changed.emit()
	return harm - taken


## True if a crate has never been opened by this player.
func is_new_crate(key: String) -> bool:
	return not _crates.has(key)


func crate_is_full(key: String) -> bool:
	return is_new_crate(key) or Time.get_unix_time_from_system() - _crates[key] > CRATE_REFILL * 60.0


func empty_crate(key: String) -> void:
	_crates[key] = int(Time.get_unix_time_from_system())
	changed.emit()


func crates_found(prefix: String) -> int:
	return _crates.keys().filter(func(key: String) -> bool: return key.begins_with(prefix)).size()


## Pulls the bandana up or down. Returns false if the player has none.
func toggle_mask() -> bool:
	if not owns(&"bandana"):
		return false
	mask_on = not mask_on
	changed.emit()
	return true


func equip(id: StringName) -> void:
	if is_equipped(id) or not (owns(id) or count(id) > 0):
		return
	match ITEMS[id]["kind"]:
		"costume":
			_wear(id)
		"side_arm":
			if side_arms.size() >= MAX_SIDE_ARMS:
				side_arms.pop_front()
			side_arms.append(id)
		"melee":
			melee = id
		"gadget":
			gadget = id
		"heavy":
			if heavy_back == &"":
				heavy_back = id
			elif heavy_hip == &"":
				heavy_hip = id
			else:
				heavy_back = id
	changed.emit()


func unequip(id: StringName) -> void:
	if id == costume and id != DEFAULT_COSTUME:
		_wear(DEFAULT_COSTUME)
	side_arms.erase(id)
	if melee == id:
		melee = &""
	if heavy_back == id:
		heavy_back = &""
	if heavy_hip == id:
		heavy_hip = &""
	changed.emit()


## What the save file keeps.
func to_save() -> Dictionary:
	return {
		"owned": owned.keys(), "costume": costume, "side_arms": side_arms,
		"heavy_back": heavy_back, "heavy_hip": heavy_hip, "melee": melee,
		"stock": stock, "gadget": gadget, "armour": armour, "crates": _crates,
	}


## Restores a saved loadout. Anything the save names that no longer exists,
## is not owned, or does not fit its slot is dropped.
func from_save(data: Dictionary) -> void:
	owned = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
	for id: String in data.get("owned", []):
		if ITEMS.has(StringName(id)) and not Catalogue.is_stock(StringName(id)):
			owned[StringName(id)] = true
	refunded = _worth_withdrawn(data)
	Wallet.banked += refunded
	side_arms.clear()
	for id: String in data.get("side_arms", []):
		if _fits(id, "side_arm") and side_arms.size() < MAX_SIDE_ARMS and not side_arms.has(StringName(id)):
			side_arms.append(StringName(id))
	mask_on = false
	var back := str(data.get("heavy_back", ""))
	var hip := str(data.get("heavy_hip", ""))
	heavy_back = StringName(back) if _fits(back, "heavy") else &""
	heavy_hip = StringName(hip) if _fits(hip, "heavy") and hip != back else &""
	var fists := str(data.get("melee", ""))
	melee = StringName(fists) if _fits(fists, "melee") else &""
	stock.clear()
	var saved_stock: Variant = data.get("stock")
	if saved_stock is Dictionary:
		for id: String in saved_stock:
			var item := StringName(id)
			if ITEMS.has(item) and Catalogue.is_stock(item) and int(saved_stock[id]) > 0:
				stock[item] = mini(int(saved_stock[id]), ITEMS[item]["most"])
	gadget = StringName(str(data.get("gadget", "")))
	if gadget not in gadgets():
		_pick_gadget()
	armour = clampf(float(data.get("armour", 0.0)), 0.0, MAX_ARMOUR)
	_crates.clear()
	var saved_crates: Variant = data.get("crates")
	if saved_crates is Dictionary:
		for key: String in saved_crates:
			_crates[key] = int(saved_crates[key])
	var saved_costume := str(data.get("costume", ""))
	costume = StringName(saved_costume) if _fits(saved_costume, "costume") else DEFAULT_COSTUME
	Heat.witness_heat_multiplier = ITEMS[costume].get("heat", 1.0)
	_burned_costumes.clear()
	changed.emit()


## What the player paid for things in a save that are no longer in the game.
func _worth_withdrawn(data: Dictionary) -> int:
	var worth := 0
	for id: String in data.get("owned", []):
		worth += Catalogue.WITHDRAWN.get(StringName(id), 0)
	var saved_stock: Variant = data.get("stock")
	if saved_stock is Dictionary:
		for id: String in saved_stock:
			worth += Catalogue.WITHDRAWN.get(StringName(id), 0) * maxi(int(saved_stock[id]), 0)
	return worth


func _fits(id: String, kind: String) -> bool:
	var item := StringName(id)
	return owned.has(item) and ITEMS[item]["kind"] == kind


func reset() -> void:
	owned = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
	side_arms.assign([STARTING_WEAPON])
	mask_on = false
	heavy_back = &""
	heavy_hip = &""
	melee = &""
	stock.clear()
	gadget = &""
	armour = 0.0
	_crates.clear()
	_burned_costumes.clear()
	_wear(DEFAULT_COSTUME)
	changed.emit()


func _wear(id: StringName) -> void:
	costume = id
	Heat.witness_heat_multiplier = ITEMS[id].get("heat", 1.0)
	# Changing into something the police have not seen, while nobody is
	# watching, throws off their description.
	if not _burned_costumes.has(id) and Heat.shake_description(DESCRIPTION_HEAT):
		_burned_costumes[id] = true
