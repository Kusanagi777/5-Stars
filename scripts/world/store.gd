class_name Store
extends Node3D
## A walk-in corner store with a clerk, a cash register and a display case,
## watched by two sweeping cameras and a security guard on his rounds. The
## cameras can be shot out, or switched off for a minute from the security
## box on the outside of the west wall. What they record can be wiped from
## the recorder in the back corner before it uploads.
## The register pays cash on the spot; the display case gives loot that has
## to be sold to the fence. The door is on the south wall.

const CIVILIAN_SCENE := preload("res://scenes/npc/civilian.tscn")
const OFFICER_SCENE := preload("res://scenes/police/officer.tscn")

const REGISTER_CASH := 200
## The clerk knows where the rest of it is kept.
const HOLD_UP_CASH := 350
const DISPLAY_CASE_LOOT := 2000
## Seconds until a robbed register or display case is full again.
const RESTOCK_TIME := 90.0
## Seconds between checks that replace a clerk who has been killed.
const CLERK_REPLACE_TIME := 120.0
## Seconds the cameras stay off after the security box is tampered with.
const CAMERAS_OFF_TIME := 60.0
const SECURITY_BOX_TIME := 4.0
## Where the cameras hang, and the two headings each sweeps between.
const CAMERAS: Array[Dictionary] = [
	# North-east corner: from along the counter to down the east aisle.
	{"at": Vector3(6.7, 3.7, -6.7), "from": PI / 2, "to": PI},
	# South-east corner: from the display case side to up the east aisle.
	{"at": Vector3(6.7, 3.7, 6.7), "from": PI / 2, "to": 0.0},
]
## The recorder's shelf: the corner behind the counter's far end.
const RECORDER_AT := Vector3(-6.9, 0.0, -6.9)
## The guard's rounds, in the store's space.
const GUARD_ROUNDS: Array[Vector3] = [
	Vector3(0, 0, 6), Vector3(-5, 0, 6.3), Vector3(-5, 0, -1.8), Vector3(0, 0, -1.8),
	Vector3(5, 0, -1.8), Vector3(5, 0, 6.3),
]

const COLOR_COUNTER := Color(0.35, 0.25, 0.18)
const COLOR_SHELF := Color(0.6, 0.6, 0.62)
const COLOR_REGISTER := Color(0.1, 0.1, 0.12)
const COLOR_CASE := Color(0.75, 0.85, 0.95)
const COLOR_CLERK := Color(0.85, 0.3, 0.3)
const COLOR_SECURITY_BOX := Color(0.75, 0.75, 0.2)

var register: Interactable
var display_case: Interactable
var clerk: Civilian
var guard: Officer
var cameras: Array[SecurityCamera] = []
var security_box: Interactable
var cctv: Cctv


## Builds the store centred on this node, with its floor at this node's height.
func build(size: Vector3, color: Color) -> void:
	var tint := color.lerp(Color.WHITE, 0.7)
	Greybox.shell(self, size, color, "south", 3.0, 2.6, Greybox.textured("T_RedBrick_BaseColor", tint, 3.0))
	Models.dress_shell(self, size, "south", 3.0, 1, tint)
	_build_interior()
	Greybox.sign(self, "CORNER STORE", "south", Vector2(size.x, size.z), 3.4)


func _build_interior() -> void:
	Greybox.box(self, "Counter", Vector3(3, 0.5, -4), Vector3(5, 1.0, 0.8), COLOR_COUNTER)
	Greybox.box(self, "Shelf", Vector3(-2.5, 0.7, 2.5), Vector3(0.8, 1.4, 7), COLOR_SHELF)
	Greybox.box(self, "Shelf", Vector3(2.5, 0.7, 2.5), Vector3(0.8, 1.4, 5), COLOR_SHELF)

	var register_box := Greybox.box(self, "Register", Vector3(4.5, 1.15, -4), Vector3(0.5, 0.3, 0.5), COLOR_REGISTER, false)
	register = Interactable.create("empty the register", 3.0, &"store_robbery", true)
	register.completed.connect(func(_player: Player) -> void:
		Sfx.play_at(&"smash", register.global_position)
		Wallet.add_cash(REGISTER_CASH))
	register.tool_tag = &"smash"
	register.restock_time = RESTOCK_TIME
	register.add_to_group(&"register")
	register_box.add_child(register)

	var case_box := Greybox.box(self, "DisplayCase", Vector3(-6.3, 0.55, 5.5), Vector3(1.2, 1.1, 2.0), COLOR_CASE)
	display_case = Interactable.create("clear out the display case", 5.0, &"store_robbery", true, 1.0)
	display_case.completed.connect(func(_player: Player) -> void:
		Sfx.play_at(&"smash", display_case.global_position)
		Wallet.add_loot(DISPLAY_CASE_LOOT))
	display_case.tool_tag = &"smash"
	display_case.usable_when = func(_player: Player) -> bool: return Wallet.has_room()
	display_case.restock_time = RESTOCK_TIME
	display_case.add_to_group(&"display_case")
	case_box.add_child(display_case)

	_build_security()
	_hire_clerk()
	var staffing := Timer.new()
	staffing.wait_time = CLERK_REPLACE_TIME
	staffing.autostart = true
	staffing.timeout.connect(func() -> void:
		if not is_instance_valid(clerk):
			_hire_clerk()
		elif not clerk.hand_over.is_valid():
			_expect_robbers()
		if not is_instance_valid(guard):
			hire_guard()
		for index in cameras.size():
			if cameras[index].is_destroyed:
				cameras[index].queue_free()
				cameras[index] = _hang_camera(index))
	add_child(staffing)


func _build_security() -> void:
	Greybox.box(self, "RecorderShelf", RECORDER_AT + Vector3(0, 0.45, 0), Vector3(0.7, 0.9, 0.7), COLOR_SHELF)
	cctv = Cctv.create()
	cctv.position = RECORDER_AT + Vector3(0, 0.9, 0)
	add_child(cctv)
	for index in CAMERAS.size():
		cameras.append(_hang_camera(index))

	var box := Greybox.box(self, "SecurityBox", Vector3(-7.65, 1.3, -3), Vector3(0.3, 0.6, 0.5), COLOR_SECURITY_BOX)
	var label := Label3D.new()
	label.text = "CCTV"
	label.font_size = 48
	label.position = Vector3(-0.17, 0.5, 0)
	label.rotation.y = -PI / 2
	box.add_child(label)
	security_box = Interactable.create("cut the camera feed", SECURITY_BOX_TIME, &"", false, 1.0)
	security_box.tool_tag = &"lock"
	security_box.position.x = -0.5
	security_box.usable_when = func(_player: Player) -> bool:
		return cameras.any(func(camera: SecurityCamera) -> bool: return camera.is_working)
	security_box.completed.connect(func(_player: Player) -> void:
		for camera in cameras:
			camera.switch_off(CAMERAS_OFF_TIME))
	security_box.add_to_group(&"security_boxes")
	box.add_child(security_box)


func _hang_camera(index: int) -> SecurityCamera:
	var spot: Dictionary = CAMERAS[index]
	var camera := SecurityCamera.create(spot["at"], spot["from"], spot["to"])
	camera.name = "Camera"
	add_child(camera, true)
	cctv.connect_camera(camera)
	return camera


## Puts a guard on his rounds. Called once the block's navigation mesh and
## police dispatch exist, and again whenever the guard has to be replaced.
func hire_guard() -> void:
	guard = OFFICER_SCENE.instantiate()
	guard.name = "Guard"
	guard.position = GUARD_ROUNDS[0]
	add_child(guard)
	guard.make_guard()
	for point in GUARD_ROUNDS:
		guard.waypoints.append(to_global(point))


## Lets the clerk be held up for what is in the register, once each time it
## fills.
func _expect_robbers() -> void:
	if not is_instance_valid(clerk) or not register.enabled:
		return
	clerk.hand_over = func() -> void:
		if register.enabled:
			register.use_up()
			Wallet.add_cash(HOLD_UP_CASH)


## The clerk alternates between the counter (watching the shop) and
## restocking the west wall with their back to the register.
func _hire_clerk() -> void:
	clerk = CIVILIAN_SCENE.instantiate()
	clerk.name = "Clerk"
	clerk.flees = false
	clerk.is_staff = true
	clerk.nerve = Civilian.Nerve.BUTTON
	clerk.wait_time = 6.0
	clerk.body_color = COLOR_CLERK
	clerk.position = Vector3(3, 0, -5.6)
	add_child(clerk)
	_expect_robbers()
	clerk.waypoints = PackedVector3Array([to_global(Vector3(3, 0, -5.6)), to_global(Vector3(-5.5, 0, -3))])
	clerk.waypoint_yaws = PackedFloat32Array([PI, PI / 2])
	clerk.rotation.y = PI
