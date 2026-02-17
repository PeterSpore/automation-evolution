class_name EditorSaveLoad
## JSON serialization/deserialization for map data.

const FORMAT_VERSION := 1

static func export_map(tile_map: TileMapLayer,
					   elevation_layers: Array[TileMapLayer],
					   source_id: int) -> Dictionary:
	var data := {
		"format_version": FORMAT_VERSION,
		"map_w": GameData.MAP_W,
		"map_h": GameData.MAP_H,
		"height_map": {},
		"water_cells": [],
		"ground_tiles": {},
		"elevation_tiles": {},
	}

	# Height map
	for cell in TerrainManager.terrain_height_map:
		var c: Vector2i = cell
		var key := "%d,%d" % [c.x, c.y]
		data["height_map"][key] = TerrainManager.terrain_height_map[cell]

	# Water cells
	for cell in TerrainManager.water_set:
		var c: Vector2i = cell
		data["water_cells"].append([c.x, c.y])

	# Ground layer tiles
	var ground_used := tile_map.get_used_cells()
	for cell in ground_used:
		var src := tile_map.get_cell_source_id(cell)
		if src != -1:
			var atlas := tile_map.get_cell_atlas_coords(cell)
			var key := "%d,%d" % [cell.x, cell.y]
			data["ground_tiles"][key] = [atlas.x, atlas.y]

	# Elevation layer tiles
	for level in range(0, elevation_layers.size()):
		var level_data := {}
		var layer := elevation_layers[level]
		var used := layer.get_used_cells()
		for cell in used:
			var atlas := layer.get_cell_atlas_coords(cell)
			var key := "%d,%d" % [cell.x, cell.y]
			level_data[key] = [atlas.x, atlas.y]
		data["elevation_tiles"][str(level)] = level_data

	return data

static func save_to_file(path: String, data: Dictionary) -> Error:
	var json_str := JSON.stringify(data, "  ")
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("EditorSaveLoad: Cannot open for writing: %s" % path)
		return FileAccess.get_open_error()
	file.store_string(json_str)
	file.close()
	print("Map saved to: %s (%d bytes)" % [path, json_str.length()])
	return OK

static func load_from_file(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("EditorSaveLoad: Cannot open for reading: %s" % path)
		return {}
	var json_str := file.get_as_text()
	file.close()
	var json := JSON.new()
	var err := json.parse(json_str)
	if err != OK:
		push_error("EditorSaveLoad: JSON parse error at line %d: %s" % [
			json.get_error_line(), json.get_error_message()])
		return {}
	if not (json.data is Dictionary):
		push_error("EditorSaveLoad: JSON root is not a Dictionary")
		return {}
	print("Map loaded from: %s" % path)
	return json.data as Dictionary

static func apply_to_layers(data: Dictionary, tile_map: TileMapLayer,
							elevation_layers: Array[TileMapLayer],
							source_id: int) -> void:
	## Apply loaded map data to tile layers and TerrainManager state.
	# Clear everything
	tile_map.clear()
	for layer in elevation_layers:
		layer.clear()
	TerrainManager.water_cells.clear()
	TerrainManager.water_set.clear()
	TerrainManager.terrain_height_map.clear()

	# Ground tiles
	var ground: Dictionary = data.get("ground_tiles", {})
	for key in ground:
		var parts := (key as String).split(",")
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var atlas_arr: Array = ground[key]
		var atlas := Vector2i(int(atlas_arr[0]), int(atlas_arr[1]))
		tile_map.set_cell(cell, source_id, atlas)

	# Elevation tiles
	var elev_data: Dictionary = data.get("elevation_tiles", {})
	for level_str in elev_data:
		var level := int(level_str)
		if level < 0 or level >= elevation_layers.size():
			continue
		var layer := elevation_layers[level]
		var tiles: Dictionary = elev_data[level_str]
		for key in tiles:
			var parts := (key as String).split(",")
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			var atlas_arr: Array = tiles[key]
			var atlas := Vector2i(int(atlas_arr[0]), int(atlas_arr[1]))
			layer.set_cell(cell, source_id, atlas)

	# Height map
	var hmap: Dictionary = data.get("height_map", {})
	for key in hmap:
		var parts := (key as String).split(",")
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		TerrainManager.terrain_height_map[cell] = int(hmap[key])

	# Water cells
	var water_arr: Array = data.get("water_cells", [])
	for entry in water_arr:
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		TerrainManager.water_cells.append(cell)
		TerrainManager.water_set[cell] = true

	print("  Applied: %d ground, %d height, %d water cells" % [
		ground.size(), hmap.size(), water_arr.size()])
