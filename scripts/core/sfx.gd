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
const MIX_RATE := 22050
## How far away a sound in the world can be heard.
const HEARING_RANGE := 45.0

var _generated: Dictionary[StringName, AudioStream] = {}
var _last_cash := 0


func _ready() -> void:
	_last_cash = Wallet.cash
	Wallet.changed.connect(_on_wallet_changed)


func stream(sound: StringName) -> AudioStream:
	if sound in [&"siren", &"alarm", &"rotor", &"bark"]:
		if not _generated.has(sound):
			match sound:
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
