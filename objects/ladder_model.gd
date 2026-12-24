class_name LadderModel
extends Node3D
## Ladder mesh that rises along local Y from its origin, with Blob's eyes at the far end.

const WIDTH := 1.0
const THICKNESS := 0.12
const RUNG_SPACING := 0.4


func build(length: float, material: Material, has_eyes: bool) -> void:
	for child in get_children():
		child.free()
	for side: float in [-1.0, 1.0]:
		_add_bar(Vector3(THICKNESS, length, THICKNESS), Vector3(side * WIDTH * 0.5, length * 0.5, 0.0), material)
	var rung_y := RUNG_SPACING * 0.5
	while rung_y < length - 0.3:
		_add_bar(Vector3(WIDTH, 0.12, THICKNESS * 0.8), Vector3(0.0, rung_y, 0.0), material)
		rung_y += RUNG_SPACING
	_add_bar(Vector3(WIDTH, 0.34, THICKNESS), Vector3(0.0, length - 0.17, 0.0), material)
	if has_eyes:
		var eye_material := StandardMaterial3D.new()
		eye_material.albedo_color = Color("23273a")
		# On both faces, so he can be seen whichever way he fell.
		for side: float in [-1.0, 1.0]:
			_add_bar(Vector3(0.09, 0.16, THICKNESS + 0.04), Vector3(side * 0.17, length - 0.17, 0.0), eye_material)


func _add_bar(size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var bar := MeshInstance3D.new()
	bar.mesh = mesh
	bar.material_override = material
	bar.position = at
	add_child(bar)
