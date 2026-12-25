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
## What kind of job this is, for tools that speed it up: &"smash", &"lock".
@export var tool_tag := &""
## Seconds until a used one-shot interactable can be used again. 0 is never.
@export var restock_time := 0.0

var enabled := true
## True once a charge has gone off beside it: there is nothing left to
## force, and the next use takes no time.
var is_blown := false
## Optional extra condition, called with the player. Lets something be
## usable only in the right circumstances, such as while carrying a body.
var usable_when := Callable()
## Optional prompt that depends on the player, used instead of `prompt`.
var dynamic_prompt := Callable()
## The id of the crime this interaction last was, for whoever handles its
## completion.
var last_crime_id := 0
## If set, every use is part of this one crime, so witnesses to different
## stages of the same job report it once.
var crime_id := 0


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
	add_to_group(&"interactables")
	collision_layer = LAYER
	collision_mask = 0
	monitoring = false


func is_usable(player: Player) -> bool:
	return enabled and (not usable_when.is_valid() or usable_when.call(player))


func get_prompt(player: Player) -> String:
	return dynamic_prompt.call(player) if dynamic_prompt.is_valid() else prompt


func begin() -> void:
	if crime == &"":
		return
	if crime_id != 0:
		Heat.resume_crime(crime, crime_id)
		last_crime_id = crime_id
	else:
		last_crime_id = Heat.begin_crime(crime)


func cancel() -> void:
	if crime != &"":
		Heat.end_crime()


func complete(player: Player) -> void:
	cancel()
	is_blown = false
	if crime != &"" and crime != &"kidnapping":
		Profile.job_done(last_crime_id)
	if one_shot:
		use_up()
	completed.emit(player)


## Takes this out of use until it restocks, if it ever does.
func use_up() -> void:
	enabled = false
	if restock_time > 0.0:
		get_tree().create_timer(restock_time, false).timeout.connect(func() -> void: enabled = true)
