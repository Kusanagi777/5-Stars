class_name StealthMark
extends MeshInstance3D
## A mark over someone the player has picked out, seen through walls. Its
## colour says what they are up to: white for calm, yellow for curious, red
## for after the player.

const COLOR_CALM := Color(1.0, 1.0, 1.0, 0.85)
const COLOR_WARY := Color(1.0, 0.85, 0.2, 0.95)
const COLOR_ALERT := Color(1.0, 0.25, 0.2, 0.95)
## The mark is drawn the size it would be this far off, however far it is.
const DRAWN_AT := 14.0
const BIGGEST := 9.0

## Seconds it lasts, or 0 for as long as whoever wears it.
var lasts := 0.0

var _age := 0.0
var _paint: StandardMaterial3D


func _ready() -> void:
	var point := CylinderMesh.new()
	point.top_radius = 0.14
	point.bottom_radius = 0.0
	point.height = 0.26
	point.radial_segments = 4
	point.rings = 1
	mesh = point
	_paint = StandardMaterial3D.new()
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.no_depth_test = true
	_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_paint.render_priority = 6
	_paint.albedo_color = COLOR_CALM
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position.y = 0.5 if get_parent() is SecurityCamera else 3.0


## Makes a mark that would run out last at least this long, or for good.
func keep(seconds: float) -> void:
	if lasts > 0.0:
		lasts = 0.0 if seconds <= 0.0 else maxf(lasts - _age, seconds)
		_age = 0.0


func _process(delta: float) -> void:
	if lasts > 0.0:
		_age += delta
		if _age > lasts:
			queue_free()
			return
	var wearer := get_parent()
	var eyes := wearer.get(&"perception") as Perception
	if wearer.has_method(&"is_alert") and wearer.is_alert():
		_paint.albedo_color = COLOR_ALERT
	elif eyes != null and eyes.awareness > 0.05 or wearer.has_method(&"is_curious") and wearer.is_curious():
		_paint.albedo_color = COLOR_WARY
	else:
		_paint.albedo_color = COLOR_CALM
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		# Smaller on the screen as the view zooms out, never lost in the distance.
		var far := camera.global_position.distance_to(global_position) * tan(deg_to_rad(camera.fov) / 2.0) / tan(deg_to_rad(37.5))
		scale = Vector3.ONE * clampf(far / DRAWN_AT, 1.0, BIGGEST)
