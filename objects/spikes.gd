@tool
class_name Spikes
extends Area3D
## Hazard field. The level decides what touching it does. The origin is the centre.

@export var size := Vector3(10.0, 1.0, 8.0)


func _ready() -> void:
	var box := BoxShape3D.new()
	box.size = size
	var shape := CollisionShape3D.new()
	shape.shape = box
	add_child(shape)

	var material := StandardMaterial3D.new()
	material.albedo_color = Color("e0566b")
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.4
	cone.height = size.y
	cone.radial_segments = 8
	cone.material = material
	var columns := int(size.x)
	var rows := int(size.z)
	var spikes := MultiMesh.new()
	spikes.transform_format = MultiMesh.TRANSFORM_3D
	spikes.mesh = cone
	spikes.instance_count = columns * rows
	for i in spikes.instance_count:
		var cell := Vector3(i % columns + 0.5, 0.0, floori(float(i) / columns) + 0.5)
		spikes.set_instance_transform(i, Transform3D(Basis.IDENTITY, cell - Vector3(size.x, 0.0, size.z) * 0.5))
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = spikes
	add_child(instance)
