@tool
class_name SolidBlock
extends StaticBody3D
## Grey-box level geometry with a one-metre checker. The origin is the centre.

@export var size := Vector3(2.0, 2.0, 2.0):
	set(value):
		size = value
		_rebuild()
@export var color := Color("6b7796"):
	set(value):
		color = value
		_rebuild()

static var _checker: ImageTexture = null

var _parts: Array[Node3D] = []


func _ready() -> void:
	_rebuild()


## Solid parts in local space. Subclasses override this to change shape.
func _get_solid_boxes() -> Array[AABB]:
	return [AABB(size * -0.5, size)]


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for part in _parts:
		part.free()
	_parts.clear()
	var material := _create_material()
	for box in _get_solid_boxes():
		var box_shape := BoxShape3D.new()
		box_shape.size = box.size
		var shape := CollisionShape3D.new()
		shape.shape = box_shape
		var box_mesh := BoxMesh.new()
		box_mesh.size = box.size
		var mesh := MeshInstance3D.new()
		mesh.mesh = box_mesh
		mesh.material_override = material
		for part: Node3D in [shape, mesh]:
			part.position = box.get_center()
			add_child(part)
			_parts.append(part)


func _create_material() -> StandardMaterial3D:
	if _checker == null:
		var image := Image.create_empty(2, 2, false, Image.FORMAT_RGB8)
		image.fill(Color.WHITE)
		image.set_pixel(0, 0, Color(0.86, 0.86, 0.86))
		image.set_pixel(1, 1, Color(0.86, 0.86, 0.86))
		_checker = ImageTexture.create_from_image(image)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.albedo_texture = _checker
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	material.uv1_triplanar = true
	material.uv1_world_triplanar = true
	material.uv1_scale = Vector3.ONE * 0.5
	if color.a < 1.0:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return material
