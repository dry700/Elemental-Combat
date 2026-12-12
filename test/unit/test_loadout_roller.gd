extends GutTest

const LoadoutRollerScript := preload("res://scripts/run/loadout_roller.gd")
const WEAPON_PATHS: Array[String] = [
	"res://scripts/resources/weapons/training_dagger.tres",
	"res://scripts/resources/weapons/training_spear.tres",
	"res://scripts/resources/weapons/training_staff.tres",
	"res://scripts/resources/weapons/training_bow.tres",
	"res://scripts/resources/weapons/training_greatsword.tres",
]
const SKILL_PATHS: Array[String] = [
	"res://scripts/resources/skills/ignite_dart.tres",
	"res://scripts/resources/skills/overgrowth_snare.tres",
	"res://scripts/resources/skills/cleansing_tide.tres",
]
const PASSIVE_PATHS: Array[String] = [
	"res://scripts/resources/skills/barkskin.tres",
	"res://scripts/resources/skills/throwing_blades.tres",
]


func _rng(seed: int = 1234) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func test_distinct_weapons_and_skills():
	var roll := LoadoutRollerScript.roll({
		"weapons": WEAPON_PATHS,
		"skills": SKILL_PATHS,
		"passives": PASSIVE_PATHS,
	}, _rng())
	assert_ne(roll.weapon_1, roll.weapon_2)
	assert_ne(roll.skill_1, roll.skill_2)


func test_passives_never_enter_active_slots():
	var roll := LoadoutRollerScript.roll({
		"weapons": WEAPON_PATHS,
		"skills": SKILL_PATHS,
		"passives": PASSIVE_PATHS,
	}, _rng())
	assert_false(SKILL_PATHS.has(roll.passive))
	assert_true(PASSIVE_PATHS.has(roll.passive))


func test_seeded_roll_is_deterministic():
	var pools := {"weapons": WEAPON_PATHS, "skills": SKILL_PATHS, "passives": PASSIVE_PATHS}
	var first := LoadoutRollerScript.roll(pools, _rng(99))
	var second := LoadoutRollerScript.roll(pools, _rng(99))
	assert_eq(first, second)


func test_empty_passive_pool_returns_none():
	var roll := LoadoutRollerScript.roll({
		"weapons": WEAPON_PATHS,
		"skills": SKILL_PATHS,
		"passives": [],
	}, _rng())
	assert_eq(roll.passive, "")


func test_must_react_with_guarantees_different_weapon_element():
	var roll := LoadoutRollerScript.roll({
		"weapons": WEAPON_PATHS,
		"skills": SKILL_PATHS,
		"passives": PASSIVE_PATHS,
	}, _rng(), Elements.KIM)
	for path in [roll.weapon_1, roll.weapon_2]:
		var weapon := load(path) as WeaponStats
		assert_not_null(weapon)
		if weapon != null:
			assert_ne(weapon.innate_element, Elements.KIM)


func test_soft_element_variety_prefers_different_elements():
	for seed in range(10):
		var roll := LoadoutRollerScript.roll({
			"weapons": WEAPON_PATHS,
			"skills": SKILL_PATHS,
			"passives": PASSIVE_PATHS,
		}, _rng(seed))
		var first := load(roll.weapon_1) as WeaponStats
		var second := load(roll.weapon_2) as WeaponStats
		assert_not_null(first)
		assert_not_null(second)
		if first != null and second != null:
			assert_ne(first.innate_element, second.innate_element)


func test_tiny_pools_fall_back_without_crashing():
	var roll := LoadoutRollerScript.roll({
		"weapons": [WEAPON_PATHS[0]],
		"skills": [SKILL_PATHS[0]],
		"passives": [],
	}, _rng())
	assert_eq(roll.weapon_1, WEAPON_PATHS[0])
	assert_eq(roll.weapon_2, "")
	assert_eq(roll.skill_1, SKILL_PATHS[0])
	assert_eq(roll.skill_2, "")
