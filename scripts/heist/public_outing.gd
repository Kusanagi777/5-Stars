class_name PublicOuting
extends Heist
## Councillor Fang meets the public on a pavement of the City Centre with
## bodyguards on every side. Nobody minds a passer-by, but the guards move
## people back who come close, and a drawn gun is enough to start them
## shooting. The councillor is worth nothing dead.

const RANSOM := 1_500_000
## The middle of the pavement they walk, how far each way, and where the
## car waits.
const AT := Vector3(-70.0, 0.06, -98.5)
const WALK := 24.0
const CAR_AT := Vector3(-70.0, 0.0, -101.6)
const POLITICIAN_SCENE := "res://scenes/heist/politician.tscn"
## Where the bodyguards walk around them. The pavement is narrow, so the
## ring is longer than it is wide.
const RING: Array[Vector3] = [
	Vector3(-3.2, 0, 0), Vector3(3.2, 0, 0), Vector3(-1.7, 0, 1.0), Vector3(1.7, 0, 1.0), Vector3(-1.7, 0, -1.0), Vector3(1.7, 0, -1.0),
]
## How close is too close, and how far off a gun is a threat.
const CLOSE := 4.2
const GUN_SEEN := 20.0
## If the car has been moved this far there is nothing to escape in.
const CAR_MOVED := 5.0
## Seconds before the next outing after one that was cut short.
const NEXT_OUTING := 300.0

var councillor: Politician
var limousine: Car
var captive: Body
var _next_wait := 0.0
var _announced := false


func _init() -> void:
	name = "PublicOuting"
	key = &"politician"
	keeps_still = false
	title = "Councillor Fang"
	brief = "Out meeting the public in the City Centre with six bodyguards. Take them alive, in a car's trunk if you can, to a dealer."
	prize = RANSOM
	crime = &"political_kidnapping"
	alarm_line = "The bodyguards are on to you! The councillor is being rushed to the car"
	radius = 14.0
	warnings = ["Step back, please", "Keep your distance", "Give the councillor some room"]
	patience = 3.0


func _ready() -> void:
	super()
	position = AT


func is_ready() -> bool:
	return super() and _next_wait <= 0.0


func _wake() -> void:
	position = AT
	councillor = (load(POLITICIAN_SCENE) as PackedScene).instantiate()
	councillor.outing = self
	councillor.model_kind = &"civilian"
	councillor.body_color = Color(0.1, 0.12, 0.3)
	councillor.wait_time = 7.0
	councillor.max_health = 160.0
	councillor.waypoints = PackedVector3Array([AT + Vector3(WALK, 0, 0), AT, AT - Vector3(WALK, 0, 0), AT])
	councillor.position = AT + Vector3.UP * 0.1
	_people.add_child(councillor)
	for beside in RING:
		var guard := post_guard(HeistGuard.Grade.BODYGUARD, [beside])
		guard.ward = councillor
		guard.place_beside = beside
	limousine = Car.create(Color.BLACK, Heat.new_crime_id())
	limousine.name = "Limousine"
	limousine.price = 9000
	limousine.position = CAR_AT
	limousine.rotation.y = PI / 2
	add_child(limousine)
	limousine.top_level = true
	limousine.global_position = CAR_AT
	limousine._paint_body(Color(0.03, 0.03, 0.035))
	if _announced:
		return
	_announced = true
	get_tree().call_group(&"hud", &"say", "Councillor Fang is out meeting the public nearby, with six bodyguards", 6.0)


func _physics_process(delta: float) -> void:
	_next_wait = maxf(_next_wait - delta, 0.0)
	super(delta)
	if not is_awake:
		return
	# The place to be kept away from is wherever the councillor is.
	if is_instance_valid(councillor) and not councillor.is_queued_for_deletion():
		global_position = councillor.global_position
	elif is_instance_valid(captive) and not captive.is_queued_for_deletion():
		global_position = captive.global_position
	elif captive != null:
		captive = null
		mark_taken()


func _sleep() -> void:
	super()
	# Whoever was carried off is no longer among them.
	if is_instance_valid(limousine) and not limousine.was_driven:
		limousine.queue_free()
	position = AT
	councillor = null
	if captive != null:
		captive = null
		mark_taken()


func car_spot() -> Vector3:
	return CAR_AT + Vector3(0, 0, 1.6)


## The councillor is in the car and away, if the car is still there. If it
## is not, they are stuck waiting where it should have been.
func reached_car() -> void:
	if not is_instance_valid(limousine) or limousine.driver != null or limousine.global_position.distance_to(CAR_AT) > CAR_MOVED \
			or limousine.tyres_flat:
		return
	councillor.queue_free()
	councillor = null
	_next_wait = NEXT_OUTING
	limousine._runaway_left = Car.RUNAWAY_TIME
	get_tree().call_group(&"hud", &"say", "The councillor got away. They will be out again in a few minutes", 6.0)
	get_tree().create_timer(Car.RUNAWAY_TIME - 1.0, false).timeout.connect(_drive_off.bind(limousine))


func _drive_off(car: Car) -> void:
	if is_instance_valid(car) and car.driver == null:
		car.queue_free()


## Knocked out: the guards who saw it will fight over them.
func lost_ward(body: Body) -> void:
	captive = body
	councillor = null
	get_tree().call_group(&"hud", &"say", "You have the councillor. Get them to a dealer alive: any car you can open has a trunk", 7.0)


func ward_died() -> void:
	councillor = null
	mark_taken()
	get_tree().call_group(&"hud", &"warn", "The councillor is dead, and worth nothing", 5.0)
	raise_alarm(null)


func holds(who: Player) -> bool:
	if who.is_riding or not _is_out():
		return false
	var away := who.global_position.distance_to(global_position)
	return away < CLOSE or (who.combat.is_armed and away < GUN_SEEN)


func is_being_robbed(who: Player) -> bool:
	return who.carried != null and who.carried == captive


func shoots_on_sight(who: Player) -> bool:
	return who.combat.is_armed or who.carried != null and who.carried == captive


func _is_out() -> bool:
	return councillor != null or captive != null
