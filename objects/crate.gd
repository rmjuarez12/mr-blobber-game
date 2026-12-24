class_name Crate
extends CharacterBody3D
## A heavy box. The kid can push it, and it falls through holes.

@export var gravity := 25.0

var _push_velocity := Vector3.ZERO


func push(horizontal_velocity: Vector3) -> void:
	_push_velocity = horizontal_velocity


func _physics_process(delta: float) -> void:
	velocity.x = _push_velocity.x
	velocity.z = _push_velocity.z
	_push_velocity = Vector3.ZERO
	velocity.y -= gravity * delta
	move_and_slide()
