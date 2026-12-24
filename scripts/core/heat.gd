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
	&"visible_weapon": 5.0,
	&"shots_fired": 10.0,
	&"assault": 10.0,
	&"vehicle_theft": 10.0,
	&"burglary": 15.0,
	&"store_robbery": 25.0,
	&"kidnapping": 35.0,
	&"murder": 40.0,
	&"murder_officer": 60.0,
}

## How much faster heat falls once the player fits no part of the
## description the police are working from.
const UNRECOGNISED_DECAY := 2.0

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
var stars := 1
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
var _quiet_time := 0.0


static func stars_for(heat_value: float, safe: bool) -> int:
	if safe and heat_value <= 0.0:
		return 0
	return clampi(int(heat_value / HEAT_PER_STAR) + 1, 1, MAX_STARS)


func _process(delta: float) -> void:
	_quiet_time += delta
	if heat <= 0.0:
		return
	if in_safe_place and _quiet_time >= safe_entry_delay:
		_set_heat(heat - safe_decay_rate * delta)
	elif _quiet_time >= decay_delay:
		var unrecognised := has_description and not fits_description
		_set_heat(heat - decay_rate * (UNRECOGNISED_DECAY if unrecognised else 1.0) * delta)


## Marks the start of a crime in progress and returns its id.
func begin_crime(crime: StringName) -> int:
	active_crime = crime
	active_crime_id = _next_crime_id
	_next_crime_id += 1
	return active_crime_id


## An id for a crime that has no "in progress" phase, such as being seen
## carrying a heavy weapon.
func new_crime_id() -> int:
	_next_crime_id += 1
	return _next_crime_id - 1


## Marks a crime that is still going on, such as carrying a captive, under
## the id it already has, so the same crime is never counted twice.
func resume_crime(crime: StringName, crime_id: int) -> void:
	active_crime = crime
	active_crime_id = crime_id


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
	describe()
	# Say where it happened before the heat changes, so that police sent
	# by a new star know where to go.
	crime_reported.emit(crime, position)
	# Some districts shrug at a crime that would have another on the phone.
	var district_heat: float = Districts.at(position)["heat"]
	_set_heat(heat + CRIME_HEAT.get(crime, 0.0) * witness_heat_multiplier * district_heat)
	return true


## Called while police or a camera can see the player, so heat does not decay.
func notify_player_spotted() -> void:
	_quiet_time = 0.0
	if heat > 0.0:
		describe()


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
## have eyes on them.
func describe() -> void:
	var car := _player_car()
	# Seen on foot, the police stop looking for the car.
	if known_outfit != Loadout.costume or known_car != car:
		known_outfit = Loadout.costume
		known_car = car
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
	_quiet_time = 0.0
	in_safe_place = false
	_set_heat(0.0)


func _set_heat(value: float) -> void:
	var clamped := clampf(value, 0.0, MAX_HEAT)
	if not is_equal_approx(clamped, heat):
		heat = clamped
		heat_changed.emit(heat)
	if heat <= 0.0:
		_forget_description()
	_refresh_stars()


func _refresh_stars() -> void:
	var new_stars := stars_for(heat, in_safe_place)
	if new_stars != stars:
		stars = new_stars
		stars_changed.emit(stars)
