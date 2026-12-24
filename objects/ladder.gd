class_name Ladder
extends Area3D
## Climbable area that rises from its origin. Against a wall, the origin is at the wall's base.

const WIDTH := 1.0
const DEPTH := 1.4
const KID_LAYER := 4
const RUNG_SPACING := 0.45

var height := 4.8
## Horizontal direction the kid faces while climbing.
var climb_direction := Vector3.FORWARD
var is_against_wall := false


func _ready() -> void:
	collision_layer = 0
	collision_mask = KID_LAYER
	# Local -Z points in the climb direction.
	rotation.y = atan2(-climb_direction.x, -climb_direction.z)
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH + 0.2, height, DEPTH)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(0.0, height * 0.5, DEPTH * 0.5 if is_against_wall else 0.0)
	add_child(shape)
	_build_model()
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func get_top_y() -> float:
	return global_position.y + height


func _on_body_entered(body: Node3D) -> void:
	if body is Kid:
		(body as Kid).ladder = self


func _on_body_exited(body: Node3D) -> void:
	if body is Kid and (body as Kid).ladder == self:
		(body as Kid).ladder = null


func _build_model() -> void:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("f4f1ff")
	var z := 0.12 if is_against_wall else 0.0
	for side: float in [-1.0, 1.0]:
		_add_bar(Vector3(0.14, height, 0.14), Vector3(side * WIDTH * 0.5, height * 0.5, z), material)
	var rung_y := RUNG_SPACING
	while rung_y < height:
		_add_bar(Vector3(WIDTH, 0.1, 0.1), Vector3(0.0, rung_y, z), material)
		rung_y += RUNG_SPACING


func _add_bar(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.position = at
	add_child(bar)
