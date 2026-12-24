@tool
class_name Spikes
extends Area2D
## Hazard strip. The level decides what touching it does. The origin is the top-left corner.

@export var size := Vector2(300.0, 28.0)


func _ready() -> void:
	var rectangle := RectangleShape2D.new()
	rectangle.size = size
	var shape := CollisionShape2D.new()
	shape.shape = rectangle
	shape.position = size * 0.5
	add_child(shape)


func _draw() -> void:
	var x := 0.0
	while x < size.x:
		draw_colored_polygon(PackedVector2Array([
			Vector2(x, size.y), Vector2(x + 10.0, 0.0), Vector2(x + 20.0, size.y),
		]), Color("e0566b"))
		x += 20.0
