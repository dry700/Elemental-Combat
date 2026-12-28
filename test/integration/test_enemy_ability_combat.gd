extends GutTest

const PLAYER_SCENE := preload("res://scenes/player/player.tscn")
const GREATSWORD_SCENE := preload("res://scenes/enemies/greatsword_enemy.tscn")
const STILL_SHOOTER_SCENE := preload("res://scenes/enemies/shooter_enemy_still.tscn")
const THO_GREATSWORD_STATS := preload("res://scripts/resources/enemies/tho_greatsword_stats.tres")


func test_tho_greatsword_seismic_slam_hits_the_player_hurtbox() -> void:
	var player := _make_player(Vector2(28.0, 0.0))
	var enemy := GREATSWORD_SCENE.instantiate() as GreatswordEnemy
	var stats := THO_GREATSWORD_STATS.duplicate() as EnemyStats
	stats.special_attack_every = 1
	stats.special_telegraph_duration = 0.5
	enemy.enemy_stats = stats
	enemy.starting_element = Elements.THO
	enemy.set_physics_process(false)
	add_child_autofree(enemy)

	var health_before := player.current_health
	enemy._start_windup(player)
	var controller := enemy.get("_signature_ability") as EnemyAbilityController
	controller.update(controller.ability.telegraph_duration, null)
	enemy._start_swing()
	await get_tree().physics_frame
	await get_tree().physics_frame

	assert_lt(player.current_health, health_before, "Seismic Slam should damage through the real Player Hurtbox")
	assert_false((enemy.get("_hitbox") as Hitbox).monitoring, "the slam must replace the sword swing")
	controller.update(0.2, null)


func test_every_active_stationary_elemental_shooter_aoe_hits_player_hurtbox() -> void:
	for element in [Elements.KIM, Elements.THO]:
		var player := _make_player(Vector2(80.0, 0.0))
		var shooter := STILL_SHOOTER_SCENE.instantiate() as ShooterEnemy
		shooter.starting_element = element
		shooter.set_physics_process(false)
		add_child_autofree(shooter)

		var health_before := player.current_health
		var controller := shooter.get("_signature_ability") as EnemyAbilityController
		assert_true(controller.try_start(player))
		controller.update(controller.ability.telegraph_duration, player)
		await get_tree().physics_frame
		await get_tree().physics_frame

		assert_lt(player.current_health, health_before, "%s area burst should reach the Player Hurtbox" % element)
		assert_eq(controller.ability.element, element)
		controller.update(0.2, null)


func _make_player(position: Vector2) -> Player:
	var player := PLAYER_SCENE.instantiate() as Player
	player.position = position
	player.set_physics_process(false)
	add_child_autofree(player)
	return player
