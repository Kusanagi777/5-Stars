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
## Ledges: how high the body rides, the highest one the car can mount, and
## how long it goes on feeling for one after touching it.
const CLEARANCE := 0.25
const STEP_MOST := 0.75
const STEP_TIME := 0.4
## Fallen this far with nothing at all beneath, it is out of the world.
const LOST_DROP := 2.0
const LOST_DEPTH := 400.0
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
## Sideways metres a second at which tyres squeal and smoke, and the speed
## above which the handbrake makes them.
const SKID_SLIP := 2.6
const SKID_SPEED := 6.0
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
const SALE_VALUE := 2000
## Share of the price lost to a smashed window.
const DAMAGE_DISCOUNT := 0.3

## Driving on burst tyres: what is left of the car's top speed and grip,
## how hard it pulls to one side, and how low it sits.
const FLAT_PACE := 0.5
const FLAT_GRIP := 0.35
const FLAT_PULL := 0.22
const RUN_FLAT_TIME := 30.0
const FLAT_DROP := 0.09

## Expensive cars: what one sells for, how much faster it is, and how they
## are drawn.
const LUXURY_VALUE := 25_000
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

## Getting out at speed: what it costs, and how long a car keeps going by
## itself if the accelerator was held down.
const BAIL_DAMAGE := 1.8
const BAIL_KEEPS := 0.55
const RUNAWAY_TIME := 7.0
const RUNAWAY_NOISE := 45.0
## Shoving the door open on someone: how far out it reaches, and what it
## does standing still and for each metre a second.
const DOOR_REACH := 1.5
const DOOR_DAMAGE := 22.0
const DOOR_DAMAGE_PER_SPEED := 5.0
const DOOR_PUSH := 6.0
const DOOR_TIME := 0.7

const LAYER := 16  # Physics layer 5, "vehicle".
const SOLID := 1 | 4 | LAYER  # What it runs into: the world, NPCs and other cars.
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
		var value := price if price > 0 else (LUXURY_VALUE if is_luxury else SALE_VALUE)
		return int(value * (1.0 - DAMAGE_DISCOUNT)) if window_broken else value

## What this one sells for, if it is not an ordinary car.
var price := 0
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
## Seconds that run-flat tyres will hold out once they have burst, or 0.
var run_flat_left := 0.0
var _pull := 0.0

## What is left of the car's top speed with something in tow.
var tow_drag := 1.0

## Loot stashed in the trunk: how many pieces, and their worth together.
var trunk_count := 0
var trunk_value := 0
## What a dealer will pay for whoever is tied up in the trunk, or 0.
var captive_ransom := 0
## True once the player has driven it, which is when the trunk is theirs.
var was_driven := false

var _color := Color.WHITE
var _hue := 0.0
var _trunk: Interactable
var _crime_id := 0
var _door: Interactable
var _window: Node3D
var _engine: AudioStreamPlayer3D
var _skid: AudioStreamPlayer3D
var _smoke: CPUParticles3D
## Which city model the car is drawn with.
var model := "car_sedan"
var _hit_wait := 0.0
var _chassis: Node3D
var _collision: CollisionShape3D
var _fall := 0.0
var _ground_normal := Vector3.UP
var _bounce := 0.0
var _bounce_speed := 0.0
## Driving itself to the tracked marker, or null.
var auto: AutoDrive
## Who jumped out and left it going, while it is still moving.
var launched_by: Player
var _runaway_left := 0.0
var _step_left := 0.0
var _slip_left := 0.0
## Where it last stood on something.
var _stood_at := Vector3(0.0, -INF, 0.0)
var is_slipping: bool:
	get:
		return _slip_left > 0.0
var _door_wait := 0.0
var _stick_tapped := false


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
	collision_mask = SOLID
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
		if tracker == &"":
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
		return driver == null and (_can_take_captive(_player) or was_driven and _player.carried == null and _trunk_prompt() != "")
	_trunk.dynamic_prompt = func(player: Player) -> String:
		return "put the captive in the trunk" if _can_take_captive(player) else _trunk_prompt()
	_trunk.completed.connect(func(player: Player) -> void:
		if _can_take_captive(player):
			captive_ransom = player.carried.ransom
			player.take_carried()
			get_tree().call_group(&"hud", &"say", "Drive them to a dealer and trade at the hatch")
		else:
			_use_trunk())
	add_child(_trunk)


## The engine note rises with speed and stops when the car is left parked.
## How a crash feels to whoever is near: sparks where the metal met, and
## the view thrown about by how hard it was.
func _crash_feel(impact_speed: float, at: Vector3) -> void:
	Juice.sparks(at, Vector3.UP, clampi(int(impact_speed), 4, 18))
	if driver != null:
		Juice.shake(clampf(impact_speed * 0.035, 0.1, 0.7))
		if impact_speed > 9.0:
			Juice.hit_stop(Juice.STOP_CRASH)
	else:
		Juice.shake_from(global_position, clampf(impact_speed * 0.03, 0.1, 0.5))


## Tyres that are sliding squeal and leave smoke behind them.
func _update_skid() -> void:
	var sliding := is_grounded and (absf(slip) > SKID_SLIP or (is_handbraking and absf(speed) > SKID_SPEED))
	var loud := clampf(maxf(absf(slip) / 9.0, 0.35 if sliding else 0.0), 0.0, 1.0)
	if _skid == null:
		if not sliding:
			return
		_skid = Sfx.loop_on(self, &"skid", -10.0)
		_smoke = CPUParticles3D.new()
		_smoke.amount = 40
		_smoke.lifetime = 0.9
		_smoke.local_coords = false
		_smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		_smoke.emission_box_extents = Vector3(SIZE.x * 0.5, 0.05, 0.2)
		_smoke.direction = Vector3.UP
		_smoke.spread = 50.0
		_smoke.initial_velocity_min = 0.3
		_smoke.initial_velocity_max = 1.1
		_smoke.gravity = Vector3.UP * 0.7
		_smoke.scale_amount_min = 0.8
		_smoke.scale_amount_max = 1.5
		var swell := Curve.new()
		swell.add_point(Vector2(0.0, 0.35))
		swell.add_point(Vector2(1.0, 1.8))
		_smoke.scale_amount_curve = swell
		var fade := Gradient.new()
		fade.set_color(0, Color(Juice.COLOR_SMOKE, 0.4))
		fade.set_color(1, Color(Juice.COLOR_SMOKE, 0.0))
		_smoke.color_ramp = fade
		var mesh := SphereMesh.new()
		mesh.radius = 0.32
		mesh.height = 0.64
		mesh.radial_segments = 12
		mesh.rings = 6
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.vertex_color_use_as_albedo = true
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mesh.material = material
		_smoke.mesh = mesh
		_smoke.position = Vector3(0.0, 0.15, SIZE.z * 0.38)
		add_child(_smoke)
	_smoke.emitting = sliding
	if sliding and not _skid.playing:
		_skid.play()
	elif not sliding and _skid.playing:
		_skid.stop()
	_skid.volume_db = lerpf(-22.0, -7.0, loud)
	_skid.pitch_scale = 0.85 + 0.3 * loud


func _process(_delta: float) -> void:
	_update_skid()
	var running := driver != null or absf(speed) > 0.5 or left_running
	if running and not _engine.playing:
		_engine.play()
	elif not running and _engine.playing:
		_engine.stop()
	_engine.pitch_scale = 0.7 + absf(speed) / HIGHWAY_SPEED * 1.2


func _physics_process(delta: float) -> void:
	_hit_wait = maxf(_hit_wait - delta, 0.0)
	_door_wait = maxf(_door_wait - delta, 0.0)
	_update_slipping(delta)
	if run_flat_left > 0.0:
		run_flat_left = maxf(run_flat_left - delta, 0.0)
		if run_flat_left <= 0.0:
			_go_flat()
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
			_update_auto()
			if auto != null:
				var hands := auto.controls(self, delta)
				throttle = hands.x
				steer = hands.y
				if auto.is_done:
					stop_auto("You have arrived" if CityMap.tracked == null and Heat.stars < 2 else "")
			if Input.is_action_just_pressed("drive_fire") and not driver.combat.can_fire_from_car and not driver.is_ducking:
				shove_door()
			if Input.is_action_just_pressed("interact"):
				_on_interact_pressed()
				if driver == null:
					return
	else:
		is_handbraking = false
		auto = null
		_refresh_door()
		if _runaway_left > 0.0:
			_run_away(delta)
			throttle = 1.0
		if speed == 0.0 and throttle == 0.0:
			launched_by = null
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
		Sfx.play_at(&"crash", global_position, 0.0, randf_range(0.9, 1.1))
		_crash_feel(absf(speed_before) - absf(speed), global_position + forward * signf(speed_before) * SIZE.z * 0.5 + Vector3.UP * 0.5)
		if launched_by != null:
			# Everyone hears it, and the police come to look at this instead.
			_runaway_left = 0.0
			get_tree().call_group(&"witnesses", &"hear_noise", global_position, RUNAWAY_NOISE)


## Lets the car through whatever it is caught on for a few seconds. The
## ground still holds it, and it is solid again only once it is clear.
func slip_through(seconds: float) -> void:
	if is_slipping or not is_grounded:
		return
	_slip_left = seconds
	collision_mask = 0


func _update_slipping(delta: float) -> void:
	if _slip_left <= 0.0:
		return
	_slip_left -= delta
	if _slip_left > 0.0:
		return
	if not is_grounded:
		_slip_left = 0.05
		return
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _collision.shape
	query.transform = _collision.global_transform.translated(Vector3.UP * 0.3)
	query.collision_mask = SOLID
	query.exclude = [get_rid()]
	if get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		collision_mask = SOLID
	else:
		_slip_left = 0.2


## T, or the left stick clicked by itself, hands the wheel over or takes it
## back. So does steering.
func _update_auto() -> void:
	# Both sticks together are Focus, so the left one counts when let go.
	if Input.is_action_just_pressed("sprint_toggle"):
		_stick_tapped = true
	if Input.is_action_pressed("reload"):
		_stick_tapped = false
	var tapped := _stick_tapped and Input.is_action_just_released("sprint_toggle")
	if tapped:
		_stick_tapped = false
	if Input.is_action_just_pressed("auto_drive") or tapped:
		if auto != null:
			stop_auto("You have the wheel")
		elif AutoDrive.refusal() != "":
			get_tree().call_group(&"hud", &"say", AutoDrive.refusal())
		else:
			auto = AutoDrive.new()
			get_tree().call_group(&"hud", &"say", "Driving to your marker. Steer to take over")
	elif auto != null and auto.is_overridden():
		stop_auto("You have the wheel")


func stop_auto(line: String) -> void:
	auto = null
	if line != "":
		get_tree().call_group(&"hud", &"say", line, 2.5)


## Jumps out with the car still moving. With the accelerator held down it
## is wedged there, and the car goes on without anybody.
func bail_out() -> void:
	var who := driver
	var pace := absf(speed)
	var moving := velocity * BAIL_KEEPS
	if Input.is_action_pressed("accelerate") and speed > 0.0:
		_runaway_left = RUNAWAY_TIME
	who.leave_vehicle()
	launched_by = who
	who.tumble(Vector3(moving.x, 0.0, moving.z), (pace - EXIT_SPEED) * BAIL_DAMAGE)


## Going by itself. Police who have lost the player and know the car go
## after that.
func _run_away(delta: float) -> void:
	_runaway_left -= delta
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch != null and Heat.known_car == get_instance_id() and not dispatch.player_spotted:
		dispatch.last_known_position = global_position


## Throws a door open into whoever is beside the car.
func shove_door() -> void:
	if _door_wait > 0.0:
		return
	_door_wait = DOOR_TIME
	var victim: Node3D
	var side := -1.0
	var nearest := DOOR_REACH
	for person: Node3D in get_tree().get_nodes_in_group(&"witnesses"):
		var at := to_local(person.global_position)
		var out := absf(at.x) - SIZE.x / 2
		if absf(at.y) < 1.5 and absf(at.z) < SIZE.z * 0.42 and out > -0.3 and out < nearest:
			victim = person
			nearest = out
			side = signf(at.x)
	_swing_door(side)
	Sfx.play_at(&"crash" if victim != null else &"click", global_position, -4.0, 1.4)
	if victim == null:
		return
	var push := (global_basis.x * side - global_basis.z * speed * 0.15).normalized() * DOOR_PUSH
	victim.set_meta(&"impact", push + Vector3.UP * 1.5)
	driver.combat.resolve_hit(victim, DOOR_DAMAGE + absf(speed) * DOOR_DAMAGE_PER_SPEED)
	if is_instance_valid(victim) and not victim.is_queued_for_deletion():
		victim.remove_meta(&"impact")
		if victim.has_method(&"shove"):
			victim.call(&"shove", push)


## The city's cars are one piece, so the open door is a panel of its own
## for as long as it is out.
func _swing_door(side: float) -> void:
	var hinge := Node3D.new()
	hinge.position = Vector3(side * SIZE.x / 2, 0.75, -0.55)
	_chassis.add_child(hinge)
	Greybox.box(hinge, "Door", Vector3(0, 0, 0.55), Vector3(0.07, 0.75, 1.1), Color(0.16, 0.17, 0.2), false)
	Greybox.box(hinge, "Pane", Vector3(0, 0.52, 0.6), Vector3(0.04, 0.32, 0.9), COLOR_BROKEN, false)
	var swing := hinge.create_tween()
	swing.tween_property(hinge, "rotation:y", side * 1.15, 0.1)
	swing.tween_interval(0.25)
	swing.tween_property(hinge, "rotation:y", 0.0, 0.25)
	swing.tween_callback(hinge.queue_free)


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
	_step_left = maxf(_step_left - delta, 0.0)
	var is_resting := false
	for index in get_slide_collision_count():
		var touched := get_slide_collision(index)
		is_resting = is_resting or touched.get_normal().y > 0.7
		if touched.get_normal().y > 0.7 and to_local(touched.get_position()).y > CLEARANCE:
			_step_left = STEP_TIME
	var from := global_position + Vector3.UP * GROUND_PROBE_UP
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * GROUND_PROBE_DOWN, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	# A slow car hugs the ground over any bump. A fast one only follows
	# ground that falls away gently: over a sharp crest it takes off.
	var pace := clampf(horizontal.length() / JUMP_SPEED, 0.0, 1.0)
	var reach := lerpf(GROUND_SNAP, CREST_SNAP, pace) if is_grounded else 0.05
	if not is_grounded and is_resting:
		reach = GROUND_SNAP  # Set down on a slope, its nose touches first.
	if not hit.is_empty() and hit.normal.y > 0.3 and global_position.y - hit.position.y < reach:
		if not is_grounded:
			_land(_fall)
		global_position.y = hit.position.y + _step_up(horizontal, hit)
		_ground_normal = hit.normal
		is_grounded = true
		_stood_at = global_position
	else:
		is_grounded = false
		_ground_normal = _ground_normal.lerp(Vector3.UP, minf(2.0 * delta, 1.0)).normalized()
	_spring(delta)
	if not is_grounded and global_position.y < _stood_at.y - LOST_DROP:
		_save_from_the_void()


## There are gaps in the ground where a tunnel meets the hillside. A car
## that has dropped into one goes back on the nearest road.
func _save_from_the_void() -> void:
	var below := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * LOST_DEPTH, 1)
	if not get_world_3d().direct_space_state.intersect_ray(below).is_empty():
		return
	var place := auto.onward(_stood_at) if auto != null else _stood_at
	if place == _stood_at:
		var street := StreetGraph.nearest(_stood_at)
		if street >= 0:
			place = StreetGraph.point(street)
	_slip_left = 0.0
	collision_mask = SOLID
	_stood_at = place
	put_down(place, rotation.y)


## How far to ride up for a ledge the nose has met, such as the edge of a
## road from the ground beside it: without this the car digs in and stays.
func _step_up(horizontal: Vector3, under: Dictionary) -> float:
	if _step_left <= 0.0 or horizontal.is_zero_approx():
		return 0.0
	var ahead := horizontal.normalized() * SIZE.z * 0.52
	var from: Vector3 = under.position + ahead + Vector3.UP * GROUND_PROBE_UP
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * GROUND_PROBE_UP * 1.5, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y < 0.7:
		return 0.0
	var slope: float = -(under.normal.x * ahead.x + under.normal.z * ahead.z) / under.normal.y
	var ledge: float = hit.position.y - under.position.y - slope
	return maxf(ledge - CLEARANCE * 0.5, 0.0) if ledge < STEP_MOST else 0.0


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
	if run_flat_left > 0.0:
		return
	if driver != null and Loadout.owns(&"run_flats"):
		run_flat_left = RUN_FLAT_TIME
		Juice.shake(0.3)
		get_tree().call_group(&"hud", &"say", "Your run-flat tyres will hold for %d seconds" % int(RUN_FLAT_TIME))
		return
	_go_flat()


func _go_flat() -> void:
	tyres_flat = true
	_pull = FLAT_PULL * (1.0 if randf() < 0.5 else -1.0)
	_bounce_speed = -1.4
	Sfx.play_at(&"smash", global_position, 2.0, 0.7)
	Juice.puff(global_position + Vector3.UP * 0.3, Juice.COLOR_SMOKE, 10, 0.2)
	if driver != null:
		Juice.shake(0.45)
		driver.kick_camera(0.08)
		get_tree().call_group(&"hud", &"warn", "Your tyres have burst. Find another car, or a respray bay to fix them", 6.0)


## Something has gone off beside the car. `share` is how much of the blast
## reached it, from 0 to 1.
func blow_up(share: float) -> void:
	window_broken = true
	speed *= 1.0 - share * 0.7
	puncture()
	_bounce_speed += 3.0 * share


## Parks the car somewhere else in the city, to settle onto the ground.
func put_down(at: Vector3, yaw: float) -> void:
	global_position = at + Vector3.UP * 0.4
	_stood_at = at
	rotation = Vector3(0.0, yaw, 0.0)
	velocity = Vector3.ZERO
	speed = 0.0
	slip = 0.0
	_fall = 0.0
	is_grounded = false
	reset_physics_interpolation()


## There is room in a trunk for one person, if the car has been opened.
func _can_take_captive(player: Player) -> bool:
	return captive_ransom == 0 and not is_locked and player.carried != null and player.carried.alive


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
	run_flat_left = 0.0
	_window.visible = false
	tracker = &""
	tracker_left = INF
	_paint_body()


## Puts a new coat of paint on: another hue, or for an expensive car
## another lacquer. A `lacquer` picked for it goes on any car.
func _paint_body(picked := Color.TRANSPARENT) -> void:
	_hue = fposmod(_hue + randf_range(0.25, 0.75), 1.0)
	var lacquer := LACQUERS[int(_hue * LACQUERS.size())] if picked == Color.TRANSPARENT else picked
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
		paint.set_shader_parameter(&"shine", 1.0 if is_luxury or picked != Color.TRANSPARENT else 0.0)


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
		if captive_ransom > 0:
			return "get out (hand over who is in the trunk first)"
		return "sell the car for $%s" % UiTheme.grouped(sale_value + trunk_value)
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
		bail_out()
		return
	var drop := car_drop()
	if drop != null and (tracker != &"" or captive_ransom > 0):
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
	_runaway_left = 0.0
	launched_by = null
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
			Juice.shatter(_door.global_position + Vector3.UP * 0.5)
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
		_crash_feel(impact_speed, (global_position + other.global_position) / 2 + Vector3.UP * 0.6)
		if driver != null:
			driver.kick_camera(clampf(impact_speed * 0.006, 0.02, 0.1))
		return
	var culprit := driver if driver != null else launched_by
	if culprit == null or not (victim is Civilian or victim is Officer):
		return
	_hit_wait = 0.5
	var person := victim as Node3D
	# Thrown forward and up, and a little to whichever side they were on.
	var aside := global_basis.x * signf((person.global_position - global_position).dot(global_basis.x)) * 0.25
	var throw := (heading + aside).normalized() * impact_speed * THROW_SPEED + Vector3.UP * impact_speed * THROW_LIFT
	person.set_meta(&"impact", throw)
	culprit.combat.resolve_hit(victim, impact_speed * DAMAGE_PER_SPEED)
	if is_instance_valid(person) and not person.is_queued_for_deletion():
		# Still standing: knocked aside.
		person.remove_meta(&"impact")
		person.call(&"shove", throw * 0.5)
	speed *= HIT_PERSON_KEEPS
	_bounce_speed = -1.0
	if driver != null:
		driver.kick_camera(clampf(impact_speed * 0.008, 0.03, 0.12))
		Juice.hit_stop(Juice.STOP_CRASH)
		Juice.shake(clampf(impact_speed * 0.03, 0.15, 0.5))
	Sfx.play_at(&"punch", global_position, 0.0, randf_range(0.85, 1.0))
