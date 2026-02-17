extends Node
## Water sparkle creation and animation.
## Autoload name: WaterSystem

var water_sparkle_sprites: Array[Sprite2D] = []
var water_sparkle_textures: Array[AtlasTexture] = []
var _anim_timer := 0.0

func create_sparkles(tile_map: TileMapLayer, parent: Node) -> void:
	var sparkle_layer := Node2D.new()
	sparkle_layer.name = "WaterSparkles"
	sparkle_layer.z_index = -1
	parent.add_child(sparkle_layer)

	var tileset_tex := load("res://assets/tiles/iso_tileset.png") as Texture2D
	if tileset_tex == null:
		return

	for i in GameData.WATER_SPARKLE_ATLAS.size():
		var coord: Vector2i = GameData.WATER_SPARKLE_ATLAS[i]
		var at := AtlasTexture.new()
		at.atlas = tileset_tex
		at.region = Rect2(coord.x * 32, coord.y * 32, 32, 32)
		water_sparkle_textures.append(at)

	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	for cell in TerrainManager.water_cells:
		var key := TerrainManager.get_shore_key(cell)
		if key != "0000":
			continue
		if rng.randf() > 0.6:
			continue
		var sprite := Sprite2D.new()
		var start_frame := rng.randi() % water_sparkle_textures.size()
		sprite.texture = water_sparkle_textures[start_frame]
		sprite.position = tile_map.map_to_local(cell)
		sparkle_layer.add_child(sprite)
		water_sparkle_sprites.append(sprite)

	print("  Water sparkles: %d overlay sprites on %d water tiles" % [water_sparkle_sprites.size(), TerrainManager.water_cells.size()])

func tick(delta: float) -> void:
	_anim_timer += delta
	if _anim_timer >= GameData.WATER_ANIM_SPEED:
		_anim_timer -= GameData.WATER_ANIM_SPEED
		for sprite in water_sparkle_sprites:
			var cur_idx := water_sparkle_textures.find(sprite.texture)
			if cur_idx >= 0:
				sprite.texture = water_sparkle_textures[(cur_idx + 1) % water_sparkle_textures.size()]
