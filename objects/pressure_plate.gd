class_name PressurePlate
extends Area3D
## Reports when something heavy is resting on it.

signal toggled(is_pressed: bool)

var _material := StandardMaterial3D.new()


func _ready() -> void:
	($MeshInstance3D as MeshInstance3D).material_override = _material
	body_entered.connect(_on_bodies_changed)
	body_exited.connect(_on_bodies_changed)
	_update_color()


func is_pressed() -> bool:
	return has_overlapping_bodies()


func _on_bodies_changed(_body: Node3D) -> void:
	toggled.emit(is_pressed())
	_update_color()


func _update_color() -> void:
	_material.albedo_color = Color("5fd38d") if is_pressed() else Color("e0566b")
	_material.emission_enabled = true
	_material.emission = _material.albedo_color * 0.5
