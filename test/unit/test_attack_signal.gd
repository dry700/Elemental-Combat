extends GutTest

const AttackSignalScript := preload("res://scripts/ui/attack_signal.gd")
const EnemyCombatAIScript := preload("res://scenes/enemies/enemy_combat_ai.gd")


func test_spawn_returns_null_for_invalid_or_detached_parent() -> void:
	assert_null(AttackSignalScript.spawn(null))
	var detached := Node2D.new()
	assert_null(AttackSignalScript.spawn(detached))
	detached.free()


func test_spawn_creates_exclamation_label_with_normal_and_special_styling() -> void:
	var host := Node2D.new()
	add_child_autofree(host)

	var normal := AttackSignalScript.spawn(host, Vector2(0.0, -28.0), 0.4, false) as Label
	assert_not_null(normal)
	assert_eq(normal.text, "!")
	assert_true(normal.is_in_group("attack_signals"))
	assert_eq(normal.get_theme_color("font_color"), AttackSignalScript.NORMAL_COLOR)
	assert_eq(normal.get_theme_font_size("font_size"), 14)

	var special := AttackSignalScript.spawn(host, Vector2(0.0, -28.0), 0.5, true) as Label
	assert_not_null(special)
	assert_eq(special.text, "!")
	assert_eq(special.get_theme_color("font_color"), AttackSignalScript.SPECIAL_COLOR)
	assert_eq(special.get_theme_font_size("font_size"), 16)


func test_enemy_combat_ai_emits_attack_signal_on_telegraph() -> void:
	var enemy := Node2D.new()
	add_child_autofree(enemy)

	var stats := EnemyStats.new()
	stats.aggro_range = 100.0
	stats.attack_range = 50.0
	stats.attack_cooldown = 1.0
	stats.telegraph_duration = 0.35
	stats.special_telegraph_duration = 0.6
	stats.special_attack_every = 2

	var ai := EnemyCombatAIScript.new()
	ai.stats = stats
	enemy.add_child(ai)

	ai.update(0.016, Vector2(10.0, 0.0))  # IDLE -> CHASE
	ai.update(0.016, Vector2(10.0, 0.0))  # CHASE -> TELEGRAPH

	var signals := _child_signals(enemy)
	assert_eq(signals.size(), 1, "telegraph should emit exactly one '!' signal")
	assert_eq(signals[0].text, "!")
	assert_eq(signals[0].get_theme_color("font_color"), AttackSignalScript.NORMAL_COLOR)


func test_boss_special_telegraph_emits_signal_once_per_windup() -> void:
	var boss := load("res://scenes/enemies/boss.tscn").instantiate() as Boss
	add_child_autofree(boss)
	boss.set_attack_telegraph(true)
	boss.set_attack_telegraph(true)
	assert_eq(_child_signals(boss).size(), 1, "repeated active calls must not duplicate '!'")
	boss.set_attack_telegraph(false)
	boss.set_attack_telegraph(true)
	assert_eq(_child_signals(boss).size(), 2, "a new telegraph windup emits a fresh '!'")


func _child_signals(node: Node) -> Array[Label]:
	var found: Array[Label] = []
	for child in node.get_children():
		if child is Label and child.is_in_group("attack_signals"):
			found.append(child as Label)
	return found
