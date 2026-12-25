class_name CharacterModel
extends Node3D
## An animated character model. The owner says how fast it is moving and
## when it does something; this picks the animation.
##
## Bodies, hair and animations are Quaternius's Universal Base Characters
## and Universal Animation Library. They share one skeleton, so every body
## plays every animation; a few more clips come from the second library (see
## tools/pick_animations.py). The bodies come undressed, so a shader paints
## clothes onto the skin through a mask (see tools/make_clothes_masks.py).

const FOLDER := "res://assets/people/"
const ANIMATIONS := FOLDER + "animations.glb"
const MORE_ANIMATIONS := FOLDER + "animations_2.glb"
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
const LOOPS: Array[StringName] = [
	&"Idle", &"Walk", &"Jog_Fwd", &"Sprint", &"Crouch_Idle", &"Crouch_Fwd", &"Pistol_Idle", &"Pistol_Aim_Neutral",
	&"Jump", &"Interact", &"Idle_Talking", &"Walk_Formal", &"Slide", &"Carry", &"Phone",
]
## Made from the standing pose, as no clip has the hands up.
const HANDS_UP := &"Hands_Up"
## What the legs can be doing. One of these is always playing.
const LEGS: Array[StringName] = [
	&"Idle", &"Walk", &"Jog_Fwd", &"Sprint", &"Crouch_Idle", &"Crouch_Fwd", &"Jump", &"Death01",
	&"Idle_Talking", &"Walk_Formal", &"Slide",
]
## How a gun sits in the right hand.
const GUN_ROTATION := Vector3(0.0, PI / 2, 0.0)
const GUN_OFFSET := Vector3(0.0, 0.1, 0.0)
const PHONE_SIZE := Vector3(0.02, 0.15, 0.075)
const PHONE_OFFSET := Vector3(0.0, 0.1, 0.03)
const PUNCHES: Array[StringName] = [&"Punch_Cross", &"Punch_Jab", &"Punch_Hook"]
const WALK_SPEED := 0.3
const RUN_SPEED := 3.2
const SPRINT_SPEED := 7.0
const BLEND := 0.2
## Seconds to raise or lower the arms.
const POSE_TIME := 0.18
## Speeds the jog and sprint animations were made for.
const JOG_PACE := 4.0
## How much faster than the animation was made a body drops.
const FALL_SPEED := 1.4
const SPRINT_PACE := 7.5
## Walking pace the walk animation was made for, in metres a second.
const WALK_PACE := 1.5

## What this figure does standing still and at a walk. The owner can
## swap these, for someone talking or an officer's measured walk.
var idle := &"Idle"
var walk := &"Walk"
## Both arms out in front, under something heavy.
var carrying := false
## Sliding along the ground out of a sprint.
var sliding := false
## A phone held to the ear.
var phoning := false

var _tree: AnimationTree
var _skeleton: Skeleton3D
var _pose_clip: AnimationNodeAnimation
var _upper_clip: AnimationNodeAnimation
var _body_clip: AnimationNodeAnimation
## What the legs are doing now: one of LEGS.
var _legs := &"Idle"
## How far the arms are raised into their pose, from 0 to 1.
var _pose := 0.0
var _head := false
var _fall_left := 0.0
var _gun: Node3D
var _gun_id := &""
var _hand: Node3D
var _clothes: Array[ShaderMaterial] = []
## Uniforms are one colour from the collar to the ankle.
var _uniform := false
var _down := false
var _punch := 0
var _phone: Node3D
var _face: MeshInstance3D

static var _library: AnimationLibrary
## Tracks of the bones from the spine up.
static var _upper_body: Array[NodePath] = []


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
	model._skeleton = skeleton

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
		var more: Node = (load(MORE_ANIMATIONS) as PackedScene).instantiate()
		var more_player: AnimationPlayer = more.find_children("*", "AnimationPlayer", true, false)[0]
		var extra := more_player.get_animation_library(&"")
		for animation in extra.get_animation_list():
			_library.add_animation(animation, extra.get_animation(animation))
		more.free()
		for animation in LOOPS:
			_library.get_animation(animation).loop_mode = Animation.LOOP_LINEAR
		source.free()
		_library.add_animation(HANDS_UP, _hands_up_pose(skeleton))
		# Everything from the first spine bone up counts as the upper body.
		var spine := -1
		for bone in skeleton.get_bone_count():
			if skeleton.get_bone_name(bone).to_lower().contains("spine"):
				spine = bone
				break
		var idle := _library.get_animation(&"Idle")
		for track in idle.get_track_count():
			var path := idle.track_get_path(track)
			var bone := skeleton.find_bone(path.get_concatenated_subnames())
			while bone > spine and spine >= 0:
				bone = skeleton.get_bone_parent(bone)
			if bone == spine and spine >= 0:
				_upper_body.append(path)
	model._build_tree(scene)

	model._uniform = kind == &"police"
	model.tint(tint if tint != Color.WHITE else DEFAULT_SHIRT)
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


## Shows or hides a gun, or something to swing, in the right hand. `weapon` is an item id.
func hold_gun(held: bool, weapon := &"pistol") -> void:
	if held and weapon != _gun_id:
		if _gun != null:
			_gun.queue_free()
		_gun_id = weapon
		_gun = Arms.model(weapon)
		_hand.add_child(_gun)
	if _gun != null:
		_gun.visible = held


## The animations are mixed by a tree, so that the legs and the arms can
## do different things:
##
##   legs (standing, walking, running, crouching, in the air, dead)
##     -> arms held in a pose over the top (gun ready, aiming, working)
##     -> a one-off upper body action (shot, reload, punch, flinch)
##     -> a one-off whole body action (take-off, landing, roll)
func _build_tree(scene: Node3D) -> void:
	var root := AnimationNodeBlendTree.new()
	var legs := AnimationNodeTransition.new()
	legs.xfade_time = BLEND
	root.add_node(&"legs", legs)
	for i in LEGS.size():
		var clip := AnimationNodeAnimation.new()
		clip.animation = LEGS[i]
		root.add_node(LEGS[i], clip)
		legs.add_input(LEGS[i])
		root.connect_node(&"legs", i, LEGS[i])
	root.add_node(&"pace", AnimationNodeTimeScale.new())
	root.connect_node(&"pace", 0, &"legs")

	_pose_clip = AnimationNodeAnimation.new()
	_pose_clip.animation = &"Pistol_Idle"
	root.add_node(&"pose_clip", _pose_clip)
	var pose := AnimationNodeBlend2.new()
	_filter_upper_body(pose)
	root.add_node(&"pose", pose)
	root.connect_node(&"pose", 0, &"pace")
	root.connect_node(&"pose", 1, &"pose_clip")

	_upper_clip = AnimationNodeAnimation.new()
	_upper_clip.animation = &"Pistol_Shoot"
	root.add_node(&"upper_clip", _upper_clip)
	root.add_node(&"upper_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"upper_speed", 0, &"upper_clip")
	var upper := AnimationNodeOneShot.new()
	upper.fadein_time = 0.06
	upper.fadeout_time = 0.18
	_filter_upper_body(upper)
	root.add_node(&"upper", upper)
	root.connect_node(&"upper", 0, &"pose")
	root.connect_node(&"upper", 1, &"upper_speed")

	_body_clip = AnimationNodeAnimation.new()
	_body_clip.animation = &"Jump_Land"
	root.add_node(&"body_clip", _body_clip)
	root.add_node(&"body_speed", AnimationNodeTimeScale.new())
	root.connect_node(&"body_speed", 0, &"body_clip")
	var body := AnimationNodeOneShot.new()
	body.fadein_time = 0.08
	body.fadeout_time = 0.2
	root.add_node(&"body", body)
	root.connect_node(&"body", 0, &"upper")
	root.connect_node(&"body", 1, &"body_speed")
	root.connect_node(&"output", 0, &"body")

	_tree = AnimationTree.new()
	_tree.name = "Animation"
	scene.add_child(_tree)
	_tree.add_animation_library(&"", _library)
	_tree.tree_root = root
	_tree.active = true
	# Start in the standing pose; without this, someone who never moves
	# never asks for an animation and holds the model's rest pose.
	_tree.set(&"parameters/legs/transition_request", String(_legs))


func _filter_upper_body(node: AnimationNode) -> void:
	node.filter_enabled = true
	for path in _upper_body:
		node.set_filter_path(path, true)


## Call every frame with the speed over the ground. `armed` holds a gun
## ready, `aiming` points it, `airborne` is off the ground and `working`
## has the hands busy with something in front. `surrendering` puts them up.
func move(
	speed: float, delta: float, armed := false, crouching := false, airborne := false, aiming := false,
	working := false, surrendering := false
) -> void:
	if _down:
		return
	var wanted := idle
	var pace := 1.0
	if airborne:
		wanted = &"Jump"
	elif sliding:
		wanted = &"Slide"
	elif crouching:
		wanted = &"Crouch_Fwd" if speed > WALK_SPEED else &"Crouch_Idle"
	elif speed > SPRINT_SPEED:
		wanted = &"Sprint"
		pace = clampf(speed / SPRINT_PACE, 0.9, 1.3)
	elif speed > RUN_SPEED:
		wanted = &"Jog_Fwd"
		pace = clampf(speed / JOG_PACE, 0.8, 1.5)
	elif speed > WALK_SPEED:
		wanted = walk
		pace = clampf(speed / WALK_PACE, 0.7, 1.6)
	_stand(wanted)
	_tree.set(&"parameters/pace/scale", pace)

	# The arms come up over whatever the legs are doing.
	var pose := &""
	if surrendering:
		pose = HANDS_UP
	elif carrying:
		pose = &"Carry"
	elif working:
		pose = &"Interact"
	elif aiming:
		pose = &"Pistol_Aim_Neutral"
	elif armed and wanted != &"Sprint":
		pose = &"Pistol_Idle"
	elif phoning:
		pose = &"Phone"
	_show_phone(pose == &"Phone")
	if pose != &"" and _pose_clip.animation != pose:
		_pose_clip.animation = pose
	_pose = move_toward(_pose, 1.0 if pose != &"" else 0.0, delta / POSE_TIME)
	_tree.set(&"parameters/pose/blend_amount", _pose)


func _show_phone(shown: bool) -> void:
	if shown and _phone == null:
		_phone = MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = PHONE_SIZE
		(_phone as MeshInstance3D).mesh = box
		var case := StandardMaterial3D.new()
		case.albedo_color = Color(0.05, 0.05, 0.06)
		case.roughness = 0.3
		(_phone as MeshInstance3D).material_override = case
		var hand := BoneAttachment3D.new()
		hand.bone_name = "hand_r"
		_skeleton.add_child(hand)
		hand.add_child(_phone)
		_phone.position = PHONE_OFFSET
	if _phone != null:
		_phone.visible = shown


func _stand(animation: StringName) -> void:
	if animation != _legs:
		_legs = animation
		_tree.set(&"parameters/legs/transition_request", String(animation))


## Plays a one-off action with the arms and chest while the legs carry on.
func act(animation: StringName, speed := 1.0) -> void:
	if _down:
		return
	_upper_clip.animation = animation
	_tree.set(&"parameters/upper_speed/scale", speed)
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Plays a one-off action with the whole body.
func act_fully(animation: StringName, speed := 1.0) -> void:
	if _down:
		return
	_body_clip.animation = animation
	_tree.set(&"parameters/body_speed/scale", speed)
	_tree.set(&"parameters/body/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)


## Someone standing with their hands by their head: the standing pose with
## the arms turned to point up.
static func _hands_up_pose(skeleton: Skeleton3D) -> Animation:
	var pose: Animation = _library.get_animation(&"Idle").duplicate(true)
	for side: String in ["l", "r"]:
		var out := 1.0 if side == "l" else -1.0
		var ways := {
			"upperarm_": Vector3(out * 0.9, 0.25, 0.25).normalized(),
			"lowerarm_": Vector3(out * 0.1, 1.0, 0.15).normalized(),
		}
		var turned := {}
		for part: String in ["upperarm_", "lowerarm_"]:
			var bone := skeleton.find_bone(part + side)
			var parent := skeleton.get_bone_parent(bone)
			var above: Quaternion = turned.get(parent, _posed(pose, skeleton, parent))
			# The bones run along their own +Y, down to the next joint.
			var now := above * _track_turn(pose, skeleton, bone)
			var wanted := Quaternion(now * Vector3.UP, ways[part]) * now
			turned[bone] = wanted
			var track := _turn_track(pose, bone, skeleton)
			while pose.track_get_key_count(track) > 0:
				pose.track_remove_key(track, 0)
			pose.rotation_track_insert_key(track, 0.0, above.inverse() * wanted)
	return pose


## Which way a bone is turned in the figure's space at the start of a clip.
static func _posed(clip: Animation, skeleton: Skeleton3D, bone: int) -> Quaternion:
	var turn := Quaternion.IDENTITY
	while bone >= 0:
		turn = _track_turn(clip, skeleton, bone) * turn
		bone = skeleton.get_bone_parent(bone)
	return turn


static func _track_turn(clip: Animation, skeleton: Skeleton3D, bone: int) -> Quaternion:
	var track := _turn_track(clip, bone, skeleton)
	if track < 0:
		return skeleton.get_bone_rest(bone).basis.get_rotation_quaternion()
	return clip.rotation_track_interpolate(track, 0.0)


static func _turn_track(clip: Animation, bone: int, skeleton: Skeleton3D) -> int:
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_ROTATION_3D and \
				clip.track_get_path(track).get_concatenated_subnames() == skeleton.get_bone_name(bone):
			return track
	return -1


## Puts a cloth over the nose and mouth, or takes it away.
func cover_face(covered: bool, color := Color.BLACK) -> void:
	if covered and _face == null:
		var head := BoneAttachment3D.new()
		head.bone_name = "Head"
		_skeleton.add_child(head)
		_face = MeshInstance3D.new()
		_face.mesh = _bandana()
		var cloth := StandardMaterial3D.new()
		cloth.roughness = 1.0
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		_face.material_override = cloth
		# Made where it sits on a standing figure, like the hair.
		_face.transform = _skeleton.get_bone_global_rest(_skeleton.find_bone("Head")).affine_inverse()
		head.add_child(_face)
	if _face != null:
		_face.visible = covered
		if covered:
			(_face.material_override as StandardMaterial3D).albedo_color = color


static var _bandana_mesh: ArrayMesh

## A cloth tied round the head under the eyes. It hangs to a point over the
## chin in front and is only a band behind.
static func _bandana() -> ArrayMesh:
	if _bandana_mesh != null:
		return _bandana_mesh
	const AROUND := 24
	# Each ring: height in front, height behind, half width, front, back.
	const RINGS: Array = [
		[1.679, 1.679, 0.094, 0.112, 0.108],
		[1.655, 1.668, 0.091, 0.126, 0.108],
		[1.610, 1.655, 0.087, 0.112, 0.106],
		[1.535, 1.645, 0.080, 0.090, 0.102],
	]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring: Array in RINGS:
		for step in AROUND:
			var turn := TAU * step / AROUND
			var ahead := cos(turn)
			var front := smoothstep(-0.2, 0.9, ahead)
			tool.add_vertex(Vector3(sin(turn) * ring[2], lerpf(ring[1], ring[0], front),
				ahead * (ring[3] if ahead > 0.0 else ring[4])))
	for ring in RINGS.size() - 1:
		for step in AROUND:
			var a := ring * AROUND + step
			var b := ring * AROUND + (step + 1) % AROUND
			for index: int in [a, b, a + AROUND, b, b + AROUND, a + AROUND]:
				tool.add_index(index)
	tool.generate_normals()
	_bandana_mesh = tool.commit()
	return _bandana_mesh


func shoot() -> void:
	act(&"Pistol_Shoot", 2.0)


func reload(seconds: float) -> void:
	act(&"Pistol_Reload", _library.get_animation(&"Pistol_Reload").length / maxf(seconds, 0.1))


func punch() -> void:
	_punch = (_punch + 1) % PUNCHES.size()
	act(PUNCHES[_punch], 1.6)


## A swing of something held in the fist, in about `seconds`.
func swing(seconds: float) -> void:
	act(&"Sword_Attack", _library.get_animation(&"Sword_Attack").length / maxf(seconds, 0.2))


## Something thrown overarm.
func throw() -> void:
	act(&"Throw", 1.3)


func flinch() -> void:
	_head = not _head
	act(&"Hit_Head" if _head else &"Hit_Chest", 1.5)


func jump() -> void:
	act_fully(&"Jump_Start", 1.6)


## Coming back to the ground: a roll after a long drop, a crouch otherwise.
func land(hard: bool) -> void:
	act_fully(&"Roll" if hard else &"Jump_Land", 1.3 if hard else 1.5)


## Up over an edge, or across a low barrier, in `seconds`.
func climb(seconds: float) -> void:
	act_fully(&"Climb_Up", _library.get_animation(&"Climb_Up").length / maxf(seconds, 0.1))


## Thrown onto their back by a blow from in front, then up again. Returns
## the seconds it takes.
func knock_down() -> float:
	act_fully(&"Knocked_Down")
	return _library.get_animation(&"Knocked_Down").length


## Reaching out to take or use something.
func reach() -> void:
	act(&"PickUp_Table", 1.6)


## Falls to the ground and lies still, as a body does. With `instant`
## the figure is already lying there.
## Lets the body fall as a ragdoll, moving at `velocity`. Returns the body
## at the hips, to follow where the person ends up.
func go_limp(velocity: Vector3) -> PhysicalBone3D:
	_down = true
	# Stand as they stood a moment ago, then let go.
	_tree.advance(0.0)
	_tree.active = false
	return Ragdoll.start(_skeleton, velocity)


## Ends the ragdoll and lays the body out flat where it is put.
func stiffen() -> void:
	Ragdoll.stop(_skeleton)
	_tree.active = true
	lie_down(true)


func lie_down(instant := false) -> void:
	_down = true
	_tree.set(&"parameters/upper/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/body/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_ABORT)
	_tree.set(&"parameters/pose/blend_amount", 0.0)
	_tree.set(&"parameters/pace/scale", 1.0)
	_stand(&"Death01")
	var fall := _library.get_animation(&"Death01").length + BLEND
	if instant:
		_tree.advance(0.0)
		_tree.advance(fall)
		_tree.active = false
	else:
		_tree.set(&"parameters/pace/scale", FALL_SPEED)
		_fall_left = fall / FALL_SPEED


func _process(delta: float) -> void:
	# Once a falling body has come to rest there is nothing left to animate.
	if _fall_left > 0.0:
		_fall_left -= delta
		if _fall_left <= 0.0:
			_tree.active = false
