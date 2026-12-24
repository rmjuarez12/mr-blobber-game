class_name Candy
extends CharacterBody3D
## A thrown candy. It lands, and the blob walks over to eat it.

enum Kind { LADDER, HOLE, PARACHUTE }

const GRAVITY := 25.0
const RADIUS := 0.15
const COLORS: Dictionary[Kind, Color] = {
	Kind.LADDER: Color("ffd23f"),
	Kind.HOLE: Color("b36bff"),
	Kind.PARACHUTE: Color("ff7f50"),
}

var kind := Kind.LADDER
## Horizontal direction it was thrown in. Decides which way a ladder falls.
var throw_direction := Vector3.FORWARD


func _ready() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = COLORS[kind]
	material.emission_enabled = true
	material.emission = COLORS[kind] * 0.4
	($MeshInstance3D as MeshInstance3D).material_override = material


func _physics_process(delta: float) -> void:
	velocity.y -= GRAVITY * delta
	move_and_slide()
	if is_on_floor() or is_on_wall():
		velocity.x = 0.0
		velocity.z = 0.0
