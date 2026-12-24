class_name Ladder
extends Area3D
## A ladder up a wall. The player climbs by pushing towards the wall and
## comes down by pulling away from it; jumping lets go. Nobody else can
## climb, so a rooftop is a place the police cannot follow on foot.
##
## The node sits at the foot of the ladder, on the face of the wall, with
## its +Z pointing away from the wall.

const WIDTH := 0.7
## How far from the wall a climber hangs.
const STAND_OFF := 0.5
const RUNG_SPACING := 0.4
const COLOR := Color(0.32, 0.33, 0.36)

var height := 0.0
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


static func create(ladder_height: float) -> Ladder:
	var ladder := Ladder.new()
	ladder.height = ladder_height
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

	var rail_height := ladder_height + 1.0
	for side: float in [-1.0, 1.0]:
		Greybox.box(ladder, "Rail", Vector3(side * WIDTH / 2, rail_height / 2, 0.08),
			Vector3(0.06, rail_height, 0.06), COLOR, false)
	# One mesh for all the rungs.
	var rung := BoxMesh.new()
	rung.size = Vector3(WIDTH, 0.04, 0.04)
	rung.material = Greybox.material(COLOR)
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


func _on_body_changed(body: Node3D, entered: bool) -> void:
	if body is not Player:
		return
	var player := body as Player
	if entered:
		player.ladder = self
	elif player.ladder == self:
		player.ladder = null
