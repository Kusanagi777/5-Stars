class_name Catalogue
## Everything the player can own, carry or find, and what it does. The
## loadout keeps track of what they have; this only says what there is.

## Everything there is, in shop order within its kind. Prices and effects
## are starting values, to tune in play.
##   kind:       costume, tool, side_arm, heavy, melee, gadget or ammo.
##               Gadgets and ammunition are used up, and carried up to `most`.
##   visibility: multiplies how quickly witnesses notice the player.
##   heat:       multiplies heat from reported crimes.
##   speeds:     multiplies how long jobs of each kind take, by tool tag.
##   loot_capacity: how many pieces of loot can be carried.
##   damage, interval, range, noise: weapon stats. A civilian has 100 health;
##               noise is how far away, in metres, the shot is heard.
##   magazine, reload: rounds held, and seconds to reload.
##   spread:     degrees a shot from the hip can stray. Aimed shots do not.
##   daze:       seconds a hit leaves an officer unable to act.
##   zoom:       the camera's field of view when aiming, for a scope.
##   fires:      what it launches instead of a bullet, used up from stock.
##   pace:       multiplies sprinting speed.
##   protection: multiplies the harm done to the wearer.
##   quiet:      footsteps are not heard, short of a sprint.
##   sleeps:     its darts put police, guards and gangsters to sleep too.
##   keeps:      a gadget that is used again and again, not used up.
##   noisy:      using it on a job is heard this far away, in metres. The
##               player works without it while crouched.
##   heft:       multiplies all walking and running with it in the hands.
##   respected:  private guards are slower to move the wearer on.
const ITEMS: Dictionary[StringName, Dictionary] = {
	&"street": {"name": "Street clothes", "kind": "costume", "price": 0,
		"description": "What you walked in wearing.", "color": Color(0.2, 0.45, 0.85)},
	&"hoodie": {"name": "Dark hoodie", "kind": "costume", "price": 300,
		"description": "Witnesses notice you 25% slower, and your footsteps are silent unless you sprint.",
		"color": Color(0.16, 0.17, 0.2), "visibility": 0.75, "quiet": true},
	&"ski_mask": {"name": "Ski mask", "kind": "costume", "price": 400,
		"description": "Hides your face. Reports add 40% less heat, but you are noticed 25% faster.",
		"color": Color(0.05, 0.05, 0.05), "heat": 0.6, "visibility": 1.25, "covers_face": true},
	&"tracksuit": {"name": "Tracksuit", "kind": "costume", "price": 600,
		"description": "Sprint 8% faster.", "color": Color(0.55, 0.1, 0.14), "pace": 1.08},
	&"overalls": {"name": "Work overalls", "kind": "costume", "price": 1500,
		"description": "You look like you belong. Noticed 15% slower, and guards do not follow you for sneaking about.",
		"color": Color(0.85, 0.45, 0.1), "visibility": 0.85, "belongs": true},
	&"suit": {"name": "Tailored suit", "kind": "costume", "price": 12_000,
		"description": "You look like you were invited. Security and bodyguards let you hang about four times as long, unless you creep or draw a gun.",
		"color": Color(0.07, 0.08, 0.12), "respected": true},
	&"riot_gear": {"name": "Riot gear", "kind": "costume", "price": 40_000,
		"description": "Hides your face and takes 30% off every hit. You are noticed 40% faster.",
		"color": Color(0.12, 0.14, 0.12), "visibility": 1.4, "covers_face": true, "protection": 0.7},
	&"bandana": {"name": "Bandana", "kind": "tool", "price": 150,
		"description": "Pull it up (H or D-pad down) before a crime and nobody can describe your face. People notice you 25% faster while it is up."},
	&"crowbar": {"name": "Crowbar", "kind": "tool", "price": 250,
		"description": "Registers and display cases open in half the time. Helps a little with doors.",
		"speeds": {&"smash": 0.5, &"lock": 0.7}},
	&"lock_picks": {"name": "Lock picks", "kind": "tool", "price": 200,
		"description": "Doors open three times faster, and silently.", "speeds": {&"lock": 0.35}},
	&"slim_jim": {"name": "Slim jim", "kind": "tool", "price": 300,
		"description": "Opens a car door quietly, without smashing the window."},
	&"wiring_kit": {"name": "Wiring kit", "kind": "tool", "price": 350,
		"description": "Hot-wires a car in less than half the time.", "speeds": {&"wire": 0.4}},
	&"angle_grinder": {"name": "Angle grinder", "kind": "tool", "price": 2500,
		"description": "Display cases, strongboxes and money doors open in under a third of the time, and door locks in half. Heard 18 metres away: crouch to work without it.",
		"speeds": {&"smash": 0.3, &"lock": 0.5}, "noisy": 18.0},
	&"safe_drill": {"name": "Safe drill", "kind": "tool", "price": 15_000,
		"description": "Locks, safes and bank vaults open in under a third of the time.",
		"speeds": {&"safe": 0.3, &"lock": 0.3}},
	&"winch": {"name": "Winch", "kind": "tool", "price": 450,
		"description": "Park with your back bumper by a cash machine, hook it up, and drive off with it."},
	&"duffel_bag": {"name": "Duffel bag", "kind": "tool", "price": 500,
		"description": "Carry six pieces of loot instead of three. Every piece past the third slows your sprint.", "loot_capacity": 6},
	&"backpack": {"name": "Hiking pack", "kind": "tool", "price": 5000,
		"description": "Carry nine pieces of loot. Every piece past the third slows your sprint, and with nine you cannot climb.", "loot_capacity": 9},
	&"cargo_rig": {"name": "Cargo rig", "kind": "tool", "price": 50_000,
		"description": "Carry fourteen pieces of loot. Every piece past the third slows your sprint, and from nine you cannot climb.", "loot_capacity": 14},
	&"running_shoes": {"name": "Running shoes", "kind": "tool", "price": 900,
		"description": "Jump further at a sprint, and land softly from higher up."},
	&"climbing_gloves": {"name": "Climbing gloves", "kind": "tool", "price": 1200,
		"description": "Jump and haul yourself onto things up to 3.3 metres high, and climb ladders half as fast again. Drainpipes too, which are slow going without."},
	&"parachute": {"name": "Parachute", "kind": "tool", "price": 4000,
		"description": "Press jump in mid air to open it and glide. Press again to let go. It opens once, then takes four seconds on the ground to repack."},
	&"extended_magazines": {"name": "Extended magazines", "kind": "tool", "price": 8000,
		"description": "Every gun that takes a magazine holds half as many rounds again."},
	&"suppressors": {"name": "Suppressors", "kind": "tool", "price": 20_000,
		"description": "Pistols, submachine guns and the rifle are heard at under a third of the distance. They do not fit a sniper rifle."},
	&"run_flats": {"name": "Run-flat tyres", "kind": "tool", "price": 9000,
		"description": "Burst tyres carry you for another 30 seconds before they go flat."},
	&"scanner": {"name": "Police scanner", "kind": "tool", "price": 600,
		"description": "Shows how far away the nearest officer is."},
	&"pistol": {"name": "Pistol", "kind": "side_arm", "price": 400,
		"description": "Concealed side arm. Loud.",
		"damage": 50.0, "interval": 0.35, "range": 40.0, "noise": 40.0,
		"magazine": 12, "reload": 1.2, "spread": 3.0},
	&"silenced_pistol": {"name": "Silenced pistol", "kind": "side_arm", "price": 900,
		"description": "Concealed side arm. Only heard close by.",
		"damage": 45.0, "interval": 0.4, "range": 35.0, "noise": 8.0,
		"magazine": 10, "reload": 1.3, "spread": 3.0},
	&"stun_gun": {"name": "Stun gun", "kind": "side_arm", "price": 650,
		"description": "Silent, and only good up close. Drops a civilian alive and leaves an officer helpless for five seconds.",
		"damage": 0.0, "interval": 0.5, "range": 6.0, "noise": 0.0, "tranquilliser": true, "daze": 5.0,
		"magazine": 1, "reload": 2.5, "spread": 1.0},
	&"tranquilliser": {"name": "Tranquilliser pistol", "kind": "side_arm", "price": 700,
		"description": "Silent. Puts anyone to sleep for a minute and a half: at once with a dart in the head, after a few seconds anywhere else. Armoured police and guards need the head.",
		"damage": 0.0, "interval": 0.3, "range": 20.0, "noise": 0.0, "tranquilliser": true, "sleeps": true,
		"magazine": 1, "reload": 1.5, "spread": 2.0},
	&"revolver": {"name": "Heavy revolver", "kind": "side_arm", "price": 1800,
		"description": "Six slow, very hard shots. Kills most people with one or two.",
		"damage": 95.0, "interval": 0.7, "range": 50.0, "noise": 55.0,
		"magazine": 6, "reload": 2.4, "spread": 3.5},
	&"sawn_off": {"name": "Sawn-off shotgun", "kind": "side_arm", "price": 1400,
		"description": "A shotgun you can hide. Two shells, deadly at arm's length.",
		"damage": 140.0, "interval": 0.4, "range": 9.0, "noise": 60.0,
		"magazine": 2, "reload": 1.8, "spread": 5.0},
	&"machine_pistol": {"name": "Machine pistol", "kind": "side_arm", "price": 4000,
		"description": "Hold to spray. The best thing to fire from a car.",
		"damage": 28.0, "interval": 0.09, "range": 30.0, "noise": 45.0,
		"magazine": 24, "reload": 1.6, "spread": 5.0},
	&"shotgun": {"name": "Shotgun", "kind": "heavy", "price": 1200,
		"description": "Kills in one hit at short range. Officers who see it add heat.",
		"damage": 150.0, "interval": 1.0, "range": 14.0, "noise": 60.0,
		"magazine": 6, "reload": 2.4, "spread": 4.0},
	&"smg": {"name": "Submachine gun", "kind": "heavy", "price": 6000,
		"description": "Hold to fire. A big magazine and little kick.",
		"damage": 34.0, "interval": 0.08, "range": 45.0, "noise": 50.0,
		"magazine": 40, "reload": 1.9, "spread": 3.5},
	&"combat_shotgun": {"name": "Combat shotgun", "kind": "heavy", "price": 12_000,
		"description": "Ten shells as fast as you can pull the trigger.",
		"damage": 125.0, "interval": 0.35, "range": 16.0, "noise": 60.0,
		"magazine": 10, "reload": 2.8, "spread": 4.5},
	&"rifle": {"name": "Rifle", "kind": "heavy", "price": 2000,
		"description": "Fast and long-ranged. Officers who see it add heat.",
		"damage": 80.0, "interval": 0.25, "range": 80.0, "noise": 60.0,
		"magazine": 30, "reload": 2.0, "spread": 4.0},
	&"sniper_rifle": {"name": "Sniper rifle", "kind": "heavy", "price": 30_000,
		"description": "Aim to look down the scope. Nobody survives a hit, however far away.",
		"damage": 320.0, "interval": 1.4, "range": 220.0, "noise": 80.0, "zoom": 14.0,
		"magazine": 5, "reload": 2.8, "spread": 8.0},
	&"machine_gun": {"name": "Machine gun", "kind": "heavy", "price": 75_000,
		"description": "A hundred rounds without stopping. Slow to reload, and slow to move with in your hands.",
		"damage": 60.0, "interval": 0.09, "range": 90.0, "noise": 70.0,
		"magazine": 100, "reload": 4.5, "spread": 5.0, "heft": 0.6},
	&"grenade_launcher": {"name": "Grenade launcher", "kind": "heavy", "price": 90_000,
		"description": "Throws the grenades you carry much further. They go off where they land.",
		"damage": 0.0, "interval": 0.9, "range": 60.0, "noise": 30.0, "fires": &"grenade",
		"magazine": 1, "reload": 1.4, "spread": 1.5},
	&"rocket_launcher": {"name": "Rocket launcher", "kind": "heavy", "price": 250_000,
		"description": "Wrecks police cars and brings down helicopters. Rockets are sold separately.",
		"damage": 0.0, "interval": 1.0, "range": 200.0, "noise": 80.0, "fires": &"rocket",
		"magazine": 1, "reload": 2.6, "spread": 1.0},

	&"bat": {"name": "Baseball bat", "kind": "melee", "price": 200,
		"description": "A long reach, and it knocks people off their feet.",
		"damage": 65.0, "interval": 0.75, "range": 2.9, "noise": 0.0, "knockback": 2.2},
	&"knife": {"name": "Knife", "kind": "melee", "price": 350,
		"description": "Fast and quiet. Kills outright anyone who has not seen you.",
		"damage": 70.0, "interval": 0.45, "range": 2.3, "noise": 0.0, "backstab": 5.0, "blade": true},
	&"machete": {"name": "Machete", "kind": "melee", "price": 900,
		"description": "One swing is usually enough.",
		"damage": 110.0, "interval": 0.7, "range": 2.7, "noise": 0.0, "blade": true},
	&"sledgehammer": {"name": "Sledgehammer", "kind": "melee", "price": 1600,
		"description": "Slow and crushing. Carrying one also opens registers and strongboxes in 40% of the time.",
		"damage": 170.0, "interval": 1.2, "range": 2.9, "noise": 0.0, "knockback": 2.6,
		"speeds": {&"smash": 0.4}},

	&"binoculars": {"name": "Binoculars", "kind": "gadget", "price": 400, "most": 1, "keeps": true,
		"description": "Look through them and whoever is in the middle of the view is marked: you see them through walls from then on, coloured by how wary they are."},
	&"smoke": {"name": "Smoke grenade", "kind": "gadget", "price": 200, "most": 5,
		"description": "Nobody can see through the cloud for 14 seconds: not witnesses, police, cameras or the helicopter."},
	&"decoy": {"name": "Noisemaker", "kind": "gadget", "price": 100, "most": 5,
		"description": "Bleeps where it lands. Guards and patrols go to look, and police who have lost you search there."},
	&"molotov": {"name": "Molotov", "kind": "gadget", "price": 250, "most": 5,
		"description": "Bursts into a patch of fire that burns for nine seconds."},
	&"medkit": {"name": "First aid kit", "kind": "gadget", "price": 300, "most": 3,
		"description": "Full health at once."},
	&"flashbang": {"name": "Flashbang", "kind": "gadget", "price": 400, "most": 5,
		"description": "Blinds and stuns everyone in view of it for five seconds, you included if you stand close."},
	&"sleep_gas": {"name": "Sleeping gas", "kind": "gadget", "price": 450, "most": 4,
		"description": "A cloud that puts whoever stands in it to sleep. Armed police and armed guards have masks, and anyone who watches it happen reports it."},
	&"grenade": {"name": "Grenade", "kind": "gadget", "price": 600, "most": 6,
		"description": "Three seconds, then a blast that kills people and wrecks police cars."},
	&"spikes": {"name": "Spike strip", "kind": "gadget", "price": 400, "most": 3,
		"description": "Drop it behind you, on foot or from a car. The first cars over it lose their tyres."},
	&"adrenaline": {"name": "Adrenaline", "kind": "gadget", "price": 600, "most": 3,
		"description": "Fills the Focus bar and makes you a quarter faster for ten seconds."},
	&"armour_plates": {"name": "Body armour", "kind": "gadget", "price": 1500, "most": 2,
		"description": "Put it on to take 100 damage before you are hurt. It stays on until it is used up."},
	&"jammer": {"name": "Signal jammer", "kind": "gadget", "price": 3500, "most": 2,
		"description": "For 45 seconds cameras within 40 metres are blind. Phones still work: for those, cut a phone mast."},
	&"charge": {"name": "Remote charge", "kind": "gadget", "price": 5000, "most": 3,
		"description": "Sticks where it lands. Use it again to set it off. Doors, safes and money doors beside it are left open."},
	&"rocket": {"name": "Rocket", "kind": "ammo", "price": 7500, "most": 4,
		"description": "For the rocket launcher."},
}

## What has been taken out of the game, and what it cost. A save that still
## has any of it gets the money back.
const WITHDRAWN: Dictionary[StringName, int] = {
	&"balloon": 2500, &"camo": 6000, &"tranquilliser_rifle": 9000, &"sonar": 7500, &"box": 250,
	&"sneaking_suit": 18_000, &"laser_sight": 3000, &"knuckles": 120,
}

## What turns up when something is searched, by where. Anything the player
## already has is worth a little cash instead.
const FINDS: Dictionary[StringName, Array] = {
	&"officer": [&"stun_gun", &"medkit", &"spikes", &"flashbang"],
	&"guard": [&"stun_gun", &"medkit", &"decoy", &"binoculars"],
	&"armed_response": [&"rifle", &"flashbang", &"armour_plates", &"smoke", &"grenade", &"sleep_gas"],
	&"gangster": [&"knife", &"machete", &"sawn_off", &"molotov", &"revolver", &"bat"],
	&"tough": [&"machine_pistol", &"smg", &"grenade", &"armour_plates"],
	&"soldier": [&"rifle", &"grenade", &"armour_plates", &"machine_gun", &"rocket"],
	&"civilian": [&"knife", &"medkit", &"decoy"],
	&"home": [&"bat", &"running_shoes", &"knife", &"medkit"],
	&"kitchen": [&"knife", &"machete", &"molotov"],
	&"medical": [&"medkit", &"adrenaline"],
	&"workshop": [&"crowbar", &"wiring_kit", &"sledgehammer", &"angle_grinder", &"overalls"],
	&"office": [&"lock_picks", &"smoke", &"decoy"],
	&"pawn": [&"revolver", &"parachute", &"climbing_gloves"],
	&"store_room": [&"backpack", &"spikes", &"molotov", &"smoke", &"charge"],
	&"security": [&"flashbang", &"armour_plates", &"jammer", &"sleep_gas", &"binoculars"],
}
## How likely a body is to have anything on it.
const ON_BODY: Dictionary[StringName, float] = {
	&"officer": 0.3, &"guard": 0.35, &"armed_response": 0.5, &"gangster": 0.4, &"tough": 0.5,
	&"soldier": 0.6, &"civilian": 0.12,
}
## The gear in a hidden crate, by how rough or rich the district is. A
## crate holds one of these that the player does not have, and gadgets.
const CRATE_GEAR: Array[Array] = [
	[&"bat", &"sawn_off", &"stun_gun", &"crowbar", &"machete", &"running_shoes", &"binoculars"],
	[&"revolver", &"sledgehammer", &"climbing_gloves", &"parachute", &"machine_pistol", &"angle_grinder", &"overalls", &"tranquilliser"],
	[&"smg", &"backpack", &"extended_magazines", &"combat_shotgun", &"suppressors", &"suit"],
]
const CRATE_GADGETS: Array[Array] = [
	[&"smoke", &"decoy", &"molotov", &"medkit"],
	[&"smoke", &"molotov", &"grenade", &"spikes", &"flashbang", &"medkit", &"sleep_gas"],
	[&"grenade", &"flashbang", &"adrenaline", &"armour_plates", &"jammer", &"charge", &"sleep_gas"],
]


## True for things that are used up and counted, not owned once.
static func is_stock(id: StringName) -> bool:
	return ITEMS[id]["kind"] in ["gadget", "ammo"]


## True for a gadget that is kept and used again.
static func is_kept(id: StringName) -> bool:
	return ITEMS[id].get("keeps", false)


## Something off one of the lists in `FINDS`: whatever the player could
## still use, if there is any of that.
static func pick(table: StringName) -> StringName:
	var wanted: Array = FINDS[table].filter(func(id: StringName) -> bool: return not Loadout.is_full(id))
	return (wanted if not wanted.is_empty() else FINDS[table]).pick_random()


## What a search of a body turns up, or &"" for nothing.
static func on_body(pockets: StringName) -> StringName:
	return pick(pockets) if pockets != &"" and randf() < ON_BODY[pockets] else &""


## The gear in a crate that has never been opened: the first on its list
## that the player does not own, or on a better list once those run out.
static func crate_gear(tier: int) -> StringName:
	for step in CRATE_GEAR.size():
		var wanted := CRATE_GEAR[(tier + step) % CRATE_GEAR.size()].filter(func(id: StringName) -> bool: return not Loadout.owns(id))
		if not wanted.is_empty():
			return wanted.pick_random()
	return CRATE_GEAR[tier].pick_random()
