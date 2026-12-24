class_name MarkerPin
extends Control
## The tracked marker shown over the world itself: its pin where the marker
## stands, with the distance under it, held at the edge of the screen when
## the marker is out of view.

## How far over the ground the pin floats, in metres.
const FLOAT_HEIGHT := 2.5
const EDGE := 44.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	var marker := CityMap.tracked
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if marker == null or camera == null or player == null:
		return
	var spot := Vector3(marker.at.x, _ground(marker.at) + FLOAT_HEIGHT, marker.at.y)
	var at := camera.unproject_position(spot)
	if camera.is_position_behind(spot):
		# Behind the camera: off whichever side is the shorter way to turn.
		var aside := camera.global_basis.x.dot(spot - camera.global_position)
		at = Vector2(size.x if aside > 0.0 else 0.0, size.y / 2)
	at = at.clamp(Vector2(EDGE, EDGE + 50.0), size - Vector2(EDGE, EDGE + 70.0))
	MapView.draw_pin(self, at, marker.kind)
	MapView.draw_sign(self, at + Vector2(0, 14),
		distance_text(marker.at.distance_to(CityMap.flat(player.global_position))), 14, Color.WHITE, true)


## The height of the ground at a point, or of the river over it.
func _ground(at: Vector2) -> float:
	return maxf(Terrain.height_at(at.x, at.y), Terrain.WATER_LEVEL)


static func distance_text(metres: float) -> String:
	return "%d m" % roundi(metres) if metres < 1000.0 else "%.1f km" % (metres / 1000.0)
