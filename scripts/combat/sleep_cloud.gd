class_name SleepCloud
extends Node3D
## Gas that puts whoever breathes it to sleep. It hides nothing. Anyone
## in a mask is safe from it, which is to say armed police and armed guards.

const RADIUS := 4.5
const LASTS := 9.0
## Seconds of breathing it before somebody drops.
const TAKES := 1.5
const CHECK_EVERY := 0.5
const COLOR := Color(0.62, 0.85, 0.5, 0.42)

var _age := 0.0
var _wait := 0.0
var _puffs: CPUParticles3D
var _breathed: Dictionary[int, float] = {}
# The one crime that everybody who watches people drop reports.
var _crime_id := 0


func _ready() -> void:
	_puffs = CPUParticles3D.new()
	_puffs.amount = 60
	_puffs.lifetime = 2.6
	_puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_puffs.emission_sphere_radius = RADIUS * 0.7
	_puffs.position.y = 1.0
	_puffs.direction = Vector3.UP
	_puffs.spread = 180.0
	_puffs.initial_velocity_min = 0.2
	_puffs.initial_velocity_max = 0.7
	_puffs.gravity = Vector3(0, 0.1, 0)
	_puffs.angle_max = 360.0
	_puffs.scale_amount_min = 2.0
	_puffs.scale_amount_max = 3.4
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(COLOR, 0.0), COLOR, COLOR, Color(COLOR, 0.0)])
	_puffs.color_ramp = fade
	var quad := QuadMesh.new()
	quad.material = SmokeCloud.soft_material()
	_puffs.mesh = quad
	add_child(_puffs)
	Sfx.play_at(&"hiss", global_position, 2.0, 1.3)


func _physics_process(delta: float) -> void:
	_age += delta
	_puffs.emitting = _age < LASTS - 1.5
	if _age > LASTS + 1.0:
		queue_free()
		return
	_wait -= delta
	if _wait > 0.0 or _age > LASTS:
		return
	_wait = CHECK_EVERY
	for victim in Blast.people(get_tree()):
		if victim.global_position.distance_to(global_position) > RADIUS:
			continue
		var id := victim.get_instance_id()
		_breathed[id] = _breathed.get(id, 0.0) + CHECK_EVERY
		if _breathed[id] < TAKES:
			continue
		if victim is Officer:
			if not victim.gas_proof:
				victim.put_to_sleep()
				_be_seen()
		elif victim is Civilian:
			victim.knock_out(Heat.new_crime_id())
			_be_seen()
		elif victim.has_method(&"doze"):
			victim.doze()


## Anyone outside the cloud who sees someone drop in it reports an assault.
func _be_seen() -> void:
	if _crime_id == 0:
		_crime_id = Heat.new_crime_id()
	for witness: Node3D in get_tree().get_nodes_in_group(&"witnesses"):
		if witness.has_method(&"witness_at") and not witness.is_queued_for_deletion() \
				and witness.global_position.distance_to(global_position) > RADIUS:
			witness.witness_at(&"assault", _crime_id, global_position + Vector3.UP)
