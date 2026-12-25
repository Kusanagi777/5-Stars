class_name CaptiveTrade
## Handing captives over to a black market dealer: the one the player is
## carrying, or one in the trunk of a car parked by the hatch.

const TRUNK_REACH := 20.0


## What the dealer would pay right now, or 0 for nobody to sell.
static func worth(player: Player, hatch: Vector3) -> int:
	if player.carried != null:
		return player.carried.ransom if player.carried.alive else 0
	var car := _car_near(player, hatch)
	return car.captive_ransom if car != null else 0


## Takes the captive and pays for them.
static func hand_over(player: Player, hatch: Vector3) -> void:
	var paid := worth(player, hatch)
	if player.carried != null:
		player.take_carried()
	else:
		_car_near(player, hatch).captive_ransom = 0
	Wallet.add_cash(paid)


static func _car_near(player: Player, hatch: Vector3) -> Car:
	for car: Car in player.get_tree().get_nodes_in_group(&"cars"):
		if car.captive_ransom > 0 and car.global_position.distance_to(hatch) < TRUNK_REACH:
			return car
	return null
