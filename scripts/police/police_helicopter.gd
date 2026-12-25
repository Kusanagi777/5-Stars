class_name PoliceHelicopter
extends CharacterBody3D
## A police helicopter, sent at four stars, or at three for somebody who
## stays on the roofs. It circles over the player with
## a searchlight on them and tells everyone below where they are. Anything
## overhead hides the player from it: a roof, a tunnel, the deck of a
## bridge. Once it has lost them it sweeps its light round where they were
## last seen, and only finds them again if the light falls on them. Enough
## gunfire brings it down.

const HEALTH := 500.0
const SPEED := 24.0
const ACCELERATION := 12.0
const CLIMB_SPEED := 9.0
## How far above the ground or roofs under it, and round the player, it flies.
const HEIGHT := 24.0
const CLEARANCE := 9.0
const ORBIT := 16.0
const ORBIT_SPEED := 0.35
## How far it can see, by day or night.
const SIGHT_RANGE := 95.0
## Seconds without a clear view before it goes over to searching.
const LOSE_TIME := 2.0
## The searching light: how wide it is on the ground, how fast it sweeps,
## and how the ground it covers grows.
const BEAM_RADIUS := 6.0
const SWEEP_SPEED := 11.0
const SWEEP_START := 14.0
const SWEEP_GROWTH := 0.7
const SWEEP_PULSE := 0.45
const SWEEP_MOST := 45.0
## It starts to search once it is this near where they were last seen.
const ARRIVED := 40.0
## It is taken off the map once it is this far away, leaving.
const GONE := 260.0
## Falling, once shot down.
const CRASH_SPIN := 5.0
const CRASH_HARM_RADIUS := 7.0
const CRASH_DAMAGE := 60.0
const CRASH_NOISE := 60.0
const WRECK_TIME := 20.0
const COLOR_BODY := Color(0.1, 0.13, 0.25)
const COLOR_TRIM := Color(0.85, 0.87, 0.9)
const COLOR_GLASS := Color(0.05, 0.07, 0.1)
const COLOR_BEAM := Color(1.0, 0.97, 0.8)

enum State { TRACKING, SEARCHING, LEAVING, FALLING, WRECK }

var dispatch: PoliceDispatch
var state := State.SEARCHING
var health := HEALTH
## The one crime that every shot at it is part of.
var attack_id := Heat.new_crime_id()
## True while it has the player in view this very moment.
var sees_player := false
## Where on the ground the searchlight is pointing.
var light_at := Vector3.ZERO

var _player: Player
var _lost_time := 0.0
var _angle := 0.0
var _sweep := 0.0
var _sweep_time := 0.0
var _wreck_left := WRECK_TIME
var _body: Node3D
var _rotor: Node3D
var _tail_rotor: Node3D
var _light: SpotLight3D
var _beam: MeshInstance3D
# The pool of light on the ground, which daylight would otherwise drown.
var _pool: MeshInstance3D
var _sound: AudioStreamPlayer3D
var _roof := -INF
var _roof_wait := 0.0


static func create(from: PoliceDispatch, at: Vector3) -> PoliceHelicopter:
	var made := PoliceHelicopter.new()
	made.name = "PoliceHelicopter"
	made.dispatch = from
	made.position = at
	return made


func _ready() -> void:
	add_to_group(&"police_helicopters")
	collision_layer = Car.LAYER
	collision_mask = 0  # It flies over things, and is steered clear of them.
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.6, 2.4, 6.0)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)
	_build_body()
	_light = SpotLight3D.new()
	_light.light_color = COLOR_BEAM
	_light.light_energy = 12.0
	_light.spot_range = 80.0
	_light.spot_angle = 10.0
	_light.shadow_enabled = false
	add_child(_light)
	_light.position = Vector3(0, -1.2, -1.6)
	_beam = MeshInstance3D.new()
	_beam.mesh = _beam_mesh()
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_beam.top_level = true
	_pool = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = BEAM_RADIUS
	disc.bottom_radius = BEAM_RADIUS
	disc.height = 0.02
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(COLOR_BEAM, 0.3)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = glow
	_pool.mesh = disc
	_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pool.top_level = true
	add_child(_pool)
	_sound = Sfx.loop_on(self, &"rotor", 2.0)
	_sound.max_distance = 220.0
	_sound.unit_size = 22.0
	_sound.play()
	light_at = dispatch.last_known_position


func _physics_process(delta: float) -> void:
	_rotor.rotate_y((22.0 if state != State.WRECK else 0.0) * delta)
	_tail_rotor.rotate_x((26.0 if state != State.WRECK else 0.0) * delta)
	if state == State.WRECK:
		_wreck_left -= delta
		if _wreck_left <= 0.0:
			queue_free()
		return
	if state == State.FALLING:
		_fall(delta)
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		if _player == null:
			return
	if Heat.stars < 3:
		state = State.LEAVING
	elif state == State.LEAVING:
		state = State.SEARCHING
	_watch(delta)
	match state:
		State.TRACKING:
			_fly_round(_player.global_position if sees_player else dispatch.last_known_position, delta)
		State.SEARCHING:
			_fly_round(dispatch.last_known_position, delta)
		State.LEAVING:
			var away := global_position - _player.global_position
			away.y = 0.0
			_fly_to(global_position + away.normalized() * 50.0, delta)
			if away.length() > GONE:
				queue_free()
	_aim_light(delta)


## Looks for the player, and tells the rest of the police if it has them.
func _watch(delta: float) -> void:
	var clear := state != State.LEAVING and _has_line_to(_player)
	if state == State.SEARCHING:
		# Up here one person looks much like another: the light has to be
		# on them, and they have to look like whoever it is after.
		var off := _player.global_position - light_at
		off.y = 0.0
		clear = clear and off.length() < BEAM_RADIUS and (
			Heat.fits_description or Heat.active_crime != &"" or _player.is_armed)
	sees_player = clear
	if clear:
		_lost_time = 0.0
		state = State.TRACKING
		var moving := _player.vehicle.velocity if _player.vehicle != null else _player.velocity
		dispatch.report_sighting(_player.global_position, moving)
	elif state == State.TRACKING:
		_lost_time += delta
		if _lost_time >= LOSE_TIME:
			state = State.SEARCHING
			_sweep = 0.0
			_sweep_time = 0.0


func _has_line_to(player: Player) -> bool:
	var point := player.get_aim_point()
	if global_position.distance_to(point) > minf(SIGHT_RANGE, player.hidden_range):
		return false
	if SmokeCloud.blocks(global_position, point):
		return false
	var query := PhysicsRayQueryParameters3D.create(global_position + Vector3.DOWN * 1.5, point, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Moves the light: held on the player while it has them, otherwise round
## in widening circles from where they were last known to be.
func _aim_light(delta: float) -> void:
	var lit := state in [State.TRACKING, State.SEARCHING]
	_light.visible = lit
	_beam.visible = lit
	_pool.visible = lit
	if not lit:
		return
	var wanted := _player.global_position if sees_player else dispatch.last_known_position
	if state == State.SEARCHING:
		var off := global_position - wanted
		off.y = 0.0
		if off.length() < ARRIVED:
			_sweep_time += delta
		# Winding out from the middle and back in again, at a steady pace.
		var widest := minf(SWEEP_START + _sweep_time * SWEEP_GROWTH, SWEEP_MOST)
		var reach := widest * (0.5 - 0.5 * cos(_sweep_time * SWEEP_PULSE))
		_sweep += SWEEP_SPEED / maxf(reach, 5.0) * delta
		wanted += Vector3.RIGHT.rotated(Vector3.UP, _sweep) * reach
		wanted = _ground_under(wanted)
	light_at = light_at.lerp(wanted, minf(3.0 * delta, 1.0))
	var from := _light.global_position
	if from.distance_to(light_at) < 1.0:
		return
	_light.look_at(light_at)
	_pool.global_position = light_at + Vector3.UP * 0.12
	# The beam is a cone one metre long and wide, stretched to the ground.
	var length := from.distance_to(light_at)
	var aim := Basis.looking_at(light_at - from, Vector3.UP if absf((light_at - from).normalized().y) < 0.99 else Vector3.RIGHT)
	_beam.global_transform = Transform3D(aim * Basis.from_scale(Vector3(BEAM_RADIUS * 0.6, BEAM_RADIUS * 0.6, length)), from)


## The highest thing the light can land on at a place.
func _ground_under(place: Vector3) -> Vector3:
	var query := PhysicsRayQueryParameters3D.create(
		Vector3(place.x, global_position.y, place.z), Vector3(place.x, global_position.y - 120.0, place.z), 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("position", place)


func _fly_round(centre: Vector3, delta: float) -> void:
	_angle += ORBIT_SPEED * delta
	_fly_to(centre + Vector3.RIGHT.rotated(Vector3.UP, _angle) * ORBIT, delta)


## Flies towards a place, high enough to clear the player and any roof on
## the way.
func _fly_to(place: Vector3, delta: float) -> void:
	var to_place := place - global_position
	to_place.y = 0.0
	var wanted := to_place.limit_length(SPEED)
	var level := Vector2(velocity.x, velocity.z).move_toward(Vector2(wanted.x, wanted.z), ACCELERATION * delta)
	_roof_wait -= delta
	if _roof_wait <= 0.0:
		_roof_wait = 0.25
		_roof = -INF
		var heading := Vector3(level.x, 0, level.y)
		for ahead: float in [0.0, 0.7, 1.4, 2.2]:
			var spot := global_position + heading * ahead
			var top := Vector3(spot.x, global_position.y + 160.0, spot.z)
			var query := PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 320.0, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(query)
			if not hit.is_empty():
				_roof = maxf(_roof, hit["position"].y)
	var height := maxf(_player.global_position.y + HEIGHT, _roof + CLEARANCE)
	# With a tower in the way it holds back until it is over the top.
	if global_position.y < _roof + 2.0:
		level *= 1.0 - minf(3.0 * delta, 1.0)
	velocity = Vector3(level.x, clampf((height - global_position.y) * 1.2, -CLIMB_SPEED, CLIMB_SPEED), level.y)
	move_and_slide()
	# It faces what it is looking at, and tips into the way it is going.
	var look := light_at - global_position
	if state == State.LEAVING:
		look = velocity
	rotation.y = lerp_angle(rotation.y, atan2(-look.x, -look.z), 1.5 * delta)
	var lean := global_basis.inverse() * velocity
	_body.rotation.x = lerpf(_body.rotation.x, clampf(lean.z * 0.012, -0.3, 0.3), 2.0 * delta)
	_body.rotation.z = lerpf(_body.rotation.z, clampf(-lean.x * 0.012, -0.3, 0.3), 2.0 * delta)


## Returns true if this brought it down. The attacker then calls `die`.
func take_damage(amount: float) -> bool:
	if state in [State.FALLING, State.WRECK]:
		return false
	health -= amount
	Sfx.play_at(&"crash", global_position, -8.0)
	return health <= 0.0


## Its crew have radios: an attack is reported by whoever was attacked.
func witness_instant_crime(crime: StringName, crime_id: int, _certain := false) -> void:
	if _player != null:
		Heat.report_crime(crime, crime_id, _player.global_position)


func die(_crime: StringName, _crime_id: int) -> void:
	state = State.FALLING
	sees_player = false
	_light.visible = false
	_beam.visible = false
	_pool.visible = false
	dispatch.helicopter_lost()
	var smoke := CPUParticles3D.new()
	smoke.amount = 40
	smoke.lifetime = 2.5
	smoke.local_coords = false
	smoke.direction = Vector3.UP
	smoke.spread = 20.0
	smoke.gravity = Vector3(0, 2.0, 0)
	smoke.initial_velocity_min = 1.0
	smoke.initial_velocity_max = 3.0
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.6
	var puff := SphereMesh.new()
	puff.radius = 0.5
	puff.height = 1.0
	puff.radial_segments = 8
	puff.rings = 4
	var soot := StandardMaterial3D.new()
	soot.albedo_color = Color(0.08, 0.08, 0.08, 0.55)
	soot.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soot.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	puff.material = soot
	smoke.mesh = puff
	add_child(smoke)


## Spinning down out of the sky until it hits something.
func _fall(delta: float) -> void:
	velocity += get_gravity() * 0.7 * delta
	velocity.x *= 1.0 - 0.4 * delta
	velocity.z *= 1.0 - 0.4 * delta
	rotation.y += CRASH_SPIN * delta
	_body.rotation.z = move_toward(_body.rotation.z, 0.5, 0.4 * delta)
	var from := global_position
	global_position += velocity * delta
	var query := PhysicsRayQueryParameters3D.create(from, global_position + Vector3.DOWN * 1.4, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		if global_position.y < Terrain.WATER_LEVEL - 30.0:
			queue_free()
		return
	global_position = (hit["position"] as Vector3) + Vector3.UP * 1.3
	state = State.WRECK
	velocity = Vector3.ZERO
	collision_layer = 0
	_sound.stop()
	Sfx.play_at(&"smash", global_position, 6.0)
	Sfx.play_at(&"crash", global_position, 8.0)
	get_tree().call_group(&"witnesses", &"hear_noise", global_position, CRASH_NOISE)
	if _player != null and _player.global_position.distance_to(global_position) < CRASH_HARM_RADIUS:
		_player.take_damage(CRASH_DAMAGE)


func _build_body() -> void:
	_body = Node3D.new()
	add_child(_body)
	var cabin := MeshInstance3D.new()
	var pod := CapsuleMesh.new()
	pod.radius = 1.05
	pod.height = 4.0
	pod.material = Greybox.material(COLOR_BODY)
	cabin.mesh = pod
	cabin.rotation.x = PI / 2
	_body.add_child(cabin)
	var glass := MeshInstance3D.new()
	var dome := SphereMesh.new()
	dome.radius = 0.95
	dome.height = 1.7
	dome.material = Greybox.material(COLOR_GLASS)
	glass.mesh = dome
	glass.position = Vector3(0, 0.12, -1.3)
	_body.add_child(glass)
	Greybox.box(_body, "Stripe", Vector3(0, -0.15, 0.3), Vector3(2.14, 0.3, 2.2), COLOR_TRIM, false)
	Greybox.box(_body, "Boom", Vector3(0, 0.3, 3.6), Vector3(0.4, 0.45, 4.2), COLOR_BODY, false)
	Greybox.box(_body, "Fin", Vector3(0, 0.95, 5.5), Vector3(0.14, 1.5, 0.8), COLOR_TRIM, false)
	Greybox.box(_body, "Tailplane", Vector3(0, 0.35, 5.0), Vector3(2.0, 0.1, 0.5), COLOR_BODY, false)
	Greybox.box(_body, "Mast", Vector3(0, 1.2, 0), Vector3(0.3, 0.6, 0.3), COLOR_GLASS, false)
	for side: float in [-1.0, 1.0]:
		Greybox.box(_body, "Skid", Vector3(side * 0.95, -1.45, 0), Vector3(0.12, 0.12, 3.4), COLOR_TRIM, false)
		for end: float in [-0.9, 0.9]:
			Greybox.box(_body, "Strut", Vector3(side * 0.85, -1.1, end), Vector3(0.1, 0.7, 0.1), COLOR_TRIM, false)
		var name_label := Label3D.new()
		name_label.text = "POLICE"
		name_label.font_size = 64
		name_label.pixel_size = 0.007
		name_label.position = Vector3(side * 1.1, 0.25, 0.4)
		name_label.rotation.y = side * PI / 2
		_body.add_child(name_label)
	_rotor = Node3D.new()
	_rotor.position = Vector3(0, 1.5, 0)
	_body.add_child(_rotor)
	Greybox.box(_rotor, "BladeA", Vector3.ZERO, Vector3(8.6, 0.05, 0.28), COLOR_GLASS, false)
	Greybox.box(_rotor, "BladeB", Vector3.ZERO, Vector3(0.28, 0.05, 8.6), COLOR_GLASS, false)
	_tail_rotor = Node3D.new()
	_tail_rotor.position = Vector3(0.2, 1.0, 5.5)
	_body.add_child(_tail_rotor)
	Greybox.box(_tail_rotor, "TailBlade", Vector3.ZERO, Vector3(0.04, 1.6, 0.14), COLOR_GLASS, false)


## A see-through cone from this point out along -Z, one metre long and one
## in radius at the far end, brightest where it leaves the lamp.
static func _beam_mesh() -> ArrayMesh:
	const SIDES := 20
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side in SIDES:
		var a := TAU * side / SIDES
		var b := TAU * (side + 1) / SIDES
		tool.set_color(Color(1, 1, 1, 0.28))
		tool.add_vertex(Vector3.ZERO)
		tool.set_color(Color(1, 1, 1, 0.14))
		tool.add_vertex(Vector3(cos(a), sin(a), -1.0))
		tool.add_vertex(Vector3(cos(b), sin(b), -1.0))
	var glow := StandardMaterial3D.new()
	glow.albedo_color = COLOR_BEAM
	glow.vertex_color_use_as_albedo = true
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	glow.disable_receive_shadows = true
	tool.set_material(glow)
	return tool.commit()
