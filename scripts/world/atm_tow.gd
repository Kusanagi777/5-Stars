class_name AtmTow
extends Node3D
## A cash machine on the end of a winch cable. Driving off pulls it out of
## the wall, best with a run at it, which sets off its alarm. It then drags
## behind the car, and being knocked about breaks it open; so does going at
## it by hand once it has stopped. What spills out is marked money. This
## node is the machine itself: its origin is the middle of the machine.

const CABLE := 9.0
## The cable is wound in to this once the machine is out.
const TOWED := 5.5
## How far off a car can be hooked up from.
const REACH := 8.5
const HOOK_TIME := 2.5
## How much of the wall's hold a steady pull takes in a second, and how
## much a metre a second of speed does when the cable snaps tight.
const STEADY_PULL := 0.22
const JERK := 0.075
const JERK_LEAST := 3.0
## Metres of dragging that break it open, and the share a knock is worth.
const DRAG_TO_OPEN := 260.0
const KNOCK := 0.25
const KNOCK_EVERY := 0.8
const DRAG_SPEED := 0.7
const BREAK_TIME := 7.0
## The money: how many boxes, and what is in each.
const BOXES := 3
const BOX_LEAST := 4000
const BOX_MOST := 8000
## How long before the bank has put in another one.
const REPLACED_AFTER := 240.0
const ALARM_TIME := 20.0
const FORGET := 200.0
const COLOR_CABLE := Color(0.12, 0.12, 0.13)
const COLOR_BOX := Color(0.2, 0.42, 0.28)

var car: Car
## How much of the wall's hold on it is gone, from 0 to 1.
var strain := 0.0
## How far it is from breaking open, from 0 to 1.
var damage := 0.0
var is_out := false
var is_open := false

var _crime_id := 0
var _was_tight := false
var _knock_wait := 0.0
var _alarm_left := 0.0
var _dust_wait := 0.0
var _cable: MeshInstance3D
var _case: Node3D
var _alarm: AudioStreamPlayer3D
var _pry: Interactable
var _player: Player


## Hooks a car up to a machine that is still in its wall.
static func hook_up(atm: Atm, to_car: Car, crime_id: int) -> AtmTow:
	var tow := AtmTow.new()
	tow.name = "AtmTow"
	tow.car = to_car
	tow._crime_id = crime_id
	var scene := atm.get_tree().current_scene
	scene.add_child(tow)
	tow.global_transform = Transform3D(atm.global_basis.orthonormalized(), atm.to_global(Vector3(0, Atm.SIZE.y / 2, Atm.SIZE.z / 2)))
	atm.taken_by(tow)
	return tow


func _ready() -> void:
	add_to_group(&"atm_tows")
	# After the car has moved, so the cable does not lag behind it.
	process_physics_priority = 10
	_cable = Greybox.box(self, "Cable", Vector3.ZERO, Vector3(0.05, 0.05, 1.0), COLOR_CABLE, false) as MeshInstance3D
	_cable.top_level = true


## The machine a car has on its cable, or null.
static func behind(of_car: Car) -> AtmTow:
	for tow: AtmTow in of_car.get_tree().get_nodes_in_group(&"atm_tows"):
		if tow.car == of_car:
			return tow
	return null


## Lets go of whatever is on the cable. A machine still in its wall is
## none the worse for it.
func let_go() -> void:
	if car != null and is_instance_valid(car):
		car.tow_drag = 1.0
	car = null
	_cable.visible = false
	if not is_out:
		queue_free()


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	_knock_wait = maxf(_knock_wait - delta, 0.0)
	if _alarm_left > 0.0:
		_alarm_left -= delta
		if _alarm_left <= 0.0:
			_alarm.stop()
	if car != null and (not is_instance_valid(car) or car.is_queued_for_deletion()):
		car = null
		let_go()
		return
	if _player != null and _player.global_position.distance_to(global_position) > FORGET:
		queue_free()
		return
	if car == null:
		return
	var hitch := car.to_global(Vector3(0, 0.55, Car.SIZE.z / 2))
	if is_out:
		_drag(hitch, delta)
	else:
		_strain(hitch, delta)
	if car != null:
		_draw_cable(hitch)


## Still in the wall: the cable holds the car back until something gives.
func _strain(hitch: Vector3, delta: float) -> void:
	var out := hitch - global_position
	out.y = 0.0
	var reach := out.length()
	if reach > CABLE * 3.0:
		let_go()  # The car has been moved some other way.
		return
	var tight := reach >= CABLE
	if tight:
		var away := out.normalized()
		var moving := -car.global_basis.z * car.speed + car.global_basis.x * car.slip
		var pulling := moving.dot(away)
		if pulling > 0.0:
			if not _was_tight and pulling > JERK_LEAST:
				strain += pulling * JERK
				Sfx.play_at(&"crash", global_position)
				if car.driver != null:
					car.driver.kick_camera(clampf(pulling * 0.008, 0.02, 0.12))
			moving -= away * pulling
			car.speed = moving.dot(-car.global_basis.z)
			car.slip = moving.dot(car.global_basis.x)
		if car.driver != null and Input.get_action_strength("accelerate") > 0.1:
			strain += STEADY_PULL * delta
		if reach > CABLE + 0.6:
			car.global_position -= away * (reach - CABLE - 0.6)
	_was_tight = tight or _was_tight and reach > CABLE - 0.6
	if _case == null and strain >= 1.0:
		_come_out()


func _come_out() -> void:
	is_out = true
	car.tow_drag = DRAG_SPEED
	_case = _build_case()
	var place := global_position
	Sfx.play_at(&"door_break", place, 6.0, 0.7)
	Sfx.play_at(&"crash", place, 4.0)
	_alarm = Sfx.loop_on(self, &"alarm", -4.0)
	_alarm.play()
	_alarm_left = ALARM_TIME
	get_tree().call_group(&"witnesses", &"hear_noise", place, 45.0)
	# The bank hears of it from the machine itself, but it has no eyes.
	Heat.report_crime(&"atm_robbery", _crime_id, place)
	get_tree().call_group(&"hud", &"say", "It is out, and its alarm has gone off. Drag it somewhere quiet and break it open", 7.0)


## The machine as it is on the end of the cable: on its back, trailing.
func _build_case() -> Node3D:
	var case := Node3D.new()
	add_child(case)
	Greybox.box(case, "Case", Vector3.ZERO, Atm.SIZE, Atm.COLOR_CASE, false)
	Greybox.box(case, "Screen", Vector3(0, 0.4, Atm.SIZE.z / 2), Vector3(0.45, 0.3, 0.04), Atm.COLOR_SCREEN.darkened(0.6), false)
	Greybox.box(case, "Rubble", Vector3(0, -Atm.SIZE.y / 2, 0), Vector3(1.0, 0.25, 0.55), Color(0.45, 0.43, 0.4), false)
	case.rotation = Vector3(-PI / 2, 0, 0)
	_pry = Interactable.create("break the cash machine open", BREAK_TIME, &"atm_robbery", true, 1.4)
	_pry.crime_id = _crime_id
	_pry.tool_tag = &"smash"
	_pry.usable_when = func(_who: Player) -> bool: return not is_open
	_pry.completed.connect(func(_who: Player) -> void: _break_open())
	add_child(_pry)
	return case


## Out of the wall: it follows the hitch on a tight cable, along the ground.
func _drag(hitch: Vector3, delta: float) -> void:
	var before := global_position
	var out := before - hitch
	var reach := out.length()
	if reach > TOWED:
		# Wound in over a moment rather than all at once.
		var length := maxf(TOWED, reach - 9.0 * delta - (car.velocity * delta).length())
		var to := hitch + out / reach * minf(length, CABLE)
		var space := get_world_3d().direct_space_state
		var step := to - before
		step.y = 0.0
		if step.length() > 0.02:
			var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(
				before + Vector3.UP * 0.5, before + Vector3.UP * 0.5 + step + step.normalized() * 0.5, 1))
			if not wall.is_empty() and absf(wall["normal"].y) < 0.5:
				_knock_against(step.length() / delta)
				# Round the corner it has caught on, not through it.
				step = step.slide((wall["normal"] * Vector3(1, 0, 1)).normalized())
				to = before + step
		var ground := space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(to.x, maxf(before.y, to.y) + 1.6, to.z), Vector3(to.x, minf(before.y, to.y) - 4.0, to.z), 1))
		if not ground.is_empty():
			to.y = ground["position"].y + Atm.SIZE.z / 2
		global_position = to
		if reach > CABLE * 2.5:
			let_go()  # Caught fast on something, or the car was moved.
			return
	var gone := (global_position - before).length()
	if gone / delta > 1.0:
		var way := hitch - global_position
		rotation.y = lerp_angle(rotation.y, atan2(way.x, way.z), 6.0 * delta)
		damage += gone / DRAG_TO_OPEN
		_dust_wait -= delta
		if _dust_wait <= 0.0:
			_dust_wait = 0.25
			_sparks()
	# A car that shunts it, or swings it into another, counts too.
	if damage >= 1.0 and not is_open:
		_break_open()


func _knock_against(pace: float) -> void:
	if _knock_wait > 0.0 or pace < 3.0:
		return
	_knock_wait = KNOCK_EVERY
	damage += KNOCK
	Sfx.play_at(&"crash", global_position)


## Burst: the cash boxes are all over the road.
func _break_open() -> void:
	is_open = true
	_pry.enabled = false
	Sfx.play_at(&"smash", global_position, 4.0, 0.8)
	for index in BOXES:
		var box := Node3D.new()
		box.name = "CashBox"
		var aside := Vector3.RIGHT.rotated(Vector3.UP, TAU * index / BOXES + randf()) * randf_range(1.0, 1.8)
		get_tree().current_scene.add_child(box)
		var at := global_position + aside
		var ground := get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(at + Vector3.UP * 1.5, at + Vector3.DOWN * 3.0, 1))
		box.global_position = ground["position"] if not ground.is_empty() else at
		box.rotation.y = randf() * TAU
		Greybox.box(box, "Box", Vector3(0, 0.13, 0), Vector3(0.5, 0.26, 0.32), COLOR_BOX, false)
		Greybox.box(box, "Handle", Vector3(0, 0.29, 0), Vector3(0.2, 0.05, 0.05), Color(0.7, 0.7, 0.7), false)
		var money := randi_range(BOX_LEAST / 100, BOX_MOST / 100) * 100
		var take := Interactable.create("take the cash box", 0.5, &"atm_robbery", true, 1.2)
		take.crime_id = _crime_id
		take.position.y = 0.3
		take.completed.connect(func(_who: Player) -> void:
			Wallet.add_marked(money)
			box.queue_free())
		box.add_child(take)
		box.add_to_group(&"cash_boxes")
		# Whatever is not picked up is cleared off the street in the end.
		get_tree().create_timer(REPLACED_AFTER, false).timeout.connect(box.queue_free)
	get_tree().call_group(&"hud", &"say", "The cash machine has burst open. Its money is marked: take it to a fence", 6.0)
	let_go()


func _sparks() -> void:
	var sparks := CPUParticles3D.new()
	sparks.one_shot = true
	sparks.emitting = true
	sparks.amount = 12
	sparks.lifetime = 0.35
	sparks.explosiveness = 0.7
	sparks.direction = Vector3.UP
	sparks.spread = 60.0
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 4.0
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, 0.12)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.75, 0.25)
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = material
	sparks.mesh = mesh
	get_parent().add_child(sparks)
	sparks.global_position = global_position + Vector3.DOWN * 0.15
	get_tree().create_timer(0.8).timeout.connect(sparks.queue_free)


func _draw_cable(hitch: Vector3) -> void:
	var from := global_position + (Vector3.ZERO if is_out else global_basis.z * Atm.SIZE.z / 2)
	var length := from.distance_to(hitch)
	if length < 0.3:
		return
	_cable.look_at_from_position(from.lerp(hitch, 0.5), hitch)
	_cable.scale = Vector3(1, 1, length)


func _exit_tree() -> void:
	if car != null and is_instance_valid(car):
		car.tow_drag = 1.0
