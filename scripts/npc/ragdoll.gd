class_name Ragdoll
## Turns a character's skeleton into a ragdoll: a capsule on each main bone,
## jointed to the one above, falling and tumbling under physics. Built in
## code the same way the editor's "Create Physical Skeleton" does it.

## Each bone given a body: [bone, length in metres (0 for as far as its
## first child bone), radius, mass in kilograms, how far its joint bends in
## degrees].
const BONES := [
	[&"pelvis", 0.22, 0.13, 14.0, 0.0],
	[&"spine_03", 0.0, 0.14, 18.0, 30.0],
	[&"Head", 0.16, 0.1, 5.0, 35.0],
	[&"upperarm_l", 0.0, 0.05, 2.5, 80.0], [&"lowerarm_l", 0.0, 0.04, 1.8, 70.0],
	[&"upperarm_r", 0.0, 0.05, 2.5, 80.0], [&"lowerarm_r", 0.0, 0.04, 1.8, 70.0],
	[&"thigh_l", 0.0, 0.08, 8.0, 60.0], [&"calf_l", 0.0, 0.06, 4.5, 65.0],
	[&"thigh_r", 0.0, 0.08, 8.0, 60.0], [&"calf_r", 0.0, 0.06, 4.5, 65.0],
]
## A ragdoll never moves faster than this, whatever hit it.
const TOP_SPEED := 22.0


## Adds the bodies to a skeleton and lets go of it, moving at `velocity`
## with the upper body thrown a little harder so it tumbles. Returns the
## body at the hips, which is where the person now is.
static func start(skeleton: Skeleton3D, velocity: Vector3) -> PhysicalBone3D:
	var simulator := PhysicalBoneSimulator3D.new()
	simulator.name = "Ragdoll"
	skeleton.add_child(simulator)
	var hips: PhysicalBone3D = null
	var bodies: Array[PhysicalBone3D] = []
	for entry: Array in BONES:
		var bone := skeleton.find_bone(entry[0])
		if bone < 0:
			continue
		# Along the bone toward its first child, or the way its parent
		# points if it has none.
		var reach := Vector3.UP * 0.1
		var children := skeleton.get_bone_children(bone)
		if not children.is_empty():
			reach = skeleton.get_bone_rest(children[0]).origin
		var length: float = entry[1] if entry[1] > 0.0 else reach.length()
		var radius: float = entry[2]
		var shape := CapsuleShape3D.new()
		shape.radius = radius
		shape.height = maxf(length, radius * 2.0)
		var collision := CollisionShape3D.new()
		collision.shape = shape
		# A capsule stands along Y; the body's own axis is Z.
		collision.transform.basis = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		var body := PhysicalBone3D.new()
		body.name = "Ragdoll_%s" % entry[0]
		body.bone_name = entry[0]
		var up := Vector3.UP if not Vector3.UP.cross(reach).is_zero_approx() else Vector3.BACK
		var offset := Transform3D(Basis.looking_at(reach, up), Vector3.ZERO)
		offset.origin = offset.basis * Vector3(0, 0, -length / 2.0)
		body.body_offset = offset
		body.joint_offset = Transform3D(Basis.IDENTITY, Vector3(0, 0, length / 2.0))
		body.mass = entry[3]
		body.friction = 0.9
		body.bounce = 0.0
		body.linear_damp = 0.15
		body.angular_damp = 1.5
		# Ragdolls land on the world and nothing else, and nothing trips on them.
		body.collision_layer = 0
		body.collision_mask = 1
		if entry[4] > 0.0:
			body.joint_type = PhysicalBone3D.JOINT_TYPE_CONE
			body.set(&"joint_constraints/swing_span", entry[4])
			body.set(&"joint_constraints/twist_span", 20.0)
		body.add_child(collision)
		simulator.add_child(body)
		bodies.append(body)
		if hips == null:
			hips = body
	simulator.physical_bones_start_simulation()
	var thrown := velocity.limit_length(TOP_SPEED)
	# The bodies only take a push once the physics step has picked them up.
	skeleton.get_tree().physics_frame.connect(func() -> void:
		for body in bodies:
			if is_instance_valid(body):
				# The chest and head lead, so the body goes over backwards.
				var lead := 1.25 if body.bone_name in [&"spine_03", &"Head"] else 1.0
				body.apply_central_impulse(thrown * lead * body.mass), CONNECT_ONE_SHOT)
	return hips


## Takes the bodies away again, leaving the skeleton to its animation.
static func stop(skeleton: Skeleton3D) -> void:
	var simulator := skeleton.get_node_or_null(^"Ragdoll") as PhysicalBoneSimulator3D
	if simulator != null:
		simulator.physical_bones_stop_simulation()
		simulator.queue_free()
