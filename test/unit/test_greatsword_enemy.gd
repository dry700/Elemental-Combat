extends GutTest

const GreatswordEnemyScene := preload("res://scenes/enemies/greatsword_enemy.tscn")
const GreatswordStats := preload("res://scripts/resources/enemies/greatsword_enemy_stats.tres")


func test_greatsword_enemy_initializes_with_weapon_and_stats() -> void:
	var enemy := GreatswordEnemyScene.instantiate() as Node2D
	enemy.set("enemy_stats", GreatswordStats)
	enemy.set("starting_element", Elements.KIM)
	add_child_autofree(enemy)

	assert_true(enemy.is_in_group("enemies"))
	assert_not_null(enemy.get_node_or_null("WeaponPivot/WeaponSprite"))
	assert_eq(enemy.get("elemental").innate_element, Elements.KIM)
	assert_almost_eq(float(enemy.call("get_health_ratio")), 1.0, 0.001)


func test_normal_and_charged_attack_cycle_and_hitbox_scaling() -> void:
	var enemy := GreatswordEnemyScene.instantiate() as Node2D
	var stats := GreatswordStats.duplicate() as EnemyStats
	stats.special_attack_every = 2
	stats.telegraph_duration = 0.25
	stats.special_telegraph_duration = 0.5
	stats.active_window = 0.12
	stats.damage = 10.0
	stats.knockback_strength = 100.0
	enemy.set("enemy_stats", stats)
	add_child_autofree(enemy)

	# 1st attack: normal
	enemy.call("_start_windup")
	assert_false(bool(enemy.call("is_charged_attack")), "first attack should be normal")
	var normal_signals := _attack_signals(enemy)
	assert_eq(normal_signals.size(), 1)
	assert_eq(normal_signals[0].text, "!")

	enemy.call("_start_swing")
	var hitbox: Hitbox = enemy.get("_hitbox")
	assert_almost_eq(hitbox.damage, 10.0, 0.01)
	assert_almost_eq(hitbox.knockback_strength, 100.0, 0.01)
	assert_eq(hitbox.charge, 1)
	assert_true(hitbox.monitoring)
	enemy.call("_end_swing")
	assert_false(hitbox.monitoring)

	# 2nd attack: charged (special_attack_every = 2)
	enemy.call("_start_windup")
	assert_true(bool(enemy.call("is_charged_attack")), "second attack should be charged")
	enemy.call("_start_swing")
	assert_almost_eq(hitbox.damage, 10.0 * float(enemy.get("charged_damage_mult")), 0.01)
	assert_almost_eq(hitbox.knockback_strength, 100.0 * float(enemy.get("charged_knockback_mult")), 0.01)
	assert_eq(hitbox.charge, 2)
	enemy.call("_end_swing")
	assert_false(hitbox.monitoring)


func test_interrupt_disables_hitbox_and_resets_to_cooldown() -> void:
	var enemy := GreatswordEnemyScene.instantiate() as Node2D
	enemy.set("enemy_stats", GreatswordStats)
	add_child_autofree(enemy)

	enemy.call("_start_windup")
	enemy.call("_start_swing")
	var hitbox: Hitbox = enemy.get("_hitbox")
	assert_true(hitbox.monitoring)
	enemy.call("interrupt_attack")
	assert_false(hitbox.monitoring)


func test_tho_charged_attack_uses_committed_seismic_slam_area() -> void:
	var enemy := GreatswordEnemyScene.instantiate() as GreatswordEnemy
	var stats := (load("res://scripts/resources/enemies/tho_greatsword_stats.tres") as EnemyStats).duplicate() as EnemyStats
	stats.special_attack_every = 1
	stats.special_telegraph_duration = 0.5
	enemy.enemy_stats = stats
	enemy.starting_element = Elements.THO
	add_child_autofree(enemy)

	var player := Node2D.new()
	player.global_position = Vector2(70.0, 0.0)
	add_child_autofree(player)
	enemy._start_windup(player)

	var controller := enemy.get("_signature_ability") as EnemyAbilityController
	assert_true(enemy.is_charged_attack())
	assert_true(enemy.get("_is_elemental_slam"))
	assert_eq(controller.ability.element, Elements.THO)
	assert_true(controller.is_busy())
	controller.update(0.5, null)
	assert_true((controller.get("_hitbox") as Hitbox).monitoring)

	enemy._start_swing()
	assert_false((enemy.get("_hitbox") as Hitbox).monitoring, "the slam replaces rather than stacks with the sword cleave")
	assert_eq(enemy.get("_state"), GreatswordEnemy.State.SWING)


func _attack_signals(node: Node) -> Array[Label]:
	var out: Array[Label] = []
	for child in node.get_children():
		if child is Label and child.is_in_group("attack_signals"):
			out.append(child as Label)
	return out
