extends GutTest

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const RustShellTestOwner := preload("res://test/helpers/rust_shell_test_owner.gd")

var player: Player
var target_owner: RustShellTestOwner
var target: ElementalCombatant


func before_each() -> void:
	UpgradeManager.reset()
	player = PLAYER_SCENE.instantiate() as Player
	add_child_autofree(player)
	target_owner = RustShellTestOwner.new()
	add_child_autofree(target_owner)
	target = target_owner.elemental


func after_each() -> void:
	UpgradeManager.reset()


func _purchase_kim_favor() -> void:
	UpgradeManager.award_qi(200.0)
	var pair: Array[StringName] = [Elements.KIM, Elements.THUY]
	assert_true(UpgradeManager.purchase_sinh_rank1(pair))
	assert_true(UpgradeManager.purchase_sinh_rank2(pair, Elements.KIM))


func _condensation_hit(source: Node, damage: float = 0.0) -> HitData:
	var hit_data := HitData.new(damage, Vector2.ZERO, source)
	hit_data.element = Elements.KIM
	hit_data.charge = 1
	return hit_data


func test_rank2_kim_favor_applies_rust_shell_and_disables_only_the_reacting_enemy() -> void:
	_purchase_kim_favor()
	target.status.apply(Elements.THUY, 1)

	target.handle_hit(_condensation_hit(player))

	assert_true(target.rust_shell.active)
	assert_true(target.is_disabled())
	assert_almost_eq(target.rust_shell.max_shell_health, 25.0, 0.01)
	assert_almost_eq(target.rust_shell.get_remaining_duration(), 4.0, 0.01)
	assert_false(player.elemental.is_disabled())
	assert_not_null(target_owner.get_node_or_null("RustShellVisual"))


func test_direct_external_hits_damage_rust_shell_once_and_still_use_target_armor() -> void:
	_purchase_kim_favor()
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))
	var health_before := target_owner.health

	var incoming := HitData.new(8.0, Vector2.ZERO, player)
	target_owner.hurtbox.take_hit(incoming)

	assert_almost_eq(target.rust_shell.shell_health, 17.0, 0.01)
	assert_almost_eq(target_owner.health, health_before - 8.0 * 100.0 / 130.0, 0.01)


func test_rust_shell_intercepts_bonus_damage_once() -> void:
	_purchase_kim_favor()
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))

	target.bonus_damage_dealt.emit(5.0)
	await get_tree().process_frame

	assert_almost_eq(target.rust_shell.shell_health, 20.0, 0.01)


func test_breaking_rust_shell_hit_is_mitigated_and_causes_one_burst() -> void:
	_purchase_kim_favor()
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))
	var health_before := target_owner.health
	var visual := target_owner.get_node("RustShellVisual") as RustShellVisual

	target_owner.hurtbox.take_hit(HitData.new(100.0, Vector2.ZERO, player))

	var direct_damage := 100.0 * 100.0 / 130.0
	var burst_damage := 10.0 * 100.0 / 110.0
	assert_false(target.rust_shell.active)
	assert_false(target.is_disabled())
	assert_eq(visual._state, RustShellVisual.State.BREAKING)
	assert_almost_eq(target_owner.health, health_before - direct_damage - burst_damage, 0.01)


func test_natural_rust_shell_expiry_releases_without_burst() -> void:
	_purchase_kim_favor()
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))
	var health_before := target_owner.health
	var visual := target_owner.get_node("RustShellVisual") as RustShellVisual

	target.rust_shell.tick(4.0)

	assert_false(target.rust_shell.active)
	assert_false(target.is_disabled())
	assert_eq(target_owner.health, health_before)
	assert_eq(visual._state, RustShellVisual.State.EXPIRING)


func test_control_resistance_rejects_rust_shell() -> void:
	_purchase_kim_favor()
	target.cc_resistance.configure(0, 8.0)
	target.apply_control_slow(0.9, 0.1, player)
	target.status.apply(Elements.THUY, 1)

	target.handle_hit(_condensation_hit(player))

	assert_false(target.rust_shell.active)
	assert_false(target.is_disabled())


func test_rank1_does_not_create_rust_shell() -> void:
	UpgradeManager.award_qi(200.0)
	var pair: Array[StringName] = [Elements.KIM, Elements.THUY]
	assert_true(UpgradeManager.purchase_sinh_rank1(pair))
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))
	assert_false(target.rust_shell.active)


func test_thuy_favor_keeps_tidal_wave_and_does_not_create_rust_shell() -> void:
	UpgradeManager.reset()
	UpgradeManager.award_qi(200.0)
	var pair: Array[StringName] = [Elements.KIM, Elements.THUY]
	assert_true(UpgradeManager.purchase_sinh_rank1(pair))
	assert_true(UpgradeManager.purchase_sinh_rank2(pair, Elements.THUY))
	target.status.clear()
	target.status.apply(Elements.THUY, 1)
	target.handle_hit(_condensation_hit(player))
	assert_false(target.rust_shell.active)
	assert_lt(target_owner.health, 1000.0, "Thủy favor should still emit its Tidal Wave damage")


func test_non_player_condensation_does_not_apply_the_players_rust_shell_favor() -> void:
	_purchase_kim_favor()
	var non_player_source := Node2D.new()
	add_child_autofree(non_player_source)
	target.status.apply(Elements.THUY, 1)

	target.handle_hit(_condensation_hit(non_player_source))

	assert_false(target.rust_shell.active)


func test_rust_shell_interrupts_enemy_combat_ai() -> void:
	var combat_ai := EnemyCombatAI.new()
	combat_ai.stats = EnemyStats.new()
	target_owner.add_child(combat_ai)
	combat_ai._state = EnemyCombatAI.State.TELEGRAPH
	combat_ai._hitbox.enable()
	target.rust_shell.apply(100.0, 2.0, player, target_owner)

	combat_ai.update(0.016, Vector2.ZERO)

	assert_eq(combat_ai._state, EnemyCombatAI.State.COOLDOWN)
	assert_false(combat_ai._hitbox.monitoring)
