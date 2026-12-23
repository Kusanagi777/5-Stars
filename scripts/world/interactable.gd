class_name Interactable
extends Area3D
## Something the player can use by standing next to it and holding the
## interact key. If `crime` is set, holding the key is a crime in progress
## that witnesses can notice.

signal completed(player: Player)

const LAYER := 8  # Physics layer 4, "interactable".

@export var prompt := "Interact"
@export var hold_time := 1.0
@export var crime := &""
@export var one_shot := false

var enabled := true


static func create(
	prompt_text: String, hold: float, crime_name := &"", once := false, radius := 0.6
) -> Interactable:
	var interactable := Interactable.new()
	interactable.prompt = prompt_text
	interactable.hold_time = hold
	interactable.crime = crime_name
	interactable.one_shot = once
	var shape := SphereShape3D.new()
	shape.radius = radius
	var collision := CollisionShape3D.new()
	collision.shape = shape
	interactable.add_child(collision)
	return interactable


func _init() -> void:
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false


func begin() -> void:
	if crime != &"":
		Heat.begin_crime(crime)


func cancel() -> void:
	if crime != &"":
		Heat.end_crime()


func complete(player: Player) -> void:
	cancel()
	if one_shot:
		enabled = false
	completed.emit(player)
