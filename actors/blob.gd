class_name Blob
extends CharacterBody3D
## The kid's friend. Follows the kid, walks to candy, and turns into the form it gives.

signal candy_eaten(candy: Candy)
signal candy_refused(candy: Candy, reason: String)

enum State { FOLLOW, SEEK_CANDY, LADDER, HOLE, PARACHUTE }

const HALF_HEIGHT := 0.4
const WORLD_MASK := 1
const PARACHUTE_OFFSET := Vector3(0.0, 1.5, 0.0)
const TURN_RATE := 10.0

@export var kid: Kid
@export var walk_speed := 5.4
@export var hop_velocity := 8.0
@export var gravity := 25.0
@export var follow_distance := 1.8
@export var hop_cooldown := 0.6
@export var seek_timeout := 4.0
@export_group("Forms")
@export var ladder_height := 4.8
@export var ladder_wall_reach := 1.3
@export var hole_width := 2.2
@export var parachute_reach := 5.0

var state := State.FOLLOW

var _candy: Candy = null
var _ladder: Ladder = null
var _floor: PierceableFloor = null
var _seek_left := 0.0
var _hop_wait := 0.0
var _safe_position := Vector3.ZERO

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _body_model: Node3D = $BodyModel
@onready var _hole_model: Node3D = $HoleModel
@onready var _parachute_model: Node3D = $ParachuteModel


func _ready() -> void:
	_safe_position = global_position
	_enter_state(State.FOLLOW)


func _physics_process(delta: float) -> void:
	match state:
		State.FOLLOW:
			_walk_towards(kid.global_position, follow_distance, delta)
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
	var new_velocity := Vector3.ZERO
	match state:
		State.LADDER:
			var top_y := _ladder.get_top_y()
			if kid.global_position.y > (top_y + global_position.y) * 0.5:
				global_position.y = top_y + HALF_HEIGHT
				# Hop towards the kid so he lands on the ledge beside the ladder.
				new_velocity = _get_flat_offset(kid.global_position).normalized() * 4.5
				new_velocity.y = 5.0
			_ladder.queue_free()
			_ladder = null
		State.HOLE:
			if not _floor.close_hole():
				return "Something is still in the hole!"
			var side := 1.0 if kid.global_position.y > _floor.global_position.y else -1.0
			global_position.y = _floor.global_position.y + side * (_floor.size.y * 0.5 + HALF_HEIGHT)
			_floor = null
		State.PARACHUTE:
			kid.is_gliding = false
			global_position = kid.global_position
		_:
			return ""
	velocity = new_velocity
	_enter_state(State.FOLLOW)
	reset_physics_interpolation()
	return ""


func return_to_safe_ground() -> void:
	global_position = _safe_position
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func _walk_towards(target: Vector3, stop_distance: float, delta: float) -> void:
	var offset := _get_flat_offset(target)
	_hop_wait -= delta
	if offset.length() > stop_distance:
		var direction := offset.normalized()
		velocity.x = direction.x * walk_speed
		velocity.z = direction.z * walk_speed
		_body_model.rotation.y = lerp_angle(
			_body_model.rotation.y, atan2(-direction.x, -direction.z), 1.0 - exp(-TURN_RATE * delta))
		if is_on_floor() and is_on_wall() and _hop_wait <= 0.0:
			velocity.y = hop_velocity
			_hop_wait = hop_cooldown
	elif is_on_floor():
		velocity.x = 0.0
		velocity.z = 0.0
	if not is_on_floor():
		velocity.y -= gravity * delta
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
		_walk_towards(global_position, 1.0, delta)
		return
	_walk_towards(_candy.global_position, 0.08, delta)
	var offset := _candy.global_position - global_position
	var distance := Vector2(offset.x, offset.z).length()
	var is_centred := distance <= 0.12 or (is_on_wall() and distance <= 0.35)
	if is_on_floor() and is_centred and absf(offset.y) < 0.5:
		_eat()


func _eat() -> void:
	match _candy.kind:
		Candy.Kind.LADDER:
			_become_ladder()
		Candy.Kind.HOLE:
			var floor_below := _find_pierceable_floor()
			if floor_below == null:
				_refuse("Holes only work on thin purple floors.")
				return
			if not floor_below.open_hole(global_position, hole_width):
				_refuse("Too close to the edge for a hole.")
				return
			_floor = floor_below
			global_position.y = _floor.global_position.y
			_enter_state(State.HOLE)
		Candy.Kind.PARACHUTE:
			if global_position.distance_to(kid.global_position) > parachute_reach:
				_refuse("Stay close to Blob to grab the parachute.")
				return
			kid.is_gliding = true
			global_position = kid.global_position + PARACHUTE_OFFSET
			_enter_state(State.PARACHUTE)
	velocity = Vector3.ZERO
	reset_physics_interpolation()
	var eaten := _candy
	_candy = null
	candy_eaten.emit(eaten)


func _refuse(reason: String) -> void:
	var refused := _candy
	stop_seeking()
	candy_refused.emit(refused, reason)


## Leans on the nearest wall if there is one, otherwise stands facing away from the kid.
func _become_ladder() -> void:
	var direction := _snap_to_axis(_get_flat_offset(kid.global_position) * -1.0)
	var wall_distance := ladder_wall_reach
	var is_against_wall := false
	for candidate: Vector3 in [Vector3.FORWARD, Vector3.BACK, Vector3.LEFT, Vector3.RIGHT]:
		var wall := _cast_ray(global_position + candidate * ladder_wall_reach)
		if wall.is_empty():
			continue
		var distance := global_position.distance_to(wall["position"])
		if distance < wall_distance:
			wall_distance = distance
			direction = candidate
			is_against_wall = true

	var height := ladder_height
	var ceiling := _cast_ray(global_position + Vector3.UP * (ladder_height - HALF_HEIGHT))
	if not ceiling.is_empty():
		height = (ceiling["position"] as Vector3).y - global_position.y + HALF_HEIGHT
	_ladder = Ladder.new()
	_ladder.height = height
	_ladder.climb_direction = direction
	_ladder.is_against_wall = is_against_wall
	_ladder.position = Vector3.DOWN * HALF_HEIGHT
	if is_against_wall:
		_ladder.position += direction * wall_distance
	add_child(_ladder)
	_enter_state(State.LADDER)


func _snap_to_axis(direction: Vector3) -> Vector3:
	if absf(direction.x) > absf(direction.z):
		return Vector3(signf(direction.x), 0.0, 0.0)
	return Vector3(0.0, 0.0, -1.0 if direction.z <= 0.0 else 1.0)


func _find_pierceable_floor() -> PierceableFloor:
	var hit := _cast_ray(global_position + Vector3.DOWN * (HALF_HEIGHT + 0.2))
	return null if hit.is_empty() else hit["collider"] as PierceableFloor


func _cast_ray(target: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(global_position, target, WORLD_MASK)
	return get_world_3d().direct_space_state.intersect_ray(query)


func _get_flat_offset(target: Vector3) -> Vector3:
	return Vector3(target.x - global_position.x, 0.0, target.z - global_position.z)


func _enter_state(new_state: State) -> void:
	state = new_state
	_shape.disabled = is_transformed()
	_body_model.visible = not is_transformed()
	_hole_model.visible = state == State.HOLE
	_parachute_model.visible = state == State.PARACHUTE
