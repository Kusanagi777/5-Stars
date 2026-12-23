class_name Store
extends Node3D
## A walk-in corner store with a clerk, a cash register and a display case.
## The register pays cash on the spot; the display case gives loot that has
## to be sold to the fence. The door is on the south wall.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")

const REGISTER_CASH := 200
const DISPLAY_CASE_LOOT := 600
## Seconds until a robbed register or display case is full again.
const RESTOCK_TIME := 90.0
## Seconds between checks that replace a clerk who has been killed.
const CLERK_REPLACE_TIME := 120.0

const COLOR_COUNTER := Color(0.35, 0.25, 0.18)
const COLOR_SHELF := Color(0.6, 0.6, 0.62)
const COLOR_REGISTER := Color(0.1, 0.1, 0.12)
const COLOR_CASE := Color(0.75, 0.85, 0.95)
const COLOR_CLERK := Color(0.85, 0.3, 0.3)

var register: Interactable
var display_case: Interactable
var clerk: Civilian


## Builds the store centred on this node, with its floor at this node's height.
func build(size: Vector3, color: Color) -> void:
	Greybox.shell(self, size, color, "south")
	_build_interior()
	Greybox.sign(self, "CORNER STORE", "south", Vector2(size.x, size.z), 3.4)


func _build_interior() -> void:
	Greybox.box(self, "Counter", Vector3(3, 0.5, -4), Vector3(5, 1.0, 0.8), COLOR_COUNTER)
	Greybox.box(self, "Shelf", Vector3(-2.5, 0.7, 2.5), Vector3(0.8, 1.4, 7), COLOR_SHELF)
	Greybox.box(self, "Shelf", Vector3(2.5, 0.7, 2.5), Vector3(0.8, 1.4, 5), COLOR_SHELF)

	var register_box := Greybox.box(self, "Register", Vector3(4.5, 1.15, -4), Vector3(0.5, 0.3, 0.5), COLOR_REGISTER, false)
	register = Interactable.create("empty the register", 3.0, &"store_robbery", true)
	register.completed.connect(func(_player: Player) -> void: Wallet.add_cash(REGISTER_CASH))
	register.tool_tag = &"smash"
	register.restock_time = RESTOCK_TIME
	register.add_to_group(&"register")
	register_box.add_child(register)

	var case_box := Greybox.box(self, "DisplayCase", Vector3(-6.3, 0.55, 5.5), Vector3(1.2, 1.1, 2.0), COLOR_CASE)
	display_case = Interactable.create("clear out the display case", 5.0, &"store_robbery", true, 1.0)
	display_case.completed.connect(func(_player: Player) -> void: Wallet.add_loot(DISPLAY_CASE_LOOT))
	display_case.tool_tag = &"smash"
	display_case.usable_when = func(_player: Player) -> bool: return Wallet.has_room()
	display_case.restock_time = RESTOCK_TIME
	display_case.add_to_group(&"display_case")
	case_box.add_child(display_case)

	_hire_clerk()
	var staffing := Timer.new()
	staffing.wait_time = CLERK_REPLACE_TIME
	staffing.autostart = true
	staffing.timeout.connect(func() -> void:
		if not is_instance_valid(clerk):
			_hire_clerk())
	add_child(staffing)


## The clerk alternates between the counter (watching the shop) and
## restocking the west wall with their back to the register.
func _hire_clerk() -> void:
	clerk = CIVILIAN_SCENE.instantiate()
	clerk.name = "Clerk"
	clerk.flees = false
	clerk.wait_time = 6.0
	clerk.body_color = COLOR_CLERK
	clerk.position = Vector3(3, 0, -5.6)
	add_child(clerk)
	clerk.waypoints = PackedVector3Array([to_global(Vector3(3, 0, -5.6)), to_global(Vector3(-5.5, 0, -3))])
	clerk.waypoint_yaws = PackedFloat32Array([PI, PI / 2])
	clerk.rotation.y = PI
