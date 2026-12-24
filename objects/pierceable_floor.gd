@tool
class_name PierceableFloor
extends SolidBlock
## A thin floor that the blob can open a hole in.

const MOVING_BODIES_MASK := 2 | 4
const EDGE_MARGIN := 4.0

var _hole_x := 0.0
var _hole_width := 0.0


## Opens a hole centred on global_x. Returns false if it would not fit.
func open_hole(global_x: float, width: float) -> bool:
	var left := global_x - global_position.x - width * 0.5
	if left < EDGE_MARGIN or left + width > size.x - EDGE_MARGIN:
		return false
	_hole_x = left
	_hole_width = width
	_rebuild()
	return true


## Closes the hole. Returns false while a body is inside it.
func close_hole() -> bool:
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(_hole_width, size.y) - Vector2.ONE
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = rectangle
	query.transform = Transform2D(0.0, global_position + Vector2(_hole_x + _hole_width * 0.5, size.y * 0.5))
	query.collision_mask = MOVING_BODIES_MASK
	if not get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	_hole_width = 0.0
	_rebuild()
	return true


func _get_solid_rects() -> Array[Rect2]:
	if _hole_width <= 0.0:
		return [Rect2(Vector2.ZERO, size)]
	var right := _hole_x + _hole_width
	return [Rect2(0.0, 0.0, _hole_x, size.y), Rect2(right, 0.0, size.x - right, size.y)]


func _draw() -> void:
	super()
	for rect in _get_solid_rects():
		var x := rect.position.x + 8.0
		while x < rect.end.x:
			draw_line(Vector2(x, 0.0), Vector2(x, size.y), color.lightened(0.35), 3.0)
			x += 16.0
