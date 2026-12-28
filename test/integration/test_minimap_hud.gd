extends GutTest

const ProceduralRoomScript := preload("res://scripts/world/map_gen/procedural_room_controller.gd")

var _previous_room: Node
var _previous_player: Player
var _previous_run_active: bool
var _previous_pause_active: bool
var _previous_upgrade_active: bool
var _previous_overlay_active: bool
var _room: ProceduralRoomController
var _player: Player


func before_each() -> void:
	_previous_room = RunManager._current_room
	_previous_player = Hud._player
	_previous_run_active = RunManager._run_active
	_previous_pause_active = Hud._pause_menu_active
	_previous_upgrade_active = Hud._upgrade_menu_active
	_previous_overlay_active = Hud._overlay_active
	Hud._pause_menu_active = false
	Hud._upgrade_menu_active = false
	Hud._overlay_active = false
	_room = ProceduralRoomScript.new()
	_room.position = Vector2(500.0, 300.0)
	add_child_autofree(_room)
	_room.map_gen = MapGenerator.new(4, 3)
	_room.map_gen.grid = {
		Vector2i(0, 0): MapGenerator.DIR_RIGHT,
		Vector2i(1, 0): MapGenerator.DIR_LEFT,
	}
	_room.map_gen.start_cell = Vector2i(0, 0)
	_room.map_gen.finish_cell = Vector2i(1, 0)
	_room.map_gen.reward_cell = Vector2i(1, 0)
	_room.map_gen.reward_kind = "chest"
	_player = load("res://scenes/player/player.tscn").instantiate() as Player
	add_child_autofree(_player)
	_player.global_position = _room.to_global(Vector2(24.0, 24.0))
	RunManager._run_active = true
	RunManager._current_room = _room
	Hud._player = _player
	Hud._update_minimap()


func after_each() -> void:
	RunManager._current_room = _previous_room
	RunManager._run_active = _previous_run_active
	Hud._player = _previous_player
	Hud._pause_menu_active = _previous_pause_active
	Hud._upgrade_menu_active = _previous_upgrade_active
	Hud._overlay_active = _previous_overlay_active
	Hud._update_minimap()


func test_minimap_shows_for_procedural_room_and_tracks_cell_changes() -> void:
	var widget: MinimapWidget = Hud._minimap_widget
	Hud._process(0.016)
	assert_true(Hud.visible, "the HUD must stay visible with the active player")
	assert_true(widget.visible)
	var panel_rect := widget.get_global_rect()
	var viewport_rect := get_viewport().get_visible_rect()
	assert_true(panel_rect.position.x >= viewport_rect.position.x and panel_rect.end.x <= viewport_rect.end.x)
	assert_true(panel_rect.position.y >= viewport_rect.position.y and panel_rect.end.y <= viewport_rect.end.y)
	assert_almost_eq(panel_rect.end.x, viewport_rect.end.x - MinimapWidget.RIGHT_MARGIN, 0.1, "widget should sit 4 px from the right screen edge")
	assert_almost_eq(panel_rect.position.y, MinimapWidget.TOP_OFFSET, 0.1, "widget should sit 4 px from the top edge")
	assert_almost_eq(widget.size.x, MinimapWidget.PANEL_SIZE.x, 0.01)
	assert_almost_eq(widget.size.y, MinimapWidget.PANEL_SIZE.y, 0.01)
	var current_cells := _current_cells()
	assert_true(current_cells[Vector2i(0, 0)]["current"])

	_player.global_position = _room.to_global(Vector2(MapGenerator.CHUNK_W + 24.0, 24.0))
	Hud._update_minimap()
	current_cells = _current_cells()
	assert_false(current_cells[Vector2i(0, 0)]["current"])
	assert_true(current_cells[Vector2i(1, 0)]["current"])
	assert_eq(_room.get_minimap_snapshot()["visited_cells"], [Vector2i(0, 0), Vector2i(1, 0)])


func test_minimap_hides_in_menus_and_fixed_rooms() -> void:
	var widget: MinimapWidget = Hud._minimap_widget
	assert_true(widget.visible)

	Hud._pause_menu_active = true
	Hud._update_minimap()
	assert_false(widget.visible, "minimap should hide while pause menu is active")

	Hud._pause_menu_active = false
	Hud._update_minimap()
	assert_true(widget.visible, "minimap should reappear when pause menu closes")

	Hud._upgrade_menu_active = true
	Hud._update_minimap()
	assert_false(widget.visible, "minimap should hide while upgrade menu is active")

	Hud._upgrade_menu_active = false
	Hud._overlay_active = true
	Hud._update_minimap()
	assert_false(widget.visible, "minimap should hide while pickup overlay is active")

	Hud._overlay_active = false
	Hud._update_minimap()
	assert_true(widget.visible)

	var fixed_room := Node2D.new()
	add_child_autofree(fixed_room)
	RunManager._current_room = fixed_room
	Hud._update_minimap()
	assert_false(widget.visible)
	assert_true(widget.get_render_model()["cells"].is_empty())


func test_minimap_omits_reward_metadata_and_ignores_reward_changes() -> void:
	var widget: MinimapWidget = Hud._minimap_widget
	_room.map_gen.reward_kind = "mini_boss"
	_room.map_gen.reward_cleared = true
	Hud._update_minimap()
	var model := widget.get_render_model()
	assert_false(model.has("reward_kind"))
	assert_false(model.has("reward_cleared"))


func test_minimap_shows_during_procedural_room_startup_handoff() -> void:
	RunManager._run_active = false
	Hud._process(0.016)
	assert_true(Hud.visible)
	assert_true(Hud._minimap_widget.visible, "a live procedural room should bind before the run-active flag flips")


func _current_cells() -> Dictionary:
	var result: Dictionary = {}
	for item in Hud._minimap_widget.get_render_model()["cells"]:
		result[item["cell"]] = item
	return result
