class_name HeistGuard
extends Gangster
## Guards a heist: private security, a politician's bodyguard, or a
## soldier. They work the way a gang's guards do, but the law is on their
## side: only the player is their enemy, and the police leave them be.

enum Grade { SECURITY, BODYGUARD, SOLDIER, MARKSMAN }
## What each grade is: health, damage, seconds between shots, aim, gun
## range, how far they see, and the gun they carry.
const GRADES: Array[Dictionary] = [
	{"health": 120.0, "damage": 10.0, "every": 0.8, "aim": 0.5, "range": 20.0, "sight": 16.0, "gun": &"pistol", "color": Color(0.16, 0.18, 0.24)},
	{"health": 180.0, "damage": 9.0, "every": 0.5, "aim": 0.5, "range": 22.0, "sight": 18.0, "gun": &"smg", "color": Color(0.05, 0.05, 0.06)},
	{"health": 200.0, "damage": 14.0, "every": 0.5, "aim": 0.55, "range": 32.0, "sight": 24.0, "gun": &"rifle", "color": Color(0.24, 0.27, 0.16)},
	{"health": 150.0, "damage": 32.0, "every": 2.2, "aim": 0.85, "range": 60.0, "sight": 42.0, "gun": &"sniper_rifle", "color": Color(0.2, 0.22, 0.14)},
]
## One who stands at a post looks this far to either side of it.
const SCAN := 0.9
## A bodyguard this far out of place hurries back.
const OUT_OF_PLACE := 0.7
## How many times longer a good suit is put up with.
const RESPECT := 4.0

var grade := Grade.SECURITY
## Never leaves the spot, such as the top of a tower.
var stays_put := false
## Whoever they are walking with, and where they belong beside them.
var ward: Node3D
var place_beside := Vector3.ZERO

var _post_yaw := 0.0
var _scan_time := randf() * TAU


func _ready() -> void:
	var kind := GRADES[grade]
	color = kind["color"]
	look = &"civilian" if grade == Grade.BODYGUARD else &"police"
	super()
	remove_from_group(&"gangsters")
	add_to_group(&"heist_guards")
	max_health = kind["health"]
	health = max_health
	gun_damage = kind["damage"]
	gun_interval = kind["every"]
	gun_accuracy = kind["aim"]
	gun_range = kind["range"]
	weapon = kind["gun"]
	perception.view_range = kind["sight"]
	_post_yaw = rotation.y


func _is_hardened() -> bool:
	return grade != Grade.SECURITY


## Somebody who never leaves their post only looks toward a noise.
func lure(point: Vector3) -> bool:
	if stays_put or ward != null:
		hear_steps(point, INF)
		return false
	return super(point)


func _foes() -> Array[Node3D]:
	var foes: Array[Node3D] = []
	if not _player.is_riding and not _player.is_hidden:
		foes.append(_player)
	return foes


## Security and bodyguards take their time over somebody in a good suit.
## Soldiers do not care what anyone is wearing.
func _patience() -> float:
	var respected: bool = Loadout.ITEMS[Loadout.costume].get("respected", false) \
		and not _player.is_crouching and not _player.combat.is_armed
	return hideout.patience * (RESPECT if respected and grade in [Grade.SECURITY, Grade.BODYGUARD] else 1.0)


func _pockets() -> StringName:
	match grade:
		Grade.SECURITY:
			return &"guard"
		Grade.BODYGUARD:
			return &"tough"
	return &"soldier"


func _walk_beat() -> Vector3:
	if ward != null:
		return _keep_beside()
	if stays_put or waypoints.size() < 2:
		if not waypoints.is_empty() and not stays_put and _flat_distance(waypoints[0]) > 1.0:
			return _path_toward(waypoints[0], PACE)
		_scan_time += get_physics_process_delta_time() * 0.6
		rotation.y = lerp_angle(rotation.y, _post_yaw + sin(_scan_time) * SCAN, 0.05)
		return Vector3.ZERO
	return super()


## In step with whoever they protect, facing outward when they stop.
func _keep_beside() -> Vector3:
	if not is_instance_valid(ward):
		return Vector3.ZERO
	var spot := ward.global_position + place_beside
	var away := _flat_distance(spot)
	if away > OUT_OF_PLACE:
		return _path_toward(spot, clampf(away * 1.6, PACE, RUN))
	_face(global_position + (global_position - ward.global_position), get_physics_process_delta_time())
	return Vector3.ZERO


## These places are their own small worlds. Off the navigation mesh a
## guard goes straight there, never round by the city's streets.
func _path_toward(target: Vector3, speed: float) -> Vector3:
	if stays_put or NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO
	if _on_mesh(global_position) != global_position and _on_mesh(target) != target:
		return super(target, speed)
	var straight := target - global_position
	straight.y = 0.0
	return Vector3.ZERO if straight.length() < 0.5 else _round_walls(straight.normalized()) * speed
