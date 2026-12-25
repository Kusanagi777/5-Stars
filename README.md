# 5 Stars

A 3D crime game made with Godot. Commit crimes for cash while the police
response climbs through five stars.

## Play

1. Install [Godot 4.8](https://godotengine.org/download) (the standard build, not .NET).
2. Open Godot, choose **Import**, and select `project.godot` in this folder.
3. Press **F5** to run.

| Action | Keyboard and mouse | Controller |
| --- | --- | --- |
| Move | W A S D | Left stick |
| Look | Mouse | Right stick |
| Sprint | Hold Shift | Click the left stick |
| Crouch | Hold Ctrl or C | Hold B |
| Slide | Crouch while sprinting | The same |
| Jump | Space | A |
| Interact | Hold E | Hold X |
| Loadout | Tab | Y |
| Map | M | View |
| Phone | P | D-pad up |
| Bandana up or down | H | D-pad down |
| Focus | V | Click both sticks |
| Give yourself up (gun away, police in sight) | Hold F | Hold right bumper |
| Duck down in a stopped car | Hold Ctrl or C | Hold B |
| Attack | Left click | Right trigger |
| Change weapon | 1 and 2 side arms, 3 back, 4 hip, Q fists or melee | Hold the left bumper for the wheel |
| Use the gadget in hand | Z or middle click | D-pad right |
| Next gadget | 5 | D-pad left |
| Knock on the wall you are in cover behind | E | X |
| Hold someone up | Aim a gun at their back from close by | The same |
| Parachute, once you own one | Space in mid air | A in mid air |
| Talk (no weapon drawn): greet, taunt | Hold right click, then E or R | Hold left trigger, then X or right-stick click |
| Drop what you carry | G | D-pad down |
| Drive: accelerate | W | Right trigger |
| Drive: brake and reverse | S | Left trigger |
| Drive: steer | A and D | Left stick |
| Drive: handbrake | Space | A |
| Drive: aim a side arm | Right click | Left bumper |
| Drive: fire | Left click | Right bumper |
| Drive: change side arm | 1 and 2 | Hold left bumper, D-pad left or right |
| Drive: shove the door open (no side arm drawn) | Left click | Right bumper |
| Drive: auto-drive to your marker, on or off | T | Click the left stick |
| Drive: get out, or jump out at speed | E | X |
| Free the mouse | Esc (click to capture it again) | |

On-screen prompts follow whichever device you touched last. In the shop, the
stick or d-pad moves, the bumpers (or Q and E) turn the page, A chooses, and B
or Y closes.

## Status

A city block dressed in free low-poly models, with animated characters and sound, and with a third-person player, robbery, burglary, car theft, killing, kidnapping, police on foot, and a shop.

- **Rob the corner store.** Hold E at the register for cash, or at the display
  case for loot. The clerk walks between the counter and the west wall, and
  shelves block their view, more so when you crouch.
- **Witnesses.** A "?" over someone's head means they are starting to notice a
  crime in progress; "!" means they are calling the police. Their report adds
  heat a few seconds later.
- **Stars.** Heat shows as stars in the top right. It never drops below one
  star on the street.
- **Fence.** Sell loot at the hatch on the pawn shop's north wall.
- **Home.** Stand on the green pad outside a home you own to drain heat to zero.
  You start with a shack in the Slums (see From the slums to kingpin).

- **Police.** Two officers walk beats and report any crime they see at once.
  At two stars more arrive, run to where you were last seen, and chase on
  sight; stay within their reach for a moment and you are arrested. At three
  stars there are six and they fire tasers. They are slower than your sprint.
- **Losing them.** Break line of sight and stay unseen; after a few seconds
  the heat starts to fall. The hideout pad only works once nobody has seen
  you for two seconds.
- **Busted.** You lose the loot in your bag and half the cash in your pocket
  (a quarter if you gave yourself up) and restart at home. Money in the bank and loot in a car's trunk are
  safe.
- **Hold-ups.** Aim a gun at the clerk, or at staff in any shop with a till,
  and keep it on them for 3.5 seconds: they empty the till for you ($350 at
  the corner store). It counts as a store robbery the moment they see the
  gun. They cannot phone while you hold them there, but they will afterwards.
- **ATMs.** Hold E at a cash machine to bank all your cash. There is one in
  each district of the old centre and one by the door of open banks and
  corner shops in the rest of the city. Shops take your pocket money first
  and then the bank's.
- **Trunks.** The trunk of any car you have driven holds ten pieces of loot
  on top of your bag. The fence also buys what is in cars parked within 20 m,
  and the map marks a car with loot in it with a T.
- **Resprays.** Drive into the orange bay outside the warehouse, or up to an
  open workshop, and press E. For $150 the car gets a new colour and the
  police stop looking for it, as long as none of them can see you.
- **Heat zones.** After you shake off a chase of two stars or more, the
  area you were last seen in stays red on the map for a minute per star. Police
  there recognise you and the chase resumes, unless you change clothes.

- **Black market.** The dealer trades from the hatch on the warehouse's east
  wall. Costumes change how witnesses react, tools make crimes quicker, and
  weapons fill two side-arm slots and two heavy slots. Tab opens the loadout
  anywhere.
- **Costume change.** While wanted and unseen, changing into a costume the
  police have not seen removes some heat. Each costume works once per chase.
- **Heavy weapons** show on your back and hip, and an officer who sees one adds
  heat.
- **Aiming and reloading.** The camera sits over the right shoulder. Hold
  right mouse or the left trigger with a gun drawn to aim: the view pulls
  in, the crosshair tightens and shots go exactly where it points, while
  shots from the hip stray a little. Guns hold a magazine (pistol 12,
  silenced pistol 10, tranquilliser 1, shotgun 6, rifle 30) and reload when
  empty or on R or a right-stick click. Spare ammunition is unlimited for
  now. Officers reload after eight shots, shown as RELOADING over their
  heads.
- **Combat.** You start with a pistol (press 1 to draw it). For the rest see Weapons, gadgets and gear. Whatever is
  under the crosshair within range is hit. Ammunition is unlimited for now.
- **Killing.** Search the body for cash. Anyone who sees the attack reports it,
  and so does anyone who finds the body later. Killing a witness before they
  report stops that report. Attacks on officers are always reported.
- **Kidnapping.** Hold interact behind someone who has not seen you to knock
  them out, or use the tranquilliser pistol from the dealer. Pick them up and
  carry them to the dealer's hatch: the richer the district they
  are from, the more they fetch. Carrying is slow, and anyone who
  sees it reports a kidnapping. A captive left lying wakes after 90 seconds
  and reports the attack.
- **Burglary.** The two houses on the west side of the block have locked
  doors. Forcing one takes six seconds and is heard nearby; lock picks from
  the dealer open it quietly in about two. Inside are jewellery and a laptop
  to sell at the fence, a cash stash, and a resident who reports a burglary
  if they see you. The house with the red box by its door is alarmed: once
  the door opens you have 20 seconds to switch off the panel just inside, or
  the police are called. Houses lock up and restock about two minutes after
  you leave, or five if they are alarmed.
- **Carrying limit.** You can carry three pieces of loot, or six with the
  dealer's duffel bag.
- **Car theft and driving.** Four cars are parked on the ring road. To get
  in, smash the window (fast, loud, lowers the price), slip the lock with
  the dealer's slim jim, or take the key from the owner, who waits by two of
  the cars: search their body or carry them off. Without the key the car
  then has to be hot-wired, which takes six seconds, or under three with a
  wiring kit. Being seen at any of it is vehicle theft, reported once per
  car. Drive with W and S and steer with A and D, or with the triggers and the left stick,
  and press interact when stopped to get out. Stop on the purple CAR DROP
  bay outside the warehouse and press interact to sell the car for $2,000, or
  $1,400 with a smashed window. Hitting people at speed hurts or kills them.
  Sold cars are replaced after about two minutes.
- **Police cars.** From two stars a police car drives round the ring road
  to where you were last seen, and more come at four and five stars. If you
  are driving it chases and rams you, which knocks your speed down. Once it
  is close to you on foot, or to your stopped car, its two officers get out.
  They are a little slower than a stolen car. They cannot be stolen.
- **Armed response.** From four stars the extra officers wear black, take
  twice the punishment, carry rifles and shoot whether you are armed or
  not. At five stars every officer shoots on sight. Eight officers respond
  at four stars and ten at five, plus car crews.
- **Roadblocks.** At four stars two police cars and two officers block the
  ring road on the far side of the block, and at five stars a second side
  is blocked. A car cannot get through, though the pavements stay open.
- **Saving.** Cash, carried loot, the explored map, and everything you own and have equipped
  save by themselves a moment after they change, and load when the game
  starts. Heat and the state of the city are not saved. To start again,
  open the loadout screen (Tab or Y) and press New game twice.
- **Store security.** Two cameras sweep the store; the faint red cone shows
  where each is looking. A crime that stays in view for a moment is recorded,
  and reported once the footage has uploaded. Their light is green when idle, yellow when
  noticing and red after recording. Cut the feed at the yellow CCTV box on
  the outside of the west wall to switch both off for a minute (lock picks
  make it quicker), or shoot a camera out. A security guard in a tan uniform
  walks rounds through the aisles: he reports what he sees straight away and
  chases you on sight once you are wanted, but never leaves the store to
  search. Guards and shot-out cameras are replaced after a couple of minutes.
- **Hiding bodies.** A dead body can be searched, then carried and dropped in
  any alley dumpster, where it is never found.
- **Noise.** Gunshots make people nearby stop and look, and bring patrol
  officers to investigate. The silenced pistol is only heard close by.
- **Police gunfire.** At three stars officers shoot an armed player instead of
  using tasers. Your health comes back after a few seconds unhurt; at zero you
  go down, which costs the same as being arrested.
- **Restocking.** The register and display case refill 90 seconds after a
  robbery.

Next up is the backlog in the design doc: bigger interiors, verticality, more vehicles, smarter AI and upgrades.

## From the slums to kingpin

You start as a nobody in the Slums and climb to run the city from the top of a
tower in the City Centre. It is purely about money: buy the home in the next
district and you are the next rank. How you make the money is up to you.

| Rank | Home | Price |
| --- | --- | --- |
| Nobody | Shack, the Slums | Yours from the start |
| Hustler | Lock-up, Industrial Estate | $25,000 |
| Operator | Garden flat, Maple Row | $250,000 |
| Underboss | Hideout, City Centre | $2,000,000 |
| Kingpin | Qiu's penthouse, City Centre | $10,000,000 |

Nothing pays but crime. The harder the job and the richer the target, the more
it is worth, and what you are about to take shows its value:

| Job | Pays |
| --- | --- |
| Mugging | $40 to $120, now and then a watch |
| Corner store till, by force or at gunpoint | $200 or $350 |
| Corner store display case, past the cameras and a guard | $2,000 |
| Plain car | $2,000 |
| Quiet house, all of it | $1,100 in the Slums, $4,400 in Maple Row or the City Centre |
| Alarmed house, all of it | $13,200 |
| Captive | $2,500 from the Slums, $5,000 the Industrial Estate, $7,500 the real city, $10,000 Maple Row or the City Centre |
| Deal gone wrong | $6,000 to $14,000 marked, and $3,000 of goods |
| Cash machine torn out | $12,000 to $24,000 marked |
| Expensive car, once the tracker is out | $25,000 |
| Gang hideout, low, medium or high security | about $2,400, $15,000 or $61,000, and up to double if left to refill |
| Meridian Trust, all three floors, with a guard on each | $83,500 |
| Armoured truck, four bags | $300,000 marked |
| Bank vault | $60,000, $200,000 or $600,000 marked, by how rich the bank is |
| Final job: the Skyline car | $1,200,000 |
| Final job: Councillor Fang, alive | $1,500,000 |
| Final job: the missile launcher | $2,500,000, and $225,000 of missiles in the armoury |

Marked money is worth 65% at a fence. Rooms in the real city scale the same way
with how well off whoever lives or works there is (`WEALTH_VALUE` in
`scripts/world/interiors.gd`).

The more something is worth, the harder it is to take:

- **Richer means better guarded.** Alarmed houses have a guard outside.
  Meridian Trust has one on every floor, the top one with a rifle, and a camera
  by the safe. The richest gangs are all hardened men. Banks have up to three
  guards, armed with rifles from the second richest kind up, whose vaults take
  20 or 30 seconds and call the police as they open. Four riflemen get out of an
  armoured truck. Guards with rifles shoot from two stars.
- **The Skyline car** is on the roof of the high-rise garage in the City Centre:
  ten guards, a camera on every floor and one ramp down. The alarm shuts the gate
  until somebody opens it from the switch beside it. The box by the booth cuts
  the cameras for a minute. The car has a live tracker.
- **Councillor Fang** walks a pavement in the north-west of the City Centre with six
  bodyguards. Come too close and they warn you, show a gun and they shoot. At
  the first alarm Fang runs for the car and is gone for five minutes, unless
  the car has been moved, taken or has flat tyres. Take Fang alive to a dealer.
- **The army base** is west of the centre: eight soldiers, two marksmen in towers,
  and a gun that shells you once the alarm goes, in the base and for 200 m
  around it. The red ground is where the next shell lands. A roof stops them. The
  gate shuts too; there is a ladder on the south wall.
- **Captives go in trunks.** Carry somebody to the back of any unlocked car. A
  dealer pays for whoever is in a trunk within 20 m of the hatch.
- **Finding them.** The phone lists the final jobs with what they pay. There is
  no rank needed for any of them. Each comes back 20 minutes after it is taken.

- **What is next** shows on the right of the screen when your money changes or
  you stand still, and always on the phone, where Show me where puts a tracked
  marker on it. Money in the bank counts.
- **Homes** you own are all safe. You wake up at, and start each session from,
  the best one.
- **Your turf.** Crimes reported in districts you have left behind bring 25% less heat.
- **The dealer** keeps better gear and higher upgrade levels for higher ranks.
  What you already own stays yours.
- **Qiu** sells his penthouse at the lift on the south side of his tower, to
  an Underboss with the money. The lift is yours after that.
- The Slums now have a fence and a dealer, and the Industrial Estate a dealer
  and a car drop.
- A save from before this starts as a nobody and keeps its money and gear.

Prices and pay are first guesses to tune. Prices are at the top of
`scripts/core/career.gd`, and what a job pays is at the top of its own script.
Homes are in `scripts/world/home.gd` and the tower in
`scripts/world/penthouse.gd`.

## Districts

The city is four districts, one in each quarter of the map, separated by two wide highways that cross in the middle. Each district is four blocks with streets between them. The name of the one you are in shows under your cash.

| District | What is there | Police and people | Heat from a reported crime |
| --- | --- | --- | --- |
| City Centre (north-west) | Store, hideout, pawn shop, dealer, two houses, office towers | Two patrols, busy pavements | Normal |
| Maple Row (south-west) | Twenty houses, twelve of them alarmed | One patrol | 25% more |
| Industrial Estate (north-east) | Warehouses, alleys and dumpsters | No patrol, nearly empty | 15% less |
| The Slums (south-east) | Eight houses with no alarms, tenements | No patrol, busy pavements | 30% less |

Each district's main block is laid out by hand in `scripts/world/city_block.gd`; its other three blocks are the same plan mirrored. Cars reach 26 m/s on a highway against 18 on a street. Police cars find their way along the grid (`scripts/world/roads.gd`), and roadblocks go up on the roads nearest the player, with enough cars to close a highway. District data is in `scripts/world/districts.gd`.

## Weapons, gadgets and gear

There are 58 things to own, all in `scripts/core/catalogue.gd` with their prices
and numbers. The dealer sells them on six pages, and opens up the dearer ones as
you rise in rank. Prices are first guesses.

- **Guns.** Side arms: pistol, silenced pistol, tranquilliser, stun gun, heavy
  revolver, sawn-off shotgun and machine pistol. Heavy: shotgun, submachine gun,
  combat shotgun, rifle, sniper rifle (aiming looks down the scope), machine
  gun (slow to move with in your hands), grenade launcher and rocket launcher. The launchers use up the grenades
  and rockets you carry.
- **Melee.** Bat, knife, machete and sledgehammer take the place
  of fists. A bat or sledgehammer swung at someone facing you puts them on
  their back for about two seconds. A knife kills outright anyone who has not seen you.
- **Gadgets** are used up, and you carry a few of each: smoke, noisemaker,
  molotov, first aid kit, flashbang, grenade, spike strip, adrenaline, body
  armour, signal jammer (cameras only: phones need a mast cut), remote charge and
  sleeping gas. Binoculars are kept and used again (see Sneaking). Most work from a car too. With a
  charge out, the gadget button sets it off. Blasts wreck police cars, open
  locked doors and safes, and are reported as explosions.
- **Tools** work just by owning them. New ones: angle grinder, safe drill,
  hiking pack, cargo rig, running shoes, climbing gloves, parachute, extended magazines,
  suppressors and run-flat tyres. The strong ones have a price: every piece of
  loot past the third slows your sprint, and from nine you cannot climb; the
  grinder is heard 18 metres away unless you crouch and work without it; the
  parachute opens once, then takes four seconds on the ground to repack; run-flats
  hold for 30 seconds; and suppressors do not fit the sniper rifle.
- **Clothes.** Tracksuit, work overalls, tailored suit and riot gear join the
  hoodie and ski mask. The hoodie silences your footsteps, and private guards are
  four times slower to move a suit on.
- **Finding things.** Weapon crates are hidden on rooftops and in alleys of the
  old centre, and beside roads across the real city. The first time
  you open one it has a piece of gear you do not own and two gadgets; after that
  it has two gadgets again every 20 minutes. Officers, guards, gang members,
  soldiers and now and then a passer-by have something on them when searched. About
  half the rooms you can enter have something left lying about that suits whoever
  lives or works there.

## Sneaking

Borrowed from Metal Gear Solid V, and fitted to a city.

- **Who is noticing you.** An arc round the middle of the screen points at
  anyone who is starting to notice you. It thickens as they grow sure and turns
  red once they are after you.
- **Half sure.** A guard, a gang member or an officer who half sees you and
  then loses you walks over to where you were.
- **The moment before the alarm.** When an officer, a guard or a gang lookout
  is sure, they take a moment to say so, and time slows for a couple of seconds
  (at most once every 20). Kill them, stun them or put them to sleep in that
  moment and nobody hears about it. Breaking their line of sight works too.
- **Footsteps.** Walking is heard from 3 metres behind and sprinting from 8:
  they turn round. Crouching is silent.
- **From behind.** Hold interact behind an officer or a guard who has not seen
  you to choke them out, as you already could with gang members. They sleep for
  a minute and a half, then get up and report it. A friend who finds them wakes
  them at once.
- **Hold-ups.** Aim a gun at the back of an officer, a guard or a gang member
  from close by and their hands go up. Hold interact to question them: every
  other guard and camera within 70 metres is marked, and if there is a safe
  nearby you get its code. Hold it again to put them out. Leave them unwatched
  for five seconds and they raise the alarm. Armed police, armed guards,
  bodyguards and soldiers do not fall for it.
- **Marks.** A marked person or camera wears a small arrow that shows through
  walls: white when calm, yellow when curious, red when after you.
- **Lures.** In cover, interact knocks on the wall and the nearest guard within
  12 metres walks over. The noisemaker does it from further off.
- **Radio checks.** A guard who goes down quietly is missed after about 40
  seconds: one of the others comes to where they were. If the body is still
  lying there the alarm goes up, so hide it. The police do the same for an
  officer on the beat.
- **Darts.** The tranquilliser pistol works on police, guards and
  gangs: at once in the head, after three and a half seconds anywhere else.
  Armoured ones need the head.
- **Gear.** Binoculars mark whoever you look at. Sleeping gas drops everyone in
  the cloud without a mask, and anyone who watches it happen reports it. The dark
  hoodie silences your footsteps.

## Upgrades

The dealer also sells seven lasting upgrades, each with three levels costing $500, $1,200 and $2,500: Running (sprint speed), Toughness (health), Quick hands (job times), Low profile (how fast witnesses notice you), Strong back (loot carried), Driving (car speed) and Steady aim (hip-fire spread and reload time). They are saved with the game and listed on the loadout screen. The numbers are in `scripts/core/upgrades.gd`.

## Driving

A driven car pulls hard off the line and eases off toward its top speed, the
steering calms down at highway speed, and the body leans in corners. The car
carries its momentum: in a hard corner it slides a little before the tyres
pull it back into line. Holding the handbrake lets the back end go, so the
nose swings round faster while the car keeps sliding the way it was going.
The camera view widens with speed. A side arm can be aimed and fired from the
driver's seat; fists and heavy weapons cannot. The numbers are at the top of
`scripts/vehicles/car.gd`.

## People and police

Witnesses do not all behave the same. Runners flee and report after a few
seconds. Some freeze on the spot. Callers back off about twelve metres, phone
it in faster, and keep telling the police where you are while they can see
you. Fighters come at you with their fists and run once badly hurt; car owners
are always fighters. Loud gunfire sends most bystanders running in panic, and
someone who only heard a shot has nothing to report.

Officers work as a team. In a chase one runs straight at you while the others
swing out to either side and aim ahead of where you are running. Against an
armed player they hold about ten metres off and duck behind cover to reload.
When they lose you, each officer searches their own slice of ground, starting
the way you were heading, and the searched area grows over time.

## Map

A minimap sits over the health bar and turns with the view. M, or View on a controller, opens the full map, which pauses the game.

- **Fog of war.** Streets and buildings show only where you have been: the fog lifts for about 110 metres around you on foot or in a car. The rivers show faintly through it. Shops, dealers, car drops and the hideout appear once you have been near them.
- **Markers.** Click the map (A on a controller) to place one, on explored ground or in the fog. There are six kinds and room for fifty. Click a marker to track it or stop, and right-click (X) to remove it. The tracked marker floats over the street with its distance, sits on the edge of the minimap when it is further off, and stops being tracked when you reach it.
- **Police.** Officers hunting you show on both maps, and with the scanner so does any officer within 150 metres.
- Explored ground, places and markers are saved with the game, and New game clears them.

What the player knows is kept in `scripts/core/city_map.gd`. The map itself is drawn from the same street and building data as the city (`scripts/ui/map_chart.gd`), so it follows any change to it.

## Tricks from GTA 6

Six more ideas borrowed from GTA 6. Every price, time and distance here is a first guess to tune.

- **Route.** Tracking a marker draws the way there by road in purple on the minimap and the full map, with the distance by road. It follows one-way streets, and works itself out again when you leave it (`scripts/core/gps.gd`).
- **Phone.** It pauses the game. For $100 the last car you drove is brought to a kerb near you with whatever is in its trunk. A taxi takes you to your tracked marker or the nearest hideout, fence, dealer, cash machine or store you have found, for $25 plus $40 a kilometre. No taxi comes at two stars or more, or while you are carrying someone.
- **Bandana.** $150 from the dealer. With it up, nobody sees your face, but people notice you a quarter faster. The tag under the stars says whether the police know your face. If they never saw it, a change of clothes is enough to walk past them, and the heat falls three times as fast instead of twice. A ski mask covers your face too.
- **Hiding in a car.** Duck down in a stopped car while nobody is looking. Police then only find you from within 4 m, or 10 m if they are looking for that car.
- **Giving up.** At two to four stars, with your gun away and an officer able to see you, hold the button to put your hands up. You lose a quarter of your cash instead of half, and your loot. Jump or sprint to break away before the cuffs go on, which adds heat. At five stars they are not taking prisoners.
- **Focus.** People and things worth using show through walls: police in red, others in white, things to use in yellow, money in green. With a gun drawn it also slows time, for six seconds on a full bar that takes 40 seconds to refill.

## More from GTA 6

Every price, time and distance here is a first guess to tune.

- **Police helicopter.** One comes at four stars, or at three if you stay on the roofs, and holds a searchlight on you, telling the officers below where you are. A roof, a tunnel or a bridge over your head hides you. Two seconds later it starts sweeping its light round where you were last seen, and it only finds you again if the light falls on you and you still fit the description. Ten pistol shots bring it down; another comes 75 seconds later (`scripts/police/police_helicopter.gd`).
- **Armoured trucks.** One does its rounds on the real city's streets every few minutes, marked $ on the map. Pointing a gun at it only makes it speed up. Shoot it or ram it until it stops, then force the doors at the back (8 seconds) for four $75,000 bags. Two guards get out, and it is three stars at once (`scripts/vehicles/armoured_truck.gd`).
- **Marked money.** What comes out of armoured trucks and banks cannot be spent or banked. A fence swaps it for 65% of its face value. All of it is lost if you are caught.
- **Expensive cars.** Some cars in traffic and at the kerb are low, glossy and faster, and sell for $25,000. Each hides a tracker. A plain one calls the police when you have stopped for six seconds; a live one when you have driven slowly for six. Nobody buys the car until a respray takes the tracker out.
- **Street events.** Every minute or two something happens near you, marked ! on the map. A bag is snatched: stop the thief, then sell the bag or give it back for $250 and less heat. A deal has gone wrong: marked money on the ground, an armed survivor beside it, and a patrol on its way. Or someone has left their car running (`scripts/world/street_events.gd`).
- **Safe codes.** Pawn shops, back offices and the Meridian Trust office have the code to the safe on a scrap of paper somewhere inside. A shopkeeper emptying the till at gunpoint gives it up too. With the code a safe opens in about a second.

## Even more from GTA 6

- **Mugging.** Aim a gun at someone from within five metres and they put
  their hands up. Hold E (X) for a second and a half to take their cash, and
  now and then a watch or the key to their car. A fighter who is close enough
  will grab for the gun instead, so keep a couple of metres away. The victim
  reports it afterwards.
- **Words with people.** Hold aim with no weapon drawn to pick out whoever is
  in front of you. E (X) greets them, and they are slower to suspect you for
  a minute. R (right-stick click) taunts them: fighters swing at you, others
  walk or call the police, and an officer arrests you after the third insult.
  A witness on their way to report you will forget it for $150.
- **Security footage.** The corner store's cameras, and those now in banks and
  pawn shops, no longer call the police at once. The footage uploads after 40
  seconds, or 12 once you have left. Hold E at the CCTV recorder to wipe it
  first.
- **Police dogs.** From three stars a dog comes after you on foot, two from
  four stars. It outruns you, follows your scent round corners and into
  hiding places, and holds you for the officers. Get into a car, climb out of
  reach, or hit it and it backs off for a while. The tranquilliser puts it to
  sleep. Killing one adds heat.
- **Spike strips.** From three stars the police lay spikes ahead of a car they
  recognise. Go round the end with the orange post or jump them. Burst tyres
  halve your top speed and make the car wander until it is resprayed.
- **Tearing out cash machines.** Buy the winch from the dealer ($450), park
  with your back bumper within about eight metres of an ATM, and hold E at its
  side to hook it up. Drive off, best with a run at it, and it comes out of the
  wall with its alarm ringing. Knocks and a long drag break it open, or stop
  and break it by hand. Three boxes of marked money spill out. Another
  machine is put in after four minutes.

## Gangs, auto-drive and your reputation

The fifth round of ideas from GTA 6. The prices, times and distances are first
guesses to tune.

- **Gang hideouts.** There is one in a yard in the Slums (G on the map), and
  about one mahjong parlour in three in the real city is another. Security is
  low, medium or high, with two, three or five armed guards, and you are told
  roughly what is inside as you come near. Stay and they warn you, then shoot
  after five seconds; walk in with a gun out and they do not wait. Guards can
  be taken down quietly from behind. Robbing a gang adds no heat, but gunfire
  brings a patrol, which fights the gang as well. A cleaned-out place fills up
  again after eight minutes, with more in it each time, up to double
  (`scripts/gang/gang_hideout.gd`).
- **Auto-drive.** Track a marker, then press T (click the left stick) and the
  car follows the route, waiting for people and traffic. The accelerator
  hurries it, the brake slows it, and steering takes over. It refuses at two
  stars or more. Where the real streets are too tight it nudges through what
  blocks it, and after 30 seconds without progress it hands the wheel back
  (`scripts/vehicles/auto_drive.gd`).
- **Criminal profile.** How you work makes your name: Professional,
  Aggressive, Violent or Psycho, shown on the phone and saved. Clean jobs make
  you a professional: the fence pays 10% more, and witnesses are slower to
  call and cheaper to pay off. Killing makes you feared: tills empty faster,
  but witnesses call sooner and cost more, and at worst people run at the
  sight of your face, the fence pays 10% less and police shoot sooner. It
  drifts back to the middle while you lie low (`scripts/core/profile.gd`).
- **Car tricks.** Jump out at speed and take the bruises. Hold the accelerator
  as you do and the car runs on without you, and police who had lost you go
  after it. With no side arm drawn, fire shoves the door into whoever is
  beside you.

## Look and feel pass

No new features: what is there, made to look and play better.

- **Light and air.** Distant buildings fade into haze, the sun is warmer and
  its shadows softer, and bright things glow a little
  (`scenes/world/city_block.tscn`). Shading in corners is switched on too; it
  only shows with the Forward+ renderer.
- **Real-city roads.** They were lit from underneath, so they looked black and
  took no shadows. They are lit from above now.
- **Real-city buildings.** Windows have frames, sills and a bar down the
  middle, some have blinds drawn, the glass catches the sky, and the ground
  floor has shop glass under a coloured fascia.
- **Ground.** Grass and pavements are less glaring.
- **Land that fits the city.** The height data reads towers as hills, which
  left streets in trenches and buildings buried to the roof. The land between
  roads is now a sheet stretched from one road to the next
  (`settle` in `tools/make_chongqing.py`); far from any road it keeps its own
  shape.
- **Buildings that stand on it.** Storeys are counted from the ground, no
  window or shopfront is drawn below it, and a concrete footing follows the
  slope along each wall.
- **Tunnel mouths.** The walls are only as tall as the hill behind them and
  step down with it, the roof over the mouth is banked to the land, and
  concrete shows its slabs.
- **Screen.** The list of controls fades after 14 seconds and comes back when
  you stand still for five, or when it changes. Notices sit below the cash
  instead of over it.
- **Streets.** The real city keeps 18 people and 7 cars round you, up from 12
  and 5.

## Interiors and verticality

- **The office.** Meridian Trust, north-east of the hideout, is three floors high (`scripts/world/office.gd`). The front door is locked like a house door. Stairs zigzag up inside: petty cash at reception ($500), two laptops on the first floor ($1,500 each), and bearer bonds ($20,000) and a safe ($60,000, ten seconds to crack, quicker with lock picks) at the top. A guard walks the ground floor and one member of staff works on each floor above. Being seen anywhere inside is a burglary. It restocks after ten minutes.
- **Ladders.** Push towards a ladder to climb, pull away to come down, jump to let go (`scripts/world/ladder.gd`). Bystanders cannot climb, and of the police only armed response will. The office has one in the alley up to its roof, where a hatch with a second ladder drops onto the top floor, past the guard. Other roofs with ladders: the garage in the City Centre, the shops in the other downtown blocks, the garages in Maple Row, the squat in the Slums and the works in the Industrial Estate.
- **Falling.** Landing faster than 13 m/s, a drop of about nine metres, costs health; a twenty metre drop costs about half.
- **Rooftop routes.** In the real city, buildings up to 20 m have a drainpipe or a fire escape up one wall (`scripts/world/roof_ways.gd`). Pipes are slow, unless you wear the climbing gloves. A fire escape has a landing at every storey: push right, level with one, to step onto it. You cannot climb with someone over your shoulder or with nine or more pieces of loot, and a taser knocks you off. Banks and everything near a final job have no way up. Some roofs have a hidden crate.
- **Police and roofs.** At two stars officers surround the building and wait at the ways down, so leave by another roof. At three stars a helicopter comes once you have been up for 20 seconds. At four stars armed response climbs after you, one at a time, and a hit knocks a climber off. If you cross to another roof they go back down and come up that one. An officer more than 2.2 m below you can no longer arrest you.
- **Billboards.** Four stand on tall posts beside the roads, each with a ladder to a catwalk that overlooks the street. Smaller ones sit on some of the roofs.
- **Phone masts.** Each works roof in the Industrial Estate carries a mast with a ladder to the top. Cutting its power (four seconds) takes the phones down for two minutes: bystanders who would have phoned the police run instead.

The numbers here are first guesses to tune.

## Game feel

Tuned with Grand Theft Auto as the reference: a character with weight, and guns that kick.

- **Layered animation.** Each character's animations are mixed by a tree (`scripts/npc/character_model.gd`): the legs stand, walk, jog, sprint, crouch or fall, and the arms and chest are laid over the top. So a gun stays raised while running, and shooting, reloading, punching and flinching no longer stop the legs. Aiming has its own pose, hands come up while working on a lock or a safe, and police aim when they shoot.
- **Jumping and landing.** A take-off, an in-air pose, a knee-bend on landing and a roll after a long drop. A hard landing slows the player for a moment.
- **Falling over.** People who are killed or knocked out fall down instead of appearing flat on the ground.
- **Momentum.** The player takes a moment to get going, longer to wind up into a sprint, and slides a little to a stop. A sprinting runner turns in an arc and banks into it.
- **Camera.** The view widens in a sprint, kicks up with each shot and settles, and rattles when the player is hurt.
- **Lock-on.** Starting to aim with a controller swings the view onto the nearest person near the middle of the screen who can be seen. Mouse aim is left alone.
- **Hit markers.** A cross flashes on the crosshair when an attack lands, red if it finished them.

## Gunfights

- **Cover.** F or RB presses the player up against the nearest wall, car or dumpster within reach. Low cover is crouched behind. Move left and right to slide along it; pull away, jump, sprint or press the button again to leave. Behind cover, police on the far side hit only 15% as often. Aiming leans out and gives the protection up.
- **Weapon wheel.** Hold X or LB: time slows to a quarter, and the right stick or mouse picks from fists or your melee weapon, the two side arms and the two heavy weapons. D-pad left or 5 changes the gadget while it is open. Letting go draws it. The number keys still work.
- **Reactions.** Anyone who is hit staggers and stops moving and shooting for 0.4 seconds. A shot above shoulder height is a headshot and does two and a half times the damage. Shots throw a puff of blood from people and dust from everything else.
- **Chase camera.** At the wheel, a view left alone for a second settles low behind the car.

## People and police

- **Movement.** Bystanders and officers build up speed and slow down instead of snapping between them. Officers on the beat walk at a measured pace.
- **Idle life.** Two pedestrians who pass within a couple of metres sometimes stop and talk for seven seconds. Someone phoning the police gestures as they talk. Someone who freezes cowers.
- **Punches.** A punch turns the player to the nearest person within 2.3 metres in front, steps in, and knocks them back.
- **Arrests.** An officer making an arrest reaches for the player. Being caught or shot down cuts to black with the verdict for two seconds.
- **Look.** Shaded streets are lit by the sky instead of going black. Store camera cones stop at walls. Crouching no longer squashes the figure. The camera keeps further off walls. Control hints sit small along the bottom. Bystanders' alert marks no longer show through walls.
## The land: central Chongqing

The city is being rebuilt at the real size of Chongqing's Yuzhong peninsula. This first step is the land itself.

- **Real terrain.** 13.2 km by 6.7 km of real elevation data: the peninsula between the Jialing river to the north and the Yangtze to the south, the ridge that climbs west to Eling, and the far banks. The hand-built centre sits where Jiefangbei is, about 90 metres above the rivers; the ridge tops out about 190 metres above them.
- **Built as you go.** Ground within about 800 metres of the camera is built with collision in 266 metre squares; the rest is one coarse backdrop.
- **A way out.** The highway now passes out of the centre through gaps in the surrounding facades, on all four sides.
- **Cars on hills.** Cars follow slopes, tilt with them and fall off drops.
- **Real streets.** 1,195 km of drivable road from OpenStreetMap: every motorway, main road, street and service road, on the ground and on bridges. Each road has a height at every point. Ground roads follow the land, smoothed, and the land is cut and filled to sit just under them, with retaining walls where it falls away. Bridges run straight between their ends, are lifted 6.5 m over any road they cross and 9 m over the rivers, and have decks, parapets and piers.
- **Roads that agree with each other.** Wherever two roads overlap on the map, `Meetings` in `tools/make_chongqing.py` decides how they relate: roads beside each other, the two halves of a divided road, and ramps near where they join are held level; a bridge clears whatever runs under it, along its length as well as across; roads too wide for the gap between them are narrowed. Changes of slope are gradual and slopes over about 10% are eased. Pavements, parapets, walls, piers and tunnel mouths leave out any side where another road is. A few dozen crossings where the map data contradicts itself are left to meet as they fall.
- **Built as you go.** Roads are built with the land, square by square. The big bridges and a painted map of the ground roads show from any distance.
- **Real buildings.** 33,076 buildings on their real footprints, trimmed back from the roads and raised from below the ground so they sit on any slope. Only a few have a recorded height; the rest are estimated from footprint size and from how far the elevation data stands above the smoothed land, so the skyline is plausible rather than exact. Walls have a window grid, roofs can be stood on, and the 3,658 buildings over 30 m are drawn from any distance.
- **Tunnels.** 57 km of tunnel is bored through the hills as tubes with a portal at each mouth; the land is holed just inside each mouth. A tunnel with less than 6.5 m of land over it is an open cutting instead, and is sunk 6.5 m under any road it passes beneath.
- **On foot.** 213 km of real footpaths, pedestrian streets, footbridges and stair streets, drawn as paved strips that ride on the land. Steps are ramps painted as steps.
- **Street detail.** Two-way roads have a yellow middle line and dashed lane lines, one-way roads a dashed middle line. Streets have raised pavements that stop at junctions.
- **The old centre is open.** The ring of facades that closed the hand-built centre is gone, so its outer roads run straight onto the real streets around it.
- **Occupants, doors and rooms.** Every building has an occupant (flat, corner shop, noodle shop, teahouse, mahjong parlour, pawn shop, pharmacy, net cafe, workshop, office, tower lobby, warehouse, clinic or bank), chosen by its size and height, with how well off and how tidy they are. 33,052 buildings have a door on the wall nearest a street and a sign in the occupant's name. 6,954 doors (about 1 in 5) are open, wherever a level room fits behind the door. Each room is laid out from its occupant: what they do decides the furniture, their wealth scales what is worth taking, the untidy leave clutter, and every room has one small scene (a shrine, a half-packed case, a loose floorboard with money under it). Rooms are furnished when the player comes within 45 m and cleared when they leave; loot taken stays taken for the session. Taking from a shop counts as store robbery, elsewhere as burglary.
- **Screen look.** `scripts/ui/ui_theme.gd` gives the HUD and the shop one look: dark plates behind text, Kenney's display font for cash, weapon and buttons, icon stars, a weapon icon beside the ammo count, and menu sounds that play while the game is paused.
- **Inside the rooms.** Furniture is KayKit Furniture Bits models (`assets/furniture/`) where there is one, hand-built props from `scripts/world/props.gd` (plastic chairs, swivel chairs, a boombox, water cans, a kettle, a chess set, a grill, plants) and plain boxes for the rest (shop shelving, counters, safes). The people who belong there are inside: a keeper behind every counter, cooks, brokers, mechanics, clerks, customers, and a resident in about half the flats. Staff stand their ground and see what you do; the rest run. Where the building is tall enough and the room at least 5.5 m by 6.5 m, the room has a second storey up a stair on its left wall: shopkeepers live over the shop (with the family savings), flats have bedrooms, firms a back office with a safe, traders a stock room. A room 9.2 m wide or more is split by a partition into the main room and a side room (store room, kitchen or meeting room).
- **Not yet.** Railways and the monorail. Rooms are one storey of plain box furniture with nobody in them, and the game's fence, dealer, police and pedestrians are still only in the old centre. Police do not path outside the centre, and the rivers can be walked into. Tunnels are unlit. `tools/make_chongqing.py` rebuilds the land, roads and buildings; `tools/fetch_chongqing_buildings.py` downloads the footprints. `roads.bin` and `buildings.bin` are read as plain files, so an export preset must include `*.bin`.

## Getting about, and starting again

- Every open door has a short ramp from the ground up to its threshold, since the land rarely meets a doorstep exactly.
- A level ring road runs round the old centre, a little outside its edge. All twenty of the centre's road ends run onto it, and the real streets that used to stop at the centre's edge join it, so a car can drive out into the city and back.
- Being caught or shot down puts the city back to an ordinary day: heat is cleared, witnesses calm down, bodies are removed, the extra police leave, and alarms and cameras go quiet.

## Life in the real city

- `assets/chongqing/graph.bin` (made by `tools/make_chongqing.py`, read by `StreetGraph`) records how the real roads join: every road point and the way on from each, one-way streets one way only.
- `CityLife` keeps about twelve pedestrians, five cars and two police patrols round the player wherever they are in the real city. Newcomers appear a street away and those left far behind are cleared.
- Traffic (`TrafficCar`) keeps right, follows the streets and stops for people. Stand in front of a car and pull the driver out to steal it; the driver saw who did it.
- Police answer calls out there: officers and cars arrive a street or so away and come by the streets. Officers have no walking map outside the old centre, so they follow roads and then head straight for the player. Roadblocks are still only set up in the old centre.
- Every pawn shop buys loot at a counter by its door. Every warehouse has a dealer's hatch by its door, for gear and captives, and takes stolen cars in front.
- The HUD names the real city "Yuzhong".

## Smarter people, drivers and police

Modelled on what Rockstar has said and shown of GTA 6's characters.

- **The police hunt a description.** A report, or an officer's sighting, tells them what you are wearing and the car you are in. Tags under the stars show what they know. Change costume or leave the car while nobody is watching and officers only know you up close (6 m), by a weapon on show, or by a crime in progress; heat also falls twice as fast. Put the reported clothes back on and they know you again.
- **The stars pulse** while you are wanted and the police have lost sight of you.
- **A drawn gun matters.** People who see one in your hand back away from it; aim it at someone and they run. Holster it and they carry on.
- **Drivers have habits.** Each has their own pace, following distance and patience. They go slower down lanes than along avenues, pull out round something that has stopped, and race off at gunfire. Aim a gun at a driver and some stop for you while others put their foot down.
- **Officers find their way round buildings** out in the real city: they follow the wall of whatever is in the way, and try the other way round if that gets them nowhere.
- **Shop staff** watch whoever comes near, and take a gun left out in front of them for a hold-up. Robbed, most do as they are told, some have a panic button (the alarm goes sooner) and a few bring up a gun of their own. Nobody raises the alarm while your gun is on them, so holding staff at gunpoint buys time. Staff shout for the guard.
- **Guards** follow anyone crouching or armed round the shop, tell an armed customer to put it away and report it after four seconds if they do not, and come when staff shout. Banks and the better pawn shops in the real city now have one.

## Climbing and vaulting

No button of its own: the player climbs by context.

- **Jump** beside something up to 2.5 m high and the player hauls themselves on top of it.
- **Push into** something up to 1.7 m high for a second and they climb it: onto it if it is deep, over to the far side if it is a thin barrier.
- **Run at** a thin barrier up to 1.25 m high and they vault it without breaking stride.

Crouching out of a sprint slides about four metres along the ground and ends in a crouch. It is no faster than running, and only a crouch is hard to see.

Walls, crates, furniture and cars all count. It does not work while crouched, aiming, in cover or carrying someone.

## Roads, tunnels and car physics

- The land no longer carries a painted copy of each road, which never lined up with the real surface: under and beside a road it is worn earth. Each run of road has a round end, which closes the gaps at junctions and bends; the surface is shaded smoothly; lane lines stop at junctions; and road heights are solved by distance, so slopes change evenly.
- Tunnels have sloped shoulders rather than a square box, tiled walls under a yellow band, and lamps down the roof that light the walls in pools.
- Cars leave the ground over a sharp crest at speed, carry on through the air with no engine or brakes, and sink on their springs when they land. A hard landing costs speed.
- A car that hits a person slows and rocks; the person is thrown as a ragdoll (`scripts/npc/ragdoll.gd`). Everyone who dies falls as a ragdoll, and the body is searched and picked up where it comes to rest. A car that hits another shunts it along.
- The bar that showed a witness noticing a crime is gone; the written notices remain.

## Textures and shaders

- Building walls, roofs and room floors, the ground, the roads and the pavements carry textures from Jacob's packs. They are greyed first (`tools/make_textures.py`), so they add detail to the colours the game already chose. Each building keeps one wall material: brick, plaster, concrete, tiles or stone.
- The sky is a painted one with drifting clouds (`assets/shaders/sky.gdshader`), and the rivers ripple.

## Art and sound

Collision and gameplay still run on plain boxes; the models are laid over them by `scripts/world/models.gd`. Buildings are covered in wall panels from the Downtown City MegaKit, merged into one mesh per building. Characters are Universal Base Characters playing the Universal Animation Library (`scripts/npc/character_model.gd`); the bodies come undressed, so a shader paints shirts, trousers and shoes on through a mask. Guns come from the Asimov Weapon Pack. Sounds are played through the `Sfx` autoload (`scripts/core/sfx.gd`). The store and the houses, which have interiors, get the same panels over their hollow shells with a gap left for the doorway (`Models.dress_shell`). Roads, crossings, manholes, planters and bollards are Downtown kit pieces, and the pavements use its concrete texture. Cars, street lamps, benches and bins are still the earlier KayKit models.

Sources and licences are in `assets/CREDITS.md`. Put new asset packs in a `From Jacob` folder next to `project.godot`; it is ignored by git and by Godot, and only the pieces the game uses are copied into `assets/`.

## Layout

- `assets/` CC0 models and sounds, with credits.
- `scenes/` scenes. `main.tscn` is the entry point.
- `scripts/` GDScript, mirroring `scenes/`.
- `tests/` headless checks, run one at a time:
  `godot --headless --script res://tests/smoke_test.gd` (movement),
  `res://tests/robbery_test.gd` (heat, witnesses, robbery, fence, hideout),
  `res://tests/police_test.gd` (patrols, chase, arrest, search, tasers),
  `res://tests/loadout_test.gd` (shop, slots, item effects),
  `res://tests/combat_test.gd` (weapons, bodies, witnesses, noise, police gunfire),
  `res://tests/kidnapping_test.gd` (knock-outs, carrying, delivery, hiding bodies),
  `res://tests/burglary_test.gd` (locks, valuables, carrying limit, residents, alarm),
  `res://tests/driving_test.gd` (car theft, keys, driving, selling cars),
  `res://tests/pursuit_test.gd` (police cars, armed response, roadblocks),
  `res://tests/save_test.gd` (saving, loading, new game),
  `res://tests/security_test.gd` (cameras, security box, guard),
  `res://tests/upgrades_test.gd` (buying upgrades, their effects, saving),
  `res://tests/stealth_test.gd` (choke-outs, hold-ups, darts, lures, footsteps),
  `res://tests/reactions_test.gd` (bystander temperaments, flanking, cover, search) and
  `res://tests/districts_test.gd` (districts, highways, street routes)

## The sauce

A first pass at making what you do feel like something. Nothing here is a
new thing to do; it is what the game gives back when you do it.

- **Guns.** A flash at the muzzle that lights what is near, sparks where a
  bullet meets a wall, the view jumping wider for an instant, and every shot
  pitched a little differently. Police guns flash too.
- **Hits.** Time holds for a beat when a punch lands, on a headshot, and for
  longer on a kill, which also has its own low thud.
- **The camera** rattles and rolls with blows, crashes, hard landings, forced
  doors and breaking glass, harder for bigger knocks. Glass throws shards and
  a hard landing kicks up dust.
- **Money.** Cash and loot count up to their new value instead of jumping,
  the plate swells, and a line floats up under it: green for cash made, red
  for cash lost, yellow for loot, which also chimes.
- **Stars.** A star gained lands big and white, bounces and settles, with a
  rising sting of sound. One lost shrinks away with a falling one.
- **Being hurt.** The edges of the screen flash red, and pulse slowly when
  you are close to dead.
- **Cars.** Tyres squeal and smoke in a slide or on the handbrake. A crash
  throws sparks, jolts the view and holds time for an instant.

All of it lives in `scripts/fx/juice.gd` (the `Juice` autoload), so strengths
are in one place to tune. Every number is a first guess.

## Street dressing

The Slums are the first district finished to a standard the rest can follow. `scripts/world/street_dressing.gd` dresses a hand-built block by rule from its own buildings: kerbstones, gutters and drains, dirt at the foot of walls, road patches and oil, power poles and wires, awnings and shop boards, air conditioners, washing lines, and clutter against walls. Shacks and sheds are corrugated sheet (`assets/shaders/tin.gdshader`). To dress another district, add its name to `DRESSED_DISTRICTS` in `city_block.gd` and give its plain buildings a `style` and a `wash`.
