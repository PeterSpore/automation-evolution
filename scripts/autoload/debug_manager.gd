extends Node
## Performance overlay, sort validation, and debug toggles.
## Autoload name: DebugManager

var perf_label: Label = null
var debug_draw_node: Node2D = null

var _perf_update_timer := 0.0
const PERF_UPDATE_INTERVAL := 0.5
var _frame_count := 0
var _frame_time_accum := 0.0
var _fps_history: Array[float] = []
const FPS_HISTORY_SIZE := 20

var _elevation_layers: Array[TileMapLayer] = []

func init(elevation_layers: Array[TileMapLayer]) -> void:
	_elevation_layers = elevation_layers

func create_perf_overlay(parent: Node) -> void:
	var canvas_layer := CanvasLayer.new()
	canvas_layer.name = "PerfOverlay"
	canvas_layer.layer = 100
	parent.add_child(canvas_layer)

	perf_label = Label.new()
	perf_label.name = "PerfLabel"
	perf_label.position = Vector2(8, 8)
	perf_label.add_theme_font_size_override("font_size", 14)
	perf_label.add_theme_color_override("font_color", Color(0.0, 1.0, 0.0, 1.0))
	perf_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.8))
	perf_label.add_theme_constant_override("shadow_offset_x", 1)
	perf_label.add_theme_constant_override("shadow_offset_y", 1)
	perf_label.text = "FPS: --"
	perf_label.visible = true
	canvas_layer.add_child(perf_label)

func create_debug_sort_overlay(parent: Node) -> void:
	var script := load("res://scenes/test/debug_sort_draw.gd")
	if script:
		debug_draw_node = Node2D.new()
		debug_draw_node.name = "DebugSortDraw"
		debug_draw_node.z_index = 4096
		debug_draw_node.visible = false
		debug_draw_node.set_script(script)
		parent.add_child(debug_draw_node)
		print("  Debug sort overlay: F4 to toggle")

func tick(delta: float) -> void:
	_frame_count += 1
	_frame_time_accum += delta
	_perf_update_timer += delta
	if _perf_update_timer >= PERF_UPDATE_INTERVAL and perf_label and perf_label.visible:
		_perf_update_timer -= PERF_UPDATE_INTERVAL
		var current_fps := _frame_count / _frame_time_accum if _frame_time_accum > 0 else 0.0
		var _avg_frame_ms := (_frame_time_accum / _frame_count * 1000.0) if _frame_count > 0 else 0.0

		_fps_history.append(current_fps)
		if _fps_history.size() > FPS_HISTORY_SIZE:
			_fps_history.remove_at(0)
		var min_fps := 9999.0
		var avg_fps := 0.0
		for f in _fps_history:
			avg_fps += f
			if f < min_fps: min_fps = f
		avg_fps /= _fps_history.size()

		var node_count: int = Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		var phase := DayNight.get_phase()

		var player_cell_display := Vector2i.ZERO
		var terrain_h_display: int = 0
		var parent_name := "?"
		if PlayerController.player_body:
			var real_gpos := PlayerController.player_body.global_position + Vector2(0, PlayerController.player_real_y_offset)
			player_cell_display = _elevation_layers[0].local_to_map(real_gpos)
			terrain_h_display = TerrainManager.terrain_height_map.get(player_cell_display, 0)
			parent_name = PlayerController.player_body.get_parent().name

		perf_label.text = "FPS: %d (avg:%d min:%d)\nElev: %d (%s)\nCell: %s  Nodes: %d\nTime: %s" % [
			int(current_fps), int(avg_fps), int(min_fps),
			terrain_h_display, parent_name, str(player_cell_display),
			node_count, phase]

		_frame_count = 0
		_frame_time_accum = 0.0

func run_sort_validation() -> void:
	print("")
	print("=== SORT ORDER VALIDATION (F5) ===")

	var pass_count := 0
	var fail_count := 0

	for elev in range(1, 6):
		if elev >= _elevation_layers.size():
			break
		var layer: TileMapLayer = _elevation_layers[elev]
		var test_cell := Vector2i(-1, -1)
		for cell_key in TerrainManager.terrain_height_map:
			var c: Vector2i = cell_key as Vector2i
			var h: int = TerrainManager.terrain_height_map[c]
			if h == elev:
				test_cell = c
				break
		if test_cell == Vector2i(-1, -1):
			print("  [SKIP] No test cell at elev %d" % elev)
			continue

		var cell_local_y: float = layer.map_to_local(test_cell).y
		var own_tile_sort: float = layer.position.y + cell_local_y + 8.0 + layer.y_sort_origin
		var player_pinned_sort: float = layer.position.y + cell_local_y + 32.0 + 8.0 * elev

		var t1_diff := player_pinned_sort - own_tile_sort
		if t1_diff > 0:
			print("  [PASS] E%d: pinned player ahead of own tile by %.0f" % [elev, t1_diff])
			pass_count += 1
		else:
			print("  [FAIL] E%d: pinned player behind own tile by %.0f" % [elev, -t1_diff])
			fail_count += 1

		var south_cell := test_cell + Vector2i(0, 1)
		var south_local_y: float = layer.map_to_local(south_cell).y
		var south_tile_sort: float = layer.position.y + south_local_y + 8.0 + layer.y_sort_origin
		var t2_diff := player_pinned_sort - south_tile_sort
		if t2_diff >= 0:
			print("  [PASS] E%d: pinned player ahead of south tile by %.0f" % [elev, t2_diff])
			pass_count += 1
		else:
			print("  [FAIL] E%d: pinned player behind south tile by %.0f" % [elev, -t2_diff])
			fail_count += 1

	# E0 test
	var e0_layer: TileMapLayer = _elevation_layers[0]
	var e0_test := Vector2i(35, 30)
	var e0_local_y: float = e0_layer.map_to_local(e0_test).y
	var e0_tile_sort: float = e0_layer.position.y + e0_local_y + 8.0 + e0_layer.y_sort_origin
	var e0_player_sort: float = e0_layer.position.y + e0_local_y + 12.0
	var e0_diff := e0_player_sort - e0_tile_sort
	if e0_diff > 0:
		print("  [PASS] E0: pinned +12 player ahead of own tile (+8) by %.0f" % e0_diff)
		pass_count += 1
	else:
		print("  [FAIL] E0: pinned +12 player behind own tile (+8) by %.0f" % (-e0_diff))
		fail_count += 1

	var e0_south := e0_test + Vector2i(0, 1)
	var e0_south_local_y: float = e0_layer.map_to_local(e0_south).y
	var e0_south_sort: float = e0_layer.position.y + e0_south_local_y + 8.0 + e0_layer.y_sort_origin
	var e0_south_diff := e0_south_sort - e0_player_sort
	if e0_south_diff > 0:
		print("  [PASS] E0: south tile (+16) ahead of player (+12) by %.0f" % e0_south_diff)
		pass_count += 1
	else:
		print("  [FAIL] E0: south tile not ahead of player (diff=%.0f)" % e0_south_diff)
		fail_count += 1

	# === SPLIT CLIFF SORT VALIDATION ===
	# Find an E1 edge cell (split cliff) and verify sprite sort matches tile sort
	var split_test_cell := Vector2i(-1, -1)
	for cell_key in TerrainManager.terrain_height_map:
		var c: Vector2i = cell_key as Vector2i
		var h: int = TerrainManager.terrain_height_map[c]
		if h >= 1:
			# Check if this is an edge cell at level 1
			var is_edge := false
			for dir in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]:
				var nh: int = TerrainManager.terrain_height_map.get(c + dir, 0)
				if nh < 1:
					is_edge = true
					break
			if is_edge:
				split_test_cell = c
				break

	if split_test_cell != Vector2i(-1, -1):
		var e1_layer: TileMapLayer = _elevation_layers[1]
		var split_local_y: float = e1_layer.map_to_local(split_test_cell).y
		# Split sprites should sort at cell_local.y + 8 (same as any tile)
		var expected_sort: float = split_local_y + 8.0

		# TOP sprite sort: layer.pos.y + position.y = -8 + (cell.y + 8 + 8) = cell.y + 8
		var top_sort: float = e1_layer.position.y + (split_local_y + 8.0 + 8.0 * 1)
		var top_diff := absf(top_sort - expected_sort)
		if top_diff < 0.5:
			print("  [PASS] Split cliff TOP sort = %.0f (expected %.0f)" % [top_sort, expected_sort])
			pass_count += 1
		else:
			print("  [FAIL] Split cliff TOP sort = %.0f (expected %.0f, diff=%.0f)" % [top_sort, expected_sort, top_diff])
			fail_count += 1

		# FACE sprite sort: layer.pos.y + position.y = 0 + (cell.y + 8 + 0) = cell.y + 8
		var e0_face_layer: TileMapLayer = _elevation_layers[0]
		var face_sort: float = e0_face_layer.position.y + (split_local_y + 8.0 + 8.0 * 0)
		var face_diff := absf(face_sort - expected_sort)
		if face_diff < 0.5:
			print("  [PASS] Split cliff FACE sort = %.0f (expected %.0f)" % [face_sort, expected_sort])
			pass_count += 1
		else:
			print("  [FAIL] Split cliff FACE sort = %.0f (expected %.0f, diff=%.0f)" % [face_sort, expected_sort, face_diff])
			fail_count += 1

		# Player E0 at same cell should be AHEAD of both split sprites
		var player_at_split: float = e0_face_layer.position.y + split_local_y + 12.0
		var player_vs_split := player_at_split - expected_sort
		if player_vs_split > 0:
			print("  [PASS] E0 player at split cell ahead of cliff sprites by %.0f" % player_vs_split)
			pass_count += 1
		else:
			print("  [FAIL] E0 player at split cell behind cliff sprites by %.0f" % (-player_vs_split))
			fail_count += 1

		# Player E0 one row north should be BEHIND both split sprites
		var north_cell := split_test_cell + Vector2i(0, -1)
		var north_local_y: float = e0_face_layer.map_to_local(north_cell).y
		var player_north_sort: float = e0_face_layer.position.y + north_local_y + 12.0
		var north_vs_split := expected_sort - player_north_sort
		if north_vs_split > 0:
			print("  [PASS] E0 player north of split cell behind cliff sprites by %.0f" % north_vs_split)
			pass_count += 1
		else:
			print("  [FAIL] E0 player north of split cell ahead of cliff sprites by %.0f" % (-north_vs_split))
			fail_count += 1
	else:
		print("  [SKIP] No split cliff edge cell found for validation")

	print("\n  RESULTS: %d PASS, %d FAIL" % [pass_count, fail_count])
	if fail_count == 0:
		print("  All sort-order checks passed!")
	else:
		print("  %d failures — check sort formulas!" % fail_count)
	print("")
