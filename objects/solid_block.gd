@tool
class_name SolidBlock
extends StaticBody2D
## Grey-box level geometry. The origin is the top-left corner.

@export var size := Vector2(64.0, 64.0):
	set(value):
		size = value
		_rebuild()
@export var color := Color("4a5470"):
	set(value):
		color = value
		queue_redraw()

var _shapes: Array[CollisionShape2D] = []


func _ready() -> void:
	_rebuild()


## Solid parts in local space. Subclasses override this to change shape.
func _get_solid_rects() -> Array[Rect2]:
	return [Rect2(Vector2.ZERO, size)]


func _rebuild() -> void:
	if not is_node_ready() and not is_inside_tree():
		return
	for shape in _shapes:
		shape.free()
	_shapes.clear()
	for rect in _get_solid_rects():
		var rectangle := RectangleShape2D.new()
		rectangle.size = rect.size
		var shape := CollisionShape2D.new()
		shape.shape = rectangle
		shape.position = rect.get_center()
		add_child(shape)
		_shapes.append(shape)
	queue_redraw()


func _draw() -> void:
	for rect in _get_solid_rects():
		draw_rect(rect, color)
