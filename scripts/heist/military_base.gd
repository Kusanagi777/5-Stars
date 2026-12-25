class_name MilitaryBase
extends Heist
## An army base on a levelled shelf of the hillside: a wall all round, one
## gate at the top of a ramp, marksmen in two towers and soldiers with
## rifles everywhere else. The launcher is in the hangar at the far end and
## there are crates of weapons in the armoury. Once the alarm goes the
## base's guns shell the player for as long as anyone can see them, and for
## some way down the road.

## Where it stands: a clear slope beside a street in the real city.
const AT := Vector3(-396.0, 8.9, 268.0)
const HALF := Vector2(32.0, 28.0)
const DEPTH := 7.0
const WALL := 0.4
const WALL_HEIGHT := 3.2
## The gate in the west wall, from and to along z, and the ramp down to the
## street from it.
const GATE := Vector2(9.0, 18.0)
const RAMP_LENGTH := 18.0
const RAMP_DROP := 4.0
const TOWER_HEIGHT := 5.0
const TRUCK_PRICE := 2_500_000
const CRATE_VALUE := 75_000
const CRATES := 3
const CRATE_TIME := 3.0
## The guns go on firing at somebody they can see out to this distance.
const SHELL_REACH := 210.0
const COLOR_WALL := Color(0.42, 0.43, 0.38)
const COLOR_YARD := Color(0.36, 0.35, 0.32)
const COLOR_ARMY := Color(0.27, 0.31, 0.19)
const COLOR_STEEL := Color(0.4, 0.42, 0.42)

var gate: HeistGate
var truck: MissileTruck
var crates: Array[Interactable] = []
var shelling: Shelling

var _left := false


func _init() -> void:
	name = "MilitaryBase"
	key = &"base"
	title = "The missile launcher"
	brief = "A launcher in the hangar of the army base, west of the centre. Rifles, marksmen in towers, and guns that will shell you."
	prize = TRUCK_PRICE
	crime = &"military_raid"
	alarm_line = "The base is on alert! Shells are coming: keep moving, stay off the red ground"
	radius = 42.0
	calms = 25.0
	warnings = ["Halt! Restricted area"]
	patience = 2.0


func _ready() -> void:
	super()
	position = AT
	_build()


func _solid(part: String, at: Vector3, size: Vector3, color: Color, textured := false) -> Node3D:
	var made := Greybox.box(self, part, at, size, color)
	if textured:
		Greybox.paint(made, Greybox.textured("T_Concrete_BaseColor", color * 1.3, 4.0))
	return made


func _build() -> void:
	_solid("Shelf", Vector3(0, -DEPTH / 2, 0), Vector3(HALF.x * 2, DEPTH, HALF.y * 2), COLOR_YARD, true)
	for side: float in [-1.0, 1.0]:
		_solid("Wall", Vector3(0, WALL_HEIGHT / 2, side * (HALF.y - WALL / 2)), Vector3(HALF.x * 2, WALL_HEIGHT, WALL), COLOR_WALL, true)
	_solid("Wall", Vector3(HALF.x - WALL / 2, WALL_HEIGHT / 2, 0), Vector3(WALL, WALL_HEIGHT, HALF.y * 2 - WALL * 2), COLOR_WALL, true)
	for span: Vector2 in [Vector2(-HALF.y + WALL, GATE.x), Vector2(GATE.y, HALF.y - WALL)]:
		_solid("Wall", Vector3(-HALF.x + WALL / 2, WALL_HEIGHT / 2, (span.x + span.y) / 2), Vector3(WALL, WALL_HEIGHT, span.y - span.x), COLOR_WALL, true)
	var middle := (GATE.x + GATE.y) / 2
	var slope := atan2(RAMP_DROP, RAMP_LENGTH)
	var length := RAMP_LENGTH / cos(slope)
	var ramp := _solid("Ramp", Vector3(-HALF.x - RAMP_LENGTH / 2, -RAMP_DROP / 2, middle) - Vector3(-sin(slope), cos(slope), 0) * 0.5,
		Vector3(length, 1.0, GATE.y - GATE.x), COLOR_YARD, true)
	ramp.rotation.z = slope
	gate = HeistGate.create(Vector3(0.25, 2.8, GATE.y - GATE.x))
	gate.position = Vector3(-HALF.x + WALL + 0.2, 0, middle)
	add_child(gate)
	gate.switch.position = Vector3(-HALF.x + 1.0, 1.2, GATE.y + 1.2) - gate.position
	gate.add_child(gate.switch)
	Greybox.box(self, "GateSwitch", Vector3(-HALF.x + WALL + 0.1, 1.3, GATE.y + 1.2), Vector3(0.12, 0.5, 0.35), Color(0.85, 0.7, 0.15), false)
	for side: float in [-1.0, 1.0]:
		var sign := Label3D.new()
		sign.text = "RESTRICTED\nLETHAL FORCE"
		sign.font_size = 72
		sign.outline_size = 16
		sign.pixel_size = 0.01
		sign.modulate = Color(1.0, 0.3, 0.2)
		sign.position = Vector3(-HALF.x - 0.05, 2.1, middle + side * 6.5)
		sign.rotation.y = -PI / 2
		add_child(sign)
	_build_hangar()
	_build_armoury()
	# Barracks, stacks of crates and parked lorries, to creep between.
	for z: float in [-20.0, -11.0]:
		_solid("Barracks", Vector3(-17, 1.5, z), Vector3(18, 3.0, 5.0), COLOR_ARMY)
	for spot: Vector3 in [Vector3(-14, 0, 4), Vector3(-4, 0, 10), Vector3(-10, 0, 20), Vector3(2, 0, -2), Vector3(0, 0, 22), Vector3(-24, 0, -2)]:
		_solid("Container", spot + Vector3(0, 1.1, 0), Vector3(5.0, 2.2, 2.3), COLOR_ARMY.darkened(0.2) if int(spot.x) % 4 == 0 else COLOR_STEEL)
	_build_gun(Vector3(-2, 0, -22))
	for at in _tower_spots():
		_build_tower(at)
	# One way in that is not the gate: over the back wall from the hill.
	var ladder := Ladder.create(WALL_HEIGHT + 1.2)
	ladder.position = Vector3(6, -1.2, HALF.y)
	add_child(ladder)
	shelling = Shelling.new()
	add_child(shelling)


func _build_hangar() -> void:
	const SIZE := Vector3(15, 5.0, 14)
	var centre := Vector3(HALF.x - 9.0, 0, -HALF.y + 9.0)
	_solid("HangarBack", centre + Vector3(SIZE.x / 2, SIZE.y / 2, 0), Vector3(0.3, SIZE.y, SIZE.z), COLOR_STEEL)
	for side: float in [-1.0, 1.0]:
		_solid("HangarSide", centre + Vector3(0, SIZE.y / 2, side * SIZE.z / 2), Vector3(SIZE.x, SIZE.y, 0.3), COLOR_STEEL)
	_solid("HangarRoof", centre + Vector3(0, SIZE.y + 0.15, 0), Vector3(SIZE.x + 0.6, 0.3, SIZE.z + 0.6), COLOR_STEEL.darkened(0.3))
	var lamp := OmniLight3D.new()
	lamp.position = centre + Vector3(0, SIZE.y - 0.8, 0)
	lamp.omni_range = 13.0
	add_child(lamp)


## Three walls, a roof and a doorway facing the yard.
func _build_armoury() -> void:
	const SIZE := Vector3(12, 3.2, 12)
	var centre := Vector3(HALF.x - 8.0, 0, 16.0)
	_solid("ArmouryBack", centre + Vector3(SIZE.x / 2, SIZE.y / 2, 0), Vector3(0.3, SIZE.y, SIZE.z), COLOR_WALL, true)
	for side: float in [-1.0, 1.0]:
		_solid("ArmourySide", centre + Vector3(0, SIZE.y / 2, side * SIZE.z / 2), Vector3(SIZE.x, SIZE.y, 0.3), COLOR_WALL, true)
		_solid("ArmouryFront", centre + Vector3(-SIZE.x / 2, SIZE.y / 2, side * 3.75), Vector3(0.3, SIZE.y, 4.5), COLOR_WALL, true)
	_solid("ArmouryRoof", centre + Vector3(0, SIZE.y + 0.15, 0), Vector3(SIZE.x + 0.4, 0.3, SIZE.z + 0.4), COLOR_WALL.darkened(0.3))
	var lamp := OmniLight3D.new()
	lamp.position = centre + Vector3(0, 2.6, 0)
	lamp.omni_range = 9.0
	add_child(lamp)


## The gun that does the shelling. For show: the shells come from above.
func _build_gun(at: Vector3) -> void:
	_solid("GunPit", at + Vector3(0, 0.4, 0), Vector3(4.0, 0.8, 4.0), COLOR_ARMY.darkened(0.3))
	Greybox.box(self, "GunShield", at + Vector3(0, 1.4, 0.4), Vector3(2.2, 1.3, 0.2), COLOR_ARMY, false)
	var barrel := Greybox.box(self, "Barrel", at + Vector3(0, 2.4, 1.6), Vector3(0.28, 0.28, 4.4), COLOR_STEEL.darkened(0.4), false)
	barrel.rotation.x = -0.6


func _tower_spots() -> Array[Vector3]:
	return [Vector3(-HALF.x + 3, 0, -HALF.y + 3), Vector3(HALF.x - 3, 0, 3.5)]


func _build_tower(at: Vector3) -> void:
	for x: float in [-1.2, 1.2]:
		for z: float in [-1.2, 1.2]:
			_solid("TowerLeg", at + Vector3(x, TOWER_HEIGHT / 2, z), Vector3(0.25, TOWER_HEIGHT, 0.25), COLOR_STEEL)
			Greybox.box(self, "TowerPost", at + Vector3(x, TOWER_HEIGHT + 1.2, z), Vector3(0.12, 2.4, 0.12), COLOR_STEEL, false)
	_solid("TowerDeck", at + Vector3(0, TOWER_HEIGHT - 0.1, 0), Vector3(3, 0.2, 3), COLOR_ARMY.darkened(0.2))
	Greybox.box(self, "TowerRoof", at + Vector3(0, TOWER_HEIGHT + 2.45, 0), Vector3(3.4, 0.15, 3.4), COLOR_ARMY, false)
	for side: float in [-1.0, 1.0]:
		_solid("TowerRail", at + Vector3(side * 1.45, TOWER_HEIGHT + 0.35, 0), Vector3(0.1, 0.7, 3), COLOR_ARMY)
		_solid("TowerRail", at + Vector3(0, TOWER_HEIGHT + 0.35, side * 1.45), Vector3(3, 0.7, 0.1), COLOR_ARMY)


func _wake() -> void:
	_left = false
	var soldier := HeistGuard.Grade.SOLDIER
	post_guard(soldier, [Vector3(-29, 0, 7.5)], PI / 2)
	post_guard(soldier, [Vector3(-28, 0, 20), Vector3(-20, 0, 12)])
	post_guard(soldier, [Vector3(-5, 0, -14), Vector3(-5, 0, 5)])
	post_guard(soldier, [Vector3(-18, 0, -4), Vector3(-6, 0, 0)])
	post_guard(soldier, [Vector3(12, 0, -8), Vector3(12, 0, -24)])
	post_guard(soldier, [Vector3(15, 0, -3), Vector3(5, 0, -14)])
	post_guard(soldier, [Vector3(15, 0, 10), Vector3(15, 0, 23)])
	post_guard(soldier, [Vector3(5, 0, 15), Vector3(-6, 0, 15)])
	for index in 2:
		var at := _tower_spots()[index] + Vector3.UP * TOWER_HEIGHT
		var marksman := post_guard(HeistGuard.Grade.MARKSMAN, [at], PI * 1.25 if index == 0 else PI / 2)
		marksman.stays_put = true
	truck = MissileTruck.create_truck()
	truck.price = TRUCK_PRICE
	truck.is_locked = false
	truck.position = Vector3(HALF.x - 8.0, 0, -HALF.y + 9.0)
	truck.rotation.y = PI / 2
	add_child(truck)
	for index in CRATES:
		_lay_crate(Vector3(HALF.x - 3.2, 0.4, 12.5 + index * 3.0))


func _lay_crate(at: Vector3) -> void:
	var box := Greybox.box(self, "WeaponsCrate", at, Vector3(0.8, 0.7, 1.6), COLOR_ARMY.lightened(0.1))
	Greybox.box(box, "Stencil", Vector3(-0.41, 0, 0), Vector3(0.02, 0.25, 0.9), Color(0.85, 0.8, 0.5), false)
	var take := Interactable.create("take the guided missiles ($%s)" % UiTheme.grouped(CRATE_VALUE), CRATE_TIME, &"theft", true, 1.3)
	take.usable_when = func(_who: Player) -> bool: return Wallet.has_room()
	take.completed.connect(func(_who: Player) -> void:
		Wallet.add_loot(CRATE_VALUE)
		mark_taken()
		box.queue_free())
	box.add_child(take)
	crates.append(take)


func _sleep() -> void:
	super()
	for take in crates:
		if is_instance_valid(take):
			take.get_parent().queue_free()
	crates.clear()
	if is_instance_valid(truck) and not _left and truck.driver == null:
		truck.queue_free()
	gate.open()


func _physics_process(delta: float) -> void:
	super(delta)
	if _player == null:
		return
	if not _left and is_instance_valid(truck) and truck.driver != null and not _covers(truck.global_position):
		_left = true
		mark_taken()
		get_tree().call_group(&"hud", &"say", "You have the launcher! Get out of range of the guns, lose the army, and sell it at a car drop", 8.0)
	if not is_hostile or _player.is_riding:
		return
	if _player.global_position.distance_to(global_position) < SHELL_REACH and _in_the_open():
		# The guns have their own spotters: the sky is enough to be seen by.
		saw(_player)
		shelling.aim_at(_player, delta)


## True with nothing overhead to hide the player from above.
func _in_the_open() -> bool:
	var from := _player.global_position + Vector3.UP * 2.2
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 60.0, 1)
	return not _player.is_hidden and get_world_3d().direct_space_state.intersect_ray(query).is_empty()


func _covers(point: Vector3) -> bool:
	var at := to_local(point)
	return absf(at.x) < HALF.x + 0.3 and absf(at.z) < HALF.y + 0.3 and at.y > -1.0


func holds(who: Player) -> bool:
	return not who.is_riding and _covers(who.global_position if who.vehicle == null else who.vehicle.global_position)


func is_being_robbed(who: Player) -> bool:
	return who.interact_progress > 0.0 and (who.focused in crates or is_instance_valid(truck) and who.focused == truck._door)


func shoots_on_sight(who: Player) -> bool:
	return who.is_armed or who.vehicle != null


func _on_alarm() -> void:
	gate.close()
	Sfx.play_at(&"siren", _player.global_position + Vector3.UP * 3.0, 6.0, 0.8)


func _on_settled() -> void:
	gate.open()
