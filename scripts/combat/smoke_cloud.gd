class_name SmokeCloud
extends Node3D
## A cloud that nobody can see through. Everything in the game that looks
## for the player asks `blocks` as well as looking for a wall in the way.

const RADIUS := 5.5
const LASTS := 14.0
const GROWS := 1.2
const FADES := 2.0
const COLOR := Color(0.78, 0.8, 0.8, 0.42)

static var _clouds: Array[SmokeCloud] = []

var _age := 0.0
var _puffs: CPUParticles3D


## True if a cloud lies on the line between two points.
static func blocks(from: Vector3, to: Vector3) -> bool:
	for cloud in _clouds:
		var middle := cloud.global_position + Vector3.UP * 1.5
		if Geometry3D.get_closest_point_to_segment(middle, from, to).distance_to(middle) < cloud._reach():
			return true
	return false


func _enter_tree() -> void:
	_clouds.append(self)


func _exit_tree() -> void:
	_clouds.erase(self)


func _ready() -> void:
	_puffs = CPUParticles3D.new()
	_puffs.amount = 70
	_puffs.lifetime = 3.0
	_puffs.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_puffs.emission_sphere_radius = RADIUS * 0.75
	_puffs.position.y = 1.4
	_puffs.direction = Vector3.UP
	_puffs.spread = 180.0
	_puffs.initial_velocity_min = 0.2
	_puffs.initial_velocity_max = 0.9
	_puffs.gravity = Vector3(0, 0.15, 0)
	_puffs.angle_max = 360.0
	_puffs.scale_amount_min = 2.4
	_puffs.scale_amount_max = 4.2
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(COLOR, 0.0), COLOR, COLOR, Color(COLOR, 0.0)])
	_puffs.color_ramp = fade
	var quad := QuadMesh.new()
	quad.material = soft_material()
	_puffs.mesh = quad
	add_child(_puffs)
	Sfx.play_at(&"hiss", global_position, 4.0)


func _process(delta: float) -> void:
	_age += delta
	_puffs.emitting = _age < LASTS - FADES
	if _age > LASTS + 1.0:
		queue_free()


## How far from the middle the smoke is thick enough to hide in just now.
func _reach() -> float:
	return RADIUS * clampf(_age / GROWS, 0.0, 1.0) * clampf((LASTS - _age) / FADES, 0.0, 1.0) * 0.85


## What a puff of smoke or a flame is drawn with: a soft blot that always
## faces the camera and takes the colour of its particle.
## A glowing one adds its light to what is behind it.
static func soft_material(color := Color.WHITE, glowing := false) -> StandardMaterial3D:
	var soft := StandardMaterial3D.new()
	soft.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	soft.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if glowing:
		soft.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		soft.render_priority = 1  # Fire shows through its own smoke.
	soft.vertex_color_use_as_albedo = true
	soft.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	soft.billboard_keep_scale = true
	soft.albedo_color = color
	soft.albedo_texture = _round()
	return soft


## A soft round blot, for one puff.
static func _round() -> Texture2D:
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = ramp
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.width = 64
	texture.height = 64
	return texture
