extends GutTest

const CHUNK_DIR := "res://scenes/world/chunks"
const ChunkCatalogueScript := preload("res://scripts/world/map_gen/chunk_catalogue.gd")
const ChunkScaffoldScript := preload("res://scripts/editor_tools/chunk_scaffold.gd")
const ProceduralRoomScript := preload("res://scripts/world/map_gen/procedural_room_controller.gd")


func test_scaffold_archetypes_validate_and_connect_for_every_mask() -> void:
	var gravity := float(ProjectSettings.get_setting("physics/2d/default_gravity"))
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as Player
	add_child_autofree(player)
	var jump_velocity := absf(player.jump_velocity)
	for mask in range(1, 16):
		for archetype in ChunkScaffoldScript.ARCHETYPES:
			var chunk := ChunkScaffoldScript.build_chunk(mask, archetype, mask * 100 + str(archetype).hash() % 97)
			add_child_autofree(chunk)
			var errors := ChunkCatalogueScript.validate_chunk(chunk, mask)
			assert_true(errors.is_empty(), "mask %d archetype %s invalid: %s" % [mask, archetype, errors])
			assert_true(ChunkCatalogueScript.door_graph_is_connected(chunk, mask, jump_velocity, gravity), "mask %d archetype %s has unreachable doors" % [mask, archetype])
			var roles: Array[int] = []
			for marker in chunk.find_children("*", "EnemySpawnPoint", true, false):
				roles.append((marker as EnemySpawnPoint).spawn_role)
			assert_gt(roles.size(), 0, "mask %d archetype %s needs at least one marker" % [mask, archetype])
			if _bit_count(mask) >= 2:
				assert_true(roles.has(1), "mask %d archetype %s needs a platform marker for shooter placement" % [mask, archetype])
			if (mask & (MapGenerator.DIR_UP | MapGenerator.DIR_DOWN)) != 0:
				assert_true(roles.has(2), "mask %d archetype %s needs an air marker for flyer placement" % [mask, archetype])


func test_catalogue_variant_counts_per_mask() -> void:
	var variant_masks := [1, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13, 14, 15]
	for mask in variant_masks:
		assert_gt(_exact_entry_count(mask), 1, "mask %d should have at least two authored variants" % mask)
	for mask in [2, 8]:
		assert_gt(_exact_entry_count(mask), 0, "mask %d should keep its authored entry" % mask)
	var known_paths := {}
	for entry in ChunkCatalogueScript.ENTRIES:
		var path := str(entry["path"])
		assert_false(known_paths.has(path), "catalogue should not duplicate %s" % path)
		known_paths[path] = true
		assert_true(ResourceLoader.exists(path), "catalogue scene should exist: %s" % path)
		assert_gt(int(entry.get("weight", 1)), 0, "%s needs a positive weight" % path)


func test_variant_usage_share_stays_balanced_across_seeds() -> void:
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	var usage: Dictionary = {}
	for seed_value in range(100):
		generator.generate(seed_value)
		var map_root := Node2D.new()
		generator.build_map(map_root)
		for cell in generator.grid:
			var mask := int(generator.grid[cell])
			var path := str(generator.chunk_paths.get(cell, ""))
			assert_ne(path, "", "seed %d cell %s should use an authored chunk" % [seed_value, cell])
			if not usage.has(mask):
				usage[mask] = {}
			var per_mask: Dictionary = usage[mask]
			per_mask[path] = int(per_mask.get(path, 0)) + 1
		map_root.free()
	for mask in usage:
		var per_mask: Dictionary = usage[mask]
		var total := 0
		for path in per_mask:
			total += int(per_mask[path])
		if total < 4:
			continue
		for path in per_mask:
			var share := float(per_mask[path]) / float(total)
			assert_lt(share, 0.8, "mask %d overuses %s (%.2f of %d cells)" % [mask, path, share, total])


func test_composition_assignment_is_deterministic_and_role_aware() -> void:
	var roles := [0, 0, 1, 2]
	var first := ProceduralRoomScript.composition_assignment(7123, Vector2i(2, 1), 10, roles, true)
	var same_seed := ProceduralRoomScript.composition_assignment(7123, Vector2i(2, 1), 10, roles, true)
	assert_eq(first, same_seed, "composition plan should be deterministic for identical inputs")
	assert_eq(first.size(), roles.size())
	var grounded := ProceduralRoomScript.composition_assignment(7123, Vector2i(2, 1), 10, [0, 0, 1], false)
	for family in grounded:
		assert_true(family == "brawler" or family == "spirit" or family == "shooter", "horizontal mask without air markers stays grounded, got %s" % family)
	assert_false(grounded.has("flyer"), "horizontal mask with no air marker stays grounded")
	var vertical := ProceduralRoomScript.composition_assignment(7123, Vector2i(1, 0), 5, [0, 0, 1], true)
	assert_true(vertical.has("flyer"), "vertical mask must guarantee a flyer quota")
	var air_only := ProceduralRoomScript.composition_assignment(4242, Vector2i(1, 1), 15, [2, 2], true)
	assert_eq(air_only, ["flyer", "flyer"] as Array[String])
	var shooters_seen := 0
	for seed_value in range(30):
		var platform_plan := ProceduralRoomScript.composition_assignment(seed_value, Vector2i(2, 1), 10, [1, 1, 1, 1], false)
		for family in platform_plan:
			assert_true(family == "shooter" or family == "spirit", "platform markers should lean shooter/spirit, got %s" % family)
		if platform_plan.has("shooter"):
			shooters_seen += 1
	assert_gt(shooters_seen, 0, "platform markers should produce shooters across seeds")
	var support_plan := ProceduralRoomScript.composition_assignment(7123, Vector2i(2, 1), 15, roles, true)
	var support_count := 0
	for family in support_plan:
		if family == "support":
			support_count += 1
	assert_true(support_count <= 1, "support quota must be capped at one marker")
	assert_eq(support_plan[3], "flyer", "air marker must stay a flyer")
	var no_support := ProceduralRoomScript.composition_assignment(7123, Vector2i(2, 1), 15, roles, false)
	assert_false(no_support.has("support"), "support must be gated on path distance")


func test_mini_boss_rotation_is_seeded_deterministic_and_resolvable() -> void:
	var first := ProceduralRoomScript.mini_boss_rotation_entry(7123)
	var same_seed := ProceduralRoomScript.mini_boss_rotation_entry(7123)
	assert_eq(first, same_seed, "mini-boss rotation should be seed deterministic")
	assert_true(ResourceLoader.exists(str(first["scene"])))
	assert_true(ResourceLoader.exists(ProceduralRoomScript.MINI_BOSS_STATS_PATH))
	var distinct := {}
	for seed_value in range(60):
		var entry := ProceduralRoomScript.mini_boss_rotation_entry(seed_value)
		distinct[str(entry["scene"])] = true
		assert_true(ResourceLoader.exists(str(entry["scene"])), "rotation scene should resolve: %s" % entry["scene"])
	assert_gt(distinct.size(), 1, "rotation should vary across seeds")
	var stats := load(ProceduralRoomScript.MINI_BOSS_STATS_PATH) as EnemyStats
	assert_not_null(stats)
	assert_gt(stats.max_health, 50.0, "mini-boss stats should be scaled above regular enemies")
	assert_gt(stats.qi_reward, 10.0)


func test_legacy_v1_snapshot_loads_and_keeps_saved_paths() -> void:
	var legacy := {
		"version": 1,
		"seed": 7,
		"grid_w": 4,
		"grid_h": 3,
		"start_cell": [0, 1],
		"finish_cell": [3, 1],
		"reward_cell": [1, 0],
		"shop_cell": [1, 0],
		"reward_kind": "chest",
		"reward_cleared": false,
		"cells": [
			{"x": 0, "y": 1, "mask": 2, "chunk_path": "res://scenes/world/chunks/chunk_start.tscn"},
			{"x": 1, "y": 1, "mask": 11, "chunk_path": "res://scenes/world/chunks/chunk_hallway.tscn"},
			{"x": 2, "y": 1, "mask": 10, "chunk_path": ""},
			{"x": 3, "y": 1, "mask": 8, "chunk_path": "res://scenes/world/chunks/chunk_end.tscn"},
			{"x": 1, "y": 0, "mask": 4, "chunk_path": ""},
		],
	}
	var generator := MapGenerator.new(4, 3)
	generator.load_pool_from_dir(CHUNK_DIR)
	assert_true(generator.load_layout(legacy), "legacy v1 snapshot should load")
	assert_eq(generator.chunk_paths[Vector2i(1, 1)], "res://scenes/world/chunks/chunk_hallway.tscn", "saved chunk assignment must not reshuffle")
	assert_eq(int(generator.grid[Vector2i(1, 0)]), 4)
	var map_root := Node2D.new()
	add_child_autofree(map_root)
	generator.build_map(map_root)
	assert_eq(map_root.get_child_count(), 5)
	assert_ne(str(generator.chunk_paths.get(Vector2i(2, 1), "")), "", "unassigned legacy cell should gain an authored chunk")
	var reward_chunks := get_tree().get_nodes_in_group("reward_chunk")
	assert_gt(reward_chunks.size(), 0, "reward branch chunk should carry its group tag")
	var start_chunks := get_tree().get_nodes_in_group("start_chunk")
	assert_gt(start_chunks.size(), 0)
	for chunk in map_root.get_children():
		(chunk as Node2D).queue_free()


func _exact_entry_count(mask: int) -> int:
	var count := 0
	for entry in ChunkCatalogueScript.ENTRIES:
		if int(entry["door_mask"]) == mask:
			count += 1
	return count


func _bit_count(mask: int) -> int:
	var count := 0
	var bits := mask
	while bits != 0:
		count += bits & 1
		bits >>= 1
	return count
