extends GutTest

const ProceduralRoomScript := preload("res://scripts/world/map_gen/procedural_room_controller.gd")

const SPIRIT_RESOURCES := {
	Elements.KIM: "res://scripts/resources/enemies/kim_spirit_stats.tres",
	Elements.HOA: "res://scripts/resources/enemies/hoa_spirit_stats.tres",
	Elements.THUY: "res://scripts/resources/enemies/thuy_spirit_stats.tres",
	Elements.MOC: "res://scripts/resources/enemies/moc_spirit_stats.tres",
	Elements.THO: "res://scripts/resources/enemies/tho_spirit_stats.tres",
}


func test_all_five_spirit_stats_resources_are_valid() -> void:
	for element in Elements.ALL:
		assert_true(SPIRIT_RESOURCES.has(element), "missing spirit resource for %s" % element)
		var stats := load(str(SPIRIT_RESOURCES[element])) as EnemyStats
		assert_not_null(stats, "failed to load %s spirit stats" % element)
		assert_eq(stats.element, element)
		assert_gt(stats.max_health, 0.0)
		assert_gt(stats.damage, 0.0)
		assert_gt(stats.qi_reward, 0.0)
		assert_gt(stats.telegraph_duration, 0.0)
		assert_gt(stats.special_telegraph_duration, stats.telegraph_duration)


func test_spirit_spawn_table_covers_all_five_elements_and_patrol_variants() -> void:
	var table: Array = ProceduralRoomScript.SPAWN_TABLES["spirit"]
	assert_eq(table.size(), 5)
	var seen_elements: Dictionary = {}
	var has_patrol := false
	for entry in table:
		var elem := StringName(str(entry["element"]))
		seen_elements[elem] = true
		if str(entry["scene"]).ends_with("patrol_dummy.tscn"):
			has_patrol = true
		assert_true(ResourceLoader.exists(str(entry["scene"])))
		assert_true(ResourceLoader.exists(str(entry["stats"])))
	for element in Elements.ALL:
		assert_true(seen_elements.has(element), "SPAWN_TABLES[spirit] missing %s" % element)
	assert_true(has_patrol, "at least one spirit variant should patrol")


const GREATSWORD_RESOURCES := {
	Elements.NONE: "res://scripts/resources/enemies/greatsword_enemy_stats.tres",
	Elements.KIM: "res://scripts/resources/enemies/kim_greatsword_stats.tres",
	Elements.HOA: "res://scripts/resources/enemies/hoa_greatsword_stats.tres",
	Elements.THUY: "res://scripts/resources/enemies/thuy_greatsword_stats.tres",
	Elements.MOC: "res://scripts/resources/enemies/moc_greatsword_stats.tres",
	Elements.THO: "res://scripts/resources/enemies/tho_greatsword_stats.tres",
}


func test_deterministic_spirit_selection_reaches_all_elements() -> void:
	var seen: Dictionary = {}
	for seed_index in range(200):
		var choice := ProceduralRoomScript.deterministic_family_entry("spirit", seed_index, Vector2i(1, 0), "Spawn0")
		seen[StringName(str(choice["element"]))] = true
	for element in Elements.ALL:
		assert_true(seen.has(element), "element %s never selected across 200 seeds" % element)


func test_all_greatsword_stats_resources_are_valid() -> void:
	for element in GREATSWORD_RESOURCES:
		var stats := load(str(GREATSWORD_RESOURCES[element])) as EnemyStats
		assert_not_null(stats, "failed to load %s greatsword stats" % element)
		assert_eq(stats.element, element)
		assert_gt(stats.max_health, 0.0)
		assert_gt(stats.damage, 0.0)
		assert_gt(stats.qi_reward, 0.0)
		assert_gt(stats.telegraph_duration, 0.0)
		assert_gt(stats.special_telegraph_duration, stats.telegraph_duration)
		assert_gt(stats.attack_range, 0.0)
		assert_gt(stats.chase_speed, 0.0)


func test_brawler_spawn_table_includes_neutral_and_all_elemental_greatswords() -> void:
	var table: Array = ProceduralRoomScript.SPAWN_TABLES["brawler"]
	var seen_greatsword_elements: Dictionary = {}
	for entry in table:
		var scene_path := str(entry["scene"])
		var stats_path := str(entry["stats"])
		assert_true(ResourceLoader.exists(scene_path))
		assert_true(ResourceLoader.exists(stats_path))
		if scene_path.ends_with("greatsword_enemy.tscn"):
			var elem := StringName(str(entry.get("element", Elements.NONE)))
			seen_greatsword_elements[elem] = true
	assert_true(seen_greatsword_elements.has(Elements.NONE), "neutral greatsword missing")
	for element in Elements.ALL:
		assert_true(seen_greatsword_elements.has(element), "greatsword variant missing %s" % element)


func test_greatsword_spawn_point_preserves_element_and_tints_weapon() -> void:
	var holder := Node2D.new()
	add_child_autofree(holder)
	var spawner := EnemySpawnPoint.new()
	spawner.enemy_scene = load("res://scenes/enemies/greatsword_enemy.tscn") as PackedScene
	spawner.enemy_stats = load("res://scripts/resources/enemies/hoa_greatsword_stats.tres") as EnemyStats
	spawner.starting_element = Elements.HOA
	holder.add_child(spawner)
	var enemy := spawner.spawn() as Node2D
	assert_not_null(enemy)
	assert_eq(enemy.get("starting_element"), Elements.HOA)
	assert_eq(enemy.get("elemental").innate_element, Elements.HOA)
	var weapon := enemy.get_node_or_null("WeaponPivot/WeaponSprite") as Sprite2D
	assert_not_null(weapon)
	assert_true(weapon.material is ShaderMaterial, "elemental greatsword should apply element tint shader material")
	var shader_mat := weapon.material as ShaderMaterial
	assert_eq(shader_mat.get_shader_parameter("tint_color"), ElementIndicator.ELEMENT_COLOR[Elements.HOA])


func test_flyer_and_shooter_spawn_tables_cover_planned_elements() -> void:
	var flyer_table: Array = ProceduralRoomScript.SPAWN_TABLES["flyer"]
	var flyer_elements: Dictionary = {}
	var swooper_elements: Dictionary = {}
	for entry in flyer_table:
		var scene_path := str(entry["scene"])
		var elem := StringName(str(entry.get("element", Elements.NONE)))
		assert_true(ResourceLoader.exists(scene_path))
		if scene_path.ends_with("flying_enemy.tscn"):
			flyer_elements[elem] = true
		elif scene_path.ends_with("swooper_enemy.tscn"):
			swooper_elements[elem] = true
	for elem in [Elements.NONE, Elements.THUY, Elements.HOA, Elements.MOC]:
		assert_true(flyer_elements.has(elem), "flying_enemy missing %s" % elem)
	for elem in [Elements.NONE, Elements.KIM, Elements.HOA]:
		assert_true(swooper_elements.has(elem), "swooper_enemy missing %s" % elem)

	var shooter_table: Array = ProceduralRoomScript.SPAWN_TABLES["shooter"]
	var moving_elements: Dictionary = {}
	var still_elements: Dictionary = {}
	for entry in shooter_table:
		var scene_path := str(entry["scene"])
		var elem := StringName(str(entry.get("element", Elements.NONE)))
		assert_true(ResourceLoader.exists(scene_path))
		if scene_path.ends_with("shooter_enemy.tscn"):
			moving_elements[elem] = true
		elif scene_path.ends_with("shooter_enemy_still.tscn"):
			still_elements[elem] = true
	for elem in [Elements.NONE, Elements.HOA, Elements.THUY]:
		assert_true(moving_elements.has(elem), "shooter_enemy missing %s" % elem)
	for elem in [Elements.NONE, Elements.THO, Elements.KIM]:
		assert_true(still_elements.has(elem), "shooter_enemy_still missing %s" % elem)


func test_elemental_flyer_swooper_and_shooter_preserve_starting_element() -> void:
	var cases := [
		["res://scenes/enemies/flying_enemy.tscn", Elements.THUY],
		["res://scenes/enemies/swooper_enemy.tscn", Elements.KIM],
		["res://scenes/enemies/shooter_enemy.tscn", Elements.HOA],
	]
	for pair in cases:
		var holder := Node2D.new()
		add_child_autofree(holder)
		var spawner := EnemySpawnPoint.new()
		spawner.enemy_scene = load(str(pair[0])) as PackedScene
		spawner.starting_element = pair[1]
		holder.add_child(spawner)
		var enemy := spawner.spawn() as Node2D
		assert_not_null(enemy)
		assert_eq(enemy.get("starting_element"), pair[1])
		assert_eq(enemy.get("elemental").innate_element, pair[1])
		var chance := float(enemy.get("RUNE_DROP_CHANCE"))
		assert_true(chance > 0.0 and chance < 1.0, "rune drop chance should be bounded on %s" % pair[0])


func test_stationary_elemental_shooters_get_matching_signature_abilities() -> void:
	for element in Elements.ALL:
		var shooter := load("res://scenes/enemies/shooter_enemy_still.tscn").instantiate() as ShooterEnemy
		shooter.starting_element = element
		add_child_autofree(shooter)

		var controller := shooter.get("_signature_ability") as EnemyAbilityController
		assert_not_null(controller, "stationary elemental shooter needs a signature area attack")
		assert_eq(controller.ability.element, element)
		assert_gt(controller.ability.radius, 0.0)
		assert_gt(controller.ability.telegraph_duration, 0.0)

	var moving_shooter := load("res://scenes/enemies/shooter_enemy.tscn").instantiate() as ShooterEnemy
	moving_shooter.starting_element = Elements.HOA
	add_child_autofree(moving_shooter)
	var moving_controller := moving_shooter.get("_signature_ability") as EnemyAbilityController
	assert_not_null(moving_controller)
	assert_eq(moving_controller.ability.element, Elements.HOA)
	assert_eq(moving_controller.ability.delivery, EnemyAbilityData.Delivery.PROJECTILE)


func test_every_spawned_elemental_variant_has_a_matching_signature_ability() -> void:
	var seen_elements: Dictionary = {}
	for family in ["brawler", "spirit", "flyer", "shooter"]:
		for entry in ProceduralRoomScript.SPAWN_TABLES[family]:
			if not entry.has("element"):
				continue
			var element := StringName(str(entry["element"]))
			var enemy := load(str(entry["scene"])).instantiate() as Node2D
			enemy.set("starting_element", element)
			var stats_path := str(entry.get("stats", ""))
			if not stats_path.is_empty():
				enemy.set("enemy_stats", load(stats_path))
			add_child_autofree(enemy)

			var controller := enemy.get("_signature_ability") as EnemyAbilityController
			assert_not_null(controller, "%s has no signature ability" % entry["scene"])
			assert_eq(controller.ability.element, element, "%s ability should match its spawn element" % entry["scene"])
			seen_elements[element] = true

	for element in Elements.ALL:
		assert_true(seen_elements.has(element), "no active enemy variant has a signature ability for %s" % element)


func test_elemental_resting_tint_and_charged_feedback_colors() -> void:
	var swooper := load("res://scenes/enemies/swooper_enemy.tscn").instantiate() as Node2D
	swooper.set("starting_element", Elements.KIM)
	add_child_autofree(swooper)
	var base_color: Color = swooper.get("_base_color")
	var resting: Color = swooper.call("_resting_color")
	assert_ne(resting, base_color, "elemental swooper should apply a subtle resting element tint")
	var line := swooper.get("_dash_line") as Line2D
	var expected_line: Color = ElementIndicator.ELEMENT_COLOR[Elements.KIM]
	assert_almost_eq(line.default_color.r, expected_line.r, 0.01)
	assert_almost_eq(line.default_color.g, expected_line.g, 0.01)
	assert_almost_eq(line.default_color.b, expected_line.b, 0.01)

	var gs := load("res://scenes/enemies/greatsword_enemy.tscn").instantiate() as Node2D
	var stats := load("res://scripts/resources/enemies/hoa_greatsword_stats.tres").duplicate() as EnemyStats
	stats.special_attack_every = 1
	gs.set("enemy_stats", stats)
	gs.set("starting_element", Elements.HOA)
	add_child_autofree(gs)
	gs.call("_start_windup")
	assert_eq(gs.call("_resting_color"), GreatswordEnemy.CHARGED_TELEGRAPH_TINT, "telegraph tint must override resting element tint")
	gs.call("_start_swing")
	var trail := gs.get("_lunge_trail") as Line2D
	assert_true(trail.visible, "charged greatsword swing should show lunge trail")
	var expected_trail: Color = ElementIndicator.ELEMENT_COLOR[Elements.HOA]
	assert_almost_eq(trail.default_color.r, expected_trail.r, 0.01)
	assert_almost_eq(trail.default_color.g, expected_trail.g, 0.01)
	assert_almost_eq(trail.default_color.b, expected_trail.b, 0.01)
	gs.call("_end_swing")
	assert_false(trail.visible, "lunge trail should hide when swing ends")


func test_phase_5_element_distinct_behaviors() -> void:
	var gs_kim := load("res://scenes/enemies/greatsword_enemy.tscn").instantiate() as Node2D
	gs_kim.set("enemy_stats", load("res://scripts/resources/enemies/kim_greatsword_stats.tres"))
	gs_kim.set("starting_element", Elements.KIM)
	add_child_autofree(gs_kim)
	assert_gte(float(gs_kim.get("elemental").armor), 20.0, "kim greatsword gets higher armor")

	var gs_tho := load("res://scenes/enemies/greatsword_enemy.tscn").instantiate() as Node2D
	gs_tho.set("enemy_stats", load("res://scripts/resources/enemies/tho_greatsword_stats.tres"))
	gs_tho.set("starting_element", Elements.THO)
	add_child_autofree(gs_tho)
	assert_gte(float(gs_tho.get("elemental").armor), 28.0, "tho greatsword gets highest armor")

	var gs_moc := load("res://scenes/enemies/greatsword_enemy.tscn").instantiate() as Node2D
	var moc_stats := load("res://scripts/resources/enemies/moc_greatsword_stats.tres").duplicate() as EnemyStats
	gs_moc.set("enemy_stats", moc_stats)
	gs_moc.set("starting_element", Elements.MOC)
	add_child_autofree(gs_moc)
	gs_moc.set("_current_health", moc_stats.max_health - 10.0)
	gs_moc.call("_physics_process", 1.0)
	assert_gt(float(gs_moc.get("_current_health")), moc_stats.max_health - 10.0, "moc greatsword slowly regenerates")

	var swooper_hoa := load("res://scenes/enemies/swooper_enemy.tscn").instantiate() as Node2D
	swooper_hoa.set("starting_element", Elements.HOA)
	add_child_autofree(swooper_hoa)
	var player := Node2D.new()
	player.global_position = Vector2(80.0, 0.0)
	add_child_autofree(player)
	swooper_hoa.call("_start_telegraph", player)
	assert_lt(float(swooper_hoa.get("_state_timer")), float(swooper_hoa.get("telegraph_duration")), "hoa swooper telegraphs faster")
