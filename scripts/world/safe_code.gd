class_name SafeCode
extends Node3D
## Somebody has written the code to a safe on a scrap of paper and left it
## lying about. Reading it is no crime, and with the code the safe opens in
## a moment instead of having to be cracked.

const READ_TIME := 0.8
const OPEN_TIME := 1.2
const COLOR_PAPER := Color(0.98, 0.93, 0.55)

signal learned


## A note lying flat on whatever is at this node.
static func create() -> SafeCode:
	var note := SafeCode.new()
	note.name = "SafeCode"
	Greybox.box(note, "Paper", Vector3(0, 0.01, 0), Vector3(0.24, 0.012, 0.17), COLOR_PAPER, false)
	Greybox.box(note, "Writing", Vector3(0, 0.018, 0), Vector3(0.15, 0.004, 0.03), Color(0.15, 0.15, 0.3), false)
	var read := Interactable.create("read the note", READ_TIME, &"", true, 0.9)
	read.completed.connect(func(_player: Player) -> void:
		note.learned.emit()
		note.get_tree().call_group(&"hud", &"say", "It is the code to a safe in this building"))
	note.add_child(read)
	return note


## Changes a safe from one that has to be cracked to one that opens.
static func unlock(safe: Interactable) -> void:
	safe.prompt = "open the safe with its code"
	safe.hold_time = OPEN_TIME
	safe.tool_tag = &""
