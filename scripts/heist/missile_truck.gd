class_name MissileTruck
extends Car
## An army launcher with its missiles still on it. It drives like the lorry
## it is, and everyone knows what it is when it goes by.

const BODY := Vector3(2.3, 2.2, 6.0)
const PACE := 0.85
const COLOR_ARMY := Color(0.25, 0.29, 0.17)
const COLOR_MISSILE := Color(0.78, 0.78, 0.74)
const COLOR_TYRE := Color(0.08, 0.08, 0.08)


static func create_truck() -> MissileTruck:
	var made := MissileTruck.new()
	made.key_id = Heat.new_crime_id()
	return made


func _ready() -> void:
	super()
	name = "MissileTruck"
	tow_drag = PACE
	for part in _chassis.get_children():
		part.queue_free()
	var shape := BoxShape3D.new()
	shape.size = Vector3(BODY.x, BODY.y - 0.4, BODY.z)
	_collision.shape = shape
	_collision.position.y = 0.3 + shape.size.y / 2
	_build_truck()


func _build_truck() -> void:
	var box := func(part: String, at: Vector3, size: Vector3, color: Color) -> Node3D:
		return Greybox.box(_chassis, part, at, size, color, false)
	box.call("Bed", Vector3(0, 0.85, 0.9), Vector3(BODY.x, 0.35, 4.2), COLOR_ARMY.darkened(0.2))
	box.call("Cab", Vector3(0, 1.45, -2.1), Vector3(BODY.x, 1.5, 1.7), COLOR_ARMY)
	box.call("Glass", Vector3(0, 1.75, -2.97), Vector3(BODY.x - 0.4, 0.6, 0.05), COLOR_TYRE)
	box.call("Bumper", Vector3(0, 0.6, -3.0), Vector3(BODY.x, 0.35, 0.2), COLOR_TYRE)
	var rack := Node3D.new()
	rack.name = "Rack"
	rack.position = Vector3(0, 1.35, 0.9)
	rack.rotation.x = 0.16
	_chassis.add_child(rack)
	Greybox.box(rack, "Frame", Vector3(0, -0.1, 0), Vector3(1.9, 0.12, 3.9), COLOR_ARMY.darkened(0.35), false)
	for x: float in [-0.6, 0.0, 0.6]:
		var missile := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.05
		tube.bottom_radius = 0.24
		tube.height = 0.7
		tube.material = Greybox.material(Color(0.7, 0.12, 0.08))
		missile.mesh = tube
		missile.rotation.x = -PI / 2
		missile.position = Vector3(x, 0.25, -2.15)
		rack.add_child(missile)
		var stem := MeshInstance3D.new()
		var barrel := CylinderMesh.new()
		barrel.top_radius = 0.24
		barrel.bottom_radius = 0.24
		barrel.height = 3.6
		barrel.material = Greybox.material(COLOR_MISSILE)
		stem.mesh = barrel
		stem.rotation.x = PI / 2
		stem.position = Vector3(x, 0.25, 0.0)
		rack.add_child(stem)
	for side: float in [-1.0, 1.0]:
		box.call("SideGlass", Vector3(side * BODY.x / 2, 1.75, -2.1), Vector3(0.05, 0.5, 0.9), COLOR_TYRE)
		for along: float in [-2.0, 0.8, 2.1]:
			var wheel := MeshInstance3D.new()
			var tyre := CylinderMesh.new()
			tyre.top_radius = 0.5
			tyre.bottom_radius = 0.5
			tyre.height = 0.35
			tyre.radial_segments = 16
			tyre.material = Greybox.material(COLOR_TYRE)
			wheel.mesh = tyre
			wheel.rotation.z = PI / 2
			wheel.position = Vector3(side * (BODY.x / 2 - 0.15), 0.5, along)
			_chassis.add_child(wheel)


## Army green is the only colour it comes in.
func _paint_body(_picked := Color.TRANSPARENT) -> void:
	pass
