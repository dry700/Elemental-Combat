extends GutTest

const ABILITY_CONTROLLER := preload("res://scenes/enemies/enemy_ability_controller.gd")
const ABILITY_DATA := preload("res://scenes/enemies/enemy_ability_data.gd")

var controller: EnemyAbilityController
var target: Node2D


func before_each() -> void:
	var owner := Node2D.new()
	owner.add_to_group("enemies")
	add_child_autofree(owner)
	controller = ABILITY_CONTROLLER.new() as EnemyAbilityController
	var data := ABILITY_DATA.new() as EnemyAbilityData
	data.element = Elements.THO
	data.cooldown = 2.0
	data.telegraph_duration = 0.5
	data.active_duration = 0.2
	data.radius = 40.0
	data.damage = 7.0
	data.knockback_strength = 55.0
	data.charge = 2
	controller.ability = data
	owner.add_child(controller)
	target = Node2D.new()
	target.global_position = Vector2(100.0, 60.0)
	add_child_autofree(target)


func after_each() -> void:
	for projectile in get_tree().get_nodes_in_group("enemy_ability_projectiles"):
		projectile.queue_free()
	for cloud in SteamCloud._active_clouds.duplicate():
		if is_instance_valid(cloud):
			cloud.queue_free()
	SteamCloud._active_clouds.clear()
	await get_tree().process_frame


func test_enemy_ability_telegraph_tracks_target_until_commit_then_locks_impact() -> void:
	assert_true(controller.try_start(target))
	var telegraph := controller.get("_telegraph") as EnemyAbilityTelegraph
	assert_eq(telegraph.element, Elements.THO)
	assert_eq(telegraph.global_position, Vector2(100.0, 60.0))

	target.global_position = Vector2(140.0, 80.0)
	controller.update(0.25, target)
	assert_eq(telegraph.global_position, Vector2(140.0, 80.0))
	controller.update(0.25, target)

	assert_eq(controller.get_committed_position(), Vector2(140.0, 80.0))
	assert_false(telegraph.visible)
	assert_true(controller.is_busy())
	var hitbox := controller.get("_hitbox") as Hitbox
	assert_true(hitbox.monitoring)
	assert_eq(hitbox.global_position, Vector2(140.0, 80.0))
	assert_eq(hitbox.element, Elements.THO)
	assert_eq(hitbox.charge, 2)
	assert_eq(hitbox.damage, 7.0)
	assert_eq((hitbox.get_child(0) as CollisionShape2D).shape.radius, 40.0)

	target.global_position = Vector2(220.0, 80.0)
	controller.update(0.1, target)
	assert_eq(controller.get_committed_position(), Vector2(140.0, 80.0))
	assert_eq(hitbox.global_position, Vector2(140.0, 80.0))


func test_enemy_ability_projectile_fires_toward_locked_aim_point() -> void:
	controller.ability.delivery = EnemyAbilityData.Delivery.PROJECTILE
	controller.ability.element = Elements.KIM
	controller.ability.projectile_speed = 170.0
	controller.ability.damage = 5.0
	assert_true(controller.try_start(target))

	target.global_position = Vector2(160.0, 80.0)
	controller.update(0.5, target)
	assert_eq(controller.get_committed_position(), Vector2(160.0, 80.0))

	var projectiles := get_tree().get_nodes_in_group("enemy_ability_projectiles")
	assert_eq(projectiles.size(), 1)
	var projectile := projectiles[0] as ArrowProjectile
	assert_not_null(projectile)
	assert_eq(projectile.element, Elements.KIM)
	assert_eq(projectile.damage, 5.0)
	assert_almost_eq(projectile.direction.angle(), Vector2(160.0, 80.0).angle(), 0.001)
	assert_false((controller.get("_hitbox") as Hitbox).monitoring)


func test_enemy_ability_cooldown_prevents_immediate_recast() -> void:
	assert_true(controller.try_start(target))
	controller.update(0.5, target)
	controller.update(0.2, target)
	assert_false(controller.try_start(target))
	controller.update(1.9, null)
	assert_true(controller.try_start(target))


func test_enemy_ability_rejects_out_of_range_and_obscured_targets() -> void:
	controller.ability.activation_range = 80.0
	controller.update_for_target(0.01, target)
	assert_false(controller.is_busy(), "target beyond the ability range should not start a tell")

	target.global_position = Vector2(50.0, 0.0)
	var cloud := SteamCloud.new()
	cloud.radius = 20.0
	cloud.lifetime = 100.0
	add_child_autofree(cloud)
	cloud.global_position = target.global_position
	controller.update_for_target(0.01, target)
	assert_false(controller.is_busy(), "an obscured target should not start a new ability")

	cloud.queue_free()
	SteamCloud._active_clouds.clear()
	controller.update_for_target(0.01, target)
	assert_true(controller.is_busy())


func test_enemy_ability_interrupt_cleans_up_telegraph_and_active_hitbox() -> void:
	assert_true(controller.try_start(target))
	controller.update(0.1, target, true)
	assert_false(controller.is_busy())
	assert_false((controller.get("_telegraph") as Node2D).visible)

	assert_true(controller.try_start(target))
	controller.update(0.5, target)
	var hitbox := controller.get("_hitbox") as Hitbox
	assert_true(hitbox.monitoring)
	controller.update(0.01, target, true)
	assert_false(controller.is_busy())
	assert_false(hitbox.monitoring)
