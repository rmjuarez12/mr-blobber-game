class_name Candy
extends CharacterBody2D
## A thrown candy. It lands, and the blob walks over to eat it.

enum Kind { LADDER, HOLE, PARACHUTE }

const COLORS: Dictionary[Kind, Color] = {
	Kind.LADDER: Color("ffd23f"),
	Kind.HOLE: Color("b36bff"),
	Kind.PARACHUTE: Color("ff7f50"),
}

@export var gravity := 1200.0

var kind := Kind.LADDER


func _physics_process(delta: float) -> void:
	velocity.y += gravity * delta
	move_and_slide()
	if is_on_floor():
		velocity.x = 0.0


func _draw() -> void:
	draw_circle(Vector2.ZERO, 6.0, COLORS[kind])
