extends Node
## Autoload "Loadout". What the player owns and what they have equipped: one
## costume, two side arms, a heavy weapon on the back and one on the hip.
## Tools work from the moment they are bought and take no slot.

signal changed

const MAX_SIDE_ARMS := 2
## Heat removed by changing into a fresh costume while nobody is watching.
const DESCRIPTION_HEAT := 15.0
## How much quicker people notice someone with a bandana over their face.
const MASK_NOTICE := 1.25
const COLOR_BANDANA := Color(0.5, 0.06, 0.07)

## Everything that can be owned, in shop order. Prices and effects are
## starting values, to tune in play.
##   visibility: multiplies how quickly witnesses notice the player.
##   heat:       multiplies heat from reported crimes.
##   speeds:     multiplies how long jobs of each kind take, by tool tag.
##   loot_capacity: how many pieces of loot can be carried.
##   damage, interval, range, noise: weapon stats. A civilian has 100 health;
##               noise is how far away, in metres, the shot is heard.
##   magazine, reload: rounds held, and seconds to reload.
##   spread:     degrees a shot from the hip can stray. Aimed shots do not.
const ITEMS: Dictionary[StringName, Dictionary] = {
	&"street": {"name": "Street clothes", "kind": "costume", "price": 0,
		"description": "What you walked in wearing.", "color": Color(0.2, 0.45, 0.85)},
	&"hoodie": {"name": "Dark hoodie", "kind": "costume", "price": 300,
		"description": "Witnesses notice you 25% slower.", "color": Color(0.16, 0.17, 0.2), "visibility": 0.75},
	&"ski_mask": {"name": "Ski mask", "kind": "costume", "price": 400,
		"description": "Hides your face. Reports add 40% less heat, but you are noticed 25% faster.",
		"color": Color(0.05, 0.05, 0.05), "heat": 0.6, "visibility": 1.25, "covers_face": true},
	&"bandana": {"name": "Bandana", "kind": "tool", "price": 150,
		"description": "Pull it up (H or D-pad down) before a crime and nobody can describe your face. People notice you 25% faster while it is up."},
	&"crowbar": {"name": "Crowbar", "kind": "tool", "price": 250,
		"description": "Registers and display cases open in half the time. Helps a little with doors.",
		"speeds": {&"smash": 0.5, &"lock": 0.7}},
	&"lock_picks": {"name": "Lock picks", "kind": "tool", "price": 200,
		"description": "Doors open three times faster, and silently.", "speeds": {&"lock": 0.35}},
	&"slim_jim": {"name": "Slim jim", "kind": "tool", "price": 300,
		"description": "Opens a car door quietly, without smashing the window."},
	&"wiring_kit": {"name": "Wiring kit", "kind": "tool", "price": 350,
		"description": "Hot-wires a car in less than half the time.", "speeds": {&"wire": 0.4}},
	&"winch": {"name": "Winch", "kind": "tool", "price": 450,
		"description": "Park with your back bumper by a cash machine, hook it up, and drive off with it."},
	&"duffel_bag": {"name": "Duffel bag", "kind": "tool", "price": 500,
		"description": "Carry six pieces of loot instead of three.", "loot_capacity": 6},
	&"scanner": {"name": "Police scanner", "kind": "tool", "price": 600,
		"description": "Shows how far away the nearest officer is."},
	&"pistol": {"name": "Pistol", "kind": "side_arm", "price": 400,
		"description": "Concealed side arm. Loud.",
		"damage": 50.0, "interval": 0.35, "range": 40.0, "noise": 40.0,
		"magazine": 12, "reload": 1.2, "spread": 3.0},
	&"silenced_pistol": {"name": "Silenced pistol", "kind": "side_arm", "price": 900,
		"description": "Concealed side arm. Only heard close by.",
		"damage": 45.0, "interval": 0.4, "range": 35.0, "noise": 8.0,
		"magazine": 10, "reload": 1.3, "spread": 3.0},
	&"tranquilliser": {"name": "Tranquilliser pistol", "kind": "side_arm", "price": 700,
		"description": "Silent. Knocks a civilian out without killing them. Useless on officers.",
		"damage": 0.0, "interval": 0.3, "range": 20.0, "noise": 0.0, "tranquilliser": true,
		"magazine": 1, "reload": 1.5, "spread": 2.0},
	&"shotgun": {"name": "Shotgun", "kind": "heavy", "price": 1200,
		"description": "Kills in one hit at short range. Officers who see it add heat.",
		"damage": 150.0, "interval": 1.0, "range": 14.0, "noise": 60.0,
		"magazine": 6, "reload": 2.4, "spread": 4.0},
	&"rifle": {"name": "Rifle", "kind": "heavy", "price": 2000,
		"description": "Fast and long-ranged. Officers who see it add heat.",
		"damage": 80.0, "interval": 0.25, "range": 80.0, "noise": 60.0,
		"magazine": 30, "reload": 2.0, "spread": 4.0},
}

const DEFAULT_COSTUME := &"street"
## The player starts with this for now, so shooting can be tried at once.
const STARTING_WEAPON := &"pistol"
const BASE_LOOT_CAPACITY := 3

var owned: Dictionary[StringName, bool] = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
var costume := DEFAULT_COSTUME
var side_arms: Array[StringName] = [STARTING_WEAPON]
var heavy_back := &""
var heavy_hip := &""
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
## How much more loot fits with a partner along to carry some.
const PARTNER_CARRIES := 3
var loot_capacity: int:
	get:
		var capacity := BASE_LOOT_CAPACITY
		for id in owned:
			capacity = maxi(capacity, ITEMS[id].get("loot_capacity", 0))
		if is_inside_tree() and get_tree().get_first_node_in_group(&"partners") != null:
			capacity += PARTNER_CARRIES
		return capacity + int(Upgrades.bonus(&"strong_back"))

# Costumes the police already have a description of. Cleared with the heat.
var _burned_costumes: Dictionary[StringName, bool] = {}


func _ready() -> void:
	Heat.crime_reported.connect(func(_crime: StringName, _position: Vector3) -> void:
		_burned_costumes[costume] = true)
	Heat.heat_changed.connect(func(heat: float) -> void:
		if heat <= 0.0:
			_burned_costumes.clear())


## How much quicker the player's tools make a job of the given kind. The
## best single tool counts.
func time_multiplier(tool_tag: StringName) -> float:
	var best := 1.0
	for id in owned:
		var speeds: Dictionary = ITEMS[id].get("speeds", {})
		best = minf(best, speeds.get(tool_tag, 1.0))
	return best


func owns(id: StringName) -> bool:
	return owned.has(id)


func is_equipped(id: StringName) -> bool:
	return id == costume or id in side_arms or id == heavy_back or id == heavy_hip


## Buys an item if the player can afford it. Returns true on success.
func buy(id: StringName) -> bool:
	if owns(id) or not Wallet.spend(ITEMS[id]["price"]):
		return false
	owned[id] = true
	changed.emit()
	return true


## Pulls the bandana up or down. Returns false if the player has none.
func toggle_mask() -> bool:
	if not owns(&"bandana"):
		return false
	mask_on = not mask_on
	changed.emit()
	return true


func equip(id: StringName) -> void:
	if not owns(id) or is_equipped(id):
		return
	match ITEMS[id]["kind"]:
		"costume":
			_wear(id)
		"side_arm":
			if side_arms.size() >= MAX_SIDE_ARMS:
				side_arms.pop_front()
			side_arms.append(id)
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
	if heavy_back == id:
		heavy_back = &""
	if heavy_hip == id:
		heavy_hip = &""
	changed.emit()


## What the save file keeps.
func to_save() -> Dictionary:
	return {
		"owned": owned.keys(), "costume": costume, "side_arms": side_arms,
		"heavy_back": heavy_back, "heavy_hip": heavy_hip,
	}


## Restores a saved loadout. Anything the save names that no longer exists,
## is not owned, or does not fit its slot is dropped.
func from_save(data: Dictionary) -> void:
	owned = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
	for id: String in data.get("owned", []):
		if ITEMS.has(StringName(id)):
			owned[StringName(id)] = true
	side_arms.clear()
	for id: String in data.get("side_arms", []):
		if _fits(id, "side_arm") and side_arms.size() < MAX_SIDE_ARMS and not side_arms.has(StringName(id)):
			side_arms.append(StringName(id))
	mask_on = false
	var back := str(data.get("heavy_back", ""))
	var hip := str(data.get("heavy_hip", ""))
	heavy_back = StringName(back) if _fits(back, "heavy") else &""
	heavy_hip = StringName(hip) if _fits(hip, "heavy") and hip != back else &""
	var saved_costume := str(data.get("costume", ""))
	costume = StringName(saved_costume) if _fits(saved_costume, "costume") else DEFAULT_COSTUME
	Heat.witness_heat_multiplier = ITEMS[costume].get("heat", 1.0)
	_burned_costumes.clear()
	changed.emit()


func _fits(id: String, kind: String) -> bool:
	var item := StringName(id)
	return owned.has(item) and ITEMS[item]["kind"] == kind


func reset() -> void:
	owned = {DEFAULT_COSTUME: true, STARTING_WEAPON: true}
	side_arms.assign([STARTING_WEAPON])
	mask_on = false
	heavy_back = &""
	heavy_hip = &""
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
