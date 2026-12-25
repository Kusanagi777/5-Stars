class_name Balloon
extends Node3D
## Carries a body up and away: it swells, hangs for a moment, then is
## snatched into the sky. The dealer pays for a captive once they are gone.

const SWELL_TIME := 1.6
const HANG_TIME := 1.2
const HANG_HEIGHT := 3.0
const SNATCH_SPEED := 38.0
const GONE_AT := 90.0
const COLOR := Color(0.92, 0.9, 0.84)

var _body: Body
var _paid := 0
var _age := 0.0
var _bag: MeshInstance3D
var _from := Vector3.ZERO


static func lift(body: Body, paid: int) -> void:
	var balloon := Balloon.new()
	balloon._body = body
	balloon._paid = paid
	body.get_parent().add_child(balloon)
	balloon.global_position = body.global_position
	body.set_carried(true)  # Nobody else can touch them now.
	body.reparent(balloon)
	body.position = Vector3.ZERO


func _ready() -> void:
	_from = global_position
	var round := SphereMesh.new()
	round.radius = 0.9
	round.height = 2.2
	_bag = MeshInstance3D.new()
	_bag.mesh = round
	var skin := StandardMaterial3D.new()
	skin.albedo_color = COLOR
	skin.roughness = 0.6
	_bag.material_override = skin
	_bag.position.y = 4.2
	_bag.scale = Vector3.ONE * 0.05
	add_child(_bag)
	var line := MeshInstance3D.new()
	var cord := CylinderMesh.new()
	cord.top_radius = 0.012
	cord.bottom_radius = 0.012
	cord.height = 2.9
	line.mesh = cord
	line.position.y = 1.75
	add_child(line)
	Sfx.play_at(&"hiss", global_position, 2.0, 1.6)


func _physics_process(delta: float) -> void:
	_age += delta
	_bag.scale = Vector3.ONE * clampf(_age / SWELL_TIME, 0.05, 1.0)
	if _age < SWELL_TIME:
		return
	if _age < SWELL_TIME + HANG_TIME:
		global_position.y = _from.y + HANG_HEIGHT * smoothstep(0.0, 1.0, (_age - SWELL_TIME) / HANG_TIME)
		return
	global_position.y += SNATCH_SPEED * delta
	if global_position.y > _from.y + GONE_AT:
		if _paid > 0:
			Wallet.add_cash(_paid)
			get_tree().call_group(&"hud", &"say", "The dealer has your captive: $%s" % UiTheme.grouped(_paid))
		queue_free()
