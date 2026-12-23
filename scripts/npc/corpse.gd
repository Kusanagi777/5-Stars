class_name Corpse
extends Node3D
## A body left where someone was killed. It can be searched for cash, and
## anyone who finds it reports the killing if nobody has already.

const LIFETIME := 180.0
const SEARCH_TIME := 1.5

var crime := &"murder"
var crime_id := 0
## Set once somebody has found the body, so it is only reported once.
var found := false


static func create(color: Color, crime_name: StringName, id: int, cash: int) -> Corpse:
	var corpse := Corpse.new()
	corpse.crime = crime_name
	corpse.crime_id = id

	var mesh := CapsuleMesh.new()
	mesh.radius = 0.35
	mesh.height = 1.8
	mesh.material = Greybox.material(color.darkened(0.4))
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.position.y = 0.35
	body.rotation.z = PI / 2
	corpse.add_child(body)

	var search := Interactable.create("Hold E to search the body", SEARCH_TIME, &"", true, 1.0)
	search.position.y = 0.4
	search.completed.connect(func(_player: Player) -> void: Wallet.add_cash(cash))
	corpse.add_child(search)
	return corpse


func _ready() -> void:
	add_to_group(&"corpses")
	get_tree().create_timer(LIFETIME, false).timeout.connect(queue_free)
