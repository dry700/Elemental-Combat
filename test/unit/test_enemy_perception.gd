extends GutTest

const EnemyCombatAIScript := preload("res://scenes/enemies/enemy_combat_ai.gd")
const EnemyStatsScript := preload("res://scenes/enemies/enemy_stats.gd")
const BossStatsScript := preload("res://scripts/resources/enemies/boss_stats.gd")

const ORDINARY_RANGE_BASELINES := {
	"res://scripts/resources/enemies/thuy_spirit_stats.tres": 85.0,
	"res://scripts/resources/enemies/thuy_greatsword_stats.tres": 135.0,
	"res://scripts/resources/enemies/tho_spirit_stats.tres": 100.0,
	"res://scripts/resources/enemies/tho_greatsword_stats.tres": 120.0,
	"res://scripts/resources/enemies/neutral_brawler_stats.tres": 75.0,
	"res://scripts/resources/enemies/moc_spirit_stats.tres": 80.0,
	"res://scripts/resources/enemies/mini_boss_stats.tres": 110.0,
	"res://scripts/resources/enemies/kim_spirit_stats.tres": 80.0,
	"res://scripts/resources/enemies/hoa_spirit_stats.tres": 110.0,
	"res://scripts/resources/enemies/kim_greatsword_stats.tres": 135.0,
	"res://scripts/resources/enemies/hoa_greatsword_stats.tres": 140.0,
	"res://scripts/resources/enemies/greatsword_enemy_stats.tres": 130.0,
}


func before_each() -> void:
	for cloud in SteamCloud._active_clouds.duplicate():
		if is_instance_valid(cloud):
			cloud.queue_free()
	SteamCloud._active_clouds.clear()


func test_enemy_perception_default_and_script_authored_ranges_are_increased() -> void:
	assert_almost_eq(EnemyStatsScript.new().aggro_range, 108.0, 0.001)
	assert_almost_eq(_script_default_range("res://scenes/enemies/shooter_enemy.gd"), 240.0, 0.001)
	assert_almost_eq(_script_default_range("res://scenes/enemies/flying_enemy.gd"), 216.0, 0.001)
	assert_almost_eq(_script_default_range("res://scenes/enemies/swooper_enemy.gd"), 264.0, 0.001)


func test_enemy_perception_authored_ordinary_ranges_increase_by_twenty_percent() -> void:
	for resource_path in ORDINARY_RANGE_BASELINES:
		var stats := load(resource_path) as EnemyStats
		assert_not_null(stats, "enemy stats should load: %s" % resource_path)
		assert_almost_eq(
			stats.aggro_range,
			float(ORDINARY_RANGE_BASELINES[resource_path]) * 1.2,
			0.001,
			"ordinary range should widen by 20%%: %s" % resource_path
		)


func test_enemy_perception_boss_ranges_remain_unchanged() -> void:
	assert_almost_eq(BossStatsScript.new().aggro_range, 90.0, 0.001)
	var tho_boss := load("res://scripts/resources/enemies/tho_nguu_boss_stats.tres") as BossStats
	var ember_tide_boss := load("res://scripts/resources/enemies/ember_tide_boss_stats.tres") as BossStats
	assert_not_null(tho_boss)
	assert_not_null(ember_tide_boss)
	assert_almost_eq(tho_boss.aggro_range, 400.0, 0.001)
	assert_almost_eq(ember_tide_boss.aggro_range, 110.0, 0.001)


func test_enemy_perception_ai_notices_at_new_boundary_and_drops_aggro_outside() -> void:
	var stats := EnemyStatsScript.new()
	stats.aggro_range = 108.0
	stats.attack_range = 1.0
	var ai := _make_ai(stats)

	ai.update(0.016, Vector2(108.0, 0.0))
	assert_true(ai.is_engaged(), "player at the inclusive aggro boundary should be noticed")
	assert_true(ai.should_chase())

	ai.update(0.016, Vector2(109.0, 0.0))
	assert_false(ai.is_engaged(), "player beyond aggro range should end engagement")
	assert_false(ai.should_chase())


func test_enemy_perception_steam_cloud_blocks_and_ends_chase() -> void:
	var stats := EnemyStatsScript.new()
	stats.aggro_range = 108.0
	stats.attack_range = 1.0
	var ai := _make_ai(stats)
	var cloud := _make_cloud(Vector2(50.0, 0.0))

	ai.update(0.016, Vector2(50.0, 0.0))
	assert_false(ai.is_engaged(), "a target obscured by SteamCloud should not start aggro")

	cloud.queue_free()
	SteamCloud._active_clouds.clear()
	ai.update(0.016, Vector2(50.0, 0.0))
	assert_true(ai.should_chase())

	_make_cloud(Vector2(50.0, 0.0))
	ai.update(0.016, Vector2(50.0, 0.0))
	assert_false(ai.should_chase(), "SteamCloud should end an active chase")


func test_enemy_perception_stationary_target_does_not_chase() -> void:
	var stats := EnemyStatsScript.new()
	stats.aggro_range = 108.0
	stats.attack_range = 1.0
	var ai := _make_ai(stats, false)

	ai.update(0.016, Vector2(50.0, 0.0))
	assert_true(ai.is_engaged(), "stationary enemy should still notice a nearby player")
	assert_false(ai.should_chase(), "stationary enemy must not move toward the player")


func _make_ai(stats: EnemyStats, can_chase: bool = true) -> EnemyCombatAI:
	var owner_body := Node2D.new()
	add_child_autofree(owner_body)
	var ai := EnemyCombatAIScript.new() as EnemyCombatAI
	ai.stats = stats
	ai.can_chase = can_chase
	owner_body.add_child(ai)
	return ai


func _make_cloud(position: Vector2) -> SteamCloud:
	var cloud := SteamCloud.new()
	cloud.radius = 12.0
	cloud.lifetime = 100.0
	add_child_autofree(cloud)
	cloud.global_position = position
	return cloud


func _script_default_range(path: String) -> float:
	var enemy_script := load(path) as Script
	var enemy_instance: Object = enemy_script.new()
	var aggro_range := float(enemy_instance.get("aggro_range"))
	var elemental := enemy_instance.get("elemental") as Node
	if elemental != null:
		elemental.free()
	enemy_instance.free()
	return aggro_range
