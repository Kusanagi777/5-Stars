class_name FirePatch
extends Node3D
## Burning petrol on the ground. It hurts whoever stands in it, the player
## included, until it burns out.

const RADIUS := 3.2
const LASTS := 9.0
const EVERY := 0.5
const DAMAGE := 26.0
## What each half second does to the player.
const DAMAGE_PLAYER := 9.0
const NOISE := 25.0

var _crime_id := 0
var _age := 0.0
var _wait := 0.0
var _flames: CPUParticles3D
var _light: OmniLight3D


static func light_at(world: Node, at: Vector3, crime_id: int) -> void:
	var fire := FirePatch.new()
	fire._crime_id = crime_id
	fire.position = at
	world.add_child(fire)


func _ready() -> void:
	_flames = CPUParticles3D.new()
	_flames.amount = 150
	_flames.lifetime = 0.8
	_flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_flames.emission_sphere_radius = 1.0
	_flames.scale = Vector3(RADIUS * 0.85, 1.0, RADIUS * 0.85)
	_flames.direction = Vector3.UP
	_flames.spread = 12.0
	_flames.initial_velocity_min = 1.0
	_flames.initial_velocity_max = 2.6
	_flames.gravity = Vector3(0, 1.0, 0)
	_flames.scale_amount_min = 0.45
	_flames.scale_amount_max = 1.1
	var heat := Gradient.new()
	heat.offsets = PackedFloat32Array([0.0, 0.3, 0.7, 1.0])
	heat.colors = PackedColorArray([
		Color(1.0, 0.7, 0.25, 0.0), Color(1.0, 0.5, 0.12, 0.7), Color(0.9, 0.2, 0.03, 0.45), Color(0.3, 0.05, 0.0, 0.0)])
	_flames.color_ramp = heat
	var quad := QuadMesh.new()
	quad.size = Vector2(0.55, 1.3)
	quad.material = SmokeCloud.soft_material(Color.WHITE, true)
	_flames.mesh = quad
	add_child(_flames)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.omni_range = RADIUS * 3.0
	_light.position.y = 1.0
	add_child(_light)
	Sfx.play_at(&"smash", global_position)
	Sfx.play_at(&"burn", global_position, 2.0)
	get_tree().call_group(&"witnesses", &"hear_noise", global_position, NOISE)


func _physics_process(delta: float) -> void:
	_age += delta
	_light.light_energy = randf_range(1.6, 2.4) * clampf(LASTS - _age, 0.0, 1.0)
	_flames.emitting = _age < LASTS
	if _age >= LASTS:
		if _age > LASTS + 1.0:
			queue_free()
		return
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player == null:
		return
	for victim in Blast.people(get_tree()):
		if _touches(victim.global_position):
			player.combat.resolve_hit(victim, DAMAGE, false, _crime_id)
	if player.vehicle == null and not player.is_riding and _touches(player.global_position):
		player.take_damage(DAMAGE_PLAYER)


func _touches(feet: Vector3) -> bool:
	var off := feet - global_position
	return absf(off.y) < 1.6 and Vector2(off.x, off.z).length() < RADIUS
