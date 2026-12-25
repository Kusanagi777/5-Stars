extends Node
## Autoload "Profile". What sort of criminal the player is, from a
## professional who takes what they came for and hurts nobody, to a psycho.
## It moves slowly, with every needless act of violence and every clean job,
## and the city treats the player accordingly. Saved with the game.

signal changed

enum Level { PROFESSIONAL, AGGRESSIVE, VIOLENT, PSYCHO }

## Every game starts a little way into "aggressive", where nothing about
## the city is any different.
const START := 30.0
const MOST := 100.0
## The score each level begins at, and what it is called.
const FROM: Array[float] = [0.0, 25.0, 55.0, 80.0]
const NAMES: Array[String] = ["Professional", "Aggressive", "Violent", "Psycho"]
const NOTES: Array[String] = [
	"Fences pay 10% more, witnesses are slower to call and cheaper to pay off.",
	"Nobody thinks anything special of you.",
	"Staff empty the till faster, but witnesses call sooner and cost more.",
	"People who see your face run. Tills empty at once, fences pay 10% less, and police shoot sooner.",
]
## What each act moves the score by.
const KILLED := 8.0
const KILLED_HELPLESS := 14.0
const KILLED_OFFICER := 5.0
const HURT := 1.5
const CLEAN_JOB := -2.0
const GOOD_DEED := -6.0
## A job is only clean if nobody has been hurt for this many seconds.
const CLEAN_TIME := 45.0
## Lying low: with no heat, the worst of it is forgotten this fast, a
## second, down to where every game starts.
const FADES := 1.0 / 90.0

const FENCE_RATE: Array[float] = [1.1, 1.0, 1.0, 0.9]
const REPORT_TIME: Array[float] = [1.3, 1.0, 0.85, 0.7]
const TILL_TIME: Array[float] = [1.0, 1.0, 0.75, 0.5]
const HUSH_MONEY: Array[float] = [0.7, 1.0, 1.7, 2.7]

var score := START
var level: Level:
	get:
		var found := Level.PROFESSIONAL
		for index in FROM.size():
			if score >= FROM[index]:
				found = index as Level
		return found

var _since_violence := INF
# Crimes already counted as clean jobs, by id.
var _counted: Dictionary[int, bool] = {}


func _process(delta: float) -> void:
	_since_violence += delta
	if score > START and Heat.heat <= 0.0:
		score = maxf(score - FADES * delta, START)


## The player has hurt or killed somebody who was no danger to them.
func hurt(killed: bool, was_helpless := false) -> void:
	_since_violence = 0.0
	_move((KILLED_HELPLESS if was_helpless else KILLED) if killed else HURT)


func hurt_officer(killed: bool, was_shooting: bool) -> void:
	_since_violence = 0.0
	# Shooting back is nobody's idea of going too far.
	if killed and not was_shooting:
		_move(KILLED_OFFICER)


## A job finished. It counts once, and only if it was done without harm.
func job_done(crime_id: int) -> void:
	if _counted.has(crime_id):
		return
	_counted[crime_id] = true
	if _since_violence >= CLEAN_TIME:
		_move(CLEAN_JOB)


func good_deed() -> void:
	_move(GOOD_DEED)


func fence_rate() -> float:
	return FENCE_RATE[level]


func report_time() -> float:
	return REPORT_TIME[level]


func till_time() -> float:
	return TILL_TIME[level]


func hush_money(usual: int) -> int:
	return roundi(usual * HUSH_MONEY[level] / 10.0) * 10


## True if people know the player's face and want none of it.
func is_feared() -> bool:
	return level == Level.PSYCHO and not Loadout.face_covered


func _move(by: float) -> void:
	var before := level
	score = clampf(score + by, 0.0, MOST)
	changed.emit()
	if level != before:
		get_tree().call_group(&"hud", &"say", "Criminal profile: %s. Your phone says what that means" % NAMES[level], 6.0)


func to_save() -> Dictionary:
	return {"score": score}


func from_save(data: Dictionary) -> void:
	score = clampf(float(data.get("score", START)), 0.0, MOST)
	changed.emit()


func reset() -> void:
	score = START
	_since_violence = INF
	_counted.clear()
	changed.emit()
