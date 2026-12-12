class_name LoadoutRoller
extends RefCounted

const STARTING_WEAPON_PATHS: Array[String] = [
	"res://scripts/resources/weapons/training_dagger.tres",
	"res://scripts/resources/weapons/training_spear.tres",
	"res://scripts/resources/weapons/training_staff.tres",
	"res://scripts/resources/weapons/training_bow.tres",
	"res://scripts/resources/weapons/training_greatsword.tres",
	"res://scripts/resources/weapons/training_hammer.tres",
]

const STARTING_SKILL_PATHS: Array[String] = [
	"res://scripts/resources/skills/ignite_dart.tres",
	"res://scripts/resources/skills/overgrowth_snare.tres",
	"res://scripts/resources/skills/cleansing_tide.tres",
	"res://scripts/resources/skills/rending_edge.tres",
	"res://scripts/resources/skills/stoneguard.tres",
]

const SHOP_ONLY_WEAPON_PATHS: Array[String] = [
	"res://scripts/resources/weapons/dao.tres",
	"res://scripts/resources/weapons/song_kiem.tres",
	"res://scripts/resources/weapons/mau.tres",
	"res://scripts/resources/weapons/quan_dao.tres",
	"res://scripts/resources/weapons/lien_chau_no.tres",
	"res://scripts/resources/weapons/dinh_nam_dao.tres",
]


static func build_pools() -> Dictionary:
	var weapons: Array[String] = STARTING_WEAPON_PATHS.duplicate()
	for path_value in SaveManager.get_unlocked_weapon_paths():
		var path := str(path_value)
		if not path.begins_with("res://scripts/resources/weapons/runed_") and not weapons.has(path):
			weapons.append(path)

	var skills: Array[String] = []
	var passives: Array[String] = []
	for path in STARTING_SKILL_PATHS:
		_add_skill_to_pool(path, skills, passives)
	for path_value in SaveManager.get_unlocked_skill_paths():
		_add_skill_to_pool(str(path_value), skills, passives)

	return {
		"weapons": weapons,
		"skills": skills,
		"passives": passives,
	}


static func _add_skill_to_pool(path: String, skills: Array[String], passives: Array[String]) -> void:
	var skill := load(path) as SkillData
	if skill == null:
		push_warning("LoadoutRoller: could not load skill at %s" % path)
		return
	var pool := passives if skill.is_passive or skill.function == SkillData.Function.PASSIVE else skills
	if not pool.has(path):
		pool.append(path)


static func roll(
	pools: Dictionary,
	rng: RandomNumberGenerator = null,
	must_react_with: StringName = Elements.NONE
) -> Dictionary:
	var random := rng if rng != null else _default_rng()
	var weapons: Array[String] = _string_pool(pools, "weapons")
	var skills: Array[String] = _string_pool(pools, "skills")
	var passives: Array[String] = _string_pool(pools, "passives")

	var weapon_paths := _pick_distinct(weapons, 2, random)
	weapon_paths = _apply_weapon_element_rules(weapon_paths, weapons, must_react_with, random)
	var skill_paths := _pick_distinct(skills, 2, random)
	var passive_path := "" if passives.is_empty() else passives[random.randi_range(0, passives.size() - 1)]

	return {
		"weapon_1": weapon_paths[0] if weapon_paths.size() > 0 else "",
		"weapon_2": weapon_paths[1] if weapon_paths.size() > 1 else "",
		"skill_1": skill_paths[0] if skill_paths.size() > 0 else "",
		"skill_2": skill_paths[1] if skill_paths.size() > 1 else "",
		"passive": passive_path,
	}


static func _string_pool(pools: Dictionary, key: String) -> Array[String]:
	var result: Array[String] = []
	var values: Variant = pools.get(key, [])
	if values is Array:
		for value in values:
			var path := str(value)
			if not path.is_empty() and not result.has(path):
				result.append(path)
	return result


static func _pick_distinct(pool: Array[String], count: int, rng: RandomNumberGenerator) -> Array[String]:
	var available := pool.duplicate()
	var picked: Array[String] = []
	while picked.size() < count and not available.is_empty():
		var index := rng.randi_range(0, available.size() - 1)
		picked.append(available[index])
		available.remove_at(index)
	return picked


static func _apply_weapon_element_rules(
	picked: Array[String],
	pool: Array[String],
	must_react_with: StringName,
	rng: RandomNumberGenerator
) -> Array[String]:
	if picked.size() < 2:
		if must_react_with != Elements.NONE and picked.size() == 1:
			var picked_weapon := load(picked[0]) as WeaponStats
			if picked_weapon != null and picked_weapon.innate_element == must_react_with:
				for candidate in pool:
					var weapon := load(candidate) as WeaponStats
					if weapon != null and weapon.innate_element != must_react_with:
						picked.append(candidate)
						break
		return picked

	if must_react_with != Elements.NONE:
		var has_different := false
		for path in picked:
			var weapon := load(path) as WeaponStats
			if weapon != null and weapon.innate_element != must_react_with:
				has_different = true
				break
		if not has_different:
			for candidate_index in pool.size():
				var candidate := load(pool[candidate_index]) as WeaponStats
				if candidate != null and candidate.innate_element != must_react_with:
					var replacement_index := rng.randi_range(0, picked.size() - 1)
					picked[replacement_index] = pool[candidate_index]
					break

	var first := load(picked[0]) as WeaponStats
	var second := load(picked[1]) as WeaponStats
	if first != null and second != null and first.innate_element != Elements.NONE and first.innate_element == second.innate_element:
		for candidate in pool:
			if candidate in picked:
				continue
			var alternative := load(candidate) as WeaponStats
			if alternative != null and alternative.innate_element != Elements.NONE and alternative.innate_element != first.innate_element:
				picked[1] = candidate
				break
	return picked


static func _default_rng() -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng
