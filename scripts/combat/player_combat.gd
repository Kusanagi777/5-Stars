class_name PlayerCombat
extends Node
## The player's attacks. One equipped weapon is drawn at a time, or none for
## fists. Attacks are instant: whatever is under the crosshair within range
## is hit.

const FISTS: Dictionary = {"name": "Fists", "damage": 34.0, "interval": 0.5, "range": 2.2, "noise": 0.0}
const HIT_MASK := 21  # World, NPCs and vehicles.
const TRACER_TIME := 0.06
const TRACER_COLOR := Color(1.0, 0.9, 0.5)

## The drawn weapon's item id, or &"" for fists.
var drawn := &""
var is_armed: bool:
	get:
		return drawn != &""
var weapon_name: String:
	get:
		return _stats()["name"]

var _cooldown := 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = $"../CameraPivot/SpringArm3D/Camera3D"
@onready var _pivot: Node3D = $"../CameraPivot"


func _ready() -> void:
	Loadout.changed.connect(_on_loadout_changed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("weapon_1"):
		draw(Loadout.side_arms[0] if Loadout.side_arms.size() > 0 else &"")
	elif event.is_action_pressed("weapon_2"):
		draw(Loadout.side_arms[1] if Loadout.side_arms.size() > 1 else &"")
	elif event.is_action_pressed("weapon_3"):
		draw(Loadout.heavy_back)
	elif event.is_action_pressed("weapon_4"):
		draw(Loadout.heavy_hip)
	elif event.is_action_pressed("holster"):
		draw(&"")
	elif event.is_action_pressed("weapon_next"):
		cycle(1)
	elif event.is_action_pressed("weapon_previous"):
		cycle(-1)


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	# A click that is only there to recapture the mouse is not an attack.
	var stray_click := (
		Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	)
	if Input.is_action_pressed("fire") and not stray_click:
		attack()


## Draws an equipped weapon, or holsters with &"".
func draw(id: StringName) -> void:
	if id == &"" or Loadout.is_equipped(id):
		drawn = id


## Steps through fists and every equipped weapon, forward or back.
func cycle(step: int) -> void:
	var choices: Array[StringName] = [&""]
	choices.append_array(Loadout.side_arms)
	for heavy in [Loadout.heavy_back, Loadout.heavy_hip]:
		if heavy != &"":
			choices.append(heavy)
	drawn = choices[posmod(choices.find(drawn) + step, choices.size())]


## Attacks with the drawn weapon if it is ready. Returns true if it fired.
func attack() -> bool:
	if _cooldown > 0.0 or _player.is_stunned or _player.carried != null or _player.vehicle != null:
		return false
	var stats := _stats()
	var weapon_range: float = stats["range"]
	var noise: float = stats["noise"]
	_cooldown = stats["interval"]

	# Start the ray level with the player so nothing behind them is hit.
	var direction: Vector3 = -_camera.global_basis.z
	var from := _camera.global_position + direction * _camera.global_position.distance_to(_pivot.global_position)
	var to := from + direction * weapon_range
	var query := PhysicsRayQueryParameters3D.create(from, to, HIT_MASK, [_player.get_rid()])
	var hit := _player.get_world_3d().direct_space_state.intersect_ray(query)
	var victim := hit.get("collider") as Node
	if is_armed:
		_show_tracer(_player.get_aim_point(), hit.get("position", to))

	if noise > 0.0:
		get_tree().call_group(&"witnesses", &"hear_noise", _player.global_position, noise)

	if victim is Civilian and stats.get("tranquilliser", false):
		victim.knock_out(_commit(&"kidnapping"))
	elif victim != null and victim.has_method(&"take_damage"):
		resolve_hit(victim, stats["damage"])
	elif is_armed and noise > 0.0:
		_commit(&"shots_fired")
	return true


func resolve_hit(victim: Node, damage: float) -> void:
	var is_officer := victim is Officer
	var killed: bool = victim.take_damage(damage)
	var crime := &"assault"
	if killed:
		crime = &"murder_officer" if is_officer else &"murder"
	var crime_id := _commit(crime)
	if is_officer:
		# Officers have radios: an attack on one is always reported.
		Heat.report_crime(crime, crime_id, _player.global_position)
	if killed:
		victim.die(crime, crime_id)
	else:
		victim.witness_instant_crime(crime, crime_id, true)


## A brief streak from the player to where the shot landed.
func _show_tracer(from: Vector3, to: Vector3) -> void:
	var length := from.distance_to(to)
	if length < 0.5:
		return
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.03, 0.03, length)
	mesh.material = Greybox.material(TRACER_COLOR)
	var tracer := MeshInstance3D.new()
	tracer.mesh = mesh
	_player.get_parent().add_child(tracer)
	tracer.look_at_from_position(from.lerp(to, 0.5), to)
	get_tree().create_timer(TRACER_TIME).timeout.connect(tracer.queue_free)


## Registers a crime that happens in an instant with everyone who can see it.
func _commit(crime: StringName) -> int:
	var crime_id := Heat.new_crime_id()
	get_tree().call_group(&"witnesses", &"witness_instant_crime", crime, crime_id)
	return crime_id


func _stats() -> Dictionary:
	return Loadout.ITEMS[drawn] if drawn != &"" else FISTS


func _on_loadout_changed() -> void:
	if drawn != &"" and not Loadout.is_equipped(drawn):
		drawn = &""
