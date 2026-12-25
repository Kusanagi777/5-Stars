class_name Heist
extends Stronghold
## One of the biggest jobs in the city: one prize worth more than anything
## else, kept by more and better armed guards the more it is worth. The
## guards are only there while the player is near. Once the prize is gone
## it takes a long while before there is another.

const GUARD_SCENE := "res://scenes/heist/heist_guard.tscn"
## The guards turn out when the player is this near, and go off duty when
## they are this far.
const WAKES := 130.0
const SLEEPS := 200.0
## Seconds before a prize that was taken has been replaced.
const REPLACED_AFTER := 1200.0

## When each prize was last taken, in milliseconds, by the heist's key.
static var _taken: Dictionary[StringName, int] = {}

var key := &""
var title := ""
## What the phone says about it.
var brief := ""
var prize := 0
## The crime the alarm reports.
var crime := &"heist"
var alarm_line := ""
## Seconds without a sight of the player before the guards stand down.
var calms := 20.0
var is_awake := false
## It is always in the same place, so it can go on the map.
var keeps_still := true

var _people: Node3D
var _crime_id := 0
var _guards_posted := 0


func _ready() -> void:
	add_to_group(&"strongholds")
	add_to_group(&"heists")
	if keeps_still:
		add_to_group(&"heist_places")
	# People stand in the world's own space.
	_people = Node3D.new()
	_people.name = "People"
	_people.top_level = true
	add_child(_people)
	_people.global_transform = Transform3D.IDENTITY


func _physics_process(delta: float) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as Player
		return
	var away := _player.global_position.distance_to(global_position)
	if not is_awake and away < WAKES and is_ready():
		is_awake = true
		_wake()
	elif is_awake and away > SLEEPS:
		is_awake = false
		settle()
		_sleep()
	if is_hostile:
		_since_seen += delta
		if _since_seen > calms:
			settle()


## False while the last prize has not been replaced.
func is_ready() -> bool:
	return not _taken.has(key) or Time.get_ticks_msec() - _taken[key] > REPLACED_AFTER * 1000.0


## The guards take their posts and the prize is put out.
func _wake() -> void:
	pass


func _sleep() -> void:
	for person in _people.get_children():
		person.queue_free()


## Puts a guard in the world. With one point they stand there; with more
## they walk between them. Points are measured from the middle of the heist.
func post_guard(grade: HeistGuard.Grade, points: Array[Vector3], yaw := 0.0) -> HeistGuard:
	var guard: HeistGuard = (load(GUARD_SCENE) as PackedScene).instantiate()
	guard.hideout = self
	guard.grade = grade
	guard.squad_index = _guards_posted
	_guards_posted += 1
	for point in points:
		guard.waypoints.append(to_global(point))
	guard.position = to_global(points[0]) + Vector3.UP * 0.1
	guard.rotation.y = yaw
	_people.add_child(guard, true)
	return guard


func raise_alarm(by: Gangster) -> void:
	if is_hostile or _player == null:
		return
	is_hostile = true
	_since_seen = 0.0
	last_seen = _player.global_position
	_crime_id = Heat.new_crime_id()
	Heat.report_crime(crime, _crime_id, _player.global_position)
	if by != null:
		by._speak("Intruder!")
	get_tree().call_group(&"hud", &"warn", alarm_line, 6.0)
	_on_alarm()


func _on_alarm() -> void:
	pass


func settle() -> void:
	if not is_hostile:
		return
	is_hostile = false
	_since_seen = 0.0
	for person in _people.get_children():
		if person is Gangster:
			person.perception.awareness = 0.0
	_on_settled()


func _on_settled() -> void:
	pass


## The prize has gone, and will not be back for a while.
func mark_taken() -> void:
	_taken[key] = Time.get_ticks_msec()
