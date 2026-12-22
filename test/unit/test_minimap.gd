extends GutTest

const ProceduralRoomScript := preload("res://scripts/world/map_gen/procedural_room_controller.gd")
const MinimapWidgetScript := preload("res://scripts/ui/minimap_widget.gd")


func test_room_maps_world_positions_through_offset_and_rotated_transforms() -> void:
	var room := ProceduralRoomScript.new()
	room.position = Vector2(480.0, 240.0)
	room.rotation = 0.25
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.grid = {
		Vector2i(0, 0): MapGenerator.DIR_RIGHT,
		Vector2i(1, 0): MapGenerator.DIR_LEFT | MapGenerator.DIR_DOWN,
		Vector2i(1, 1): MapGenerator.DIR_UP | MapGenerator.DIR_LEFT,
	}
	var target_local := Vector2(MapGenerator.CHUNK_W + 120.0, MapGenerator.CHUNK_H + 80.0)
	var target_world := room.to_global(target_local)
	assert_eq(room.world_position_to_cell(target_world), Vector2i(1, 1))
	assert_eq(room.world_position_to_cell(room.to_global(Vector2(415.9, 319.9))), Vector2i(0, 0))
	assert_eq(room.world_position_to_cell(room.to_global(Vector2(416.0, 0.0))), Vector2i(1, 0))
	assert_eq(room.world_position_to_cell(room.to_global(Vector2(2.0 * MapGenerator.CHUNK_W, 0.0))), Vector2i(-1, -1), "empty cells are not reported")
	assert_eq(room.world_position_to_cell(room.to_global(Vector2(4.0 * MapGenerator.CHUNK_W, 0.0))), Vector2i(-1, -1), "right edge is outside the map")
	room.free()


func test_room_minimap_snapshot_copies_map_metadata_and_player_cell() -> void:
	var room := ProceduralRoomScript.new()
	room.position = Vector2(500.0, 300.0)
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.grid = {
		Vector2i(0, 0): MapGenerator.DIR_RIGHT,
		Vector2i(1, 0): MapGenerator.DIR_LEFT,
	}
	room.map_gen.start_cell = Vector2i(0, 0)
	room.map_gen.finish_cell = Vector2i(1, 0)
	room.map_gen.reward_cell = Vector2i(1, 0)
	room.map_gen.reward_kind = "mini_boss"
	room.map_gen.reward_cleared = true
	room.mark_cell_visited(Vector2i(0, 0))
	room.mark_cell_visited(Vector2i(1, 0))
	var world_position := room.to_global(Vector2(MapGenerator.CHUNK_W + 20.0, 20.0))
	var snapshot := room.get_minimap_snapshot(world_position)
	assert_eq(snapshot["grid_w"], 4)
	assert_eq(snapshot["grid_h"], 3)
	assert_eq(snapshot["current_cell"], Vector2i(1, 0))
	assert_eq(snapshot["start_cell"], Vector2i(0, 0))
	assert_eq(snapshot["finish_cell"], Vector2i(1, 0))
	assert_eq(snapshot["reward_cell"], Vector2i(1, 0))
	assert_eq(snapshot["reward_kind"], "mini_boss")
	assert_true(snapshot["reward_cleared"])
	assert_eq(snapshot["visited_cells"], [Vector2i(0, 0), Vector2i(1, 0)])
	assert_eq(snapshot["exits"], {
		Vector2i(0, 0): MapGenerator.DIR_RIGHT,
		Vector2i(1, 0): MapGenerator.DIR_LEFT,
	})
	snapshot["cells"][Vector2i(0, 0)] = 0
	snapshot["exits"][Vector2i(0, 0)] = 0
	snapshot["visited_cells"].clear()
	assert_eq(room.map_gen.grid[Vector2i(0, 0)], MapGenerator.DIR_RIGHT, "snapshot must not mutate generated map data")
	assert_eq(room.visited_cells[Vector2i(0, 0)], true, "snapshot must not mutate room discovery state")
	assert_eq(room.get_minimap_snapshot(Vector2(-1.0, -1.0))["current_cell"], Vector2i(-1, -1))
	room.free()


func test_room_visit_tracking_marks_entry_and_new_cells_once() -> void:
	var room := ProceduralRoomScript.new()
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.grid = {
		Vector2i(0, 0): MapGenerator.DIR_RIGHT,
		Vector2i(1, 0): MapGenerator.DIR_LEFT | MapGenerator.DIR_DOWN,
		Vector2i(1, 1): MapGenerator.DIR_UP,
	}
	assert_true(room.mark_cell_visited(Vector2i(0, 0)), "the entry room is marked visited")
	assert_false(room.mark_cell_visited(Vector2i(0, 0)), "revisiting a cell must not duplicate discovery")
	assert_true(room.mark_cell_visited(Vector2i(1, 0)), "entering another generated cell reveals it")
	assert_false(room.mark_cell_visited(Vector2i(2, 0)), "a cell outside the generated map cannot be visited")
	assert_eq(room.get_minimap_snapshot()["visited_cells"], [Vector2i(0, 0), Vector2i(1, 0)])
	room.free()


func test_empty_room_has_no_minimap_snapshot() -> void:
	var room := ProceduralRoomScript.new()
	assert_true(room.get_minimap_snapshot().is_empty())
	room.free()


func test_widget_builds_repeatable_visited_nodes_links_and_stubs() -> void:
	var widget := MinimapWidgetScript.new()
	add_child_autofree(widget)
	var snapshot := _sample_snapshot()
	widget.set_map_data(snapshot)
	var first := widget.get_render_model(MinimapWidget.PANEL_SIZE)
	var second := widget.get_render_model(MinimapWidget.PANEL_SIZE)
	assert_eq(first, second, "the render model should be deterministic")
	assert_false(first.has("reward_kind"), "reward metadata must not be exposed in the render model")
	assert_false(first.has("reward_cleared"), "reward state must not be exposed in the render model")
	assert_eq(first["cells"].size(), 2, "only visited rooms should be rendered")
	assert_eq(first["links"].size(), 1, "adjacent visited rooms should share one link")
	assert_eq(first["stubs"].size(), 1, "exit toward unvisited neighbor should be a stub")
	var by_cell: Dictionary = {}
	for cell in first["cells"]:
		assert_false(cell.has("role"), "role markers must be removed from rendered cells")
		by_cell[cell["cell"]] = cell
	assert_true(by_cell.has(Vector2i(0, 0)))
	assert_true(by_cell.has(Vector2i(1, 0)))
	assert_false(by_cell.has(Vector2i(1, 1)), "unvisited neighbor must not be drawn")
	assert_false(by_cell[Vector2i(0, 0)]["current"])
	assert_true(by_cell[Vector2i(1, 0)]["current"])
	assert_eq(first["links"][0]["from"], Vector2i(0, 0))
	assert_eq(first["links"][0]["to"], Vector2i(1, 0))
	assert_eq(first["stubs"][0]["from"], Vector2i(1, 0))
	assert_eq(first["stubs"][0]["dir"], MinimapWidget.DIR_DOWN)
	snapshot["visited_cells"].append(Vector2i(1, 1))
	assert_eq(widget.get_render_model()["cells"].size(), 2, "widget data is copied on assignment")


func test_widget_revisit_and_unvisited_filtering_stay_clean() -> void:
	var widget := MinimapWidgetScript.new()
	add_child_autofree(widget)
	var snapshot := _sample_snapshot()
	snapshot["visited_cells"] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 0)]
	widget.set_map_data(snapshot)
	var model := widget.get_render_model(MinimapWidget.PANEL_SIZE)
	assert_eq(model["cells"].size(), 2, "revisited cells must not produce duplicate nodes")
	assert_eq(model["links"].size(), 1, "revisited cells must not produce duplicate links")
	assert_eq(model["stubs"].size(), 1)

	snapshot["visited_cells"] = [Vector2i(0, 0)]
	snapshot["current_cell"] = Vector2i(0, 0)
	widget.set_map_data(snapshot)
	model = widget.get_render_model(MinimapWidget.PANEL_SIZE)
	assert_eq(model["cells"].size(), 1, "unvisited cells remain hidden")
	assert_eq(model["links"].size(), 0, "no link without a second visited neighbor")
	assert_eq(model["stubs"].size(), 1, "open exit from entry room renders as a stub")
	assert_eq(model["stubs"][0]["dir"], MinimapWidget.DIR_RIGHT)


func test_widget_fits_map_nodes_links_and_stubs_inside_panel_when_resized() -> void:
	var widget := MinimapWidgetScript.new()
	add_child_autofree(widget)
	widget.set_map_data(_sample_snapshot())
	for panel_size in [MinimapWidget.PANEL_SIZE, Vector2(120.0, 96.0)]:
		var model := widget.get_render_model(panel_size)
		assert_eq(model["panel_size"], panel_size)
		for item in model["cells"]:
			var rect: Rect2 = item["rect"]
			assert_true(rect.position.x >= 0.0 and rect.end.x <= panel_size.x)
			assert_true(rect.position.y >= 0.0 and rect.end.y <= panel_size.y)
		for stub in model["stubs"]:
			var start: Vector2 = stub["start"]
			var end: Vector2 = stub["end"]
			assert_true(start.x >= 0.0 and start.x <= panel_size.x)
			assert_true(start.y >= 0.0 and start.y <= panel_size.y)
			assert_true(end.x >= 0.0 and end.x <= panel_size.x)
			assert_true(end.y >= 0.0 and end.y <= panel_size.y)
	assert_true(widget.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert_eq(widget.anchors_preset, Control.PRESET_TOP_RIGHT)
	assert_almost_eq(widget.offset_top, MinimapWidget.TOP_OFFSET, 0.01)
	assert_almost_eq(widget.offset_right, -MinimapWidget.RIGHT_MARGIN, 0.01)


func test_widget_hides_when_snapshot_is_empty() -> void:
	var widget := MinimapWidgetScript.new()
	add_child_autofree(widget)
	widget.set_map_data(_sample_snapshot())
	assert_true(widget.visible)
	var empty_visited := _sample_snapshot()
	empty_visited["visited_cells"] = []
	widget.set_map_data(empty_visited)
	assert_false(widget.visible)
	assert_true(widget.get_render_model()["cells"].is_empty())
	widget.set_map_data({})
	assert_false(widget.visible)
	assert_true(widget.get_render_model()["cells"].is_empty())


func _sample_snapshot() -> Dictionary:
	return {
		"grid_w": 4,
		"grid_h": 3,
		"cells": {
			Vector2i(0, 0): MapGenerator.DIR_RIGHT,
			Vector2i(1, 0): MapGenerator.DIR_LEFT | MapGenerator.DIR_DOWN,
			Vector2i(1, 1): MapGenerator.DIR_UP,
		},
		"exits": {
			Vector2i(0, 0): MapGenerator.DIR_RIGHT,
			Vector2i(1, 0): MapGenerator.DIR_LEFT | MapGenerator.DIR_DOWN,
			Vector2i(1, 1): MapGenerator.DIR_UP,
		},
		"visited_cells": [Vector2i(0, 0), Vector2i(1, 0)],
		"start_cell": Vector2i(0, 0),
		"finish_cell": Vector2i(1, 1),
		"reward_cell": Vector2i(1, 0),
		"reward_kind": "chest",
		"reward_cleared": false,
		"current_cell": Vector2i(1, 0),
	}
