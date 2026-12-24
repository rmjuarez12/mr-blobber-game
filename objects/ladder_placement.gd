class_name LadderPlacement
extends RefCounted
## Works out where a ladder ends up after tipping over.
## The aiming ghost and the real ladder both use this, so they always agree.

enum Outcome { LEAN, BRIDGE, HANG, FLAT }

const WORLD_MASK := 1
## Height of the ladder's centre line above the floor it stands on.
const LIFT := 0.06
const RAIL_OFFSET := 0.35
const ANGLE_STEP := deg_to_rad(1.0)
const MAX_ANGLE := deg_to_rad(176.0)
## Between these angles from vertical the ladder is a ramp to walk on. Otherwise it is climbed.
const MIN_WALK_ANGLE := deg_to_rad(50.0)
const MAX_WALK_ANGLE := deg_to_rad(130.0)
const SUPPORT_STEP := 0.1
const SUPPORT_DEPTH := 0.2
const MIN_GAP := 0.5

var outcome := Outcome.LEAN
## Where the ladder first stands, before tipping.
var start := Vector3.ZERO
## The lower end it finally turns around. Differs from start when it slips over an edge.
var pivot := Vector3.ZERO
## Horizontal direction it falls in.
var direction := Vector3.FORWARD
## Final angle from vertical.
var angle := 0.0
var length := 0.0

var _space: PhysicsDirectSpaceState3D


static func solve(
		space: PhysicsDirectSpaceState3D, floor_point: Vector3, throw_direction: Vector3,
		full_length: float) -> LadderPlacement:
	var placement := LadderPlacement.new()
	placement._space = space
	placement.start = floor_point + Vector3.UP * LIFT
	placement.pivot = placement.start
	placement.direction = _snap_to_axis(throw_direction)
	placement.length = full_length
	var ceiling := placement._cast_ray(placement.start, placement.start + Vector3.UP * full_length)
	if not ceiling.is_empty():
		placement.length = (ceiling["position"] as Vector3).y - placement.start.y - 0.02
	placement._tip_over()
	placement._space = null
	return placement


## Transform with Y along the ladder and Z out of its upper face, for any angle.
static func get_transform_at(origin: Vector3, fall_direction: Vector3, tilt: float) -> Transform3D:
	var along := Vector3.UP * cos(tilt) + fall_direction * sin(tilt)
	var side := fall_direction.cross(Vector3.UP).normalized()
	return Transform3D(Basis(side, along, side.cross(along)), origin)


func get_final_transform() -> Transform3D:
	return get_transform_at(pivot, direction, angle)


func get_tip() -> Vector3:
	return pivot + _get_along(angle) * length


func is_walkable() -> bool:
	return angle >= MIN_WALK_ANGLE and angle <= MAX_WALK_ANGLE


## Falling along a level axis keeps bridges and crates easy to line up.
static func _snap_to_axis(vector: Vector3) -> Vector3:
	if absf(vector.x) > absf(vector.z):
		return Vector3(signf(vector.x), 0.0, 0.0)
	return Vector3(0.0, 0.0, 1.0 if vector.z > 0.0 else -1.0)


func _tip_over() -> void:
	var level := PI * 0.5
	angle = _sweep(0.0, level)
	if angle < level:
		outcome = Outcome.LEAN
		return

	# Level with the floor: look for what holds it up along its length.
	var last_support := 0.0
	var widest_gap := 0.0
	var distance := 0.0
	while distance <= length - 0.15:
		if _is_supported(distance):
			widest_gap = maxf(widest_gap, distance - last_support)
			last_support = distance
		distance += SUPPORT_STEP
	if last_support >= length * 0.5:
		outcome = Outcome.BRIDGE if widest_gap >= MIN_GAP else Outcome.FLAT
		return

	# Most of its weight is past the edge, so it slips over and swings down.
	outcome = Outcome.HANG
	pivot = start + direction * (_find_edge(last_support) + 0.08)
	angle = _sweep(level, MAX_ANGLE)


## Turns from one angle towards another and returns where the ladder first touches the world.
func _sweep(from: float, to: float) -> float:
	var clear := from
	while clear < to:
		var next := minf(clear + ANGLE_STEP, to)
		if _is_blocked(next):
			for i in 6:
				var middle := (clear + next) * 0.5
				if _is_blocked(middle):
					next = middle
				else:
					clear = middle
			return clear
		clear = next
	return to


func _is_blocked(tilt: float) -> bool:
	var along := _get_along(tilt) * length
	var side := direction.cross(Vector3.UP)
	for offset: float in [-RAIL_OFFSET, 0.0, RAIL_OFFSET]:
		var from := pivot + side * offset
		if not _cast_ray(from, from + along).is_empty():
			return true
	return false


func _is_supported(distance: float) -> bool:
	var from := start + direction * distance
	return not _cast_ray(from, from + Vector3.DOWN * SUPPORT_DEPTH).is_empty()


func _find_edge(supported: float) -> float:
	var unsupported := supported + SUPPORT_STEP
	for i in 5:
		var middle := (supported + unsupported) * 0.5
		if _is_supported(middle):
			supported = middle
		else:
			unsupported = middle
	return unsupported


func _get_along(tilt: float) -> Vector3:
	return Vector3.UP * cos(tilt) + direction * sin(tilt)


func _cast_ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK))
