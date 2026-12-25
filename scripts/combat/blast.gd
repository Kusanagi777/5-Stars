class_name Blast
extends Object
## An explosion the player caused: what it looks like and what it does to
## everything near. Something solid in the way takes the force of it.

## How far off it is heard.
const NOISE := 90.0
## Everything this close, as a share of the reach, gets the whole of it.
const FULL := 0.3
## The share of it that the player takes, and the most that can be. A car
## keeps out half.
const TO_PLAYER := 0.5
const MOST_TO_PLAYER := 130.0
const IN_CAR := 0.5
const THROW := 9.0
const COLOR_FIRE := Color(1.0, 0.55, 0.12)


static func at(world: Node3D, place: Vector3, reach: float, damage: float, crime_id := 0) -> void:
	var tree := world.get_tree()
	var player := tree.get_first_node_in_group(&"player") as Player
	_show(world, place, reach)
	tree.call_group(&"witnesses", &"hear_noise", place, NOISE)
	tree.call_group(&"traffic", &"hear_noise", place, NOISE)
	if player == null:
		return
	if crime_id == 0:
		crime_id = Heat.new_crime_id()
	tree.call_group(&"witnesses", &"witness_instant_crime", &"explosion", crime_id)
	var space := world.get_world_3d().direct_space_state
	var from := place + Vector3.UP * 0.4
	for victim in people(tree):
		var chest := victim.global_position + Vector3.UP * (0.0 if victim is PoliceHelicopter else 1.0)
		var share := share_at(from.distance_to(chest), reach)
		if share <= 0.0 or not _is_open(space, from, chest):
			continue
		# A body is thrown clear of it; someone who lives is knocked back.
		var push := ((chest - from) * Vector3(1, 0, 1)).normalized() * THROW * share
		victim.set_meta(&"impact", push + Vector3.UP * THROW * 0.6 * share)
		if victim.has_method(&"shove"):
			victim.shove(push * 0.5)
		player.combat.resolve_hit(victim, damage * share, false, crime_id)
		if not victim.is_queued_for_deletion():
			victim.remove_meta(&"impact")
	for camera: SecurityCamera in tree.get_nodes_in_group(&"cameras"):
		if camera.global_position.distance_to(place) < reach and not camera.is_destroyed:
			camera.destroy()
	for car: Car in tree.get_nodes_in_group(&"cars") + tree.get_nodes_in_group(&"traffic") + tree.get_nodes_in_group(&"police_cars"):
		var share := share_at(from.distance_to(car.global_position + Vector3.UP * 0.5) - 1.5, reach)
		if share > 0.25 and not car is ArmouredTruck:
			car.blow_up(share)
	if player.is_riding:
		return
	var share := share_at(from.distance_to(player.get_aim_point()), reach)
	if share > 0.0 and _is_open(space, from, player.get_aim_point()):
		player.take_damage(minf(damage * TO_PLAYER, MOST_TO_PLAYER) * share * (IN_CAR if player.vehicle != null else 1.0))
		if player.vehicle == null and player.health > 0.0:
			player.velocity += (player.get_aim_point() - from).normalized() * THROW * share


## How much of a blast is left at some distance from it.
static func share_at(distance: float, reach: float) -> float:
	return clampf((1.0 - distance / reach) / (1.0 - FULL), 0.0, 1.0)


## Everyone that a blast or a fire can hurt, the player aside.
static func people(tree: SceneTree) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for group: StringName in [&"witnesses", &"police_helicopters", &"armoured_trucks"]:
		for node: Node in tree.get_nodes_in_group(group):
			if node.has_method(&"take_damage") and not node.is_queued_for_deletion() and node not in found:
				found.append(node as Node3D)
	return found


static func _is_open(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


static func _show(world: Node3D, place: Vector3, reach: float) -> void:
	Sfx.play_at(&"boom", place, 12.0)
	Sfx.play_at(&"crash", place, 6.0, 0.45)
	Juice.burst(place + Vector3.UP * 0.4, Vector3.UP, COLOR_FIRE, 45, reach * 2.0, 0.7, 0.07)
	Juice.shake_from(place, 1.0, 50.0)
	# Smoke first, with the fire in front of it.
	_billow(world, place, [Color(0.2, 0.18, 0.17, 0.0), Color(0.16, 0.15, 0.15, 0.75), Color(0.3, 0.3, 0.3, 0.0)],
		36, reach * 0.6, 2.4, reach * 0.55, false)
	_billow(world, place, [Color(1.0, 0.85, 0.5, 1.0), Color(1.0, 0.45, 0.1, 0.9), Color(0.6, 0.1, 0.0, 0.0)],
		44, reach * 1.5, 0.55, reach * 0.5, true)
	var light := OmniLight3D.new()
	light.light_color = COLOR_FIRE
	light.light_energy = 8.0
	light.omni_range = reach * 3.0
	world.add_child(light)
	light.global_position = place + Vector3.UP
	var fade := light.create_tween()
	fade.tween_property(light, "light_energy", 0.0, 0.4)
	fade.tween_callback(light.queue_free)


## Blots of fire or smoke bursting out of a point, slowing as they grow.
static func _billow(world: Node3D, place: Vector3, colors: Array[Color], amount: int, speed: float, life: float,
		size: float, glowing: bool) -> void:
	var puffs := CPUParticles3D.new()
	puffs.one_shot = true
	puffs.amount = amount
	puffs.lifetime = life
	puffs.explosiveness = 0.95
	puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puffs.emission_sphere_radius = 0.6
	puffs.direction = Vector3.UP
	puffs.spread = 85.0
	puffs.initial_velocity_min = speed * 0.2
	puffs.initial_velocity_max = speed
	puffs.damping_min = speed * 0.7 / life
	puffs.damping_max = speed / life
	puffs.gravity = Vector3.UP * 1.2
	puffs.scale_amount_min = size * 0.4
	puffs.scale_amount_max = size
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.3, 1.0])
	ramp.colors = PackedColorArray(colors)
	puffs.color_ramp = ramp
	var quad := QuadMesh.new()
	quad.material = SmokeCloud.soft_material(Color.WHITE, glowing)
	puffs.mesh = quad
	world.add_child(puffs)
	puffs.global_position = place + Vector3.UP * 0.5
	puffs.emitting = true
	world.get_tree().create_timer(life + 0.5).timeout.connect(puffs.queue_free)
