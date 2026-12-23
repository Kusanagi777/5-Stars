class_name Interactable
extends Area3D
## Something the player can use by standing next to it and holding the
## interact key. If `crime` is set, holding the key is a crime in progress
## that witnesses can notice.

signal completed(player: Player)

const LAYER := 8  # Physics layer 4, "interactable".

## What holding the interact button does, to follow "Hold E to ".
@export var prompt := "interact"
@export var hold_time := 1.0
@export var crime := &""
@export var one_shot := false
## Seconds until a used one-shot interactable can be used again. 0 is never.
@export var restock_time := 0.0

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
		if restock_time > 0.0:
			get_tree().create_timer(restock_time, false).timeout.connect(func() -> void: enabled = true)
	completed.emit(player)
