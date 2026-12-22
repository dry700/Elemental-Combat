class_name MinimapWidget
extends Control
## Compact, non-interactive visited-room graph for one procedural layout.

const PANEL_SIZE := Vector2(188.0, 118.0)
const TOP_OFFSET := 12.0
const RIGHT_MARGIN := 10.0
const PANEL_PADDING_X := 10.0
const PANEL_HEADER_HEIGHT := 18.0
const PANEL_PADDING_BOTTOM := 10.0
const PANEL_COLOR := Color(0.035, 0.045, 0.065, 0.90)
const PANEL_BORDER := Color(0.48, 0.58, 0.70, 0.85)
const TITLE_COLOR := Color(0.86, 0.90, 0.96, 0.95)
const LINK_COLOR := Color(0.72, 0.80, 0.90, 0.95)
const STUB_COLOR := Color(0.72, 0.80, 0.90, 0.92)
const CELL_COLOR := Color(0.20, 0.25, 0.32, 0.98)
const CELL_BORDER := Color(0.52, 0.60, 0.70, 0.95)
const CURRENT_FILL_COLOR := Color(0.30, 0.38, 0.48, 1.0)
const CURRENT_COLOR := Color(0.96, 0.98, 1.0, 1.0)
const CURRENT_MARKER_OUTLINE := Color(0.03, 0.04, 0.06, 1.0)
const CELL_STRIDE := Vector2(36.0, 26.0)
const NODE_SIZE_RATIO := 0.58
const STUB_GAP_RATIO := 0.58
const DIR_UP := 1
const DIR_RIGHT := 2
const DIR_DOWN := 4
const DIR_LEFT := 8
const DIR_OFFSETS := {
	DIR_UP: Vector2i.UP,
	DIR_RIGHT: Vector2i.RIGHT,
	DIR_DOWN: Vector2i.DOWN,
	DIR_LEFT: Vector2i.LEFT,
}

var _map_data: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_TOP_RIGHT)
	custom_minimum_size = PANEL_SIZE
	offset_left = -PANEL_SIZE.x - RIGHT_MARGIN
	offset_right = -RIGHT_MARGIN
	offset_top = TOP_OFFSET
	offset_bottom = TOP_OFFSET + PANEL_SIZE.y
	visible = false


func set_map_data(snapshot: Dictionary) -> void:
	_map_data = snapshot.duplicate(true)
	var has_visited := not _extract_visited_exits().is_empty()
	visible = not _map_data.is_empty() and has_visited
	queue_redraw()


func _extract_visited_exits() -> Dictionary:
	var result: Dictionary = {}
	var raw_exits: Dictionary = _map_data.get("exits", _map_data.get("cells", {}))
	if raw_exits.is_empty():
		return result
	if _map_data.has("visited_cells"):
		for cell in _map_data["visited_cells"]:
			if cell is Vector2i and raw_exits.has(cell):
				result[cell] = int(raw_exits[cell])
		return result
	for cell in raw_exits:
		if cell is Vector2i:
			result[cell] = int(raw_exits[cell])
	return result


func get_render_model(panel_size: Vector2 = size) -> Dictionary:
	var visited_exits := _extract_visited_exits()
	var grid_w := int(_map_data.get("grid_w", 0))
	var grid_h := int(_map_data.get("grid_h", 0))
	if visited_exits.is_empty() or grid_w <= 0 or grid_h <= 0:
		return {"cells": [], "links": [], "stubs": [], "panel_size": panel_size}

	var top_inset := minf(PANEL_HEADER_HEIGHT, panel_size.y * 0.25)
	var side_inset := minf(PANEL_PADDING_X, panel_size.x * 0.12)
	var bottom_inset := minf(PANEL_PADDING_BOTTOM, panel_size.y * 0.12)
	var map_area := Rect2(
		side_inset,
		top_inset,
		maxf(panel_size.x - side_inset * 2.0, 1.0),
		maxf(panel_size.y - top_inset - bottom_inset, 1.0)
	)
	var scale := maxf(0.0, minf(map_area.size.x / (grid_w * CELL_STRIDE.x), map_area.size.y / (grid_h * CELL_STRIDE.y)))
	var stride := CELL_STRIDE * scale
	var node_size := stride * NODE_SIZE_RATIO
	var content_size := Vector2(grid_w * stride.x, grid_h * stride.y)
	var origin := map_area.position + (map_area.size - content_size) * 0.5
	var current_cell: Vector2i = _map_data.get("current_cell", Vector2i(-1, -1))

	var cell_rects: Dictionary = {}
	var rendered_cells: Array[Dictionary] = []
	for y in range(grid_h):
		for x in range(grid_w):
			var cell := Vector2i(x, y)
			if not visited_exits.has(cell):
				continue
			var slot_center := origin + Vector2((x + 0.5) * stride.x, (y + 0.5) * stride.y)
			var cell_rect := Rect2(slot_center - node_size * 0.5, node_size)
			cell_rects[cell] = cell_rect
			rendered_cells.append({
				"cell": cell,
				"mask": int(visited_exits[cell]),
				"rect": cell_rect,
				"current": cell == current_cell,
			})

	var links: Array[Dictionary] = []
	var stubs: Array[Dictionary] = []
	var seen_links: Dictionary = {}
	var gap := stride - node_size
	var stub_len_h := maxf(3.0, gap.x * STUB_GAP_RATIO)
	var stub_len_v := maxf(3.0, gap.y * STUB_GAP_RATIO)
	for item in rendered_cells:
		var cell: Vector2i = item["cell"]
		var mask := int(item["mask"])
		var cell_rect: Rect2 = item["rect"]
		for direction in [DIR_UP, DIR_RIGHT, DIR_DOWN, DIR_LEFT]:
			if (mask & direction) == 0:
				continue
			var offset: Vector2i = DIR_OFFSETS[direction]
			var neighbor := cell + offset
			if cell_rects.has(neighbor):
				var link_key := "%d,%d->%d,%d" % [
					mini(cell.x, neighbor.x) if cell.y == neighbor.y else (cell.x if cell.y < neighbor.y else neighbor.x),
					mini(cell.y, neighbor.y),
					maxi(cell.x, neighbor.x) if cell.y == neighbor.y else (neighbor.x if cell.y < neighbor.y else cell.x),
					maxi(cell.y, neighbor.y),
				]
				if seen_links.has(link_key):
					continue
				seen_links[link_key] = true
				var neighbor_rect: Rect2 = cell_rects[neighbor]
				links.append({
					"from": cell,
					"to": neighbor,
					"start": _edge_point(cell_rect, direction),
					"end": _edge_point(neighbor_rect, _opposite_dir(direction)),
				})
			else:
				var start := _edge_point(cell_rect, direction)
				var stub_len := stub_len_h if offset.x != 0 else stub_len_v
				var raw_end := start + Vector2(offset) * stub_len
				var clamped_end := Vector2(
					clampf(raw_end.x, 2.0, maxf(panel_size.x - 2.0, 2.0)),
					clampf(raw_end.y, 2.0, maxf(panel_size.y - 2.0, 2.0))
				)
				stubs.append({
					"from": cell,
					"dir": direction,
					"start": start,
					"end": clamped_end,
				})

	return {
		"cells": rendered_cells,
		"links": links,
		"stubs": stubs,
		"panel_size": panel_size,
	}


func _edge_point(rect: Rect2, direction: int) -> Vector2:
	var center := rect.get_center()
	match direction:
		DIR_UP:
			return Vector2(center.x, rect.position.y)
		DIR_RIGHT:
			return Vector2(rect.end.x, center.y)
		DIR_DOWN:
			return Vector2(center.x, rect.end.y)
		DIR_LEFT:
			return Vector2(rect.position.x, center.y)
	return center


func _opposite_dir(direction: int) -> int:
	match direction:
		DIR_UP:
			return DIR_DOWN
		DIR_RIGHT:
			return DIR_LEFT
		DIR_DOWN:
			return DIR_UP
		DIR_LEFT:
			return DIR_RIGHT
	return 0


func _draw() -> void:
	if _map_data.is_empty():
		return
	var model := get_render_model(size)
	if (model["cells"] as Array).is_empty():
		return
	var bounds := Rect2(Vector2.ZERO, size)
	draw_rect(bounds, PANEL_COLOR, true)
	draw_rect(bounds, PANEL_BORDER, false, 1.0)
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(PANEL_PADDING_X, 13.0), "MAP", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9, TITLE_COLOR)

	# Full solid links between adjacent visited rooms.
	for link in model["links"]:
		draw_line(link["start"], link["end"], LINK_COLOR, 2.0, false)

	# Short open stubs toward unvisited neighbors (distinct shape/style from solid links).
	for stub in model["stubs"]:
		var start: Vector2 = stub["start"]
		var end: Vector2 = stub["end"]
		var seg_end := start.lerp(end, 0.70)
		draw_line(start, seg_end, STUB_COLOR, 2.0, false)
		draw_line(start.lerp(end, 0.88), end, STUB_COLOR, 2.0, false)

	for item in model["cells"]:
		var rect: Rect2 = item["rect"]
		var is_current := bool(item["current"])
		draw_rect(rect, CURRENT_FILL_COLOR if is_current else CELL_COLOR, true)
		draw_rect(rect, CURRENT_COLOR if is_current else CELL_BORDER, false, 1.0)
		if is_current:
			draw_rect(rect.grow(2.0), CURRENT_COLOR, false, 1.5)
			var center := rect.get_center()
			var r := maxf(2.5, minf(rect.size.x, rect.size.y) * 0.28)
			var diamond := PackedVector2Array([
				center + Vector2(0.0, -r),
				center + Vector2(r, 0.0),
				center + Vector2(0.0, r),
				center + Vector2(-r, 0.0),
			])
			draw_colored_polygon(diamond, CURRENT_COLOR)
			var outline := diamond.duplicate()
			outline.append(diamond[0])
			draw_polyline(outline, CURRENT_MARKER_OUTLINE, 1.0, false)
