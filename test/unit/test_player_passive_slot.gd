extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const IGNITE_DART_PATH := "res://scripts/resources/skills/ignite_dart.tres"
const BARKSKIN_PATH := "res://scripts/resources/skills/barkskin.tres"
const SaveTestIsolation := preload("res://test/helpers/save_test_isolation.gd")

var _original_save_path: String
var player: Player


func before_all() -> void:
	_original_save_path = SaveManager._save_path


func after_all() -> void:
	SaveTestIsolation.restore(_original_save_path)


func before_each() -> void:
	SaveTestIsolation.isolate()
	var player_scene: PackedScene = load(PLAYER_SCENE_PATH)
	player = player_scene.instantiate() as Player
	add_child_autofree(player)


func _create_passive_skill(custom_name: String, path: String = "") -> SkillData:
	var skill := SkillData.new()
	skill.skill_name = custom_name
	skill.is_passive = true
	skill.function = SkillData.Function.PASSIVE
	if not path.is_empty():
		skill.resource_path = path
	return skill


func _create_active_skill(custom_name: String, path: String = "") -> SkillData:
	var skill := SkillData.new()
	skill.skill_name = custom_name
	skill.is_passive = false
	skill.function = SkillData.Function.APPLY_SINGLE_TARGET
	if not path.is_empty():
		skill.resource_path = path
	return skill


func test_swap_passive_skill_equips_passive_and_emits_signal() -> void:
	watch_signals(player)
	var passive1 := _create_passive_skill("Passive One", "res://test_p1.tres")
	var prev := player.swap_passive_skill(passive1)

	assert_null(prev)
	assert_eq(player.passive_skill, passive1)
	assert_signal_emitted_with_parameters(player, "passive_skill_changed", [passive1])

	var passive2 := _create_passive_skill("Passive Two", "res://test_p2.tres")
	var prev2 := player.swap_passive_skill(passive2)
	assert_eq(prev2, passive1)
	assert_eq(player.passive_skill, passive2)
	assert_signal_emitted_with_parameters(player, "passive_skill_changed", [passive2])

	var prev3 := player.swap_passive_skill(null)
	assert_eq(prev3, passive2)
	assert_null(player.passive_skill)
	assert_signal_emitted_with_parameters(player, "passive_skill_changed", [null])


func test_swap_skill_rejects_passive_skill() -> void:
	var passive := _create_passive_skill("Passive Test", "res://test_p.tres")
	var res_primary := player.swap_skill(true, passive)
	assert_null(res_primary)
	assert_null(player.skill_1)

	var res_secondary := player.swap_skill(false, passive)
	assert_null(res_secondary)
	assert_null(player.skill_2)


func test_swap_passive_skill_rejects_active_skill() -> void:
	var active: SkillData = load(IGNITE_DART_PATH) as SkillData
	var res := player.swap_passive_skill(active)
	assert_null(res)
	assert_null(player.passive_skill)

	var dynamic_active := _create_active_skill("Slash Skill", "res://test_active.tres")
	var res2 := player.swap_passive_skill(dynamic_active)
	assert_null(res2)
	assert_null(player.passive_skill)


func test_would_duplicate_skill_checks_across_all_three_slots() -> void:
	var skill_a := _create_active_skill("Skill A", "res://skill_a.tres")
	var skill_b := _create_active_skill("Skill B", "res://skill_b.tres")
	var passive_c := _create_passive_skill("Skill C", "res://skill_c.tres")

	player.skill_1 = skill_a
	player.skill_2 = skill_b
	player.passive_skill = passive_c

	# Cannot equip skill_b into primary (already in secondary)
	assert_true(player.would_duplicate_skill(true, skill_b))
	# Cannot equip passive_c into primary (already in passive)
	assert_true(player.would_duplicate_skill(true, passive_c))
	# Replacing skill_a in primary is not a duplicate across other slots
	assert_false(player.would_duplicate_skill(true, skill_a))

	# Cannot equip skill_a into secondary (already in primary)
	assert_true(player.would_duplicate_skill(false, skill_a))
	# Cannot equip passive_c into secondary (already in passive)
	assert_true(player.would_duplicate_skill(false, passive_c))
	# Replacing skill_b in secondary is not a duplicate across other slots
	assert_false(player.would_duplicate_skill(false, skill_b))

	# Cannot equip skill_a into passive (already in primary)
	assert_true(player.would_duplicate_passive_skill(skill_a))
	# Cannot equip skill_b into passive (already in secondary)
	assert_true(player.would_duplicate_passive_skill(skill_b))
	# Replacing passive_c in passive slot is not a duplicate across other slots
	assert_false(player.would_duplicate_passive_skill(passive_c))

	# Unset / empty resource paths return false
	assert_false(player.would_duplicate_passive_skill(null))
	assert_false(player.would_duplicate_passive_skill(SkillData.new()))
	assert_true(player.is_passive_skill_equipped(passive_c))
	assert_false(player.is_passive_skill_equipped(skill_a))


func test_swap_passive_skill_records_meta_progression_unlock() -> void:
	var path := "res://test_passive_unlock.tres"
	var passive := _create_passive_skill("Unlockable Passive", path)
	assert_false(SaveManager.get_unlocked_skill_paths().has(path))

	player.swap_passive_skill(passive)
	assert_has(SaveManager.get_unlocked_skill_paths(), path)


func test_save_and_apply_state_persists_passive_without_re_recording_unlock() -> void:
	var passive: SkillData = load(BARKSKIN_PATH) as SkillData
	player.passive_skill = passive

	var state := player.to_save_state()
	assert_eq(state.get("passive_path", ""), BARKSKIN_PATH)

	# Fresh player restore
	var fresh_player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(fresh_player)

	# Ensure unlock is not already recorded
	SaveManager._data["unlocked_skills"].clear()
	assert_false(SaveManager.get_unlocked_skill_paths().has(BARKSKIN_PATH))

	fresh_player.apply_save_state(state)
	assert_not_null(fresh_player.passive_skill)
	assert_eq(fresh_player.passive_skill.resource_path, BARKSKIN_PATH)
	# Restoring a save run deliberately does NOT re-record meta unlock
	assert_false(SaveManager.get_unlocked_skill_paths().has(BARKSKIN_PATH))
