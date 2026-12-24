class_name Car
extends CharacterBody3D
## A car that can be stolen and driven. Getting one going takes two steps:
## getting in (smash the window, slip the lock with a slim jim, or use the
## owner's key) and starting it (hot-wire it, unless you have the key).
## Everything but using the key is vehicle theft while it is being done.
## A stolen car can be sold at the car drop.

const MAX_SPEED := 18.0
const HIGHWAY_SPEED := 26.0
const MAX_REVERSE := 6.0
const ACCELERATION := 9.0
## A driven car pulls hard off the line and eases off toward its top speed.
const LAUNCH_ACCELERATION := 17.0
const TOP_END_ACCELERATION := 5.0
const BRAKING := 22.0
const COASTING := 4.0
## Radians per second at full lock and speed.
const TURN_RATE := 1.9
## Share of the steering left at highway speed, so the car is steady there.
const HIGH_SPEED_STEERING := 0.6
## How fast sideways sliding dies away, per second. Higher grips harder.
const GRIP := 11.0
## With the handbrake on the back end lets go and the nose swings round.
const HANDBRAKE_GRIP := 1.6
const HANDBRAKE_STEERING := 1.7
const HANDBRAKE_BRAKING := 8.0
## How far above and below the car to look for the ground, and how far the
## wheels drop to stay on it going over a crest.
const GROUND_PROBE_UP := 1.5
const GROUND_PROBE_DOWN := 2.5
const GROUND_SNAP := 0.7
## How far the body leans in corners and squats under power, in radians.
const MAX_ROLL := 0.07
const MAX_PITCH := 0.045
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
## Losing this much speed in one frame is a crash worth hearing.
const CRASH_SPEED_LOSS := 4.0
const SALE_VALUE := 900
## Share of the price lost to a smashed window.
const DAMAGE_DISCOUNT := 0.3

const LAYER := 16  # Physics layer 5, "vehicle".
const SIZE := Vector3(1.8, 1.1, 4.2)
const COLOR_BROKEN := Color(0.03, 0.03, 0.04)
const MODELS: Array[String] = ["car_sedan", "car_hatchback", "car_stationwagon", "car_taxi"]
## The models are stretched to this size and turned to face the car's nose.
const MODEL_SIZE := Vector3(1.9, 1.65, 4.3)
const MODEL_YAW := PI

## Matches the key its owner carries.
var key_id := 0
var is_locked := true
var is_started := false
var window_broken := false
var driver: Player
## Signed speed along the car's nose, in metres per second.
var speed := 0.0
## Speed sideways, to the car's right. Not zero while cornering or drifting.
var slip := 0.0
var is_handbraking := false
## Whether the wheels are on something.
var is_grounded := true
var sale_value: int:
	get:
		return int(SALE_VALUE * (1.0 - DAMAGE_DISCOUNT)) if window_broken else SALE_VALUE

var _color := Color.WHITE
var _crime_id := 0
var _door: Interactable
var _window: Node3D
var _engine: AudioStreamPlayer3D
## Which city model the car is drawn with.
var model := "car_sedan"
var _hit_wait := 0.0
var _chassis: Node3D
var _collision: CollisionShape3D
var _fall := 0.0
var _ground_normal := Vector3.UP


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
	_collision = CollisionShape3D.new()
	_collision.shape = shape
	_collision.position.y = 0.25 + SIZE.y / 2
	add_child(_collision)

	var body := Models.fitted(Models.CITY % model, MODEL_SIZE, MODEL_YAW)
	body.position += Vector3(0, MODEL_SIZE.y / 2 + 0.02, 0)
	_chassis = Node3D.new()
	_chassis.name = "Chassis"
	add_child(_chassis)
	_chassis.add_child(body)
	# A dark hole where the driver's window was, once it has been smashed.
	_window = Greybox.box(self, "BrokenWindow", Vector3(-SIZE.x / 2 - 0.02, 1.15, 0.15), Vector3(0.06, 0.35, 0.9), COLOR_BROKEN, false)
	_window.visible = false
	_engine = Sfx.loop_on(self, &"engine", -6.0)

	_door = Interactable.create("get in", GET_IN_TIME, &"", false, 1.3)
	_door.position = Vector3(-SIZE.x / 2 - 0.3, 0.9, 0.2)
	_door.dynamic_prompt = func(_player: Player) -> String: return _door.prompt
	_door.completed.connect(_on_door_used)
	_door.add_to_group(&"car_doors")
	add_child(_door)
	_refresh_door()


## The engine note rises with speed and stops when the car is left parked.
func _process(_delta: float) -> void:
	var running := driver != null or absf(speed) > 0.5
	if running and not _engine.playing:
		_engine.play()
	elif not running and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = 0.7 + absf(speed) / HIGHWAY_SPEED * 1.2


func _physics_process(delta: float) -> void:
	_hit_wait = maxf(_hit_wait - delta, 0.0)
	var throttle := 0.0
	var steer := 0.0
	if driver != null:
		if not driver.is_stunned:
			throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
			steer = Input.get_axis("move_right", "move_left")
			is_handbraking = Input.is_action_pressed("handbrake")
			if Input.is_action_just_pressed("interact"):
				_on_interact_pressed()
				if driver == null:
					return
	else:
		is_handbraking = false
		_refresh_door()
		if speed == 0.0:
			if not is_grounded:
				_drive(Vector3.ZERO, delta)
			_lean(0.0, 0.0, delta)
			return

	var speed_at_start := speed
	if is_handbraking:
		speed = move_toward(speed, 0.0, HANDBRAKE_BRAKING * delta)
	elif throttle == 0.0:
		speed = move_toward(speed, 0.0, COASTING * delta)
	elif signf(throttle) != signf(speed) and speed != 0.0:
		speed = move_toward(speed, 0.0, BRAKING * delta)
	else:
		var top := MAX_REVERSE
		if throttle > 0.0:
			# There is room to open the car up on a highway.
			top = HIGHWAY_SPEED if Roads.on_highway(global_position) else MAX_SPEED
			if driver != null:
				top *= Upgrades.faster(&"driving")
		var pull := lerpf(LAUNCH_ACCELERATION, TOP_END_ACCELERATION, clampf(absf(speed) / top, 0.0, 1.0))
		speed = move_toward(speed, throttle * top, pull * absf(throttle) * delta)
	# Steering only bites when the car is rolling, and is calmer at speed.
	var turn := steer * TURN_RATE * clampf(speed / 6.0, -1.0, 1.0) * delta
	turn *= lerpf(1.0, HIGH_SPEED_STEERING, clampf(absf(speed) / HIGHWAY_SPEED, 0.0, 1.0))
	if is_handbraking:
		turn *= HANDBRAKE_STEERING
	# The car keeps going the way it was going while the nose turns. Grip
	# then pulls the slide back into line; the handbrake lets it run.
	var moving := -global_basis.z * speed + global_basis.x * slip
	rotation.y += turn
	if driver != null:
		driver.turn_camera(turn)

	var forward := -global_basis.z
	var right := global_basis.x
	speed = moving.dot(forward)
	slip = moving.dot(right) * exp(-(HANDBRAKE_GRIP if is_handbraking else GRIP) * delta)
	var speed_before := speed
	_drive(forward * speed + right * slip, delta)
	# Whatever the car ran into takes its speed away.
	speed = velocity.dot(forward)
	slip = velocity.dot(right)
	_lean(turn / delta * speed, (speed_before - speed_at_start) / delta, delta)
	for index in get_slide_collision_count():
		_hit(get_slide_collision(index).get_collider(), absf(speed_before))
	if absf(speed_before) - absf(speed) > CRASH_SPEED_LOSS:
		Sfx.play_at(&"crash", global_position)


## Rolls the body out of a corner and tips it back under power.
func _lean(cornering: float, pulling: float, delta: float) -> void:
	var weight := minf(8.0 * delta, 1.0)
	# The body also lies along whatever slope the wheels are on.
	var ground := global_basis.inverse() * _ground_normal
	var slope_roll := atan2(-ground.x, ground.y)
	var slope_pitch := atan2(ground.z, ground.y)
	var roll := clampf(-cornering * 0.004, -MAX_ROLL, MAX_ROLL) + slope_roll
	var pitch := clampf(pulling * 0.004, -MAX_PITCH, MAX_PITCH) + slope_pitch
	_chassis.rotation.z = lerpf(_chassis.rotation.z, roll, weight)
	_chassis.rotation.x = lerpf(_chassis.rotation.x, pitch, weight)
	_collision.rotation.z = lerpf(_collision.rotation.z, slope_roll, weight)
	_collision.rotation.x = lerpf(_collision.rotation.x, slope_pitch, weight)


## Moves the car over the ground: along the slope it is on, falling when
## there is nothing under the wheels, and settling onto whatever it lands on.
func _drive(horizontal: Vector3, delta: float) -> void:
	var climb := 0.0
	if is_grounded:
		# Follow the slope, so the body never digs into a hillside.
		climb = -(_ground_normal.x * horizontal.x + _ground_normal.z * horizontal.z) / _ground_normal.y
		_fall = 0.0
	else:
		_fall += get_gravity().y * delta
	velocity = horizontal + Vector3.UP * (climb + _fall)
	move_and_slide()
	var from := global_position + Vector3.UP * GROUND_PROBE_UP
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * GROUND_PROBE_DOWN, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var reach := GROUND_SNAP if is_grounded else 0.05
	if not hit.is_empty() and hit.normal.y > 0.3 and global_position.y - hit.position.y < reach:
		global_position.y = hit.position.y
		_ground_normal = hit.normal
		is_grounded = true
	else:
		is_grounded = false
		_ground_normal = _ground_normal.lerp(Vector3.UP, minf(2.0 * delta, 1.0)).normalized()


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
		Sfx.play_at(&"keys", global_position)
	elif not is_locked:
		is_started = true
	else:
		is_locked = false
		if not Loadout.owns(&"slim_jim"):
			window_broken = true
			_window.visible = true
			Sfx.play_at(&"smash", global_position)
			get_tree().call_group(&"witnesses", &"hear_noise", global_position, SMASH_NOISE)
	_refresh_door()


## Running someone down hurts them as much as the car was moving.
func _hit(victim: Object, impact_speed: float) -> void:
	if driver == null or _hit_wait > 0.0 or impact_speed < HARM_SPEED:
		return
	if victim is Civilian or victim is Officer:
		_hit_wait = 0.5
		driver.combat.resolve_hit(victim, impact_speed * DAMAGE_PER_SPEED)
