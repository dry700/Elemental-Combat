extends GutTest
## Unit tests for UpgradeManager (P10a).
## Verifies Qi earning/reset, stat upgrade logic, and Reaction Mastery getters.

const UMScript := preload("res://autoloads/upgrade_manager.gd")

func _make_um() -> Node:
	var um: Node = UMScript.new()
	add_child_autofree(um)
	return um

func test_award_qi_accumulates():
	var um := _make_um()
	um.award_qi(10.0)
	assert_eq(um.qi, 10.0)
	assert_eq(um.qi_earned_total, 10.0)
	um.award_qi(15.0)
	assert_eq(um.qi, 25.0)
	assert_eq(um.qi_earned_total, 25.0)

func test_award_qi_ignores_zero_or_negative():
	var um := _make_um()
	um.award_qi(0.0)
	um.award_qi(-5.0)
	assert_eq(um.qi, 0.0)
	assert_eq(um.qi_earned_total, 0.0)

func test_spend_qi_tracks_total_and_rejects_shortfalls():
	var um := _make_um()
	um.qi = 25.0
	assert_true(um.spend_qi(10.0))
	assert_eq(um.qi, 15.0)
	assert_eq(um.qi_spent_total, 10.0)
	assert_false(um.spend_qi(20.0), "Should fail with insufficient Qi")
	assert_eq(um.qi, 15.0)

func test_restore_cost_escalates_and_purchase_restore_tracks_uses():
	var um := _make_um()
	um.qi = 100.0
	assert_eq(um.restore_cost(), 20.0)
	assert_true(um.purchase_restore())
	assert_eq(um._restore_uses, 1)
	assert_eq(um.qi, 80.0)
	assert_eq(um.restore_cost(), 30.0)

func test_reset_clears_all_per_run_state():
	var um := _make_um()
	um.qi = 100.0
	um.purchase_vitality()
	um.purchase_restore()
	var pair := [Elements.HOA, Elements.THUY]
	um.purchase_sinh_rank1(pair)
	um.purchase_sinh_rank2(pair, Elements.HOA)
	um.reset()
	assert_eq(um.qi, 0.0)
	assert_eq(um.qi_earned_total, 0.0)
	assert_eq(um.qi_spent_total, 0.0)
	assert_eq(um._restore_uses, 0)
	assert_eq(um.vitality_hp_bonus(), 0.0)
	assert_false(um.sinh_tier2_forced(pair))
	assert_eq(um.sinh_favored_element(pair), &"")

func test_weapon_might_multiplier_scales_with_purchases():
	var um := _make_um()
	assert_eq(um.weapon_might_multiplier(), 1.0)
	um.qi = 60.0
	var success: bool = um.purchase_weapon_might()
	assert_true(success)
	assert_eq(um.weapon_might_multiplier(), 1.1)
	assert_eq(um.qi, 40.0)
	success = um.purchase_weapon_might()
	assert_true(success)
	assert_eq(um.weapon_might_multiplier(), 1.2)
	assert_eq(um.qi, 8.0)
	success = um.purchase_weapon_might()
	assert_false(success, "Should fail with insufficient Qi")

func test_vitality_hp_bonus_scales_with_purchases():
	var um := _make_um()
	assert_eq(um.vitality_hp_bonus(), 0.0)
	um.qi = 20.0
	var success: bool = um.purchase_vitality()
	assert_true(success)
	assert_eq(um.vitality_hp_bonus(), 10.0)
	assert_eq(um.qi, 0.0)

func test_reaction_mastery_sorting_ensures_order_independence():
	var um := _make_um()
	um.qi = 100.0
	um.purchase_khac_rank1([Elements.THUY, Elements.MOC])
	assert_true(um.khac_graze_erased([Elements.MOC, Elements.THUY]))

func test_reaction_rank_reports_sinh_and_khac_rank_independent_of_pair_order():
	var um := _make_um()
	var sinh_pair: Array[StringName] = [Elements.KIM, Elements.THUY]
	var khac_pair: Array[StringName] = [Elements.HOA, Elements.KIM]
	assert_eq(um.reaction_rank(sinh_pair), 0)
	assert_eq(um.reaction_rank([Elements.THUY]), 0)
	um.qi = 200.0
	assert_true(um.purchase_sinh_rank1(sinh_pair))
	assert_eq(um.reaction_rank([Elements.THUY, Elements.KIM]), 1)
	assert_true(um.purchase_sinh_rank2(sinh_pair, Elements.THUY))
	assert_eq(um.reaction_rank(sinh_pair), 2)
	assert_true(um.purchase_khac_rank1(khac_pair))
	assert_eq(um.reaction_rank([Elements.KIM, Elements.HOA]), 1)

func test_sinh_mastery_ranks_and_favored_element():
	var um := _make_um()
	var pair := [Elements.KIM, Elements.THUY]
	assert_false(um.sinh_tier2_forced(pair))
	assert_eq(um.sinh_favored_element(pair), &"")
	um.qi = 100.0
	var success: bool = um.purchase_sinh_rank1(pair)
	assert_true(success)
	assert_true(um.sinh_tier2_forced(pair))
	assert_eq(um.sinh_favored_element(pair), &"")
	success = um.purchase_sinh_rank2(pair, Elements.THUY)
	assert_true(success)
	assert_eq(um.sinh_favored_element(pair), Elements.THUY)

func test_khac_mastery_ranks():
	var um := _make_um()
	var pair := [Elements.HOA, Elements.KIM]
	assert_false(um.khac_graze_erased(pair))
	assert_false(um.khac_overwhelm_forced(pair))
	um.qi = 100.0
	um.purchase_khac_rank1(pair)
	assert_true(um.khac_graze_erased(pair))
	assert_false(um.khac_overwhelm_forced(pair))
	um.purchase_khac_rank2(pair)
	assert_true(um.khac_graze_erased(pair))
	assert_true(um.khac_overwhelm_forced(pair))

func test_purchase_checks_fail_if_already_purchased():
	var um := _make_um()
	um.qi = 500.0
	var pair := [Elements.THO, Elements.THUY]
	assert_true(um.purchase_khac_rank1(pair))
	assert_false(um.purchase_khac_rank1(pair), "Cannot buy rank 1 twice")
	assert_true(um.purchase_khac_rank2(pair))
	assert_false(um.purchase_khac_rank2(pair), "Cannot buy rank 2 twice")

func test_purchase_rank2_fails_if_rank1_not_owned():
	var um := _make_um()
	um.qi = 100.0
	var pair := [Elements.MOC, Elements.HOA]
	assert_false(um.purchase_sinh_rank2(pair, Elements.HOA), "Must buy rank 1 first")
	um.purchase_sinh_rank1(pair)
	assert_true(um.purchase_sinh_rank2(pair, Elements.HOA))

func test_save_state_round_trips_restore_uses_and_qi_totals():
	var um := _make_um()
	um.award_qi(100.0)
	um.purchase_restore()
	um.purchase_vitality()
	var saved: Dictionary = um.to_save_state()
	var restored := _make_um()
	restored.apply_save_state(saved)
	assert_eq(restored._restore_uses, 1)
	assert_eq(restored.qi_earned_total, 100.0)
	assert_eq(restored.qi_spent_total, 40.0)
	assert_eq(restored.qi, 60.0)
	assert_eq(restored.vitality_hp_bonus(), 10.0)


func test_playstyle_rank0_getters_are_neutral():
	var um := _make_um()
	assert_eq(um.playstyle_ids().size(), 9)
	assert_eq(um.streak_hits_required(), 6)
	assert_almost_eq(um.finisher_heavy_hold_multiplier(), 1.0, 0.0001)
	assert_almost_eq(um.control_duration_multiplier(), 1.0, 0.0001)
	assert_almost_eq(um.aerial_plunge_perfect_threshold(), 0.6, 0.0001)
	assert_almost_eq(um.aerial_airborne_grace_sec(), 0.0, 0.0001)
	assert_almost_eq(um.close_range_distance(), 40.0, 0.0001)
	assert_almost_eq(um.long_range_distance(), 110.0, 0.0001)
	assert_almost_eq(um.evasion_dodge_window_sec(), 0.5, 0.0001)
	assert_almost_eq(um.evasion_iframe_bonus_sec(), 0.0, 0.0001)
	assert_almost_eq(um.evasion_dodge_cooldown_bonus_sec(), 0.0, 0.0001)
	assert_almost_eq(um.execute_health_threshold(), 0.30, 0.0001)
	assert_almost_eq(um.dot_duration_multiplier(), 1.0, 0.0001)
	assert_almost_eq(um.dot_tick_damage_multiplier(), 1.0, 0.0001)
	assert_false(um.slow_burn_spread_enabled())
	assert_almost_eq(um.slow_burn_spread_radius(), 0.0, 0.0001)


func test_playstyle_purchase_costs_max_rank_and_signal():
	var um := _make_um()
	watch_signals(um)
	um.qi = 85.0
	assert_eq(um.playstyle_cost(&"streak"), 30.0)
	assert_true(um.can_purchase_playstyle(&"streak"))
	assert_true(um.purchase_playstyle(&"streak"))
	assert_eq(um.playstyle_rank(&"streak"), 1)
	assert_eq(um.qi, 55.0)
	assert_signal_emitted(um, "playstyle_ranks_changed")

	# Insufficient Qi for rank 2 (costs 60)
	assert_eq(um.playstyle_cost(&"streak"), 60.0)
	assert_false(um.can_purchase_playstyle(&"streak"))
	assert_false(um.purchase_playstyle(&"streak"))
	assert_eq(um.playstyle_rank(&"streak"), 1)
	assert_eq(um.qi, 55.0)

	# Grant more Qi and buy rank 2
	um.qi = 100.0
	assert_true(um.purchase_playstyle(&"streak"))
	assert_eq(um.playstyle_rank(&"streak"), 2)
	assert_eq(um.qi, 40.0)

	# Cannot buy past rank 2 or unknown id
	assert_eq(um.playstyle_cost(&"streak"), 0.0)
	assert_false(um.can_purchase_playstyle(&"streak"))
	assert_false(um.purchase_playstyle(&"streak"))
	assert_false(um.purchase_playstyle(&"nonexistent"))
	assert_eq(um.qi, 40.0)


func test_playstyle_rank1_and_rank2_getter_values():
	var um := _make_um()
	um.qi = 2000.0

	for id in um.playstyle_ids():
		assert_true(um.purchase_playstyle(id))

	assert_eq(um.streak_hits_required(), 5)
	assert_almost_eq(um.finisher_heavy_hold_multiplier(), 0.85, 0.0001)
	assert_almost_eq(um.control_duration_multiplier(), 1.2, 0.0001)
	assert_almost_eq(um.aerial_plunge_perfect_threshold(), 0.5, 0.0001)
	assert_almost_eq(um.aerial_airborne_grace_sec(), 0.15, 0.0001)
	assert_almost_eq(um.close_range_distance(), 48.0, 0.0001)
	assert_almost_eq(um.long_range_distance(), 95.0, 0.0001)
	assert_almost_eq(um.evasion_dodge_window_sec(), 0.6, 0.0001)
	assert_almost_eq(um.evasion_iframe_bonus_sec(), 0.04, 0.0001)
	assert_almost_eq(um.evasion_dodge_cooldown_bonus_sec(), 0.1, 0.0001)
	assert_almost_eq(um.execute_health_threshold(), 0.35, 0.0001)
	assert_almost_eq(um.dot_duration_multiplier(), 1.4, 0.0001)
	assert_almost_eq(um.dot_tick_damage_multiplier(), 0.9, 0.0001)
	assert_false(um.slow_burn_spread_enabled())

	for id in um.playstyle_ids():
		assert_true(um.purchase_playstyle(id))

	assert_eq(um.streak_hits_required(), 4)
	assert_almost_eq(um.finisher_heavy_hold_multiplier(), 0.70, 0.0001)
	assert_almost_eq(um.control_duration_multiplier(), 1.4, 0.0001)
	assert_almost_eq(um.aerial_plunge_perfect_threshold(), 0.42, 0.0001)
	assert_almost_eq(um.aerial_airborne_grace_sec(), 0.30, 0.0001)
	assert_almost_eq(um.close_range_distance(), 56.0, 0.0001)
	assert_almost_eq(um.long_range_distance(), 80.0, 0.0001)
	assert_almost_eq(um.evasion_dodge_window_sec(), 0.7, 0.0001)
	assert_almost_eq(um.evasion_iframe_bonus_sec(), 0.08, 0.0001)
	assert_almost_eq(um.evasion_dodge_cooldown_bonus_sec(), 0.2, 0.0001)
	assert_almost_eq(um.execute_health_threshold(), 0.40, 0.0001)
	assert_almost_eq(um.dot_duration_multiplier(), 1.8, 0.0001)
	assert_almost_eq(um.dot_tick_damage_multiplier(), 0.9, 0.0001)
	assert_true(um.slow_burn_spread_enabled())
	assert_almost_eq(um.slow_burn_spread_radius(), 30.0, 0.0001)


func test_effective_perfect_multiplier_applies_tradeoff_and_floor():
	var um := _make_um()
	um.qi = 500.0

	var dagger := WeaponStats.new()
	dagger.perfect_condition = WeaponStats.PerfectCondition.STREAK
	dagger.perfect_multiplier = 1.5

	var low_mult_dagger := WeaponStats.new()
	low_mult_dagger.perfect_condition = WeaponStats.PerfectCondition.STREAK
	low_mult_dagger.perfect_multiplier = 1.3

	var lance := WeaponStats.new()
	lance.perfect_condition = WeaponStats.PerfectCondition.TIP
	lance.perfect_multiplier = 1.75

	var saber := WeaponStats.new()
	saber.perfect_condition = WeaponStats.PerfectCondition.DODGE
	saber.perfect_multiplier = 1.5

	assert_almost_eq(um.effective_perfect_multiplier(dagger), 1.5, 0.0001)
	assert_true(um.purchase_playstyle(&"streak"))
	assert_almost_eq(um.effective_perfect_multiplier(dagger), 1.4, 0.0001)
	assert_almost_eq(um.effective_perfect_multiplier(lance), 1.75, 0.0001)

	assert_true(um.purchase_playstyle(&"streak"))
	assert_almost_eq(um.effective_perfect_multiplier(dagger), 1.3, 0.0001)
	# Floor check: 1.3 - 0.2 = 1.1 -> clamped to 1.25
	assert_almost_eq(um.effective_perfect_multiplier(low_mult_dagger), 1.25, 0.0001)

	# Evasion trades off dodge cooldown, not perfect multiplier
	assert_true(um.purchase_playstyle(&"evasion"))
	assert_true(um.purchase_playstyle(&"evasion"))
	assert_almost_eq(um.effective_perfect_multiplier(saber), 1.5, 0.0001)


func test_playstyle_offer_filtering_matches_equipped_weapons_plus_slow_burn():
	var um := _make_um()
	var bow := WeaponStats.new()
	bow.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	var lance := WeaponStats.new()
	lance.perfect_condition = WeaponStats.PerfectCondition.TIP

	var equipped := [bow, lance]
	assert_true(um.is_playstyle_offered_for_weapons(&"range_control", equipped))
	assert_true(um.is_playstyle_offered_for_weapons(&"slow_burn", equipped))
	assert_false(um.is_playstyle_offered_for_weapons(&"streak", equipped))
	assert_false(um.is_playstyle_offered_for_weapons(&"finisher", equipped))


func test_playstyle_save_restore_legacy_load_and_reset():
	var um := _make_um()
	um.qi = 300.0
	assert_true(um.purchase_playstyle(&"aerial"))
	assert_true(um.purchase_playstyle(&"aerial"))
	assert_true(um.purchase_playstyle(&"slow_burn"))

	var saved: Dictionary = um.to_save_state()
	var restored := _make_um()
	restored.apply_save_state(saved)
	assert_eq(restored.playstyle_rank(&"aerial"), 2)
	assert_eq(restored.playstyle_rank(&"slow_burn"), 1)
	assert_eq(restored.playstyle_rank(&"streak"), 0)

	# Legacy save without "playstyle_ranks" loads at rank 0 cleanly
	var legacy_saved := {"qi": 50.0}
	restored.apply_save_state(legacy_saved)
	assert_eq(restored.playstyle_rank(&"aerial"), 0)
	assert_eq(restored.playstyle_rank(&"slow_burn"), 0)

	# Reset clears all playstyle ranks
	um.reset()
	assert_eq(um.playstyle_rank(&"aerial"), 0)
	assert_eq(um.playstyle_rank(&"slow_burn"), 0)