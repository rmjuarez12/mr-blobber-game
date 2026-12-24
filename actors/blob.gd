class_name Blob
extends CharacterBody2D
## The kid's friend. Follows the kid, walks to candy, and turns into the form it gives.

signal candy_eaten(candy: Candy)
signal candy_refused(candy: Candy, reason: String)

enum State { FOLLOW, SEEK_CANDY, LADDER, HOLE, PARACHUTE }

const HALF_SIZE := Vector2(16.0, 14.0)
const WORLD_MASK := 1
const EAT_DISTANCE := 26.0
const PARACHUTE_OFFSET := Vector2(0.0, -62.0)

@export var kid: Kid
@export var walk_speed := 200.0
@export var hop_velocity := -390.0
@export var gravity := 1200.0
@export var follow_distance := 56.0
@export var hop_cooldown := 0.6
@export var seek_timeout := 4.0
@export_group("Forms")
@export var ladder_height := 192.0
@export var hole_width := 64.0
@export var parachute_reach := 180.0

var state := State.FOLLOW

var _candy: Candy = null
var _ladder: Ladder = null
var _floor: PierceableFloor = null
var _seek_left := 0.0
var _hop_wait := 0.0
var _safe_position := Vector2.ZERO

@onready var _shape: CollisionShape2D = $CollisionShape2D


func _ready() -> void:
	_safe_position = global_position


func _physics_process(delta: float) -> void:
	match state:
		State.FOLLOW:
			_walk_towards(kid.global_position.x, follow_distance, delta)
		State.SEEK_CANDY:
			_seek_candy(delta)
		State.PARACHUTE:
			global_position = kid.global_position + PARACHUTE_OFFSET


func is_transformed() -> bool:
	return state in [State.LADDER, State.HOLE, State.PARACHUTE]


func seek(candy: Candy) -> void:
	_candy = candy
	_seek_left = seek_timeout
	state = State.SEEK_CANDY


func stop_seeking() -> void:
	_candy = null
	state = State.FOLLOW


## Turns back into a blob at the end of the form nearest the kid.
## Returns why it could not, or an empty string on success.
func change_back() -> String:
	var new_velocity := Vector2.ZERO
	match state:
		State.LADDER:
			var top_y := _ladder.get_top_y()
			if kid.global_position.y < (top_y + global_position.y) * 0.5:
				global_position.y = top_y - HALF_SIZE.y
				# Hop towards the kid so he lands on the ledge beside the ladder.
				new_velocity = Vector2(signf(kid.global_position.x - global_position.x) * 160.0, -250.0)
			_ladder.queue_free()
			_ladder = null
		State.HOLE:
			if not _floor.close_hole():
				return "Something is still in the hole!"
			if kid.global_position.y < _floor.global_position.y:
				global_position.y = _floor.global_position.y - HALF_SIZE.y
			else:
				global_position.y = _floor.global_position.y + _floor.size.y + HALF_SIZE.y
			_floor = null
		State.PARACHUTE:
			kid.is_gliding = false
			global_position = kid.global_position
		_:
			return ""
	velocity = new_velocity
	_enter_state(State.FOLLOW)
	return ""


func return_to_safe_ground() -> void:
	global_position = _safe_position
	velocity = Vector2.ZERO


func _walk_towards(target_x: float, stop_distance: float, delta: float) -> void:
	var distance := target_x - global_position.x
	_hop_wait -= delta
	if absf(distance) > stop_distance:
		velocity.x = signf(distance) * walk_speed
		if is_on_floor() and is_on_wall() and _hop_wait <= 0.0:
			velocity.y = hop_velocity
			_hop_wait = hop_cooldown
	elif is_on_floor():
		velocity.x = 0.0
	if not is_on_floor():
		velocity.y += gravity * delta
	move_and_slide()
	if is_on_floor():
		_safe_position = global_position


func _seek_candy(delta: float) -> void:
	_seek_left -= delta
	if _seek_left <= 0.0:
		_refuse("Blob can't reach that candy.")
		return
	# Wait for the candy to land, so it marks exactly where he will transform.
	if not _candy.is_on_floor():
		_walk_towards(global_position.x, 1.0, delta)
		return
	_walk_towards(_candy.global_position.x, 3.0, delta)
	var is_centred := absf(_candy.global_position.x - global_position.x) <= 4.0
	var is_close := global_position.distance_to(_candy.global_position) <= EAT_DISTANCE
	if is_on_floor() and is_close and (is_centred or is_on_wall()):
		_eat()


func _eat() -> void:
	match _candy.kind:
		Candy.Kind.LADDER:
			_become_ladder()
		Candy.Kind.HOLE:
			var floor_below := _find_pierceable_floor()
			if floor_below == null:
				_refuse("Holes only work on thin, striped floors.")
				return
			if not floor_below.open_hole(global_position.x, hole_width):
				_refuse("Too close to the edge for a hole.")
				return
			_floor = floor_below
			global_position.y = _floor.global_position.y + _floor.size.y * 0.5
			_enter_state(State.HOLE)
		Candy.Kind.PARACHUTE:
			if global_position.distance_to(kid.global_position) > parachute_reach:
				_refuse("Stay close to Blob to grab the parachute.")
				return
			kid.is_gliding = true
			_enter_state(State.PARACHUTE)
	var eaten := _candy
	_candy = null
	candy_eaten.emit(eaten)


func _refuse(reason: String) -> void:
	var refused := _candy
	stop_seeking()
	candy_refused.emit(refused, reason)


func _become_ladder() -> void:
	var feet_y := global_position.y + HALF_SIZE.y
	var height := ladder_height
	var hit := _cast_ray(Vector2(global_position.x, feet_y - ladder_height))
	if not hit.is_empty():
		height = feet_y - (hit["position"] as Vector2).y
	_ladder = Ladder.new()
	_ladder.height = height
	_ladder.position = Vector2(0.0, HALF_SIZE.y)
	add_child(_ladder)
	_enter_state(State.LADDER)


func _find_pierceable_floor() -> PierceableFloor:
	var hit := _cast_ray(global_position + Vector2(0.0, HALF_SIZE.y + 8.0))
	return null if hit.is_empty() else hit["collider"] as PierceableFloor


func _cast_ray(target: Vector2) -> Dictionary:
	var query := PhysicsRayQueryParameters2D.create(global_position, target, WORLD_MASK)
	return get_world_2d().direct_space_state.intersect_ray(query)


func _enter_state(new_state: State) -> void:
	state = new_state
	_shape.disabled = is_transformed()
	queue_redraw()


func _draw() -> void:
	var body_color := Color("f4f1ff")
	match state:
		State.LADDER:
			pass # The ladder draws itself.
		State.HOLE:
			var half_width := hole_width * 0.5
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(side * half_width, -12.0), Vector2(side * half_width, 12.0), body_color, 5.0)
		State.PARACHUTE:
			draw_circle(Vector2.ZERO, 34.0, body_color)
			draw_rect(Rect2(-34.0, 6.0, 68.0, 30.0), Color("8fa3bf"))
			for side: float in [-1.0, 1.0]:
				draw_line(Vector2(side * 30.0, 6.0), Vector2(side * 8.0, 44.0), body_color, 2.0)
			_draw_face(Vector2(0.0, -10.0))
		_:
			draw_rect(Rect2(-16.0, -2.0, 32.0, 16.0), body_color)
			draw_circle(Vector2(0.0, 0.0), 14.0, body_color)
			_draw_face(Vector2(0.0, -2.0))


func _draw_face(center: Vector2) -> void:
	for side: float in [-1.0, 1.0]:
		draw_circle(center + Vector2(side * 5.0, 0.0), 2.5, Color("23273a"))
