extends Node2D
## Isometric map editor — main orchestrator.
## Separate scene from the game. Produces game-compatible maps via JSON save/load.

var tile_map: TileMapLayer = null
var sorted_world: Node2D = null
var elevation_layers: Array[TileMapLayer] = []
var tileset_texture: Texture2D = null
var tile_source_id: int = 0

var _camera: Camera2D = null
var _cursor: Node2D = null
var _palette: PanelContainer = null
var _status_label: Label = null
var _tools: EditorTools = null
var _undo: EditorUndo = null

var _painting: bool = false
var _last_painted_cell: Vector2i = Vector2i(-999, -999)
var _panning: bool = false

var _tool_buttons: Array[Button] = []
var _layer_buttons: Array[Button] = []
var _tool_button_group: ButtonGroup = null
var _layer_button_group: ButtonGroup = null

func _ready() -> void:
	# Set landscape window for desktop editor
	DisplayServer.window_set_size(Vector2i(1280, 720))

	_tools = EditorTools.new()
	_undo = EditorUndo.new()

	# -- TileSet (identical to iso_test.gd) --
	var tileset := TileSet.new()
	tileset.tile_shape = TileSet.TILE_SHAPE_ISOMETRIC
	tileset.tile_layout = TileSet.TILE_LAYOUT_DIAMOND_DOWN
	tileset.tile_offset_axis = TileSet.TILE_OFFSET_AXIS_VERTICAL
	tileset.tile_size = Vector2i(32, 16)

	tileset_texture = load("res://assets/tiles/iso_tileset.png") as Texture2D
	if tileset_texture == null:
		push_error("MapEditor: Could not load iso_tileset.png!")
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

	# -- Ground layer --
	tile_map = TileMapLayer.new()
	tile_map.name = "GroundLayer"
	tile_map.tile_set = tileset
	tile_map.y_sort_enabled = false
	tile_map.rendering_quadrant_size = 1
	tile_map.z_index = -1
	add_child(tile_map)

	# -- SortedWorld --
	sorted_world = Node2D.new()
	sorted_world.name = "SortedWorld"
	sorted_world.y_sort_enabled = true
	add_child(sorted_world)

	# -- Elevation layers (0-5, identical to iso_test.gd) --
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

	# Init TerrainManager with our layers
	TerrainManager.init(tile_map, elevation_layers, tile_source_id)

	# -- Fill ground with grass (blank canvas) --
	for gx in GameData.MAP_W:
		for gy in GameData.MAP_H:
			tile_map.set_cell(Vector2i(gx, gy), tile_source_id,
				GameData.GRASS[randi() % GameData.GRASS.size()])

	# -- Cursor overlay --
	var cursor_script := load("res://scenes/editor/editor_cursor.gd")
	_cursor = Node2D.new()
	_cursor.name = "CursorOverlay"
	_cursor.z_index = 100
	_cursor.set_script(cursor_script)
	_cursor.tile_map_ref = tile_map
	add_child(_cursor)

	# -- Camera --
	_camera = Camera2D.new()
	_camera.name = "Camera2D"
	_camera.zoom = Vector2(2.0, 2.0)
	var center_cell := Vector2i(GameData.MAP_W / 2, GameData.MAP_H / 2)
	_camera.position = tile_map.map_to_local(center_cell)
	add_child(_camera)

	# -- UI Layer --
	_build_ui()

	# -- Initial layer selection --
	_set_active_layer(0)

	print("Map Editor loaded! %dx%d grid" % [GameData.MAP_W, GameData.MAP_H])
	print("  Controls: P=paint, E=erase, H=height+, Shift+H=height-, I=pick")
	print("  Layers: G=ground, 0-5=elevation")
	print("  Ctrl+Z=undo, Ctrl+Y=redo, Ctrl+S=save, Ctrl+O=load")
	print("  Middle-drag=pan, Scroll=zoom, F=center, Tab=grid")

# ── UI Construction ──────────────────────────────────────────────────

func _build_ui() -> void:
	var ui_layer := CanvasLayer.new()
	ui_layer.name = "UILayer"
	ui_layer.layer = 10
	add_child(ui_layer)

	# -- Top bar --
	var top_bar := HBoxContainer.new()
	top_bar.name = "TopBar"
	top_bar.position = Vector2(160, 4)
	top_bar.add_theme_constant_override("separation", 4)
	ui_layer.add_child(top_bar)

	# Tool buttons
	_tool_button_group = ButtonGroup.new()
	var tool_defs := [
		["Paint", EditorTools.Tool.PAINT],
		["Erase", EditorTools.Tool.ERASE],
		["H+", EditorTools.Tool.HEIGHT_RAISE],
		["H-", EditorTools.Tool.HEIGHT_LOWER],
		["Pick", EditorTools.Tool.EYEDROPPER],
	]
	for def in tool_defs:
		var btn := Button.new()
		btn.text = def[0]
		btn.toggle_mode = true
		btn.button_group = _tool_button_group
		btn.custom_minimum_size = Vector2(50, 30)
		btn.pressed.connect(_on_tool_button.bind(def[1]))
		top_bar.add_child(btn)
		_tool_buttons.append(btn)
	_tool_buttons[0].button_pressed = true

	# Separator
	var sep1 := VSeparator.new()
	sep1.custom_minimum_size = Vector2(16, 0)
	top_bar.add_child(sep1)

	# Layer label
	var lbl := Label.new()
	lbl.text = "Layer:"
	lbl.add_theme_font_size_override("font_size", 14)
	top_bar.add_child(lbl)

	# Layer buttons
	_layer_button_group = ButtonGroup.new()
	var layer_names := ["G", "E0", "E1", "E2", "E3", "E4", "E5"]
	for i in layer_names.size():
		var btn := Button.new()
		btn.text = layer_names[i]
		btn.toggle_mode = true
		btn.button_group = _layer_button_group
		btn.custom_minimum_size = Vector2(36, 30)
		var layer_idx: int = i - 1 # -1=ground, 0-5=elevation
		btn.pressed.connect(_on_layer_button.bind(layer_idx))
		top_bar.add_child(btn)
		_layer_buttons.append(btn)
	_layer_buttons[1].button_pressed = true # E0 selected by default

	# Separator
	var sep2 := VSeparator.new()
	sep2.custom_minimum_size = Vector2(16, 0)
	top_bar.add_child(sep2)

	# Undo/Redo buttons
	var btn_undo := Button.new()
	btn_undo.text = "Undo"
	btn_undo.custom_minimum_size = Vector2(50, 30)
	btn_undo.pressed.connect(_apply_undo)
	top_bar.add_child(btn_undo)

	var btn_redo := Button.new()
	btn_redo.text = "Redo"
	btn_redo.custom_minimum_size = Vector2(50, 30)
	btn_redo.pressed.connect(_apply_redo)
	top_bar.add_child(btn_redo)

	# Separator
	var sep3 := VSeparator.new()
	sep3.custom_minimum_size = Vector2(16, 0)
	top_bar.add_child(sep3)

	# Save/Load buttons
	var btn_save := Button.new()
	btn_save.text = "Save"
	btn_save.custom_minimum_size = Vector2(50, 30)
	btn_save.pressed.connect(_on_save_pressed)
	top_bar.add_child(btn_save)

	var btn_load := Button.new()
	btn_load.text = "Load"
	btn_load.custom_minimum_size = Vector2(50, 30)
	btn_load.pressed.connect(_on_load_pressed)
	top_bar.add_child(btn_load)

	# -- Palette panel (left side) --
	var palette_script := load("res://scenes/editor/editor_palette.gd")
	_palette = PanelContainer.new()
	_palette.name = "PalettePanel"
	_palette.set_script(palette_script)
	_palette.position = Vector2(2, 40)
	_palette.size = Vector2(150, 670)
	_palette.setup(tileset_texture)
	ui_layer.add_child(_palette)

	# -- Status bar (bottom) --
	_status_label = Label.new()
	_status_label.name = "StatusBar"
	_status_label.position = Vector2(160, 694)
	_status_label.add_theme_font_size_override("font_size", 14)
	_status_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	_status_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	_status_label.add_theme_constant_override("shadow_offset_x", 1)
	_status_label.add_theme_constant_override("shadow_offset_y", 1)
	_status_label.text = "Ready"
	ui_layer.add_child(_status_label)

func _on_tool_button(tool_id: int) -> void:
	_tools.current_tool = tool_id as EditorTools.Tool
	_cursor.active_tool = tool_id

func _on_layer_button(layer_idx: int) -> void:
	_set_active_layer(layer_idx)

func _set_active_layer(layer_idx: int) -> void:
	_tools.active_layer = layer_idx
	# Visual feedback: dim non-active layers
	tile_map.modulate.a = 1.0 if layer_idx == -1 else 0.4
	for i in elevation_layers.size():
		elevation_layers[i].modulate.a = 1.0 if i == layer_idx else 0.4
	# When ground or height tool, show all at full alpha
	if _tools.current_tool == EditorTools.Tool.HEIGHT_RAISE or \
	   _tools.current_tool == EditorTools.Tool.HEIGHT_LOWER:
		tile_map.modulate.a = 0.6
		for layer in elevation_layers:
			layer.modulate.a = 1.0

# ── Input Handling ────────────────────────────────────────────────────

func _unhandled_input(event: InputEvent) -> void:
	# Camera controls
	_handle_camera_input(event)

	# Keyboard shortcuts
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			_handle_key(ke)
		return

	# Mouse painting/erasing
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_painting = true
				_last_painted_cell = Vector2i(-999, -999)
				_undo.begin_stroke()
				_apply_tool_at_mouse()
			else:
				_painting = false
				_undo.end_stroke()

	elif event is InputEventMouseMotion and _painting:
		_apply_tool_at_mouse()

func _handle_key(ke: InputEventKey) -> void:
	# Tool shortcuts
	if ke.keycode == KEY_P:
		_select_tool(EditorTools.Tool.PAINT)
	elif ke.keycode == KEY_E and not ke.ctrl_pressed:
		_select_tool(EditorTools.Tool.ERASE)
	elif ke.keycode == KEY_H:
		if ke.shift_pressed:
			_select_tool(EditorTools.Tool.HEIGHT_LOWER)
		else:
			_select_tool(EditorTools.Tool.HEIGHT_RAISE)
	elif ke.keycode == KEY_I:
		_select_tool(EditorTools.Tool.EYEDROPPER)

	# Layer shortcuts
	elif ke.keycode == KEY_G:
		_select_layer(-1)
	elif ke.keycode >= KEY_0 and ke.keycode <= KEY_5:
		_select_layer(ke.keycode - KEY_0)

	# Undo/Redo
	elif ke.keycode == KEY_Z and ke.ctrl_pressed:
		if ke.shift_pressed:
			_apply_redo()
		else:
			_apply_undo()
	elif ke.keycode == KEY_Y and ke.ctrl_pressed:
		_apply_redo()

	# Save/Load
	elif ke.keycode == KEY_S and ke.ctrl_pressed:
		_on_save_pressed()
	elif ke.keycode == KEY_O and ke.ctrl_pressed:
		_on_load_pressed()

	# Camera center
	elif ke.keycode == KEY_F or ke.keycode == KEY_HOME:
		var center_cell := Vector2i(GameData.MAP_W / 2, GameData.MAP_H / 2)
		_camera.position = tile_map.map_to_local(center_cell)

	# Grid toggle
	elif ke.keycode == KEY_TAB:
		_cursor.show_grid = not _cursor.show_grid
		_cursor.queue_redraw()
		print("Grid: %s" % ("ON" if _cursor.show_grid else "OFF"))

func _select_tool(tool: EditorTools.Tool) -> void:
	_tools.current_tool = tool
	_cursor.active_tool = tool as int
	# Update button group
	var idx: int = tool as int
	if idx >= 0 and idx < _tool_buttons.size():
		_tool_buttons[idx].button_pressed = true
	# Refresh layer alpha for height tools
	_set_active_layer(_tools.active_layer)

func _select_layer(layer_idx: int) -> void:
	_set_active_layer(layer_idx)
	var btn_idx := layer_idx + 1 # -1→0(G), 0→1(E0), etc.
	if btn_idx >= 0 and btn_idx < _layer_buttons.size():
		_layer_buttons[btn_idx].button_pressed = true

func _handle_camera_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_camera.zoom *= 1.15
				_camera.zoom = _camera.zoom.clamp(Vector2(0.5, 0.5), Vector2(6.0, 6.0))
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_camera.zoom *= 0.87
				_camera.zoom = _camera.zoom.clamp(Vector2(0.5, 0.5), Vector2(6.0, 6.0))
	elif event is InputEventMouseMotion and _panning:
		var motion := event as InputEventMouseMotion
		_camera.position -= motion.relative / _camera.zoom

# ── Tool Application ─────────────────────────────────────────────────

func _apply_tool_at_mouse() -> void:
	var cell := _screen_to_cell()
	if cell.x < 0 or cell.y < 0 or cell.x >= GameData.MAP_W or cell.y >= GameData.MAP_H:
		return
	if cell == _last_painted_cell:
		return
	_last_painted_cell = cell

	match _tools.current_tool:
		EditorTools.Tool.PAINT:
			var coord := _palette.get_paint_coord()
			_tools.apply_paint(cell, coord, tile_map, elevation_layers, tile_source_id, _undo)
			# Water auto-shore
			if _is_water_coord(coord):
				_after_water_paint(cell)
		EditorTools.Tool.ERASE:
			# Check if erasing a water cell
			var was_water := TerrainManager.water_set.has(cell)
			_tools.apply_erase(cell, tile_map, elevation_layers, tile_source_id, _undo)
			if was_water:
				_after_water_erase(cell)
		EditorTools.Tool.HEIGHT_RAISE:
			_tools.apply_height_change(cell, 1, tile_map, elevation_layers, tile_source_id, _undo)
		EditorTools.Tool.HEIGHT_LOWER:
			_tools.apply_height_change(cell, -1, tile_map, elevation_layers, tile_source_id, _undo)
		EditorTools.Tool.EYEDROPPER:
			var coord := _tools.apply_eyedropper(cell, tile_map, elevation_layers)
			if coord != Vector2i(-1, -1):
				_palette.select_by_atlas_coord(coord)
				_select_tool(EditorTools.Tool.PAINT)

func _screen_to_cell() -> Vector2i:
	var world_pos := get_global_mouse_position()
	return tile_map.local_to_map(tile_map.to_local(world_pos))

func _is_water_coord(coord: Vector2i) -> bool:
	return coord == GameData.WATER_OPEN or coord in GameData.WATER_BOULDER

# ── Water Auto-Shore ──────────────────────────────────────────────────

func _after_water_paint(cell: Vector2i) -> void:
	TerrainManager.water_set[cell] = true
	if cell not in TerrainManager.water_cells:
		TerrainManager.water_cells.append(cell)
	_recompute_shore(cell)

func _after_water_erase(cell: Vector2i) -> void:
	TerrainManager.water_set.erase(cell)
	TerrainManager.water_cells.erase(cell)
	_recompute_shore(cell)

func _recompute_shore(cell: Vector2i) -> void:
	var affected := [cell]
	for nb in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		affected.append(cell + nb)
	for c in affected:
		if TerrainManager.water_set.has(c):
			var key := TerrainManager.get_shore_key(c)
			if GameData.SHORE_TILES.has(key):
				tile_map.set_cell(c, tile_source_id, GameData.SHORE_TILES[key])
			elif key == "0000":
				tile_map.set_cell(c, tile_source_id, GameData.WATER_OPEN)
			else:
				tile_map.set_cell(c, tile_source_id, GameData.WATER_OPEN)

# ── Undo/Redo Application ────────────────────────────────────────────

func _apply_undo() -> void:
	var action := _undo.undo()
	if action.is_empty():
		return
	_reverse_action(action)

func _apply_redo() -> void:
	var action := _undo.redo()
	if action.is_empty():
		return
	_forward_action(action)

func _reverse_action(action: Dictionary) -> void:
	match action["type"]:
		"tile":
			var layer := _get_layer_by_index(action["layer"])
			var cell: Vector2i = action["cell"]
			if action["old_source"] == -1:
				layer.erase_cell(cell)
			else:
				layer.set_cell(cell, action["old_source"], action["old_coord"])
		"height":
			var cell: Vector2i = action["cell"]
			var old_h: int = action["old_h"]
			if old_h == 0:
				TerrainManager.terrain_height_map.erase(cell)
			else:
				TerrainManager.terrain_height_map[cell] = old_h
		"compound":
			var actions: Array = action["actions"]
			for i in range(actions.size() - 1, -1, -1):
				_reverse_action(actions[i])

func _forward_action(action: Dictionary) -> void:
	match action["type"]:
		"tile":
			var layer := _get_layer_by_index(action["layer"])
			var cell: Vector2i = action["cell"]
			if action["new_source"] == -1:
				layer.erase_cell(cell)
			else:
				layer.set_cell(cell, action["new_source"], action["new_coord"])
		"height":
			var cell: Vector2i = action["cell"]
			var new_h: int = action["new_h"]
			if new_h == 0:
				TerrainManager.terrain_height_map.erase(cell)
			else:
				TerrainManager.terrain_height_map[cell] = new_h
		"compound":
			for sub in action["actions"]:
				_forward_action(sub)

func _get_layer_by_index(idx: int) -> TileMapLayer:
	if idx == -1:
		return tile_map
	if idx >= 0 and idx < elevation_layers.size():
		return elevation_layers[idx]
	return tile_map

# ── Save/Load ─────────────────────────────────────────────────────────

func _on_save_pressed() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	dialog.access = FileDialog.ACCESS_USERDATA
	dialog.add_filter("*.json", "Map Files")
	dialog.current_dir = "user://maps"
	dialog.current_file = "map.json"
	dialog.title = "Save Map"
	dialog.size = Vector2i(600, 400)
	dialog.file_selected.connect(_on_save_file_selected)
	add_child(dialog)
	# Ensure maps directory exists
	DirAccess.make_dir_recursive_absolute("user://maps")
	dialog.popup_centered()

func _on_load_pressed() -> void:
	var dialog := FileDialog.new()
	dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	dialog.access = FileDialog.ACCESS_USERDATA
	dialog.add_filter("*.json", "Map Files")
	dialog.current_dir = "user://maps"
	dialog.title = "Load Map"
	dialog.size = Vector2i(600, 400)
	dialog.file_selected.connect(_on_load_file_selected)
	add_child(dialog)
	dialog.popup_centered()

func _on_save_file_selected(path: String) -> void:
	var data := EditorSaveLoad.export_map(tile_map, elevation_layers, tile_source_id)
	var err := EditorSaveLoad.save_to_file(path, data)
	if err == OK:
		print("Map saved successfully!")
	else:
		push_error("Failed to save map: error %d" % err)

func _on_load_file_selected(path: String) -> void:
	var data := EditorSaveLoad.load_from_file(path)
	if data.is_empty():
		push_error("Failed to load map!")
		return
	EditorSaveLoad.apply_to_layers(data, tile_map, elevation_layers, tile_source_id)
	_undo = EditorUndo.new() # Reset undo stack after load
	print("Map loaded successfully!")

# ── Status Bar Update ─────────────────────────────────────────────────

func _process(_delta: float) -> void:
	if _status_label and _cursor:
		var cell: Vector2i = _cursor.hovered_cell
		var height: int = TerrainManager.terrain_height_map.get(cell, 0)
		_status_label.text = "Cell: (%d, %d)  Height: %d  Layer: %s  Tool: %s  Undo: %d  Redo: %d" % [
			cell.x, cell.y, height, _tools.get_layer_name(), _tools.get_tool_name(),
			_undo.get_undo_count(), _undo.get_redo_count()]
