class_name ArmouredTruck
extends TrafficCar
## An armoured truck on its rounds. A gun waved at the driver only makes
## them drive faster: it has to be stopped, by shooting or ramming it until
## the engine gives out, or by blocking it in. Then the money doors at the
## back can be forced. Four guards with rifles get out to stop that, and the money
## is marked, so only a fence will take it.

const BODY := Vector3(2.2, 2.3, 5.4)
## What it takes to stop it, and how hard being rammed counts.
const TOUGHNESS := 900.0
const RAM_DAMAGE := 9.0
const FORCE_TIME := 8.0
const GRAB_TIME := 0.8
const BAGS := 4
const BAG_VALUE := 75_000
const CREW := 4
const COLOR_BODY := Color(0.42, 0.46, 0.44)
const COLOR_BAND := Color(0.85, 0.65, 0.15)
const COLOR_DARK := Color(0.12, 0.13, 0.14)

var damage := 0.0
var is_disabled := false
var doors_open := false
var bags_left := BAGS

## The one crime that every shot at it is part of.
var attack_id := Heat.new_crime_id()

var _doors: Interactable
var _robbery_id := 0
var _crew_out := false
var _leaves: Array[Node3D] = []


## A truck on the road at `from`, or null if no road leaves it.
static func create_truck(from: int) -> ArmouredTruck:
	var truck := ArmouredTruck.new()
	if not truck.set_off(from):
		truck.free()
		return null
	truck._pace = 0.85
	truck._bolts = true
	return truck


func _ready() -> void:
	super()
	name = "ArmouredTruck"
	add_to_group(&"armoured_trucks")
	_robbery_id = Heat.new_crime_id()
	_door.enabled = false  # The cab does not open to anyone.
	_trunk.enabled = false
	for part in _chassis.get_children():
		part.queue_free()
	var shape := BoxShape3D.new()
	shape.size = Vector3(BODY.x, BODY.y - 0.3, BODY.z)
	_collision.shape = shape
	_collision.position.y = 0.3 + shape.size.y / 2
	_build_truck()
	_doors = Interactable.create("force the money doors", FORCE_TIME, &"armoured_robbery", false, 1.2)
	_doors.position = Vector3(0, 1.0, BODY.z / 2 + 0.5)
	_doors.crime_id = _robbery_id
	_doors.tool_tag = &"smash"
	_doors.usable_when = func(_player: Player) -> bool: return bags_left > 0 and absf(speed) < 0.5
	_doors.completed.connect(_on_doors_used)
	add_child(_doors)


func _physics_process(delta: float) -> void:
	if is_disabled:
		speed = move_toward(speed, 0.0, BRAKING * 0.5 * delta)
		if speed > 0.0 or not is_grounded:
			_drive(-global_basis.z * speed, delta)
		return
	super(delta)
	# The crew will not sit and listen to the doors being forced.
	if Heat.active_crime_id == _robbery_id and Heat.active_crime != &"":
		_send_crew_out()


## Shot at. It never dies of it, only stops.
func take_damage(amount: float) -> bool:
	damage += amount
	if damage >= TOUGHNESS and not is_disabled:
		is_disabled = true
		Sfx.play_at(&"door_break", global_position)
		get_tree().call_group(&"hud", &"say", "The armoured truck is finished. Force the doors at the back")
		_send_crew_out()
	return false


## The crew call in whatever is done to them.
func witness_instant_crime(crime: StringName, crime_id: int, _certain := false) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null:
		Heat.report_crime(crime, crime_id, player.global_position)


## Run into by a car the player is driving.
func rammed(impact_speed: float) -> void:
	take_damage(impact_speed * RAM_DAMAGE)


func _send_crew_out() -> void:
	if _crew_out:
		return
	_crew_out = true
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if player == null or dispatch == null:
		return
	Heat.report_crime(&"armoured_robbery", _robbery_id, player.global_position)
	for index in CREW:
		var side := -1.0 if index % 2 == 0 else 1.0
		var guard := dispatch.make_officer(
			global_position + global_basis.x * side * (BODY.x / 2 + 0.8) + global_basis.z * (-1.5 if index < 2 else 1.5) + Vector3.UP * 0.4)
		guard.name = "TruckGuard"
		get_parent().add_child(guard, true)
		guard.make_guard(true)
		guard.waypoints = PackedVector3Array([guard.global_position])
		guard.state = Officer.State.CHASE


func _on_doors_used(_player: Player) -> void:
	if not doors_open:
		doors_open = true
		is_disabled = true
		Sfx.play_at(&"door_break", global_position)
		get_tree().call_group(&"witnesses", &"hear_noise", global_position, SMASH_NOISE)
		for index in _leaves.size():
			_leaves[index].rotation.y = 1.9 * (1.0 if index == 1 else -1.0)
		_doors.hold_time = GRAB_TIME
		_doors.tool_tag = &""
	else:
		bags_left -= 1
		Wallet.add_marked(BAG_VALUE)
	_doors.prompt = "grab a bag of marked money (%d left)" % bags_left


func _build_truck() -> void:
	var box := func(part: String, at: Vector3, size: Vector3, color: Color) -> Node3D:
		return Greybox.box(_chassis, part, at, size, color, false)
	var half := BODY.z / 2
	box.call("Vault", Vector3(0, 1.45, 0.75), Vector3(BODY.x, 1.9, 3.8), COLOR_BODY)
	box.call("Cab", Vector3(0, 1.2, -1.85), Vector3(BODY.x - 0.1, 1.4, 1.5), COLOR_BODY.darkened(0.15))
	box.call("Bonnet", Vector3(0, 0.8, -half + 0.2), Vector3(BODY.x - 0.3, 0.7, 0.5), COLOR_BODY.darkened(0.25))
	box.call("Windscreen", Vector3(0, 1.5, -2.58), Vector3(BODY.x - 0.5, 0.5, 0.06), COLOR_DARK)
	box.call("Bumper", Vector3(0, 0.45, -half - 0.05), Vector3(BODY.x, 0.3, 0.25), COLOR_DARK)
	box.call("Band", Vector3(0, 1.2, 0.75), Vector3(BODY.x + 0.03, 0.28, 3.82), COLOR_BAND)
	box.call("Sill", Vector3(0, 0.5, 0.4), Vector3(BODY.x - 0.1, 0.25, 4.6), COLOR_DARK)
	box.call("Beacon", Vector3(0, 2.48, -0.6), Vector3(0.5, 0.14, 0.2), Color(1.0, 0.6, 0.1))
	box.call("Hold", Vector3(0, 1.4, half - 0.02), Vector3(1.6, 1.5, 0.06), COLOR_DARK)
	for side: float in [-1.0, 1.0]:
		box.call("SideWindow", Vector3(side * (BODY.x / 2 - 0.04), 1.5, -1.9), Vector3(0.06, 0.4, 0.8), COLOR_DARK)
		var label := Label3D.new()
		label.text = "TWO RIVERS SECURITY"
		label.font_size = 48
		label.outline_size = 0
		label.pixel_size = 0.0055
		label.position = Vector3(side * (BODY.x / 2 + 0.03), 1.8, 0.75)
		label.rotation.y = side * PI / 2
		_chassis.add_child(label)
		# Each door hangs from its outer edge, so that it swings open.
		var hinge := Node3D.new()
		hinge.position = Vector3(side * 0.82, 1.4, half + 0.05)
		_chassis.add_child(hinge)
		_leaves.append(hinge)
		Greybox.box(hinge, "MoneyDoor", Vector3(-side * 0.4, 0, 0), Vector3(0.79, 1.55, 0.07), COLOR_BODY.lightened(0.12), false)
		Greybox.box(hinge, "Handle", Vector3(-side * 0.68, 0, 0.06), Vector3(0.06, 0.4, 0.06), COLOR_BAND, false)
		for along: float in [-1.75, 1.7]:
			var wheel := MeshInstance3D.new()
			var tyre := CylinderMesh.new()
			tyre.top_radius = 0.48
			tyre.bottom_radius = 0.48
			tyre.height = 0.32
			tyre.radial_segments = 16
			tyre.material = Greybox.material(COLOR_DARK)
			wheel.mesh = tyre
			wheel.rotation.z = PI / 2
			wheel.position = Vector3(side * (BODY.x / 2 - 0.12), 0.48, along)
			_chassis.add_child(wheel)
