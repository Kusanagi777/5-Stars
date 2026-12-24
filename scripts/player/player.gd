class_name Player
extends CharacterBody3D
## Third-person player: walk, sprint, crouch and jump, with a mouse-driven
## orbit camera. Movement is relative to where the camera is looking.

@export_group("Movement")
@export var walk_speed := 4.0
@export var sprint_speed := 7.5
@export var crouch_speed := 2.0
@export var jump_velocity := 4.5
@export var acceleration := 14.0
@export var air_acceleration := 3.0
@export var turn_speed := 12.0

## Share of normal speed while carrying a body.
@export var carry_speed_multiplier := 0.6

@export_group("Camera")
@export var mouse_sensitivity := 0.0025
## Camera turn rate at full right-stick deflection, in radians per second.
@export var stick_look_speed := 2.8
@export var min_pitch := deg_to_rad(-70.0)
@export var max_pitch := deg_to_rad(35.0)

## Camera placement: over the right shoulder, and pulled in tight to aim.
const SHOULDER_OFFSET := 0.75
const AIM_SHOULDER_OFFSET := 1.15
const AIM_DISTANCE := 2.6
const AIM_FOV := 50.0
const AIM_LOOK_SCALE := 0.6
const CAMERA_LERP_SPEED := 12.0
## Room kept between the shoulder camera and a wall beside the player.
const CAMERA_WALL_GAP := 0.3
const MAX_HEALTH := 100.0
## Seconds without being hurt before health starts to come back.
const REGEN_DELAY := 6.0
const REGEN_RATE := 8.0
## Height the player reaches from when checking for walls in the way.
const REACH_HEIGHT := 1.3
## How close to a thing an obstacle can be and still count as part of it.
const REACH_SLACK := 0.35
## How much further back the camera sits when driving.
const DRIVING_CAMERA_DISTANCE := 1.7
const DRIVING_AIM_DISTANCE := 0.75
## Degrees the view widens by at full speed.
const DRIVING_SPEED_FOV := 12.0
const STAND_HEIGHT := 1.8
const CLIMB_SPEED := 3.0
## Chase camera: left alone for this long at the wheel, the view settles
## low behind the car.
const CHASE_DELAY := 1.0
const CHASE_PITCH := -0.2
const CHASE_SPEED := 2.5
## The car must be moving at least this fast for the view to follow it.
const CHASE_MIN_SPEED := 2.0
## Cover: how near a wall or car must be, how far off it the player
## stands, and the speed of sliding along it.
const COVER_REACH := 1.6
const COVER_GAP := 0.45
const COVER_SPEED := 2.6
## Walls and cars.
const COVER_MASK := 1 | 16
## Cover lower than this has to be crouched behind.
const COVER_HEAD_HEIGHT := 1.5
## Seconds of pulling away from cover before letting go of it.
const COVER_LEAVE_TIME := 0.25
## Metres a second gained each second: quick off the mark, slower to wind
## up into a sprint, and a short slide to a stop.
const GROUND_ACCELERATION := 26.0
const SPRINT_ACCELERATION := 10.0
const GROUND_BRAKING := 32.0
## A sprinting runner cannot turn on the spot.
const SPRINT_TURN_SPEED := 6.5
## How far the figure banks into a turn, and how fast it gets there.
const LEAN := 0.045
const MAX_LEAN := 0.22
const LEAN_SPEED := 8.0
const SPRINT_FOV := 6.0
## Seconds off the ground before it counts as falling, not a step.
const AIRBORNE_TIME := 0.12
## Landing speeds that make the knees bend, and that need a roll.
const LAND_SPEED := 5.5
const HARD_LAND_SPEED := 10.0
const LAND_SLOW_TIME := 0.25
const HARD_LAND_SLOW_TIME := 0.7
const LAND_SLOW := 0.45
## How fast the view settles after recoil, in radians a second.
const RECOIL_RECOVERY := 0.25
const SHAKE_TIME := 0.3
const SHAKE := 0.06
## Lock-on: aiming with a controller pulls the view onto the nearest
## person inside this angle and distance.
const LOCK_ANGLE := deg_to_rad(16.0)
const LOCK_RANGE := 45.0
const LOCK_TIME := 0.12
## Metres from a ladder's line at which the player can still be on it.
const LADDER_REACH := 2.0
## Landing faster than this hurts: about a nine metre drop.
const SAFE_FALL_SPEED := 13.0
## Health lost for each metre a second over the safe speed.
const FALL_DAMAGE := 8.0
const CROUCH_HEIGHT := 1.1
const EYE_OFFSET := 0.3
const CROUCH_LERP_SPEED := 10.0

## True while the player is crouched. Stealth systems read this.
var is_crouching := false
## True while the player is moving at sprint speed. Stealth systems read this.
var is_sprinting := false
## How easy the player is to notice: crouching halves it, sprinting raises it.
var visibility: float:
	get:
		var stance := 1.0
		if is_crouching:
			stance = 0.5
		elif is_sprinting:
			stance = 1.5
		return stance * Loadout.visibility_multiplier * Upgrades.less(&"low_profile")

## True while the aim button is held with a gun drawn. Aimed shots do not
## stray, and the player turns to face where the camera looks.
var is_aiming: bool:
	get:
		if vehicle != null:
			return Input.is_action_pressed("drive_aim") and combat.can_fire_from_car and not is_stunned
		return Input.is_action_pressed("aim") and combat.is_armed and carried == null and not is_stunned
## The body slung over the player's shoulder, or null.
var carried: Body
## The car the player is driving, or null.
var vehicle: Car
## The ladder within reach, set by the ladder itself.
var ladder: Ladder
var is_climbing := false
## True while pressed up against a wall or a car.
var in_cover := false

## The interactable the player is standing next to, or null.
var focused: Interactable
## How far through holding the interact key the player is, from 0 to 1.
var interact_progress: float:
	get:
		return _hold_time / _required_hold_time() if focused != null else 0.0

var health := MAX_HEALTH
## Full health, with the toughness upgrade counted in.
var max_health: float:
	get:
		return MAX_HEALTH + Upgrades.bonus(&"toughness")
## True with a weapon drawn or a heavy weapon on show. Police answer an
## armed player with gunfire.
var is_armed: bool:
	get:
		return combat.is_armed or Loadout.carrying_heavy

## True while a taser has the player locked up and unable to act.
var is_stunned: bool:
	get:
		return _stun_left > 0.0

var _stun_left := 0.0
## Seconds since the player last moved the view themselves.
var _look_idle := 0.0
## Which way the cover's face points: away from the wall.
var _cover_normal := Vector3.ZERO
var _cover_low := false
var _cover_leave := 0.0
var _air_time := 0.0
var _land_slow_left := 0.0
var _lean := 0.0
var _recoil := 0.0
var _shake_left := 0.0
var _was_aiming := false
var _lock_left := 0.0
var _lock_yaw := 0.0
var _lock_pitch := 0.0
## True once the last thing touched was a controller.
var _on_controller := false
## Seconds after letting go of a ladder before it can be caught again.
var _ladder_ignore := 0.0
var _since_hurt := INF
var _sprint_latched := false
var _hold_time := 0.0
var _interact_latched := false

var _height := STAND_HEIGHT

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var _camera_distance: float = _spring_arm.spring_length
@onready var _camera_fov: float = _camera.fov
@onready var _headroom: RayCast3D = $Headroom
@onready var _interact_area: Area3D = $InteractArea
@onready var combat: PlayerCombat = $Combat
## The animated figure. Combat tells it when to shoot and reload.
var model: CharacterModel
var _steps: AudioStreamPlayer
@onready var _back_weapon: MeshInstance3D = $Visual/BackWeapon
@onready var _hip_weapon: MeshInstance3D = $Visual/HipWeapon


func _ready() -> void:
	# The capsule is resized when crouching, so it must not be shared.
	_collision.shape = _collision.shape.duplicate()
	add_to_group(&"player")
	model = CharacterModel.create(&"player")
	_visual.add_child(model)
	_steps = AudioStreamPlayer.new()
	var steps_stream: AudioStreamOggVorbis = Sfx.stream(&"steps").duplicate()
	steps_stream.loop = true
	_steps.stream = steps_stream
	_steps.volume_db = -8.0
	add_child(_steps)
	health = max_health
	Loadout.changed.connect(_show_loadout)
	_show_loadout()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.5):
		_on_controller = true
	elif event is InputEventKey or event is InputEventMouseButton:
		_on_controller = false


## True when cover stands between the player and `point`. Leaning out to
## aim gives the protection up.
func is_covered_from(point: Vector3) -> bool:
	return in_cover and not is_aiming and (point - global_position).dot(_cover_normal) < 0.0


## Presses up against the nearest wall or car in reach. Returns false if
## there is none.
func take_cover() -> bool:
	var space := get_world_3d().direct_space_state
	var from := global_position + Vector3.UP * 0.6
	var facing := -_visual.global_basis.z
	var best := {}
	var best_distance := COVER_REACH
	for step in 8:
		var direction := facing.rotated(Vector3.UP, step * TAU / 8.0)
		var query := PhysicsRayQueryParameters3D.create(from, from + direction * COVER_REACH, COVER_MASK, [get_rid()])
		var hit := space.intersect_ray(query)
		# Only upright faces count, and what is ahead wins over what is nearer.
		if hit.is_empty() or absf(hit["normal"].y) > 0.3:
			continue
		var distance := from.distance_to(hit["position"]) + (0.0 if step == 0 else 0.3)
		if distance < best_distance:
			best = hit
			best_distance = distance
	if best.is_empty():
		return false
	_cover_normal = (best["normal"] * Vector3(1, 0, 1)).normalized()
	var spot: Vector3 = best["position"] + _cover_normal * COVER_GAP
	global_position = Vector3(spot.x, global_position.y, spot.z)
	# Low cover is anything that does not reach head height.
	var high := global_position + Vector3.UP * COVER_HEAD_HEIGHT
	_cover_low = space.intersect_ray(PhysicsRayQueryParameters3D.create(
		high, high - _cover_normal * (COVER_GAP + 0.4), COVER_MASK, [get_rid()])).is_empty()
	in_cover = true
	_cover_leave = 0.0
	velocity = Vector3.ZERO
	return true


func leave_cover() -> void:
	in_cover = false


## Movement while in cover: sliding along it, and letting go by pulling
## away, jumping or sprinting. Returns the direction to move in.
func _update_cover(direction: Vector3, delta: float) -> Vector3:
	if Input.is_action_just_pressed("cover") and vehicle == null and not is_stunned and carried == null:
		if in_cover:
			leave_cover()
		else:
			take_cover()
	if not in_cover:
		return direction
	_cover_leave = _cover_leave + delta if direction.dot(_cover_normal) > 0.7 else 0.0
	var let_go := (
		_cover_leave > COVER_LEAVE_TIME or is_stunned or carried != null or not is_on_floor()
		or Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("sprint")
		or Input.is_action_just_pressed("sprint_toggle")
	)
	# The cover may have driven off, or run out at a corner.
	var chest := global_position + Vector3.UP * 0.6
	var behind := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		chest, chest - _cover_normal * (COVER_GAP + 0.5), COVER_MASK, [get_rid()]))
	if let_go or behind.is_empty():
		leave_cover()
		return direction
	var along := _cover_normal.cross(Vector3.UP)
	var slide := along * direction.dot(along)
	# Stop at the end of the cover rather than sliding out of it.
	var ahead := chest + slide.normalized() * 0.5
	if not slide.is_zero_approx() and get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(ahead, ahead - _cover_normal * (COVER_GAP + 0.5), COVER_MASK, [get_rid()])
		).is_empty():
		slide = Vector3.ZERO
	return slide


## The way the figure is facing, flat along the ground.
var facing: Vector3:
	get:
		return -_visual.global_basis.z


## Turns the figure to face along `direction` at once.
func face(direction: Vector3) -> void:
	_visual.rotation.y = atan2(-direction.x, -direction.z)


## Throws the view up a little, as a shot does. It settles by itself.
func kick_camera(amount: float) -> void:
	_recoil += amount
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x + amount, min_pitch, max_pitch)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and event is InputEventKey:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not combat.wheel_open:
		var sensitivity := mouse_sensitivity * (AIM_LOOK_SCALE if is_aiming else 1.0)
		_look_idle = 0.0
		_pivot.rotation.y -= event.relative.x * sensitivity
		_spring_arm.rotation.x = clampf(
			_spring_arm.rotation.x - event.relative.y * sensitivity, min_pitch, max_pitch
		)


## The point NPCs look at when checking whether they can see the player.
func get_aim_point() -> Vector3:
	if vehicle != null:
		# A driver is seen through the windows, not through the bodywork.
		return vehicle.global_position + Vector3.UP * 1.7
	return global_position + Vector3.UP * _height * 0.6


## Locks the player in place for `duration` seconds.
func stun(duration: float) -> void:
	_stun_left = maxf(_stun_left, duration)
	_cancel_interaction()


## Being shot. At zero health the player goes down, which costs the same as
## being arrested.
func take_damage(amount: float) -> void:
	health -= amount
	_since_hurt = 0.0
	_shake_left = SHAKE_TIME
	model.flinch()
	if health <= 0.0:
		health = 0.0
		get_tree().call_group(&"police_dispatch", &"bust", true)


## Back on their feet at full health, after being caught or shot down.
func revive() -> void:
	health = max_health
	_stun_left = 0.0
	velocity = Vector3.ZERO


func _physics_process(delta: float) -> void:
	_stun_left = maxf(_stun_left - delta, 0.0)
	_since_hurt += delta
	if _since_hurt >= REGEN_DELAY:
		health = minf(health + REGEN_RATE * delta, max_health)
	_update_stick_look(delta)
	_update_camera(delta)
	if vehicle != null:
		# The car does the moving; the player rides along inside it.
		global_position = vehicle.global_position
		_steps.stop()
		return
	_update_carrying()
	_update_crouch(delta)
	if not is_stunned:
		_update_interaction(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching and not is_stunned and carried == null:
		velocity.y = jump_velocity
		Sfx.play(&"jump", -8.0)
		model.jump()

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if is_stunned:
		input = Vector2.ZERO
	var direction := _pivot.global_basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	direction = direction.limit_length(1.0)
	direction = _update_cover(direction, delta)

	# On a controller, clicking the stick starts a sprint that lasts until
	# the player stops or crouches.
	if Input.is_action_just_pressed("sprint_toggle"):
		_sprint_latched = true
	if direction.is_zero_approx() or is_crouching:
		_sprint_latched = false
	is_sprinting = (
		(Input.is_action_pressed("sprint") or _sprint_latched)
		and not is_aiming and not is_crouching and not direction.is_zero_approx() and carried == null
	)
	if in_cover:
		is_sprinting = false
	var speed := walk_speed
	if in_cover:
		speed = COVER_SPEED
	elif is_crouching:
		speed = crouch_speed
	elif is_sprinting:
		speed = sprint_speed * Upgrades.faster(&"running")
	if carried != null:
		speed *= carry_speed_multiplier
	_land_slow_left = maxf(_land_slow_left - delta, 0.0)
	if _land_slow_left > 0.0:
		speed *= LAND_SLOW

	# Momentum: the runner takes a moment to get going and to stop, and
	# longer to wind up from a jog into a sprint.
	var target := direction * speed
	var ground := Vector2(velocity.x, velocity.z)
	var wanted := Vector2(target.x, target.z)
	var rate := air_acceleration * speed
	if is_on_floor():
		if wanted.length() < ground.length() - 0.1:
			rate = GROUND_BRAKING
		elif ground.length() > walk_speed and is_sprinting:
			rate = SPRINT_ACCELERATION
		else:
			rate = GROUND_ACCELERATION
	ground = ground.move_toward(wanted, rate * delta)
	velocity.x = ground.x
	velocity.z = ground.y

	var turned := 0.0
	if is_aiming:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _pivot.rotation.y, turn_speed * 2.0 * delta)
	elif in_cover:
		# Back to the wall.
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-_cover_normal.x, -_cover_normal.z), turn_speed * delta)
	elif not direction.is_zero_approx():
		var facing := atan2(-direction.x, -direction.z)
		var before := _visual.rotation.y
		_visual.rotation.y = lerp_angle(before, facing, (SPRINT_TURN_SPEED if is_sprinting else turn_speed) * delta)
		turned = angle_difference(before, _visual.rotation.y) / delta
	# Bank into the turn, more the faster the run.
	var pace := Vector2(velocity.x, velocity.z).length() / sprint_speed
	_lean = lerpf(_lean, clampf(turned * LEAN * pace, -MAX_LEAN, MAX_LEAN), minf(LEAN_SPEED * delta, 1.0))
	model.rotation.z = _lean

	is_climbing = _update_climbing(direction, delta)
	var fall_speed := -velocity.y
	var was_on_floor := is_on_floor()
	move_and_slide()
	if is_on_floor() and not was_on_floor and not is_climbing:
		if fall_speed > SAFE_FALL_SPEED:
			take_damage((fall_speed - SAFE_FALL_SPEED) * FALL_DAMAGE)
		if fall_speed > LAND_SPEED and _air_time > AIRBORNE_TIME:
			var hard := fall_speed > HARD_LAND_SPEED
			model.land(hard)
			_land_slow_left = HARD_LAND_SLOW_TIME if hard else LAND_SLOW_TIME
			Sfx.play(&"jump", -4.0 if hard else -10.0)
	_air_time = 0.0 if is_on_floor() or is_climbing else _air_time + delta
	_update_figure(delta)


## Moves the player on a ladder: up when pushing towards the wall, down
## when pulling away, and off with a jump. Returns true while on it.
func _update_climbing(direction: Vector3, delta: float) -> bool:
	_ladder_ignore = maxf(_ladder_ignore - delta, 0.0)
	if ladder == null or carried != null or is_stunned or _ladder_ignore > 0.0:
		return false
	# Moved away in one go, by an arrest or a car: the ladder is out of reach
	# before it has noticed.
	var hold := ladder.line - global_position
	hold.y = 0.0
	if hold.length() > LADDER_REACH:
		ladder = null
		return false
	var climb := direction.dot(ladder.into_wall)
	# Standing at the foot or on the ledge at the top is ordinary walking.
	if is_on_floor() and (climb <= 0.1 or global_position.y > ladder.top - 0.5):
		return false
	if Input.is_action_just_pressed("jump"):
		_ladder_ignore = 0.5
		velocity = -ladder.into_wall * 3.0
		return false
	velocity.y = climb * CLIMB_SPEED
	if global_position.y >= ladder.top + 0.05 and climb > 0.0:
		# Over the top: step onto the ledge.
		velocity = ladder.into_wall * walk_speed
	else:
		velocity.x = hold.x * 8.0
		velocity.z = hold.z * 8.0
	var into := ladder.into_wall
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-into.x, -into.z), turn_speed * delta)
	return true


## Keeps the animation and the footsteps in step with how the player moves.
func _update_figure(delta: float) -> void:
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	model.hold_gun(combat.is_armed and carried == null, combat.drawn)
	model.move(ground_speed if is_on_floor() else 0.0, delta, combat.is_armed and carried == null, is_crouching,
		_air_time > AIRBORNE_TIME, is_aiming, is_climbing or (_hold_time > 0.0 and focused != null))
	# Creeping along crouched makes no sound.
	var stepping := is_on_floor() and ground_speed > 1.0 and not is_crouching
	if stepping and not _steps.playing:
		_steps.play()
	elif not stepping and _steps.playing:
		_steps.stop()
	_steps.pitch_scale = 1.4 if is_sprinting else 1.0


## Gets behind the wheel. The car reads the controls from here on.
func enter_vehicle(car: Car) -> void:
	drop_carried()
	_cancel_interaction()
	focused = null
	vehicle = car
	velocity = Vector3.ZERO
	is_sprinting = false
	_collision.disabled = true
	_visual.visible = false
	_spring_arm.add_excluded_object(car.get_rid())
	_look_idle = CHASE_DELAY  # Settle behind the car as soon as it moves.


## Swings the camera round with the car as it turns.
func turn_camera(yaw: float) -> void:
	_pivot.rotation.y += yaw


## Steps out beside the car. Does nothing on foot.
func leave_vehicle() -> void:
	if vehicle == null:
		return
	var car := vehicle
	vehicle = null
	car.driver = null
	global_position = car.exit_point()
	_collision.disabled = false
	_visual.visible = true
	_spring_arm.remove_excluded_object(car.get_rid())
	# The key that got the player out must not start getting back in.
	_interact_latched = true


## Slings a body over the player's shoulder.
func pick_up(body: Body) -> void:
	if carried != null:
		return
	carried = body
	body.set_carried(true)
	body.reparent(_visual, false)
	body.position = Vector3(0.0, 1.15, 0.25)
	body.rotation = Vector3.ZERO


## Puts the carried body down in front of the player.
func drop_carried() -> void:
	if carried == null:
		return
	var body := carried
	carried = null
	Heat.end_crime()
	body.reparent(get_parent(), false)
	body.global_position = global_position - _visual.global_basis.z * 0.9
	body.rotation = Vector3.ZERO
	body.set_carried(false)


## Removes the carried body from the world, as when it is handed over or
## hidden. Returns it so the caller can read what it was.
func take_carried() -> Body:
	var body := carried
	carried = null
	if body != null:
		Heat.end_crime()
		body.queue_free()
	return body


func _update_carrying() -> void:
	if carried == null:
		return
	if Input.is_action_just_pressed("drop") or is_stunned:
		drop_carried()
	elif Heat.active_crime == &"":
		# Anyone who sees a body being carried knows what they are looking at.
		Heat.resume_crime(carried.carry_crime, carried.carry_crime_id)


## Eases the camera between the walking, aiming and driving views.
func _update_camera(delta: float) -> void:
	var distance := _camera_distance
	var offset := SHOULDER_OFFSET
	var fov := _camera_fov
	_look_idle += delta
	if vehicle != null:
		distance *= DRIVING_CAMERA_DISTANCE
		offset = 0.0
		if not is_aiming and _look_idle > CHASE_DELAY and absf(vehicle.speed) > CHASE_MIN_SPEED:
			var settle_weight := minf(CHASE_SPEED * delta, 1.0)
			_pivot.rotation.y = lerp_angle(_pivot.rotation.y, vehicle.global_rotation.y, settle_weight)
			_spring_arm.rotation.x = lerpf(_spring_arm.rotation.x, CHASE_PITCH, settle_weight)
		if is_aiming:
			distance *= DRIVING_AIM_DISTANCE
			fov = AIM_FOV
		else:
			# The view widens with speed.
			fov += DRIVING_SPEED_FOV * clampf(absf(vehicle.speed) / Car.HIGHWAY_SPEED, 0.0, 1.0)
	elif is_aiming:
		distance = AIM_DISTANCE
		offset = AIM_SHOULDER_OFFSET
		fov = AIM_FOV
	elif is_sprinting:
		fov += SPRINT_FOV
	_update_lock_on(delta)
	# Recoil settles back to where the player was looking.
	var settle := minf(_recoil, RECOIL_RECOVERY * delta)
	_recoil -= settle
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x - settle, min_pitch, max_pitch)
	# Being hurt rattles the view.
	_shake_left = maxf(_shake_left - delta, 0.0)
	_camera.v_offset = randf_range(-1.0, 1.0) * SHAKE * _shake_left / SHAKE_TIME
	# Next to a wall on the right, tuck the camera in so it stays indoors.
	if offset > 0.0:
		var from := _pivot.global_position
		var side := _pivot.global_basis.x
		var query := PhysicsRayQueryParameters3D.create(from, from + side * (offset + CAMERA_WALL_GAP), 1)
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		if not hit.is_empty():
			offset = maxf(from.distance_to(hit["position"]) - CAMERA_WALL_GAP, 0.0)
	var weight := minf(CAMERA_LERP_SPEED * delta, 1.0)
	_spring_arm.spring_length = lerpf(_spring_arm.spring_length, distance, weight)
	_camera.h_offset = lerpf(_camera.h_offset, offset, weight)
	_camera.fov = lerpf(_camera.fov, fov, weight)


## Starting to aim with a controller swings the view onto the nearest
## person near the middle of the screen, as long as they can be seen.
func _update_lock_on(delta: float) -> void:
	var aiming := is_aiming
	if aiming and not _was_aiming and _on_controller:
		var from := _camera.global_position
		var forward := -_camera.global_basis.z
		var best: Node3D
		var best_angle := LOCK_ANGLE
		for target: Node3D in get_tree().get_nodes_in_group(&"witnesses"):
			var to: Vector3 = target.global_position + Vector3.UP * REACH_HEIGHT - from
			if to.length() > LOCK_RANGE or forward.angle_to(to) >= best_angle:
				continue
			var query := PhysicsRayQueryParameters3D.create(from, from + to, 1)
			if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
				best = target
				best_angle = forward.angle_to(to)
		if best != null:
			var to: Vector3 = best.global_position + Vector3.UP * REACH_HEIGHT - from
			_lock_yaw = atan2(-to.x, -to.z)
			_lock_pitch = clampf(asin(to.normalized().y), min_pitch, max_pitch)
			_lock_left = LOCK_TIME
	_was_aiming = aiming
	if _lock_left > 0.0:
		var weight := minf(delta / _lock_left, 1.0)
		_pivot.rotation.y = lerp_angle(_pivot.rotation.y, _lock_yaw, weight)
		_spring_arm.rotation.x = lerp_angle(_spring_arm.rotation.x, _lock_pitch, weight)
		_lock_left -= delta


func _update_stick_look(delta: float) -> void:
	if combat.wheel_open:
		return  # The stick is picking a weapon.
	var look := Input.get_vector("look_left", "look_right", "look_up", "look_down")
	if look.length() > 0.1:
		_look_idle = 0.0
	if is_aiming:
		look *= AIM_LOOK_SCALE
	_pivot.rotation.y -= look.x * stick_look_speed * delta
	_spring_arm.rotation.x = clampf(
		_spring_arm.rotation.x - look.y * stick_look_speed * 0.7 * delta, min_pitch, max_pitch
	)


func _update_crouch(delta: float) -> void:
	# Behind low cover the player keeps their head down until they aim.
	var wants_crouch := Input.is_action_pressed("crouch") or (in_cover and _cover_low and not is_aiming)
	if wants_crouch and is_on_floor():
		is_crouching = true
	elif not wants_crouch and is_crouching and not _headroom.is_colliding():
		# Only stand up when there is room overhead.
		is_crouching = false

	var target_height := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	_height = move_toward(_height, target_height, CROUCH_LERP_SPEED * delta)

	var capsule := _collision.shape as CapsuleShape3D
	capsule.height = _height
	_collision.position.y = _height / 2.0
	_pivot.position.y = _height - EYE_OFFSET


func _update_interaction(delta: float) -> void:
	var nearest: Interactable = null
	var nearest_distance := INF
	for area in _interact_area.get_overlapping_areas():
		var candidate := area as Interactable
		if candidate == null or not candidate.is_usable(self) or not _can_reach(candidate):
			continue
		var distance := global_position.distance_squared_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = candidate
	if nearest != focused:
		_cancel_interaction()
		focused = nearest

	var holding := Input.is_action_pressed("interact")
	if not holding:
		# The key must be released before the next interaction can start.
		_interact_latched = false
	if focused == null or not holding or _interact_latched:
		_cancel_interaction()
		return

	if _hold_time == 0.0:
		focused.begin()
	_hold_time += delta
	if _hold_time >= _required_hold_time():
		_hold_time = 0.0
		_interact_latched = true
		focused.complete(self)


## False when a wall stands between the player and the thing, so nothing can
## be used from the far side of one. Whatever the thing itself sits on or in
## does not count.
func _can_reach(target: Interactable) -> bool:
	var from := global_position + Vector3.UP * minf(_height * 0.9, REACH_HEIGHT)
	var to := target.global_position
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var collider: Node = hit["collider"]
	return collider.is_ancestor_of(target) or (hit["position"] as Vector3).distance_to(to) <= REACH_SLACK


## Tools shorten the jobs they are made for.
func _required_hold_time() -> float:
	return focused.hold_time * Loadout.time_multiplier(focused.tool_tag) * Upgrades.less(&"quick_hands")


func _show_loadout() -> void:
	model.tint(CharacterModel.outfit(Loadout.ITEMS[Loadout.costume]["color"]))
	_back_weapon.visible = Loadout.heavy_back != &""
	_hip_weapon.visible = Loadout.heavy_hip != &""


func _cancel_interaction() -> void:
	if _hold_time > 0.0 and focused != null:
		focused.cancel()
	_hold_time = 0.0
