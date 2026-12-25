class_name ParkingTower
extends Heist
## A high-rise garage with a one-off car on its roof. One ramp climbs from
## floor to floor, so the way up on foot is also the only way down with the
## car: past a guard and a camera on every floor, and out through a gate
## that slides shut when the alarm goes.
##
## The entrance is on the east side. Each floor is the same: in from the
## east end of the ramp below, west along the aisle, and round to the foot
## of the next ramp at the west end.

const HALF := 12.5
const STOREY := 3.2
const FLOORS := 6
const SLAB := 0.3
const WALL := 0.4
const PARAPET := 1.1
## Half the length of the ramp, and the edge of the hole it comes up through.
const RAMP := 6.0
const RAMP_EDGE := 6.2
## How much of each end of the ramp is spent easing in to the climb, so a
## car's nose does not dig in at the foot of it.
const RAMP_EASE := 3.0
const RAMP_STEPS := 24
## The entrance in the east wall, from and to along z.
const DOOR := Vector2(-6.0, 1.0)
const CAR_PRICE := 1_200_000
const COLOR_CAR := Color(0.55, 0.02, 0.04)
const CAMERAS_OFF := 60.0
const COLOR_WALL := Color(0.5, 0.5, 0.5)
const COLOR_FLOOR := Color(0.3, 0.3, 0.32)
const COLOR_LINE := Color(0.85, 0.75, 0.2)

var gate: HeistGate
var car: Car
var cameras: Array[SecurityCamera] = []

var _left := false


func _init() -> void:
	name = "ParkingTower"
	key = &"garage"
	title = "The Skyline car"
	brief = "A one-off car on the roof of the Skyline garage, City Centre. Guards and cameras on every floor, and one way down."
	prize = CAR_PRICE
	crime = &"heist"
	alarm_line = "The garage alarm is ringing! The gate is shut: open it from the switch beside it"
	radius = HALF * 1.5
	warnings = ["Garage is closed", "Private cars only", "How did you get in here?"]
	patience = 3.5


## The height of a floor above the street: 0 is the ground, FLOORS the roof.
static func floor_height(index: int) -> float:
	return index * STOREY


func build() -> void:
	var wall := Greybox.textured("T_Concrete_BaseColor", Color(0.62, 0.62, 0.64), 4.0)
	for index in range(0, FLOORS + 1):
		_build_floor(index, wall)
	_build_entrance(wall)
	for side: float in [-1.0, 1.0]:
		var sign := Label3D.new()
		sign.text = "SKYLINE PARKING"
		sign.font_size = 160
		sign.outline_size = 30
		sign.pixel_size = 0.014
		sign.modulate = COLOR_LINE
		sign.position = Vector3(HALF + 0.06, floor_height(FLOORS) + 0.55, 0) if side > 0.0 else Vector3(0, floor_height(FLOORS) + 0.55, -HALF - 0.06)
		sign.rotation.y = PI / 2 if side > 0.0 else PI
		add_child(sign)


func _build_floor(index: int, wall: Material) -> void:
	var y := floor_height(index)
	if index > 0:
		# A slab with a hole in it for the ramp from below.
		for piece: Rect2 in [Rect2(-HALF, -HALF, HALF * 2, HALF + RAMP_EDGE), Rect2(-HALF, RAMP_EDGE, HALF - RAMP, HALF - RAMP_EDGE),
				Rect2(RAMP, RAMP_EDGE, HALF - RAMP, HALF - RAMP_EDGE)]:
			_solid("Slab", Vector3(piece.get_center().x, y - SLAB / 2, piece.get_center().y), Vector3(piece.size.x, SLAB, piece.size.y), COLOR_FLOOR)
		for side: float in [-1.0, 1.0]:
			_solid("Parapet", Vector3(0, y + PARAPET / 2, side * (HALF - WALL / 2)), Vector3(HALF * 2, PARAPET, WALL), COLOR_WALL, wall)
			_solid("Parapet", Vector3(side * (HALF - WALL / 2), y + PARAPET / 2, 0), Vector3(WALL, PARAPET, HALF * 2 - WALL * 2), COLOR_WALL, wall)
	# A low wall keeps the aisle and the ramp apart.
	_solid("RampWall", Vector3(0, y + 0.45, RAMP_EDGE - 0.1), Vector3(RAMP * 2, 0.9, 0.2), COLOR_WALL, wall)
	if index == FLOORS:
		return
	_build_ramp(y)
	for x: float in [-RAMP, RAMP]:
		for z: float in [-7.2, RAMP_EDGE]:
			_solid("Column", Vector3(x, y + (STOREY - SLAB) / 2, z), Vector3(0.45, STOREY - SLAB, 0.45), COLOR_WALL, wall)
	# Bays along the north wall, some of them taken.
	for bay in 7:
		var x := -9.6 + bay * 3.2
		Greybox.box(self, "BayLine", Vector3(x + 1.6, y + 0.012, -9.9), Vector3(0.1, 0.02, 4.4), COLOR_LINE, false)
		if (bay * 5 + index * 3) % 7 < 3:
			var body := _solid("ParkedCar", Vector3(x, y + 0.75, -9.8), Vector3(1.8, 1.4, 4.2), COLOR_WALL)
			(body.get_child(1) as MeshInstance3D).visible = false
			body.add_child(Models.fitted(Models.CITY % Car.MODELS[(bay + index) % Car.MODELS.size()], Car.MODEL_SIZE, PI if bay % 2 == 0 else 0.0))
	var number := Label3D.new()
	number.text = "%d" % index if index > 0 else "G"
	number.font_size = 200
	number.outline_size = 0
	number.pixel_size = 0.008
	number.modulate = COLOR_LINE
	number.position = Vector3(-RAMP + 0.24, y + 1.9, -7.2)
	number.rotation.y = PI / 2
	add_child(number)
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, y + STOREY - 0.7, 0)
	lamp.omni_range = 14.0
	lamp.light_energy = 0.9
	add_child(lamp)


## The height of a ramp above its foot, `along` metres from it.
static func ramp_height(along: float) -> float:
	var length := RAMP * 2
	var slope := STOREY / (length - RAMP_EASE)
	if along < RAMP_EASE:
		return slope * along * along / (2 * RAMP_EASE)
	if along > length - RAMP_EASE:
		var left := length - along
		return STOREY - slope * left * left / (2 * RAMP_EASE)
	return slope * (along - RAMP_EASE / 2)


## The ramp up from the floor at `y`, as one curved slab.
func _build_ramp(y: float) -> void:
	var near := RAMP_EDGE
	var far := HALF - WALL
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		for corner: Vector3 in [a, b, c, a, c, d]:
			tool.add_vertex(corner)
	var down := Vector3.DOWN * SLAB
	for step in RAMP_STEPS:
		var from := RAMP * 2 * step / RAMP_STEPS
		var to := RAMP * 2 * (step + 1) / RAMP_STEPS
		var a := Vector3(from - RAMP, y + ramp_height(from), near)
		var b := Vector3(to - RAMP, y + ramp_height(to), near)
		var c := Vector3(b.x, b.y, far)
		var d := Vector3(a.x, a.y, far)
		quad.call(a, b, c, d)
		quad.call(d + down, c + down, b + down, a + down)
		quad.call(b, a, a + down, b + down)
	tool.generate_normals()
	var ramp := MeshInstance3D.new()
	ramp.name = "Ramp"
	ramp.mesh = tool.commit()
	ramp.material_override = Greybox.material(COLOR_FLOOR.lightened(0.08))
	add_child(ramp)
	ramp.create_trimesh_collision()


## The ground floor is walled in, with one way in and out.
func _build_entrance(wall: Material) -> void:
	var height := STOREY - SLAB
	for side: float in [-1.0, 1.0]:
		_solid("Wall", Vector3(0, height / 2, side * (HALF - WALL / 2)), Vector3(HALF * 2, height, WALL), COLOR_WALL, wall)
	_solid("Wall", Vector3(-HALF + WALL / 2, height / 2, 0), Vector3(WALL, height, HALF * 2 - WALL * 2), COLOR_WALL, wall)
	for span: Vector2 in [Vector2(-HALF + WALL, DOOR.x), Vector2(DOOR.y, HALF - WALL)]:
		_solid("Wall", Vector3(HALF - WALL / 2, height / 2, (span.x + span.y) / 2), Vector3(WALL, height, span.y - span.x), COLOR_WALL, wall)
	gate = HeistGate.create(Vector3(0.2, height - 0.05, DOOR.y - DOOR.x))
	gate.position = Vector3(HALF - WALL - 0.12, 0, (DOOR.x + DOOR.y) / 2)
	add_child(gate)
	Greybox.box(self, "GateSwitch", Vector3(HALF - WALL - 0.08, 1.3, DOOR.y + 1.4), Vector3(0.12, 0.5, 0.35), COLOR_LINE, false)
	gate.switch.position = Vector3(HALF - WALL - 0.3, 1.2, DOOR.y + 1.4) - gate.position
	gate.add_child(gate.switch)
	_solid("Booth", Vector3(HALF - 1.8, 1.2, 8.6), Vector3(2.2, 2.4, 2.4), Color(0.25, 0.3, 0.36))
	var box := Interactable.create("cut the cameras", 4.0, &"", false, 0.9)
	box.position = Vector3(HALF - 3.2, 1.2, 8.6)
	box.tool_tag = &"wire"
	box.usable_when = func(_player: Player) -> bool:
		return cameras.any(func(camera: SecurityCamera) -> bool: return is_instance_valid(camera) and camera.is_working)
	box.completed.connect(func(_player: Player) -> void:
		for camera in cameras:
			if is_instance_valid(camera):
				camera.switch_off(CAMERAS_OFF)
		get_tree().call_group(&"hud", &"say", "The garage cameras are off for a minute"))
	add_child(box)
	Greybox.box(self, "CameraBox", Vector3(HALF - 2.95, 1.3, 8.6), Vector3(0.12, 0.6, 0.5), COLOR_LINE, false)


func _solid(part: String, at: Vector3, size: Vector3, color: Color, material: Material = null) -> Node3D:
	var made := Greybox.box(self, part, at, size, color)
	if material != null:
		Greybox.paint(made, material)
	return made


func _wake() -> void:
	_left = false
	post_guard(HeistGuard.Grade.SECURITY, [Vector3(9, 0, 3), Vector3(9, 0, -5)])
	post_guard(HeistGuard.Grade.SECURITY, [Vector3(-9, 0, 9), Vector3(-9, 0, -4)])
	for index in range(1, FLOORS):
		var y := floor_height(index)
		var ends: Array[Vector3] = [Vector3(-9, y, -2), Vector3(9, y, -4)]
		if index % 2 == 0:
			ends.reverse()
		post_guard(HeistGuard.Grade.SECURITY if index < 4 else HeistGuard.Grade.BODYGUARD, ends)
		_hang_camera(index)
	var roof := floor_height(FLOORS)
	post_guard(HeistGuard.Grade.BODYGUARD, [Vector3(9, roof, 4)], -PI / 2)
	post_guard(HeistGuard.Grade.BODYGUARD, [Vector3(4.5, roof, -9), Vector3(4.5, roof, 3)])
	post_guard(HeistGuard.Grade.BODYGUARD, [Vector3(-9, roof, 9), Vector3(-9, roof, -9)])
	_hang_camera(FLOORS)
	car = Car.create(Color.BLACK, Heat.new_crime_id())
	car.name = "SkylineCar"
	car.price = CAR_PRICE
	car.is_luxury = true
	car.tracker = &"live"
	car.position = Vector3(-1.0, roof, -4.0)
	car.rotation.y = PI / 2
	add_child(car)
	car._paint_body(COLOR_CAR)


func _hang_camera(index: int) -> void:
	var y := floor_height(index) + 2.55
	if index == FLOORS:
		_solid("CameraPost", Vector3(HALF - 0.7, floor_height(index) + 1.2, -HALF + 0.7), Vector3(0.12, 2.4, 0.12), COLOR_WALL)
	var camera := SecurityCamera.create(Vector3(HALF - 0.8, y, -HALF + 0.8), PI / 2 + 0.15, PI - 0.15)
	camera.site = self
	add_child(camera)
	cameras.append(camera)


func _sleep() -> void:
	super()
	for camera in cameras:
		if is_instance_valid(camera):
			camera.queue_free()
	cameras.clear()
	for post in find_children("CameraPost*", "", false, false):
		post.queue_free()
	# A car that nobody has driven off goes back to its owner.
	if is_instance_valid(car) and not _left and car.driver == null:
		car.queue_free()
	gate.open()


func _physics_process(delta: float) -> void:
	super(delta)
	if not _left and is_instance_valid(car) and car.driver != null and not _covers(car.global_position):
		_left = true
		mark_taken()
		get_tree().call_group(&"hud", &"say", "You have the car! Lose the police, get the tracker out at a respray bay, then sell it at a car drop", 8.0)


func _covers(point: Vector3) -> bool:
	var at := to_local(point)
	return absf(at.x) < HALF + 0.3 and absf(at.z) < HALF + 0.3 and at.y > -0.5


func holds(who: Player) -> bool:
	return not who.is_riding and _covers(who.global_position if who.vehicle == null else who.vehicle.global_position)


func is_being_robbed(who: Player) -> bool:
	return is_instance_valid(car) and (who.vehicle == car or who.focused == car._door and who.interact_progress > 0.0)


func shoots_on_sight(who: Player) -> bool:
	return who.is_armed or who.vehicle != null


func _on_alarm() -> void:
	gate.close()
	Sfx.play_at(&"siren", global_position + Vector3.UP * 2.0, 4.0)


func _on_settled() -> void:
	gate.open()
