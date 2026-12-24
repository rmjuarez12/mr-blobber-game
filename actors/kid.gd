class_name Kid
extends CharacterBody2D
## Player-controlled kid: running, jumping, climbing, gliding and pushing crates.

const HALF_SIZE := Vector2(14.0, 24.0)

@export var run_speed := 220.0
@export var acceleration := 1800.0
@export var jump_velocity := -410.0
@export var gravity := 1200.0
@export var climb_speed := 140.0
@export var push_speed := 90.0
@export var glide_fall_speed := 70.0
@export var coyote_time := 0.1
@export var jump_buffer_time := 0.12

var facing := 1.0
var is_gliding := false
## Ladder the kid is touching. Set by the ladder itself.
var ladder: Ladder = null

var _is_climbing := false
var _coyote_left := 0.0
var _jump_buffer_left := 0.0


func _physics_process(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	if direction != 0.0 and signf(direction) != facing:
		facing = signf(direction)
		queue_redraw()

	_coyote_left = coyote_time if is_on_floor() else _coyote_left - delta
	_jump_buffer_left = jump_buffer_time if Input.is_action_just_pressed("jump") else _jump_buffer_left - delta

	_update_climbing()
	if _is_climbing:
		_climb(direction)
	else:
		velocity.x = move_toward(velocity.x, direction * run_speed, acceleration * delta)
		if not is_on_floor():
			velocity.y += gravity * delta
			if is_gliding:
				velocity.y = minf(velocity.y, glide_fall_speed)

	if _jump_buffer_left > 0.0 and (_coyote_left > 0.0 or _is_climbing):
		velocity.y = jump_velocity
		_is_climbing = false
		_coyote_left = 0.0
		_jump_buffer_left = 0.0

	move_and_slide()
	_push_crates()


func _update_climbing() -> void:
	if not is_instance_valid(ladder):
		ladder = null
		_is_climbing = false
		return
	var wants_up := Input.is_action_pressed("climb_up")
	var wants_down := Input.is_action_pressed("climb_down")
	if _is_climbing:
		if is_on_floor() and not wants_up:
			_is_climbing = false
	elif (wants_up and velocity.y >= 0.0) or (wants_down and not is_on_floor()):
		_is_climbing = true


func _climb(direction: float) -> void:
	velocity.x = direction * climb_speed
	velocity.y = Input.get_axis("climb_up", "climb_down") * climb_speed
	# Stop just below the top so the kid keeps hold and can step off sideways.
	if velocity.y < 0.0 and global_position.y + HALF_SIZE.y <= ladder.get_top_y() + 6.0:
		velocity.y = 0.0


func _push_crates() -> void:
	if not is_on_floor():
		return
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var crate := collision.get_collider() as Crate
		if crate and absf(collision.get_normal().x) > 0.7:
			crate.push(-signf(collision.get_normal().x) * push_speed)


func _draw() -> void:
	draw_rect(Rect2(-HALF_SIZE, HALF_SIZE * 2.0), Color("4f8fe6"))
	draw_rect(Rect2(-11.0, -21.0, 22.0, 16.0), Color("f3cfa8"))
	draw_circle(Vector2(facing * 6.0, -14.0), 2.5, Color("23273a"))
