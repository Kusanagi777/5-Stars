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
## The most the view is thrown about by a hard knock: metres to the side
## and up, and radians of roll.
const RATTLE := 0.22
const RATTLE_ROLL := 0.035
const FOV_PUNCH_FADE := 14.0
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
## Crouching out of a sprint slides along the ground, slowing all the way.
const SLIDE_TIME := 0.7
const SLIDE_BRAKING := 6.0
## Climbing whatever is in the way. Things between these heights can be
## climbed: lower is a step, and the taller limit needs a jump at it.
const CLIMB_MIN := 0.45
const CLIMB_WALKING := 1.7
const CLIMB_JUMPING := 2.5
## How near the thing must be, and what counts as climbable: walls, crates
## and furniture, and cars.
const CLIMB_REACH := 0.9
const CLIMB_MASK := 1 | 16
## Seconds of pushing into a barrier before the player climbs it.
const CLIMB_PUSH_TIME := 1.0
## A barrier no taller and no deeper than this is vaulted at a run.
const VAULT_HEIGHT := 1.25
const VAULT_DEPTH := 1.3
const VAULT_TIME := 0.45
## Seconds a climb takes: a base, and more for each metre of height.
const CLIMB_TIME := 0.35
## The last part of a climb is getting a leg up and over.
const STEP_UP_TIME := 0.7
const CLIMB_TIME_PER_METRE := 0.3
const EYE_OFFSET := 0.3
## Where a body lies in the arms.
const CARRY_OFFSET := Vector3(0.0, 1.08, -0.38)
const CARRY_ROTATION := Vector3(0.0, PI / 2, 0.0)
## Seconds to open something a charge has already blown.
const BLOWN_TIME := 0.4
## A heavy weapon hangs by its middle, which is above its grip, and close
## in at the hip.
const HOLSTER_DOWN := -0.22
const HOLSTER_IN := 0.12
## Climbing gloves: how high a jump can catch, and how fast ladders and
## pipes go by.
const CLIMB_GLOVED := 3.3
const LADDER_GLOVED := 1.5
## Seconds it takes to step across from a fire escape's ladder to a landing.
const LANDING_STEP := 0.5
## The parachute: how fast it sinks and glides, how hard it brakes a fall,
## and the room there must be underneath to open it.
const GLIDE_SINK := 2.6
const GLIDE_SPEED := 9.0
const GLIDE_BRAKING := 45.0
const GLIDE_STEERING := 9.0
const GLIDE_ROOM := 3.0
const COLOR_CANOPY := Color(0.85, 0.3, 0.12)
## Seconds on the ground, or in a car, before it can be opened again.
const REPACK_TIME := 4.0
## Running shoes: how much harder a sprinting jump pushes off, how much
## faster a landing can be before it hurts, and how much sooner the player
## is back up to speed.
const SHOES_JUMP := 1.2
const SHOES_LANDING := 2.5
const SHOES_RECOVERY := 0.5
## Seconds between the noises a loud tool makes.
const WORK_NOISE_EVERY := 1.0
## A shot of adrenaline: how much faster, and for how long.
const ADRENALINE_PACE := 1.25
const ADRENALINE_TIME := 10.0
## The camera comes in close behind a scope.
const SCOPE_DISTANCE := 0.5
const SCOPE_OFFSET := 0.45
## Ducking down in a parked car: how slow it must be going, and from how
## near someone still sees the player through the window. Police who are
## looking for that very car come and look from further off.
const DUCK_SPEED := 1.0
const DUCK_SEEN_FROM := 4.0
const DUCK_SEEN_FROM_KNOWN := 10.0
## Giving up: seconds of holding the button, and how long the player keeps
## their hands up with no police in sight.
const SURRENDER_HOLD := 1.0
const SURRENDER_ALONE := 5.0
## From this many stars the police no longer take prisoners.
const NO_SURRENDER_STARS := 5
const CROUCH_LERP_SPEED := 10.0

## True while the player is crouched. Stealth systems read this.
var is_crouching := false
## True while the player is moving at sprint speed. Stealth systems read this.
var is_sprinting := false
## True while sliding out of a sprint. The player is crouched meanwhile.
var is_sliding: bool:
	get:
		return _slide_left > 0.0
var _slide_left := 0.0
## How easy the player is to notice: crouching halves it, sprinting raises it.
var visibility: float:
	get:
		var stance := 1.0
		if is_sliding:
			stance = 1.0
		elif is_crouching:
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
## True while looking down a scope.
var is_scoped: bool:
	get:
		return vehicle == null and (sneak.is_spying or is_aiming and combat.zoom > 0.0)
## True while hanging from the parachute.
var is_gliding := false
## True when the parachute can be opened. Once it has been, it has to be
## packed again on the ground.
var is_chute_packed := true
var _repacked := 0.0
var _work_noise_wait := 0.0
## Seconds of adrenaline left.
var adrenaline_left := 0.0
## The body slung over the player's shoulder, or null.
var carried: Body
## The car the player is driving, or null.
var vehicle: Car
## The ladder within reach, set by the ladder itself.
var ladder: Ladder
var is_climbing := false
## True while pressed up against a wall or a car.
var in_cover := false

## The car the player drove last, kept in the world for them so that it can
## be brought to them. May have been freed: check before use.
var last_car: Car
## True while the player is down behind the wheel of a parked car.
var is_ducking := false
## True if the police lost sight of the player before they ducked, and so
## do not know that they are in there.
var is_hidden := false
## How near someone has to be to see the player at all.
var hidden_range: float:
	get:
		if is_riding:
			return 0.0
		if not is_hidden:
			return INF
		return DUCK_SEEN_FROM_KNOWN if Heat.fits_car else DUCK_SEEN_FROM
## True while the player stands with their hands up, waiting for the cuffs.
var is_surrendering := false
## How far through holding the button to give up the player is, from 0 to 1.
var surrender_progress: float:
	get:
		return _surrender_hold / SURRENDER_HOLD
## True while a taxi is taking the player somewhere.
var is_riding := false

## The interactable the player is standing next to, or null.
var focused: Interactable
## How far through holding the interact key the player is, from 0 to 1.
var interact_progress: float:
	get:
		if talk.is_busy:
			return talk.progress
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
var _fov_punch := 0.0
var _fov_punched := 0.0
var _rattle := Vector2.ZERO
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
## True while the player is hauling themselves onto or over something.
var is_mantling: bool:
	get:
		return _mantle_time > 0.0
var _mantle_time := 0.0
var _mantle_left := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_peak := 0.0
var _mantle_exit := Vector3.ZERO
var _mantle_stepped := false
var _push_time := 0.0
var _surrender_hold := 0.0
var _surrender_alone := 0.0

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
## Dealing with whoever the player is facing.
var talk: PlayerTalk
## Throwing, laying down and taking what is carried by number.
var gadgets: PlayerGadgets
## The binoculars and the noise the player makes.
var sneak: PlayerSneak
var _canopy: Node3D
## The animated figure. Combat tells it when to shoot and reload.
var model: CharacterModel
var _steps: AudioStreamPlayer
@onready var _back_weapon: MeshInstance3D = $Visual/BackWeapon
@onready var _hip_weapon: MeshInstance3D = $Visual/HipWeapon


func _ready() -> void:
	# The capsule is resized when crouching, so it must not be shared.
	_collision.shape = _collision.shape.duplicate()
	add_to_group(&"player")
	talk = PlayerTalk.new()
	talk.name = "Talk"
	add_child(talk)
	gadgets = PlayerGadgets.new()
	gadgets.name = "Gadgets"
	add_child(gadgets)
	sneak = PlayerSneak.new()
	sneak.name = "Sneak"
	add_child(sneak)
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


func is_on_controller() -> bool:
	return _on_controller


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


## Throws the view wider for an instant, as a shot does.
func punch_fov(degrees: float) -> void:
	_fov_punch = maxf(_fov_punch, degrees)


## Throws the view up a little, as a shot does. It settles by itself.
func kick_camera(amount: float) -> void:
	_recoil += amount
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x + amount, min_pitch, max_pitch)


func _unhandled_input(event: InputEvent) -> void:
	# The controller's button for this also puts down whatever is carried.
	if event.is_action_pressed("mask") and carried == null and not is_stunned and not is_surrendering:
		if Loadout.toggle_mask():
			model.reach()
			Sfx.play(&"draw", -12.0)
	if event.is_action_pressed("ui_cancel") and event is InputEventKey:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and not combat.wheel_open:
		var sensitivity := mouse_sensitivity * _look_scale()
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
	talk.cancel()
	_cancel_interaction()


## Being shot. At zero health the player goes down, which costs the same as
## being arrested. What is worn takes its share first, except of harm that
## gets `past_armour`, such as a fall.
func take_damage(amount: float, past_armour := false) -> void:
	health -= amount if past_armour else Loadout.absorb(amount)
	_since_hurt = 0.0
	_shake_left = SHAKE_TIME
	Juice.shake(clampf(amount / 40.0, 0.2, 0.6))
	model.flinch()
	if health <= 0.0:
		health = 0.0
		get_tree().call_group(&"police_dispatch", &"bust", true)


## Back on their feet at full health, after being caught or shot down.
func revive() -> void:
	_mantle_time = 0.0
	_stop_surrendering()
	combat.end_focus()
	health = max_health
	_stun_left = 0.0
	velocity = Vector3.ZERO
	adrenaline_left = 0.0
	_fold_parachute()
	is_chute_packed = true


## Runs faster for a while.
func take_adrenaline() -> void:
	adrenaline_left = ADRENALINE_TIME


func _physics_process(delta: float) -> void:
	_stun_left = maxf(_stun_left - delta, 0.0)
	_since_hurt += delta
	adrenaline_left = maxf(adrenaline_left - delta, 0.0)
	if _since_hurt >= REGEN_DELAY:
		health = minf(health + REGEN_RATE * delta, max_health)
	_update_packing(delta)
	_update_stick_look(delta)
	_update_camera(delta)
	if is_riding:
		# Out of the world until the taxi gets there.
		_steps.stop()
		return
	if vehicle != null:
		_update_ducking()
		# The car does the moving; the player rides along inside it.
		global_position = vehicle.global_position
		_steps.stop()
		return
	_update_carrying()
	if is_mantling:
		_update_mantle(delta)
		return
	if _update_surrender(delta):
		return
	_update_crouch(delta)
	if not is_stunned:
		if talk.update(delta):
			_cancel_interaction()
			focused = null
			# The press that dealt with someone must not use what is by them.
			_interact_latched = true
		else:
			_update_interaction(delta)

	_update_parachute()
	if is_gliding:
		velocity.y = move_toward(velocity.y, -GLIDE_SINK, GLIDE_BRAKING * delta)
	elif not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching and not is_stunned and carried == null:
		# A jump beside something climbable is a climb onto it.
		if _try_climb(facing, _jump_reach(), false):
			return
		if Loadout.is_laden and not _find_ledge(facing, CLIMB_JUMPING).is_empty():
			_say_laden()
		velocity.y = jump_velocity * (SHOES_JUMP if is_sprinting and Loadout.owns(&"running_shoes") else 1.0)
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
	elif sneak.is_spying:
		speed = crouch_speed
	elif is_crouching:
		speed = crouch_speed
	elif is_sprinting:
		speed = sprint_speed * Upgrades.faster(&"running") * Loadout.pace
	if adrenaline_left > 0.0:
		speed *= ADRENALINE_PACE
	speed *= combat.heft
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
	_slide_left = maxf(_slide_left - delta, 0.0)
	if not is_on_floor() or is_aiming or is_stunned:
		_slide_left = 0.0
	if is_sliding:
		# Along the way they were going, whatever the stick says.
		wanted = ground.limit_length(crouch_speed)
		rate = SLIDE_BRAKING
	if is_gliding:
		# It always sails forward some, and goes where the stick says.
		var along := direction if not direction.is_zero_approx() else facing * 0.6
		wanted = Vector2(along.x, along.z) * GLIDE_SPEED
		rate = GLIDE_STEERING
	ground = ground.move_toward(wanted, rate * delta)
	velocity.x = ground.x
	velocity.z = ground.y

	var turned := 0.0
	if is_aiming:
		_visual.rotation.y = lerp_angle(_visual.rotation.y, _pivot.rotation.y, turn_speed * 2.0 * delta)
	elif in_cover:
		# Back to the wall.
		_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-_cover_normal.x, -_cover_normal.z), turn_speed * delta)
	elif not direction.is_zero_approx() and not is_sliding:
		var facing := atan2(-direction.x, -direction.z)
		var before := _visual.rotation.y
		_visual.rotation.y = lerp_angle(before, facing, (SPRINT_TURN_SPEED if is_sprinting else turn_speed) * delta)
		turned = angle_difference(before, _visual.rotation.y) / delta
	# Bank into the turn, more the faster the run.
	var pace := Vector2(velocity.x, velocity.z).length() / sprint_speed
	_lean = lerpf(_lean, clampf(turned * LEAN * pace, -MAX_LEAN, MAX_LEAN), minf(LEAN_SPEED * delta, 1.0))
	model.rotation.z = _lean

	is_climbing = _update_climbing(direction, delta)
	if not is_climbing and _update_contextual_climb(direction, delta):
		return
	var fall_speed := -velocity.y
	var was_on_floor := is_on_floor()
	move_and_slide()
	if is_on_floor() and not was_on_floor and not is_climbing:
		var shod := Loadout.owns(&"running_shoes")
		var safe_speed := SAFE_FALL_SPEED + (SHOES_LANDING if shod else 0.0)
		if fall_speed > safe_speed:
			take_damage((fall_speed - safe_speed) * FALL_DAMAGE, true)
		if fall_speed > LAND_SPEED and _air_time > AIRBORNE_TIME:
			var hard := fall_speed > HARD_LAND_SPEED
			model.land(hard)
			if hard:
				Juice.puff(global_position + Vector3.UP * 0.1, Juice.COLOR_DUST, 8)
				Juice.shake(0.3)
			_land_slow_left = (HARD_LAND_SLOW_TIME if hard else LAND_SLOW_TIME) * (SHOES_RECOVERY if shod else 1.0)
			Sfx.play(&"jump", -4.0 if hard else -10.0)
	_air_time = 0.0 if is_on_floor() or is_climbing else _air_time + delta
	_update_figure(delta)


## Down behind the wheel for as long as crouch is held, with the car
## stopped. It only hides someone the police have already lost, and stops
## hiding them the moment an officer comes close enough to look in.
func _update_ducking() -> void:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	var seen := dispatch != null and dispatch.player_spotted
	var ducks := Input.is_action_pressed("crouch") and absf(vehicle.speed) < DUCK_SPEED and not is_aiming
	if ducks and not is_ducking:
		is_hidden = not seen
	elif not ducks or seen:
		is_hidden = false
	is_ducking = ducks


## Holding the cover button in front of the police with empty hands puts
## the player's hands up. They stop shooting and come to make the arrest,
## which costs less than being run down. Jumping or sprinting before the
## cuffs are on breaks away. Returns true while the player is giving up.
func _update_surrender(delta: float) -> bool:
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	var seen := dispatch != null and dispatch.player_spotted
	if not is_surrendering:
		var can := (
			seen and Heat.stars >= 2 and Heat.stars < NO_SURRENDER_STARS and is_on_floor()
			and not combat.is_armed and carried == null and not is_stunned
		)
		_surrender_hold = _surrender_hold + delta if can and Input.is_action_pressed("cover") else 0.0
		if _surrender_hold < SURRENDER_HOLD:
			return false
		is_surrendering = true
		_surrender_alone = 0.0
		talk.cancel()
		leave_cover()
		_cancel_interaction()
		focused = null
		combat.end_focus()
		_sprint_latched = false
		is_sprinting = false
		is_crouching = false
	_surrender_hold = 0.0
	if (
		Input.is_action_just_pressed("jump") or Input.is_action_just_pressed("sprint")
		or Input.is_action_just_pressed("sprint_toggle")
	):
		_stop_surrendering()
		Heat.report_crime(&"resisting", Heat.new_crime_id(), global_position)
		return false
	_surrender_alone = 0.0 if seen else _surrender_alone + delta
	if Heat.stars < 2 or _surrender_alone > SURRENDER_ALONE:
		_stop_surrendering()
		return false
	var ground := Vector2(velocity.x, velocity.z).move_toward(Vector2.ZERO, GROUND_BRAKING * delta)
	velocity = Vector3(ground.x, velocity.y + get_gravity().y * delta, ground.y)
	move_and_slide()
	model.hold_gun(false)
	model.move(0.0, delta, false, false, false, false, false, true)
	_steps.stop()
	return true


func _stop_surrendering() -> void:
	is_surrendering = false
	_surrender_hold = 0.0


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
	if climb > 0.0 and Loadout.is_laden:
		# Down is all that can be managed under that much weight.
		climb = 0.0
		if is_on_floor():
			_say_laden()
			return false
	var gloved := Loadout.owns(&"climbing_gloves")
	# Gloves hold a bare pipe as well as a ladder.
	velocity.y = climb * CLIMB_SPEED * (LADDER_GLOVED if gloved else ladder.pace)
	var across := direction.dot(ladder.global_basis.x)
	if across > 0.7 and ladder.is_at_landing(global_position.y):
		_ladder_ignore = LANDING_STEP
		velocity = ladder.global_basis.x * walk_speed + Vector3.UP * 1.5
		return false
	if global_position.y >= ladder.top + 0.05 and climb > 0.0:
		# Over the top: step onto the ledge.
		velocity = ladder.into_wall * walk_speed
	else:
		velocity.x = hold.x * 8.0
		velocity.z = hold.z * 8.0
	var into := ladder.into_wall
	_visual.rotation.y = lerp_angle(_visual.rotation.y, atan2(-into.x, -into.z), turn_speed * delta)
	return true


func _say_laden() -> void:
	get_tree().call_group(&"hud", &"say", "Your bag is too heavy to climb with")


## How high a jump can catch hold of something. Weighed down with loot,
## only what could be vaulted.
func _jump_reach() -> float:
	if Loadout.is_laden:
		return VAULT_HEIGHT
	return CLIMB_GLOVED if Loadout.owns(&"climbing_gloves") else CLIMB_JUMPING


## Jump in mid air opens the parachute, and again lets go of it.
func _update_parachute() -> void:
	if is_gliding:
		if is_on_floor() or is_climbing or is_stunned or global_position.y < Terrain.WATER_LEVEL or Input.is_action_just_pressed("jump"):
			_fold_parachute()
		return
	if (
		not Input.is_action_just_pressed("jump") or is_on_floor() or is_climbing or is_stunned or carried != null
		or _air_time < AIRBORNE_TIME or not Loadout.owns(&"parachute")
	):
		return
	var under := PhysicsRayQueryParameters3D.create(global_position, global_position + Vector3.DOWN * GLIDE_ROOM, 1, [get_rid()])
	if not get_world_3d().direct_space_state.intersect_ray(under).is_empty():
		return
	if not is_chute_packed:
		get_tree().call_group(&"hud", &"say", "The parachute is not packed")
		return
	is_gliding = true
	is_chute_packed = false
	_repacked = 0.0
	if _canopy == null:
		_canopy = _make_canopy()
		_visual.add_child(_canopy)
	_canopy.visible = true
	_canopy.create_tween().tween_property(_canopy, "scale", Vector3.ONE, 0.25).from(Vector3(0.2, 0.4, 0.2))
	Sfx.play(&"hiss", -8.0, 0.6)


func _fold_parachute() -> void:
	is_gliding = false
	if _canopy != null:
		_canopy.visible = false


## Packs the parachute again once the player is down.
func _update_packing(delta: float) -> void:
	if is_chute_packed or is_gliding or (vehicle == null and not is_on_floor()):
		return
	_repacked += delta
	if _repacked >= REPACK_TIME:
		is_chute_packed = true
		Sfx.play(&"draw", -10.0, 0.7)


## A wing of seven panels bent over the player's head, and its lines.
static func _make_canopy() -> Node3D:
	const PANELS := 7
	const ARC := 1.9
	const HIGH := 4.6
	const WIDE := 3.4
	var canopy := Node3D.new()
	for index in PANELS:
		var turn := (float(index) / (PANELS - 1) - 0.5) * ARC
		var at := Vector3(sin(turn) * WIDE, HIGH - WIDE * 0.5 + cos(turn) * WIDE * 0.5, 0)
		var color := COLOR_CANOPY if index % 2 == 0 else Color(0.92, 0.9, 0.85)
		var panel := Greybox.box(canopy, "Panel", at, Vector3(WIDE * ARC / PANELS * 1.02, 0.12, 1.9), color, false)
		panel.rotation.z = -turn * 0.62
		if index % 2 == 0:
			var hand := Vector3(signf(turn) * 0.22, 1.5, 0)
			var line := Greybox.box(canopy, "Line", (at + hand) / 2.0, Vector3(0.015, at.distance_to(hand), 0.015), Color(0.2, 0.2, 0.2), false)
			line.quaternion = Quaternion(Vector3.UP, (at - hand).normalized())
	return canopy


## Climbing by context. Jumping into something catches its top; running
## at a low barrier vaults it; pushing into anything climbable for a
## second climbs it, over to the far side if it is thin. Returns true if a
## climb has begun.
func _update_contextual_climb(direction: Vector3, delta: float) -> bool:
	if carried != null or is_stunned or in_cover or is_crouching or is_aiming:
		_push_time = 0.0
		return false
	var pushing := not direction.is_zero_approx()
	var toward := direction.normalized() if pushing else facing
	if not is_on_floor():
		# In the air and rising or just past the top: grab what is in front.
		_push_time = 0.0
		return velocity.y > -3.0 and _air_time < 0.7 and _try_climb(toward, _jump_reach(), false)
	if not pushing:
		_push_time = 0.0
		return false
	var ledge := _find_ledge(toward, minf(CLIMB_WALKING, _jump_reach()))
	if ledge.is_empty():
		_push_time = 0.0
		return false
	if is_sprinting and ledge.has("far") and ledge.height <= VAULT_HEIGHT:
		_start_mantle(ledge.far, ledge.top + 0.3, VAULT_TIME, toward * Vector2(velocity.x, velocity.z).length())
		return true
	_push_time += delta
	if _push_time < CLIMB_PUSH_TIME:
		return false
	return _try_climb(toward, minf(CLIMB_WALKING, _jump_reach()), true)


## Starts a climb onto whatever is in front, if anything is. With `over`,
## a thin barrier is crossed to the ground beyond it.
func _try_climb(toward: Vector3, limit: float, over: bool) -> bool:
	if carried != null or in_cover:
		return false
	var ledge := _find_ledge(toward, limit)
	if ledge.is_empty():
		return false
	var time: float = CLIMB_TIME + ledge.height * CLIMB_TIME_PER_METRE
	if over and ledge.has("far"):
		_start_mantle(ledge.far, ledge.top + 0.25, time + 0.2, Vector3.ZERO)
	else:
		_start_mantle(ledge.on, ledge.top + 0.05, time, Vector3.ZERO)
	return true


## Looks for something climbable just ahead. Returns nothing, or its
## `height` above the player's feet, the height of its `top`, the spot
## `on` top to stand at and, if it is a thin barrier with ground beyond,
## the spot on the `far` side.
func _find_ledge(toward: Vector3, limit: float) -> Dictionary:
	var space := get_world_3d().direct_space_state
	var feet := global_position
	var front := {}
	for height: float in [0.3, 0.8, 1.3]:
		var from := feet + Vector3.UP * height
		var query := PhysicsRayQueryParameters3D.create(from, from + toward * CLIMB_REACH, CLIMB_MASK, [get_rid()])
		var hit := space.intersect_ray(query)
		if not hit.is_empty() and absf((hit["normal"] as Vector3).y) < 0.3 and toward.dot(hit["normal"]) < -0.6:
			front = hit
			break
	if front.is_empty():
		return {}
	var face: Vector3 = front["position"]
	var into := -(front["normal"] as Vector3)
	into.y = 0.0
	into = into.normalized()
	# Down onto it from above, a little way in from its face.
	var over := Vector3(face.x, feet.y + limit + 0.1, face.z) + into * 0.12
	var down := PhysicsRayQueryParameters3D.create(over, Vector3(over.x, feet.y + 0.1, over.z), CLIMB_MASK, [get_rid()])
	var top := space.intersect_ray(down)
	if top.is_empty() or (top["normal"] as Vector3).y < 0.7:
		return {}
	var top_y: float = (top["position"] as Vector3).y
	var height := top_y - feet.y
	# Starting inside it means the thing is taller than can be reached.
	if height < CLIMB_MIN or height > limit or top_y > over.y - 0.05:
		return {}
	var on: Vector3 = top["position"]
	# Room to stand on it, and nothing over the edge on the way up.
	var head := PhysicsRayQueryParameters3D.create(on + Vector3.UP * 0.1, on + Vector3.UP * STAND_HEIGHT, CLIMB_MASK, [get_rid()])
	var lift := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 1.5, Vector3(feet.x, top_y + STAND_HEIGHT, feet.z), CLIMB_MASK, [get_rid()])
	if not space.intersect_ray(head).is_empty() or not space.intersect_ray(lift).is_empty():
		return {}
	var ledge := {"height": height, "top": top_y, "on": on}
	# Thin enough to go over? Look for lower ground just past it.
	var past := Vector3(face.x, top_y + 0.5, face.z) + into * (VAULT_DEPTH + 0.5)
	var across := PhysicsRayQueryParameters3D.create(Vector3(face.x, top_y + 0.5, face.z) - into * 0.2, past, CLIMB_MASK, [get_rid()])
	if space.intersect_ray(across).is_empty():
		var drop := PhysicsRayQueryParameters3D.create(past, past + Vector3.DOWN * (height + 2.0), CLIMB_MASK, [get_rid()])
		var ground := space.intersect_ray(drop)
		if not ground.is_empty() and (ground["position"] as Vector3).y < top_y - CLIMB_MIN * 0.8 and (ground["normal"] as Vector3).y > 0.7:
			ledge["far"] = ground["position"]
	if not ledge.has("far"):
		# Deep enough to stand on: a good step in from the edge.
		ledge["on"] = on + into * 0.3
	return ledge


func _start_mantle(to: Vector3, peak: float, time: float, exit: Vector3) -> void:
	_mantle_from = global_position
	_mantle_to = to + Vector3.UP * 0.02
	_mantle_peak = maxf(peak, maxf(_mantle_from.y, _mantle_to.y))
	_mantle_time = time
	_mantle_left = time
	_mantle_exit = exit
	_mantle_stepped = false
	_push_time = 0.0
	_sprint_latched = _sprint_latched and exit != Vector3.ZERO
	velocity = Vector3.ZERO
	var along := to - global_position
	if Vector2(along.x, along.z).length() > 0.05:
		_visual.rotation.y = atan2(-along.x, -along.z)
	Sfx.play(&"jump", -8.0)


## Carries the player along the climb: up to its high point first, then
## across and down onto the landing spot.
func _update_mantle(delta: float) -> void:
	if not _mantle_stepped and _mantle_left <= STEP_UP_TIME:
		# Up a tall one it is arms first, then a leg over the edge.
		_mantle_stepped = true
		model.climb(_mantle_left)
	_mantle_left -= delta
	var t := clampf(1.0 - _mantle_left / _mantle_time, 0.0, 1.0)
	var flat := _mantle_from.lerp(_mantle_to, smoothstep(0.25, 1.0, t))
	# Height: rise to the peak over the first part, settle over the last.
	var rise := smoothstep(0.0, 0.6, t)
	var settle := smoothstep(0.6, 1.0, t)
	flat.y = lerpf(lerpf(_mantle_from.y, _mantle_peak, rise), _mantle_to.y, settle)
	global_position = flat
	is_climbing = true
	_air_time = 0.0
	if _mantle_left <= 0.0:
		_mantle_time = 0.0
		is_climbing = false
		velocity = _mantle_exit
	model.move(0.0, delta, false, false, false, false, true)
	if _steps.playing:
		_steps.stop()


## Keeps the animation and the footsteps in step with how the player moves.
func _update_figure(delta: float) -> void:
	var ground_speed := Vector2(velocity.x, velocity.z).length()
	model.visible = not is_scoped
	if combat.is_armed:
		model.hold_gun(carried == null, combat.drawn)
	else:
		model.hold_gun(combat.is_melee_out and carried == null, Loadout.melee)
	_show_holsters()
	model.carrying = carried != null
	model.sliding = is_sliding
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
	_fold_parachute()
	_cancel_interaction()
	focused = null
	talk.cancel()
	vehicle = car
	last_car = car
	velocity = Vector3.ZERO
	is_sprinting = false
	_collision.disabled = true
	_visual.visible = false
	_spring_arm.add_excluded_object(car.get_rid())
	_look_idle = CHASE_DELAY  # Settle behind the car as soon as it moves.


## Into a taxi: out of the world until `end_ride`.
func start_ride() -> void:
	leave_cover()
	_cancel_interaction()
	focused = null
	combat.end_focus()
	is_riding = true
	velocity = Vector3.ZERO
	_collision.disabled = true
	_visual.visible = false


## Let out at a spot on the road, facing along it.
func end_ride(at: Vector3, yaw: float) -> void:
	is_riding = false
	global_position = at + Vector3.UP * 0.5
	velocity = Vector3.ZERO
	_collision.disabled = false
	_visual.visible = true
	_visual.rotation.y = yaw
	_pivot.rotation.y = yaw


## Which way the camera faces, for the maps.
func camera_yaw() -> float:
	return _pivot.global_rotation.y


## Swings the camera round with the car as it turns.
func turn_camera(yaw: float) -> void:
	_pivot.rotation.y += yaw


## Steps out beside the car. Does nothing on foot.
func leave_vehicle() -> void:
	if vehicle == null:
		return
	var car := vehicle
	vehicle = null
	is_ducking = false
	is_hidden = false
	car.driver = null
	global_position = car.exit_point()
	_collision.disabled = false
	_visual.visible = true
	_spring_arm.remove_excluded_object(car.get_rid())
	# The key that got the player out must not start getting back in.
	_interact_latched = true


## Out of a moving car: down hard, with the breath and some skin knocked off.
func tumble(moving: Vector3, damage: float) -> void:
	velocity = moving
	model.land(true)
	_land_slow_left = HARD_LAND_SLOW_TIME
	Sfx.play(&"jump", -2.0)
	take_damage(minf(damage, health - 1.0), true)


## Lifts a body in the player's arms.
func pick_up(body: Body) -> void:
	if carried != null:
		return
	carried = body
	body.set_carried(true)
	body.reparent(_visual, false)
	body.position = CARRY_OFFSET
	body.rotation = CARRY_ROTATION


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
	elif sneak.is_spying:
		distance = SCOPE_DISTANCE
		offset = SCOPE_OFFSET
		fov = PlayerSneak.SPY_FOV
	elif is_aiming:
		distance = AIM_DISTANCE
		offset = AIM_SHOULDER_OFFSET
		fov = AIM_FOV
		if is_scoped:
			distance = SCOPE_DISTANCE
			offset = SCOPE_OFFSET
			fov = combat.zoom
	elif is_sprinting:
		fov += SPRINT_FOV
	_update_lock_on(delta)
	# Recoil settles back to where the player was looking.
	var settle := minf(_recoil, RECOIL_RECOVERY * delta)
	_recoil -= settle
	_spring_arm.rotation.x = clampf(_spring_arm.rotation.x - settle, min_pitch, max_pitch)
	# Being hurt rattles the view.
	_shake_left = maxf(_shake_left - delta, 0.0)
	# So do blows, crashes and gunfire: a little for small knocks, a lot for
	# big ones.
	var rattle := Juice.trauma * Juice.trauma
	var last_rattle := _rattle
	_rattle = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * RATTLE * rattle
	_camera.v_offset = randf_range(-1.0, 1.0) * SHAKE * _shake_left / SHAKE_TIME + _rattle.y
	_camera.rotation.z = randf_range(-1.0, 1.0) * RATTLE_ROLL * rattle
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
	_camera.h_offset = lerpf(_camera.h_offset - last_rattle.x, offset, weight) + _rattle.x
	_camera.fov = lerpf(_camera.fov - _fov_punched, fov, weight) + _fov_punch
	_fov_punched = _fov_punch
	_fov_punch = move_toward(_fov_punch, 0.0, FOV_PUNCH_FADE * delta)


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
	look *= _look_scale()
	# The world slows down for Focus; looking round does not.
	look /= combat.time_scale
	_pivot.rotation.y -= look.x * stick_look_speed * delta
	_spring_arm.rotation.x = clampf(
		_spring_arm.rotation.x - look.y * stick_look_speed * 0.7 * delta, min_pitch, max_pitch
	)


## The view turns slower when aiming, and slower still down a scope.
func _look_scale() -> float:
	if sneak.is_spying:
		return AIM_LOOK_SCALE * PlayerSneak.SPY_FOV / AIM_FOV
	if not is_aiming:
		return 1.0
	return AIM_LOOK_SCALE * (combat.zoom / AIM_FOV if is_scoped else 1.0)


func _update_crouch(delta: float) -> void:
	# Behind low cover the player keeps their head down until they aim.
	var wants_crouch := Input.is_action_pressed("crouch") or (in_cover and _cover_low and not is_aiming)
	if wants_crouch and is_on_floor():
		if not is_crouching and is_sprinting and Vector2(velocity.x, velocity.z).length() > walk_speed:
			_slide_left = SLIDE_TIME
			Sfx.play(&"jump", -10.0, 0.7)
		is_crouching = true
	elif not wants_crouch and is_crouching and not is_sliding and not _headroom.is_colliding():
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
		_work_noise_wait = 0.0
	_hold_time += delta
	_make_work_noise(delta)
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


## A loud tool is heard for as long as it runs. Crouching puts it away.
func _make_work_noise(delta: float) -> void:
	_work_noise_wait -= delta
	if _work_noise_wait > 0.0 or focused.is_blown:
		return
	var tool := Loadout.best_tool(focused.tool_tag, is_crouching)
	if tool == &"" or not Loadout.ITEMS[tool].has("noisy"):
		return
	_work_noise_wait = WORK_NOISE_EVERY
	Sfx.play_at(&"skid", global_position, -6.0, 1.9)
	get_tree().call_group(&"witnesses", &"hear_noise", global_position, Loadout.ITEMS[tool]["noisy"])


## Tools shorten the jobs they are made for.
func _required_hold_time() -> float:
	if focused.is_blown:
		return BLOWN_TIME
	return focused.hold_time * Loadout.time_multiplier(focused.tool_tag, is_crouching) * Upgrades.less(&"quick_hands")


func _show_loadout() -> void:
	model.tint(CharacterModel.outfit(Loadout.ITEMS[Loadout.costume]["color"]))
	_holster(_back_weapon, Loadout.heavy_back)
	_holster(_hip_weapon, Loadout.heavy_hip)
	model.cover_face(Loadout.face_covered, Loadout.COLOR_BANDANA if Loadout.mask_on else Loadout.ITEMS[Loadout.costume]["color"])


## Hangs a heavy weapon on the back or the hip for everyone to see.
func _holster(place: MeshInstance3D, id: StringName) -> void:
	place.visible = id != &""
	if place.get_meta(&"holds", &"") == id:
		return
	place.set_meta(&"holds", id)
	for old in place.get_children():
		old.queue_free()
	if id != &"":
		var arm := Arms.model(id)
		# Muzzle up, flat against the body.
		arm.rotation = Vector3(-PI / 2, PI / 2, 0)
		arm.position = Vector3(-HOLSTER_IN if place == _hip_weapon else 0.0, HOLSTER_DOWN, 0.0)
		place.add_child(arm)


## What is in the hands is not on the back.
func _show_holsters() -> void:
	for place: MeshInstance3D in [_back_weapon, _hip_weapon]:
		for arm: Node3D in place.get_children():
			arm.visible = place.get_meta(&"holds", &"") != combat.drawn


func _cancel_interaction() -> void:
	if _hold_time > 0.0 and focused != null:
		focused.cancel()
	_hold_time = 0.0
