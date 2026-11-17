extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const BARKSKIN_PATH := "res://scripts/resources/skills/barkskin.tres"
const THROWING_BLADES_PATH := "res://scripts/resources/skills/throwing_blades.tres"
const CombatantOwner := preload("res://test/helpers/combatant_owner.gd")

var player: Player


func before_each() -> void:
	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	player.elemental.show_debug_readout = false
	player.set_physics_process(false)


func _make_target(starting_armor: float = 10.0) -> Dictionary:
	var target_owner := CombatantOwner.new()
	add_child_autofree(target_owner)
	var target_elemental := ElementalCombatant.new()
	target_elemental.show_debug_readout = false
	target_elemental.armor = starting_armor
	target_owner.add_child(target_elemental)
	target_owner.elemental = target_elemental
	var hurtbox := Hurtbox.new()
	target_owner.add_child(hurtbox)
	hurtbox.owner = target_owner
	return {"elemental": target_elemental, "hurtbox": hurtbox}


func test_barkskin_only_adds_armor_while_equipped_without_mutating_saved_armor() -> void:
	player.elemental.armor = 0.0
	var initial_health := player.current_health
	player._apply_damage(10.0)
	assert_almost_eq(initial_health - player.current_health, 10.0, 0.001)

	player.current_health = initial_health
	player.swap_passive_skill(load(BARKSKIN_PATH) as SkillData)
	player._apply_damage(10.0)
	assert_almost_eq(initial_health - player.current_health, 1000.0 / 105.0, 0.001)
	assert_almost_eq(player.elemental.armor, 0.0, 0.001)


func test_barkskin_resume_applies_its_bonus_once() -> void:
	player.elemental.armor = 10.0
	player.passive_skill = load(BARKSKIN_PATH) as SkillData
	var saved_state := player.to_save_state()
	assert_almost_eq(saved_state["armor"], 10.0, 0.001)

	var resumed_player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(resumed_player)
	resumed_player.apply_save_state(saved_state)
	resumed_player.elemental.show_debug_readout = false
	resumed_player._apply_damage(10.0)

	assert_almost_eq(100.0 - resumed_player.current_health, 1000.0 / 115.0, 0.001)
	assert_almost_eq(resumed_player.elemental.armor, 10.0, 0.001)


func test_throwing_blades_shreds_each_melee_hit_down_to_its_floor() -> void:
	var target := _make_target()
	player.swap_passive_skill(load(THROWING_BLADES_PATH) as SkillData)

	player.hitbox.hit_landed.emit(target["hurtbox"])
	assert_almost_eq(target["elemental"].armor, 9.5, 0.001)
	player.hitbox.hit_landed.emit(target["hurtbox"])
	assert_almost_eq(target["elemental"].armor, 9.0, 0.001)

	for _hit_index in range(20):
		player.hitbox.hit_landed.emit(target["hurtbox"])
	assert_almost_eq(target["elemental"].armor, 5.0, 0.001)

	target["elemental"].status.apply(Elements.MOC, 1)
	var sever_hit := HitData.new()
	sever_hit.element = Elements.KIM
	sever_hit.charge = 3
	target["elemental"].handle_hit(sever_hit)
	assert_eq(target["elemental"].armor, 0.0, "Sever must still shred below the passive floor")


func test_throwing_blades_also_applies_to_arrow_hits() -> void:
	var target := _make_target()
	player.swap_passive_skill(load(THROWING_BLADES_PATH) as SkillData)
	var arrow := add_child_autofree(ArrowProjectile.new()) as ArrowProjectile
	arrow.attacker = player
	arrow.damage = 0.0

	arrow._resolve_hit(target["hurtbox"])

	assert_almost_eq(target["elemental"].armor, 9.5, 0.001)


func test_invulnerable_arrow_target_does_not_get_shredded() -> void:
	var target := _make_target()
	target["hurtbox"].invulnerable = true
	player.swap_passive_skill(load(THROWING_BLADES_PATH) as SkillData)
	var arrow := add_child_autofree(ArrowProjectile.new()) as ArrowProjectile
	arrow.attacker = player

	arrow._resolve_hit(target["hurtbox"])

	assert_almost_eq(target["elemental"].armor, 10.0, 0.001)


func test_skill_projectile_does_not_apply_weapon_hit_shred() -> void:
	var target := _make_target()
	player.swap_passive_skill(load(THROWING_BLADES_PATH) as SkillData)
	var projectile := add_child_autofree(SkillProjectile.new()) as SkillProjectile
	projectile.attacker = player

	projectile._resolve_hit(target["hurtbox"])

	assert_almost_eq(target["elemental"].armor, 10.0, 0.001)
