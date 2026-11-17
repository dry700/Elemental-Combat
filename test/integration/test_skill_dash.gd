extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const TEST_DUMMY_SCENE_PATH := "res://scenes/enemies/test_dummy.tscn"
const FLAME_DASH_PATH := "res://scripts/resources/skills/flame_dash.tres"
const NORMAL_DASH_SHADOW_TINT := Color(0.72, 0.82, 1.0)


func _make_flame_dash_target() -> TestDummy:
	var target := (load(TEST_DUMMY_SCENE_PATH) as PackedScene).instantiate() as TestDummy
	target.starting_armor = 0.0
	target.starting_element = Elements.KIM
	target.starting_charge = 1
	target.position = Vector2(18.0, 0.0)
	target.set_physics_process(false)
	add_child_autofree(target)
	return target


func test_skill_dash_uses_iframes_without_normal_dodge_cooldown():
	var player := load(PLAYER_SCENE_PATH).instantiate() as Player
	add_child_autofree(player)
	var skill := SkillData.new()
	skill.dash_distance = 70.0
	skill.dash_iframes = 0.2
	player._start_skill_dash(skill)
	assert_eq(player._dodge_cooldown_timer, 0.0)
	player._process_dodge(0.01)
	assert_true(player.hurtbox.invulnerable)
	player._process_dodge(0.25)
	assert_false(player.hurtbox.invulnerable)


func test_flame_dash_rams_first_enemy_with_damage_knockback_and_reaction():
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	var target := _make_flame_dash_target()
	var received_hits: Array[HitData] = []
	target.hurtbox.hit_received.connect(func(hit_data: HitData) -> void: received_hits.append(hit_data))
	var skill := load(FLAME_DASH_PATH) as SkillData
	var original_shape_size := (player.hitbox_shape.shape as RectangleShape2D).size
	var original_hitbox_position := player.hitbox.position
	var original_shape_position := player.hitbox_shape.position
	var original_damage := player.hitbox.damage

	player._start_skill_dash(skill, 2)

	assert_eq(player.state, Player.State.DODGE)
	assert_true(player.hitbox.monitoring)
	assert_eq((player.hitbox_shape.shape as RectangleShape2D).size, Vector2(12.0, 16.0))
	player.hitbox._on_area_entered(target.hurtbox)

	assert_eq(received_hits.size(), 1)
	assert_eq(received_hits[0].source, player)
	assert_almost_eq(received_hits[0].damage, 14.0, 0.001)
	assert_eq(received_hits[0].element, Elements.HOA)
	assert_eq(received_hits[0].charge, 2)
	assert_eq(received_hits[0].weapon_weight, &"heavy")
	assert_almost_eq(received_hits[0].knockback.length(), 300.0, 0.001)
	assert_gt(received_hits[0].knockback.x, 0.0)
	assert_almost_eq(target._total_damage_taken, 14.0, 0.001)
	assert_false(target.elemental.status.has_status(), "Hỏa should resolve through the normal reaction pipeline")
	assert_true(target.elemental.dot_effect.active, "the Hỏa reaction should apply its DoT")
	assert_eq(player.state, Player.State.FALL if not player.is_on_floor() else Player.State.IDLE)
	assert_eq(player.velocity, Vector2.ZERO)
	assert_false(player.hitbox.monitoring)
	assert_false(player.hurtbox.invulnerable)
	assert_false(player._dash_shadow_active)
	assert_eq((player.hitbox_shape.shape as RectangleShape2D).size, original_shape_size)
	assert_eq(player.hitbox.position, original_hitbox_position)
	assert_eq(player.hitbox_shape.position, original_shape_position)
	assert_almost_eq(player.hitbox.damage, original_damage, 0.001)
	assert_gt(player._last_dodge_end_time, 0.0)

	player.weapon = WeaponStats.new()
	player.weapon.perfect_condition = WeaponStats.PerfectCondition.DODGE
	player._start_attack(player.weapon, true)
	assert_true(player.hitbox.time_since_dodge <= 0.5)
	assert_true(player.hitbox._resolve_perfect_hit(target.hurtbox), "the ram end should open Dodge Perfect Hit")


func test_flame_dash_stops_on_a_shielded_enemy_without_dealing_damage():
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	var target := _make_flame_dash_target()
	target.elemental.shield.apply(20.0)

	player._start_skill_dash(load(FLAME_DASH_PATH) as SkillData, 1)
	player.hitbox._on_area_entered(target.hurtbox)

	assert_false(target.elemental.shield.active)
	assert_almost_eq(target._total_damage_taken, 0.0, 0.001)
	assert_ne(player.state, Player.State.DODGE)
	assert_eq(player.velocity, Vector2.ZERO)
	assert_false(player.hitbox.monitoring)


func test_flame_dash_runs_full_duration_on_a_miss():
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.set_physics_process(false)
	player._start_skill_dash(load(FLAME_DASH_PATH) as SkillData, 1)

	player._process_dodge(0.19)
	assert_eq(player.state, Player.State.DODGE)
	assert_true(player.hitbox.monitoring)
	player._process_dodge(0.02)

	assert_ne(player.state, Player.State.DODGE)
	assert_false(player.hitbox.monitoring)
	assert_false(player.hurtbox.invulnerable)
	assert_gt(player._last_dodge_end_time, 0.0)


func test_non_ramming_skill_dash_does_not_enable_damage_hitbox():
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	var skill := SkillData.new()
	skill.dash_distance = 70.0
	skill.dash_iframes = 0.2

	player._start_skill_dash(skill, 1)

	assert_false(player.hitbox.monitoring)
	assert_false(player._skill_dash_active)


func test_skill_dash_spawns_an_element_tinted_shader_afterimage():
	var player := load(PLAYER_SCENE_PATH).instantiate() as Player
	add_child_autofree(player)
	var skill := SkillData.new()
	skill.element = Elements.HOA
	skill.dash_distance = 70.0
	skill.dash_iframes = 0.2

	var previous_shadow_count := get_tree().get_nodes_in_group("dash_shadows").size()
	player._start_skill_dash(skill)

	var shadows := get_tree().get_nodes_in_group("dash_shadows")
	assert_eq(shadows.size(), previous_shadow_count + 1)
	var shadow: Node = shadows.back()
	assert_gt(shadow.get_child_count(), 0, "afterimage should capture visible player sprites")
	var materials: Array = shadow.get("_materials")
	var material := materials[0] as ShaderMaterial
	assert_eq(material.get_shader_parameter("shadow_color"), ElementIndicator.ELEMENT_COLOR[Elements.HOA])
	assert_gt(float(material.get_shader_parameter("opacity")), 0.0)
	var source_sprite := player.visuals.get_node("PlayerTorso") as Sprite2D
	var ghost_sprite := shadow.get_child(0) as Sprite2D
	assert_eq(ghost_sprite.global_position, source_sprite.global_position)

	player._process_dodge(0.05)
	assert_eq(get_tree().get_nodes_in_group("dash_shadows").size(), previous_shadow_count + 2)
	await wait_seconds(0.3)
	assert_false(is_instance_valid(shadow), "afterimage should remove itself after fading")

func test_normal_dodge_spawns_neutral_tinted_afterimages():
	var player := load(PLAYER_SCENE_PATH).instantiate() as Player
	add_child_autofree(player)
	var previous_shadow_count := get_tree().get_nodes_in_group("dash_shadows").size()

	player._start_dash_shadows(NORMAL_DASH_SHADOW_TINT)

	var shadows := get_tree().get_nodes_in_group("dash_shadows")
	assert_eq(shadows.size(), previous_shadow_count + 1)
	var materials: Array = shadows.back().get("_materials")
	var material := materials[0] as ShaderMaterial
	assert_eq(material.get_shader_parameter("shadow_color"), NORMAL_DASH_SHADOW_TINT)
