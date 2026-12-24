class_name SprayShop
extends Area3D
## A painted bay where a car gets a new colour and its window mended for
## cash. The police stop looking for the old car, as long as none of them
## watched it go in.

const PRICE := 150
const COLOR_BAY := Color(0.85, 0.45, 0.1)

## The car just painted. It has to leave before it can be painted again, so
## that the next press lets the driver out instead of charging twice.
var _painted: Car


## A bay of this size with its middle on this node, and a painted floor if
## the ground under it is flat enough for one.
static func create(size: Vector3, painted: bool) -> SprayShop:
	var shop := SprayShop.new()
	shop.name = "SprayShop"
	shop.collision_layer = 0
	shop.collision_mask = Car.LAYER
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position.y = size.y / 2
	shop.add_child(collision)
	if painted:
		Greybox.box(shop, "Paint", Vector3(0, 0.01, 0), Vector3(size.x, 0.02, size.z), COLOR_BAY, false)
	shop.add_to_group(&"spray_shops")
	shop.body_exited.connect(shop._on_body_exited)
	return shop


## The bay a car is standing in and could be painted in, or null.
static func under(car: Car) -> SprayShop:
	for shop: SprayShop in car.get_tree().get_nodes_in_group(&"spray_shops"):
		if shop.overlaps_body(car) and shop._painted != car:
			return shop
	return null


static func is_watched(tree: SceneTree) -> bool:
	var dispatch := tree.get_first_node_in_group(&"police_dispatch") as PoliceDispatch
	return Heat.stars >= 2 and dispatch != null and dispatch.player_spotted


## What pressing interact in the bay does, for the HUD.
static func prompt(tree: SceneTree, has_tracker := false) -> String:
	if is_watched(tree):
		return "get out (lose the police to respray)"
	if Wallet.funds < PRICE:
		return "get out (a respray costs $%d)" % PRICE
	return "respray the car%s for $%d" % [" and lose its tracker" if has_tracker else "", PRICE]


## Resprays a car if it can be done. Returns false if not.
static func respray(car: Car) -> bool:
	var shop := under(car)
	if shop == null or is_watched(car.get_tree()) or not Wallet.spend(PRICE):
		return false
	shop._painted = car
	car.repaint()
	Heat.lose_car(car.get_instance_id())
	Sfx.play_at(&"reload", car.global_position)
	return true


func _on_body_exited(body: Node3D) -> void:
	if body == _painted:
		_painted = null
