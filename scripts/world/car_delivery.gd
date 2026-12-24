class_name CarDelivery
extends Node
## Brings the car the player drove last to them, from wherever they left
## it, with whatever is in its trunk.

const PRICE := 100
## Seconds from the call to the car being there.
const WAIT := 8.0
## A car this near is not worth sending for.
const NEARBY := 40.0
## How far from the player it can be left.
const LEFT_NEAR := 9.0
const LEFT_FAR := 90.0

var waiting := 0.0


func _physics_process(delta: float) -> void:
	if waiting <= 0.0:
		return
	waiting -= delta
	if waiting > 0.0:
		return
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if player != null and player.is_riding:
		waiting = 1.0  # Meet them where they get out.
	elif player == null or not deliver(player):
		Wallet.refund(PRICE)
		get_tree().call_group(&"hud", &"say", "Your car could not be brought here. You were not charged.")


## Why the car cannot be sent for now, or nothing.
func refusal(player: Player) -> String:
	if not is_instance_valid(player.last_car) or player.last_car.is_queued_for_deletion():
		return "You have no car. Drive one first"
	if waiting > 0.0:
		return "It is on its way"
	if player.vehicle != null:
		return "You are in a car"
	if Heat.stars >= 2:
		return "Lose the police first"
	if player.last_car.global_position.distance_to(player.global_position) < NEARBY:
		return "It is just round the corner"
	return ""


func send_for(player: Player) -> bool:
	if refusal(player) != "" or not Wallet.spend(PRICE):
		return false
	waiting = WAIT
	return true


## Leaves the car at the nearest free kerb, out of view if there is one.
func deliver(player: Player) -> bool:
	if not is_instance_valid(player.last_car) or player.vehicle != null:
		return false
	var car := player.last_car
	var camera := player.get_viewport().get_camera_3d()
	var chosen := {}
	for spot in Kerb.spots(player.global_position, LEFT_NEAR, LEFT_FAR):
		if not _is_free(car, spot):
			continue
		if chosen.is_empty():
			chosen = spot
		if camera == null or camera.is_position_behind(spot.at):
			chosen = spot
			break
	if chosen.is_empty():
		return false
	car.put_down(chosen.at, chosen.yaw)
	Sfx.play_at(&"engine", chosen.at, -6.0)
	get_tree().call_group(&"hud", &"say", "Your car is here, %d m away" % roundi(player.global_position.distance_to(chosen.at)))
	return true


func _is_free(car: Car, spot: Dictionary) -> bool:
	var shape := BoxShape3D.new()
	shape.size = Car.SIZE + Vector3(0.4, 0.0, 0.8)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	# Held clear of the road, which may slope.
	query.transform = Transform3D(Basis(Vector3.UP, spot.yaw), spot.at + Vector3.UP * (Car.SIZE.y / 2 + 0.7))
	query.collision_mask = 1 | 2 | 4 | Car.LAYER
	query.exclude = [car.get_rid()]
	return car.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
