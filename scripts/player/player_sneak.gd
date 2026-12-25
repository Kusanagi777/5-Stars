class_name PlayerSneak
extends Node
## The player's sneaking gear and the noise they make: the cardboard box,
## stealth camouflage, binoculars, the sonar, the extraction balloon,
## footsteps, and knocking on a wall from cover.

## How near someone has to come to see through the box while it is still.
const BOX_SEEN_FROM := 3.5
## The same once the police are out looking for the player.
const BOX_SEEN_FROM_HUNTED := 7.0
## A box that moves is noticed this much faster than a person.
const BOX_MOVING := 1.8
const BOX_STILL := 0.4
const COLOR_BOX := Color(0.72, 0.56, 0.36)
const CAMO_TIME := 14.0
const CAMO_SEEN_FROM := 2.5
const SPY_FOV := 9.0
const SPY_REACH := 260.0
## How far off the middle of the view something can be and still be marked.
const SPY_ANGLE := deg_to_rad(2.4)
const SPY_EVERY := 0.2
const SONAR_REACH := 35.0
const SONAR_LASTS := 12.0
## Anyone this near hears the ping.
const SONAR_HEARD := 7.0
const SONAR_WAIT := 12.0
const STEP_EVERY := 0.35
const STEP_WALK := 3.0
const STEP_SPRINT := 8.0
const STEP_QUIET_SPRINT := 3.0
const KNOCK_REACH := 12.0
## What the dealer pays for a captive sent by balloon, as a share.
const BALLOON_SHARE := 0.6
## Clear sky needed overhead.
const BALLOON_ROOM := 30.0
## Nobody trusts a prize worth more than this to a balloon.
const BALLOON_MOST := 20_000
const BALLOON_REACH := 2.2

var is_boxed := false
var camo_left := 0.0
var is_spying := false
var sonar_wait := 0.0

var _box: Node3D
var _step_wait := 0.0
var _spy_wait := 0.0
var _ghost_wait := 0.0
var _shimmer: StandardMaterial3D

@onready var _player: Player = get_parent()


## How near someone has to be to see the player at all, for what hides them.
func hidden_range() -> float:
	if camo_left > 0.0:
		return CAMO_SEEN_FROM
	if is_boxed and _speed() < BOX_STILL:
		return BOX_SEEN_FROM_HUNTED if Heat.stars >= 2 else BOX_SEEN_FROM
	return INF


## How much faster the player is noticed for what they are doing.
func visibility() -> float:
	return BOX_MOVING if is_boxed and _speed() >= BOX_STILL else 1.0


func _physics_process(delta: float) -> void:
	sonar_wait = maxf(sonar_wait - delta, 0.0)
	var busy := _player.vehicle != null or _player.is_riding or _player.is_stunned or _player.is_gliding \
		or _player.is_climbing or _player.is_mantling or _player.is_surrendering
	if busy or _player.carried != null:
		drop_box()
	if busy or _player.is_aiming or _player.is_sprinting or _player.carried != null:
		is_spying = false
	if camo_left > 0.0:
		camo_left = maxf(camo_left - delta, 0.0)
		_ghost_wait -= delta
		if camo_left <= 0.0:
			end_camo()
		elif _ghost_wait <= 0.0:
			_ghost_wait = 0.5
			_ghost(true)  # Whatever has been drawn since fades too.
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


## Gets into the box, or out of it.
func toggle_box() -> bool:
	if is_boxed:
		drop_box()
		return true
	if _player.carried != null or not _player.is_on_floor():
		return false
	is_boxed = true
	is_spying = false
	_player.leave_cover()
	_player.combat.draw(&"")
	if _box == null:
		_box = Node3D.new()
		_box.name = "CardboardBox"
		Greybox.box(_box, "Sides", Vector3(0, 0.5, 0), Vector3(0.86, 1.0, 0.86), COLOR_BOX, false)
		Greybox.box(_box, "Tape", Vector3(0, 1.003, 0), Vector3(0.87, 0.006, 0.12), COLOR_BOX.darkened(0.25), false)
		Greybox.box(_box, "Slot", Vector3(0, 0.74, -0.433), Vector3(0.3, 0.07, 0.006), Color(0.1, 0.08, 0.06), false)
		_player.get_node(^"Visual").add_child(_box)
	_box.visible = true
	Sfx.play(&"draw", -4.0, 0.6)
	return true


func drop_box() -> void:
	if not is_boxed:
		return
	is_boxed = false
	_box.visible = false
	Sfx.play(&"draw", -6.0, 0.8)


## Switches the camouflage on. Returns false if it is running already.
func start_camo() -> bool:
	if camo_left > 0.0:
		return false
	camo_left = CAMO_TIME
	_ghost_wait = 0.5
	_ghost(true)
	Sfx.play(&"star_down", -6.0, 1.7)
	return true


func end_camo() -> void:
	if camo_left > 0.0:
		get_tree().call_group(&"hud", &"say", "The camouflage has given out")
	camo_left = 0.0
	_ghost(false)


## Draws the player as a faint shimmer, or as themselves again.
func _ghost(on: bool) -> void:
	if _shimmer == null:
		_shimmer = StandardMaterial3D.new()
		_shimmer.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shimmer.albedo_color = Color(0.75, 0.88, 1.0, 0.14)
		_shimmer.roughness = 0.2
		_shimmer.rim_enabled = true
		_shimmer.rim = 0.6
	for part: MeshInstance3D in _player.model.find_children("*", "MeshInstance3D", true, false):
		if on and not part.has_meta(&"solid"):
			part.set_meta(&"solid", [part.material_override])
			part.material_override = _shimmer
		elif not on and part.has_meta(&"solid"):
			part.material_override = part.get_meta(&"solid")[0]
			part.remove_meta(&"solid")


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


## Sends out a ping that shows everyone near through the walls for a while.
## Anyone right beside the player hears it. Returns false while it recharges.
func ping() -> bool:
	if sonar_wait > 0.0:
		return false
	sonar_wait = SONAR_WAIT
	Sfx.play(&"pickup", 2.0, 0.5)
	var found := 0
	for threat in Stealth.threats(get_tree()):
		if threat.global_position.distance_to(_player.global_position) < SONAR_REACH:
			Stealth.mark(threat, SONAR_LASTS)
			found += 1
	get_tree().call_group(&"hud", &"say", "Sonar: %d near you" % found if found > 0 else "Sonar: nobody near")
	Stealth.lure(get_tree(), _player.global_position, SONAR_HEARD)
	return true


## Sends the body the player carries, or one at their feet, up and away on
## a balloon. A captive is paid for at a discount; anyone else is simply
## gone. Returns why not, or "" if it went.
func send_up() -> String:
	var body := _player.carried
	if body == null:
		for other: Body in get_tree().get_nodes_in_group(&"bodies"):
			if not other.carried and other.global_position.distance_to(_player.global_position) < BALLOON_REACH:
				body = other
				break
	if body == null:
		return "Carry or stand over whoever is going up"
	if body.ransom > BALLOON_MOST:
		return "The dealer wants this one handed over in person"
	var from := _player.global_position + Vector3.UP * 2.2
	var up := PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * BALLOON_ROOM, 1)
	if not _player.get_world_3d().direct_space_state.intersect_ray(up).is_empty():
		return "A balloon needs open sky overhead"
	var paid := int(body.ransom * BALLOON_SHARE) if body.alive else 0
	if _player.carried == body:
		_player.drop_carried()
	# Anyone who watches somebody float away has something to report.
	get_tree().call_group(&"witnesses", &"witness_instant_crime", body.carry_crime, body.carry_crime_id)
	Balloon.lift(body, paid)
	return ""
