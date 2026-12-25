class_name HeistGate
extends Node3D
## A steel gate across the only way out for a car. It slides shut when the
## alarm goes and stays shut until somebody opens it from the switch or the
## guards calm down.

const SLIDE_TIME := 1.2
const OPEN_TIME := 3.0
const COLOR := Color(0.62, 0.5, 0.12)

var is_closed := false
var switch: Interactable

var _shutter: Node3D
var _size := Vector3.ZERO


## `size` is the gate's thickness, height and width: it stands across the x
## axis, and opens by sliding its own width towards -z.
static func create(size: Vector3) -> HeistGate:
	var gate := HeistGate.new()
	gate.name = "Gate"
	gate._size = size
	gate._shutter = Greybox.box(gate, "Shutter", Vector3(0, size.y / 2, -size.z), size, COLOR)
	for band in 3:
		Greybox.box(gate._shutter, "Band", Vector3(0, (band - 1) * size.y * 0.3, 0), Vector3(size.x + 0.04, 0.14, size.z), Color(0.1, 0.1, 0.1), false)
	gate.switch = Interactable.create("open the gate", OPEN_TIME, &"", false, 1.0)
	gate.switch.usable_when = func(_player: Player) -> bool: return gate.is_closed
	gate.switch.completed.connect(func(_player: Player) -> void: gate.open())
	return gate


func close() -> void:
	_slide(true)


func open() -> void:
	_slide(false)


func _slide(down: bool) -> void:
	if is_closed == down:
		return
	is_closed = down
	Sfx.play_at(&"door_break", global_position, -4.0, 0.7)
	# It is only solid once it is shut, so it never drags a car along.
	_solid(false)
	var move := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	move.tween_property(_shutter, "position:z", 0.0 if down else -_size.z, SLIDE_TIME)
	if down:
		move.tween_callback(_solid.bind(true))


func _solid(solid: bool) -> void:
	for shape: CollisionShape3D in _shutter.find_children("*", "CollisionShape3D", true, false):
		shape.disabled = not solid or not is_closed
