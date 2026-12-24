class_name Kid
extends CharacterBody3D
## Player-controlled kid: running, jumping, climbing, gliding and pushing crates.

const HALF_HEIGHT := 0.6
const TURN_RATE := 14.0

@export var view: CameraRig
@export var run_speed := 6.0
@export var acceleration := 45.0
@export var jump_velocity := 9.0
@export var gravity := 25.0
@export var climb_speed := 3.5
@export var push_speed := 2.3
@export var glide_fall_speed := 1.5
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

var is_gliding := false
## Ladder the kid is touching. Set by the ladder itself.
var ladder: Ladder = null

var _is_climbing := false
var _coyote_left := 0.0
var _jump_buffer_left := 0.0

@onready var _model: Node3D = $Model


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var direction := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, view.yaw)

	_coyote_left = coyote_time if is_on_floor() else _coyote_left - delta
	_jump_buffer_left = jump_buffer_time if Input.is_action_just_pressed("jump") else _jump_buffer_left - delta

	_update_climbing(direction)
	if _is_climbing:
		_climb(direction)
	else:
		var horizontal := Vector3(velocity.x, 0.0, velocity.z).move_toward(direction * run_speed, acceleration * delta)
		velocity.x = horizontal.x
		velocity.z = horizontal.z
		if not is_on_floor():
			velocity.y -= gravity * delta
			if is_gliding:
				velocity.y = maxf(velocity.y, -glide_fall_speed)

	if _jump_buffer_left > 0.0 and (_coyote_left > 0.0 or _is_climbing):
		velocity.y = jump_velocity
		_is_climbing = false
		_coyote_left = 0.0
		_jump_buffer_left = 0.0

	move_and_slide()
	_push_crates()
	_turn_model(direction, delta)


func set_model_visible(value: bool) -> void:
	_model.visible = value


func get_feet_y() -> float:
	return global_position.y - HALF_HEIGHT


## Walking into a ladder climbs it. Walking away from it climbs down, or steps off at the bottom.
func _update_climbing(direction: Vector3) -> void:
	if not is_instance_valid(ladder):
		ladder = null
		_is_climbing = false
		return
	var towards_ladder := direction.dot(ladder.climb_direction)
	if _is_climbing:
		if is_on_floor() and towards_ladder <= 0.0:
			_is_climbing = false
	elif velocity.y <= 0.0:
		_is_climbing = towards_ladder > 0.5 or (towards_ladder < -0.5 and not is_on_floor())


func _climb(direction: Vector3) -> void:
	var towards_ladder := direction.dot(ladder.climb_direction)
	var is_at_top := get_feet_y() >= ladder.get_top_y() - 0.1
	var sideways := direction - ladder.climb_direction * towards_ladder
	velocity = sideways * climb_speed * 0.5
	velocity.y = towards_ladder * climb_speed
	if velocity.y > 0.0:
		if is_at_top:
			velocity.y = 0.0
		# Keep pressing forward, so the kid steps onto the ledge as soon as it is cleared.
		if ladder.is_against_wall or is_at_top:
			velocity += ladder.climb_direction * climb_speed


func _push_crates() -> void:
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var crate := collision.get_collider() as Crate
		if crate == null:
			continue
		var normal := collision.get_normal()
		# Push straight along one axis, so crates are easy to line up.
		if absf(normal.x) > 0.7:
			crate.push(Vector3(-signf(normal.x) * push_speed, 0.0, 0.0))
		elif absf(normal.z) > 0.7:
			crate.push(Vector3(0.0, 0.0, -signf(normal.z) * push_speed))


func _turn_model(direction: Vector3, delta: float) -> void:
	var target_yaw := _model.rotation.y
	if view.is_aiming():
		target_yaw = view.yaw
	elif direction.length_squared() > 0.01:
		target_yaw = atan2(-direction.x, -direction.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, target_yaw, 1.0 - exp(-TURN_RATE * delta))
