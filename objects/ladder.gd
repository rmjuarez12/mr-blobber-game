class_name Ladder
extends Area2D
## Climbable area that rises from its origin.

const WIDTH := 36.0
const KID_LAYER := 4

var height := 192.0


func _ready() -> void:
	collision_layer = 0
	collision_mask = KID_LAYER
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(WIDTH, height)
	var shape := CollisionShape2D.new()
	shape.shape = rectangle
	shape.position.y = -height * 0.5
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_top_y() -> float:
	return global_position.y - height


func _on_body_entered(body: Node2D) -> void:
	if body is Kid:
		(body as Kid).ladder = self


func _on_body_exited(body: Node2D) -> void:
	if body is Kid and (body as Kid).ladder == self:
		(body as Kid).ladder = null


func _draw() -> void:
	var color := Color("f4f1ff")
	for side: float in [-1.0, 1.0]:
		var x := side * (WIDTH * 0.5 - 3.0)
		draw_line(Vector2(x, 0.0), Vector2(x, -height), color, 6.0)
	var rung_y := -12.0
	while rung_y > -height:
		draw_line(Vector2(-WIDTH * 0.5, rung_y), Vector2(WIDTH * 0.5, rung_y), color, 4.0)
		rung_y -= 20.0
