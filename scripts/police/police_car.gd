class_name PoliceCar
extends Car
## A police car. It drives along the street grid to the player's last known
## position, chases and rams a car the player is driving, and when it gets
## close to a player who is on foot or has been stopped, its crew of two
## gets out to make the arrest. A police car can also be parked across the
## road as half of a roadblock, in which case it never moves.

const CRUISE_SPEED := 15.0
const HIGHWAY_CRUISE_SPEED := 22.0
const CORNER_SPEED := 7.0
## How close to the target the crew gets out.
const DEPLOY_DISTANCE := 8.0
## How far the crew can see the player from inside the car.
const SIGHT_RANGE := 45.0
## Distance the car looks ahead along the roads when following them.
const LOOKAHEAD := 9.0
const RAM_SLOWDOWN := 0.5
## Seconds between working out the way through the real streets again.
const ROUTE_EVERY := 1.5
## Out in the real city the crew gets out this close, once the road runs out.
const STREET_DEPLOY_DISTANCE := 35.0
const CREW := 2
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
var _route := PackedInt32Array()
var _route_wait := 0.0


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
	# the road; otherwise follow the streets round to it.
	var aim := target
	if distance > DEPLOY_DISTANCE * 1.5 and not _clear_run_to(target):
		if not StreetGraph.in_centre(global_position) or not StreetGraph.in_centre(target):
			aim = _street_aim(target, delta)
			if _route.size() <= 1 and distance < STREET_DEPLOY_DISTANCE:
				# As near as the streets go: the crew continues on foot.
				_deploy_crew()
				return
		elif Roads.distance(global_position, target) < 4.0:
			# As near as the road goes: the crew continues on foot.
			_deploy_crew()
			return
		else:
			aim = Roads.ahead(global_position, target, LOOKAHEAD)

	_drive_toward(aim, delta)


func _drive_toward(aim: Vector3, delta: float) -> void:
	var to_aim := aim - global_position
	to_aim.y = 0.0
	var turn_needed := wrapf(atan2(-to_aim.x, -to_aim.z) - rotation.y, -PI, PI)
	var cruise := HIGHWAY_CRUISE_SPEED if Roads.on_highway(global_position) else CRUISE_SPEED
	var wanted_speed := CORNER_SPEED if absf(turn_needed) > 0.5 else cruise
	var steer := clampf(turn_needed * 2.0, -1.0, 1.0)

	# Back away from whatever the car has run into.
	if _reverse_left > 0.0:
		_reverse_left -= delta
		wanted_speed = -MAX_REVERSE
		steer = -steer
	elif absf(speed) < 1.5:
		_stuck_time += delta
		if _stuck_time > 1.0:
			_stuck_time = 0.0
			_reverse_left = 1.2
	else:
		_stuck_time = 0.0

	speed = move_toward(speed, wanted_speed, (BRAKING if absf(wanted_speed) < absf(speed) else ACCELERATION) * delta)
	rotation.y += steer * TURN_RATE * clampf(speed / 6.0, -1.0, 1.0) * delta

	var forward := -global_basis.z
	var before := global_position
	_drive(forward * speed, delta)
	# No faster than the car really went, so one pushing at a wall reads
	# as stopped and backs away.
	var covered := (global_position - before).length() / delta
	speed = clampf(velocity.dot(forward), -covered - 1.0, covered + 1.0)
	for index in get_slide_collision_count():
		var other := get_slide_collision(index).get_collider() as Car
		if other != null and other.driver != null and _ram_wait <= 0.0:
			# Ramming knocks the speed out of the player's car.
			_ram_wait = 1.0
			other.speed *= RAM_SLOWDOWN


## Where to steer to reach `target` by the real city's streets: a point a
## little way along the route there, which is worked out again every so
## often as the target moves.
func _street_aim(target: Vector3, delta: float) -> Vector3:
	_route_wait -= delta
	if _route_wait <= 0.0:
		_route_wait = ROUTE_EVERY
		_route = StreetGraph.route(StreetGraph.nearest(global_position), StreetGraph.nearest(target))
	while _route.size() > 1 and _flat_distance(StreetGraph.point(_route[0])) < LOOKAHEAD:
		_route.remove_at(0)
	return StreetGraph.point(_route[0]) if not _route.is_empty() else target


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
	if eyes.distance_to(point) > minf(SIGHT_RANGE, player.hidden_range):
		return false
	var query := PhysicsRayQueryParameters3D.create(eyes, point, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## True if nothing solid lies between the car and `point` at bumper height.
func _clear_run_to(point: Vector3) -> bool:
	var from := global_position + Vector3.UP * 0.8
	var to := point + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _flat_distance(point: Vector3) -> float:
	var offset := point - global_position
	offset.y = 0.0
	return offset.length()
