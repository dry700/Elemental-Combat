extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const CombatantOwner := preload("res://test/helpers/combatant_owner.gd")

var player: Player


func before_each() -> void:
	UpgradeManager.reset()
	UpgradeManager.qi = 1000.0
	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)


func after_each() -> void:
	UpgradeManager.reset()


func _make_enemy(position: Vector2 = Vector2.ZERO) -> CombatantOwner:
	var enemy := CombatantOwner.new()
	enemy.add_to_group("enemies")
	enemy.position = position
	enemy.elemental = ElementalCombatant.new()
	enemy.elemental.show_debug_readout = false
	enemy.add_child(enemy.elemental)
	add_child_autofree(enemy)
	return enemy


func test_control_scales_player_effects_after_cc_resistance_only() -> void:
	assert_true(UpgradeManager.purchase_playstyle(&"control"))
	assert_true(UpgradeManager.purchase_playstyle(&"control"))
	var enemy := _make_enemy()
	enemy.elemental.cc_resistance.configure(0, 8.0)

	enemy.elemental.apply_control(1.0, 0.5, player)

	assert_almost_eq(enemy.elemental.disable_effect.get_remaining_duration(), 0.7, 0.01)

	var enemy_source := _make_enemy(Vector2(200, 0))
	enemy.elemental.cc_resistance.configure(999, 8.0)
	enemy.elemental.apply_control(1.0, 0.0, enemy_source)
	assert_almost_eq(enemy.elemental.disable_effect.get_remaining_duration(), 1.0, 0.01)


func test_control_upgrade_scales_skill_slow_duration() -> void:
	assert_true(UpgradeManager.purchase_playstyle(&"control"))
	assert_true(UpgradeManager.purchase_playstyle(&"control"))
	var enemy := _make_enemy(Vector2(20, 0))

	player.elemental.cast_area_burst(Elements.NONE, 30.0, 0.0, 0.0, 0.5, 2.0)

	assert_almost_eq(enemy.elemental.slow_effect.get_remaining_duration(), 2.8, 0.01)


func test_slow_burn_scales_player_dot_but_not_enemy_dot() -> void:
	assert_true(UpgradeManager.purchase_playstyle(&"slow_burn"))
	var enemy := _make_enemy()
	var enemy_source := _make_enemy(Vector2(200, 0))

	enemy.elemental._apply_dot(10.0, 1.0, 5.0, Elements.HOA, player)
	assert_almost_eq(enemy.elemental.dot_effect.damage_per_tick, 9.0, 0.01)
	assert_almost_eq(enemy.elemental.dot_effect.get_remaining_duration(), 7.0, 0.01)

	enemy.elemental._apply_dot(10.0, 1.0, 5.0, Elements.HOA, enemy_source)
	assert_almost_eq(enemy.elemental.dot_effect.damage_per_tick, 10.0, 0.01)
	assert_almost_eq(enemy.elemental.dot_effect.get_remaining_duration(), 5.0, 0.01)


func test_rank_two_spread_is_half_strength_local_and_does_not_tag_overgrowth() -> void:
	assert_true(UpgradeManager.purchase_playstyle(&"slow_burn"))
	assert_true(UpgradeManager.purchase_playstyle(&"slow_burn"))
	var source_enemy := _make_enemy()
	var nearby_enemy := _make_enemy(Vector2(25, 0))
	var distant_enemy := _make_enemy(Vector2(40, 0))

	source_enemy.elemental._apply_dot(10.0, 1.0, 5.0, Elements.HOA, player)

	assert_almost_eq(nearby_enemy.elemental.dot_effect.damage_per_tick, 4.5, 0.01)
	assert_almost_eq(nearby_enemy.elemental.dot_effect.get_remaining_duration(), 9.0, 0.01)
	assert_false(distant_enemy.elemental.dot_effect.active)
	assert_false(nearby_enemy.elemental.is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
