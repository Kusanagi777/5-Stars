extends Node
## Autoload "Heat". Tracks how wanted the player is.
##
## Heat is a score from 0 to 100 shown as stars. A crime only adds heat once
## somebody reports it. In public the player never drops below one star;
## heat reaches zero stars only inside a safe place such as the hideout.

signal heat_changed(heat: float)
signal stars_changed(stars: int)
signal crime_reported(crime: StringName, position: Vector3)
## The police have learned, or lost track of, part of what the player
## looks like.
signal description_changed

const MAX_HEAT := 100.0
const HEAT_PER_STAR := 20.0
const MAX_STARS := 5

## Heat added when a crime is reported. Starting values, to tune in play.
const CRIME_HEAT: Dictionary[StringName, float] = {
	&"trespassing": 5.0,
	&"resisting": 10.0,
	&"visible_weapon": 5.0,
	&"shots_fired": 10.0,
	&"assault": 10.0,
	&"vehicle_theft": 10.0,
	&"theft": 10.0,
	&"harassment": 5.0,
	&"mugging": 15.0,
	&"dog_killed": 15.0,
	&"insulting_officer": 22.0,
	&"atm_robbery": 25.0,
	&"burglary": 15.0,
	&"store_robbery": 25.0,
	&"arson": 20.0,
	&"explosion": 30.0,
	&"kidnapping": 35.0,
	&"murder": 40.0,
	&"armoured_robbery": 45.0,
	&"heist": 55.0,
	&"political_kidnapping": 75.0,
	&"military_raid": 100.0,
	&"murder_officer": 60.0,
}

## After a chase the police keep an eye on the area where they lost the
## player: how far across it is at two stars, what each star past that adds,
## and how long it lasts for each star the chase reached.
const ZONE_RADIUS := 90.0
const ZONE_RADIUS_PER_STAR := 25.0
const ZONE_TIME_PER_STAR := 60.0

## How much faster heat falls once the player fits no part of the
## description the police are working from.
const UNRECOGNISED_DECAY := 2.0
## The same when nobody ever got a look at their face either.
const FACELESS_DECAY := 3.0
## Heat removed by respraying the car the police are looking for.
const CAR_HEAT := 15.0

## Seconds without the player being spotted before heat starts to fall.
var decay_delay := 8.0
## Heat lost per second in public once the delay has passed.
var decay_rate := 2.0
## Heat lost per second inside a safe place.
var safe_decay_rate := 25.0
## A safe place only works once the player has been unseen for this long, so
## running into the hideout with police watching does not shake them.
var safe_entry_delay := 2.0

## Scales heat from reported crimes. Set by the costume the player wears.
var witness_heat_multiplier := 1.0

var heat := 0.0
## What the police have been told the suspect is wearing: a costume id,
## or &"" while they have no description. Being wanted and being
## recognised are separate problems: a witness or an officer gives the
## police an outfit and a car to look for, and the player can shed either.
var known_outfit := &""
## The car the police are looking for, as an instance id, or 0.
var known_car := 0
## True once a witness, a camera or an officer has seen the player's face.
## It cannot be shed like an outfit: officers know it from close up.
var known_face := false
var stars := 1
## Where the police last had the player, for the search and the heat zone.
var last_seen := Vector3.ZERO
## The heat zone left by the last chase. While `zone_left` runs, an officer
## in it who spots the outfit or car from the chase brings the heat back.
var zone_centre := Vector3.ZERO
var zone_radius := 0.0
var zone_left := 0.0
var in_safe_place := false:
	set(value):
		in_safe_place = value
		_refresh_stars()

## The crime the player is committing right now, or &"" for none. Witnesses
## only pay attention to the player while this is set.
var active_crime := &""
var active_crime_id := 0

var _next_crime_id := 1
var _reported_ids: Dictionary[int, bool] = {}
# Crimes committed with the face covered, by id. Those who saw them have no
# face to describe, even if it is bare by the time they call.
var _masked_ids: Dictionary[int, bool] = {}
var _quiet_time := 0.0
# The most heat this chase has reached, and what the zone remembers.
var _peak := 0.0
var _zone_heat := 0.0
var _zone_outfit := &""
var _zone_car := 0


static func stars_for(heat_value: float, safe: bool) -> int:
	if safe and heat_value <= 0.0:
		return 0
	return clampi(int(heat_value / HEAT_PER_STAR) + 1, 1, MAX_STARS)


func _process(delta: float) -> void:
	_quiet_time += delta
	zone_left = maxf(zone_left - delta, 0.0)
	if heat <= 0.0:
		return
	if in_safe_place and _quiet_time >= safe_entry_delay:
		_set_heat(heat - safe_decay_rate * delta)
	elif _quiet_time >= decay_delay:
		var hurry := 1.0
		if has_description and not fits_description:
			hurry = UNRECOGNISED_DECAY if known_face else FACELESS_DECAY
		_set_heat(heat - decay_rate * hurry * delta)


## Marks the start of a crime in progress and returns its id.
func begin_crime(crime: StringName) -> int:
	active_crime = crime
	active_crime_id = _next_crime_id
	_next_crime_id += 1
	_note_face(active_crime_id)
	return active_crime_id


## An id for a crime that has no "in progress" phase, such as being seen
## carrying a heavy weapon.
func new_crime_id() -> int:
	_next_crime_id += 1
	_note_face(_next_crime_id - 1)
	return _next_crime_id - 1


## Marks a crime that is still going on, such as carrying a captive, under
## the id it already has, so the same crime is never counted twice.
func resume_crime(crime: StringName, crime_id: int) -> void:
	active_crime = crime
	active_crime_id = crime_id
	_note_face(crime_id)


func _note_face(crime_id: int) -> void:
	if Loadout.face_covered:
		_masked_ids[crime_id] = true
	else:
		_masked_ids.erase(crime_id)


func end_crime() -> void:
	active_crime = &""
	active_crime_id = 0


## Called by a witness once they reach the police, with where the player was
## when they saw the crime. Several witnesses of the same crime only count
## once. Returns true if heat was added.
func report_crime(crime: StringName, crime_id: int, position := Vector3.ZERO) -> bool:
	if _reported_ids.has(crime_id):
		return false
	_reported_ids[crime_id] = true
	_quiet_time = 0.0
	last_seen = position
	describe(not _masked_ids.has(crime_id))
	# Say where it happened before the heat changes, so that police sent
	# by a new star know where to go.
	crime_reported.emit(crime, position)
	# Some districts shrug at a crime that would have another on the phone.
	# People also keep quiet about whoever runs the place.
	var district := Districts.at(position)
	var district_heat: float = district["heat"] * Career.turf_heat(district["name"])
	_set_heat(heat + CRIME_HEAT.get(crime, 0.0) * witness_heat_multiplier * district_heat)
	return true


## True once the police have heard about a crime.
func is_reported(crime_id: int) -> bool:
	return _reported_ids.has(crime_id)


## Called while police or a camera can see the player, so heat does not decay.
func notify_player_spotted() -> void:
	_quiet_time = 0.0
	if heat > 0.0:
		var player := get_tree().get_first_node_in_group(&"player") as Node3D
		if player != null:
			last_seen = player.global_position
		describe()


## How far round where they last had the player the police look while they
## are searching. This is also the size of the zone they leave behind.
func search_radius(for_stars: int) -> float:
	return ZONE_RADIUS + ZONE_RADIUS_PER_STAR * maxi(for_stars - 2, 0)


## True for a place inside a heat zone that is still running.
func in_zone(place: Vector3) -> bool:
	return zone_left > 0.0 and Vector2(place.x - zone_centre.x, place.z - zone_centre.z).length() < zone_radius


## True if the player is in the heat zone looking as they did in the chase.
func is_remembered(place: Vector3) -> bool:
	return stars < 2 and in_zone(place) and (Loadout.costume == _zone_outfit
		or (_zone_car != 0 and _player_car() == _zone_car))


## An officer in the zone has placed the player: the chase is back on.
func rekindle(place: Vector3) -> void:
	zone_left = 0.0
	_quiet_time = 0.0
	last_seen = place
	describe()
	crime_reported.emit(&"recognised", place)
	_set_heat(maxf(heat, _zone_heat))


## A tracker in the car the player is driving has given it away: the police
## know the car and where it is, but not who is in it.
func track_car(car: int, place: Vector3) -> void:
	_quiet_time = 0.0
	last_seen = place
	if known_car != car:
		known_car = car
		description_changed.emit()
	crime_reported.emit(&"tracker", place)
	_set_heat(maxf(heat, HEAT_PER_STAR + 5.0))


## The police lose track of a car that has been resprayed.
func lose_car(car: int) -> void:
	if _zone_car == car:
		_zone_car = 0
	if known_car == car:
		known_car = 0
		description_changed.emit()
		shake_description(CAR_HEAT)


func _leave_zone() -> void:
	var reached := stars_for(_peak, false)
	zone_centre = last_seen
	zone_radius = search_radius(reached)
	zone_left = ZONE_TIME_PER_STAR * reached
	# The heat the chase comes back with, a star down from its worst.
	_zone_heat = maxf(_peak - HEAT_PER_STAR, HEAT_PER_STAR + 5.0)
	_zone_outfit = known_outfit
	_zone_car = known_car


## True once the police have anything to go on.
var has_description: bool:
	get:
		return known_outfit != &"" or known_car != 0

## True while the player is still dressed as the police were told.
var fits_outfit: bool:
	get:
		return known_outfit != &"" and Loadout.costume == known_outfit

## True while the player is in the car the police are looking for.
var fits_car: bool:
	get:
		return known_car != 0 and _player_car() == known_car

## True while the player matches any part of the description, or the
## police have none and stop whoever they find.
var fits_description: bool:
	get:
		return not has_description or fits_outfit or fits_car


## Takes down what the player looks like right now: what they wear and
## the car they are in. Called whenever a crime is reported or the police
## have eyes on them. `face_seen` is whether their face was bare.
func describe(face_seen := not Loadout.face_covered) -> void:
	var car := _player_car()
	# Seen on foot, the police stop looking for the car.
	if known_outfit != Loadout.costume or known_car != car or (face_seen and not known_face):
		known_outfit = Loadout.costume
		known_car = car
		known_face = known_face or face_seen
		description_changed.emit()


func _player_car() -> int:
	var player := get_tree().get_first_node_in_group(&"player")
	if player == null or player.get(&"vehicle") == null:
		return 0
	return player.get(&"vehicle").get_instance_id()


func _forget_description() -> void:
	if has_description:
		known_outfit = &""
		known_car = 0
		known_face = false
		description_changed.emit()


## Removes heat because the police have lost the player's description. Only
## works while wanted and unseen. Returns true if heat was removed.
func shake_description(amount: float) -> bool:
	if heat <= 0.0 or _quiet_time < safe_entry_delay:
		return false
	_set_heat(heat - amount)
	return true


func reset() -> void:
	end_crime()
	_reported_ids.clear()
	_masked_ids.clear()
	_quiet_time = 0.0
	in_safe_place = false
	zone_left = 0.0
	_peak = 0.0
	_set_heat(0.0)


func _set_heat(value: float) -> void:
	var clamped := clampf(value, 0.0, MAX_HEAT)
	if not is_equal_approx(clamped, heat):
		# A chase that has just been shaken off leaves a zone behind it,
		# unless it ended at the hideout, which clears everything.
		var was_chase := heat >= HEAT_PER_STAR
		heat = clamped
		if heat >= HEAT_PER_STAR:
			_peak = maxf(_peak, heat)
			zone_left = 0.0
		elif was_chase and _peak > 0.0:
			if not in_safe_place:
				_leave_zone()
			_peak = 0.0
		heat_changed.emit(heat)
	if heat <= 0.0:
		_forget_description()
	_refresh_stars()


func _refresh_stars() -> void:
	var new_stars := stars_for(heat, in_safe_place)
	if new_stars != stars:
		stars = new_stars
		stars_changed.emit(stars)
