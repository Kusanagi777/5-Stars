extends Node
## The sauce: the small answers the game gives to what the player does. A
## rattle of the camera, a beat of stopped time when a blow lands, sparks,
## smoke and dust, and numbers that pop up when money changes hands. None of
## it changes what happens, only how it feels.

## Asks the display for a line that floats up by the cash and fades.
signal popup(text: String, color: Color)

## How fast the camera's rattle dies away, a second.
const TRAUMA_FADE := 1.8
const COLOR_SPARK := Color(1.0, 0.78, 0.3)
const COLOR_DUST := Color(0.62, 0.58, 0.52)
const COLOR_SMOKE := Color(0.82, 0.82, 0.8, 0.55)
const COLOR_GLASS := Color(0.75, 0.9, 0.95)
const COLOR_FLASH := Color(1.0, 0.85, 0.5)
const COLOR_GAIN := Color(0.45, 1.0, 0.5)
const COLOR_LOOT := Color(1.0, 0.85, 0.3)
const COLOR_LOSS := Color(1.0, 0.4, 0.35)
## A blow that lands, a shot to the head, and a kill each hold the world
## still for a moment: how slow it goes, and for how long in real seconds.
const STOP_PUNCH := Vector2(0.05, 0.07)
const STOP_HEAD := Vector2(0.1, 0.06)
const STOP_KILL := Vector2(0.3, 0.2)
const STOP_CRASH := Vector2(0.15, 0.06)

## From 0 to 1. The player's camera shakes by its square, so small knocks
## barely show and big ones throw the view about.
var trauma := 0.0

var _stop_left := 0.0
var _stop_scale := 1.0
var _clock := 0
var _combat: PlayerCombat
var _last_cash := 0
var _last_loot := 0
var _last_stars := 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_clock = Time.get_ticks_usec()
	_last_cash = Wallet.cash + Wallet.banked
	_last_loot = Wallet.loot_value
	_last_stars = Heat.stars
	Wallet.changed.connect(_on_wallet_changed)
	Heat.stars_changed.connect(_on_stars_changed)


func _process(_delta: float) -> void:
	# Real time, so that stopping the world does not stop this too.
	var now := Time.get_ticks_usec()
	var passed := (now - _clock) / 1000000.0
	var real := minf(passed, 0.1)
	_clock = now
	trauma = maxf(trauma - TRAUMA_FADE * real, 0.0)
	if _stop_left > 0.0:
		# Never held for longer than asked, however slow the frames are.
		_stop_left -= passed
		Engine.time_scale = _stop_scale if _stop_left > 0.0 else _usual_time()
	if not is_instance_valid(_combat):
		var player := get_tree().get_first_node_in_group(&"player") as Player
		if player != null and player.combat != null:
			_combat = player.combat
			_combat.hit_landed.connect(_on_hit_landed)


## Rattles the camera. Knocks add up, to a limit.
func shake(amount: float) -> void:
	trauma = minf(trauma + amount, 1.0)


## Rattles it by how near something happened: nothing beyond `reach` metres.
func shake_from(place: Vector3, amount: float, reach := 30.0) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Node3D
	if player != null:
		shake(amount * clampf(1.0 - player.global_position.distance_to(place) / reach, 0.0, 1.0))


## Holds the world nearly still for a moment of real time.
func hit_stop(stop: Vector2) -> void:
	if get_tree().paused or (_stop_left > 0.0 and stop.y < _stop_left):
		return
	_stop_scale = minf(stop.x, _usual_time())
	_stop_left = stop.y
	Engine.time_scale = _stop_scale


## Bits thrown out from a point: sparks, dust, glass. They free themselves.
func burst(at: Vector3, direction: Vector3, color: Color, amount := 10, speed := 4.0, life := 0.4,
		size := 0.04, weight := 9.0, spread := 40.0) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var bits := CPUParticles3D.new()
	bits.one_shot = true
	bits.amount = amount
	bits.lifetime = life
	bits.explosiveness = 1.0
	bits.direction = direction
	bits.spread = spread
	bits.initial_velocity_min = speed * 0.4
	bits.initial_velocity_max = speed
	bits.gravity = Vector3.DOWN * weight
	bits.scale_amount_min = 0.5
	bits.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, color)
	fade.set_color(1, Color(color, 0.0))
	bits.color_ramp = fade
	var mesh := BoxMesh.new()
	mesh.size = Vector3.ONE * size * 2.0
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mesh.material = material
	bits.mesh = mesh
	scene.add_child(bits)
	bits.global_position = at
	bits.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(bits.queue_free)


## Hot sparks off metal or stone.
func sparks(at: Vector3, direction: Vector3, amount := 8) -> void:
	burst(at, direction, COLOR_SPARK, amount, 7.0, 0.3, 0.02, 12.0, 30.0)


## A slow puff that hangs and drifts up: dust kicked up, or smoke.
func puff(at: Vector3, color := COLOR_DUST, amount := 6, size := 0.16) -> void:
	burst(at, Vector3.UP, color, amount, 1.4, 0.7, size, -0.6, 70.0)


## Broken glass.
func shatter(at: Vector3, amount := 16) -> void:
	burst(at, Vector3.UP, COLOR_GLASS, amount, 4.5, 0.6, 0.03, 11.0, 80.0)
	shake_from(at, 0.25, 12.0)


## The flash at the muzzle of a gun: a light for an instant, and a flare.
func muzzle_flash(at: Vector3, direction: Vector3, big := false) -> void:
	var scene := get_tree().current_scene
	if scene == null:
		return
	var light := OmniLight3D.new()
	light.light_color = COLOR_FLASH
	light.light_energy = 3.5 if big else 2.2
	light.omni_range = 9.0 if big else 6.0
	light.shadow_enabled = false
	scene.add_child(light)
	light.global_position = at + direction * 0.5
	get_tree().create_timer(0.05).timeout.connect(light.queue_free)
	burst(at + direction * 0.55, direction, COLOR_FLASH, 5 if big else 3, 6.0, 0.07, 0.05 if big else 0.035, 0.0, 14.0)


func _usual_time() -> float:
	return _combat.wanted_time_scale() if is_instance_valid(_combat) else 1.0


func _on_hit_landed(killed: bool, headshot: bool) -> void:
	if killed:
		hit_stop(STOP_KILL)
		shake(0.25)
		Sfx.play(&"kill", -5.0, randf_range(0.95, 1.05))
	elif not _combat.is_armed:
		hit_stop(STOP_PUNCH)
		shake(0.3)
	elif headshot:
		hit_stop(STOP_HEAD)


func _on_wallet_changed() -> void:
	var cash := Wallet.cash + Wallet.banked
	var loot := Wallet.loot_value
	if cash > _last_cash:
		popup.emit("+$%s" % UiTheme.grouped(cash - _last_cash), COLOR_GAIN)
	elif cash < _last_cash:
		popup.emit("-$%s" % UiTheme.grouped(_last_cash - cash), COLOR_LOSS)
	if loot > _last_loot:
		popup.emit("+$%s loot" % UiTheme.grouped(loot - _last_loot), COLOR_LOOT)
		Sfx.play(&"pickup", -6.0, randf_range(0.95, 1.08))
	_last_cash = cash
	_last_loot = loot


func _on_stars_changed(stars: int) -> void:
	if stars > _last_stars:
		Sfx.play(&"star_up", -5.0, 1.0 + 0.06 * (stars - 2))
		shake(0.15)
	elif stars < _last_stars:
		Sfx.play(&"star_down", -8.0)
	_last_stars = stars
