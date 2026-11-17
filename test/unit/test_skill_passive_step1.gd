extends GutTest
## Unit tests for Step 1 of plan-skills.md: SkillData passive fields,
## dash ram fields, and cast-skipping in Player._try_cast_skill().

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"


func test_skill_data_defaults_and_passive_fields() -> void:
	var skill := SkillData.new()
	assert_false(skill.is_passive, "is_passive must be false by default")
	assert_almost_eq(skill.passive_armor_bonus, 0.0, 0.001)
	assert_almost_eq(skill.passive_shred_amount, 0.0, 0.001)
	assert_almost_eq(skill.passive_shred_floor_ratio, 0.5, 0.001)
	assert_almost_eq(skill.dash_damage, 0.0, 0.001)
	assert_almost_eq(skill.dash_knockback, 0.0, 0.001)
	assert_false(skill.dash_stops_on_hit, "dash_stops_on_hit must be false by default")
	assert_eq(skill.function, SkillData.Function.APPLY_SELF)
	assert_true(SkillData.Function.has("PASSIVE"), "SkillData.Function enum must include PASSIVE")


func test_try_cast_skill_skips_when_is_passive_is_true() -> void:
	var player := load(PLAYER_SCENE_PATH).instantiate() as Player
	add_child_autofree(player)

	var passive := SkillData.new()
	passive.skill_name = "Test Passive"
	passive.is_passive = true
	passive.cooldown = 10.0

	# Direct invocation must immediately return without touching cooldown or casting
	player._try_cast_skill(passive, "skill_1")
	assert_eq(player.get_skill_cooldown_ratio(passive), 0.0)
	assert_false(player._skill_cooldowns.has(passive))


func test_try_cast_skill_skips_when_function_is_passive() -> void:
	var player := load(PLAYER_SCENE_PATH).instantiate() as Player
	add_child_autofree(player)

	var passive := SkillData.new()
	passive.skill_name = "Test Passive Function"
	passive.function = SkillData.Function.PASSIVE
	passive.cooldown = 8.0

	player._try_cast_skill(passive, "skill_1")
	assert_eq(player.get_skill_cooldown_ratio(passive), 0.0)
	assert_false(player._skill_cooldowns.has(passive))
