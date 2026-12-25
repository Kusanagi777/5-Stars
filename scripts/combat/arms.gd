class_name Arms
extends Object
## What everything carried looks like. Guns come from the weapon pack, some
## of them altered; the rest is put together here from simple shapes. A gun
## has its grip at the origin and points along +Z. Something swung is held
## at the origin and stands up along +Y.

const FOLDER := "res://assets/weapons/"
## Which model each gun is, and how it is stretched.
const GUNS: Dictionary[StringName, Array] = {
	&"pistol": ["pistol", Vector3.ONE], &"silenced_pistol": ["compact_pistol", Vector3.ONE],
	&"tranquilliser": ["compact_pistol", Vector3.ONE], &"stun_gun": ["compact_pistol", Vector3(1.25, 0.95, 0.8)],
	&"revolver": ["pistol", Vector3(1.0, 1.1, 1.35)], &"sawn_off": ["shotgun", Vector3(1.0, 1.0, 0.6)],
	&"machine_pistol": ["smg", Vector3(0.8, 0.8, 0.62)], &"smg": ["smg", Vector3.ONE],
	&"shotgun": ["shotgun", Vector3.ONE], &"combat_shotgun": ["shotgun", Vector3(1.25, 1.1, 1.0)],
	&"rifle": ["rifle", Vector3.ONE], &"sniper_rifle": ["sniper_rifle", Vector3(1.0, 1.0, 1.3)],
	&"machine_gun": ["rifle", Vector3(1.4, 1.1, 1.25)], &"rocket_launcher": ["rocket_launcher", Vector3.ONE],
}
const STEEL := Color(0.45, 0.47, 0.5)
const DARK := Color(0.1, 0.1, 0.11)
const WOOD := Color(0.5, 0.31, 0.16)
const OLIVE := Color(0.24, 0.28, 0.15)
const YELLOW := Color(0.95, 0.75, 0.1)
const RED := Color(0.75, 0.12, 0.08)
const GLASS := Color(0.25, 0.45, 0.2)


## A model of an item, for a hand, a holster or the ground.
static func model(id: StringName) -> Node3D:
	var root := Node3D.new()
	root.name = "Arms"
	if GUNS.has(id):
		var gun: Node3D = (load(FOLDER + GUNS[id][0] + ".scn") as PackedScene).instantiate()
		gun.scale = GUNS[id][1]
		root.add_child(gun)
	match id:
		&"stun_gun":
			_box(root, Vector3(0, 0.07, 0.1), Vector3(0.05, 0.05, 0.16), YELLOW)
			for side: float in [-1.0, 1.0]:
				_box(root, Vector3(side * 0.018, 0.07, 0.2), Vector3(0.008, 0.02, 0.04), STEEL)
		&"revolver":
			_rod(root, Vector3(0, 0.06, 0.07), 0.034, 0.07, STEEL, Vector3(PI / 2, 0, 0))
		&"combat_shotgun":
			_rod(root, Vector3(0, -0.03, 0.2), 0.085, 0.07, DARK, Vector3(PI / 2, 0, 0))
		&"machine_gun":
			_box(root, Vector3(0, -0.07, 0.2), Vector3(0.12, 0.16, 0.17), OLIVE)
			for side: float in [-1.0, 1.0]:
				_rod(root, Vector3(side * 0.07, -0.08, 0.72), 0.01, 0.26, DARK, Vector3(0, 0, side * 0.5))
		&"grenade_launcher":
			_rod(root, Vector3(0, 0.06, 0.36), 0.042, 0.36, DARK, Vector3(PI / 2, 0, 0))
			_rod(root, Vector3(0, 0.04, 0.13), 0.085, 0.16, OLIVE, Vector3(PI / 2, 0, 0))
			_box(root, Vector3(0, -0.04, 0), Vector3(0.035, 0.13, 0.05), DARK)
			_box(root, Vector3(0, 0.04, -0.17), Vector3(0.04, 0.1, 0.28), DARK)
			_box(root, Vector3(0, -0.02, 0.38), Vector3(0.035, 0.13, 0.04), DARK)
		&"knuckles":
			_box(root, Vector3(0, 0, 0.045), Vector3(0.03, 0.1, 0.025), YELLOW)
			for step in 4:
				_box(root, Vector3(0, -0.036 + step * 0.024, 0.062), Vector3(0.024, 0.014, 0.02), YELLOW)
		&"bat":
			_rod(root, Vector3(0, 0.08, 0), 0.016, 0.36, WOOD)
			_rod(root, Vector3(0, 0.45, 0), 0.017, 0.4, WOOD, Vector3.ZERO, 0.036)
			_rod(root, Vector3(0, -0.1, 0), 0.026, 0.025, WOOD)
		&"knife":
			_box(root, Vector3(0, 0, 0), Vector3(0.022, 0.12, 0.03), DARK)
			_box(root, Vector3(0, 0.15, 0), Vector3(0.006, 0.18, 0.03), STEEL)
		&"machete":
			_box(root, Vector3(0, 0, 0), Vector3(0.025, 0.14, 0.035), WOOD)
			_box(root, Vector3(0, 0.28, 0.008), Vector3(0.007, 0.42, 0.055), STEEL)
		&"sledgehammer":
			_rod(root, Vector3(0, 0.28, 0), 0.017, 0.85, WOOD)
			_box(root, Vector3(0, 0.7, 0), Vector3(0.1, 0.1, 0.24), STEEL)
		&"grenade":
			_ball(root, Vector3.ZERO, 0.055, OLIVE)
			_box(root, Vector3(0.012, 0.06, 0), Vector3(0.03, 0.035, 0.03), STEEL)
		&"molotov":
			_rod(root, Vector3.ZERO, 0.04, 0.16, GLASS)
			_rod(root, Vector3(0, 0.12, 0), 0.015, 0.09, GLASS)
			_box(root, Vector3(0, 0.18, 0), Vector3(0.025, 0.05, 0.025), Color(1.0, 0.55, 0.1))
		&"smoke", &"flashbang":
			_rod(root, Vector3.ZERO, 0.034, 0.13, OLIVE if id == &"smoke" else STEEL)
			_rod(root, Vector3(0, 0.01, 0), 0.036, 0.03, Color(0.9, 0.9, 0.88) if id == &"smoke" else DARK)
			_box(root, Vector3(0, 0.08, 0), Vector3(0.03, 0.035, 0.03), DARK)
		&"sleep_gas":
			_rod(root, Vector3.ZERO, 0.034, 0.13, Color(0.35, 0.6, 0.3))
			_rod(root, Vector3(0, 0.01, 0), 0.036, 0.03, YELLOW)
			_box(root, Vector3(0, 0.08, 0), Vector3(0.03, 0.035, 0.03), DARK)
		&"magazine":
			_box(root, Vector3.ZERO, Vector3(0.035, 0.13, 0.06), DARK)
			_box(root, Vector3(0, 0.07, 0), Vector3(0.03, 0.012, 0.05), STEEL)
		&"decoy":
			_box(root, Vector3.ZERO, Vector3(0.1, 0.06, 0.07), RED)
			_rod(root, Vector3(0, 0.05, 0), 0.02, 0.04, STEEL)
		&"charge":
			_box(root, Vector3.ZERO, Vector3(0.24, 0.07, 0.17), Color(0.75, 0.68, 0.5))
			_box(root, Vector3(0, 0.045, 0), Vector3(0.09, 0.03, 0.06), DARK)
			_box(root, Vector3(0.03, 0.065, 0), Vector3(0.015, 0.015, 0.015), Color(1.0, 0.1, 0.05))
		&"rocket":
			_rod(root, Vector3.ZERO, 0.045, 0.5, OLIVE, Vector3(PI / 2, 0, 0))
			_rod(root, Vector3(0, 0, 0.32), 0.07, 0.18, RED, Vector3(PI / 2, 0, 0), 0.005)
	return root


## True if there is something to show for an item, and not only a parcel.
static func is_known(id: StringName) -> bool:
	return GUNS.has(id) or Loadout.ITEMS[id]["kind"] == "melee" or id in [
		&"grenade_launcher", &"grenade", &"molotov", &"smoke", &"flashbang", &"decoy", &"charge", &"rocket",
		&"sleep_gas", &"magazine"]


## A wrapped parcel, for things with no model of their own.
static func parcel() -> Node3D:
	var root := Node3D.new()
	_box(root, Vector3.ZERO, Vector3(0.34, 0.16, 0.26), Color(0.2, 0.42, 0.62))
	_box(root, Vector3.ZERO, Vector3(0.06, 0.17, 0.27), Color(0.9, 0.88, 0.8))
	return root


static func _box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> void:
	Greybox.box(parent, "Part", at, size, color, false)


## A rod along Y, or turned by `turn`: +Y turned by a quarter about X is +Z.
## `far` is the radius at the +Y end, if it is not the same all along.
static func _rod(parent: Node3D, at: Vector3, radius: float, length: float, color: Color,
		turn := Vector3.ZERO, far := -1.0) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = far if far >= 0.0 else radius
	mesh.bottom_radius = radius
	mesh.height = length
	mesh.radial_segments = 12
	_part(parent, mesh, at, color).rotation = turn


static func _ball(parent: Node3D, at: Vector3, radius: float, color: Color) -> void:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.3
	mesh.radial_segments = 12
	mesh.rings = 6
	_part(parent, mesh, at, color)


static func _part(parent: Node3D, mesh: PrimitiveMesh, at: Vector3, color: Color) -> MeshInstance3D:
	mesh.material = Greybox.material(color)
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	parent.add_child(part)
	return part
