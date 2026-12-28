extends GutTest

class FakeEncounterEnemy extends Node:
	signal defeated

func test_swarm_composition_is_seeded_and_has_three_enemies() -> void:
	var first := ProceduralRoomController.reward_swarm_composition(4421)
	var second := ProceduralRoomController.reward_swarm_composition(4421)
	assert_eq(first, second)
	assert_eq(first.size(), 3)
	for entry in first:
		assert_true(ResourceLoader.exists(str(entry["scene"])))
		if not str(entry["stats"]).is_empty():
			assert_true(ResourceLoader.exists(str(entry["stats"])))

func test_teardown_does_not_count_as_an_encounter_defeat() -> void:
	var room := ProceduralRoomController.new()
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.reward_kind = "swarm"
	room.map_gen.reward_state = "encounter_active"
	room._reward_encounter_remaining = 1
	var enemy := FakeEncounterEnemy.new()
	room.add_child(enemy)
	room._track_reward_encounter_enemy(enemy)
	enemy.free()
	assert_eq(room.map_gen.reward_state, "encounter_active", "freeing an enemy during room teardown must not count as defeat")
	room.free()

func test_encounter_requires_every_defeat_before_spawning_prize_chest() -> void:
	var room := ProceduralRoomController.new()
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.reward_kind = "swarm"
	room.map_gen.reward_state = "encounter_active"
	var chunk := Node2D.new()
	chunk.add_to_group("reward_chunk")
	room.add_child(chunk)
	room._reward_encounter_remaining = 2
	var first := FakeEncounterEnemy.new()
	var second := FakeEncounterEnemy.new()
	room.add_child(first)
	room.add_child(second)
	room._track_reward_encounter_enemy(first)
	room._track_reward_encounter_enemy(second)
	first.defeated.emit()
	assert_eq(room.map_gen.reward_state, "encounter_active", "the prize stays locked while any enemy remains")
	second.defeated.emit()
	assert_eq(room.map_gen.reward_state, "prize_ready")
	assert_not_null(chunk.get_node_or_null("RewardChest"))
	room.free()

func test_legacy_cleared_mini_boss_does_not_unlock_a_new_cache() -> void:
	var legacy := {
		"version": 1,
		"seed": 5,
		"grid_w": 4,
		"grid_h": 3,
		"start_cell": [0, 1],
		"finish_cell": [3, 1],
		"reward_cell": [1, 0],
		"reward_kind": "mini_boss",
		"reward_cleared": true,
		"cells": [
			{"x": 0, "y": 1, "mask": 2},
			{"x": 1, "y": 1, "mask": 10},
			{"x": 2, "y": 1, "mask": 10},
			{"x": 3, "y": 1, "mask": 8},
			{"x": 1, "y": 0, "mask": 4},
		],
	}
	var generator := MapGenerator.new(4, 3)
	assert_true(generator.load_layout(legacy))
	assert_eq(generator.reward_state, "complete")
