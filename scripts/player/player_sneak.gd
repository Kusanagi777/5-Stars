class_name PlayerSneak
extends Node
## The player's binoculars and the noise they make: footsteps, and knocking
## on a wall from cover.

const SPY_FOV := 9.0
const SPY_REACH := 260.0
## How far off the middle of the view something can be and still be marked.
const SPY_ANGLE := deg_to_rad(2.4)
const SPY_EVERY := 0.2
const STEP_EVERY := 0.35
const STEP_WALK := 3.0
const STEP_SPRINT := 8.0
const STEP_QUIET_SPRINT := 3.0
const KNOCK_REACH := 12.0

var is_spying := false

var _step_wait := 0.0
var _spy_wait := 0.0

@onready var _player: Player = get_parent()


func _physics_process(delta: float) -> void:
	var busy := _player.vehicle != null or _player.is_riding or _player.is_stunned or _player.is_gliding \
		or _player.is_climbing or _player.is_mantling or _player.is_surrendering
	if busy or _player.is_aiming or _player.is_sprinting or _player.carried != null:
		is_spying = false
	if is_spying:
		_spy_wait -= delta
		if _spy_wait <= 0.0:
			_spy_wait = SPY_EVERY
			_spot()
	if busy:
		return
	_update_steps(delta)
	if _player.in_cover and _player.focused == null and Input.is_action_just_pressed("interact"):
		knock()


func _speed() -> float:
	return Vector2(_player.velocity.x, _player.velocity.z).length()


## Each footfall is heard by whoever is near enough. Creeping is silent.
func _update_steps(delta: float) -> void:
	if not _player.is_on_floor() or _player.is_crouching or _speed() < 1.0:
		_step_wait = 0.0
		return
	_step_wait -= delta
	if _step_wait > 0.0:
		return
	_step_wait = STEP_EVERY
	var reach := STEP_SPRINT if _player.is_sprinting else STEP_WALK
	if Loadout.ITEMS[Loadout.costume].get("quiet", false):
		if not _player.is_sprinting:
			return
		reach = STEP_QUIET_SPRINT
	Stealth.steps(get_tree(), _player.global_position, reach)


## A rap on the wall the player is hiding behind. The nearest guard comes.
func knock() -> void:
	Sfx.play_at(&"click", _player.global_position, 4.0, 0.6)
	Sfx.play_at(&"click", _player.global_position, 4.0, 0.55)
	_player.model.reach()
	if Stealth.lure(get_tree(), _player.global_position, KNOCK_REACH, true) == 0:
		get_tree().call_group(&"hud", &"say", "Nobody near enough heard the knock")


## Raises the binoculars, or lowers them.
func toggle_spy() -> bool:
	if not is_spying and (_player.carried != null or _player.is_aiming):
		return false
	is_spying = not is_spying
	_spy_wait = 0.0
	Sfx.play(&"draw", -6.0, 1.3)
	return true


## Marks whoever is in the middle of the view.
func _spot() -> void:
	var camera := _player.get_viewport().get_camera_3d()
	var from := camera.global_position
	var ahead := -camera.global_basis.z
	var space := _player.get_world_3d().direct_space_state
	for threat in Stealth.threats(get_tree()):
		if threat.has_node(^"StealthMark") and (threat.get_node(^"StealthMark") as StealthMark).lasts <= 0.0:
			continue
		var point := threat.global_position + Vector3.UP * (0.0 if threat is SecurityCamera else 1.2)
		var away := from.distance_to(point)
		# Up close the whole of them fills the glass.
		if away > SPY_REACH or ahead.angle_to(point - from) > maxf(SPY_ANGLE, atan(0.9 / maxf(away, 1.0))):
			continue
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, point, 1)).is_empty() and not SmokeCloud.blocks(from, point):
			Stealth.mark(threat)
			Sfx.play(&"click", -2.0, 1.5)
			Juice.popup.emit("Marked", Juice.COLOR_LOOT)
