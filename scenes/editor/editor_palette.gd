extends PanelContainer
## Tile palette UI panel for the map editor.

signal tile_selected(atlas_coord: Vector2i, variants: Array)

var selected_atlas_coord: Vector2i = Vector2i(0, 2) # default grass
var selected_variants: Array = []
var selected_tile_name: String = "Grass"
var random_mode: bool = true

var _tileset_texture: Texture2D = null
var _tile_buttons: Array[TextureButton] = []
var _random_check: CheckButton = null

func setup(tileset_texture: Texture2D) -> void:
	_tileset_texture = tileset_texture
	_build_ui()
	# Select first tile by default
	if GameData.TILE_CATALOG.size() > 0:
		_select_catalog_entry(0)

func _build_ui() -> void:
	custom_minimum_size = Vector2(150, 0)
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	var vbox := VBoxContainer.new()
	vbox.name = "VBox"
	add_child(vbox)

	# Title
	var title := Label.new()
	title.text = "Tiles"
	title.add_theme_font_size_override("font_size", 16)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Random variant toggle
	_random_check = CheckButton.new()
	_random_check.text = "Random"
	_random_check.button_pressed = true
	_random_check.toggled.connect(func(pressed: bool): random_mode = pressed)
	vbox.add_child(_random_check)

	# Separator
	var sep := HSeparator.new()
	vbox.add_child(sep)

	# Scroll container for tile grid
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 400)
	vbox.add_child(scroll)

	var grid := GridContainer.new()
	grid.name = "Grid"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	scroll.add_child(grid)

	# Build tile buttons from catalog
	_tile_buttons.clear()
	for i in GameData.TILE_CATALOG.size():
		var entry: Dictionary = GameData.TILE_CATALOG[i]
		var coords: Array = entry["coords"]
		# Use first variant as preview
		var preview_coord: Vector2i = coords[0] if coords.size() > 0 else Vector2i(0, 0)

		var btn := TextureButton.new()
		btn.custom_minimum_size = Vector2(42, 42)
		btn.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		btn.ignore_texture_size = true

		var at := AtlasTexture.new()
		at.atlas = _tileset_texture
		at.region = Rect2(preview_coord.x * 32, preview_coord.y * 32, 32, 32)
		btn.texture_normal = at

		btn.tooltip_text = entry["name"]
		btn.pressed.connect(_on_tile_pressed.bind(i))
		btn.modulate = Color(0.6, 0.6, 0.6)

		grid.add_child(btn)
		_tile_buttons.append(btn)

func _on_tile_pressed(catalog_index: int) -> void:
	_select_catalog_entry(catalog_index)

func _select_catalog_entry(catalog_index: int) -> void:
	if catalog_index < 0 or catalog_index >= GameData.TILE_CATALOG.size():
		return
	var entry: Dictionary = GameData.TILE_CATALOG[catalog_index]
	var coords: Array = entry["coords"]

	selected_tile_name = entry["name"]
	selected_variants = coords.duplicate()
	selected_atlas_coord = coords[0] if coords.size() > 0 else Vector2i(0, 0)

	# Update button highlights
	for i in _tile_buttons.size():
		_tile_buttons[i].modulate = Color.WHITE if i == catalog_index else Color(0.6, 0.6, 0.6)

	tile_selected.emit(selected_atlas_coord, selected_variants)

func get_paint_coord() -> Vector2i:
	## Returns the atlas coord to use for painting (random variant or fixed).
	if random_mode and selected_variants.size() > 1:
		return selected_variants[randi() % selected_variants.size()]
	return selected_atlas_coord

func select_by_atlas_coord(coord: Vector2i) -> void:
	## Select palette entry matching an atlas coord (for eyedropper).
	for i in GameData.TILE_CATALOG.size():
		var entry: Dictionary = GameData.TILE_CATALOG[i]
		var coords: Array = entry["coords"]
		for c in coords:
			if c == coord:
				_select_catalog_entry(i)
				return
