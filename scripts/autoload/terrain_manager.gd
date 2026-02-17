extends Node
## Map painting, terrain generation, and height map.
## Autoload name: TerrainManager

var water_cells: Array[Vector2i] = []
var water_set: Dictionary = {}
var terrain_height_map: Dictionary = {}

var _tile_map: TileMapLayer = null
var _elevation_layers: Array[TileMapLayer] = []
var _source_id: int = 0

func init(tile_map: TileMapLayer, elevation_layers: Array[TileMapLayer], source_id: int) -> void:
	_tile_map = tile_map
	_elevation_layers = elevation_layers
	_source_id = source_id

func _get_elevation_layer(level: int) -> TileMapLayer:
	if level >= 0 and level < _elevation_layers.size():
		return _elevation_layers[level]
	return _elevation_layers[0]

func is_water_cell(cell: Vector2i) -> bool:
	return water_set.has(cell)

func get_shore_key(cell: Vector2i) -> String:
	var nw := cell + Vector2i(-1, 0)
	var ne := cell + Vector2i(0, -1)
	var sw := cell + Vector2i(0, 1)
	var se := cell + Vector2i(1, 0)
	var nw_land := "1" if not is_water_cell(nw) else "0"
	var ne_land := "1" if not is_water_cell(ne) else "0"
	var sw_land := "1" if not is_water_cell(sw) else "0"
	var se_land := "1" if not is_water_cell(se) else "0"
	return nw_land + ne_land + sw_land + se_land

func paint_test_map() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	var land_cells: Dictionary = {}

	for gx in GameData.MAP_W:
		for gy in GameData.MAP_H:
			var cell := Vector2i(gx, gy)
			var in_rect := gx >= 5 and gx <= 74 and gy >= 5 and gy <= 74
			var is_land := false
			if in_rect:
				var corners := [Vector2(5, 5), Vector2(74, 5), Vector2(5, 74), Vector2(74, 74)]
				var in_corner := false
				for c in corners:
					if Vector2(gx, gy).distance_to(c) < 6.0:
						in_corner = true
						break
				is_land = not in_corner

			var river_base := 5.0 + (gx - 5.0) * 0.85
			var river_y := river_base + sin(gx * 0.25) * 3.0
			var is_river := is_land and gx >= 15 and gx <= 60 and absf(gy - river_y) < 2.0
			var lake_w := Vector2(15, 50)
			var is_lake_w := is_land and Vector2(gx, gy).distance_to(lake_w) < 6.0
			var pond_e := Vector2(60, 25)
			var is_pond := is_land and Vector2(gx, gy).distance_to(pond_e) < 3.5
			var valley_center := Vector2(40, 60)
			var is_valley := is_land and Vector2(gx, gy).distance_to(valley_center) < 5.0

			if is_river or is_lake_w or is_pond or is_valley:
				water_cells.append(cell)
				water_set[cell] = true
			elif is_land:
				land_cells[cell] = true
			else:
				water_cells.append(cell)
				water_set[cell] = true

	var farm_rect := Rect2i(50, 20, 14, 16)
	var quarry_rect := Rect2i(55, 55, 12, 12)
	var forest_rect := Rect2i(10, 10, 15, 15)

	for gx in GameData.MAP_W:
		for gy in GameData.MAP_H:
			var cell := Vector2i(gx, gy)
			var atlas_coord: Vector2i

			if water_set.has(cell):
				atlas_coord = GameData.WATER_OPEN
			elif land_cells.has(cell):
				var in_farm := farm_rect.has_point(Vector2i(gx, gy))
				var in_quarry := quarry_rect.has_point(Vector2i(gx, gy))
				var in_forest := forest_rect.has_point(Vector2i(gx, gy))
				var borders_water := false
				for nb in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]:
					if water_set.has(cell + nb):
						borders_water = true
						break

				if borders_water:
					atlas_coord = GameData.DIRT_ROCKY[rng.randi() % GameData.DIRT_ROCKY.size()]
				elif in_farm:
					atlas_coord = GameData.DIRT[rng.randi() % GameData.DIRT.size()]
				elif in_quarry:
					var r := rng.randf()
					if r < 0.4: atlas_coord = GameData.ROCK_GRAY[0]
					elif r < 0.7: atlas_coord = GameData.ROCK_BROWN[rng.randi() % GameData.ROCK_BROWN.size()]
					else: atlas_coord = GameData.DIRT_ROCKY[rng.randi() % GameData.DIRT_ROCKY.size()]
				elif in_forest:
					var r := rng.randf()
					if r < 0.25: atlas_coord = GameData.BUSH[rng.randi() % GameData.BUSH.size()]
					elif r < 0.35: atlas_coord = GameData.DIRT[rng.randi() % GameData.DIRT.size()]
					else: atlas_coord = GameData.GRASS[rng.randi() % GameData.GRASS.size()]
				else:
					var r := rng.randf()
					if r < 0.04: atlas_coord = GameData.BUSH[rng.randi() % GameData.BUSH.size()]
					elif r < 0.06: atlas_coord = GameData.ROCK_BROWN[rng.randi() % GameData.ROCK_BROWN.size()]
					else: atlas_coord = GameData.GRASS[rng.randi() % GameData.GRASS.size()]
			else:
				atlas_coord = GameData.WATER_OPEN
				water_cells.append(cell)
				water_set[cell] = true

			_tile_map.set_cell(cell, _source_id, atlas_coord)

	var shore_counts := {"open": 0, "shore": 0}
	for cell in water_cells:
		var key := get_shore_key(cell)
		if key == "0000":
			shore_counts["open"] += 1
			continue
		var shore_tile: Vector2i
		if GameData.SHORE_TILES.has(key):
			shore_tile = GameData.SHORE_TILES[key]
		else:
			var land_count := key.count("1")
			if land_count >= 3: shore_tile = Vector2i(10, 10)
			elif land_count == 2: shore_tile = Vector2i(6, 10)
			else: shore_tile = Vector2i(1, 10)
		_tile_map.set_cell(cell, _source_id, shore_tile)
		shore_counts["shore"] += 1

	print("  Map: %d land, %d water (%d shore)" % [land_cells.size(), water_cells.size(), shore_counts["shore"]])

func paint_hills() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 99

	var small_hills := [
		{"cx": 45, "cy": 30, "r": 2, "h": 1},
		{"cx": 50, "cy": 30, "r": 2, "h": 2},
		{"cx": 55, "cy": 30, "r": 3, "h": 3},
	]

	var elev_counts := [0, 0, 0, 0, 0]
	var height_map: Dictionary = {}

	for hill in small_hills:
		var cx: int = hill["cx"]
		var cy: int = hill["cy"]
		var base_r: int = hill["r"]
		var max_h: int = hill["h"]

		for gx in range(cx - base_r - 2, cx + base_r + 3):
			for gy in range(cy - base_r - 2, cy + base_r + 3):
				if gx < 0 or gy < 0 or gx >= GameData.MAP_W or gy >= GameData.MAP_H:
					continue
				var cell := Vector2i(gx, gy)
				if water_set.has(cell):
					continue
				var dist := Vector2(gx, gy).distance_to(Vector2(cx, cy))

				var cell_h := 0
				for level in range(max_h, 0, -1):
					var level_r: float = base_r - (level - 1) * 1.5
					if level_r < 1.5:
						level_r = 1.5
					if dist <= level_r:
						cell_h = level
						break

				if cell_h > 0:
					var existing: int = height_map.get(cell, 0)
					if cell_h > existing:
						height_map[cell] = cell_h

	# BIG MOUNTAIN at (40, 20)
	var mountain_cx := 40
	var mountain_cy := 20
	var mountain_max_h := 5
	var mountain_base_half := 7
	for gx in range(mountain_cx - mountain_base_half, mountain_cx + mountain_base_half + 1):
		for gy in range(mountain_cy - mountain_base_half, mountain_cy + mountain_base_half + 1):
			if gx < 0 or gy < 0 or gx >= GameData.MAP_W or gy >= GameData.MAP_H:
				continue
			var cell := Vector2i(gx, gy)
			if water_set.has(cell):
				continue
			var dx: int = mini(gx - (mountain_cx - mountain_base_half), (mountain_cx + mountain_base_half) - gx)
			var dy: int = mini(gy - (mountain_cy - mountain_base_half), (mountain_cy + mountain_base_half) - gy)
			var dist_from_edge: int = mini(dx, dy)
			var cell_h: int = clampi(dist_from_edge + 1, 1, mountain_max_h)
			var existing: int = height_map.get(cell, 0)
			if cell_h > existing:
				height_map[cell] = cell_h

	var mountain_debug := {}
	for cell_k in height_map:
		var c: Vector2i = cell_k as Vector2i
		var h: int = height_map[c]
		if not mountain_debug.has(h):
			mountain_debug[h] = 0
		mountain_debug[h] += 1
	print("  Mountain height_map: %s (total %d cells)" % [str(mountain_debug), height_map.size()])

	terrain_height_map = height_map

	# Paint elevation layers — dirt for intermediate levels, grass on top
	var height_keys: Array = height_map.keys()
	for key_v in height_keys:
		var cell: Vector2i = key_v as Vector2i
		var max_h: int = height_map[cell]

		# Intermediate cliff layers (dirt)
		for level in range(1, max_h):
			var layer := _get_elevation_layer(level)
			if layer:
				layer.set_cell(cell, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])
			elev_counts[level - 1] += 1

		# Top surface (grass)
		var top_layer := _get_elevation_layer(max_h)
		if top_layer:
			top_layer.set_cell(cell, _source_id, GameData.GRASS[rng.randi() % GameData.GRASS.size()])
		elev_counts[max_h - 1] += 1

		# Ground shadow base
		_tile_map.set_cell(cell, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])

	# Dirt transition ring
	for key_v2 in height_keys:
		var cell2: Vector2i = key_v2 as Vector2i
		for nb in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1),
				   Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]:
			var neighbor: Vector2i = cell2 + nb
			if neighbor.x < 0 or neighbor.y < 0 or neighbor.x >= GameData.MAP_W or neighbor.y >= GameData.MAP_H:
				continue
			if height_map.has(neighbor) or water_set.has(neighbor):
				continue
			_tile_map.set_cell(neighbor, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])

	print("  Mountains: Elev1=%d Elev2=%d Elev3=%d Elev4=%d Elev5=%d tiles (%d cells)" % [
		elev_counts[0], elev_counts[1], elev_counts[2], elev_counts[3], elev_counts[4], height_map.size()])

func paint_terrain_features() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var feature_count := 0

	for px in range(38, 50):
		var path_y := 28 + rng.randi_range(-1, 1)
		for py in range(path_y, path_y + 2):
			var cell := Vector2i(px, py)
			if not water_set.has(cell):
				_tile_map.set_cell(cell, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])
				feature_count += 1

	for py in range(33, 48):
		var path_x := 35 + rng.randi_range(-1, 0)
		for px in range(path_x, path_x + 2):
			var cell := Vector2i(px, py)
			if not water_set.has(cell):
				_tile_map.set_cell(cell, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])
				feature_count += 1

	for step in range(0, 20):
		var px := 35 - step + rng.randi_range(-1, 0)
		var py := 30 - step + rng.randi_range(-1, 0)
		for dx in 2:
			var cell := Vector2i(px + dx, py)
			if cell.x >= 0 and cell.y >= 0 and not water_set.has(cell):
				_tile_map.set_cell(cell, _source_id, GameData.DIRT[rng.randi() % GameData.DIRT.size()])
				feature_count += 1

	print("  Terrain features: %d path tiles" % feature_count)

func load_map(data: Dictionary) -> void:
	## Load a map from editor-saved JSON data.
	# Clear existing state
	water_cells.clear()
	water_set.clear()
	terrain_height_map.clear()
	_tile_map.clear()
	for layer in _elevation_layers:
		layer.clear()

	# Ground tiles
	var ground: Dictionary = data.get("ground_tiles", {})
	for key in ground:
		var parts := (key as String).split(",")
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		var atlas_arr: Array = ground[key]
		var atlas := Vector2i(int(atlas_arr[0]), int(atlas_arr[1]))
		_tile_map.set_cell(cell, _source_id, atlas)

	# Elevation tiles
	var elev_data: Dictionary = data.get("elevation_tiles", {})
	for level_str in elev_data:
		var level := int(level_str)
		var layer := _get_elevation_layer(level)
		var tiles: Dictionary = elev_data[level_str]
		for key in tiles:
			var parts := (key as String).split(",")
			var cell := Vector2i(int(parts[0]), int(parts[1]))
			var atlas_arr: Array = tiles[key]
			var atlas := Vector2i(int(atlas_arr[0]), int(atlas_arr[1]))
			layer.set_cell(cell, _source_id, atlas)

	# Height map
	var hmap: Dictionary = data.get("height_map", {})
	for key in hmap:
		var parts := (key as String).split(",")
		var cell := Vector2i(int(parts[0]), int(parts[1]))
		terrain_height_map[cell] = int(hmap[key])

	# Water cells
	var water_arr: Array = data.get("water_cells", [])
	for entry in water_arr:
		var cell := Vector2i(int(entry[0]), int(entry[1]))
		water_cells.append(cell)
		water_set[cell] = true

	print("Map loaded: %d ground, %d height cells, %d water" % [
		ground.size(), terrain_height_map.size(), water_arr.size()])
