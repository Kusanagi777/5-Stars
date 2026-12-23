class_name Player
extends CharacterBody3D
## Third-person player: walk, sprint, crouch and jump, with a mouse-driven
## orbit camera. Movement is relative to where the camera is looking.

@export_group("Movement")
@export var walk_speed := 4.0
@export var sprint_speed := 7.5
@export var crouch_speed := 2.0
@export var jump_velocity := 4.5
@export var acceleration := 14.0
@export var air_acceleration := 3.0
@export var turn_speed := 12.0

@export_group("Camera")
@export var mouse_sensitivity := 0.0025
@export var min_pitch := deg_to_rad(-70.0)
@export var max_pitch := deg_to_rad(35.0)

const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.1
const EYE_OFFSET := 0.3
const CROUCH_LERP_SPEED := 10.0

## True while the player is crouched. Stealth systems read this.
var is_crouching := false
## True while the player is moving at sprint speed. Stealth systems read this.
var is_sprinting := false

var _height := STAND_HEIGHT

@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _visual: Node3D = $Visual
@onready var _pivot: Node3D = $CameraPivot
@onready var _spring_arm: SpringArm3D = $CameraPivot/SpringArm3D
@onready var _headroom: RayCast3D = $Headroom


func _ready() -> void:
	# The capsule is resized when crouching, so it must not be shared.
	_collision.shape = _collision.shape.duplicate()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_pivot.rotation.y -= event.relative.x * mouse_sensitivity
		_spring_arm.rotation.x = clampf(
			_spring_arm.rotation.x - event.relative.y * mouse_sensitivity, min_pitch, max_pitch
		)


func _physics_process(delta: float) -> void:
	_update_crouch(delta)

	if not is_on_floor():
		velocity += get_gravity() * delta
	elif Input.is_action_just_pressed("jump") and not is_crouching:
		velocity.y = jump_velocity

	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := _pivot.global_basis * Vector3(input.x, 0.0, input.y)
	direction.y = 0.0
	direction = direction.limit_length(1.0)

	is_sprinting = (
		Input.is_action_pressed("sprint") and not is_crouching and not direction.is_zero_approx()
	)
	var speed := walk_speed
	if is_crouching:
		speed = crouch_speed
	elif is_sprinting:
		speed = sprint_speed

	var accel := acceleration if is_on_floor() else air_acceleration
	var target := direction * speed
	velocity.x = move_toward(velocity.x, target.x, accel * speed * delta)
	velocity.z = move_toward(velocity.z, target.z, accel * speed * delta)

	if not direction.is_zero_approx():
		var facing := atan2(-direction.x, -direction.z)
		_visual.rotation.y = lerp_angle(_visual.rotation.y, facing, turn_speed * delta)

	move_and_slide()


func _update_crouch(delta: float) -> void:
	var wants_crouch := Input.is_action_pressed("crouch")
	if wants_crouch and is_on_floor():
		is_crouching = true
	elif not wants_crouch and is_crouching and not _headroom.is_colliding():
		# Only stand up when there is room overhead.
		is_crouching = false

	var target_height := CROUCH_HEIGHT if is_crouching else STAND_HEIGHT
	_height = move_toward(_height, target_height, CROUCH_LERP_SPEED * delta)

	var capsule := _collision.shape as CapsuleShape3D
	capsule.height = _height
	_collision.position.y = _height / 2.0
	_visual.scale.y = _height / STAND_HEIGHT
	_pivot.position.y = _height - EYE_OFFSET
