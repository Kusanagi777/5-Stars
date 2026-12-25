extends Node
## Autoload "Career". The climb from nobody in the slums to kingpin of the
## city centre. It is only about money: each rank is a home in a better
## part of town, and whoever can pay for the next one has it. The last is
## the penthouse of the man who runs the city now. Saved with the game.

## The rank or the cut changed.
signal changed
## The player has gone up in the world.
signal ranked_up(rank: int)

## The ranks in order. `cut` is the dollars a minute the district pays once
## the player has left it for the next rank. It has to grow with the
## prices, because what a job pays does not. First guesses, to tune in play.
const RANKS: Array[Dictionary] = [
	{"name": "Nobody", "district": "The Slums", "cut": 2500,
		"line": "A mattress, a hot plate and a pistol."},
	{"name": "Hustler", "district": "Industrial Estate", "cut": 12500,
		"line": "The Slums pay you now."},
	{"name": "Operator", "district": "Maple Row", "cut": 40000,
		"line": "Nice houses, nice alarms, and money coming in."},
	{"name": "Underboss", "district": "City Centre", "cut": 100000,
		"line": "One man is left above you, and he has named his price."},
	{"name": "Kingpin", "district": "City Centre", "cut": 0,
		"line": "The city pays you now."},
]
const KINGPIN := 4
## The home that comes with each rank: its price, where its owner stands on
## coming home, and where it is bought if that is somewhere else.
const HOMES: Array[Dictionary] = [
	{"name": "Shack", "price": 0, "spot": Vector3(87.0, 0.06, 112.5)},
	{"name": "Lock-up", "price": 25_000, "spot": Vector3(66.0, 0.06, 28.5)},
	{"name": "Garden flat", "price": 250_000, "spot": Vector3(0.0, 0.06, 74.0)},
	{"name": "Hideout", "price": 2_000_000, "spot": Vector3(-21.0, 0.06, -28.5)},
	{"name": "Penthouse", "price": 10_000_000, "spot": Vector3(14.5, 18.35, 19.5), "sold_at": Vector3(20.0, 0.06, 28.2)},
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
## Seconds between telling everyone how the waiting cut has grown.
const CUT_NEWS := 5.0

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

var _news_wait := 0.0


func _process(delta: float) -> void:
	if rank == 0:
		return
	var full := cut_rate * CUT_MINUTES
	if cut >= full:
		return
	cut = minf(cut + cut_rate / 60.0 * delta, full)
	_news_wait -= delta
	if _news_wait <= 0.0 or cut >= full:
		_news_wait = CUT_NEWS
		changed.emit()


## The home that makes the player the next rank, or empty at the top.
func next_home() -> Dictionary:
	return HOMES[rank + 1] if rank < KINGPIN else {}


## Buys the next home. Returns false if the money is not there.
func move_up() -> bool:
	if rank >= KINGPIN or not Wallet.spend(next_home()["price"]):
		return false
	rank += 1
	changed.emit()
	ranked_up.emit(rank)
	return true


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


## Where the next home is bought, on the map. Infinite at the top.
func next_place() -> Vector2:
	var home := next_home()
	return CityMap.flat(home.get("sold_at", home["spot"])) if not home.is_empty() else Vector2.INF


func to_save() -> Dictionary:
	return {"rank": rank, "cut": cut}


## Saves from before there were ranks start at the bottom, with everything
## the player already had.
func from_save(data: Dictionary) -> void:
	rank = clampi(int(data.get("rank", 0)), 0, KINGPIN)
	cut = maxf(float(data.get("cut", 0.0)), 0.0)
	changed.emit()


func reset() -> void:
	rank = 0
	cut = 0.0
	changed.emit()
