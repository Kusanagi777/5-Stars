extends Node
## Autoload "Career". The climb from nobody in the slums to kingpin of the
## city centre. It is only about money: each rank is a home in a better
## part of town, and whoever can pay for the next one has it. The last is
## the penthouse of the man who runs the city now. Saved with the game.

## The rank changed.
signal changed
## The player has gone up in the world.
signal ranked_up(rank: int)

## The ranks in order. `jobs` is what is worth robbing at that rank: nothing
## pays but crime, and each home costs roughly ten to thirty jobs of the
## kind named before it. First guesses, to tune in play.
const RANKS: Array[Dictionary] = [
	{"name": "Nobody", "district": "The Slums", "jobs": "tills, quiet houses, plain cars and captives",
		"line": "A mattress, a hot plate and a pistol."},
	{"name": "Hustler", "district": "Industrial Estate", "jobs": "alarmed houses, expensive cars, cash machines and gangs",
		"line": "Out of the Slums. Rob people who have something."},
	{"name": "Operator", "district": "Maple Row", "jobs": "Meridian Trust, high security gangs and small banks",
		"line": "Small jobs will not buy what comes next."},
	{"name": "Underboss", "district": "City Centre", "jobs": "the richest vaults, armoured trucks and the three final jobs",
		"line": "One man is left above you, and he has named his price."},
	{"name": "Kingpin", "district": "City Centre", "jobs": "",
		"line": "The city is yours."},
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
	&"overalls": 1, &"angle_grinder": 1, &"backpack": 1, &"parachute": 1, &"laser_sight": 1,
	&"revolver": 1, &"sawn_off": 1, &"machine_pistol": 1, &"flashbang": 1, &"grenade": 1, &"spikes": 1, &"armour_plates": 1,
	&"tranquilliser_rifle": 1, &"balloon": 1, &"sleep_gas": 1,
	&"sonar": 2, &"camo": 2, &"sneaking_suit": 2,
	&"winch": 2, &"scanner": 2, &"shotgun": 2,
	&"suit": 2, &"safe_drill": 2, &"extended_magazines": 2, &"suppressors": 2, &"run_flats": 2,
	&"smg": 2, &"combat_shotgun": 2, &"jammer": 2, &"charge": 2,
	&"rifle": 3,
	&"riot_gear": 3, &"cargo_rig": 3, &"sniper_rifle": 3, &"machine_gun": 3, &"grenade_launcher": 3,
	&"rocket_launcher": 3, &"rocket": 3,
}
## How much heat a crime brings in a district the player has made theirs.
const TURF_HEAT := 0.75

var rank := 0
var is_kingpin: bool:
	get:
		return rank == KINGPIN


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
	return {"rank": rank}


## Saves from before there were ranks start at the bottom, with everything
## the player already had.
func from_save(data: Dictionary) -> void:
	rank = clampi(int(data.get("rank", 0)), 0, KINGPIN)
	changed.emit()


func reset() -> void:
	rank = 0
	changed.emit()
