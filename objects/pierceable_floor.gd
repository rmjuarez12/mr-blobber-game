@tool
class_name PierceableFloor
extends SolidBlock
## A thin floor that the blob can open a square hole in.

const MOVING_BODIES_MASK := 2 | 4
const EDGE_MARGIN := 0.1

## The open hole in local X and Z. Empty while closed.
var _hole := Rect2()


## Opens a hole centred on global_center. Returns false if it would not fit.
func open_hole(global_center: Vector3, width: float) -> bool:
	var center := global_center - global_position
	var hole := Rect2(center.x - width * 0.5, center.z - width * 0.5, width, width)
	if not _get_outline().grow(-EDGE_MARGIN).encloses(hole):
		return false
	_hole = hole
	_rebuild()
	return true


## Closes the hole. Returns false while a body is inside it.
func close_hole() -> bool:
	var box := BoxShape3D.new()
	box.size = Vector3(_hole.size.x, size.y, _hole.size.y) - Vector3.ONE * 0.04
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	var center := _hole.get_center()
	query.transform = Transform3D(Basis.IDENTITY, global_position + Vector3(center.x, 0.0, center.y))
	query.collision_mask = MOVING_BODIES_MASK
	if not get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		return false
	_hole = Rect2()
	_rebuild()
	return true


func _get_outline() -> Rect2:
	return Rect2(size.x * -0.5, size.z * -0.5, size.x, size.z)


## Four strips around the hole.
func _get_solid_boxes() -> Array[AABB]:
	if not _hole.has_area():
		return super()
	var outline := _get_outline()
	var strips: Array[Rect2] = [
		Rect2(outline.position.x, outline.position.y, outline.size.x, _hole.position.y - outline.position.y),
		Rect2(outline.position.x, _hole.end.y, outline.size.x, outline.end.y - _hole.end.y),
		Rect2(outline.position.x, _hole.position.y, _hole.position.x - outline.position.x, _hole.size.y),
		Rect2(_hole.end.x, _hole.position.y, outline.end.x - _hole.end.x, _hole.size.y),
	]
	var boxes: Array[AABB] = []
	for strip in strips:
		boxes.append(AABB(
			Vector3(strip.position.x, size.y * -0.5, strip.position.y), Vector3(strip.size.x, size.y, strip.size.y)))
	return boxes
