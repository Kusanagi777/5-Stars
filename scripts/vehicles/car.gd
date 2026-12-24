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
## At speed the car only stays down if the ground is within this of the
## wheels, so it leaves a sharp crest; `JUMP_SPEED` is where that is reached.
const CREST_SNAP := 0.04
const JUMP_SPEED := 17.0
## Landings slower than this are not felt; faster than `HARD_LANDING` hurts.
const LANDING_FELT := 2.5
const HARD_LANDING := 9.0
const SPRING := 120.0
const DAMPING := 11.0
## Share of its speed a car keeps after hitting a person, and how much of
## the blow another car takes.
const HIT_PERSON_KEEPS := 0.8
const SHUNT := 0.6
## A person hit this hard is thrown; `THROW_LIFT` is how far up they go.
const THROW_SPEED := 0.8
const THROW_LIFT := 0.3
## How far the body leans in corners and squats under power, in radians.
## How much of the steering still turns the car in mid-air.
const AIR_STEERING := 0.15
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

## Driving on burst tyres: what is left of the car's top speed and grip,
## how hard it pulls to one side, and how low it sits.
const FLAT_PACE := 0.5
const FLAT_GRIP := 0.35
const FLAT_PULL := 0.22
const FLAT_DROP := 0.09

## Expensive cars: what one sells for, how much faster it is, and how they
## are drawn.
const LUXURY_VALUE := 3200
const LUXURY_PACE := 1.2
const LUXURY_SIZE := Vector3(1.98, 1.32, 4.6)
const LACQUERS: Array[Color] = [Color(0.75, 0.05, 0.06), Color(0.95, 0.62, 0.05), Color(0.06, 0.06, 0.08), Color(0.93, 0.93, 0.95),
	Color(0.05, 0.3, 0.65)]
## Trackers. The plain kind calls the police when the car has stood still
## this long; the live kind when it has been going slowly this long. Either
## then calls again every so often while it lasts.
const PLAIN_TRACKER_TIME := 6.0
const LIVE_TRACKER_TIME := 6.0
const LIVE_TRACKER_SPEED := 8.0
const TRACKER_EVERY := 12.0
const LIVE_TRACKER_CHANCE := 0.4

const LAYER := 16  # Physics layer 5, "vehicle".
const SIZE := Vector3(1.8, 1.1, 4.2)
## Pieces of loot a trunk holds.
const TRUNK_CAPACITY := 10
const TRUNK_TIME := 0.8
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
		var value := LUXURY_VALUE if is_luxury else SALE_VALUE
		return int(value * (1.0 - DAMAGE_DISCOUNT)) if window_broken else value

## An expensive car, faster and worth more, with a tracker hidden in it.
## Set before it is put in the world.
var is_luxury := false
## &"plain", &"live", or &"" for none.
var tracker := &""
## Seconds until the tracker calls the police, or INF if it is content.
var tracker_left := INF
## Left at the kerb with the engine on and nobody in it.
var left_running := false
## True once the tyres have been burst, until the car is resprayed.
var tyres_flat := false
var _pull := 0.0

## What is left of the car's top speed with something in tow.
var tow_drag := 1.0

## Loot stashed in the trunk: how many pieces, and their worth together.
var trunk_count := 0
var trunk_value := 0
## True once the player has driven it, which is when the trunk is theirs.
var was_driven := false

var _color := Color.WHITE
var _hue := 0.0
var _trunk: Interactable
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
var _bounce := 0.0
var _bounce_speed := 0.0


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

	var size := MODEL_SIZE
	if is_luxury:
		model = "car_sedan"
		size = LUXURY_SIZE
		tracker = &"live" if randf() < LIVE_TRACKER_CHANCE else &"plain"
	var body := Models.fitted(Models.CITY % model, size, MODEL_YAW)
	body.position += Vector3(0, size.y / 2 + 0.02, 0)
	_chassis = Node3D.new()
	_chassis.name = "Chassis"
	add_child(_chassis)
	_chassis.add_child(body)
	if is_luxury:
		_paint_body()
		Greybox.box(_chassis, "Spoiler", Vector3(0, 1.08, size.z / 2 - 0.25), Vector3(1.6, 0.06, 0.35), COLOR_BROKEN, false)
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

	_trunk = Interactable.create("open the trunk", TRUNK_TIME, &"", false, 1.0)
	_trunk.position = Vector3(0, 0.9, SIZE.z / 2 + 0.4)
	_trunk.usable_when = func(_player: Player) -> bool:
		return was_driven and driver == null and _trunk_prompt() != ""
	_trunk.dynamic_prompt = func(_player: Player) -> String: return _trunk_prompt()
	_trunk.completed.connect(func(_player: Player) -> void: _use_trunk())
	add_child(_trunk)


## The engine note rises with speed and stops when the car is left parked.
func _process(_delta: float) -> void:
	var running := driver != null or absf(speed) > 0.5 or left_running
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
		_update_tracker(delta)
		if not driver.is_stunned:
			throttle = Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
			steer = Input.get_axis("move_right", "move_left")
			if driver.is_ducking and throttle != 0.0:
				# Down behind the wheel, the driver cannot reach the pedals.
				throttle = 0.0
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
	if not is_grounded:
		# Nothing to push against in the air: the car carries on as it was.
		steer *= AIR_STEERING
	elif is_handbraking:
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
			if is_luxury:
				top *= LUXURY_PACE
			if tyres_flat:
				top *= FLAT_PACE
			top *= tow_drag
		var pull := lerpf(LAUNCH_ACCELERATION, TOP_END_ACCELERATION, clampf(absf(speed) / top, 0.0, 1.0))
		speed = move_toward(speed, throttle * top, pull * absf(throttle) * delta)
	if tyres_flat:
		# It wanders, more to one side than the other.
		steer = clampf(steer + _pull * (0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.004)), -1.0, 1.0)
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
	slip = moving.dot(right) * exp(-(HANDBRAKE_GRIP if is_handbraking else GRIP * (FLAT_GRIP if tyres_flat else 1.0)) * delta)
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


## Counts down to the tracker calling the police while the car stands
## still, or for the live kind while it dawdles.
func _update_tracker(delta: float) -> void:
	if tracker == &"":
		return
	var idle := absf(speed) < (LIVE_TRACKER_SPEED if tracker == &"live" else 0.5)
	if not idle:
		tracker_left = INF
		return
	if tracker_left == INF:
		tracker_left = LIVE_TRACKER_TIME if tracker == &"live" else PLAIN_TRACKER_TIME
	tracker_left -= delta
	if tracker_left <= 0.0:
		tracker_left = TRACKER_EVERY
		Heat.track_car(get_instance_id(), global_position)
		Sfx.play(&"click", 0.0)
		get_tree().call_group(&"hud", &"say", "The tracker in this car has called the police")


## Rolls the body out of a corner and tips it back under power.
func _lean(cornering: float, pulling: float, delta: float) -> void:
	var weight := minf(8.0 * delta, 1.0)
	# The body also lies along whatever slope the wheels are on.
	var ground := global_basis.inverse() * _ground_normal
	var slope_roll := atan2(-ground.x, ground.y)
	var slope_pitch := atan2(ground.z, ground.y)
	var roll := clampf(-cornering * 0.004, -MAX_ROLL, MAX_ROLL) + slope_roll
	var pitch := clampf(pulling * 0.004, -MAX_PITCH, MAX_PITCH) + slope_pitch
	if not is_grounded:
		# In the air the nose follows the way the car is flying.
		pitch = clampf(atan2(_fall, maxf(absf(speed), 4.0)) * 0.6, -0.35, 0.35)
	_chassis.rotation.z = lerpf(_chassis.rotation.z, roll, weight)
	_chassis.rotation.x = lerpf(_chassis.rotation.x, pitch, weight)
	_collision.rotation.z = lerpf(_collision.rotation.z, slope_roll, weight)
	_collision.rotation.x = lerpf(_collision.rotation.x, slope_pitch, weight)


## Moves the car over the ground: along the slope it is on, falling when
## there is nothing under the wheels, and settling onto whatever it lands on.
func _drive(horizontal: Vector3, delta: float) -> void:
	if is_grounded:
		# Follow the slope, so the body never digs into a hillside. The
		# car keeps this rise or fall if the ground then drops away.
		_fall = -(_ground_normal.x * horizontal.x + _ground_normal.z * horizontal.z) / _ground_normal.y
	else:
		_fall += get_gravity().y * delta
	velocity = horizontal + Vector3.UP * _fall
	move_and_slide()
	var from := global_position + Vector3.UP * GROUND_PROBE_UP
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * GROUND_PROBE_DOWN, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# A slow car hugs the ground over any bump. A fast one only follows
	# ground that falls away gently: over a sharp crest it takes off.
	var pace := clampf(horizontal.length() / JUMP_SPEED, 0.0, 1.0)
	var reach := lerpf(GROUND_SNAP, CREST_SNAP, pace) if is_grounded else 0.05
	if not hit.is_empty() and hit.normal.y > 0.3 and global_position.y - hit.position.y < reach:
		if not is_grounded:
			_land(_fall)
		global_position.y = hit.position.y
		_ground_normal = hit.normal
		is_grounded = true
	else:
		is_grounded = false
		_ground_normal = _ground_normal.lerp(Vector3.UP, minf(2.0 * delta, 1.0)).normalized()
	_spring(delta)


## Coming down after a jump: the body sinks on its springs, and a hard
## landing knocks some speed off and shakes whoever is driving.
func _land(falling: float) -> void:
	if falling > -LANDING_FELT:
		return
	_bounce_speed = maxf(falling * 0.12, -1.6)
	if falling < -HARD_LANDING:
		speed *= 0.85
		Sfx.play_at(&"crash", global_position)
	if driver != null:
		driver.kick_camera(clampf(-falling * 0.012, 0.02, 0.12))


## The body riding on its springs: pushed down by a landing or a knock, it
## comes back up and settles.
func _spring(delta: float) -> void:
	_bounce_speed += (-SPRING * _bounce - DAMPING * _bounce_speed) * delta
	_bounce = clampf(_bounce + _bounce_speed * delta, -0.22, 0.12)
	_chassis.position.y = _bounce - (FLAT_DROP if tyres_flat else 0.0)


## Bursts the tyres. The car can still be driven, badly.
func puncture() -> void:
	if tyres_flat:
		return
	tyres_flat = true
	_pull = FLAT_PULL * (1.0 if randf() < 0.5 else -1.0)
	_bounce_speed = -1.4
	Sfx.play_at(&"smash", global_position, 2.0, 0.7)
	if driver != null:
		driver.kick_camera(0.08)
		get_tree().call_group(&"hud", &"warn", "Your tyres have burst. Find another car, or a respray bay to fix them", 6.0)


## Parks the car somewhere else in the city, to settle onto the ground.
func put_down(at: Vector3, yaw: float) -> void:
	global_position = at + Vector3.UP * 0.4
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	slip = 0.0
	_fall = 0.0
	is_grounded = false
	reset_physics_interpolation()


## What can be done at the trunk right now, or nothing.
func _trunk_prompt() -> String:
	if Wallet.loot_count > 0 and trunk_count < TRUNK_CAPACITY:
		return "stash your loot in the trunk (%d of %d)" % [trunk_count, TRUNK_CAPACITY]
	if trunk_count > 0 and Wallet.has_room():
		return "take loot out of the trunk (%d of %d)" % [trunk_count, TRUNK_CAPACITY]
	return ""


## Stashes what the player carries or, if they carry nothing, hands back as
## much as the bag will hold.
func _use_trunk() -> void:
	if Wallet.loot_count > 0 and trunk_count < TRUNK_CAPACITY:
		var stowed := mini(Wallet.loot_count, TRUNK_CAPACITY - trunk_count)
		trunk_count += stowed
		trunk_value += Wallet.take_loot(stowed)
	elif trunk_count > 0:
		var count := mini(trunk_count, Loadout.loot_capacity - Wallet.loot_count)
		var value := trunk_value * count / trunk_count
		trunk_count -= count
		trunk_value -= value
		Wallet.return_loot(count, value)
	Sfx.play_at(&"click", global_position)


## Clears the trunk out and returns what was in it, in dollars.
func empty_trunk() -> int:
	var value := trunk_value
	trunk_count = 0
	trunk_value = 0
	return value


## A new colour and a mended window. The body is one texture, so the paint
## is changed by turning its hue; glass, tyres and chrome have none to turn.
func repaint() -> void:
	window_broken = false
	tyres_flat = false
	_window.visible = false
	tracker = &""
	tracker_left = INF
	_paint_body()


## Puts a new coat of paint on: another hue, or for an expensive car
## another lacquer.
func _paint_body() -> void:
	_hue = fposmod(_hue + randf_range(0.25, 0.75), 1.0)
	var lacquer := LACQUERS[int(_hue * LACQUERS.size())]
	for mesh: MeshInstance3D in _chassis.find_children("*", "MeshInstance3D", true, false):
		var base := mesh.mesh.surface_get_material(0) as BaseMaterial3D
		if base == null:
			continue
		var paint := mesh.material_override as ShaderMaterial
		if paint == null:
			paint = ShaderMaterial.new()
			paint.shader = _paint_shader()
			paint.set_shader_parameter(&"picture", base.albedo_texture)
			mesh.material_override = paint
		paint.set_shader_parameter(&"turn", _hue)
		paint.set_shader_parameter(&"lacquer", lacquer)
		paint.set_shader_parameter(&"shine", 1.0 if is_luxury else 0.0)


static var _paint: Shader

static func _paint_shader() -> Shader:
	if _paint == null:
		_paint = Shader.new()
		_paint.code = """
shader_type spatial;
uniform sampler2D picture : source_color, filter_linear_mipmap;
uniform float turn;
uniform vec3 lacquer : source_color;
uniform float shine;
void fragment() {
	vec3 color = texture(picture, UV).rgb;
	// Turning about the grey axis changes the hue and nothing else.
	vec3 grey = vec3(0.57735);
	float angle = turn * 6.28319;
	float most = max(color.r, max(color.g, color.b));
	float vivid = (most - min(color.r, min(color.g, color.b))) / max(most, 0.001);
	// Only the bodywork has any colour in it to paint over.
	float body = shine * smoothstep(0.3, 0.45, vivid);
	vec3 coat = lacquer * mix(0.7, 1.15, clamp(most, 0.0, 1.0));
	color = color * cos(angle) + cross(grey, color) * sin(angle) + grey * dot(grey, color) * (1.0 - cos(angle));
	ALBEDO = clamp(mix(color, coat, body), 0.0, 1.0);
	ROUGHNESS = mix(0.4, 0.12, body);
	METALLIC = 0.35 * body;
}
"""
	return _paint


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
		if tracker != &"":
			return "get out (nobody buys a car with a tracker: respray it first)"
		return "sell the car for $%d" % (sale_value + trunk_value)
	if SprayShop.under(self) != null:
		return SprayShop.prompt(get_tree(), tracker != &"")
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
	var drop := car_drop()
	if drop != null and tracker != &"":
		drop = null
	elif drop == null and SprayShop.respray(self):
		return
	var leaving := driver
	leaving.leave_vehicle()
	if drop != null:
		# Whatever is in the trunk goes with the car, and is paid for.
		Wallet.add_cash(sale_value + empty_trunk())
		queue_free()


## Keeps the door's prompt in step with the car and what the player has.
func _refresh_door() -> void:
	var has_key := Wallet.has_key(key_id)
	_door.crime = &"vehicle_theft"
	_door.crime_id = _crime_id
	_door.tool_tag = &""
	if left_running:
		_door.prompt = "take the car while its engine is running"
		_door.hold_time = GET_IN_TIME
	elif is_started or (has_key and not is_locked):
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
		if left_running:
			left_running = false
			get_tree().call_group(&"witnesses", &"witness_instant_crime", &"vehicle_theft", _crime_id)
		is_started = true
		driver = player
		was_driven = true
		player.enter_vehicle(self)
		if tracker != &"":
			get_tree().call_group(&"hud", &"say", "This car has a live tracker: keep your speed up until you can respray it" if tracker == &"live" \
				else "This car has a tracker: do not stop for long until you can respray it", 7.0)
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


## Running into someone or something. A person is hurt as much as the car
## was moving and thrown the way it was going; the car loses speed and
## rocks on its springs. Another car is shunted along.
func _hit(victim: Object, impact_speed: float) -> void:
	if _hit_wait > 0.0 or impact_speed < HARM_SPEED:
		return
	var heading := -global_basis.z * signf(speed if speed != 0.0 else 1.0)
	if victim is Car and victim != self:
		_hit_wait = 0.5
		var other := victim as Car
		if driver != null and other is ArmouredTruck:
			(other as ArmouredTruck).rammed(impact_speed)
		var blow := heading * impact_speed * SHUNT
		other.speed += blow.dot(-other.global_basis.z)
		other.slip += blow.dot(other.global_basis.x)
		_bounce_speed = -0.8
		if driver != null:
			driver.kick_camera(clampf(impact_speed * 0.006, 0.02, 0.1))
		return
	if driver == null or not (victim is Civilian or victim is Officer):
		return
	_hit_wait = 0.5
	var person := victim as Node3D
	# Thrown forward and up, and a little to whichever side they were on.
	var aside := global_basis.x * signf((person.global_position - global_position).dot(global_basis.x)) * 0.25
	var throw := (heading + aside).normalized() * impact_speed * THROW_SPEED + Vector3.UP * impact_speed * THROW_LIFT
	person.set_meta(&"impact", throw)
	driver.combat.resolve_hit(victim, impact_speed * DAMAGE_PER_SPEED)
	if is_instance_valid(person) and not person.is_queued_for_deletion():
		# Still standing: knocked aside.
		person.remove_meta(&"impact")
		person.call(&"shove", throw * 0.5)
	speed *= HIT_PERSON_KEEPS
	_bounce_speed = -1.0
	driver.kick_camera(clampf(impact_speed * 0.008, 0.03, 0.12))
	Sfx.play_at(&"punch", global_position)
