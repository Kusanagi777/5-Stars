class_name FocusView
extends Control
## What Focus shows: the colour drains out of the city, and people, police
## and things worth using are picked out, through walls as well.

const PEOPLE_RANGE := 60.0
const THINGS_RANGE := 25.0
const COLOR_THREAT := Color(1.0, 0.22, 0.18)
const COLOR_PERSON := Color(1.0, 1.0, 1.0, 0.75)
const COLOR_THING := Color(1.0, 0.8, 0.2)
const COLOR_MONEY := Color(0.4, 0.95, 0.5)
## Jobs with money or loot at the end of them.
const MONEY_CRIMES: Array[StringName] = [&"store_robbery", &"burglary"]
const FADE_RATE := 6.0
const LOOK_EVERY := 0.25

const SHADER := """
shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, filter_linear;
uniform float strength;
void fragment() {
	vec3 color = texture(screen, SCREEN_UV).rgb;
	float grey = dot(color, vec3(0.3, 0.59, 0.11));
	vec2 off = (SCREEN_UV - 0.5) * 2.0;
	float edge = smoothstep(0.5, 1.9, dot(off, off));
	vec3 seen = mix(color, vec3(grey) * vec3(0.9, 0.98, 1.08), 0.65) * (1.0 - edge * 0.7);
	COLOR = vec4(mix(color, seen, strength), 1.0);
}
"""

var _strength := 0.0
var _tint: ColorRect
var _things: Array[Interactable] = []
var _look_wait := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_tint = ColorRect.new()
	_tint.show_behind_parent = true
	_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	var shader := Shader.new()
	shader.code = SHADER
	var material_ := ShaderMaterial.new()
	material_.shader = shader
	_tint.material = material_
	add_child(_tint)


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group(&"player") as Player
	var on := player != null and player.combat.is_focusing
	_strength = move_toward(_strength, 1.0 if on else 0.0, FADE_RATE * delta / Engine.time_scale)
	visible = _strength > 0.0
	if not visible:
		return
	(_tint.material as ShaderMaterial).set_shader_parameter(&"strength", _strength)
	_look_wait -= delta
	if on and _look_wait <= 0.0:
		_look_wait = LOOK_EVERY
		_find_things(player)
	queue_redraw()


func _find_things(player: Player) -> void:
	_things.clear()
	for thing: Interactable in get_tree().get_nodes_in_group(&"interactables"):
		# Everyone carries one, for being grabbed; people are shown anyway.
		if thing.get_parent() is Civilian or thing.global_position.distance_to(player.global_position) > THINGS_RANGE:
			continue
		if thing.is_usable(player):
			_things.append(thing)


func _draw() -> void:
	var camera := get_viewport().get_camera_3d()
	var player := get_tree().get_first_node_in_group(&"player") as Player
	if camera == null or player == null:
		return
	for thing in _things:
		if is_instance_valid(thing) and thing.is_inside_tree():
			var color := COLOR_MONEY if thing.crime in MONEY_CRIMES else COLOR_THING
			_mark_thing(camera, thing.global_position, color)
	for civilian: Civilian in get_tree().get_nodes_in_group(&"civilians"):
		var armed := civilian.is_staff and civilian.nerve == Civilian.Nerve.ARMED
		_mark_person(camera, player, civilian, COLOR_THREAT if armed else COLOR_PERSON)
	for officer: Officer in get_tree().get_nodes_in_group(&"officers"):
		_mark_person(camera, player, officer, COLOR_THREAT)


## A ring round the head, which is where a shot does the most.
func _mark_person(camera: Camera3D, player: Player, person: Node3D, color: Color) -> void:
	var head := person.global_position + Vector3.UP * 1.68
	if head.distance_to(player.global_position) > PEOPLE_RANGE or camera.is_position_behind(head):
		return
	var at := camera.unproject_position(head)
	var across := at.distance_to(camera.unproject_position(head + camera.global_basis.x * 0.17))
	color.a *= _strength
	draw_arc(at, maxf(across, 4.0), 0.0, TAU, 24, Color(0, 0, 0, 0.5 * _strength), 4.0, true)
	draw_arc(at, maxf(across, 4.0), 0.0, TAU, 24, color, 2.0, true)


func _mark_thing(camera: Camera3D, place: Vector3, color: Color) -> void:
	if camera.is_position_behind(place):
		return
	var at := camera.unproject_position(place)
	for style: Array in [[Color(0, 0, 0, 0.6 * _strength), 8.0], [Color(color, _strength), 6.0]]:
		var half: float = style[1]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -half), at + Vector2(half, 0),
			at + Vector2(0, half), at + Vector2(-half, 0)]), style[0])
