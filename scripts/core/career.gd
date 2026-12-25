extends Node
## Autoload "Career". The climb from nobody in the slums to kingpin of the
## city centre. Each rank has a district and a short list of goals there;
## with the goals done the player can buy a home in the next district,
## which is what makes them the next rank. The last goal is to take the
## penthouse off the man who runs the city now. Saved with the game.

## Anything about the career changed: rank, progress or the cut.
signal changed
## A goal moved, for the display to show.
signal progressed
## The player has gone up in the world.
signal ranked_up(rank: int)

## The ranks in order. Every rank but the last has:
##   goals:  what has to be done. `kind` is the event that counts towards it
##           (see `did`), `district` limits it to one part of the city, `at`
##           is where the phone sends the player for it.
##   cut:    dollars a minute the district pays once the player has left it
##           for the next rank.
## Prices, counts and sums are first guesses, to tune in play.
const RANKS: Array[Dictionary] = [
	{"name": "Nobody", "district": "The Slums", "cut": 30,
		"line": "A mattress, a hot plate and a pistol. Make a name here first.",
		"goals": [
			{"kind": &"earn", "need": 1500, "text": "Earn $1,500"},
			{"kind": &"burglary", "need": 2, "text": "Break into homes in the Slums", "district": "The Slums", "at": Vector2(62.5, 56.0)},
			{"kind": &"gang", "need": 1, "text": "Clean out the gang's yard", "district": "The Slums", "at": Vector2(72.0, 88.5)},
		]},
	{"name": "Hustler", "district": "Industrial Estate", "cut": 70,
		"line": "Cars and people: whatever moves, you move it.",
		"goals": [
			{"kind": &"earn", "need": 4000, "text": "Earn $4,000"},
			{"kind": &"car", "need": 3, "text": "Sell stolen cars", "at": Vector2(116.5, 18.0)},
			{"kind": &"captive", "need": 1, "text": "Deliver a captive to a dealer", "at": Vector2(112.0, 23.0)},
		]},
	{"name": "Operator", "district": "Maple Row", "cut": 120,
		"line": "Nice houses, nice alarms, and neighbours who call the police.",
		"goals": [
			{"kind": &"earn", "need": 8000, "text": "Earn $8,000"},
			{"kind": &"burglary", "need": 5, "text": "Break into homes in Maple Row", "district": "Maple Row", "at": Vector2(0.0, 56.0)},
			{"kind": &"escape", "need": 1, "text": "Shake off a three-star chase"},
		]},
	{"name": "Underboss", "district": "City Centre", "cut": 400,
		"line": "One man is left above you. Qiu lives at the top of his tower.",
		"goals": [
			{"kind": &"earn", "need": 15000, "text": "Earn $15,000"},
			{"kind": &"store_robbery", "need": 1, "text": "Rob the corner store", "district": "City Centre", "at": Vector2(-19.5, 28.5)},
			{"kind": &"trust_safe", "need": 1, "text": "Empty the Meridian Trust safe", "at": Vector2(8.5, -28.5)},
			{"kind": &"takeover", "need": 1, "text": "Take Qiu's penthouse", "at": Vector2(20.0, 28.5)},
		]},
	{"name": "Kingpin", "district": "City Centre", "cut": 0, "goals": [],
		"line": "The city pays you now."},
]
const KINGPIN := 4
## The home that comes with each rank: its price, and where its owner
## stands on coming home.
const HOMES: Array[Dictionary] = [
	{"name": "Shack", "price": 0, "spot": Vector3(87.0, 0.06, 112.5)},
	{"name": "Lock-up", "price": 1500, "spot": Vector3(66.0, 0.06, 28.5)},
	{"name": "Garden flat", "price": 4000, "spot": Vector3(0.0, 0.06, 74.0)},
	{"name": "Hideout", "price": 10000, "spot": Vector3(-21.0, 0.06, -28.5)},
	{"name": "Penthouse", "price": 0, "spot": Vector3(14.5, 18.35, 19.5)},
]
## The rank from which the dealer will sell something. Anything not named
## here is for sale to anybody.
const SOLD_FROM: Dictionary[StringName, int] = {
	&"ski_mask": 1, &"wiring_kit": 1, &"duffel_bag": 1, &"silenced_pistol": 1, &"tranquilliser": 1,
	&"winch": 2, &"scanner": 2, &"shotgun": 2,
	&"rifle": 3,
}
## The cut stops growing after this many minutes without being collected.
const CUT_MINUTES := 15.0
## How much heat a crime brings in a district the player has made theirs.
const TURF_HEAT := 0.75
const ESCAPE_STARS := 3

var rank := 0
## The cut of the player's districts that is waiting at home.
var cut := 0.0
var is_kingpin: bool:
	get:
		return rank == KINGPIN
## Dollars a minute from the districts the player has made theirs.
var cut_rate: int:
	get:
		var total := 0
		for index in rank:
			total += RANKS[index]["cut"]
		return total

# How far along each goal of this rank is, by kind. Earnings are counted
# from what had been earned when the rank began.
var _counts: Dictionary[StringName, int] = {}
var _earned_from := 0
# Crimes already counted, so that one job is not two.
var _counted: Dictionary[int, bool] = {}
var _was_chased := false
var _last_earned := 0


func _ready() -> void:
	Wallet.changed.connect(_on_wallet_changed)
	Heat.stars_changed.connect(_on_stars_changed)


func _process(delta: float) -> void:
	if rank == 0:
		return
	var before := cut
	cut = maxf(minf(cut + cut_rate / 60.0 * delta, cut_rate * CUT_MINUTES), cut)
	if int(cut / 100.0) != int(before / 100.0):
		changed.emit()


## Something the player has finished doing, and where. `crime_id` stops
## stages of one job counting twice.
func did(kind: StringName, at: Vector3, crime_id := 0) -> void:
	if crime_id != 0:
		if _counted.has(crime_id):
			return
		_counted[crime_id] = true
	for goal: Dictionary in goals():
		if goal["kind"] != kind or is_done(goal):
			continue
		if goal.has("district") and Districts.at(at)["name"] != goal["district"]:
			continue
		_counts[kind] = _counts.get(kind, 0) + 1
		_moved(goal)


## What this rank still asks for, done or not.
func goals() -> Array:
	return RANKS[rank]["goals"]


func progress(goal: Dictionary) -> int:
	var done := Wallet.total_earned - _earned_from if goal["kind"] == &"earn" else int(_counts.get(goal["kind"], 0))
	return clampi(done, 0, goal["need"])


func is_done(goal: Dictionary) -> bool:
	return progress(goal) >= goal["need"]


## A goal as a line of text, with how far along it is.
func describe(goal: Dictionary) -> String:
	if is_done(goal):
		return "%s   Done" % goal["text"]
	if goal["kind"] == &"earn":
		return "%s   $%s so far" % [goal["text"], UiTheme.grouped(progress(goal))]
	return "%s   %d of %d" % [goal["text"], progress(goal), goal["need"]] if goal["need"] > 1 else goal["text"]


## True once everything the rank asks for is done and the next home is for
## sale. The takeover ends its rank by itself.
func can_move_up() -> bool:
	return rank < KINGPIN - 1 and goals().all(is_done)


## True once nothing but the penthouse stands between the player and the city.
func can_take_city() -> bool:
	return rank == KINGPIN - 1 and goals().all(func(goal: Dictionary) -> bool:
		return goal["kind"] == &"takeover" or is_done(goal))


## Buys the home of the next rank. Returns false if it is not time yet, or
## the money is not there.
func move_up() -> bool:
	if not can_move_up() or not Wallet.spend(HOMES[rank + 1]["price"]):
		return false
	_rise()
	return true


## Qiu and his crew are gone, and the city has a new kingpin.
func take_city() -> void:
	if can_take_city():
		_rise()


func owns_home(index: int) -> bool:
	return index <= rank


## Where the player comes home to: the best place they have.
func home_spot() -> Vector3:
	return HOMES[rank]["spot"]


## Hands over the cut that is waiting. Returns what it came to.
func collect() -> int:
	var paid := int(cut)
	cut = 0.0
	if paid > 0:
		Wallet.add_cash(paid)
	changed.emit()
	return paid


## Scales heat in a district by whose it is.
func turf_heat(district: String) -> float:
	for index in rank:
		if RANKS[index]["district"] == district:
			return TURF_HEAT
	return 1.0


## The rank the dealer wants to see before selling something, or "" if the
## player is good for it. `level` is for upgrades: the level being bought.
func sale_refusal(id: StringName, level := 0) -> String:
	var needed := maxi(SOLD_FROM.get(id, 0), level - 1)
	return "" if rank >= needed else RANKS[needed]["name"]


## Where to go next: the first goal left with a place to it, or the home
## that is for sale. Infinite if there is nowhere in particular.
func next_place() -> Vector2:
	if can_move_up():
		return CityMap.flat(HOMES[rank + 1]["spot"])
	for goal: Dictionary in goals():
		if goal.has("at") and not is_done(goal):
			return goal["at"]
	return Vector2.INF


## The police have caught the player, so whatever chase was on did not end
## with them getting away.
func caught() -> void:
	_was_chased = false


func to_save() -> Dictionary:
	var counts := {}
	for kind in _counts:
		counts[String(kind)] = _counts[kind]
	return {"rank": rank, "counts": counts, "earned_from": _earned_from, "cut": cut}


## Saves from before there were ranks start at the bottom, with everything
## the player already had. Call after the wallet has been loaded.
func from_save(data: Dictionary) -> void:
	_clear()
	rank = clampi(int(data.get("rank", 0)), 0, KINGPIN)
	_earned_from = int(data.get("earned_from", Wallet.total_earned))
	cut = maxf(float(data.get("cut", 0.0)), 0.0)
	var counts: Variant = data.get("counts")
	if counts is Dictionary:
		for kind: String in counts:
			_counts[StringName(kind)] = int(counts[kind])
	changed.emit()


func reset() -> void:
	_clear()
	changed.emit()


func _clear() -> void:
	rank = 0
	cut = 0.0
	_counts.clear()
	_counted.clear()
	_earned_from = Wallet.total_earned
	_last_earned = Wallet.total_earned
	_was_chased = false


func _rise() -> void:
	rank += 1
	_counts.clear()
	_earned_from = Wallet.total_earned
	_last_earned = Wallet.total_earned
	changed.emit()
	ranked_up.emit(rank)


func _on_wallet_changed() -> void:
	if Wallet.total_earned == _last_earned:
		return
	var before := _last_earned
	_last_earned = Wallet.total_earned
	for goal: Dictionary in goals():
		if goal["kind"] == &"earn" and before - _earned_from < goal["need"]:
			_moved(goal)


func _on_stars_changed(stars: int) -> void:
	if stars >= ESCAPE_STARS:
		_was_chased = true
	elif stars <= 1 and _was_chased:
		_was_chased = false
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		did(&"escape", player.global_position if player != null else Vector3.ZERO)


func _moved(goal: Dictionary) -> void:
	changed.emit()
	progressed.emit()
	if not is_done(goal):
		return
	if can_move_up():
		var home := HOMES[rank + 1]
		get_tree().call_group(&"hud", &"say", "Time to move up: buy the %s in %s" % [
			home["name"].to_lower(), RANKS[rank + 1]["district"]], 9.0)
	elif can_take_city():
		get_tree().call_group(&"hud", &"say", "Only Qiu is left. Take the lift at his tower", 9.0)
	else:
		get_tree().call_group(&"hud", &"say", "Done: %s" % goal["text"], 5.0)
