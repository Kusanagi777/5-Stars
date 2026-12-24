class_name PoliceCar
extends Car
## A police car. It drives round the ring road to the player's last known
## position, chases and rams a car the player is driving, and when it gets
## close to a player who is on foot or has been stopped, its crew of two
## gets out to make the arrest. A police car can also be parked across the
## road as half of a roadblock, in which case it never moves.

const CRUISE_SPEED := 15.0
const CORNER_SPEED := 7.0
## How close to the target the crew gets out.
const DEPLOY_DISTANCE := 8.0
## How far the crew can see the player from inside the car.
const SIGHT_RANGE := 45.0
## Distance the car looks ahead along the ring road when following it.
const LOOKAHEAD := 9.0
const RAM_SLOWDOWN := 0.5
const CREW := 2
## Half the side of the square the ring road's centre line makes.
const RING_HALF := 35.0
const RING_SIDE := RING_HALF * 2
const RING_LENGTH := RING_SIDE * 4
const COLOR_BODY := Color(0.9, 0.9, 0.92)

var dispatch: PoliceDispatch
## Parked across the road and never driven.
var is_roadblock := false
## True once the crew has got out. The car is then just an obstacle.
var crew_deployed := false
## Seconds since the crew got out.
var deployed_time := 0.0

var _player: Player
var _stuck_time := 0.0
var _reverse_left := 0.0
var _ram_wait := 0.0
var _siren: AudioStreamPlayer3D


static func create_police(owner_dispatch: PoliceDispatch) -> PoliceCar:
	var car := PoliceCar.new()
	car.dispatch = owner_dispatch
	car._color = COLOR_BODY
	car.model = "car_police"
	car.is_locked = false
	return car


func _ready() -> void:
	super()
	add_to_group(&"police_cars")
	remove_from_group(&"cars")
	_door.enabled = false  # Police cars cannot be stolen.
	_siren = Sfx.loop_on(self, &"siren", -10.0)


## The siren runs while the car is on its way to a call.
func _process(delta: float) -> void:
	super(delta)
	var responding := not is_roadblock and not crew_deployed and absf(speed) > 0.5
	if responding and not _siren.playing:
		_siren.play()
	elif not responding and _siren.playing:
		_siren.stop()


## The point on the ring road's centre line `along` metres round it, going
## east along the south side first.
static func ring_point(along: float) -> Vector3:
	var s := fposmod(along, RING_LENGTH)
	var t := fmod(s, RING_SIDE) - RING_HALF
	match int(s / RING_SIDE):
		0: return Vector3(t, 0, RING_HALF)
		1: return Vector3(RING_HALF, 0, -t)
		2: return Vector3(-t, 0, -RING_HALF)
		_: return Vector3(-RING_HALF, 0, t)


## How far round the ring road the nearest point to `point` is.
static func ring_position(point: Vector3) -> float:
	var x := clampf(point.x, -RING_HALF, RING_HALF)
	var z := clampf(point.z, -RING_HALF, RING_HALF)
	var to_south := absf(point.z - RING_HALF)
	var to_east := absf(point.x - RING_HALF)
	var to_north := absf(point.z + RING_HALF)
	var to_west := absf(point.x + RING_HALF)
	var nearest := minf(minf(to_south, to_north), minf(to_east, to_west))
	if nearest == to_south:
		return x + RING_HALF
	if nearest == to_east:
		return RING_SIDE + RING_HALF - z
	if nearest == to_north:
		return RING_SIDE * 2 + RING_HALF - x
	return RING_SIDE * 3 + z + RING_HALF


func _physics_process(delta: float) -> void:
	if is_roadblock:
		return
	if crew_deployed:
		deployed_time += delta
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	_ram_wait = maxf(_ram_wait - delta, 0.0)

	var wanted := Heat.stars >= 2
	var sees_player := wanted and _sees(_player)
	if sees_player:
		dispatch.report_sighting(_player.global_position)
	var target := dispatch.last_known_position
	var distance := _flat_distance(target)
	var player_stopped := _player.vehicle == null or absf(_player.vehicle.speed) < EXIT_SPEED
	if wanted and distance < DEPLOY_DISTANCE and (player_stopped or not sees_player):
		_deploy_crew()
		return

	# Drive straight at the target when it is close or in plain view down
	# the road; otherwise follow the ring road round to it.
	var aim := target
	if distance > DEPLOY_DISTANCE * 1.5 and not _clear_run_to(target):
		var here := ring_position(global_position)
		var gap := wrapf(ring_position(target) - here, -RING_LENGTH / 2, RING_LENGTH / 2)
		if absf(gap) < 4.0:
			# As near as the road goes: the crew continues on foot.
			_deploy_crew()
			return
		aim = ring_point(here + signf(gap) * minf(absf(gap), LOOKAHEAD))

	_drive_toward(aim, delta)


func _drive_toward(aim: Vector3, delta: float) -> void:
	var to_aim := aim - global_position
	to_aim.y = 0.0
	var turn_needed := wrapf(atan2(-to_aim.x, -to_aim.z) - rotation.y, -PI, PI)
	var wanted_speed := CORNER_SPEED if absf(turn_needed) > 0.5 else CRUISE_SPEED
	var steer := clampf(turn_needed * 2.0, -1.0, 1.0)

	# Back away from whatever the car has run into.
	if _reverse_left > 0.0:
		_reverse_left -= delta
		wanted_speed = -MAX_REVERSE
		steer = -steer
	elif absf(speed) < 0.5:
		_stuck_time += delta
		if _stuck_time > 1.0:
			_stuck_time = 0.0
			_reverse_left = 1.2
	else:
		_stuck_time = 0.0

	speed = move_toward(speed, wanted_speed, (BRAKING if absf(wanted_speed) < absf(speed) else ACCELERATION) * delta)
	rotation.y += steer * TURN_RATE * clampf(speed / 6.0, -1.0, 1.0) * delta

	var forward := -global_basis.z
	velocity = forward * speed
	move_and_slide()
	speed = velocity.dot(forward)
	for index in get_slide_collision_count():
		var other := get_slide_collision(index).get_collider() as Car
		if other != null and other.driver != null and _ram_wait <= 0.0:
			# Ramming knocks the speed out of the player's car.
			_ram_wait = 1.0
			other.speed *= RAM_SLOWDOWN


## The crew gets out and carries on as officers on foot.
func _deploy_crew() -> void:
	crew_deployed = true
	speed = 0.0
	for index in CREW:
		var side := -1.0 if index == 0 else 1.0
		dispatch.spawn_reinforcement(global_position + global_basis.x * side * (SIZE.x / 2 + 0.7))


func _sees(player: Player) -> bool:
	var eyes := global_position + Vector3.UP * 1.2
	var point := player.get_aim_point()
	if eyes.distance_to(point) > SIGHT_RANGE:
		return false
	var query := PhysicsRayQueryParameters3D.create(eyes, point, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## True if nothing solid lies between the car and `point` at bumper height.
func _clear_run_to(point: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.8
	var to := Vector3(point.x, 0.8, point.z)
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat_distance(point: Vector3) -> float:
	var offset := point - global_position
	offset.y = 0.0
	return offset.length()
