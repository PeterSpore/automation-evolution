extends Node2D
## Hover diamond highlight and grid overlay for the map editor.

var hovered_cell: Vector2i = Vector2i(-1, -1)
var tile_map_ref: TileMapLayer = null
var active_tool: int = 0 # 0=paint, 1=erase, 2=height+, 3=height-, 4=eyedropper

const TOOL_COLORS := [
	Color(0.2, 0.8, 1.0, 0.8),  # paint = cyan
	Color(1.0, 0.3, 0.3, 0.8),  # erase = red
	Color(0.2, 1.0, 0.2, 0.8),  # height+ = green
	Color(1.0, 0.6, 0.2, 0.8),  # height- = orange
	Color(1.0, 1.0, 0.2, 0.8),  # eyedropper = yellow
]

var show_grid: bool = false

func _process(_delta: float) -> void:
	if tile_map_ref == null:
		return
	var world_pos := get_global_mouse_position()
	var new_cell := tile_map_ref.local_to_map(tile_map_ref.to_local(world_pos))
	if new_cell != hovered_cell:
		hovered_cell = new_cell
		queue_redraw()

func _draw() -> void:
	if tile_map_ref == null:
		return

	# Optional grid
	if show_grid:
		_draw_grid()

	# Hover highlight
	if hovered_cell.x < 0 or hovered_cell.y < 0:
		return
	if hovered_cell.x >= GameData.MAP_W or hovered_cell.y >= GameData.MAP_H:
		return

	var center := tile_map_ref.map_to_local(hovered_cell)
	var local_center := to_local(tile_map_ref.to_global(center))
	var hw := 16.0
	var hh := 8.0
	var points := PackedVector2Array([
		local_center + Vector2(0, -hh),
		local_center + Vector2(hw, 0),
		local_center + Vector2(0, hh),
		local_center + Vector2(-hw, 0),
		local_center + Vector2(0, -hh),
	])

	var color: Color = TOOL_COLORS[active_tool] if active_tool < TOOL_COLORS.size() else Color.WHITE
	draw_polyline(points, color, 2.0)

	# Fill with semi-transparent
	var fill_color := Color(color.r, color.g, color.b, 0.15)
	var fill_points := PackedVector2Array([
		local_center + Vector2(0, -hh),
		local_center + Vector2(hw, 0),
		local_center + Vector2(0, hh),
		local_center + Vector2(-hw, 0),
	])
	draw_colored_polygon(fill_points, fill_color)

func _draw_grid() -> void:
	var grid_color := Color(1.0, 1.0, 1.0, 0.08)
	# Draw visible grid lines (limited to avoid overdraw)
	var cam := get_viewport().get_camera_2d()
	if cam == null:
		return
	var vp_size := get_viewport_rect().size / cam.zoom
	var cam_pos := cam.global_position
	var margin := 10
	var center_cell := tile_map_ref.local_to_map(tile_map_ref.to_local(cam_pos))
	var range_cells := int(vp_size.x / 16.0) + margin

	for gx in range(maxi(0, center_cell.x - range_cells), mini(GameData.MAP_W, center_cell.x + range_cells)):
		for gy in range(maxi(0, center_cell.y - range_cells), mini(GameData.MAP_H, center_cell.y + range_cells)):
			var c := tile_map_ref.map_to_local(Vector2i(gx, gy))
			var lc := to_local(tile_map_ref.to_global(c))
			var hw := 16.0
			var hh := 8.0
			var pts := PackedVector2Array([
				lc + Vector2(0, -hh), lc + Vector2(hw, 0),
				lc + Vector2(0, hh), lc + Vector2(-hw, 0),
				lc + Vector2(0, -hh),
			])
			draw_polyline(pts, grid_color, 1.0)
