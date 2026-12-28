extends GutTest

var chest: RewardChest
var opened_count := 0
var old_qi := 0.0
var old_qi_earned := 0.0

func before_each() -> void:
	old_qi = UpgradeManager.qi
	old_qi_earned = UpgradeManager.qi_earned_total
	opened_count = 0
	chest = RewardChest.new()
	add_child_autofree(chest)
	chest.opened.connect(func(): opened_count += 1)

func after_each() -> void:
	UpgradeManager.qi = old_qi
	UpgradeManager.qi_earned_total = old_qi_earned

func test_open_animates_once_and_emits_one_completion() -> void:
	chest.open_chest()
	assert_true(chest.opening)
	chest.open_chest()
	await get_tree().create_timer(0.4).timeout
	assert_true(chest.is_open)
	assert_false(chest.opening)
	assert_eq(opened_count, 1)
	chest.open_chest()
	assert_eq(opened_count, 1)

func test_restored_open_state_does_not_replay_animation() -> void:
	chest.set_open_state(true)
	chest.open_chest()
	await get_tree().process_frame
	assert_true(chest.is_open)
	assert_false(chest.opening)
	assert_eq(opened_count, 0)

func test_cache_restore_awards_qi_once_and_recreates_only_unclaimed_runes() -> void:
	UpgradeManager.qi = 0.0
	UpgradeManager.qi_earned_total = 0.0
	var room := ProceduralRoomController.new()
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.reward_state = "open"
	room.map_gen.reward_payload = _two_rune_payload()
	var first_chunk := Node2D.new()
	add_child_autofree(first_chunk)
	room._deliver_reward_cache_items(first_chunk, 100.0)
	assert_almost_eq(UpgradeManager.qi, 30.0, 0.001)
	assert_eq(first_chunk.get_children().size(), 2)

	room._on_reward_rune_picked_up("rune_0")
	var resumed_chunk := Node2D.new()
	add_child_autofree(resumed_chunk)
	room._deliver_reward_cache_items(resumed_chunk, 100.0)
	assert_almost_eq(UpgradeManager.qi, 30.0, 0.001, "restoring an opened cache must not award Qi again")
	assert_eq(resumed_chunk.get_children().size(), 1, "only the unclaimed rune should be recreated")
	assert_eq((resumed_chunk.get_child(0) as RunePickup).reward_id, "rune_1")
	room.free()

func test_small_cache_delivers_fifteen_qi_and_one_rune() -> void:
	UpgradeManager.qi = 0.0
	UpgradeManager.qi_earned_total = 0.0
	var room := ProceduralRoomController.new()
	room.map_gen = MapGenerator.new(4, 3)
	room.map_gen.reward_payload = _two_rune_payload()
	room.map_gen.reward_payload["qi_amount"] = 15.0
	room.map_gen.reward_payload["runes"].resize(1)
	var chunk := Node2D.new()
	add_child_autofree(chunk)
	room._deliver_reward_cache_items(chunk, 100.0)
	assert_almost_eq(UpgradeManager.qi, 15.0, 0.001)
	assert_eq(chunk.get_child_count(), 1)
	room.free()

func _two_rune_payload() -> Dictionary:
	var first := RuneData.new(Elements.HOA, RuneData.Target.WEAPON)
	var second := RuneData.new(Elements.KIM, RuneData.Target.WEAPON)
	return {
		"qi_amount": 30.0,
		"qi_claimed": false,
		"runes": [
			{"id": "rune_0", "rune": first.to_dict()},
			{"id": "rune_1", "rune": second.to_dict()},
		],
		"claimed_rune_ids": [],
	}
