extends GutTest

const CHUNK_DIR := "res://scenes/world/chunks"
const ChunkCatalogueScript := preload("res://scripts/world/map_gen/chunk_catalogue.gd")
const ProceduralRoomScript := preload("res://scripts/world/map_gen/procedural_room_controller.gd")


func test_reward_kind_roll_is_seeded_and_respects_the_distribution() -> void:
	var counts := [0, 0, 0, 0]
	for seed_value in range(2000):
		var first_rng := RandomNumberGenerator.new()
		first_rng.seed = seed_value
		var second_rng := RandomNumberGenerator.new()
		second_rng.seed = seed_value
		var kind := MapGenerator.roll_reward_kind(first_rng)

		assert_eq(kind, MapGenerator.roll_reward_kind(second_rng), "seed %d should repeat the same reward kind" % seed_value)
		assert_true(kind >= 0 and kind < counts.size())
		counts[kind] += 1
		assert_true(MapGenerator.is_valid_reward_kind(MapGenerator.reward_kind_name(kind)))

	assert_true(counts[MapGenerator.RewardKind.SMALL_CACHE] >= 850)
	assert_true(counts[MapGenerator.RewardKind.SMALL_CACHE] <= 1150)
	assert_true(counts[MapGenerator.RewardKind.BIG_CACHE] >= 450)
	assert_true(counts[MapGenerator.RewardKind.BIG_CACHE] <= 750)
	assert_true(counts[MapGenerator.RewardKind.MINI_BOSS] >= 125)
	assert_true(counts[MapGenerator.RewardKind.MINI_BOSS] <= 275)
	assert_true(counts[MapGenerator.RewardKind.SWARM] >= 125)
	assert_true(counts[MapGenerator.RewardKind.SWARM] <= 275)


func test_reward_kind_and_state_validators_reject_unknown_values() -> void:
	for kind in MapGenerator.REWARD_KIND_NAMES:
		assert_true(MapGenerator.is_valid_reward_kind(kind))
	for state in MapGenerator.REWARD_STATE_NAMES:
		assert_true(MapGenerator.is_valid_reward_state(state))

	assert_false(MapGenerator.is_valid_reward_kind("chest"))
	assert_false(MapGenerator.is_valid_reward_kind(3))
	assert_false(MapGenerator.is_valid_reward_state("claimed"))
	assert_false(MapGenerator.is_valid_reward_state(null))


func test_reward_payload_validator_checks_runes_and_claim_flags() -> void:
	var valid := _valid_reward_payload()
	assert_true(MapGenerator.is_valid_reward_payload(valid))

	var negative_qi := valid.duplicate(true)
	negative_qi["qi_amount"] = -1.0
	assert_false(MapGenerator.is_valid_reward_payload(negative_qi))

	var malformed_rune := valid.duplicate(true)
	malformed_rune["runes"][0]["rune"]["target"] = 10
	assert_false(MapGenerator.is_valid_reward_payload(malformed_rune))

	var unknown_claim := valid.duplicate(true)
	unknown_claim["claimed_rune_ids"] = ["missing"]
	assert_false(MapGenerator.is_valid_reward_payload(unknown_claim))

	var duplicate_claim := valid.duplicate(true)
	duplicate_claim["claimed_rune_ids"] = ["rune_0", "rune_0"]
	assert_false(MapGenerator.is_valid_reward_payload(duplicate_claim))

	var invalid_claim_flag := valid.duplicate(true)
	invalid_claim_flag["qi_claimed"] = 1
	assert_false(MapGenerator.is_valid_reward_payload(invalid_claim_flag))


func _valid_reward_payload() -> Dictionary:
	var rune := RuneData.new(Elements.HOA, RuneData.Target.WEAPON)
	return {
		"qi_amount": 15.0,
		"runes": [{"id": "rune_0", "rune": rune.to_dict()}],
		"qi_claimed": false,
		"claimed_rune_ids": [],
	}


func test_snapshot_restores_grid_markers_and_exact_chunk_choices() -> void:
	var original := MapGenerator.new(4, 3)
	original.load_pool_from_dir(CHUNK_DIR)
	original.generate()
	var first_map := Node2D.new()
	add_child_autofree(first_map)
	original.build_map(first_map)
	var snapshot := original.to_dict()

	var restored := MapGenerator.new(4, 3)
	restored.load_pool_from_dir(CHUNK_DIR)
	assert_true(restored.load_layout(snapshot))
	var restored_map := Node2D.new()
	add_child_autofree(restored_map)
	restored.build_map(restored_map)
	var restored_snapshot := restored.to_dict()
	for key in snapshot:
		assert_eq(restored_snapshot.get(key), snapshot[key], "snapshot key '%s'" % key)
	assert_eq(restored_map.get_child_count(), first_map.get_child_count())
	assert_eq(restored.start_cell, original.start_cell)
	assert_eq(restored.finish_cell, original.finish_cell)

func test_snapshot_rejects_wrong_dimensions_without_mutating_generator() -> void:
	var map_gen := MapGenerator.new(4, 3)
	var invalid := {
		"grid_w": 5,
		"grid_h": 3,
		"start_cell": [0, 0],
		"finish_cell": [4, 0],
		"cells": [],
	}
	assert_false(map_gen.load_layout(invalid))
	assert_true(map_gen.grid.is_empty())

func test_assembler_adds_vertical_seam_bridges_for_every_opening() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	generator.generate()
	var room := Node2D.new()
	add_child_autofree(room)
	generator.build_map(room)

	for cell in generator.grid:
		var mask := int(generator.grid[cell])
		var chunk := room.get_node_or_null("Node2D") as Node2D
		for child in room.get_children():
			if child is Node2D and child.position == Vector2(cell.x * MapGenerator.CHUNK_W, cell.y * MapGenerator.CHUNK_H):
				chunk = child as Node2D
				break
		assert_not_null(chunk)
		var top_bridge := chunk.get_node_or_null("AssemblerTopSeamBridge")
		var bottom_bridge := chunk.get_node_or_null("AssemblerBottomSeamBridge")
		assert_eq(top_bridge != null, (mask & MapGenerator.DIR_UP) != 0)
		assert_eq(bottom_bridge != null, (mask & MapGenerator.DIR_DOWN) != 0)


func test_assembler_seals_unused_door_sockets_in_superset_chunks() -> void:
	var generator := MapGenerator.new(4, 3)
	var chunk_scene := load("res://scenes/world/chunks/chunk_crossroads.tscn") as PackedScene
	var chunk := chunk_scene.instantiate() as Node2D
	add_child_autofree(chunk)
	generator._seal_extra_doors(chunk, MapGenerator.DIR_RIGHT)
	var tile_map := chunk.get_node("TileMapLayer") as TileMapLayer
	assert_not_null(tile_map)
	for x in range(10, 16):
		for y in [0, 1]:
			assert_ne(tile_map.get_cell_source_id(Vector2i(x, y)), -1, "unused top opening must be sealed")
		for y in [18, 19]:
			assert_ne(tile_map.get_cell_source_id(Vector2i(x, y)), -1, "unused bottom opening must be sealed")
	for y in range(13, 18):
		for x in [0, 1]:
			assert_ne(tile_map.get_cell_source_id(Vector2i(x, y)), -1, "unused left opening must be sealed")
		for x in [24, 25]:
			assert_eq(tile_map.get_cell_source_id(Vector2i(x, y)), -1, "selected right opening must remain open")

func test_seeded_layout_is_deterministic_and_reachable_across_1000_seeds() -> void:
	for seed_value in range(1000):
		var a := MapGenerator.new(4, 3)
		a.load_pool_from_dir(CHUNK_DIR)
		a.generate(seed_value)
		var b := MapGenerator.new(4, 3)
		b.load_pool_from_dir(CHUNK_DIR)
		b.generate(seed_value)
		assert_eq(a.to_dict(), b.to_dict(), "seed %d should reproduce the layout" % seed_value)
		assert_true(_is_reachable(a.start_cell, a.grid, a.finish_cell), "finish should be reachable for seed %d" % seed_value)
		assert_true(_is_reachable(a.start_cell, a.grid, a.reward_cell), "reward should be reachable for seed %d" % seed_value)

func test_catalogue_covers_every_possible_door_mask() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	for mask in range(1, 16):
		assert_gt(generator._get_superset_candidates(mask).size(), 0, "mask %d should have an exact or superset chunk" % mask)
		assert_true(_catalogue_has_exact_chunk(mask), "mask %d should have an authored exact match" % mask)


func test_seeded_maps_use_authored_chunks_for_every_cell() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	for seed_value in range(1000):
		generator.generate(seed_value)
		var map_root := Node2D.new()
		generator.build_map(map_root)
		for cell in generator.grid:
			assert_ne(generator.chunk_paths.get(cell, ""), "", "seed %d cell %s should use an authored chunk" % [seed_value, cell])
		map_root.free()

func test_every_catalogued_chunk_matches_door_contract_and_spawn_bounds() -> void:
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as Player
	add_child_autofree(player)
	for entry in ChunkCatalogueScript.ENTRIES:
		var scene := load(str(entry["path"])) as PackedScene
		if scene == null:
			assert_not_null(scene, "catalogue scene should exist: %s" % entry["path"])
			continue
		var chunk := scene.instantiate() as Node2D
		add_child_autofree(chunk)
		var mask := int(chunk.get("door_mask"))
		var assembler := MapGenerator.new(4, 3)
		assembler._seal_extra_doors(chunk, mask)
		assert_eq(mask, int(entry["door_mask"]), "catalogue mask should match scene")
		var validation_errors := ChunkCatalogueScript.validate_chunk(chunk, int(entry["door_mask"]))
		assert_true(validation_errors.is_empty(), "%s invalid: %s" % [entry["path"], validation_errors])
		var door_graph_ok := ChunkCatalogueScript.door_graph_is_connected(chunk, int(entry["door_mask"]), absf(player.jump_velocity), gravity)
		assert_true(door_graph_ok, "%s has unreachable doors" % entry["path"])
		var tile_map: TileMapLayer = null
		for child in chunk.get_children():
			if child is TileMapLayer:
				tile_map = child as TileMapLayer
				break
		assert_not_null(tile_map, "chunk should contain a TileMapLayer")
		if tile_map == null:
			continue
		for y in range(20):
			for x in range(26):
				var used := tile_map.get_cell_source_id(Vector2i(x, y)) != -1
				if used:
					assert_true(x >= 0 and x < 26 and y >= 0 and y < 20)
		if (mask & MapGenerator.DIR_UP) != 0:
			for x in range(10, 16):
				assert_eq(tile_map.get_cell_source_id(Vector2i(x, 0)), -1)
				assert_eq(tile_map.get_cell_source_id(Vector2i(x, 1)), -1)
		if (mask & MapGenerator.DIR_DOWN) != 0:
			for x in range(10, 16):
				assert_eq(tile_map.get_cell_source_id(Vector2i(x, 18)), -1)
				assert_eq(tile_map.get_cell_source_id(Vector2i(x, 19)), -1)
		if (mask & MapGenerator.DIR_LEFT) != 0:
			for y in range(13, 18):
				assert_eq(tile_map.get_cell_source_id(Vector2i(0, y)), -1)
				assert_eq(tile_map.get_cell_source_id(Vector2i(1, y)), -1)
		var boundary_errors: Array[String] = []
		for x in range(26):
			for y in [0, 1]:
				var top_is_open := (mask & MapGenerator.DIR_UP) != 0 and x >= 10 and x < 16
				if (tile_map.get_cell_source_id(Vector2i(x, y)) == -1) != top_is_open:
					boundary_errors.append("top (%d,%d) open=%s expected=%s" % [x, y, tile_map.get_cell_source_id(Vector2i(x, y)) == -1, top_is_open])
			for y in [18, 19]:
				var bottom_is_open := (mask & MapGenerator.DIR_DOWN) != 0 and x >= 10 and x < 16
				if (tile_map.get_cell_source_id(Vector2i(x, y)) == -1) != bottom_is_open:
					boundary_errors.append("bottom (%d,%d) open=%s expected=%s" % [x, y, tile_map.get_cell_source_id(Vector2i(x, y)) == -1, bottom_is_open])
		for y in range(13, 18):
			for x in [0, 1]:
				var left_is_open := (mask & MapGenerator.DIR_LEFT) != 0
				if (tile_map.get_cell_source_id(Vector2i(x, y)) == -1) != left_is_open:
					boundary_errors.append("left (%d,%d) open=%s expected=%s" % [x, y, tile_map.get_cell_source_id(Vector2i(x, y)) == -1, left_is_open])
			for x in [24, 25]:
				var right_is_open := (mask & MapGenerator.DIR_RIGHT) != 0
				if (tile_map.get_cell_source_id(Vector2i(x, y)) == -1) != right_is_open:
					boundary_errors.append("right (%d,%d) open=%s expected=%s" % [x, y, tile_map.get_cell_source_id(Vector2i(x, y)) == -1, right_is_open])
		assert_true(boundary_errors.is_empty(), "%s boundary mismatches: %s" % [entry["path"], boundary_errors])
		if (mask & MapGenerator.DIR_RIGHT) != 0:
			for y in range(13, 18):
				assert_eq(tile_map.get_cell_source_id(Vector2i(24, y)), -1)
				assert_eq(tile_map.get_cell_source_id(Vector2i(25, y)), -1)
		for spawn in chunk.find_children("*", "EnemySpawnPoint", true, false):
			var point := spawn as EnemySpawnPoint
			assert_not_null(point)
			assert_true(point.position.x >= 0.0 and point.position.x <= MapGenerator.CHUNK_W)
			assert_true(point.position.y >= 0.0 and point.position.y <= MapGenerator.CHUNK_H)
			assert_true(point.spawn_role in [0, 1, 2])


func test_platform_gap_model_uses_project_jump_values() -> void:
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var player := load("res://scenes/player/player.tscn").instantiate() as Player
	add_child_autofree(player)
	var jump_speed := absf(player.jump_velocity)
	var double_jump_rise := jump_speed * jump_speed / gravity
	assert_true(ChunkCatalogueScript.can_jump_gap(0.0, -double_jump_rise, jump_speed, gravity, true))
	assert_false(ChunkCatalogueScript.can_jump_gap(0.0, -(double_jump_rise + 1.0), jump_speed, gravity, true))
	assert_true(ChunkCatalogueScript.can_jump_gap(0.0, -jump_speed * jump_speed / (2.0 * gravity), jump_speed, gravity, false))


func test_catalogued_combat_chunks_have_enemy_markers() -> void:
	for entry in ChunkCatalogueScript.ENTRIES:
		if not entry["roles"].has("combat"):
			continue
		var scene := load(str(entry["path"])) as PackedScene
		var chunk := scene.instantiate() as Node2D
		var markers := chunk.find_children("*", "EnemySpawnPoint", true, false)
		assert_gt(markers.size(), 0, "%s combat chunk must have spawn markers" % entry["path"])
		chunk.free()


func test_generated_combat_and_traversal_cells_spawn_at_least_one_enemy() -> void:
	var room := ProceduralRoomScript.new()
	add_child_autofree(room)
	await get_tree().process_frame
	for cell in room.map_gen.grid:
		var role: String = room.map_gen.get_cell_role(cell)
		if role not in ["combat", "traversal"]:
			continue
		var chunk_position := Vector2(cell.x * MapGenerator.CHUNK_W, cell.y * MapGenerator.CHUNK_H)
		var chunk: Node2D = null
		for child in room.get_children():
			if child is Node2D and child.position == chunk_position:
				chunk = child as Node2D
				break
		assert_not_null(chunk)
		var living_enemies := 0
		for enemy in chunk.get_children():
			if enemy.is_in_group("enemies"):
				living_enemies += 1
		assert_gt(living_enemies, 0, "%s %s cell should not be empty" % [role, cell])


func test_enemy_population_tables_are_seeded_and_pacing_budget_grows() -> void:
	for family in ["brawler", "spirit", "flyer", "shooter", "support"]:
		var first := ProceduralRoomScript.deterministic_family_entry(family, 7123, Vector2i(2, 1), "SpawnPoint_A")
		var same_seed := ProceduralRoomScript.deterministic_family_entry(family, 7123, Vector2i(2, 1), "SpawnPoint_A")
		assert_false(first.is_empty(), "%s table should be populated" % family)
		assert_eq(first, same_seed, "%s selection should be deterministic" % family)
		assert_true(ResourceLoader.exists(str(first["scene"])))
		if not str(first["stats"]).is_empty():
			assert_true(ResourceLoader.exists(str(first["stats"])))
		assert_gt(ProceduralRoomScript.family_variant_count(family), 0)
	assert_eq(ProceduralRoomScript.regular_enemy_budget("start", 0, 1), 0)
	assert_eq(ProceduralRoomScript.regular_enemy_budget("finish", 4, 2), 0)
	assert_lt(ProceduralRoomScript.regular_enemy_budget("combat", 0, 1), ProceduralRoomScript.regular_enemy_budget("combat", 4, 1))
	assert_lt(ProceduralRoomScript.regular_enemy_budget("combat", 4, 1), ProceduralRoomScript.regular_enemy_budget("combat", 4, 3))
	assert_eq(ProceduralRoomScript.regular_enemy_budget("combat", 20, 20), 4)
	assert_true(ProceduralRoomScript.is_near_open_door(MapGenerator.DIR_UP, Vector2(MapGenerator.CHUNK_W / 2.0, 24.0)))
	assert_false(ProceduralRoomScript.is_near_open_door(MapGenerator.DIR_UP, Vector2(80.0, 120.0)))


func test_seeded_horizontal_and_vertical_seams_keep_matching_openings() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	for seed_value in range(64):
		generator.generate(seed_value)
		var map_root := Node2D.new()
		generator.build_map(map_root)
		for cell in generator.grid:
			var mask := int(generator.grid[cell])
			if (mask & MapGenerator.DIR_RIGHT) != 0:
				var next: Vector2i = cell + Vector2i.RIGHT
				assert_true(generator.grid.has(next))
				assert_true((int(generator.grid[next]) & MapGenerator.DIR_LEFT) != 0)
			if (mask & MapGenerator.DIR_DOWN) != 0:
				var next: Vector2i = cell + Vector2i.DOWN
				assert_true(generator.grid.has(next))
				assert_true((int(generator.grid[next]) & MapGenerator.DIR_UP) != 0)
				var lower_chunk: Node2D = null
				for child in map_root.get_children():
					if child.position == Vector2(cell.x * MapGenerator.CHUNK_W, cell.y * MapGenerator.CHUNK_H):
						lower_chunk = child as Node2D
				assert_not_null(lower_chunk)
				assert_not_null(lower_chunk.get_node_or_null("AssemblerBottomSeamBridge"))
		map_root.free()


func _catalogue_has_exact_chunk(mask: int) -> bool:
	for entry in ChunkCatalogueScript.ENTRIES:
		if int(entry["door_mask"]) == mask:
			return true
	return false

func test_generator_places_one_dead_end_reward_and_round_trips_snapshot() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	for i in range(100):
		generator.generate()
		assert_ne(generator.reward_cell, Vector2i(-1, -1), "reward branch must be assigned")
		assert_true(generator.grid.has(generator.reward_cell), "reward cell should exist in the grid")
		assert_ne(generator.reward_cell, generator.start_cell)
		assert_ne(generator.reward_cell, generator.finish_cell)
		var generated_map := Node2D.new()
		generator.build_map(generated_map)
		var mask := int(generator.grid.get(generator.reward_cell, 0))
		assert_true(mask != 0 and (mask & (mask - 1)) == 0, "reward branch must be a single-bit dead end")
		assert_ne(generator.chunk_paths.get(generator.reward_cell, ""), "", "reward branch should use an authored dead-end chunk")
		assert_true(_is_reachable(generator.start_cell, generator.grid, generator.reward_cell), "reward branch must remain reachable from the start")
		assert_true(MapGenerator.is_valid_reward_kind(generator.reward_kind))
		assert_true(MapGenerator.is_valid_reward_payload(generator.reward_payload))
		var snapshot := generator.to_dict()
		var restored := MapGenerator.new(4, 3)
		restored.load_pool_from_dir(CHUNK_DIR)
		assert_true(restored.load_layout(snapshot), "snapshot should round trip with the shop cell")
		assert_eq(restored.reward_cell, generator.reward_cell)
		assert_eq(restored.reward_kind, generator.reward_kind)
		assert_eq(restored.reward_seed, generator.reward_seed)
		assert_eq(restored.reward_payload, generator.reward_payload)
		assert_eq(restored.reward_state, generator.reward_state)
		assert_eq(restored.to_dict(), snapshot)
		generated_map.free()


func test_procedural_room_limits_camera_to_generated_map_bounds() -> void:
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as Player
	add_child_autofree(player)
	RunManager._player = player

	var room := ProceduralRoomController.new()
	add_child_autofree(room)
	var camera := player.get_node("Camera2D") as Camera2D
	var bounds := room.map_gen.get_map_bounds()

	assert_eq(camera.limit_left, floori(bounds.position.x))
	assert_eq(camera.limit_right, ceili(bounds.end.x))
	assert_eq(camera.limit_top, RoomController.CAMERA_LIMIT_TOP_UNRESTRICTED)
	assert_eq(camera.limit_bottom, RoomController.CAMERA_LIMIT_BOTTOM_UNRESTRICTED)
	RunManager._player = null


func test_procedural_room_populates_no_in_map_shop() -> void:
	var room := ProceduralRoomController.new()
	add_child_autofree(room)
	var station_count := 0
	var shop_item_count := 0
	for child in room.get_children():
		if not child.is_in_group("reward_chunk"):
			continue
		for shop_item in child.get_children():
			if shop_item.get_script() == preload("res://scripts/items/shop_station.gd"):
				station_count += 1
			elif shop_item.get_script() == preload("res://scripts/items/shop_weapon_pickup.gd"):
				shop_item_count += 1
			elif shop_item.get_script() == preload("res://scripts/items/shop_skill_pickup.gd"):
				shop_item_count += 1
	assert_eq(station_count, 0)
	assert_eq(shop_item_count, 0)

func _is_reachable(start: Vector2i, grid: Dictionary, target: Vector2i) -> bool:
	var queue: Array[Vector2i] = []
	queue.append(start)
	var visited: Dictionary = {start: true}
	while not queue.is_empty():
		var current: Vector2i = queue.pop_front()
		if current == target:
			return true
		var mask := int(grid.get(current, 0))
		var neighbors := [
			{ "delta": Vector2i(1, 0), "mask": MapGenerator.DIR_RIGHT },
			{ "delta": Vector2i(-1, 0), "mask": MapGenerator.DIR_LEFT },
			{ "delta": Vector2i(0, -1), "mask": MapGenerator.DIR_UP },
			{ "delta": Vector2i(0, 1), "mask": MapGenerator.DIR_DOWN },
		]
		for entry in neighbors:
			if (mask & int(entry["mask"])) == 0:
				continue
			var delta: Vector2i = entry["delta"]
			var next_cell: Vector2i = current + delta
			if not grid.has(next_cell) or visited.has(next_cell):
				continue
			visited[next_cell] = true
			queue.append(next_cell)
	return false
