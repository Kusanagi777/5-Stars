class_name PhoneMast
extends Node3D
## A phone mast on a rooftop. Climb it and cut the power at the top, and
## for a while nobody nearby can phone the police: bystanders who would
## have called have to run for it instead.

const HEIGHT := 14.0
const PLATFORM := 2.6
## Seconds the phones stay down.
const JAM_TIME := 120.0
const CUT_TIME := 4.0
const COLOR_STEEL := Color(0.55, 0.56, 0.6)
const COLOR_BOX := Color(0.8, 0.25, 0.15)
const COLOR_LIGHT := Color(1.0, 0.2, 0.15)

## Seconds of jamming left, shared by every mast.
static var jam_left := 0.0

var cut: Interactable


static func is_jammed() -> bool:
	return jam_left > 0.0


func _ready() -> void:
	add_to_group(&"phone_masts")
	jam_left = 0.0
	# Four legs leaning in, cross-pieces, and a platform at the top.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var leg := Greybox.box(self, "Leg", Vector3(x * 0.9, HEIGHT / 2, z * 0.9),
				Vector3(0.16, HEIGHT, 0.16), COLOR_STEEL)
			leg.rotation = Vector3(z * 0.03, 0, -x * 0.03)
	for level in 4:
		var y := 2.5 + level * 3.2
		Greybox.box(self, "Brace", Vector3(0, y, 0.85), Vector3(1.9, 0.1, 0.1), COLOR_STEEL, false)
		Greybox.box(self, "Brace", Vector3(0, y, -0.85), Vector3(1.9, 0.1, 0.1), COLOR_STEEL, false)
		Greybox.box(self, "Brace", Vector3(0.85, y, 0), Vector3(0.1, 0.1, 1.9), COLOR_STEEL, false)
		Greybox.box(self, "Brace", Vector3(-0.85, y, 0), Vector3(0.1, 0.1, 1.9), COLOR_STEEL, false)
	Greybox.box(self, "Platform", Vector3(0, HEIGHT - 0.1, 0), Vector3(PLATFORM, 0.2, PLATFORM), COLOR_STEEL)
	Greybox.box(self, "Antenna", Vector3(0, HEIGHT + 3.0, 0), Vector3(0.12, 6.0, 0.12), COLOR_STEEL, false)
	for side: float in [-1.0, 1.0]:
		Greybox.box(self, "Dish", Vector3(side * 0.35, HEIGHT + 2.2 + side * 0.8, 0),
			Vector3(0.5, 1.4, 0.3), Color(0.9, 0.9, 0.92), false)
	var light := Greybox.box(self, "Light", Vector3(0, HEIGHT + 6.1, 0), Vector3(0.25, 0.25, 0.25), COLOR_LIGHT, false)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = COLOR_LIGHT
	glow.emission_enabled = true
	glow.emission = COLOR_LIGHT
	(light as MeshInstance3D).material_override = glow

	# The ladder is on the south side and comes out onto the platform.
	var ladder := Ladder.create(HEIGHT)
	ladder.position = Vector3(0, 0, PLATFORM / 2)
	add_child(ladder)

	var power := Greybox.box(self, "PowerBox", Vector3(0, HEIGHT + 0.6, -PLATFORM / 2 + 0.3),
		Vector3(0.7, 1.2, 0.4), COLOR_BOX)
	cut = Interactable.create("cut the phone mast's power", CUT_TIME, &"", false, 1.2)
	cut.tool_tag = &"lock"
	cut.usable_when = func(_player: Player) -> bool: return not is_jammed()
	cut.completed.connect(func(_player: Player) -> void:
		jam_left = JAM_TIME
		Sfx.play_at(&"door_break", power.global_position))
	cut.position = Vector3(0, 0, 0.5)
	power.add_child(cut)


func _physics_process(delta: float) -> void:
	# Only one mast counts the time down, however many there are.
	if get_tree().get_first_node_in_group(&"phone_masts") == self:
		jam_left = maxf(jam_left - delta, 0.0)
