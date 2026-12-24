@tool
class_name Gate
extends SolidBlock
## A block that disappears while it is open.

var _is_open := false


func set_open(value: bool) -> void:
	_is_open = value
	# May be called from a physics callback, where shapes cannot change.
	_rebuild.call_deferred()


func _get_solid_rects() -> Array[Rect2]:
	if _is_open:
		return []
	return super()
