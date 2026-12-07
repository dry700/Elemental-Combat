extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"


class DummyTarget extends Node2D:
	var elemental: ElementalCombatant
	var _health_ratio: float = 1.0

	func _init() -> void:
		elemental = ElementalCombatant.new()
		add_child(elemental)

	func get_health_ratio() -> float:
		return _health_ratio


class MockHurtbox extends Hurtbox:
	var last_hit: HitData = null

	func take_hit(data: HitData) -> void:
		last_hit = data


class NonPlayerOwner extends Node2D:
	pass


var player: Player


func before_each() -> void:
	UpgradeManager.reset()
	UpgradeManager.qi = 2000.0
	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)


func after_each() -> void:
	UpgradeManager.reset()


func _make_target(pos: Vector2 = Vector2.ZERO) -> Array:
	var target := DummyTarget.new()
	add_child_autofree(target)
	target.global_position = pos
	var hurtbox := MockHurtbox.new()
	hurtbox.name = "Hurtbox"
	target.add_child(hurtbox)
	hurtbox.global_position = pos
	return [target, hurtbox]


func test_streak_upgrade_reduces_required_hits_from_six_to_five_then_four() -> void:
	# Rank 0: needs 6
	for i in 5:
		assert_false(player._advance_perfect_streak_and_check())
	assert_true(player._advance_perfect_streak_and_check())

	# Rank 1: needs 5
	player._reset_perfect_streak()
	assert_true(UpgradeManager.purchase_playstyle(&"streak"))
	for i in 4:
		assert_false(player._advance_perfect_streak_and_check())
	assert_true(player._advance_perfect_streak_and_check())

	# Rank 2: needs 4
	player._reset_perfect_streak()
	assert_true(UpgradeManager.purchase_playstyle(&"streak"))
	for i in 3:
		assert_false(player._advance_perfect_streak_and_check())
	assert_true(player._advance_perfect_streak_and_check())


func test_point_blank_and_range_control_scale_hitbox_and_arrows() -> void:
	var pair := _make_target(Vector2(45, 0))
	var hurtbox := pair[1] as MockHurtbox

	# Point-blank on Hitbox: 45px fails at rank 0 (40px), passes at rank 1 (48px)
	var hb := Hitbox.new()
	add_child_autofree(hb)
	hb.perfect_condition = WeaponStats.PerfectCondition.CLOSE_RANGE
	hb.attack_origin = Vector2.ZERO
	hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"point_blank"))
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	# Point-blank on Arrow: 52px fails at rank 1 (48px), passes at rank 2 (56px)
	hurtbox.global_position = Vector2(52, 0)
	var arrow1 := ArrowProjectile.new()
	add_child_autofree(arrow1)
	arrow1.perfect_condition = WeaponStats.PerfectCondition.CLOSE_RANGE
	arrow1.spawn_position = Vector2.ZERO
	arrow1._resolve_hit(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"point_blank"))
	var arrow2 := ArrowProjectile.new()
	add_child_autofree(arrow2)
	arrow2.perfect_condition = WeaponStats.PerfectCondition.CLOSE_RANGE
	arrow2.spawn_position = Vector2.ZERO
	arrow2._resolve_hit(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	# Range control on Arrow & Hitbox: 98px fails at rank 0 (110px), passes at rank 1 (95px);
	# 84px fails at rank 1 (95px), passes at rank 2 (80px).
	hurtbox.global_position = Vector2(98, 0)
	var long_hb := Hitbox.new()
	add_child_autofree(long_hb)
	long_hb.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	long_hb.attack_origin = Vector2.ZERO
	long_hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"range_control"))
	long_hb.enable()
	long_hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	hurtbox.global_position = Vector2(84, 0)
	var long_arrow1 := ArrowProjectile.new()
	add_child_autofree(long_arrow1)
	long_arrow1.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	long_arrow1.spawn_position = Vector2.ZERO
	long_arrow1._resolve_hit(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"range_control"))
	var long_arrow2 := ArrowProjectile.new()
	add_child_autofree(long_arrow2)
	long_arrow2.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	long_arrow2.spawn_position = Vector2.ZERO
	long_arrow2._resolve_hit(hurtbox)
	assert_true(hurtbox.last_hit.perfect)


func test_execute_and_evasion_thresholds_and_dodge_tradeoff() -> void:
	var pair := _make_target(Vector2.ZERO)
	var target := pair[0] as DummyTarget
	var hurtbox := pair[1] as MockHurtbox

	# Execute: 34% HP fails at rank 0 (30%), passes at rank 1 (35%);
	# 39% HP fails at rank 1, passes at rank 2 (40%).
	var hb := Hitbox.new()
	add_child_autofree(hb)
	hb.perfect_condition = WeaponStats.PerfectCondition.LOW_HEALTH
	target._health_ratio = 0.34
	hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"execute"))
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	target._health_ratio = 0.39
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"execute"))
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	# Evasion: dodge window 0.5 -> 0.6 -> 0.7; i-frames +0.04/+0.08; cooldown +0.1/+0.2
	hb.enable()
	hb.perfect_condition = WeaponStats.PerfectCondition.DODGE
	hb.time_since_dodge = 0.58
	hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"evasion"))
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	hb.enable()
	hb.time_since_dodge = 0.68
	hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect)

	assert_true(UpgradeManager.purchase_playstyle(&"evasion"))
	hb.enable()
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	# Verify Player dodge applies i-frame bonus and cooldown penalty
	Input.action_press("dodge")
	player._try_start_dodge()
	Input.action_release("dodge")
	assert_almost_eq(player._dodge_cooldown_timer, player.dodge_cooldown + 0.2, 0.001)
	assert_almost_eq(player._active_dodge_iframe_window.y, player.dodge_iframe_window.y + 0.08, 0.001)


func test_aerial_lowers_plunge_threshold_keeps_charge_at_0_6_and_grants_airborne_grace() -> void:
	# Plunge threshold on Hitbox and Player._trigger_plunge_impact() + Charge trap check
	var hammer := WeaponStats.new()
	hammer.damage = 10.0
	hammer.perfect_condition = WeaponStats.PerfectCondition.PLUNGE
	hammer.perfect_multiplier = 2.0
	hammer.innate_element = Elements.THO
	hammer.weight = WeaponStats.Weight.HEAVY
	player._active_weapon = hammer
	player.global_position = Vector2.ZERO

	var pair := _make_target(Vector2(10, 0))
	var hurtbox := pair[1] as MockHurtbox

	# Intensity 0.52: at rank 0 -> not perfect, charge 1.
	player._trigger_plunge_impact(0.52)
	assert_false(hurtbox.last_hit.perfect)
	assert_eq(hurtbox.last_hit.charge, 1)

	# Rank 1 (plunge threshold 0.5, penalty -0.1 -> mult 1.9): intensity 0.52 IS perfect, charge STAYS 1!
	assert_true(UpgradeManager.purchase_playstyle(&"aerial"))
	hurtbox.last_hit = null
	player._trigger_plunge_impact(0.52)
	assert_not_null(hurtbox.last_hit)
	assert_true(hurtbox.last_hit.perfect)
	assert_eq(hurtbox.last_hit.charge, 1, "Aerial must never lower the 0.6 reaction Charge threshold")
	var expected_dmg := 10.0 * (1.0 + 0.52) * 1.9
	assert_almost_eq(hurtbox.last_hit.damage, expected_dmg, 0.01)

	# Rank 2 (plunge threshold 0.42): intensity 0.45 is perfect on Hitbox too
	assert_true(UpgradeManager.purchase_playstyle(&"aerial"))
	var hb := Hitbox.new()
	add_child_autofree(hb)
	hb.perfect_condition = WeaponStats.PerfectCondition.PLUNGE
	hb.is_plunge = true
	hb.plunge_intensity = 0.45
	hb._on_area_entered(hurtbox)
	assert_true(hurtbox.last_hit.perfect)

	# Airborne grace window after landing
	var twin_swords := WeaponStats.new()
	twin_swords.perfect_condition = WeaponStats.PerfectCondition.AIRBORNE
	twin_swords.perfect_multiplier = 1.5
	player._active_weapon = twin_swords
	player.state = Player.State.IDLE
	player._time_since_airborne = 0.25
	player._configure_hitbox_for_current_swing()
	assert_true(player.hitbox.wielder_is_airborne, "0.25s is within Rank 2 0.30s grace window")
	assert_almost_eq(player.hitbox.perfect_multiplier, 1.3, 0.001, "matching weapon receives -0.2 penalty")

	player._time_since_airborne = 0.35
	player._configure_hitbox_for_current_swing()
	assert_false(player.hitbox.wielder_is_airborne)


func test_enemy_owned_hitbox_never_benefits_from_player_upgrades() -> void:
	assert_true(UpgradeManager.purchase_playstyle(&"execute"))
	assert_true(UpgradeManager.purchase_playstyle(&"execute"))

	var enemy_owner := NonPlayerOwner.new()
	add_child_autofree(enemy_owner)
	var enemy_hb := Hitbox.new()
	enemy_owner.add_child(enemy_hb)
	enemy_hb.owner = enemy_owner
	enemy_hb.perfect_condition = WeaponStats.PerfectCondition.LOW_HEALTH

	var pair := _make_target(Vector2.ZERO)
	var target := pair[0] as DummyTarget
	var hurtbox := pair[1] as MockHurtbox
	target._health_ratio = 0.38  # Above 0.30 baseline, below 0.40 Execute Rank 2

	enemy_hb._on_area_entered(hurtbox)
	assert_false(hurtbox.last_hit.perfect, "enemy hitbox must not inherit player Execute threshold")
