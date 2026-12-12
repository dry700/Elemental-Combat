extends GutTest

const START_ROOM_PATH := "res://scenes/world/rooms/start_room.tscn"
const PLAYER_PATH := "res://scenes/player/player.tscn"
const SaveTestIsolation := preload("res://test/helpers/save_test_isolation.gd")
const StartRoomScript := preload("res://scripts/world/start_room.gd")
const LoadoutStationScript := preload("res://scripts/items/loadout_station.gd")

var _original_save_path: String


func before_all() -> void:
	_original_save_path = SaveManager._save_path


func after_all() -> void:
	SaveTestIsolation.restore(_original_save_path)


func before_each() -> void:
	SaveTestIsolation.isolate()
	RunManager.loadout_rolled = false
	RunManager._run_active = false
	RunManager._current_index = -1
	RunManager._sequence = []
	RunManager._current_room = null
	RunManager._player = null


func after_each() -> void:
	RunManager.loadout_rolled = false
	RunManager._run_active = false
	RunManager.set_process(false)
	RunManager._current_index = -1
	RunManager._sequence = []
	RunManager._current_room = null
	RunManager._player = null


func test_start_room_has_boundaries_station_gate_and_locked_exit() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", true)
	add_child_autofree(room)
	assert_eq(RunManager.get_room_effect_parent(room), room)

	for boundary_name in ["BoundaryLeft", "BoundaryRight"]:
		var boundary := room.get_node(boundary_name) as StaticBody2D
		assert_not_null(boundary)
		var shape := (boundary.get_node("CollisionShape2D") as CollisionShape2D).shape as RectangleShape2D
		assert_gte(shape.size.y, 400.0)
		assert_ne(boundary.collision_layer & 1, 0)
		assert_true(boundary.is_in_group("unclimbable_walls"))

	assert_not_null(room.get_node_or_null("LoadoutStation"))
	assert_not_null(room.get_node_or_null("Gate"))
	var exit_node := room.get_node("Exit") as RoomExit
	assert_true(exit_node.locked)
	assert_lt(absf(exit_node.position.x), 225.0)


func test_room_effect_parent_uses_active_room_for_player_level_sources() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", false)
	add_child_autofree(room)
	var source := Node2D.new()
	add_child_autofree(source)

	RunManager._run_active = true
	RunManager._current_room = room
	assert_eq(RunManager.get_room_effect_parent(source), room)


func test_reaction_projectiles_are_parented_to_their_room() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", false)
	add_child_autofree(room)
	var combatant := ElementalCombatant.new()
	room.add_child(combatant)

	combatant._spawn_ore_surge_fragments(Elements.KIM, 1, null)

	var fragments: Array[Projectile] = []
	for child in room.get_children():
		if child is Projectile:
			fragments.append(child)
	assert_eq(fragments.size(), 6)
	for fragment in fragments:
		assert_eq(fragment.get_parent(), room)


func test_completed_variant_removes_tutorial_and_short_layout_unlocks_after_roll() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", false)
	add_child_autofree(room)

	assert_null(room.get_node_or_null("TutorialSection"))
	assert_null(room.get_node_or_null("Gate"))
	assert_false((room.get_node("CanvasLayer/StageLabel") as Label).visible)
	assert_false((room.get_node("CanvasLayer/HelperLabel") as Label).visible)
	assert_null(room.get("_player_prompt_label"))
	var exit_node := room.get_node("Exit") as RoomExit
	assert_true(exit_node.locked)

	var station: Node2D = room.get_node("LoadoutStation") as Node2D
	var player := load(PLAYER_PATH).instantiate() as Player
	room.add_child(player)
	player.position = station.position
	station.set("_player_in_range", player)
	assert_true(station.call("request_use"))
	assert_true(RunManager.loadout_rolled)
	assert_false(exit_node.locked)
	assert_false(station.call("request_use"), "a second use is rejected")


func test_tutorial_roll_enables_dummies_and_two_distinct_reactions_unlock_exit() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", true)
	add_child_autofree(room)

	var station: Node2D = room.get_node("LoadoutStation") as Node2D
	var exit_node := room.get_node("Exit") as RoomExit
	var player := load(PLAYER_PATH).instantiate() as Player
	room.add_child(player)
	player.position = station.position
	station.set("_player_in_range", player)
	assert_true(station.call("request_use"))
	assert_true(exit_node.locked)
	var dummies: Array = room.get("_dummies")
	assert_eq(dummies.size(), 2)
	assert_false(dummies[0].enemy_stats != null)

	room.call("_on_dummy_reaction", 1, [Elements.HOA, Elements.KIM], dummies[0])
	assert_true(exit_node.locked)
	room.call("_on_dummy_reaction", 1, [Elements.HOA, Elements.KIM], dummies[1])
	assert_false(exit_node.locked)
	room.call("_on_dummy_reaction", 1, [Elements.HOA, Elements.KIM], dummies[1])
	assert_false(exit_node.locked)


func test_roll_fills_slots_clears_state_and_resets_weapon_runes() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", false)
	add_child_autofree(room)

	var station: Node2D = room.get_node("LoadoutStation") as Node2D
	var player := load(PLAYER_PATH).instantiate() as Player
	room.add_child(player)
	player._skill_cooldowns["old"] = 10.0
	player._skill_energy["old"] = 50.0
	player.weapon_rune = RuneData.new()
	player.secondary_weapon_rune = RuneData.new()
	station.set("_player_in_range", player)

	assert_true(station.call("request_use"))
	assert_not_null(player.weapon)
	assert_not_null(player.secondary_weapon)
	assert_not_null(player.skill_1)
	assert_not_null(player.skill_2)
	assert_true(player._skill_cooldowns.is_empty())
	assert_true(player._skill_energy.is_empty())
	assert_null(player.weapon_rune)
	assert_null(player.secondary_weapon_rune)


func test_debug_tutorial_stage_sets_roll_and_exit_state() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", true)
	add_child_autofree(room)

	room.call("debug_set_tutorial_stage", 2)
	var exit_node := room.get_node("Exit") as RoomExit
	assert_false(exit_node.locked)
	assert_eq(room.get("_stage_index"), 2)
	assert_true(room.get("_tutorial_completed"))

	room.call("debug_set_tutorial_stage", 0)
	assert_true(exit_node.locked)
	assert_eq(room.get("_stage_index"), 0)


func test_death_in_start_room_respawns_without_recording_a_loss() -> void:
	var room: Node2D = load(START_ROOM_PATH).instantiate() as Node2D
	room.set("tutorial_required_override", true)
	add_child_autofree(room)
	var player := load(PLAYER_PATH).instantiate() as Player
	room.add_child(player)

	RunManager._player = player
	RunManager._current_room = room
	RunManager._sequence = [RunManager.START_ROOM_SCENE_PATH, RunManager.ROOM_SCENE_PATHS[0]]
	RunManager._current_index = 0
	RunManager._run_active = true
	player.current_health = 0.0
	player._is_dead = true
	player.hurtbox.invulnerable = true

	RunManager._on_player_died()

	assert_true(RunManager._run_active)
	assert_eq(player.current_health, player.max_health)
	assert_false(player._is_dead)
	assert_false(player.hurtbox.invulnerable)
	assert_eq(player.global_position, room.get_player_spawn_position())
	assert_true(SaveManager.get_run_history().is_empty())


func test_fresh_run_starts_with_start_room() -> void:
	var room_container := Node2D.new()
	add_child_autofree(room_container)
	var player := load(PLAYER_PATH).instantiate() as Player
	add_child_autofree(player)

	RunManager.loop = 4
	RunManager._continue_loop = false
	RunManager.debug_tutorial_override = false
	RunManager.start_run(room_container, player)

	assert_eq(RunManager._sequence[0], RunManager.START_ROOM_SCENE_PATH)
	assert_eq(RunManager._current_room.scene_file_path, RunManager.START_ROOM_SCENE_PATH)
	assert_eq(RunManager.loop, 1)

	RunManager._run_active = false
	RunManager.set_process(false)
	SaveManager.clear_in_progress_run()


func test_resume_after_loadout_roll_reopens_tutorial_with_gate_open_and_stage_zero() -> void:
	var room_container := Node2D.new()
	add_child_autofree(room_container)
	var player := load(PLAYER_PATH).instantiate() as Player
	add_child_autofree(player)
	RunManager._room_container = room_container
	RunManager._player = player
	RunManager._run_active = true

	RunManager._resume_from_save({
		"sequence": [RunManager.START_ROOM_SCENE_PATH, RunManager.ROOM_SCENE_PATHS[0]],
		"current_index": 0,
		"elapsed_sec": 12.0,
		"player": {"current_health": player.max_health},
		"loadout_rolled": true,
	})
	await get_tree().process_frame

	var resumed_room := RunManager._current_room as Node2D
	assert_eq(resumed_room.scene_file_path, RunManager.START_ROOM_SCENE_PATH)
	assert_true(RunManager.loadout_rolled)
	assert_null(resumed_room.get_node_or_null("Gate"))
	var station := resumed_room.get_node("LoadoutStation")
	assert_true(station.get("_used"))
	assert_eq(resumed_room.get("_stage_index"), 0)
	assert_false(resumed_room.get("_tutorial_completed"))
	var dummies: Array = resumed_room.get("_dummies")
	assert_eq(dummies.size(), 2)
	assert_true(dummies[0].visible)
	assert_true((resumed_room.get_node("Exit") as RoomExit).locked)


func test_legacy_start_room_save_defaults_to_unrolled_state() -> void:
	var room_container := Node2D.new()
	add_child_autofree(room_container)
	var player := load(PLAYER_PATH).instantiate() as Player
	add_child_autofree(player)
	RunManager._room_container = room_container
	RunManager._player = player
	RunManager._run_active = true

	RunManager._resume_from_save({
		"sequence": [RunManager.START_ROOM_SCENE_PATH, RunManager.ROOM_SCENE_PATHS[0]],
		"current_index": 0,
		"elapsed_sec": 12.0,
		"player": {"current_health": player.max_health},
	})

	var resumed_room := RunManager._current_room as Node2D
	assert_false(RunManager.loadout_rolled)
	assert_not_null(resumed_room.get_node_or_null("Gate"))
	assert_false(resumed_room.get_node("LoadoutStation").get("_used"))
	assert_true((resumed_room.get_node("Exit") as RoomExit).locked)
