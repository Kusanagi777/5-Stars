class_name ThreatRing
extends Control
## Round the middle of the screen, an arc toward everyone who is starting
## to notice the player. It thickens as they grow sure, and turns red once
## they are.

const RADIUS := 0.2  # Of the screen's height.
const HALF_ARC := 0.26
const LOOK_EVERY := 0.1
const COLOR_FAINT := Color(1.0, 1.0, 1.0, 0.75)
const COLOR_SURE := Color(1.0, 0.85, 0.2, 0.95)
const COLOR_ALERT := Color(1.0, 0.22, 0.18, 0.95)

var _watchers: Array[Dictionary] = []
var _wait := 0.0


func _ready() -> void:
	name = "ThreatRing"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_wait -= delta / maxf(Engine.time_scale, 0.05)
	if _wait <= 0.0:
		_wait = LOOK_EVERY
		var player := get_tree().get_first_node_in_group(&"player") as Player
		_watchers = Stealth.watchers(get_tree(), player) if player != null and not player.is_riding else []
	if not _watchers.is_empty() or visible:
		visible = not _watchers.is_empty()
		queue_redraw()


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var middle := size / 2.0
	var radius := size.y * RADIUS
	for watcher in _watchers:
		# They may have been arrested away or killed since the last look.
		if not is_instance_valid(watcher["who"]):
			continue
		var who := watcher["who"] as Node3D
		if not who.is_inside_tree():
			continue
		var toward := camera.global_basis.inverse() * (who.global_position - camera.global_position)
		# Straight ahead is the top of the ring.
		var turn := atan2(toward.x, -toward.z) - PI / 2.0
		var sure: float = watcher["awareness"]
		var color := COLOR_ALERT if watcher["alert"] else COLOR_FAINT.lerp(COLOR_SURE, sure)
		draw_arc(middle, radius, turn - HALF_ARC, turn + HALF_ARC, 14, Color(0, 0, 0, 0.35), 3.0 + 13.0 * sure + 3.0, true)
		draw_arc(middle, radius, turn - HALF_ARC, turn + HALF_ARC, 14, color, 3.0 + 13.0 * sure, true)
