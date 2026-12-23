class_name SafeZone
extends Area3D
## While the player stands in this area they are off the street: heat drains
## quickly and can reach zero stars.


static func create(size: Vector3) -> SafeZone:
	var zone := SafeZone.new()
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	zone.add_child(collision)
	return zone


func _init() -> void:
	collision_layer = 0
	collision_mask = 2  # Player.
	body_entered.connect(_on_body_changed.bind(true))
	body_exited.connect(_on_body_changed.bind(false))


func _on_body_changed(body: Node3D, entered: bool) -> void:
	if body is Player:
		Heat.in_safe_place = entered
