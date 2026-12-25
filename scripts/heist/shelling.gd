class_name Shelling
extends Node3D
## Artillery. Shells fall on whoever is being aimed at: each is heard
## coming and marks the ground red, so somebody who keeps moving and
## turning can live through it, and a solid roof stops it. Nobody who
## stands still does.

const EVERY := 3.2
const FUSE := 1.7
const BLAST := 6.5
const DAMAGE := 130.0
## A car's bodywork takes some of it.
const IN_CAR := 0.55
const STRAY := 3.5
const COLOR_MARK := Color(1.0, 0.12, 0.05, 0.35)

var _wait := EVERY * 0.6


## Called every frame while they are shooting at somebody.
func aim_at(target: Player, delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	var moving := target.vehicle.velocity if target.vehicle != null else target.velocity
	moving.y = 0.0
	var stray := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf() * STRAY
	fire(target.global_position + moving * FUSE + stray)


## One shell on its way to the ground, or the roof, at a point.
func fire(at: Vector3) -> void:
	var space := get_world_3d().direct_space_state
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 80.0, at + Vector3.DOWN * 40.0, 1))
	var ground: Vector3 = hit["position"] if not hit.is_empty() else at
	var mark := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = BLAST
	disc.bottom_radius = BLAST
	disc.height = 0.12
	var paint := StandardMaterial3D.new()
	paint.albedo_color = COLOR_MARK
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc.material = paint
	mark.mesh = disc
	mark.top_level = true
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mark)
	mark.global_position = ground + Vector3.UP * 0.1
	mark.scale = Vector3(0.2, 1.0, 0.2)
	Sfx.play_at(&"star_down", ground, 4.0, 0.5)
	var fall := mark.create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	fall.tween_property(mark, "scale", Vector3.ONE, FUSE)
	fall.tween_callback(func() -> void:
		mark.queue_free()
		_burst(ground))


func _burst(at: Vector3) -> void:
	Sfx.play_at(&"crash", at, 10.0, 0.45)
	Sfx.play_at(&"shot_heavy", at, 8.0, 0.4)
	Juice.burst(at + Vector3.UP * 0.4, Vector3.UP, Color(1.0, 0.55, 0.12), 40, 13.0, 0.7)
	Juice.puff(at + Vector3.UP, Juice.COLOR_SMOKE, 24, 0.9)
	Juice.shake_from(at, 0.9, 45.0)
	var target := get_tree().get_first_node_in_group(&"player") as Player
	if target == null or target.is_riding:
		return
	var harm := harm_at(at, target.global_position)
	if harm <= 0.0:
		return
	# Something solid in between, such as a wall or a roof, takes the blast.
	var from := at + Vector3.UP * 0.8
	var query := PhysicsRayQueryParameters3D.create(from, target.global_position + Vector3.UP * 1.0, 1)
	if not get_world_3d().direct_space_state.intersect_ray(query).is_empty():
		return
	if target.vehicle != null:
		harm *= IN_CAR
		if harm > DAMAGE * IN_CAR * 0.5:
			target.vehicle.window_broken = true
	target.take_damage(harm)


static func harm_at(shell: Vector3, victim: Vector3) -> float:
	return DAMAGE * maxf(1.0 - shell.distance_to(victim) / BLAST, 0.0)
