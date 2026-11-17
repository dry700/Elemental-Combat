extends GutTest

const OVERGROWTH_SNARE_PATH := "res://scripts/resources/skills/overgrowth_snare.tres"
const SHARD_FIELD_PATH := "res://scripts/resources/skills/shard_field.tres"

var scene_root: Node2D
var caster: ElementalCombatant
var _previous_scene: Node


func before_each() -> void:
	_previous_scene = get_tree().current_scene
	scene_root = Node2D.new()
	get_tree().root.add_child(scene_root)
	get_tree().current_scene = scene_root
	var caster_owner := Node2D.new()
	scene_root.add_child(caster_owner)
	caster = ElementalCombatant.new()
	caster.show_debug_readout = false
	caster_owner.add_child(caster)


func after_each() -> void:
	get_tree().current_scene = _previous_scene
	scene_root.queue_free()


func _make_enemy(position: Vector2, armor: float = 10.0) -> Dictionary:
	var enemy := Node2D.new()
	enemy.position = position
	enemy.add_to_group("enemies")
	scene_root.add_child(enemy)
	var elemental := ElementalCombatant.new()
	elemental.show_debug_readout = false
	elemental.armor = armor
	enemy.add_child(elemental)
	return {"owner": enemy, "elemental": elemental}


func _get_zone() -> ReactionZone:
	for child in scene_root.get_children():
		if child is ReactionZone:
			return child as ReactionZone
	return null


func test_overgrowth_snare_tags_enemies_in_its_zone_for_wildfire() -> void:
	var nearby := _make_enemy(Vector2(30.0, 0.0))
	var distant := _make_enemy(Vector2(100.0, 0.0))
	var wildfire_source := _make_enemy(Vector2(80.0, 0.0))
	var skill := load(OVERGROWTH_SNARE_PATH) as SkillData

	caster.cast_apply_area(
		skill.element,
		skill.zone_radius,
		skill.zone_lifetime,
		skill.zone_tags_overgrowth_link,
		skill.zone_shred_amount,
		skill.zone_shred_floor_ratio
	)
	var zone := _get_zone()
	assert_not_null(zone)
	zone._apply_tick()

	assert_true(nearby["elemental"].is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
	assert_false(distant["elemental"].is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
	assert_true(nearby["elemental"].status.has_status())

	wildfire_source["elemental"].status.apply(Elements.MOC, 1)
	var wildfire_hit := HitData.new()
	wildfire_hit.element = Elements.HOA
	wildfire_hit.charge = 1
	wildfire_source["elemental"].handle_hit(wildfire_hit)
	assert_false(nearby["elemental"].is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
	assert_true(nearby["elemental"].dot_effect.active, "the zone tag should feed the existing Wildfire chain")


func test_shard_field_shreds_each_enemy_tick_to_half_base_armor() -> void:
	var nearby := _make_enemy(Vector2(20.0, 0.0))
	var distant := _make_enemy(Vector2(100.0, 0.0))
	var skill := load(SHARD_FIELD_PATH) as SkillData

	caster.cast_apply_area(
		skill.element,
		skill.zone_radius,
		skill.zone_lifetime,
		skill.zone_tags_overgrowth_link,
		skill.zone_shred_amount,
		skill.zone_shred_floor_ratio
	)
	var zone := _get_zone()
	assert_not_null(zone)
	for _tick_index in range(20):
		zone._apply_tick()

	assert_almost_eq(nearby["elemental"].armor, 5.0, 0.001)
	assert_almost_eq(distant["elemental"].armor, 10.0, 0.001)
	assert_false(nearby["elemental"].is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
	assert_eq(nearby["elemental"].status.element, Elements.KIM)
	assert_almost_eq(caster.armor, 10.0, 0.001, "the player must not receive the field's armor shred")


func test_regular_element_zone_has_no_skill_gimmick() -> void:
	var enemy := _make_enemy(Vector2(20.0, 0.0))
	caster.cast_apply_area(Elements.MOC, 60.0, 8.0)
	var zone := _get_zone()
	assert_not_null(zone)
	zone._apply_tick()

	assert_true(enemy["elemental"].status.has_status())
	assert_false(enemy["elemental"].is_in_group(ElementalCombatant.OVERGROWTH_GROUP))
	assert_almost_eq(enemy["elemental"].armor, 10.0, 0.001)
