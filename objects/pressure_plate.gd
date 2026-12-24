class_name PressurePlate
extends Area2D
## Reports when something heavy is resting on it.

signal toggled(is_pressed: bool)


func _ready() -> void:
	body_entered.connect(_on_bodies_changed)
	body_exited.connect(_on_bodies_changed)


func is_pressed() -> bool:
	return has_overlapping_bodies()


func _on_bodies_changed(_body: Node2D) -> void:
	toggled.emit(is_pressed())
	queue_redraw()


func _draw() -> void:
	var height := 4.0 if is_pressed() else 10.0
	var color := Color("5fd38d") if is_pressed() else Color("e0566b")
	draw_rect(Rect2(-70.0, -height, 140.0, height), color)
