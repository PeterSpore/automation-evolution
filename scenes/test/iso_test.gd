extends Node2D
## Isometric test scene — thin orchestrator.
## Sets up tileset & layers, delegates to autoload systems.
##
## KEY ISOMETRIC SETTINGS (VERIFIED WORKING):
##   tile_size = Vector2i(32, 16)         -- diamond FOOTPRINT (not image size!)
##   texture_region_size = Vector2i(32, 32) -- actual tile image size
##   texture_origin.y = +8                -- aligns diamond with grid cell
##   tile_data.y_sort_origin = 8          -- tile sorts at diamond bottom edge
##   y_sort_enabled = true                -- depth ordering
##   rendering_quadrant_size = 1          -- fixes overlap within quadrants

var tile_map: TileMapLayer = null
var sorted_world: Node2D = null
var elevation_layers: Array[TileMapLayer] = []
var tileset_texture: Texture2D = null
var tile_source_id: int = 0

func _ready() -> void:
	# -- TileSet --
	var tileset := TileSet.new()
	tileset.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tileset.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tileset.tile_offset_axis = TileSet.TILE_OFFSET_AXIS_VERTICAL
	tileset.tile_size = Vector2i(32, 16)

	tileset_texture = load("res://assets/tiles/iso_tileset.png") as Texture2D
	if tileset_texture == null:
		push_error("Could not load iso_tileset.png!")
		return

	var atlas := TileSetAtlasSource.new()
	atlas.texture = tileset_texture
	atlas.texture_region_size = Vector2i(32, 32)

	for y in 11:
		var max_col := 9 if y >= 7 and y <= 9 else 11
		for x in max_col:
			var coords := Vector2i(x, y)
			atlas.create_tile(coords)
			var tile_data := atlas.get_tile_data(coords, 0)
			tile_data.texture_origin = Vector2i(0, 8)
			tile_data.y_sort_origin = 8

	tile_source_id = tileset.add_source(atlas)

	# -- Ground layer (non-sorted, z_index=-1) --
	tile_map = TileMapLayer.new()
	tile_map.name = "GroundLayer"
	tile_map.tile_set = tileset
	tile_map.y_sort_enabled = false
	tile_map.rendering_quadrant_size = 1
	tile_map.z_index = -1
	add_child(tile_map)

	# -- Init terrain & paint --
	TerrainManager.init(tile_map, elevation_layers, tile_source_id)
	TerrainManager.paint_test_map()

	# -- Water sparkles --
	WaterSystem.create_sparkles(tile_map, self)

	# -- SortedWorld: y-sort parent for ALL elevation layers --
	sorted_world = Node2D.new()
	sorted_world.name = "SortedWorld"
	sorted_world.y_sort_enabled = true
	add_child(sorted_world)

	# -- Elevation layers (0-5) --
	for level in range(0, 6):
		var layer := TileMapLayer.new()
		layer.name = "Elevation%d" % level
		layer.tile_set = tileset
		layer.y_sort_enabled = true
		layer.rendering_quadrant_size = 1
		if level > 0:
			layer.position.y = -8 * level
		layer.y_sort_origin = 8 * level
		sorted_world.add_child(layer)
		elevation_layers.append(layer)

	# Re-init terrain with elevation layers now available
	TerrainManager.init(tile_map, elevation_layers, tile_source_id)
	TerrainManager.init_split_textures(tileset_texture)
	TerrainManager.paint_hills()
	TerrainManager.paint_terrain_features()

	# -- Lighting, buildings, player --
	LightingSystem.create_gradient()
	BuildingPlacer.init(tile_map, elevation_layers)
	BuildingPlacer.load_torch_frames()
	BuildingPlacer.load_bonfire_frames()
	BuildingPlacer.place_buildings()

	PlayerController.init(elevation_layers, tile_map)
	PlayerController.create_player()

	# -- Day/Night CanvasModulate --
	DayNight.canvas_modulate = CanvasModulate.new()
	DayNight.canvas_modulate.name = "DayNightTint"
	DayNight.canvas_modulate.color = DayNight.get_color(DayNight.day_time)
	add_child(DayNight.canvas_modulate)

	# -- Camera --
	var camera := Camera2D.new()
	camera.name = "Camera"
	camera.zoom = Vector2(2.0, 2.0)
	add_child(camera)

	# -- Debug --
	DebugManager.init(elevation_layers)
	DebugManager.create_perf_overlay(self)
	DebugManager.create_debug_sort_overlay(self)

	# Verify elevation layer setup
	print("  Elevation layer verification:")
	for i in elevation_layers.size():
		var el: TileMapLayer = elevation_layers[i]
		var tile_count := 0
		for cx in range(30, 50):
			for cy in range(12, 28):
				if el.get_cell_tile_data(Vector2i(cx, cy)) != null:
					tile_count += 1
		print("    %s: pos.y=%.0f  y_sort_origin=%d  mountain_tiles=%d" % [
			el.name, el.position.y, el.y_sort_origin, tile_count])

	print("Isometric test scene loaded!")
	print("  Water: %d tiles, %d sparkle overlays" % [TerrainManager.water_cells.size(), WaterSystem.water_sparkle_sprites.size()])
	print("  E0 sort pin: +12  E1+ sort pin: +32+8*level")
	print("  Node count: %d" % get_tree().get_node_count())
	print("  Controls: WASD=move, scroll=zoom, T=fast, F3=perf, F4=sort debug, F5=sort test, F6=split vis, F7=split tint")
	print("  Teleport: 1=spawn, 2=h1, 3=h2, 4=h3, 5=h4, 6=h5")
	call_deferred("_deferred_sort_validation")

func _deferred_sort_validation() -> void:
	DebugManager.run_sort_validation()

func _physics_process(delta: float) -> void:
	PlayerController.physics_tick(delta)
	var camera := get_node_or_null("Camera") as Camera2D
	PlayerController.update_camera(delta, camera)

func _process(delta: float) -> void:
	DayNight.tick(delta)
	LightingSystem.tick(delta)
	BuildingPlacer.tick(delta)
	WaterSystem.tick(delta)
	DebugManager.tick(delta)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.keycode == KEY_T:
			if ke.pressed: DayNight.day_speed = 60.0
			else: DayNight.day_speed = 1.0
		if ke.keycode == KEY_F3 and ke.pressed and not ke.echo:
			if DebugManager.perf_label:
				DebugManager.perf_label.visible = not DebugManager.perf_label.visible
		if ke.keycode == KEY_F4 and ke.pressed and not ke.echo:
			if DebugManager.debug_draw_node:
				DebugManager.debug_draw_node.visible = not DebugManager.debug_draw_node.visible
				print("Debug sort overlay: %s" % ("ON" if DebugManager.debug_draw_node.visible else "OFF"))
		if ke.keycode == KEY_F5 and ke.pressed and not ke.echo:
			DebugManager.run_sort_validation()
		if ke.keycode == KEY_F6 and ke.pressed and not ke.echo:
			TerrainManager.toggle_split_debug()
		if ke.keycode == KEY_F7 and ke.pressed and not ke.echo:
			TerrainManager.toggle_split_tint()
		# Teleport hotkeys (1-6)
		if ke.pressed and not ke.echo and PlayerController.TELEPORT_POSITIONS.has(ke.keycode):
			var tp: Dictionary = PlayerController.TELEPORT_POSITIONS[ke.keycode]
			var cell: Vector2i = tp["cell"]
			var tname: String = tp["name"]
			PlayerController.teleport_to_cell(cell)
			print("Teleported to: %s (cell %s, elev %d)" % [tname, str(cell), PlayerController.player_current_elev])

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var camera := get_node_or_null("Camera") as Camera2D
		if camera and mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				camera.zoom *= 1.1
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				camera.zoom *= 0.9
			camera.zoom = camera.zoom.clamp(Vector2(0.5, 0.5), Vector2(5.0, 5.0))
