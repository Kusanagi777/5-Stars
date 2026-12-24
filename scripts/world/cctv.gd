class_name Cctv
extends Node3D
## The cameras of one building and the recorder they feed. What a camera
## sees is kept on the recorder at first and only goes to the police once
## it has uploaded, so a robber who finds the recorder in time can wipe it.
## Once the robber has left the building it uploads much sooner.

## Seconds before footage of a crime is with the police, and how many are
## left at most once the robber is out of the building.
const UPLOAD_TIME := 40.0
const UPLOAD_TIME_LEFT := 12.0
## How far from the recorder still counts as being in the building.
const INSIDE := 16.0
const WIPE_TIME := 3.0
const COLOR_RECORDER := Color(0.1, 0.1, 0.12)
const COLOR_IDLE := Color(0.2, 0.9, 0.3)
const COLOR_HOLDING := Color(1.0, 0.2, 0.15)

## Seconds until what is on the recorder uploads, or INF with nothing on it.
var upload_left := INF
var recorder: Interactable

# What has been recorded, as [crime, crime id, position] entries.
var _footage: Array[Array] = []
var _light: Node3D
var _player: Player


## A recorder at this node, on whatever shelf or counter it was put on.
static func create() -> Cctv:
	var cctv := Cctv.new()
	cctv.name = "Cctv"
	return cctv


func _ready() -> void:
	add_to_group(&"cctv")
	Greybox.box(self, "Recorder", Vector3(0, 0.08, 0), Vector3(0.42, 0.16, 0.3), COLOR_RECORDER, false)
	_light = Greybox.box(self, "Light", Vector3(0.14, 0.18, 0), Vector3(0.05, 0.05, 0.05), COLOR_IDLE, false)
	var label := Label3D.new()
	label.text = "CCTV RECORDER"
	label.font_size = 32
	label.outline_size = 8
	label.pixel_size = 0.005
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position.y = 0.36
	add_child(label)
	recorder = Interactable.create("wipe the camera footage", WIPE_TIME, &"", false, 1.0)
	recorder.tool_tag = &"smash"
	recorder.usable_when = func(_who: Player) -> bool: return not _footage.is_empty()
	recorder.completed.connect(func(_who: Player) -> void:
		wipe()
		Sfx.play_at(&"smash", global_position)
		get_tree().call_group(&"hud", &"say", "Footage wiped. Nobody will ever see it"))
	add_child(recorder)


## Puts a camera's recordings on this recorder.
func connect_camera(camera: SecurityCamera) -> void:
	camera.recorder = self


## A camera has a crime on film. Returns false if it was already there.
func record(crime: StringName, crime_id: int, position_seen: Vector3) -> bool:
	for entry in _footage:
		if entry[1] == crime_id:
			return false
	if Heat.is_reported(crime_id):
		return false
	if _footage.is_empty():
		upload_left = UPLOAD_TIME
	_footage.append([crime, crime_id, position_seen])
	return true


func wipe() -> void:
	_footage.clear()
	upload_left = INF


func _physics_process(delta: float) -> void:
	_light.material_override = Greybox.material(COLOR_IDLE if _footage.is_empty() else COLOR_HOLDING)
	if _footage.is_empty():
		return
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
	if _player != null and _player.global_position.distance_to(global_position) > INSIDE:
		upload_left = minf(upload_left, UPLOAD_TIME_LEFT)
	upload_left -= delta
	if upload_left <= 0.0:
		var sent := _footage.duplicate()
		wipe()
		for entry in sent:
			Heat.report_crime(entry[0], entry[1], entry[2])
