class_name Politician
extends Civilian
## A public figure out meeting people. They notice trouble like anyone, but
## have people to deal with it: at the first sign they are hurried to
## their car, and once they reach it the chance is gone.

const HURRY := 4.6
const REACHED := 2.6
const LINES: Array[String] = ["Lovely to meet you", "Vote Fang!", "Safer streets for all", "Thank you, thank you", "Tough on crime!"]
const SPEAK_EVERY := 6.0

var outing: PublicOuting
var _speak_wait := 2.0


func _routine_move(delta: float) -> Vector3:
	if not outing.is_hostile:
		_speak_wait -= delta
		if _speak_wait <= 0.0:
			_speak_wait = SPEAK_EVERY
			_speak(LINES.pick_random())
		return super(delta)
	var to_car := outing.car_spot() - global_position
	to_car.y = 0.0
	if to_car.length() < REACHED:
		outing.reached_car()
		return Vector3.ZERO
	return to_car.normalized() * HURRY


## They keep going whatever happens: the running is done by `_routine_move`.
func _wary_move(routine: Vector3) -> Vector3:
	return routine


func _update_held_up(_delta: float) -> void:
	pass


func _add_witnessed(seen: StringName, seen_id: int, where: Vector3) -> void:
	Heat.report_crime(seen, seen_id, where)
	outing.raise_alarm(null)


func hear_noise(noise_position: Vector3, noise_radius: float) -> void:
	if global_position.distance_to(noise_position) <= noise_radius:
		outing.raise_alarm(null)


func take_damage(amount: float) -> bool:
	outing.raise_alarm(null)
	return super(amount)


func knock_out(kidnap_id: int) -> Body:
	var body := super(kidnap_id)
	body.ransom = PublicOuting.RANSOM
	outing.lost_ward(body)
	return body


func die(killing: StringName, killing_id: int) -> void:
	super(killing, killing_id)
	outing.ward_died()
