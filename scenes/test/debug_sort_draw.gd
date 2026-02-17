extends Node2D
## Debug overlay that draws y-sort info. Toggle with F4.
##
## WORLD SPACE: colored dots on tile centers
##   GREEN  = tile sorts BEFORE player -> draws BEHIND (correct)
##   RED    = tile sorts AFTER player  -> draws IN FRONT (may occlude!)
##   YELLOW = same sort Y -> tiebreaker
##   CYAN   = player's sort point + crosshair
##
## SCREEN SPACE: compact info panel (top-right) with sort values

var iso_test: Node = null
var font: Font = null
var dump_timer := 0.0
const DUMP_INTERVAL := 2.0

var info_label: Label = null

func _ready() -> void:
	iso_test = get_parent()
	font = ThemeDB.fallback_font
	var cl := CanvasLayer.new()
	cl.name = "DebugSortCanvas"
	cl.layer = 100
	add_child(cl)
	info_label = Label.new()
	info_label.name = "SortInfoLabel"
	info_label.position = Vector2(400, 8)
	info_label.add_theme_font_size_override("font_size", 13)
	info_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.5, 1.0))
	info_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	info_label.add_theme_constant_override("shadow_offset_x", 1)
	info_label.add_theme_constant_override("shadow_offset_y", 1)
	cl.add_child(info_label)

func _process(delta: float) -> void:
	if visible:
		queue_redraw()
		if info_label:
			info_label.visible = true
		dump_timer += delta
		if dump_timer >= DUMP_INTERVAL:
			dump_timer = 0.0
			_dump_sort_info()
	else:
		if info_label:
			info_label.visible = false

func _dump_sort_info() -> void:
	var player_body: CharacterBody2D = PlayerController.player_body
	var elevation_layers: Array = iso_test.get("elevation_layers")
	var player_current_elev: int = PlayerController.player_current_elev
	if player_body == null or elevation_layers.is_empty():
		return

	var player_layer: TileMapLayer = elevation_layers[player_current_elev] as TileMapLayer
	var player_real_y_offset: float = PlayerController.player_real_y_offset
	var pinned_pos := player_body.position
	var real_y := pinned_pos.y + player_real_y_offset
	var real_global := player_body.global_position + Vector2(0, player_real_y_offset)
	var ref_layer: TileMapLayer = elevation_layers[0] as TileMapLayer
	var player_cell: Vector2i = ref_layer.local_to_map(real_global)
	var player_sort: float = player_layer.global_position.y + pinned_pos.y

	print("=== SORT DEBUG (elev=%d cell=%s) ===" % [player_current_elev, str(player_cell)])
	print("  Pinned.y=%.1f  Real.y=%.1f  Offset=%.1f  SortKey=%.1f" % [
		pinned_pos.y, real_y, player_real_y_offset, player_sort])

	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var cell := player_cell + Vector2i(dx, dy)
			for elev_idx in elevation_layers.size():
				var layer: TileMapLayer = elevation_layers[elev_idx] as TileMapLayer
				var tile_data := layer.get_cell_tile_data(cell)
				if tile_data == null:
					continue
				var cell_local: Vector2 = layer.map_to_local(cell)
				var tile_sort: float = layer.global_position.y + cell_local.y + tile_data.y_sort_origin + layer.y_sort_origin
				var diff := tile_sort - player_sort
				if abs(diff) <= 16:
					var status := "BEHIND" if diff < -0.5 else ("SAME" if diff < 0.5 else "IN_FRONT")
					var elev_tag := "" if elev_idx == player_current_elev else "[e%d]" % elev_idx
					print("  %s%s sort=%.0f diff=%+.0f %s" % [str(cell), elev_tag, tile_sort, diff, status])
	print("===")

func _draw() -> void:
	if not visible or iso_test == null:
		return

	var player_body: CharacterBody2D = PlayerController.player_body
	var elevation_layers: Array = iso_test.get("elevation_layers")
	var player_current_elev: int = PlayerController.player_current_elev

	if player_body == null or elevation_layers.is_empty():
		return

	var player_layer: TileMapLayer = elevation_layers[player_current_elev] as TileMapLayer
	var player_sort_y: float = player_layer.global_position.y + player_body.position.y
	var player_global_pos: Vector2 = player_body.global_position

	# Player crosshair (cyan)
	draw_circle(player_global_pos, 2.0, Color.CYAN)
	draw_line(
		Vector2(player_global_pos.x - 12, player_global_pos.y),
		Vector2(player_global_pos.x + 12, player_global_pos.y),
		Color.CYAN, 1.0
	)
	draw_line(
		Vector2(player_global_pos.x, player_global_pos.y - 6),
		Vector2(player_global_pos.x, player_global_pos.y + 6),
		Color.CYAN, 1.0
	)

	var player_real_y_off: float = PlayerController.player_real_y_offset
	var real_global_pos := player_global_pos + Vector2(0, player_real_y_off)
	var ref_layer: TileMapLayer = elevation_layers[0] as TileMapLayer
	var player_cell: Vector2i = ref_layer.local_to_map(real_global_pos)

	var behind_count := 0
	var same_count := 0
	var front_count := 0
	var own_tile_sort := 0.0
	var has_own := false

	for dy in range(-5, 6):
		for dx in range(-5, 6):
			var cell := player_cell + Vector2i(dx, dy)

			for elev_idx in elevation_layers.size():
				var layer: TileMapLayer = elevation_layers[elev_idx] as TileMapLayer
				var tile_data := layer.get_cell_tile_data(cell)
				if tile_data == null:
					continue

				var cell_local: Vector2 = layer.map_to_local(cell)
				var tile_yso: int = tile_data.y_sort_origin
				var layer_yso: int = layer.y_sort_origin
				var tile_sort_y: float = layer.global_position.y + cell_local.y + tile_yso + layer_yso
				var tile_world := layer.to_global(cell_local)

				var sort_diff := tile_sort_y - player_sort_y
				var dot_color: Color
				if sort_diff < -0.5:
					dot_color = Color(0.2, 0.9, 0.2, 0.6)
					behind_count += 1
				elif sort_diff > 0.5:
					dot_color = Color(0.9, 0.2, 0.2, 0.6)
					front_count += 1
				else:
					dot_color = Color(1.0, 1.0, 0.2, 0.7)
					same_count += 1

				var dot_size := 1.5 if elev_idx == 0 else 3.0
				draw_circle(tile_world, dot_size, dot_color)

				if elev_idx == player_current_elev and cell == player_cell:
					own_tile_sort = tile_sort_y
					has_own = true
					draw_line(tile_world + Vector2(0, -8), tile_world + Vector2(16, 0), Color.CYAN, 0.5)
					draw_line(tile_world + Vector2(16, 0), tile_world + Vector2(0, 8), Color.CYAN, 0.5)
					draw_line(tile_world + Vector2(0, 8), tile_world + Vector2(-16, 0), Color.CYAN, 0.5)
					draw_line(tile_world + Vector2(-16, 0), tile_world + Vector2(0, -8), Color.CYAN, 0.5)

	if info_label:
		var lines := []
		lines.append("== SORT DEBUG (F4) ==")
		lines.append("Elev: %d  Cell: %s" % [player_current_elev, str(player_cell)])
		lines.append("Player sort: %.0f  (offset: %.0f)" % [player_sort_y, player_real_y_off])
		lines.append("  pos.y=%.0f  layer.y=%.0f" % [player_body.position.y, player_layer.global_position.y])
		if has_own:
			var own_diff := own_tile_sort - player_sort_y
			lines.append("Own tile: %.0f  (diff: %+.0f) %s" % [
				own_tile_sort, own_diff,
				"BEHIND" if own_diff < -0.5 else ("SAME" if own_diff < 0.5 else "IN_FRONT!")])
		lines.append("Nearby: %d behind, %d same, %d front" % [behind_count, same_count, front_count])
		lines.append("")
		lines.append("GREEN=behind  RED=in front  YELLOW=tie")
		info_label.text = "\n".join(lines)
