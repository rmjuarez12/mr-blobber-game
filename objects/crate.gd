class_name Crate
extends CharacterBody2D
## A heavy box. The kid can push it, and it falls through holes.

@export var gravity := 1200.0

var _push_velocity := 0.0


func push(horizontal_velocity: float) -> void:
	_push_velocity = horizontal_velocity


func _physics_process(delta: float) -> void:
	velocity.x = _push_velocity
	_push_velocity = 0.0
	velocity.y += gravity * delta
	move_and_slide()


func _draw() -> void:
	var rect := Rect2(-20.0, -20.0, 40.0, 40.0)
	draw_rect(rect, Color("a9713f"))
	draw_rect(rect.grow(-3.0), Color("6e4626"), false, 4.0)
