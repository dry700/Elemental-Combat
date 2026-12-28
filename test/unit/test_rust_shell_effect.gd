extends GutTest

var shell: RustShellEffect


func before_each():
	shell = RustShellEffect.new()


func test_shell_health_scales_with_owner_health_and_is_clamped():
	assert_almost_eq(RustShellEffect.calculate_shell_health(20.0), 8.0, 0.01)
	assert_almost_eq(RustShellEffect.calculate_shell_health(100.0), 25.0, 0.01)
	assert_almost_eq(RustShellEffect.calculate_shell_health(700.0), 40.0, 0.01)


func test_duration_increases_with_health_and_decreases_with_control_resistance():
	var low_health_duration := RustShellEffect.calculate_duration(20.0, 1.0)
	var high_health_duration := RustShellEffect.calculate_duration(80.0, 1.0)
	var resisted_duration := RustShellEffect.calculate_duration(80.0, 0.5)

	assert_lt(low_health_duration, high_health_duration)
	assert_lt(resisted_duration, high_health_duration)
	assert_eq(RustShellEffect.calculate_duration(80.0, 0.0), 0.0)


func test_apply_activates_bonus_armor_and_refresh_keeps_shell_damage():
	var source := Node2D.new()
	add_child_autofree(source)
	assert_true(shell.apply(100.0, 3.0, source))
	shell.damage(5.0)

	assert_true(shell.active)
	assert_eq(shell.get_bonus_armor(), RustShellEffect.BONUS_ARMOR)
	assert_almost_eq(shell.shell_health, 20.0, 0.01)
	assert_true(shell.apply(100.0, 2.0, source))
	assert_almost_eq(shell.shell_health, 20.0, 0.01)
	assert_almost_eq(shell.get_remaining_duration(), 2.0, 0.01)


func test_break_emits_bounded_burst_once_and_removes_armor():
	watch_signals(shell)
	shell.apply(100.0, 3.0, null)
	shell.damage(100.0)
	shell.damage(100.0)

	assert_false(shell.active)
	assert_eq(shell.get_bonus_armor(), 0.0)
	assert_signal_emit_count(shell, "broken", 1)
	assert_almost_eq(RustShellEffect.calculate_break_burst(100.0, 25.0), 10.0, 0.01)


func test_expiry_releases_without_break_burst():
	watch_signals(shell)
	shell.apply(100.0, 1.0, null)
	shell.tick(1.1)

	assert_false(shell.active)
	assert_eq(shell.get_bonus_armor(), 0.0)
	assert_signal_emitted(shell, "expired")
	assert_signal_not_emitted(shell, "broken")


func test_elemental_combatant_shell_contributes_disable_and_mitigation():
	var owner_node := Node2D.new()
	var combatant := ElementalCombatant.new()
	combatant.show_debug_readout = false
	add_child_autofree(owner_node)
	owner_node.add_child(combatant)
	var unencased_damage := combatant.mitigate_damage(120.0)

	assert_true(combatant.apply_rust_shell(null, 100.0, 1.0))
	assert_true(combatant.is_disabled())
	assert_lt(combatant.mitigate_damage(120.0), unencased_damage)

	combatant.tick(5.0)
	assert_false(combatant.is_disabled())
	assert_almost_eq(combatant.mitigate_damage(120.0), unencased_damage, 0.01)
