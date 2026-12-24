class_name Blob
extends CharacterBody3D
## The kid's friend. Follows the kid, walks to candy, and turns into the form it gives.

signal candy_eaten(candy: Candy)
signal candy_refused(candy: Candy, reason: String)

enum State { FOLLOW, SEEK_CANDY, LADDER, HOLE, PARACHUTE, CLIMBING }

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
@export_group("Wall climbing")
## How far above him the kid must be before he climbs instead of only hopping.
@export var climb_min_height := 0.8
@export var climb_max_height := 6.0
@export var climb_speed := 3.5
@export_group("Forms")
@export var ladder_length := 4.8
@export var hole_width := 2.2
@export var parachute_reach := 5.0

var state := State.FOLLOW

var _candy: Candy = null
var _ladder: Ladder = null
var _floor: PierceableFloor = null
var _seek_left := 0.0
var _hop_wait := 0.0
var _safe_position := Vector3.ZERO
var _climb_direction := Vector3.ZERO
var _climb_start_y := 0.0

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
			_follow_kid(delta)
		State.CLIMBING:
			_climb_wall()
		State.SEEK_CANDY:
			_seek_candy(delta)
		State.PARACHUTE:
			global_position = kid.global_position + PARACHUTE_OFFSET
	# Stretch thin while climbing.
	var target_scale := Vector3(0.8, 1.3, 0.8) if state == State.CLIMBING else Vector3.ONE
	_body_model.scale = _body_model.scale.lerp(target_scale, 1.0 - exp(-12.0 * delta))


func is_transformed() -> bool:
	return state in [State.LADDER, State.HOLE, State.PARACHUTE]


func seek(candy: Candy) -> void:
	_candy = candy
	_seek_left = seek_timeout
	state = State.SEEK_CANDY


func stop_seeking() -> void:
	_candy = null
	if _ladder != null:
		_remove_ladder()
	_enter_state(State.FOLLOW)


## The ladder he currently is, or null.
func get_ladder() -> Ladder:
	return _ladder


## Turns back into a blob at the end of the form nearest the kid.
## Returns why it could not, or an empty string on success.
func change_back() -> String:
	var new_velocity := Vector3.ZERO
	match state:
		State.LADDER:
			new_velocity = _leave_ladder()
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
	# The room may have restarted since this was requested.
	if not is_inside_tree():
		return
	global_position = _safe_position
	velocity = Vector3.ZERO
	reset_physics_interpolation()


func _follow_kid(delta: float) -> void:
	var is_kid_above := kid.is_on_floor() and kid.get_feet_y() - _get_feet_y() > climb_min_height
	# Go right up to the wall when the kid is on top of it.
	_walk_towards(kid.global_position, 0.3 if is_kid_above else follow_distance, delta)
	# He hops first. If that was not enough, he grabs the wall on the way down.
	if not is_kid_above or is_on_floor() or not is_on_wall_only() or velocity.y > 0.0:
		return
	var into_wall := -get_wall_normal()
	into_wall.y = 0.0
	into_wall = into_wall.normalized()
	# Only climb walls between him and the kid, not ones he brushes past.
	if into_wall.dot(_get_flat_offset(kid.global_position).normalized()) < 0.5:
		return
	_climb_direction = into_wall
	_climb_start_y = global_position.y
	_enter_state(State.CLIMBING)


func _climb_wall() -> void:
	velocity = _climb_direction + Vector3.UP * climb_speed
	move_and_slide()
	if is_on_ceiling() or global_position.y - _climb_start_y > climb_max_height:
		# Nowhere to go: let go and drop back down.
		velocity = Vector3.ZERO
		_enter_state(State.FOLLOW)
	elif not is_on_wall():
		# Over the top: a small hop onto the ledge.
		velocity = _climb_direction * 3.0 + Vector3.UP * 3.5
		_enter_state(State.FOLLOW)


func _get_feet_y() -> float:
	return global_position.y - HALF_HEIGHT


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
			if _ladder.placement.outcome == LadderPlacement.Outcome.FLAT:
				# Not used up: it goes back to the kid once he has fallen over.
				_candy.hide()
				return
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


## Stands up where the candy landed and tips over the way it was thrown.
func _become_ladder() -> void:
	var floor_point := _candy.global_position + Vector3.DOWN * Candy.RADIUS
	global_position = floor_point + Vector3.UP * HALF_HEIGHT
	_ladder = Ladder.new()
	_ladder.placement = LadderPlacement.solve(
		get_world_3d().direct_space_state, floor_point, _candy.throw_direction, ladder_length)
	_ladder.settled.connect(_on_ladder_settled)
	add_child(_ladder)
	_enter_state(State.LADDER)


## Moves to the end of the ladder nearest the kid. Returns the velocity to leave with.
func _leave_ladder() -> Vector3:
	var ends: Array[Vector3] = [_ladder.placement.start, _ladder.placement.pivot, _ladder.placement.get_tip()]
	if not _ladder.is_settled():
		ends.resize(1)
	var nearest := ends[0]
	for end in ends:
		if kid.global_position.distance_squared_to(end) < kid.global_position.distance_squared_to(nearest):
			nearest = end
	var is_high_end := _ladder.is_climbable() and nearest.is_equal_approx(_ladder.get_top())
	var new_position := nearest + Vector3.UP * (HALF_HEIGHT + 0.05)
	if not _is_free(new_position):
		new_position -= _ladder.get_climb_direction() * HALF_HEIGHT
	global_position = new_position
	_remove_ladder()
	if not is_high_end:
		return Vector3.ZERO
	# Hop towards the kid so he lands on the ledge beside the ladder.
	return _get_flat_offset(kid.global_position).normalized() * 4.5 + Vector3.UP * 5.0


func _remove_ladder() -> void:
	_ladder.queue_free()
	_ladder = null


func _on_ladder_settled() -> void:
	if _ladder.placement.outcome != LadderPlacement.Outcome.FLAT:
		return
	_remove_ladder()
	_enter_state(State.FOLLOW)
	_refuse("Blob had nothing to lean on and fell flat.")


func _is_free(at: Vector3) -> bool:
	var sphere := SphereShape3D.new()
	sphere.radius = HALF_HEIGHT - 0.02
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	query.transform.origin = at
	query.collision_mask = WORLD_MASK
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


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
