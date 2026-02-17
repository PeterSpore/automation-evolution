class_name EditorTools
## Tool state machine: paint, erase, height raise/lower, eyedropper.

enum Tool { PAINT, ERASE, HEIGHT_RAISE, HEIGHT_LOWER, EYEDROPPER }

var current_tool: Tool = Tool.PAINT
var active_layer: int = 0 # 0-5 for elevation, -1 for ground

func get_tool_name() -> String:
	match current_tool:
		Tool.PAINT: return "Paint"
		Tool.ERASE: return "Erase"
		Tool.HEIGHT_RAISE: return "Height+"
		Tool.HEIGHT_LOWER: return "Height-"
		Tool.EYEDROPPER: return "Pick"
	return "?"

func get_layer_name() -> String:
	if active_layer == -1:
		return "Ground"
	return "E%d" % active_layer

func apply_paint(cell: Vector2i, atlas_coord: Vector2i,
				 tile_map: TileMapLayer,
				 elevation_layers: Array[TileMapLayer],
				 source_id: int, undo: EditorUndo) -> void:
	var layer := _get_target_layer(tile_map, elevation_layers)
	if layer == null:
		return

	# Record old state for undo
	var old_source := layer.get_cell_source_id(cell)
	var old_coord := layer.get_cell_atlas_coords(cell)
	# Skip if already same tile
	if old_source == source_id and old_coord == atlas_coord:
		return
	undo.record_tile(cell, active_layer, old_source, old_coord, source_id, atlas_coord)
	layer.set_cell(cell, source_id, atlas_coord)

func apply_erase(cell: Vector2i,
				 tile_map: TileMapLayer,
				 elevation_layers: Array[TileMapLayer],
				 source_id: int, undo: EditorUndo) -> void:
	var layer := _get_target_layer(tile_map, elevation_layers)
	if layer == null:
		return

	var old_source := layer.get_cell_source_id(cell)
	var old_coord := layer.get_cell_atlas_coords(cell)
	if old_source == -1:
		return # nothing to erase
	undo.record_tile(cell, active_layer, old_source, old_coord, -1, Vector2i(-1, -1))
	layer.erase_cell(cell)

func apply_height_change(cell: Vector2i, direction: int,
						 tile_map: TileMapLayer,
						 elevation_layers: Array[TileMapLayer],
						 source_id: int, undo: EditorUndo) -> void:
	var old_h: int = TerrainManager.terrain_height_map.get(cell, 0)
	var new_h: int = clampi(old_h + direction, 0, 5)
	if new_h == old_h:
		return

	# Record all layer states at this cell for undo
	_record_column_for_undo(cell, tile_map, elevation_layers, source_id, undo)

	# Record height change
	undo.record_height(cell, old_h, new_h)

	# Update height map
	if new_h == 0:
		TerrainManager.terrain_height_map.erase(cell)
	else:
		TerrainManager.terrain_height_map[cell] = new_h

	# Repaint the column
	_repaint_column(cell, new_h, tile_map, elevation_layers, source_id)

func apply_eyedropper(cell: Vector2i,
					  tile_map: TileMapLayer,
					  elevation_layers: Array[TileMapLayer]) -> Vector2i:
	## Returns atlas coord at the hovered cell on the active layer, or (-1,-1).
	var layer := _get_target_layer(tile_map, elevation_layers)
	if layer == null:
		return Vector2i(-1, -1)
	var src := layer.get_cell_source_id(cell)
	if src == -1:
		return Vector2i(-1, -1)
	return layer.get_cell_atlas_coords(cell)

func _get_target_layer(tile_map: TileMapLayer,
					   elevation_layers: Array[TileMapLayer]) -> TileMapLayer:
	if active_layer == -1:
		return tile_map
	if active_layer >= 0 and active_layer < elevation_layers.size():
		return elevation_layers[active_layer]
	return null

func _record_column_for_undo(cell: Vector2i, tile_map: TileMapLayer,
							 elevation_layers: Array[TileMapLayer],
							 source_id: int, undo: EditorUndo) -> void:
	# Record ground layer
	var g_src := tile_map.get_cell_source_id(cell)
	var g_coord := tile_map.get_cell_atlas_coords(cell)
	if g_src != -1:
		undo.record_tile(cell, -1, g_src, g_coord, -1, Vector2i(-1, -1))

	# Record all elevation layers
	for level in range(0, elevation_layers.size()):
		var layer := elevation_layers[level]
		var src := layer.get_cell_source_id(cell)
		var coord := layer.get_cell_atlas_coords(cell)
		if src != -1:
			undo.record_tile(cell, level, src, coord, -1, Vector2i(-1, -1))

func _repaint_column(cell: Vector2i, new_h: int,
					 tile_map: TileMapLayer,
					 elevation_layers: Array[TileMapLayer],
					 source_id: int) -> void:
	# Clear all elevation layers at this cell
	for level in range(0, elevation_layers.size()):
		elevation_layers[level].erase_cell(cell)

	if new_h <= 0:
		# No elevation — paint grass on ground
		tile_map.set_cell(cell, source_id, GameData.GRASS[randi() % GameData.GRASS.size()])
		return

	# Intermediate cliff layers (dirt)
	for level in range(1, new_h):
		elevation_layers[level].set_cell(cell, source_id,
			GameData.DIRT[randi() % GameData.DIRT.size()])

	# Top surface (grass)
	elevation_layers[new_h].set_cell(cell, source_id,
		GameData.GRASS[randi() % GameData.GRASS.size()])

	# Ground shadow base (dirt)
	tile_map.set_cell(cell, source_id,
		GameData.DIRT[randi() % GameData.DIRT.size()])
