class_name Car
extends CharacterBody3D
## A car that can be stolen and driven. Getting one going takes two steps:
## getting in (smash the window, slip the lock with a slim jim, or use the
## owner's key) and starting it (hot-wire it, unless you have the key).
## Everything but using the key is vehicle theft while it is being done.
## A stolen car can be sold at the car drop.

const MAX_SPEED := 18.0
const MAX_REVERSE := 6.0
const ACCELERATION := 9.0
const BRAKING := 22.0
const COASTING := 4.0
## Radians per second at full lock and speed.
const TURN_RATE := 1.9
## Below this speed the driver can get out.
const EXIT_SPEED := 3.0
## Below this speed bumping into someone does not hurt them.
const HARM_SPEED := 5.0
const DAMAGE_PER_SPEED := 12.0
const SMASH_TIME := 1.5
const SMASH_NOISE := 16.0
const SLIM_JIM_TIME := 3.0
const HOT_WIRE_TIME := 6.0
const KEY_TIME := 0.4
const GET_IN_TIME := 0.3
const SALE_VALUE := 900
## Share of the price lost to a smashed window.
const DAMAGE_DISCOUNT := 0.3

const LAYER := 16  # Physics layer 5, "vehicle".
const SIZE := Vector3(1.8, 1.1, 4.2)
const COLOR_GLASS := Color(0.55, 0.7, 0.8)
const COLOR_TYRE := Color(0.08, 0.08, 0.08)

## Matches the key its owner carries.
var key_id := 0
var is_locked := true
var is_started := false
var window_broken := false
var driver: Player
## Signed speed along the car's nose, in metres per second.
var speed := 0.0
var sale_value: int:
	get:
		return int(SALE_VALUE * (1.0 - DAMAGE_DISCOUNT)) if window_broken else SALE_VALUE

var _color := Color.WHITE
var _crime_id := 0
var _door: Interactable
var _window: Node3D
var _hit_wait := 0.0


static func create(color: Color, id: int) -> Car:
	var car := Car.new()
	car._color = color
	car.key_id = id
	return car


func _ready() -> void:
	add_to_group(&"cars")
	# Cars have a layer of their own. The player and other cars bump into
	# them, but people on foot path straight through a parked one: the
	# navigation mesh knows nothing about cars, so they would get stuck.
	collision_layer = LAYER
	collision_mask = 1 | 4 | LAYER  # World, NPCs and other cars.
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	_crime_id = Heat.new_crime_id()

	# The body rides clear of the ground so kerbs do not stop it.
	var shape := BoxShape3D.new()
	shape.size = Vector3(SIZE.x, SIZE.y, SIZE.z)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = 0.25 + SIZE.y / 2
	add_child(collision)

	Greybox.box(self, "Body", Vector3(0, 0.65, 0), Vector3(SIZE.x, 0.7, SIZE.z), _color, false)
	Greybox.box(self, "Cabin", Vector3(0, 1.25, 0.2), Vector3(SIZE.x - 0.2, 0.5, 2.2), _color.darkened(0.15), false)
	Greybox.box(self, "Windscreen", Vector3(0, 1.25, -0.92), Vector3(SIZE.x - 0.3, 0.4, 0.06), COLOR_GLASS, false)
	_window = Greybox.box(self, "DriverWindow", Vector3(-SIZE.x / 2 + 0.08, 1.25, 0.2), Vector3(0.06, 0.4, 1.6), COLOR_GLASS, false)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Greybox.box(self, "Wheel", Vector3(x * (SIZE.x / 2 - 0.1), 0.32, z * 1.35), Vector3(0.3, 0.64, 0.64), COLOR_TYRE, false)

	_door = Interactable.create("get in", GET_IN_TIME, &"", false, 1.3)
	_door.position = Vector3(-SIZE.x / 2 - 0.3, 0.9, 0.2)
	_door.dynamic_prompt = func(_player: Player) -> String: return _door.prompt
	_door.completed.connect(_on_door_used)
	_door.add_to_group(&"car_doors")
	add_child(_door)
	_refresh_door()


func _physics_process(delta: float) -> void:
	_hit_wait = maxf(_hit_wait - delta, 0.0)
	var throttle := 0.0
	var steer := 0.0
	if driver != null:
		if not driver.is_stunned:
			throttle = Input.get_axis("move_back", "move_forward")
			steer = Input.get_axis("move_right", "move_left")
			if Input.is_action_just_pressed("interact"):
				_on_interact_pressed()
				if driver == null:
					return
	else:
		_refresh_door()
		if speed == 0.0:
			return

	if throttle == 0.0:
		speed = move_toward(speed, 0.0, COASTING * delta)
	elif signf(throttle) != signf(speed) and speed != 0.0:
		speed = move_toward(speed, 0.0, BRAKING * delta)
	else:
		var top := MAX_SPEED if throttle > 0.0 else MAX_REVERSE
		speed = move_toward(speed, throttle * top, ACCELERATION * delta)
	# Steering only bites when the car is rolling.
	var turn := steer * TURN_RATE * clampf(speed / 6.0, -1.0, 1.0) * delta
	rotation.y += turn
	if driver != null:
		driver.turn_camera(turn)

	var forward := -global_basis.z
	var speed_before := speed
	velocity = forward * speed
	move_and_slide()
	# Whatever the car ran into takes its speed away.
	speed = velocity.dot(forward)
	for index in get_slide_collision_count():
		_hit(get_slide_collision(index).get_collider(), absf(speed_before))


## Where the car drop is, if the car is standing on one.
func car_drop() -> Node:
	for drop: Area3D in get_tree().get_nodes_in_group(&"car_drops"):
		if drop.overlaps_body(self):
			return drop
	return null


## What pressing interact does right now, for the HUD. Empty for nothing.
func driver_prompt() -> String:
	if absf(speed) > EXIT_SPEED:
		return ""
	if car_drop() != null:
		return "sell the car for $%d" % sale_value
	return "get out"


## A clear spot beside the car for someone getting out.
func exit_point() -> Vector3:
	var space := get_world_3d().direct_space_state
	for side: float in [-1.0, 1.0]:
		var spot := global_position + global_basis.x * side * (SIZE.x / 2 + 0.8) + Vector3.UP * 0.9
		var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.9, spot, 1, [get_rid()])
		if space.intersect_ray(query).is_empty():
			return spot - Vector3.UP * 0.8
	return global_position + Vector3.UP * 1.6


func _on_interact_pressed() -> void:
	if absf(speed) > EXIT_SPEED:
		return
	var leaving := driver
	var drop := car_drop()
	leaving.leave_vehicle()
	if drop != null:
		Wallet.add_cash(sale_value)
		queue_free()


## Keeps the door's prompt in step with the car and what the player has.
func _refresh_door() -> void:
	var has_key := Wallet.has_key(key_id)
	_door.crime = &"vehicle_theft"
	_door.crime_id = _crime_id
	_door.tool_tag = &""
	if is_started or (has_key and not is_locked):
		_door.prompt = "get in"
		_door.hold_time = GET_IN_TIME
		_door.crime = &""
	elif has_key:
		_door.prompt = "unlock the car with its key"
		_door.hold_time = KEY_TIME
		_door.crime = &""
	elif not is_locked:
		_door.prompt = "hot-wire the car"
		_door.hold_time = HOT_WIRE_TIME
		_door.tool_tag = &"wire"
	elif Loadout.owns(&"slim_jim"):
		_door.prompt = "slip the lock"
		_door.hold_time = SLIM_JIM_TIME
	else:
		_door.prompt = "smash the window"
		_door.hold_time = SMASH_TIME


func _on_door_used(player: Player) -> void:
	if is_started or (Wallet.has_key(key_id) and not is_locked):
		is_started = true
		driver = player
		player.enter_vehicle(self)
	elif Wallet.has_key(key_id):
		is_locked = false
	elif not is_locked:
		is_started = true
	else:
		is_locked = false
		if not Loadout.owns(&"slim_jim"):
			window_broken = true
			_window.visible = false
			get_tree().call_group(&"witnesses", &"hear_noise", global_position, SMASH_NOISE)
	_refresh_door()


## Running someone down hurts them as much as the car was moving.
func _hit(victim: Object, impact_speed: float) -> void:
	if driver == null or _hit_wait > 0.0 or impact_speed < HARM_SPEED:
		return
	if victim is Civilian or victim is Officer:
		_hit_wait = 0.5
		driver.combat.resolve_hit(victim, impact_speed * DAMAGE_PER_SPEED)
