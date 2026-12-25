class_name Throwable
extends Node3D
## Something thrown or launched. It flies and bounces by itself, and what
## it does when its time is up depends on what it is.

const GRAVITY := 14.0
const BOUNCE := 0.38
const HIT_MASK := 21  # World, NPCs and vehicles.
## Seconds before each goes off. Those not here burst on whatever they hit.
const FUSES: Dictionary[StringName, float] = {&"grenade": 3.0, &"smoke": 1.4, &"flashbang": 1.7, &"decoy": 1.0, &"sleep_gas": 1.4}
## How far the clatter of an empty magazine carries, and how long it lies.
const MAGAZINE_REACH := 13.0
const MAGAZINE_LASTS := 8.0
## How far off gang guards come to a noisemaker from.
const DECOY_GANG_REACH := 22.0
const GRENADE_REACH := 7.5
const GRENADE_DAMAGE := 280.0
const ROCKET_REACH := 8.0
const ROCKET_DAMAGE := 520.0
const CHARGE_REACH := 6.5
const CHARGE_DAMAGE := 420.0
## How near a charge has to be to something locked to blow it open.
const CHARGE_OPENS := 3.0
const ROCKET_LASTS := 4.0
const FLASH_REACH := 14.0
const FLASH_TIME := 5.0
## The noisemaker: how far it draws people, and how near the police have to
## be looking to come to it.
const DECOY_BLEEPS := 9
const DECOY_REACH := 32.0
const DECOY_FOOLS := 60.0

var id := &""
var velocity := Vector3.ZERO
## Goes off on the first thing it hits, whatever it is.
var on_contact := false
## Seconds a charge has been stuck where it is; it can be set off then.
var is_stuck := false

var _age := 0.0
var _bleeps := 0
var _ignored: Array[RID] = []
var _spin := Vector3.ZERO
var _done := false
var _landed := false


static func launch(player: Player, item: StringName, from: Vector3, moving: Vector3) -> Throwable:
	var thing := Throwable.new()
	thing.id = item
	thing.velocity = moving
	thing._ignored = [player.get_rid()]
	if player.vehicle != null:
		thing._ignored.append(player.vehicle.get_rid())
	thing.position = from
	player.get_parent().add_child(thing)
	return thing


func _ready() -> void:
	add_child(Arms.model(id))
	if id == &"rocket":
		Sfx.play_at(&"hiss", global_position, 8.0, 1.5)
	else:
		_spin = Vector3(randf_range(-8.0, 8.0), randf_range(-4.0, 4.0), randf_range(-8.0, 8.0))


func _physics_process(delta: float) -> void:
	_age += delta
	if _done or is_stuck:
		return
	if id == &"rocket":
		look_at(global_position - velocity, Vector3.UP if absf(velocity.normalized().y) < 0.95 else Vector3.RIGHT)
		Juice.puff(global_position, Juice.COLOR_SMOKE, 2, 0.16)
		if _age > ROCKET_LASTS:
			_go_off()
			return
	else:
		velocity.y -= GRAVITY * delta
		if velocity.length() > 0.6:
			rotation += _spin * delta
	_fly(delta)
	if _done or is_stuck:
		return
	if id == &"magazine":
		if _age > MAGAZINE_LASTS:
			queue_free()
	elif id == &"decoy" and _age > FUSES[id] + _bleeps * 0.9:
		_bleep()
	elif id != &"decoy" and not on_contact and FUSES.has(id) and _age >= FUSES[id]:
		_go_off()


func _fly(delta: float) -> void:
	var to := global_position + velocity * delta
	var query := PhysicsRayQueryParameters3D.create(global_position, to, HIT_MASK, _ignored)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		global_position = to
		if global_position.y < Terrain.WATER_LEVEL - 5.0:
			queue_free()
		return
	var normal: Vector3 = hit["normal"]
	global_position = (hit["position"] as Vector3) + normal * 0.06
	if id == &"charge":
		_stick(hit["collider"], normal)
	elif on_contact or id in [&"rocket", &"molotov"]:
		_go_off()
	else:
		if velocity.length() > 2.0:
			Sfx.play_at(&"click", global_position, -4.0, 0.7)
		if id == &"magazine" and not _landed:
			_landed = true
			Sfx.play_at(&"reload", global_position, 2.0, 1.4)
			Stealth.lure(get_tree(), global_position, MAGAZINE_REACH, true)
		var into := normal * velocity.dot(normal)
		velocity = (velocity - into) * 0.72 - into * BOUNCE
		_spin *= 0.5


func _stick(on: Node, normal: Vector3) -> void:
	is_stuck = true
	velocity = Vector3.ZERO
	basis = Basis(Quaternion(Vector3.UP, normal))
	if on is Node3D:
		reparent(on)  # On a car it goes where the car goes.
	Sfx.play_at(&"lock", global_position)


## Sets a charge off from afar, or anything else at the end of its fuse.
func _go_off() -> void:
	if _done:
		return
	_done = true
	var world := get_tree().get_first_node_in_group(&"player").get_parent() as Node3D
	match id:
		&"grenade":
			Blast.at(world, global_position, GRENADE_REACH, GRENADE_DAMAGE)
		&"rocket":
			Blast.at(world, global_position, ROCKET_REACH, ROCKET_DAMAGE)
		&"charge":
			_blow_open()
			Blast.at(world, global_position, CHARGE_REACH, CHARGE_DAMAGE)
		&"molotov":
			_spill(world)
		&"smoke":
			var cloud := SmokeCloud.new()
			cloud.position = global_position
			world.add_child(cloud)
		&"flashbang":
			_flash()
		&"sleep_gas":
			var gas := SleepCloud.new()
			gas.position = global_position
			world.add_child(gas)
	queue_free()


func detonate() -> void:
	_go_off()


## Whatever could be forced, picked or drilled beside a charge now only
## needs opening.
func _blow_open() -> void:
	for lock: Interactable in get_tree().get_nodes_in_group(&"interactables"):
		if lock.tool_tag in [&"smash", &"lock", &"safe"] and lock.global_position.distance_to(global_position) < CHARGE_OPENS:
			lock.is_blown = true


## The fire is on the ground, wherever the bottle broke.
func _spill(world: Node3D) -> void:
	var down := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.1, global_position + Vector3.DOWN * 6.0, 1)
	var ground := get_world_3d().direct_space_state.intersect_ray(down)
	var crime_id := Heat.new_crime_id()
	get_tree().call_group(&"witnesses", &"witness_instant_crime", &"arson", crime_id)
	FirePatch.light_at(world, ground.get("position", global_position), crime_id)


## Everyone who has it in view is blind and helpless for a while.
func _flash() -> void:
	Sfx.play_at(&"boom", global_position, 6.0, 1.9)
	Juice.muzzle_flash(global_position + Vector3.UP * 0.5, Vector3.UP, true)
	Juice.shake_from(global_position, 0.6, 25.0)
	get_tree().call_group(&"witnesses", &"hear_noise", global_position, Blast.NOISE * 0.4)
	var from := global_position + Vector3.UP * 0.3
	var space := get_world_3d().direct_space_state
	for victim in Blast.people(get_tree()):
		var eyes := victim.global_position + Vector3.UP * 1.5
		if victim.has_method(&"daze") and from.distance_to(eyes) < FLASH_REACH and Blast._is_open(space, from, eyes):
			victim.daze(FLASH_TIME)
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if from.distance_to(player.get_aim_point()) < FLASH_REACH and Blast._is_open(space, from, player.get_aim_point()):
		# How bad it is depends on how near it was, and on looking away.
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.camera_yaw())
		var facing := maxf(ahead.dot((global_position - player.global_position).normalized()), 0.0)
		var near := 1.0 - from.distance_to(player.get_aim_point()) / FLASH_REACH
		get_tree().call_group(&"hud", &"white_out", clampf(near * (0.45 + 0.75 * facing), 0.0, 1.0))


## Patrols and guards come to see what the noise is, and police who have
## lost the player think they have found them.
func _bleep() -> void:
	_bleeps += 1
	if _bleeps > DECOY_BLEEPS:
		queue_free()
		return
	Sfx.play_at(&"pickup", global_position, 6.0, 0.8 if _bleeps % 2 == 0 else 1.2)
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		officer.hear_noise(global_position, DECOY_REACH)
	for group: StringName in [&"gangsters", &"heist_guards"]:
		for guard: Gangster in get_tree().get_nodes_in_group(group):
			if guard.global_position.distance_to(global_position) < DECOY_GANG_REACH and not guard.is_curious():
				guard.lure(global_position)
	var dispatch := get_tree().get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	if dispatch != null and Heat.stars >= 2 and not dispatch.player_spotted \
			and dispatch.last_known_position.distance_to(global_position) < DECOY_FOOLS:
		dispatch.last_known_position = global_position
