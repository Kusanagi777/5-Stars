extends SceneTree
## Cuts single weapon models out of the Asimov Weapon Pack.
##
## The pack is one 13 MB FBX holding every weapon and about 1,400 animation
## clips. The game only needs the bodies of a few guns, so this saves each
## one as a small scene of its own in assets/weapons. Put the pack at
## res://assets/weapons/asimov_weapons.fbx, let Godot import it, then run:
##   godot --headless --script res://tools/extract_weapons.gd
## and delete the FBX again.

const SOURCE := "res://assets/weapons/asimov_weapons.fbx"
const PALETTE := "res://assets/weapons/palette.png"
## The pack's guns are about three times life size.
const SCALE := 0.3
const WANTED := {
	"Asimov Pistol Rig": "pistol",
	"Asimov Conceal Carry Rig": "compact_pistol",
	"Asimov SMG Rig": "smg",
	"Asimov Shotgun Rig": "shotgun",
	"Asimov AssaultRifle Rig": "rifle",
	"Asimov Sniper Rifle Rig": "sniper_rifle",
	"Asimov Rocket Launcher Rig": "rocket_launcher",
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var pack: Node3D = (load(SOURCE) as PackedScene).instantiate()
	root.add_child(pack)
	var material := StandardMaterial3D.new()
	material.albedo_texture = load(PALETTE)
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.metallic = 0.3
	material.roughness = 0.6
	ResourceSaver.save(material, "res://assets/weapons/gun_metal.tres")
	material = load("res://assets/weapons/gun_metal.tres")
	for rig_name: String in WANTED:
		var rig: Node3D = pack.get_node(rig_name)
		var weapon := Node3D.new()
		weapon.name = WANTED[rig_name]
		for source: MeshInstance3D in rig.find_children("*", "MeshInstance3D", true, false):
			var part := MeshInstance3D.new()
			part.name = "Body"
			part.mesh = source.mesh.duplicate(true)
			for surface in part.mesh.get_surface_count():
				part.mesh.surface_set_material(surface, material)
			# Where the part sits relative to the rig's origin, at life size.
			var relative := rig.global_transform.affine_inverse() * source.global_transform
			relative.origin *= rig.global_basis.get_scale().x
			part.transform = Transform3D(source.global_basis, relative.origin).scaled(Vector3.ONE * SCALE)
			weapon.add_child(part)
			part.owner = weapon
		var packed := PackedScene.new()
		packed.pack(weapon)
		var path := "res://assets/weapons/%s.scn" % WANTED[rig_name]
		ResourceSaver.save(packed, path)
		print(path)
		weapon.free()
	quit()
