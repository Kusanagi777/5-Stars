class_name CharacterModel
extends Node3D
## An animated character model. The owner says how fast it is moving and
## when it does something; this picks the animation.
##
## Bodies, hair and animations are Quaternius's Universal Base Characters
## and Universal Animation Library. They share one skeleton, so every body
## plays every animation. The bodies come undressed, so a shader paints
## clothes onto the skin through a mask (see tools/make_clothes_masks.py).

const FOLDER := "res://assets/people/"
const ANIMATIONS := FOLDER + "animations.glb"
## What each kind of person looks like. `skins` and `hair` are picked from
## by the colour of their clothes, so the same person always looks the same.
const KINDS := {
	&"player": {"body": "Superhero_Male_FullBody", "skins": ["T_Superhero_Male_Ligh"], "hair": ["Hair_SimpleParted"]},
	&"civilian": {
		"body": "Superhero_Male_FullBody", "skins": ["T_Superhero_Male_Dark", "T_Superhero_Male_Ligh"],
		"hair": ["Hair_Buzzed", "Hair_SimpleParted", "Hair_Beard", ""],
	},
	&"civilian_b": {
		"body": "Superhero_Female_FullBody",
		"skins": ["T_Superhero_Female_Dark_BaseColor", "T_Superhero_Female_Light_BaseColor"],
		"hair": ["Hair_Long", "Hair_Buns", "Hair_Long"],
	},
	&"police": {"body": "Superhero_Male_FullBody", "skins": ["T_Superhero_Male_Ligh", "T_Superhero_Male_Dark"], "hair": ["Hair_Buzzed"]},
}
const HAIR_COLORS: Array[Color] = [
	Color(0.12, 0.09, 0.07), Color(0.32, 0.2, 0.11), Color(0.62, 0.48, 0.26), Color(0.45, 0.45, 0.45), Color(0.4, 0.14, 0.08),
]
const CLOTHES_SHADER := FOLDER + "clothed.gdshader"
const TROUSERS: Array[Color] = [
	Color(0.13, 0.17, 0.3), Color(0.1, 0.1, 0.11), Color(0.42, 0.36, 0.26), Color(0.25, 0.26, 0.28), Color(0.2, 0.24, 0.36),
]
const SHOES: Array[Color] = [Color(0.07, 0.06, 0.06), Color(0.3, 0.2, 0.12), Color(0.85, 0.85, 0.85)]
const DEFAULT_SHIRT := Color(0.75, 0.75, 0.72)
## Gun models, cut from the Asimov Weapon Pack by tools/extract_weapons.gd.
const GUNS := {
	&"pistol": "pistol", &"silenced_pistol": "compact_pistol", &"tranquilliser": "compact_pistol",
	&"shotgun": "shotgun", &"rifle": "rifle", &"smg": "smg",
}
const GUN_FOLDER := "res://assets/weapons/"
const LOOPS: Array[StringName] = [&"Idle", &"Walk", &"Jog_Fwd", &"Sprint", &"Crouch_Idle", &"Crouch_Fwd", &"Pistol_Idle"]
## How a gun sits in the right hand.
const GUN_ROTATION := Vector3(0.0, PI / 2, 0.0)
const GUN_OFFSET := Vector3(0.0, 0.1, 0.0)
const WALK_SPEED := 0.3
const RUN_SPEED := 3.2
const SPRINT_SPEED := 7.0
const BLEND := 0.15
## Walking pace the walk animation was made for, in metres a second.
const WALK_PACE := 1.5

var _player: AnimationPlayer
var _gun: Node3D
var _gun_id := &""
var _hand: Node3D
var _clothes: Array[ShaderMaterial] = []
## Uniforms are one colour from the collar to the ankle.
var _uniform := false
var _action_left := 0.0
var _aiming := false
var _down := false
var _jab := false

static var _library: AnimationLibrary


static func create(kind: StringName, tint := Color.WHITE) -> CharacterModel:
	var model := CharacterModel.new()
	model.name = "Model"
	var look: Dictionary = KINDS[kind]
	# The same clothes always go with the same face and hair.
	var pick := absi(hash(tint.to_html()))
	var scene: Node3D = (load(FOLDER + look["body"] + ".gltf") as PackedScene).instantiate()
	# The models face +Z; everything in the game faces -Z.
	scene.rotation.y = PI
	model.add_child(scene)
	var skeleton: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]

	var skins: Array = look["skins"]
	var skin: Texture2D = load(FOLDER + skins[pick % skins.size()] + ".png")
	for mesh: MeshInstance3D in skeleton.find_children("*", "MeshInstance3D", true, false):
		for surface in mesh.mesh.get_surface_count():
			var base := mesh.get_active_material(surface) as BaseMaterial3D
			if base == null:
				continue
			if base.resource_name.begins_with("MI_Superhero"):
				var material := ShaderMaterial.new()
				material.shader = load(CLOTHES_SHADER)
				material.set_shader_parameter(&"skin", skin)
				material.set_shader_parameter(&"clothes", load(FOLDER + (look["body"] as String).replace("_FullBody", "_Clothes") + ".png"))
				material.set_shader_parameter(&"trousers", TROUSERS[(pick / 5) % TROUSERS.size()])
				material.set_shader_parameter(&"shoes", SHOES[(pick / 11) % SHOES.size()])
				material.set_shader_parameter(&"long_sleeves", 1.0 if kind == &"police" or (pick / 13) % 2 == 0 else 0.0)
				mesh.set_surface_override_material(surface, material)
				model._clothes.append(material)
			elif base.resource_name.begins_with("MI_Hair"):
				mesh.set_surface_override_material(surface, _hair_material(base, pick))

	var styles: Array = look["hair"]
	var style: String = styles[(pick / 7) % styles.size()]
	if style != "":
		var head := BoneAttachment3D.new()
		head.bone_name = "Head"
		skeleton.add_child(head)
		var hair: Node3D = (load(FOLDER + style + ".gltf") as PackedScene).instantiate()
		# Hair is modelled where it sits on a standing figure.
		hair.transform = skeleton.get_bone_global_rest(skeleton.find_bone("Head")).affine_inverse()
		head.add_child(hair)
		for mesh: MeshInstance3D in hair.find_children("*", "MeshInstance3D", true, false):
			var base := mesh.get_active_material(0) as BaseMaterial3D
			if base != null:
				mesh.set_surface_override_material(0, _hair_material(base, pick))

	var hand := BoneAttachment3D.new()
	hand.bone_name = "hand_r"
	skeleton.add_child(hand)
	model._hand = Node3D.new()
	model._hand.rotation = GUN_ROTATION
	model._hand.position = GUN_OFFSET
	hand.add_child(model._hand)

	if _library == null:
		var source: Node = (load(ANIMATIONS) as PackedScene).instantiate()
		var source_player: AnimationPlayer = source.find_children("*", "AnimationPlayer", true, false)[0]
		_library = source_player.get_animation_library(&"")
		for animation in LOOPS:
			_library.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
		source.free()
	model._player = AnimationPlayer.new()
	scene.add_child(model._player)
	model._player.add_animation_library(&"", _library)

	model._uniform = kind == &"police"
	model.tint(tint if tint != Color.WHITE else DEFAULT_SHIRT)
	model._player.play(&"Idle")
	return model


static func _hair_material(base: BaseMaterial3D, pick: int) -> BaseMaterial3D:
	var material: BaseMaterial3D = base.duplicate()
	material.albedo_color = HAIR_COLORS[(pick / 3) % HAIR_COLORS.size()]
	return material


## The tint that gives a model the look of clothes of `color`.
static func outfit(color: Color) -> Color:
	return color.lerp(Color.WHITE, 0.15)


## Colours the shirt, or the whole uniform, so outfits can differ.
func tint(color: Color) -> void:
	for material in _clothes:
		material.set_shader_parameter(&"shirt", color)
		if _uniform:
			material.set_shader_parameter(&"trousers", color.darkened(0.15))
			material.set_shader_parameter(&"shoes", SHOES[0])


## Shows or hides a gun in the right hand. `weapon` is an item id.
func hold_gun(held: bool, weapon := &"pistol") -> void:
	if held and weapon != _gun_id:
		if _gun != null:
			_gun.queue_free()
		_gun_id = weapon
		_gun = (load(GUN_FOLDER + GUNS.get(weapon, "pistol") + ".scn") as PackedScene).instantiate()
		_hand.add_child(_gun)
	if _gun != null:
		_gun.visible = held


## Call every frame with the speed over the ground.
func move(speed: float, delta: float, aiming := false, crouching := false) -> void:
	_aiming = aiming
	if _down:
		return
	if _action_left > 0.0:
		_action_left -= delta
		return
	var wanted := &"Idle"
	var pace := 1.0
	if crouching:
		wanted = &"Crouch_Fwd" if speed > WALK_SPEED else &"Crouch_Idle"
	elif speed > SPRINT_SPEED:
		wanted = &"Sprint"
	elif speed > RUN_SPEED:
		wanted = &"Jog_Fwd"
	elif speed > WALK_SPEED:
		wanted = &"Walk"
		pace = clampf(speed / WALK_PACE, 0.7, 1.6)
	elif aiming:
		wanted = &"Pistol_Idle"
	if _player.current_animation != wanted:
		_player.play(wanted, BLEND)
	_player.speed_scale = pace


## Plays a one-off action over the walking and standing animations.
func act(animation: StringName, speed := 1.0) -> void:
	if _down:
		return
	_player.speed_scale = 1.0
	_player.play(animation, BLEND * 0.5, speed)
	_player.seek(0.0)
	_action_left = _player.get_animation(animation).length / speed


func shoot() -> void:
	act(&"Pistol_Shoot", 2.0)


func reload(seconds: float) -> void:
	act(&"Pistol_Reload", _player.get_animation(&"Pistol_Reload").length / maxf(seconds, 0.1))


func punch() -> void:
	_jab = not _jab
	act(&"Punch_Jab" if _jab else &"Punch_Cross", 1.6)


func flinch() -> void:
	act(&"Hit_Chest", 1.5)


## Lies flat and still, as a body does.
func lie_down() -> void:
	_down = true
	_player.speed_scale = 1.0
	_player.play(&"Death01")
	_player.seek(_player.get_animation(&"Death01").length, true)
	_player.pause()
