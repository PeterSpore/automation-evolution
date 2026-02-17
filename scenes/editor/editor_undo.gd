class_name EditorUndo
## Undo/redo stack with stroke grouping for drag operations.

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []
var _current_stroke: Array[Dictionary] = []
var _in_stroke: bool = false
const MAX_UNDO := 200

func begin_stroke() -> void:
	_current_stroke.clear()
	_in_stroke = true

func end_stroke() -> void:
	_in_stroke = false
	if _current_stroke.size() > 0:
		_push_undo({"type": "compound", "actions": _current_stroke.duplicate()})
		_current_stroke.clear()

func record_tile(cell: Vector2i, layer: int,
				 old_source: int, old_coord: Vector2i,
				 new_source: int, new_coord: Vector2i) -> void:
	var action := {
		"type": "tile",
		"cell": cell,
		"layer": layer,
		"old_source": old_source,
		"old_coord": old_coord,
		"new_source": new_source,
		"new_coord": new_coord,
	}
	if _in_stroke:
		_current_stroke.append(action)
	else:
		_push_undo(action)

func record_height(cell: Vector2i, old_h: int, new_h: int) -> void:
	var action := {
		"type": "height",
		"cell": cell,
		"old_h": old_h,
		"new_h": new_h,
	}
	if _in_stroke:
		_current_stroke.append(action)
	else:
		_push_undo(action)

func _push_undo(action: Dictionary) -> void:
	_undo_stack.append(action)
	if _undo_stack.size() > MAX_UNDO:
		_undo_stack.remove_at(0)
	_redo_stack.clear()

func can_undo() -> bool:
	return _undo_stack.size() > 0

func can_redo() -> bool:
	return _redo_stack.size() > 0

func undo() -> Dictionary:
	if _undo_stack.is_empty():
		return {}
	var action := _undo_stack.pop_back()
	_redo_stack.append(action)
	return action

func redo() -> Dictionary:
	if _redo_stack.is_empty():
		return {}
	var action := _redo_stack.pop_back()
	_undo_stack.append(action)
	return action

func get_undo_count() -> int:
	return _undo_stack.size()

func get_redo_count() -> int:
	return _redo_stack.size()
