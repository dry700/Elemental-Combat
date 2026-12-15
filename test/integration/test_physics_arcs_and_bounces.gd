extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const BOW_PATH := "res://scripts/resources/weapons/training_bow.tres"
const CaltropScript := preload("res://scripts/reactions/caltrop.gd")
const WorldMotionScript := preload("res://scripts/combat/world_motion.gd")


class DummyHurtbox extends Hurtbox:
	var last_hit: HitData = null

	func take_hit(data: HitData) -> void:
		last_hit = data


func _add_floor(top: float) -> StaticBody2D:
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = WorldMotionScript.SOLID
	floor_body.collision_mask = 0
	floor_body.position = Vector2(0.0, top + 5.0)
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(400.0, 10.0)
	shape.shape = rect
	floor_body.add_child(shape)
	add_child_autofree(floor_body)
	return floor_body


func test_upward_burst_returns_count_within_half_arc() -> void:
	assert_eq(Projectile.upward_burst(0).size(), 0)
	var half_arc := 110.0
	var dirs := Projectile.upward_burst(6, half_arc)
	assert_eq(dirs.size(), 6)
	for dir in dirs:
		var angle_from_up := rad_to_deg(absf(Vector2.UP.angle_to(dir)))
		assert_true(angle_from_up <= half_arc + 0.01, "direction must stay within half-arc")


func test_fragment_bounces_once_then_expires_and_drops_caltrop_only_when_enabled() -> void:
	_add_floor(100.0)
	var room := RoomController.new()
	var exit_node := RoomExit.new()
	exit_node.name = "Exit"
	room.add_child(exit_node)
	add_child_autofree(room)

	# 1) Bounce once without dropping a caltrop
	var plain := Projectile.new()
	plain.position = Vector2(-20.0, 95.0)
	plain.direction = Vector2(0.5, 1.0).normalized()
	plain.configure_arc_fragment(100.0)
	plain.leaves_hazard_on_expiry = false
	room.add_child(plain)
	plain.set_physics_process(false)

	# 2) Bounce once then drop a caltrop on second hit
	var hazard_frag := Projectile.new()
	hazard_frag.position = Vector2(20.0, 95.0)
	hazard_frag.direction = Vector2(0.5, 1.0).normalized()
	hazard_frag.configure_arc_fragment(100.0)
	hazard_frag.leaves_hazard_on_expiry = true
	room.add_child(hazard_frag)
	hazard_frag.set_physics_process(false)

	await get_tree().physics_frame

	# First hit: both bounce upward with damped velocity, neither freed
	plain._physics_process(0.1)
	hazard_frag._physics_process(0.1)
	assert_false(plain.is_queued_for_deletion())
	assert_false(hazard_frag.is_queued_for_deletion())
	assert_lt(plain.motion.velocity.y, 0.0, "bounce must reflect upward")
	assert_lt(hazard_frag.motion.velocity.y, 0.0)

	# Step until both fall back onto the floor and hit a second time
	for _i in 30:
		if not plain.is_queued_for_deletion():
			plain._physics_process(0.05)
		if not hazard_frag.is_queued_for_deletion():
			hazard_frag._physics_process(0.05)

	assert_true(plain.is_queued_for_deletion())
	assert_true(hazard_frag.is_queued_for_deletion())
	await get_tree().process_frame

	var caltrops: Array = []
	for child in room.get_children():
		if child is Caltrop:
			caltrops.append(child)
	assert_eq(caltrops.size(), 1, "only leaves_hazard_on_expiry=true drops a Caltrop")


func test_arrow_damage_ratio_and_effective_range_falloff() -> void:
	var arrow := ArrowProjectile.new()
	arrow.damage = 10.0
	arrow.element = Elements.MOC
	arrow.charge = 2
	arrow.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	arrow.perfect_multiplier = 1.5
	arrow.spawn_position = Vector2.ZERO
	arrow.effective_range = 180.0
	add_child_autofree(arrow)

	# Neutral within / at effective range, full ratio & Perfect Hit allowed from 110..180
	assert_almost_eq(arrow._damage_ratio(100.0), 1.0, 0.001)
	assert_almost_eq(arrow._damage_ratio(180.0), 1.0, 0.001)
	# Linearly drops across FALLOFF_DISTANCE (50 px) down to MIN_DAMAGE_RATIO (0.4)
	assert_almost_eq(arrow._damage_ratio(205.0), 0.7, 0.001)
	assert_almost_eq(arrow._damage_ratio(230.0), 0.4, 0.001)
	assert_almost_eq(arrow._damage_ratio(400.0), 0.4, 0.001)

	# Hit past effective range: 40% damage, LONG_RANGE Perfect Hit blocked, element & charge intact
	var target := Node2D.new()
	add_child_autofree(target)
	var hurtbox := DummyHurtbox.new()
	target.add_child(hurtbox)
	hurtbox.global_position = Vector2(230.0, 0.0)

	arrow._resolve_hit(hurtbox)
	assert_not_null(hurtbox.last_hit)
	assert_false(hurtbox.last_hit.perfect, "LONG_RANGE perfect hit is blocked past effective_range")
	assert_almost_eq(hurtbox.last_hit.damage, 4.0, 0.001)
	assert_eq(hurtbox.last_hit.element, Elements.MOC)
	assert_eq(hurtbox.last_hit.charge, 2)

	# Within [110, 180]: full damage AND LONG_RANGE Perfect Hit succeeds
	var arrow_in_range := ArrowProjectile.new()
	arrow_in_range.damage = 10.0
	arrow_in_range.perfect_condition = WeaponStats.PerfectCondition.LONG_RANGE
	arrow_in_range.perfect_multiplier = 1.5
	arrow_in_range.spawn_position = Vector2.ZERO
	arrow_in_range.effective_range = 180.0
	add_child_autofree(arrow_in_range)
	hurtbox.global_position = Vector2(150.0, 0.0)
	arrow_in_range._resolve_hit(hurtbox)
	assert_true(hurtbox.last_hit.perfect)
	assert_almost_eq(hurtbox.last_hit.damage, 15.0, 0.001)


func test_arrow_with_zero_effective_range_never_drops_or_loses_damage() -> void:
	var arrow := ArrowProjectile.new()
	arrow.damage = 10.0
	arrow.effective_range = 0.0
	arrow.direction = Vector2.RIGHT
	arrow.speed = 200.0
	arrow.lifetime = 5.0
	arrow.spawn_position = Vector2.ZERO
	add_child_autofree(arrow)
	arrow.set_physics_process(false)

	assert_almost_eq(arrow._damage_ratio(500.0), 1.0, 0.001)
	arrow._physics_process(0.5)
	arrow._physics_process(0.5)
	assert_almost_eq(arrow.motion.gravity_scale, 0.0, 0.0001)
	assert_almost_eq(arrow.global_position.y, 0.0, 0.001)


func test_arrow_drops_and_rotates_direction_past_effective_range() -> void:
	var arrow := ArrowProjectile.new()
	arrow.effective_range = 50.0
	arrow.direction = Vector2.RIGHT
	arrow.speed = 200.0
	arrow.lifetime = 3.0
	arrow.spawn_position = Vector2.ZERO
	add_child_autofree(arrow)
	arrow.set_physics_process(false)
	assert_almost_eq(arrow.radius, 5.0, 0.001)

	# Before reaching effective_range -> zero gravity, flies flat
	arrow._physics_process(0.1)
	assert_almost_eq(arrow.motion.gravity_scale, 0.0, 0.0001)
	assert_almost_eq(arrow.global_position.y, 0.0, 0.001)

	# Cross 50px -> gravity turns on and arrow tips downward
	arrow._physics_process(0.2)
	arrow._physics_process(0.1)
	assert_almost_eq(arrow.motion.gravity_scale, 1.0, 0.0001)
	assert_gt(arrow.global_position.y, 0.0)
	assert_gt(arrow.direction.y, 0.0)


func test_player_fire_arrow_scales_effective_range_with_heavy_multiplier() -> void:
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	var bow := load(BOW_PATH) as WeaponStats
	player._active_weapon = bow
	player._combo_step = 1
	player._heavy_charged = true
	player._heavy_charge_ratio = 1.0
	player._configure_hitbox_for_current_swing()
	player._fire_arrow()

	var arrows: Array[ArrowProjectile] = []
	for child in player.get_parent().get_children():
		if child is ArrowProjectile:
			arrows.append(child)
	assert_eq(arrows.size(), 1)
	if arrows.size() == 1:
		assert_almost_eq(arrows[0].effective_range, bow.effective_range * bow.heavy_projectile_speed_mult, 0.01)
		arrows[0].queue_free()
