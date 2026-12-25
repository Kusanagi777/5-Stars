class_name Ladder
extends Area3D
## A way up a wall: a ladder, a drainpipe or a fire escape. The player
## climbs by pushing towards the wall and comes down by pulling away from
## it; jumping lets go. Of the police only armed response will follow.
##
## The node sits at the foot of the ladder, on the face of the wall, with
## its +Z pointing away from the wall.

enum Kind { LADDER, PIPE, FIRE_ESCAPE }

const WIDTH := 0.7
## A bare pipe is climbed at this share of the pace of a ladder.
const PIPE_PACE := 0.6
## A fire escape has a landing beside the ladder at every storey. It starts
## this far from the middle of the ladder, on the climber's right.
const LANDING_EVERY := 3.2
const LANDING_FROM := 0.55
const LANDING_SIZE := Vector3(1.5, 0.1, 1.1)
## The room below the top that a landing needs, and how near its height a
## climber can step off onto it.
const LANDING_BELOW_TOP := 2.0
const LANDING_CATCH := 0.45
## How far from the wall a climber hangs.
const STAND_OFF := 0.5
const RUNG_SPACING := 0.4
const COLOR := Color(0.32, 0.33, 0.36)
const COLOR_PIPE := Color(0.36, 0.38, 0.37)
const COLOR_ESCAPE := Color(0.3, 0.16, 0.12)

var height := 0.0
var kind := Kind.LADDER
## The outline of the roof it leads to, where that is known.
var roof := PackedVector2Array()
## How fast it is climbed, next to a ladder.
var pace: float:
	get:
		return PIPE_PACE if kind == Kind.PIPE else 1.0
## The direction a climber faces: towards the wall.
var into_wall: Vector3:
	get:
		return -global_basis.z
## Height in the world of the ledge at the top.
var top: float:
	get:
		return global_position.y + height
## Where a climber's feet are held, level with the foot of the ladder.
var line: Vector3:
	get:
		return global_position + global_basis.z * STAND_OFF


static func create(ladder_height: float, its_kind := Kind.LADDER) -> Ladder:
	var ladder := Ladder.new()
	ladder.height = ladder_height
	ladder.kind = its_kind
	ladder.collision_layer = 0
	ladder.collision_mask = 2  # Player.
	ladder.add_to_group(&"ladders")
	# The volume reaches a little over the ledge, so that walking off the
	# top catches the ladder, and above it, so the climber can step off.
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.0, ladder_height + 1.4, 1.2)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = Vector3(0, shape.size.y / 2, 0.35)
	ladder.add_child(collision)
	ladder.body_entered.connect(ladder._on_body_changed.bind(true))
	ladder.body_exited.connect(ladder._on_body_changed.bind(false))

	if its_kind == Kind.PIPE:
		ladder._build_pipe()
		return ladder
	if its_kind == Kind.FIRE_ESCAPE:
		ladder._build_landings()
	var color := COLOR_ESCAPE if its_kind == Kind.FIRE_ESCAPE else COLOR
	var rail_height := ladder_height + 1.0
	for side: float in [-1.0, 1.0]:
		Greybox.box(ladder, "Rail", Vector3(side * WIDTH / 2, rail_height / 2, 0.08),
			Vector3(0.06, rail_height, 0.06), color, false)
	# One mesh for all the rungs.
	var rung := BoxMesh.new()
	rung.size = Vector3(WIDTH, 0.04, 0.04)
	rung.material = Greybox.material(color)
	var rungs := MultiMesh.new()
	rungs.transform_format = MultiMesh.TRANSFORM_3D
	rungs.mesh = rung
	rungs.instance_count = int(ladder_height / RUNG_SPACING)
	for i in rungs.instance_count:
		rungs.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, (i + 1) * RUNG_SPACING, 0.08)))
	var rung_instance := MultiMeshInstance3D.new()
	rung_instance.name = "Rungs"
	rung_instance.multimesh = rungs
	ladder.add_child(rung_instance)
	return ladder


## How high the landings are, from the foot.
func landings() -> PackedFloat32Array:
	var found := PackedFloat32Array()
	if kind == Kind.FIRE_ESCAPE:
		var at := LANDING_EVERY
		while at < height - LANDING_BELOW_TOP:
			found.append(at)
			at += LANDING_EVERY
	return found


## True for a climber level with a landing, who can step across to it.
func is_at_landing(feet: float) -> bool:
	for at in landings():
		if absf(feet - global_position.y - at) < LANDING_CATCH:
			return true
	return false


func _build_pipe() -> void:
	var pipe := CylinderMesh.new()
	pipe.top_radius = 0.075
	pipe.bottom_radius = 0.075
	pipe.height = height
	pipe.radial_segments = 8
	pipe.rings = 0
	pipe.material = Greybox.material(COLOR_PIPE)
	var instance := MeshInstance3D.new()
	instance.name = "Pipe"
	instance.mesh = pipe
	instance.position = Vector3(0, height / 2, 0.13)
	add_child(instance)
	# The box the gutter empties into, and the brackets that make it climbable.
	Greybox.box(self, "Hopper", Vector3(0, height - 0.15, 0.15), Vector3(0.36, 0.3, 0.28), COLOR_PIPE, false)
	var bracket := BoxMesh.new()
	bracket.size = Vector3(0.3, 0.07, 0.24)
	bracket.material = Greybox.material(COLOR)
	var brackets := MultiMesh.new()
	brackets.transform_format = MultiMesh.TRANSFORM_3D
	brackets.mesh = bracket
	brackets.instance_count = int(height / 1.1)
	for i in brackets.instance_count:
		brackets.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(0, (i + 0.6) * 1.1, 0.12)))
	var bracket_instance := MultiMeshInstance3D.new()
	bracket_instance.name = "Brackets"
	bracket_instance.multimesh = brackets
	add_child(bracket_instance)


func _build_landings() -> void:
	var middle := Vector3(LANDING_FROM + LANDING_SIZE.x / 2, -LANDING_SIZE.y / 2, LANDING_SIZE.z / 2)
	for at in landings():
		var centre := middle + Vector3.UP * at
		Greybox.box(self, "Landing", centre, LANDING_SIZE, COLOR_ESCAPE)
		var front := LANDING_SIZE.z / 2 - 0.03
		var end := LANDING_SIZE.x / 2 - 0.03
		for high: float in [0.5, 1.0]:
			Greybox.box(self, "Rail", centre + Vector3(0, high, front), Vector3(LANDING_SIZE.x, 0.05, 0.05), COLOR_ESCAPE)
			Greybox.box(self, "Rail", centre + Vector3(end, high, 0), Vector3(0.05, 0.05, LANDING_SIZE.z), COLOR_ESCAPE)
		for side: float in [-1.0, 1.0]:
			Greybox.box(self, "Post", centre + Vector3(end * side, 0.5, front), Vector3(0.05, 1.0, 0.05), COLOR_ESCAPE, false)


func _on_body_changed(body: Node3D, entered: bool) -> void:
	if body is not Player:
		return
	var player := body as Player
	if entered:
		player.ladder = self
	elif player.ladder == self:
		player.ladder = null
