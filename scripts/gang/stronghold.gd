class_name Stronghold
extends Node3D
## Somewhere, or someone, kept by armed guards who share one alarm. Each
## kind decides what counts as trespassing and what the alarm brings.

## How far outside it the guards will chase someone.
const LEASH := 26.0

## How far from the middle a visitor is trespassing.
var radius := 8.0
var is_hostile := false
var last_seen := Vector3.ZERO
## What the guards say to somebody who should not be there, and how long
## they give them.
var warnings: Array[String] = ["This is private", "Wrong door, friend", "Nothing for you here"]
var patience := 5.0

var _since_seen := 0.0
## Seconds after a guard goes down quietly before the others miss them.
const RADIO_TIME := 40.0
var _quiet_at := Vector3.ZERO
## The physics frame the radio check falls due on, or 0 for none.
var _quiet_due := 0
var _player: Player


func holds(_who: Player) -> bool:
	return false


func is_being_robbed(_who: Player) -> bool:
	return false


## True for a trespasser who gets no warning.
func shoots_on_sight(who: Player) -> bool:
	return who.is_armed


func saw(who: Node3D) -> void:
	_since_seen = 0.0
	last_seen = who.global_position


## One of the guards has seen enough. Everyone here now shoots on sight.
func raise_alarm(_by: Gangster) -> void:
	pass


## A guard is down.
func lost_one() -> void:
	pass


## A guard has gone down without anyone noticing. Before long somebody
## calls them on the radio, gets no answer, and comes to where they were.
func went_quiet(at: Vector3) -> void:
	if _quiet_due == 0:
		_quiet_at = at
		_quiet_due = Engine.get_physics_frames() + int(RADIO_TIME * Engine.physics_ticks_per_second)


func is_radio_due() -> bool:
	return _quiet_due > 0 and Engine.get_physics_frames() >= _quiet_due


## Where the missing guard was. Whoever asks goes to look.
func answer_radio() -> Vector3:
	_quiet_due = 0
	return _quiet_at


## Back to business as usual.
func settle() -> void:
	pass
