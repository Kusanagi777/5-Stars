class_name Taxi
extends CanvasLayer
## A taxi called from the phone. The screen goes dark, the player is taken
## to the kerb nearest where they asked for, and the fare is paid.

const FLAG_FALL := 25
const FARE_PER_KM := 40.0
## How far from a road a place can be and still be driven to.
const REACH := 300.0
const FADE := 0.4
## The least time the screen stays dark, and the most it waits for the
## city to be built at the other end.
const DARK := 1.2
const DARK_MOST := 30.0

var _dark: ColorRect


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_dark = ColorRect.new()
	_dark.color = Color.BLACK
	_dark.modulate.a = 0.0
	_dark.visible = false
	_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_dark)


## What a ride between two points on the map costs.
static func fare(from: Vector2, to: Vector2) -> int:
	return roundi((FLAG_FALL + from.distance_to(to) / 1000.0 * FARE_PER_KM) / 5.0) * 5


## Why no taxi will come for the player now, or nothing.
static func refusal(player: Player) -> String:
	if Heat.stars >= 2:
		return "Nobody stops for you with the police about"
	if player.carried != null:
		return "Not with what you are carrying"
	if player.vehicle != null:
		return "You are in a car"
	return ""


## The kerb to be let out at for a point on the map, or nothing.
static func stop_near(at: Vector2) -> Dictionary:
	for reach: float in [60.0, REACH]:
		var spots := Kerb.spots(Terrain.on_ground(Vector3(at.x, 0.0, at.y)), 0.0, reach)
		if not spots.is_empty():
			return spots[0]
	return {}


## Takes the player there. Returns false, and charges nothing, if it cannot.
func ride(player: Player, at: Vector2) -> bool:
	var stop := stop_near(at)
	if player.is_riding or stop.is_empty() or refusal(player) != "" \
			or not Wallet.spend(fare(CityMap.flat(player.global_position), at)):
		return false
	_drive(player, stop)
	return true


func _drive(player: Player, stop: Dictionary) -> void:
	player.start_ride()
	_dark.visible = true
	Sfx.play(&"engine", -14.0)
	var fade := create_tween()
	fade.tween_property(_dark, "modulate:a", 1.0, FADE)
	await fade.finished
	player.global_position = stop.at + Vector3.UP * 0.5
	# The ground is built as the camera moves; stay put until it is there.
	var waited := 0.0
	var terrain := get_tree().get_first_node_in_group(&"terrain") as Terrain
	while waited < DARK or (terrain != null and not terrain.is_settled and waited < DARK_MOST):
		await get_tree().physics_frame
		waited += get_physics_process_delta_time()
	player.end_ride(stop.at, stop.yaw)
	fade = create_tween()
	fade.tween_property(_dark, "modulate:a", 0.0, FADE)
	await fade.finished
	_dark.visible = false
