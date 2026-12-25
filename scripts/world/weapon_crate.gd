class_name WeaponCrate
extends Node3D
## A crate somebody has hidden: on a rooftop, behind a dumpster, down a
## side street. The first time it is opened there is a piece of gear in it
## that the player does not have, and gadgets. After that it only ever has
## gadgets, and takes a while to have those again. What has been opened is
## saved with the loadout.

const OPEN_TIME := 1.2
const SIZE := Vector3(1.0, 0.45, 0.55)
const COLOR := Color(0.27, 0.31, 0.17)
const COLOR_TRIM := Color(0.14, 0.15, 0.1)
## Crates of the old centre have keys that start with this.
const TOWN := "town/"

## How many there are in the old centre.
static var town_count := 0

var key := ""
## How good what is in it is: which of the lists in `Catalogue`.
var tier := 0

var _lid: Node3D
var _use: Interactable


static func create(its_key: String, its_tier: int) -> WeaponCrate:
	var crate := WeaponCrate.new()
	crate.name = "WeaponCrate"
	crate.key = its_key
	crate.tier = its_tier
	return crate


func _ready() -> void:
	add_to_group(&"weapon_crates")
	Greybox.box(self, "Crate", Vector3(0, SIZE.y / 2, 0), SIZE, COLOR)
	for side: float in [-1.0, 1.0]:
		Greybox.box(self, "Band", Vector3(side * SIZE.x * 0.33, SIZE.y / 2, 0), Vector3(0.07, SIZE.y + 0.02, SIZE.z + 0.03), COLOR_TRIM, false)
	_lid = Node3D.new()
	_lid.position = Vector3(0, SIZE.y, SIZE.z / 2)
	add_child(_lid)
	Greybox.box(_lid, "Lid", Vector3(0, 0.035, -SIZE.z / 2), Vector3(SIZE.x + 0.04, 0.07, SIZE.z + 0.04), COLOR.lightened(0.08), false)
	_use = Interactable.create("open the crate", OPEN_TIME, &"", false, 1.3)
	_use.position.y = SIZE.y
	_use.usable_when = func(_player: Player) -> bool: return Loadout.crate_is_full(key)
	_use.completed.connect(func(_player: Player) -> void: _open())
	add_child(_use)
	_lid.rotation.x = 0.0 if Loadout.crate_is_full(key) else 1.9


func _open() -> void:
	var is_new := Loadout.is_new_crate(key)
	Loadout.empty_crate(key)
	Sfx.play_at(&"lock", global_position)
	_lid.create_tween().tween_property(_lid, "rotation:x", 1.9, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var names := PackedStringArray()
	if is_new:
		names.append(_take(Catalogue.crate_gear(tier)))
	for index in 2:
		names.append(_take((Catalogue.CRATE_GADGETS[tier] as Array).pick_random()))
	var line := "Found %s" % ", ".join(names)
	if is_new and key.begins_with(TOWN):
		line += "\nCrates found in the old centre: %d of %d" % [Loadout.crates_found(TOWN), town_count]
	get_tree().call_group(&"hud", &"say", line, 6.0)


func _take(id: StringName) -> String:
	var spare := Loadout.is_full(id)
	Loadout.find(id)
	return "%s%s" % [(Loadout.ITEMS[id]["name"] as String).to_lower(), " (spare, sold)" if spare else ""]
