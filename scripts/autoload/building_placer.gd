extends Node
## Building placement, torches, bonfires, and their animations.
## Autoload name: BuildingPlacer

# Animated torches
var torch_textures: Array[Texture2D] = []
var torch_sprites: Array[Sprite2D] = []
var torch_sprite_offsets: Array[int] = []
var _torch_anim_timer := 0.0
var _torch_anim_frame := 0
const TORCH_ANIM_FPS := 10.0

# Animated bonfires
var bonfire_textures: Array[Texture2D] = []
var bonfire_sprites: Array[Sprite2D] = []
var bonfire_sprite_offsets: Array[int] = []
var _bonfire_anim_timer := 0.0
var _bonfire_anim_frame := 0
const BONFIRE_ANIM_FPS := 8.0

var _tile_map: TileMapLayer = null
var _elevation_layers: Array[TileMapLayer] = []

func init(tile_map: TileMapLayer, elevation_layers: Array[TileMapLayer]) -> void:
	_tile_map = tile_map
	_elevation_layers = elevation_layers

func make_diamond_collision(half_w: float = 16.0, half_h: float = 8.0) -> CollisionPolygon2D:
	var col := CollisionPolygon2D.new()
	col.polygon = PackedVector2Array([
		Vector2(0, -half_h), Vector2(half_w, 0),
		Vector2(0, half_h), Vector2(-half_w, 0),
	])
	return col

func load_torch_frames() -> void:
	for i in 16:
		var path := "res://assets/sprites/buildings/torch_frame_%d.png" % i
		var tex := load(path) as Texture2D
		if tex:
			torch_textures.append(tex)
	if torch_textures.is_empty():
		var static_tex := load("res://assets/sprites/buildings/torch_static.png") as Texture2D
		if static_tex:
			torch_textures.append(static_tex)
	print("  Torch frames loaded: %d" % torch_textures.size())

func load_bonfire_frames() -> void:
	for i in 8:
		var path := "res://assets/sprites/buildings/bonfire_anim_%d.png" % i
		var tex := load(path) as Texture2D
		if tex:
			bonfire_textures.append(tex)
	if bonfire_textures.is_empty():
		var bf := load("res://assets/sprites/buildings/bonfire.png") as Texture2D
		if bf:
			bonfire_textures.append(bf)
	print("  Bonfire frames loaded: %d" % bonfire_textures.size())

func place_torch(grid_pos: Vector2i) -> void:
	var local_pos := _tile_map.map_to_local(grid_pos)
	var body := Node2D.new()
	body.name = "Torch"
	# E0 sort pin at +12 for consistency
	body.position = Vector2(local_pos.x, local_pos.y + 12)

	if torch_textures.size() > 0:
		var sprite := Sprite2D.new()
		var offset := randi() % torch_textures.size()
		sprite.texture = torch_textures[offset]
		var tex_h := sprite.texture.get_height()
		# visual_offset = -4 compensates for +12 vs old +8
		sprite.position = Vector2(0, -tex_h / 2.0 - 4)
		body.add_child(sprite)
		torch_sprites.append(sprite)
		torch_sprite_offsets.append(offset)

	LightingSystem.add_light(body, -20, Color(1.0, 0.6, 0.2, 0.45), 0.8, 15.0)
	_elevation_layers[0].add_child(body)

func place_bonfire(grid_pos: Vector2i) -> void:
	var local_pos := _tile_map.map_to_local(grid_pos)
	var body := Node2D.new()
	body.name = "Bonfire"
	# E0 sort pin at +12 for consistency
	body.position = Vector2(local_pos.x, local_pos.y + 12)

	if bonfire_textures.size() > 0:
		var sprite := Sprite2D.new()
		var offset := randi() % bonfire_textures.size()
		sprite.texture = bonfire_textures[offset]
		var tex_h := sprite.texture.get_height()
		# visual_offset = -4 compensates for +12 vs old +8
		sprite.position = Vector2(0, -tex_h / 2.0 - 4)
		body.add_child(sprite)
		bonfire_sprites.append(sprite)
		bonfire_sprite_offsets.append(offset)
	else:
		var tex := load("res://assets/sprites/buildings/bonfire.png") as Texture2D
		if tex:
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.position = Vector2(0, -tex.get_height() / 2.0)
			body.add_child(sprite)

	LightingSystem.add_light(body, -22, Color(1.0, 0.5, 0.15, 0.6), 1.5, 12.0)
	_elevation_layers[0].add_child(body)

func place_buildings() -> void:
	var ground_layer := _elevation_layers[0]

	var _place := func(path: String, grid_pos: Vector2i, solid: bool = true) -> void:
		var tex := load(path) as Texture2D
		if tex == null:
			push_warning("Could not load sprite: " + path)
			return
		var local_pos := _tile_map.map_to_local(grid_pos)

		if solid:
			var body := StaticBody2D.new()
			body.position = Vector2(local_pos.x, local_pos.y + 12)
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.position = Vector2(0, -tex.get_height() / 2.0 - 4)
			body.add_child(sprite)
			var col := make_diamond_collision()
			col.position = Vector2(0, -12)
			body.add_child(col)
			ground_layer.add_child(body)
		else:
			var sprite := Sprite2D.new()
			sprite.texture = tex
			sprite.position = Vector2(local_pos.x, local_pos.y + 12)
			sprite.offset = Vector2(0, -tex.get_height() / 2.0 - 4)
			ground_layer.add_child(sprite)

	# Village area
	_place.call("res://assets/sprites/buildings/village_house.png", Vector2i(33, 28))
	_place.call("res://assets/sprites/buildings/village_house.png", Vector2i(37, 30))
	_place.call("res://assets/sprites/buildings/oven.png", Vector2i(34, 32))
	_place.call("res://assets/sprites/buildings/fermentation_barrel.png", Vector2i(32, 31))
	_place.call("res://assets/sprites/buildings/villager_table.png", Vector2i(36, 27))
	_place.call("res://assets/sprites/buildings/water_bucket.png", Vector2i(38, 28))
	_place.call("res://assets/sprites/buildings/water_mill.png", Vector2i(40, 32))

	# Farm area
	_place.call("res://assets/sprites/buildings/scarecrow.png", Vector2i(56, 26))
	_place.call("res://assets/sprites/buildings/fence_horizontal.png", Vector2i(50, 22))
	for fy in range(23, 33):
		for fx in range(51, 62):
			if (fx + fy) % 3 == 0:
				_place.call("res://assets/sprites/buildings/wheat_ripe.png", Vector2i(fx, fy), false)
			elif (fx + fy) % 3 == 1:
				_place.call("res://assets/sprites/buildings/wheat_growing.png", Vector2i(fx, fy), false)

	# Bonfires
	place_bonfire(Vector2i(35, 29))
	place_bonfire(Vector2i(20, 35))
	place_bonfire(Vector2i(58, 45))

	# Torches
	var torch_positions := [
		Vector2i(31, 27), Vector2i(39, 27), Vector2i(31, 33), Vector2i(39, 33),
		Vector2i(42, 28), Vector2i(46, 26), Vector2i(49, 24),
		Vector2i(50, 22), Vector2i(63, 22), Vector2i(50, 34), Vector2i(63, 34),
		Vector2i(18, 46), Vector2i(22, 48),
		Vector2i(28, 43), Vector2i(33, 47),
		Vector2i(55, 53), Vector2i(65, 55),
		Vector2i(14, 18), Vector2i(22, 14),
		Vector2i(66, 38), Vector2i(70, 42),
		Vector2i(35, 40), Vector2i(35, 45),
	]
	for tpos in torch_positions:
		place_torch(tpos)

	# Water collision — shore tiles only
	var water_col_count := 0
	for cell in TerrainManager.water_cells:
		var key := TerrainManager.get_shore_key(cell)
		if key == "0000":
			continue
		var water_body := StaticBody2D.new()
		water_body.position = _tile_map.map_to_local(cell)
		water_body.add_child(make_diamond_collision())
		ground_layer.add_child(water_body)
		water_col_count += 1

	print("  Buildings placed, %d water collision bodies (shore only)" % water_col_count)

func tick(delta: float) -> void:
	# Torch animation
	if torch_textures.size() > 1:
		_torch_anim_timer += delta
		var frame_dur := 1.0 / TORCH_ANIM_FPS
		if _torch_anim_timer >= frame_dur:
			_torch_anim_timer -= frame_dur
			_torch_anim_frame = (_torch_anim_frame + 1) % torch_textures.size()
			var n_frames := torch_textures.size()
			for i in torch_sprites.size():
				var offset: int = torch_sprite_offsets[i]
				var frame_idx := (_torch_anim_frame + offset) % n_frames
				torch_sprites[i].texture = torch_textures[frame_idx]

	# Bonfire animation
	if bonfire_textures.size() > 1:
		_bonfire_anim_timer += delta
		var bf_dur := 1.0 / BONFIRE_ANIM_FPS
		if _bonfire_anim_timer >= bf_dur:
			_bonfire_anim_timer -= bf_dur
			_bonfire_anim_frame = (_bonfire_anim_frame + 1) % bonfire_textures.size()
			var bf_n := bonfire_textures.size()
			for i in bonfire_sprites.size():
				var off: int = bonfire_sprite_offsets[i]
				bonfire_sprites[i].texture = bonfire_textures[(_bonfire_anim_frame + off) % bf_n]
