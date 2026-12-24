class_name Kid
extends CharacterBody3D
## Player-controlled kid: running, jumping, climbing, gliding and pushing crates.

const HALF_HEIGHT := 0.6
const TURN_RATE := 14.0
const WORLD_MASK := 1
## Distance the kid keeps from the ladder while climbing.
const CLIMB_OFFSET := 0.45
const STEP_OFF_REACH := 0.8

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


## Pushing towards a ladder climbs it. Pushing away climbs down, or steps off at the bottom.
func _update_climbing(direction: Vector3) -> void:
	if not is_instance_valid(ladder):
		ladder = null
		_is_climbing = false
		return
	var towards_ladder := direction.dot(ladder.get_climb_direction())
	if _is_climbing:
		if is_on_floor() and towards_ladder <= 0.0:
			_is_climbing = false
		elif towards_ladder > 0.0 and _is_ledge_below(0.0):
			_is_climbing = false
	elif velocity.y <= 0.0:
		var wants_up := towards_ladder > 0.5 and not _is_ledge_below(0.0)
		var wants_down := towards_ladder < -0.5 and not is_on_floor()
		_is_climbing = wants_up or wants_down


func _climb(direction: Vector3) -> void:
	var climb_direction := ladder.get_climb_direction()
	var bottom := ladder.get_bottom()
	var along := bottom.direction_to(ladder.get_top())
	# Points from the ladder to the side the kid climbs on.
	var outward := (along * climb_direction.dot(along) - climb_direction).normalized()
	var offset := global_position - bottom
	var towards_ladder := direction.dot(climb_direction)
	var sideways := direction - climb_direction * towards_ladder
	var is_at_top := offset.dot(along) >= bottom.distance_to(ladder.get_top()) + HALF_HEIGHT
	if towards_ladder > 0.0 and (is_at_top or _is_ledge_below(STEP_OFF_REACH)):
		velocity = climb_direction * climb_speed
		return
	velocity = along * towards_ladder * climb_speed + sideways * climb_speed * 0.5
	velocity += outward * clampf((CLIMB_OFFSET - offset.dot(outward)) * 10.0, -climb_speed, climb_speed)


## True if there is a ledge to stand on under the kid, or a short way towards the wall.
func _is_ledge_below(forward_reach: float) -> bool:
	var from := global_position + ladder.get_climb_direction() * forward_reach
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * (HALF_HEIGHT + 0.9), WORLD_MASK)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	var ledge_y := (hit["position"] as Vector3).y
	return ledge_y > ladder.get_bottom().y + 0.5 and ledge_y <= get_feet_y() + 0.02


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
