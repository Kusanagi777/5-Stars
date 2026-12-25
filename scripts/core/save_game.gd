extends Node
## Autoload "SaveGame". Keeps the one persistent save: cash, carried loot,
## everything owned and equipped, the map as far as it is explored, and
## the criminal profile, and how far the player has climbed. It loads when the game starts and
## saves by itself a moment after anything changes, and again on quitting.
## Heat, the police and the state of the city are not saved: every session
## starts fresh on the street.

const DEFAULT_PATH := "user://save.json"
const VERSION := 1
## Seconds after a change before it is written, so a burst of changes is
## one write.
const SAVE_DELAY := 1.0

var path := DEFAULT_PATH
## Off when a script is run from the command line, so the automated tests
## never read or overwrite a real save.
var enabled := true

var _dirty := false
var _wait := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = not OS.get_cmdline_args().has("--script")
	if enabled:
		load_game()
	Wallet.changed.connect(_mark_dirty)
	Loadout.changed.connect(_mark_dirty)
	Upgrades.changed.connect(_mark_dirty)
	CityMap.changed.connect(_mark_dirty)
	Profile.changed.connect(_mark_dirty)
	Career.changed.connect(_mark_dirty)


func _process(delta: float) -> void:
	if not _dirty:
		return
	_wait -= delta
	if _wait <= 0.0:
		save_game()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and enabled and (_dirty or CityMap.unsaved):
		save_game()


## Writes the save file now. Returns false if it could not be written.
func save_game() -> bool:
	_dirty = false
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("Could not write the save file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify({
		"version": VERSION,
		"wallet": Wallet.to_save(),
		"loadout": Loadout.to_save(),
		"upgrades": Upgrades.to_save(),
		"map": CityMap.to_save(),
		"profile": Profile.to_save(),
		"career": Career.to_save(),
	}, "\t"))
	return true


## Reads the save file, if there is a usable one. Returns true if it loaded.
func load_game() -> bool:
	if not FileAccess.file_exists(path):
		return false
	var json := JSON.new()
	var data: Variant = null
	if json.parse(FileAccess.get_file_as_string(path)) == OK:
		data = json.data
	if data is not Dictionary or data.get("wallet") is not Dictionary or data.get("loadout") is not Dictionary:
		push_warning("The save file could not be read, so it was ignored.")
		return false
	Wallet.from_save(data["wallet"])
	Loadout.from_save(data["loadout"])
	# Saves from before upgrades existed have none.
	var upgrades: Variant = data.get("upgrades")
	Upgrades.from_save(upgrades if upgrades is Dictionary else {})
	# Nor a map, from before there was one.
	var map: Variant = data.get("map")
	CityMap.from_save(map if map is Dictionary else {})
	var profile: Variant = data.get("profile")
	Profile.from_save(profile if profile is Dictionary else {})
	var career: Variant = data.get("career")
	Career.from_save(career if career is Dictionary else {})
	_dirty = false
	return true


## Wipes the save and starts again with nothing.
func new_game() -> void:
	Heat.reset()
	Wallet.reset()
	Loadout.reset()
	Upgrades.reset()
	CityMap.reset()
	Profile.reset()
	Career.reset()
	if enabled:
		save_game()
	var tree := get_tree()
	tree.paused = false
	if tree.current_scene != null:
		tree.reload_current_scene()


func _mark_dirty() -> void:
	if enabled and not _dirty:
		_dirty = true
		_wait = SAVE_DELAY
