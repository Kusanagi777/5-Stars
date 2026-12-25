extends SceneTree
## Headless test of saving and loading. Run with:
##   godot --headless --script res://tests/save_test.gd
## Exits with the number of failed checks.
##
## Scripts run this way are compiled before autoloads exist, so tests must not
## name project classes or autoloads as types.

const TEST_PATH := "user://test_save.json"

var _failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var wallet: Node = root.get_node("Wallet")
	var loadout: Node = root.get_node("Loadout")
	var save: Node = root.get_node("SaveGame")
	_check(not save.enabled, "saving is off while tests run, so a real save is never touched")
	save.path = TEST_PATH
	_remove_test_file()
	_check(not save.load_game(), "with no save file there is nothing to load")

	# --- Save and load. ---
	wallet.add_cash(5000)
	wallet.add_loot(600)
	loadout.buy(&"hoodie")
	loadout.buy(&"rifle")
	loadout.buy(&"silenced_pistol")
	loadout.buy(&"smoke")
	loadout.buy(&"smoke")
	loadout.equip(&"hoodie")
	loadout.equip(&"rifle")
	loadout.equip(&"silenced_pistol")
	var cash: int = wallet.cash
	_check(save.save_game() and FileAccess.file_exists(TEST_PATH), "saving writes a file")
	wallet.reset()
	loadout.reset()
	_check(wallet.cash == 0 and not loadout.owns(&"rifle"), "the test wipes everything before loading")
	_check(save.load_game(), "the file loads")
	_check(wallet.cash == cash and wallet.total_earned == 5000, "cash and total earned come back (cash %d)" % wallet.cash)
	_check(wallet.loot_value == 600 and wallet.loot_count == 1, "carried loot comes back")
	_check(loadout.owns(&"hoodie") and loadout.owns(&"rifle") and loadout.owns(&"silenced_pistol"), "owned gear comes back")
	_check(loadout.costume == &"hoodie" and loadout.heavy_back == &"rifle", "the costume and heavy weapon are still equipped")
	_check(loadout.side_arms == [&"pistol", &"silenced_pistol"], "side arms are still equipped, in order (%s)" % [loadout.side_arms])
	_check(loadout.count(&"smoke") == 2, "gadgets come back, counted")
	_check(is_equal_approx(loadout.visibility_multiplier, 0.75), "the costume's effect applies again")

	# --- Saving by itself. ---
	_remove_test_file()
	save.enabled = true
	wallet.add_cash(1)
	_check(not FileAccess.file_exists(TEST_PATH), "a change is not written at once")
	for i in 150:
		await process_frame
	_check(FileAccess.file_exists(TEST_PATH), "a moment after a change, the game saves by itself")
	save.enabled = false

	# --- A damaged or out-of-date file. ---
	var file := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string("not a save file {")
	file.close()
	cash = wallet.cash
	_check(not save.load_game() and wallet.cash == cash, "a damaged file is ignored and nothing is lost")
	file = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "wallet": {"cash": 42},
		"loadout": {"owned": ["laser_cannon", "shotgun"], "costume": "tuxedo", "side_arms": ["rifle", "shotgun"],
			"heavy_back": "shotgun", "heavy_hip": "shotgun"}}))
	file.close()
	_check(save.load_game() and wallet.cash == 42, "a file from another version still loads")
	_check(not loadout.owned.has(&"laser_cannon") and loadout.owns(&"shotgun"), "items that no longer exist are dropped")
	_check(loadout.costume == &"street" and loadout.side_arms.is_empty(), "things that are not owned or do not fit are not equipped")
	_check(loadout.heavy_back == &"shotgun" and loadout.heavy_hip == &"", "one weapon cannot fill two slots")

	# --- New game. ---
	save.enabled = true
	save.new_game()
	save.enabled = false
	_check(wallet.cash == 0 and not loadout.owns(&"shotgun") and loadout.side_arms == [&"pistol"], "a new game starts from nothing")
	wallet.add_cash(999)
	save.load_game()
	_check(wallet.cash == 0, "the new game replaced the old save")

	_remove_test_file()
	print("Save test: %s" % ("PASSED" if _failures == 0 else "%d FAILED" % _failures))
	quit(_failures)


func _remove_test_file() -> void:
	if FileAccess.file_exists(TEST_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok    ", description)
	else:
		_failures += 1
		print("  FAIL  ", description)
