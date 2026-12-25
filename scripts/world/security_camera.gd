class_name SecurityCamera
extends StaticBody3D
## A security camera. It sweeps from side to side, and a crime that stays
## in its view for a moment is recorded. The recording goes to its
## building's recorder, or straight to the police if it has none. Its light is green when idle, yellow while it is
## working out what it is looking at, and red when it has recorded a crime.
## A camera can be shot out, or switched off for a while from the store's
## security box.

const SWEEP_SPEED := 0.5  # Radians per second.
const PAUSE_TIME := 1.5
const VIEW_RANGE := 14.0
const FOV_DEGREES := 55.0
const NOTICE_TIME := 0.7
const TILT := deg_to_rad(-28.0)
const COLOR_BODY := Color(0.15, 0.15, 0.17)
const COLOR_IDLE := Color(0.2, 0.9, 0.3)
const COLOR_NOTICING := Color(1.0, 0.85, 0.2)
const COLOR_RECORDED := Color(1.0, 0.2, 0.15)
const COLOR_OFF := Color(0.3, 0.3, 0.3)

## The two headings, in radians, the camera sweeps between.
var sweep_from := 0.0
var sweep_to := 0.0
var perception: Perception
## Where the recordings go, if anywhere before the police.
var recorder: Cctv
## The guarded place it watches, if it is there to spot intruders.
var site: Stronghold
## Seconds since this camera last recorded a crime.
var since_recorded := INF
var is_destroyed := false
var is_working: bool:
	get:
		return not is_destroyed and _off_left <= 0.0

var _off_left := 0.0
var _toward_end := true
var _pause_left := 0.0
var _head: Node3D
var _light: MeshInstance3D
var _cone: MeshInstance3D
var _player: Player


## A camera at `at`, in its parent's space, sweeping between two headings
## (0 looks north, positive turns toward the west).
static func create(at: Vector3, from_heading: float, to_heading: float) -> SecurityCamera:
	var camera := SecurityCamera.new()
	camera.position = at
	camera.sweep_from = from_heading
	camera.sweep_to = to_heading
	return camera


func _ready() -> void:
	add_to_group(&"cameras")
	add_to_group(&"witnesses")
	collision_layer = 1
	collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 0.4, 0.4)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	add_child(collision)

	_head = Node3D.new()
	_head.rotation.y = sweep_from
	add_child(_head)
	Greybox.box(_head, "Housing", Vector3.ZERO, Vector3(0.3, 0.25, 0.5), COLOR_BODY, false)
	_light = Greybox.box(_head, "Light", Vector3(0, 0.17, -0.2), Vector3(0.08, 0.08, 0.08), COLOR_IDLE, false) as MeshInstance3D

	perception = Perception.new()
	perception.view_range = VIEW_RANGE
	perception.fov_degrees = FOV_DEGREES
	perception.notice_time = NOTICE_TIME
	# In front of the housing, so the camera's own body is never in the way.
	perception.position = Vector3(0, 0, -0.45)
	perception.rotation.x = TILT
	_head.add_child(perception)

	# A faint cone shows where the camera is looking.
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = VIEW_RANGE * tan(deg_to_rad(FOV_DEGREES) / 2)
	cone.height = VIEW_RANGE
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(1.0, 0.3, 0.3, 0.07)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone.material = material
	_cone = MeshInstance3D.new()
	_cone.mesh = cone
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The cylinder's axis is +Y; lay it along the line of sight, point first.
	_cone.rotation.x = PI / 2
	_cone.position.z = -VIEW_RANGE / 2
	perception.add_child(_cone)


func _physics_process(delta: float) -> void:
	since_recorded += delta
	if _off_left > 0.0:
		_off_left -= delta
	if not is_working:
		perception.awareness = 0.0
		_show(COLOR_OFF, false)
		return
	_sweep(delta)

	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	perception.update(delta, _player, Heat.active_crime != &"" or (site != null and _player != null and site.holds(_player)))
	if perception.awareness >= 1.0:
		perception.awareness = 0.0
		_record(Heat.active_crime, Heat.active_crime_id)
	if since_recorded < 3.0:
		_show(COLOR_RECORDED, true)
	else:
		_show(COLOR_NOTICING if perception.awareness > 0.05 else COLOR_IDLE, true)


## A crime that happens in an instant in front of a working camera is on
## tape straight away.
func witness_instant_crime(crime: StringName, crime_id: int, _certain := false) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if is_working and _player != null and perception.can_see(_player):
		_record(crime, crime_id)


## Cameras have no ears.
func hear_noise(_noise_position: Vector3, _radius: float) -> void:
	pass


## Switches the camera off for a while.
func switch_off(seconds: float) -> void:
	_off_left = maxf(_off_left, seconds)


## Shot out. It stays dead until the store replaces it.
func destroy() -> void:
	is_destroyed = true
	_head.rotation.x = 0.6  # Hanging off its bracket.


func _record(crime: StringName, crime_id: int) -> void:
	if site != null:
		since_recorded = 0.0
		site.raise_alarm(null)
		return
	if crime == &"" or _player == null:
		return
	if recorder != null:
		if recorder.record(crime, crime_id, _player.global_position):
			since_recorded = 0.0
	elif Heat.report_crime(crime, crime_id, _player.global_position):
		since_recorded = 0.0


func _sweep(delta: float) -> void:
	if _pause_left > 0.0:
		_pause_left -= delta
		return
	var target := sweep_to if _toward_end else sweep_from
	_head.rotation.y = move_toward(_head.rotation.y, target, SWEEP_SPEED * delta)
	if is_equal_approx(_head.rotation.y, target):
		_toward_end = not _toward_end
		_pause_left = PAUSE_TIME


func _show(color: Color, cone_visible: bool) -> void:
	_light.material_override = Greybox.material(color)
	_cone.visible = cone_visible
	if not cone_visible:
		return
	# The cone stops at the first wall, so it does not show through to the
	# street outside.
	var from := perception.global_position
	var forward := -perception.global_basis.z
	var hit := get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, from + forward * VIEW_RANGE, 1))
	var reach := from.distance_to(hit["position"]) / VIEW_RANGE if not hit.is_empty() else 1.0
	_cone.scale = Vector3.ONE * reach
	_cone.position.z = -VIEW_RANGE / 2 * reach
