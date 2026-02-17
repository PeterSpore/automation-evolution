extends Node
## Player creation, movement, animation, elevation transitions, and sort-key pinning.
## Autoload name: PlayerController
##
## SORT-KEY PINNING (ALL elevations including E0):
##   E1+: pin at cell_local.y + 32 + 8*level
##   E0: pin at cell_local.y + 12 (balances SW/SE and NE/NW cliff occlusion)
##
## ELEVATION TRANSITION HYSTERESIS:
##   iso_dist = |dx|/16 + |dy|/8 (0=center, 1=edge). Threshold 0.55.

var player_body: CharacterBody2D = null
var player_sprite: Sprite2D = null
var player_ground_y: float = 0.0
var player_current_elev: int = 0
var player_real_y_offset: float = 0.0

var walk_frames: Dictionary = {}
var idle_frames: Dictionary = {}
var current_dir := "south"
var _anim_frame := 0
var _anim_timer := 0.0
const ANIM_FPS := 8.0
var _is_walking := false

var _elevation_layers: Array[TileMapLayer] = []
var _tile_map: TileMapLayer = null

const TELEPORT_POSITIONS := {
	KEY_1: {"cell": Vector2i(35, 30), "name": "Spawn (flat ground)"},
	KEY_2: {"cell": Vector2i(33, 20), "name": "Mountain h=1 edge"},
	KEY_3: {"cell": Vector2i(34, 20), "name": "Mountain h=2 ring"},
	KEY_4: {"cell": Vector2i(35, 20), "name": "Mountain h=3 ring"},
	KEY_5: {"cell": Vector2i(36, 20), "name": "Mountain h=4 ring"},
	KEY_6: {"cell": Vector2i(40, 20), "name": "Mountain peak h=5"},
}

func init(elevation_layers: Array[TileMapLayer], tile_map: TileMapLayer) -> void:
	_elevation_layers = elevation_layers
	_tile_map = tile_map

func create_player() -> void:
	var base := "res://assets/sprites/characters/farmer/"
	var dirs := ["south", "south-west", "west", "north-west"]
	for dir in dirs:
		walk_frames[dir] = []
		for i in 6:
			var path := base + "animations/walking/%s/frame_%03d.png" % [dir, i]
			var tex := load(path) as Texture2D
			if tex:
				walk_frames[dir].append(tex)
		var idle_path := base + "rotations/%s.png" % dir
		var idle_tex := load(idle_path) as Texture2D
		if idle_tex:
			idle_frames[dir] = idle_tex

	for dir in ["east", "south-east", "north-east", "north"]:
		var idle_path := base + "rotations/%s.png" % dir
		var idle_tex := load(idle_path) as Texture2D
		if idle_tex:
			idle_frames[dir] = idle_tex

	player_body = CharacterBody2D.new()
	player_body.name = "Player"
	player_body.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var spawn_center := _tile_map.map_to_local(Vector2i(35, 30))
	player_body.position = spawn_center
	player_ground_y = player_body.position.y

	player_sprite = Sprite2D.new()
	player_sprite.name = "PlayerSprite"
	if idle_frames.has("south"):
		player_sprite.texture = idle_frames["south"]
	player_sprite.position = Vector2(0, -16)
	player_body.add_child(player_sprite)

	var col := BuildingPlacer.make_diamond_collision(8.0, 4.0)
	col.position = Vector2(0, 0)
	player_body.add_child(col)

	_elevation_layers[0].add_child(player_body)
	player_current_elev = 0

	print("  Farmer: %d walk dirs, %d idle dirs" % [walk_frames.size(), idle_frames.size()])

func _get_direction_from_input(input_dir: Vector2) -> String:
	var angle := input_dir.angle()
	if angle >= -PI/8 and angle < PI/8: return "east"
	elif angle >= PI/8 and angle < 3*PI/8: return "south-east"
	elif angle >= 3*PI/8 and angle < 5*PI/8: return "south"
	elif angle >= 5*PI/8 and angle < 7*PI/8: return "south-west"
	elif angle >= 7*PI/8 or angle < -7*PI/8: return "west"
	elif angle >= -7*PI/8 and angle < -5*PI/8: return "north-west"
	elif angle >= -5*PI/8 and angle < -3*PI/8: return "north"
	else: return "north-east"

func _get_mirror_dir(dir: String) -> String:
	match dir:
		"east": return "west"
		"south-east": return "south-west"
		"north-east": return "north-west"
		_: return dir

func reparent_to_elevation(new_elev: int) -> void:
	if new_elev == player_current_elev:
		return
	var global_pos := player_body.global_position
	var old_layer := _elevation_layers[player_current_elev]
	old_layer.remove_child(player_body)
	var new_layer := _elevation_layers[new_elev]
	new_layer.add_child(player_body)
	player_body.global_position = global_pos
	player_current_elev = new_elev

func teleport_to_cell(cell: Vector2i) -> void:
	if player_body == null:
		return
	var target_elev: int = TerrainManager.terrain_height_map.get(cell, 0)
	if target_elev != player_current_elev:
		reparent_to_elevation(target_elev)
	var target_layer: TileMapLayer = _elevation_layers[target_elev]
	var local_pos := target_layer.map_to_local(cell)
	player_body.global_position = target_layer.to_global(local_pos)
	player_real_y_offset = 0.0
	player_sprite.position.y = -16.0

func physics_tick(delta: float) -> void:
	if player_body == null:
		return

	# Movement input
	var input_dir := Vector2.ZERO
	if Input.is_action_pressed("ui_right") or Input.is_key_pressed(KEY_D):
		input_dir.x += 1
	if Input.is_action_pressed("ui_left") or Input.is_key_pressed(KEY_A):
		input_dir.x -= 1
	if Input.is_action_pressed("ui_down") or Input.is_key_pressed(KEY_S):
		input_dir.y += 1
	if Input.is_action_pressed("ui_up") or Input.is_key_pressed(KEY_W):
		input_dir.y -= 1

	if input_dir.length() > 0:
		input_dir = input_dir.normalized()
		player_body.velocity = input_dir * GameData.MOVE_SPEED
		current_dir = _get_direction_from_input(input_dir)
		_is_walking = true

		_anim_timer += delta
		if _anim_timer >= 1.0 / ANIM_FPS:
			_anim_timer -= 1.0 / ANIM_FPS
			_anim_frame = (_anim_frame + 1) % 6

		var mirror := false
		var frame_dir := current_dir
		if current_dir in ["east", "south-east", "north-east"]:
			frame_dir = _get_mirror_dir(current_dir)
			mirror = true

		if walk_frames.has(frame_dir) and walk_frames[frame_dir].size() > 0:
			var frames: Array = walk_frames[frame_dir]
			player_sprite.texture = frames[_anim_frame % frames.size()]
		player_sprite.flip_h = mirror
	else:
		player_body.velocity = Vector2.ZERO
		_is_walking = false
		_anim_frame = 0
		_anim_timer = 0.0

		if idle_frames.has(current_dir):
			player_sprite.texture = idle_frames[current_dir]
			player_sprite.flip_h = false

	# Restore real Y for physics
	player_body.position.y += player_real_y_offset
	player_body.move_and_slide()

	# Elevation check
	var real_pos := player_body.position
	var real_global := player_body.global_position
	var player_cell: Vector2i = _elevation_layers[0].local_to_map(real_global)
	var terrain_h: int = TerrainManager.terrain_height_map.get(player_cell, 0)

	if terrain_h != player_current_elev:
		var cell_center: Vector2 = _elevation_layers[0].map_to_local(player_cell)
		var layer_global: Vector2 = _elevation_layers[0].global_position
		var dx: float = real_global.x - (layer_global.x + cell_center.x)
		var dy: float = real_global.y - (layer_global.y + cell_center.y)
		var iso_dist: float = absf(dx) / 16.0 + absf(dy) / 8.0
		if iso_dist <= 0.55:
			reparent_to_elevation(terrain_h)
			real_pos = player_body.position
			real_global = player_body.global_position

	# Sort-key pinning
	var current_layer: TileMapLayer = _elevation_layers[player_current_elev]
	var cell_local_y: float = current_layer.map_to_local(player_cell).y

	if player_current_elev > 0:
		var sort_pin_y: float = cell_local_y + 32.0 + 8.0 * player_current_elev
		player_real_y_offset = real_pos.y - sort_pin_y
		player_body.position.y = sort_pin_y
		player_body.position.x = real_pos.x
		player_sprite.position.y = -16.0 + player_real_y_offset - 8.0 * player_current_elev
	else:
		var sort_pin_y: float = cell_local_y + 12.0
		player_real_y_offset = real_pos.y - sort_pin_y
		player_body.position.y = sort_pin_y
		player_body.position.x = real_pos.x
		player_sprite.position.y = -16.0 + player_real_y_offset

func update_camera(delta: float, camera: Camera2D) -> void:
	if player_body == null or camera == null:
		return
	var real_global := player_body.global_position + Vector2(0, player_real_y_offset)
	var cam_target := real_global + Vector2(0, -8.0 * player_current_elev)
	camera.position = camera.position.lerp(cam_target, 1.0 - exp(-12.0 * delta))
