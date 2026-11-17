extends GutTest

const LOADOUT_SCENE_PATH := "res://scenes/ui/loadout_select.tscn"
const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"
const BARKSKIN_PATH := "res://scripts/resources/skills/barkskin.tres"
const THROWING_BLADES_PATH := "res://scripts/resources/skills/throwing_blades.tres"
const IGNITE_DART_PATH := "res://scripts/resources/skills/ignite_dart.tres"
const SaveTestIsolation := preload("res://test/helpers/save_test_isolation.gd")

var _original_save_path: String
var loadout: Control


func before_all() -> void:
	_original_save_path = SaveManager._save_path


func after_all() -> void:
	SaveTestIsolation.restore(_original_save_path)


func before_each() -> void:
	SaveTestIsolation.isolate()
	RunManager.pending_passive_path = ""
	loadout = (load(LOADOUT_SCENE_PATH) as PackedScene).instantiate() as Control
	add_child_autofree(loadout)


func after_each() -> void:
	RunManager.pending_passive_path = ""


func _column_buttons(column_name: String) -> Array[Button]:
	var result: Array[Button] = []
	var column := loadout.get_node(
		"MarginContainer/VBoxContainer/HBoxContainer/%s/VBoxContainer" % column_name
	)
	for child in column.get_children():
		if child is Button:
			result.append(child as Button)
	return result


func _press_path(column_name: String, path: String) -> void:
	for button in _column_buttons(column_name):
		if button.get_meta("path", "") == path:
			button.emit_signal("pressed")
			return
	fail_test("No %s loadout button found for %s" % [column_name, path])


func test_passive_column_is_optional_and_starts_empty() -> void:
	assert_eq(loadout.get("_selected_passive"), "")
	assert_eq(_column_buttons("Passive").size(), 1, "only the None option is available before a passive is unlocked")
	_press_path("Weapon1", "res://scripts/resources/weapons/training_dagger.tres")
	_press_path("Weapon2", "res://scripts/resources/weapons/training_spear.tres")
	_press_path("Skill1", IGNITE_DART_PATH)
	_press_path("Skill2", "res://scripts/resources/skills/overgrowth_snare.tres")
	assert_false(loadout.get("start_button").disabled, "the passive column must not be required")


func test_loadout_separates_unlocked_passives_from_active_skill_choices() -> void:
	SaveManager._data["unlocked_skills"] = [BARKSKIN_PATH, THROWING_BLADES_PATH, IGNITE_DART_PATH]
	var refreshed_loadout := (load(LOADOUT_SCENE_PATH) as PackedScene).instantiate() as Control
	add_child_autofree(refreshed_loadout)
	loadout = refreshed_loadout

	var active_names: Array[String] = []
	for button in _column_buttons("Skill1"):
		active_names.append(button.text)
	var passive_names: Array[String] = []
	for button in _column_buttons("Passive"):
		passive_names.append(button.text)

	assert_has(passive_names, "Barkskin")
	assert_has(passive_names, "Throwing Blades")
	assert_has(passive_names, "None")
	assert_false(active_names.has("Barkskin"))
	assert_false(active_names.has("Throwing Blades"))
	assert_has(active_names, "Ignite Dart")


func test_selected_passive_is_transferred_and_consumed_into_new_player() -> void:
	SaveManager._data["unlocked_skills"] = [BARKSKIN_PATH]
	var refreshed_loadout := (load(LOADOUT_SCENE_PATH) as PackedScene).instantiate() as Control
	add_child_autofree(refreshed_loadout)
	loadout = refreshed_loadout
	var buttons := _column_buttons("Passive")
	for button in buttons:
		if button.get_meta("path", "") == BARKSKIN_PATH:
			button.emit_signal("pressed")

	loadout.call("_set_pending_loadout")
	assert_eq(RunManager.pending_passive_path, BARKSKIN_PATH)

	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)
	RunManager.consume_pending_loadout(player)

	assert_not_null(player.passive_skill)
	assert_eq(player.passive_skill.resource_path, BARKSKIN_PATH)
	assert_eq(RunManager.pending_passive_path, "")


func test_empty_passive_choice_clears_any_stale_pending_passive() -> void:
	RunManager.pending_passive_path = BARKSKIN_PATH
	loadout.call("_set_pending_loadout")

	assert_eq(RunManager.pending_passive_path, "")


func test_run_manager_rejects_an_active_skill_as_a_passive_loadout() -> void:
	RunManager.pending_passive_path = IGNITE_DART_PATH
	var player := (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	add_child_autofree(player)

	RunManager.consume_pending_loadout(player)

	assert_null(player.passive_skill)
	assert_eq(RunManager.pending_passive_path, "")
