class_name CharacterModel
extends Node3D
## An animated character model. The owner says how fast it is moving and
## when it does something; this picks the animation.

const SCENES := {
	&"player": "res://assets/characters/Rogue_Hooded.glb",
	&"civilian": "res://assets/characters/Rogue.glb",
	&"civilian_b": "res://assets/characters/Barbarian.glb",
	&"police": "res://assets/characters/Knight.glb",
}
const GUN_SCENE := "res://assets/weapons/blaster.glb"
## The models are about 2.4 units tall with their feet on the ground.
const MODEL_SCALE := 0.72
const WALK_SPEED := 0.3
const RUN_SPEED := 5.0
const BLEND := 0.15
const LOOPS: Array[StringName] = [&"Idle", &"Walking_A", &"Running_A", &"Lie_Idle", &"1H_Ranged_Aiming"]

var _player: AnimationPlayer
var _gun: Node3D
var _action_left := 0.0
var _aiming := false
var _down := false


static func create(kind: StringName, tint := Color.WHITE) -> CharacterModel:
	var model := CharacterModel.new()
	model.name = "Model"
	var scene: Node3D = (load(SCENES[kind]) as PackedScene).instantiate()
	# The models face +Z; everything in the game faces -Z.
	scene.rotation.y = PI
	scene.scale = Vector3.ONE * MODEL_SCALE
	model.add_child(scene)
	model._player = scene.find_children("*", "AnimationPlayer", true, false)[0]
	for loop in LOOPS:
		model._player.get_animation(loop).loop_mode = Animation.LOOP_LINEAR
	# The pack's medieval hand props and capes do not belong in this city.
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	for slot in ["handslot_l", "handslot_r", "chest", "head"]:
		var attachment := skeleton.get_node_or_null(slot)
		if attachment != null:
			for prop: Node3D in attachment.get_children():
				prop.visible = false
	var hand := skeleton.get_node_or_null("handslot_r")
	if hand != null:
		model._gun = (load(GUN_SCENE) as PackedScene).instantiate()
		model._gun.scale = Vector3.ONE * 0.45
		model._gun.visible = false
		hand.add_child(model._gun)
	if tint != Color.WHITE:
		model.tint(tint)
	model._player.play(&"Idle")
	return model


## The tint that gives a model the look of clothes of `color`.
static func outfit(color: Color) -> Color:
	return color.lerp(Color.WHITE, 0.45)


## Colours the whole model, so uniforms and outfits can differ.
func tint(color: Color) -> void:
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		if _gun != null and _gun.is_ancestor_of(mesh):
			continue
		for surface in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(surface) as BaseMaterial3D
			if base == null:
				continue
			var material: BaseMaterial3D = base.duplicate()
			material.albedo_color = color
			mesh.set_surface_override_material(surface, material)


## Shows or hides the gun in the right hand.
func hold_gun(held: bool) -> void:
	if _gun != null:
		_gun.visible = held


## Call every frame with the speed over the ground.
func move(speed: float, delta: float, aiming := false) -> void:
	_aiming = aiming
	if _down:
		return
	if _action_left > 0.0:
		_action_left -= delta
		return
	var wanted := &"Idle"
	if speed > RUN_SPEED:
		wanted = &"Running_A"
	elif speed > WALK_SPEED:
		wanted = &"Walking_A"
	elif aiming:
		wanted = &"1H_Ranged_Aiming"
	if _player.current_animation != wanted:
		_player.play(wanted, BLEND)


## Plays a one-off action over the walking and standing animations.
func act(animation: StringName, speed := 1.0) -> void:
	if _down:
		return
	_player.play(animation, BLEND * 0.5, speed)
	_player.seek(0.0)
	_action_left = _player.get_animation(animation).length / speed


func shoot() -> void:
	act(&"1H_Ranged_Shoot", 2.0)


func reload(seconds: float) -> void:
	act(&"1H_Ranged_Reload", _player.get_animation(&"1H_Ranged_Reload").length / maxf(seconds, 0.1))


func punch() -> void:
	act(&"Unarmed_Melee_Attack_Punch_A", 1.6)


func flinch() -> void:
	act(&"Hit_A", 1.5)


## Lies flat and still, as a body does.
func lie_down() -> void:
	_down = true
	_player.play(&"Lie_Idle")
