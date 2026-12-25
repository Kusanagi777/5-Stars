extends Node
## Autoload "Sfx". Plays one-off sounds and makes the looping ones (engines,
## sirens, alarms) for other scripts to attach.

const SOUNDS := {
	&"shot": "res://assets/sounds/blaster.ogg",
	&"shot_heavy": "res://assets/sounds/blaster_repeater.ogg",
	&"reload": "res://assets/sounds/weapon_equip.wav",
	&"draw": "res://assets/sounds/weapon_draw.wav",
	&"shot_quiet": "res://assets/sounds/shot_muffled.wav",
	&"keys": "res://assets/sounds/keys.wav",
	&"lock": "res://assets/sounds/lock.wav",
	&"door_break": "res://assets/sounds/door_break.wav",
	&"hurt": "res://assets/sounds/enemy_hurt.ogg",
	&"punch": "res://assets/sounds/punch.wav",
	&"jump": "res://assets/sounds/jump_a.ogg",
	&"steps": "res://assets/sounds/walking.ogg",
	&"engine": "res://assets/sounds/engine.ogg",
	&"crash": "res://assets/sounds/impact.ogg",
	&"cash": "res://assets/sounds/coins.wav",
	&"smash": "res://assets/sounds/break.ogg",
	&"click": "res://assets/sounds/toggle.ogg",
	&"ui_click": "res://assets/sounds/ui_click.ogg",
	&"ui_move": "res://assets/sounds/ui_move.ogg",
	&"ui_open": "res://assets/sounds/ui_open.ogg",
	&"ui_close": "res://assets/sounds/ui_close.ogg",
}
## Sounds made here rather than loaded from a file.
const GENERATED: Array[StringName] = [&"siren", &"alarm", &"rotor", &"bark", &"kill", &"star_up", &"star_down", &"pickup", &"skid", &"boom", &"hiss", &"burn"]
const MIX_RATE := 22050
## How far away a sound in the world can be heard.
const HEARING_RANGE := 45.0

var _generated: Dictionary[StringName, AudioStream] = {}
var _last_cash := 0


func _ready() -> void:
	_last_cash = Wallet.cash
	Wallet.changed.connect(_on_wallet_changed)


func stream(sound: StringName) -> AudioStream:
	if sound in GENERATED:
		if not _generated.has(sound):
			match sound:
				&"kill": _generated[sound] = _make_kill()
				&"star_up": _generated[sound] = _make_sting(true)
				&"star_down": _generated[sound] = _make_sting(false)
				&"pickup": _generated[sound] = _make_pickup()
				&"skid": _generated[sound] = _make_skid()
				&"boom": _generated[sound] = _make_boom()
				&"hiss": _generated[sound] = _make_hiss()
				&"burn": _generated[sound] = _make_burn()
				&"siren": _generated[sound] = _make_siren()
				&"alarm": _generated[sound] = _make_alarm()
				&"rotor": _generated[sound] = _make_rotor()
				_: _generated[sound] = _make_bark()
		return _generated[sound]
	return load(SOUNDS[sound])


## Plays a sound once with no position, for things the player does.
func play(sound: StringName, volume_db := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer.new()
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.finished.connect(player.queue_free)
	# Menu sounds have to play while the game is paused behind the menu.
	player.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(player)
	player.play()


## Plays a sound once at a place in the world.
func play_at(sound: StringName, where: Vector3, volume_db := 0.0, pitch := 1.0) -> void:
	var player := AudioStreamPlayer3D.new()
	player.stream = stream(sound)
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.max_distance = HEARING_RANGE
	player.unit_size = 6.0
	player.finished.connect(player.queue_free)
	add_child(player)
	player.global_position = where
	player.play()
	# What breaks throws bits: glass from a smash, dust from a forced door.
	if sound == &"smash":
		Juice.shatter(where)
	elif sound == &"door_break":
		Juice.puff(where, Juice.COLOR_DUST, 8)
		Juice.shake_from(where, 0.3, 12.0)


## A looping sound fixed to `parent`, silent until it is told to play.
func loop_on(parent: Node3D, sound: StringName, volume_db := 0.0) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	var source := stream(sound)
	if source is AudioStreamOggVorbis:
		source = source.duplicate()
		source.loop = true
	player.stream = source
	player.volume_db = volume_db
	player.max_distance = HEARING_RANGE
	player.unit_size = 6.0
	parent.add_child(player)
	return player


func _on_wallet_changed() -> void:
	if Wallet.cash > _last_cash:
		play(&"cash", -4.0)
	_last_cash = Wallet.cash


## A two-tone police siren, made here because no free one could be fetched.
func _make_siren() -> AudioStreamWAV:
	return _tone(1.2, func(t: float) -> float:
		var pitch := 650.0 if fmod(t, 1.2) < 0.6 else 480.0
		return 0.35 * signf(sin(TAU * pitch * t)) * 0.5 + 0.25 * sin(TAU * pitch * t))


## A ringing burglar alarm.
func _make_alarm() -> AudioStreamWAV:
	return _tone(0.5, func(t: float) -> float:
		var on := fmod(t, 0.5) < 0.3
		return 0.4 * sin(TAU * 1900.0 * t) * (0.6 + 0.4 * sin(TAU * 28.0 * t)) if on else 0.0)


## Helicopter blades: a dull thump eleven times a second over a low drone.
func _make_rotor() -> AudioStreamWAV:
	return _tone(4.0 / 11.0, func(t: float) -> float:
		var beat := fmod(t * 11.0, 1.0)
		return 0.75 * sin(TAU * 58.0 * beat / 11.0) * exp(-beat * 5.0) + 0.12 * sin(TAU * 88.0 * t))


## A dog's bark: a rough note that jumps up and falls away, once.
func _make_bark() -> AudioStreamWAV:
	var bark := _tone(0.24, func(t: float) -> float:
		var pitch := 420.0 + 260.0 * exp(-t * 18.0) - 700.0 * t
		var throat := 0.6 * sin(TAU * pitch * t) + 0.3 * signf(sin(TAU * pitch * 0.5 * t)) + randf_range(-0.35, 0.35)
		return 0.8 * throat * minf(t * 90.0, 1.0) * exp(-t * 13.0))
	bark.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return bark


## A low thud with a click on the front of it, for a kill.
func _make_kill() -> AudioStreamWAV:
	return _once(_tone(0.22, func(t: float) -> float:
		var thud := sin(TAU * (150.0 - 380.0 * t) * t) * exp(-t * 16.0)
		return 0.9 * thud + 0.4 * randf_range(-1.0, 1.0) * exp(-t * 180.0)))


## Two quick notes, rising for a star gained and falling for one lost.
func _make_sting(rising: bool) -> AudioStreamWAV:
	return _once(_tone(0.34, func(t: float) -> float:
		var second := t > 0.12
		var pitch := (740.0 if second else 554.0) if rising else (392.0 if second else 523.0)
		var since := t - 0.12 if second else t
		var note := sin(TAU * pitch * t) + 0.35 * sin(TAU * pitch * 2.0 * t) + 0.15 * signf(sin(TAU * pitch * t))
		return 0.45 * note * minf(since * 200.0, 1.0) * exp(-since * 9.0)))


## A short bright blip for something pocketed.
func _make_pickup() -> AudioStreamWAV:
	return _once(_tone(0.12, func(t: float) -> float:
		return 0.4 * sin(TAU * (880.0 + 2600.0 * t) * t) * minf(t * 300.0, 1.0) * exp(-t * 22.0)))


## Tyres letting go: a harsh hiss with a squeal in it, to loop.
func _make_skid() -> AudioStreamWAV:
	return _tone(0.5, func(t: float) -> float:
		var squeal := sin(TAU * 1250.0 * t + 2.5 * sin(TAU * 24.0 * t))
		return 0.22 * randf_range(-1.0, 1.0) + 0.2 * squeal * (0.7 + 0.3 * sin(TAU * 8.0 * t)))


## An explosion: a crack, and a low rumble that rolls away after it.
func _make_boom() -> AudioStreamWAV:
	var state := [0.0]
	return _once(_tone(1.6, func(t: float) -> float:
		# Noise with the top taken off it, more so as it goes on.
		state[0] = lerpf(state[0], randf_range(-1.0, 1.0), 0.06 + 0.5 * exp(-t * 14.0))
		var thump := sin(TAU * (62.0 - 22.0 * t) * t) * exp(-t * 4.5)
		return 1.9 * state[0] * exp(-t * 3.0) + 0.7 * thump))


## Gas let out of a can.
func _make_hiss() -> AudioStreamWAV:
	return _once(_tone(1.8, func(t: float) -> float:
		return 0.3 * randf_range(-1.0, 1.0) * minf(t * 30.0, 1.0) * exp(-t * 2.2)))


## Petrol catching, and crackling for a while.
func _make_burn() -> AudioStreamWAV:
	var state := [0.0]
	return _once(_tone(7.0, func(t: float) -> float:
		state[0] = lerpf(state[0], randf_range(-1.0, 1.0), 0.12)
		var crackle := randf_range(-0.8, 0.8) if randf() < 0.004 else 0.0
		return (1.1 * state[0] * (0.5 + 1.2 * exp(-t * 3.0)) + crackle) * clampf(7.0 - t, 0.0, 1.0)))


func _once(sound: AudioStreamWAV) -> AudioStreamWAV:
	sound.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return sound


func _tone(seconds: float, wave: Callable) -> AudioStreamWAV:
	var count := int(seconds * MIX_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var value: float = wave.call(float(i) / MIX_RATE)
		data.encode_s16(i * 2, int(clampf(value, -1.0, 1.0) * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_end = count
	return wav
