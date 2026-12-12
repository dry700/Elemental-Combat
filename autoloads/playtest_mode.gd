extends CanvasLayer
## Debug-build-only tools for playtesting procedural runs.

const GRANT_QI_AMOUNT: float = 1000.0
const SKILL_POOL_SCRIPT := preload("res://scripts/resources/skills/skill_pool.gd")
const REACTIONS: Array[Dictionary] = [
	{"name": "Condensation", "pair": [&"kim", &"thuy"], "sinh": true},
	{"name": "Overgrowth", "pair": [&"thuy", &"moc"], "sinh": true},
	{"name": "Wildfire", "pair": [&"moc", &"hoa"], "sinh": true},
	{"name": "Cinder Bloom", "pair": [&"hoa", &"tho"], "sinh": true},
	{"name": "Ore Surge", "pair": [&"tho", &"kim"], "sinh": true},
	{"name": "Molten", "pair": [&"hoa", &"kim"], "sinh": false},
	{"name": "Silt", "pair": [&"tho", &"thuy"], "sinh": false},
	{"name": "Root Break", "pair": [&"moc", &"tho"], "sinh": false},
	{"name": "Sever", "pair": [&"kim", &"moc"], "sinh": false},
	{"name": "Douse", "pair": [&"thuy", &"hoa"], "sinh": false},
]

var _panel: PanelContainer
var _invincibility_button: Button
var _teleport_target: OptionButton
var _skill_target: OptionButton
var _passive_target: OptionButton
var _reaction_target: OptionButton
var _playstyle_target: OptionButton
var _tutorial_stage_target: OptionButton
var _status: Label
var _invincibility_enabled: bool = false


func _ready() -> void:
	layer = 120
	if not OS.is_debug_build():
		return
	_build_panel()


func is_panel_open() -> bool:
	return _panel != null and _panel.visible


func close_panel() -> void:
	if _panel != null:
		_panel.hide()


func _unhandled_key_input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not event.is_action_pressed("playtest_toggle", false):
		return
	_panel.visible = not _panel.visible
	if _panel.visible:
		_refresh_teleport_targets()
	get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	if not OS.is_debug_build():
		return
	var player := _get_live_player()
	if player != null and player.playtest_invincible != _invincibility_enabled:
		player.playtest_invincible = _invincibility_enabled


func _build_panel() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.offset_left = -258.0
	_panel.offset_right = -8.0
	_panel.offset_top = 8.0
	_panel.offset_bottom = 316.0
	_panel.visible = false
	root.add_child(_panel)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(scroll)
	var content := VBoxContainer.new()
	content.custom_minimum_size.x = 224.0
	content.add_theme_constant_override("separation", 4)
	scroll.add_child(content)

	var title := Label.new()
	title.text = "PLAYTEST TOOLS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(title)
	content.add_child(HSeparator.new())

	_invincibility_button = Button.new()
	_invincibility_button.toggle_mode = true
	_invincibility_button.text = "Invincibility: OFF"
	_invincibility_button.toggled.connect(_on_invincibility_toggled)
	content.add_child(_invincibility_button)
	_add_button(content, "Regenerate Current Map", _on_regenerate_pressed)

	_teleport_target = OptionButton.new()
	content.add_child(_teleport_target)
	_add_button(content, "Teleport", _on_teleport_pressed)
	_add_button(content, "+1000 Qi", _on_grant_qi_pressed)

	_skill_target = OptionButton.new()
	for skill_path in SKILL_POOL_SCRIPT.SKILL_PATHS:
		var skill := load(skill_path) as SkillData
		if skill == null:
			push_error("PlaytestMode: could not load skill resource %s" % skill_path)
			continue
		if skill.is_passive or skill.function == SkillData.Function.PASSIVE:
			continue
		_add_skill_option(_skill_target, skill, skill_path)
	content.add_child(_skill_target)
	_add_button(content, "Equip Q Skill", _on_equip_primary_skill_pressed)
	_add_button(content, "Equip E Skill", _on_equip_secondary_skill_pressed)
	_add_button(content, "Charge Energy Skills", _on_charge_energy_skills_pressed)

	var passive_label := Label.new()
	passive_label.text = "Passive skill"
	content.add_child(passive_label)
	_passive_target = OptionButton.new()
	for skill_path in SKILL_POOL_SCRIPT.SKILL_PATHS:
		var skill := load(skill_path) as SkillData
		if skill == null:
			push_error("PlaytestMode: could not load skill resource %s" % skill_path)
			continue
		if not skill.is_passive and skill.function != SkillData.Function.PASSIVE:
			continue
		_add_skill_option(_passive_target, skill, skill_path)
	content.add_child(_passive_target)
	_add_button(content, "Equip Passive Skill", _on_equip_passive_skill_pressed)

	var stat_row := HBoxContainer.new()
	content.add_child(stat_row)
	_add_button(stat_row, "Buy HP", _on_buy_vitality_pressed)
	_add_button(stat_row, "Buy Damage", _on_buy_damage_pressed)
	_add_button(stat_row, "Buy Restore", _on_buy_restore_pressed)

	_reaction_target = OptionButton.new()
	for reaction in REACTIONS:
		_reaction_target.add_item(reaction["name"])
	content.add_child(_reaction_target)

	var sinh_row := HBoxContainer.new()
	content.add_child(sinh_row)
	_add_button(sinh_row, "Sinh R1", _on_buy_sinh_rank1_pressed)
	_add_button(sinh_row, "Sinh R2", _on_buy_sinh_rank2_pressed)
	_add_button(sinh_row, "R2 Other", _on_buy_sinh_rank2_other_pressed)
	var khac_row := HBoxContainer.new()
	content.add_child(khac_row)
	_add_button(khac_row, "Khắc R1", _on_buy_khac_rank1_pressed)
	_add_button(khac_row, "Khắc R2", _on_buy_khac_rank2_pressed)

	var playstyle_label := Label.new()
	playstyle_label.text = "Playstyle upgrade"
	content.add_child(playstyle_label)
	_playstyle_target = OptionButton.new()
	for playstyle_id in UpgradeManager.playstyle_ids():
		var definition := UpgradeManager.playstyle_def(playstyle_id)
		_playstyle_target.add_item(str(definition.get("name", playstyle_id)))
		_playstyle_target.set_item_metadata(_playstyle_target.item_count - 1, playstyle_id)
	content.add_child(_playstyle_target)
	_add_button(content, "Buy Next Playstyle Rank", _on_buy_playstyle_pressed)
	var playstyle_rank_row := HBoxContainer.new()
	content.add_child(playstyle_rank_row)
	_add_button(playstyle_rank_row, "Set R0", _on_set_playstyle_rank0_pressed)
	_add_button(playstyle_rank_row, "Set R1", _on_set_playstyle_rank1_pressed)
	_add_button(playstyle_rank_row, "Set R2", _on_set_playstyle_rank2_pressed)

	var tutorial_label := Label.new()
	tutorial_label.text = "Tutorial stage"
	content.add_child(tutorial_label)
	_tutorial_stage_target = OptionButton.new()
	_tutorial_stage_target.add_item("Stage 0 - Roll loadout")
	_tutorial_stage_target.add_item("Stage 1 - First reaction")
	_tutorial_stage_target.add_item("Stage 2 - Tutorial complete")
	content.add_child(_tutorial_stage_target)
	_add_button(content, "Open Start Room Tutorial", _on_open_start_room_tutorial_pressed)
	_add_button(content, "Set Tutorial Stage", _on_set_tutorial_stage_pressed)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.text = "F12 closes. Equip active skills to Q/E or a passive to the passive slot. Charge Energy Skills fills equipped meters; +1000 Qi helps test shops."
	content.add_child(_status)


func _add_skill_option(target: OptionButton, skill: SkillData, skill_path: String) -> void:
	target.add_item(skill.skill_name)
	target.set_item_metadata(target.item_count - 1, skill_path)


func _add_button(parent: Control, text: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _refresh_teleport_targets() -> void:
	_teleport_target.clear()
	_teleport_target.add_item("Start")
	_teleport_target.set_item_metadata(0, "start")
	_teleport_target.add_item("Finish")
	_teleport_target.set_item_metadata(1, "finish")
	var room := _get_live_room()
	if room == null:
		_teleport_target.disabled = true
		return
	_teleport_target.disabled = false
	for cell in room.get_playtest_cells():
		_teleport_target.add_item("Chunk (%d, %d)" % [cell.x, cell.y])
		_teleport_target.set_item_metadata(_teleport_target.item_count - 1, cell)


func _on_invincibility_toggled(enabled: bool) -> void:
	_invincibility_enabled = enabled
	_invincibility_button.text = "Invincibility: ON" if enabled else "Invincibility: OFF"
	var player := _get_live_player()
	if player != null:
		player.playtest_invincible = enabled


func _on_open_start_room_tutorial_pressed() -> void:
	RunManager.debug_tutorial_override = true
	RunManager.loadout_rolled = false
	var error := get_tree().change_scene_to_file("res://scenes/world/rooms/start_room.tscn")
	if error == OK:
		_set_status("Opened the Start Room tutorial.")
	else:
		_set_status("Could not open the Start Room tutorial.")


func _on_set_tutorial_stage_pressed() -> void:
	var room := get_tree().get_first_node_in_group("StartRoom") as Node
	if room == null:
		var nodes := get_tree().get_nodes_in_group("room")
		for node in nodes:
			if node.has_method("debug_set_tutorial_stage"):
				room = node
				break
	if room == null:
		for node in get_tree().root.get_children():
			if node.has_method("debug_set_tutorial_stage"):
				room = node
				break
	if room == null:
		var current := get_tree().current_scene
		if current != null and current.has_method("debug_set_tutorial_stage"):
			room = current
	if room == null:
		_set_status("Open the Start Room tutorial first.")
		return
	var stage := clampi(_tutorial_stage_target.selected, 0, 2)
	room.call("debug_set_tutorial_stage", stage)
	_set_status("Tutorial set to Stage %d." % stage)


func _on_regenerate_pressed() -> void:
	if RunManager.regenerate_current_room():
		_set_status("Regenerating this procedural room.")
	else:
		_set_status("Regeneration is available in procedural rooms.")


func _on_teleport_pressed() -> void:
	var target: Variant = _teleport_target.get_item_metadata(_teleport_target.selected)
	_set_status("Teleported." if RunManager.teleport_player_to_playtest_target(target) else "No procedural teleport target is available.")


func _on_grant_qi_pressed() -> void:
	UpgradeManager.award_qi(GRANT_QI_AMOUNT)
	_set_status("Granted %d Qi." % int(GRANT_QI_AMOUNT))


func _on_equip_primary_skill_pressed() -> void:
	_equip_selected_skill(true)


func _on_equip_secondary_skill_pressed() -> void:
	_equip_selected_skill(false)


func _on_equip_passive_skill_pressed() -> void:
	_equip_selected_passive_skill()


func _on_charge_energy_skills_pressed() -> void:
	var player := _get_live_player()
	if player == null:
		_set_status("No live player to charge.")
		return
	var charged_skills := PackedStringArray()
	for slot_index in range(2):
		var skill: SkillData = player.skill_1 if slot_index == 0 else player.skill_2
		if skill == null or not skill.uses_energy or skill.energy_max <= 0.0:
			continue
		player._skill_energy[skill] = skill.energy_max
		charged_skills.append(skill.skill_name)
	if charged_skills.is_empty():
		_set_status("Equip an energy skill first.")
	else:
		_set_status("Fully charged: %s." % ", ".join(charged_skills))


func _equip_selected_skill(is_primary: bool) -> void:
	var player := _get_live_player()
	if player == null or _skill_target == null or _skill_target.item_count == 0:
		_set_status("No player or test skill is available.")
		return
	var skill_path := str(_skill_target.get_item_metadata(_skill_target.selected))
	var skill := load(skill_path) as SkillData
	if skill == null:
		push_error("PlaytestMode: selected skill resource could not be loaded: %s" % skill_path)
		_set_status("Could not load selected skill.")
		return
	_equip_active_skill(player, skill, is_primary)


func _equip_active_skill(player: Player, skill: SkillData, is_primary: bool) -> void:
	if skill.is_passive or skill.function == SkillData.Function.PASSIVE:
		_set_status("Passives can only be equipped in the passive slot.")
		return
	if player.would_duplicate_skill(is_primary, skill):
		_set_status("%s is already equipped in the other slot." % skill.skill_name)
		return
	var previous := player.skill_1 if is_primary else player.skill_2
	if previous != null:
		player._skill_cooldowns.erase(previous)
	if is_primary:
		player.skill_1 = skill
	else:
		player.skill_2 = skill
	player.skill_changed.emit(is_primary, skill)
	var slot_key := "Q" if is_primary else "E"
	_set_status("Equipped %s to %s. Close the panel and cast with %s." % [
		skill.skill_name, slot_key, slot_key,
	])


func _equip_selected_passive_skill() -> void:
	var player := _get_live_player()
	if player == null or _passive_target == null or _passive_target.item_count == 0:
		_set_status("No passive skills are available.")
		return
	var skill_path := str(_passive_target.get_item_metadata(_passive_target.selected))
	var skill := load(skill_path) as SkillData
	if skill == null:
		push_error("PlaytestMode: selected passive resource could not be loaded: %s" % skill_path)
		_set_status("Could not load selected passive skill.")
		return
	if not skill.is_passive and skill.function != SkillData.Function.PASSIVE:
		_set_status("Only passive skills can be equipped in the passive slot.")
		return
	_equip_passive_skill(player, skill)


func _equip_passive_skill(player: Player, skill: SkillData) -> void:
	if skill == null or (not skill.is_passive and skill.function != SkillData.Function.PASSIVE):
		_set_status("Only passive skills can be equipped in the passive slot.")
		return
	if player.is_passive_skill_equipped(skill):
		_set_status("%s is already equipped in the passive slot." % skill.skill_name)
		return
	if player.would_duplicate_passive_skill(skill):
		_set_status("%s is already equipped in an active slot." % skill.skill_name)
		return
	player.swap_passive_skill(skill)
	_set_status("Equipped %s in the passive slot." % skill.skill_name)


func _on_buy_vitality_pressed() -> void:
	var player := _get_live_player()
	if not UpgradeManager.purchase_vitality():
		_set_status("Not enough Qi for Vitality.")
		return
	if player != null:
		player.max_health += 10.0
		player.current_health = minf(player.current_health + 10.0, player.max_health)
	_set_status("Vitality increased by 10 HP.")


func _on_buy_damage_pressed() -> void:
	_set_status("Damage increased." if UpgradeManager.purchase_weapon_might() else "Not enough Qi for Weapon Might.")

func _on_buy_restore_pressed() -> void:
	var player := _get_live_player()
	var heal_amount: float = 0.0
	if not UpgradeManager.purchase_restore():
		_set_status("Not enough Qi for Restore.")
		return
	if player != null:
		heal_amount = player.max_health * UpgradeManager.RESTORE_HEAL_FRACTION
		player.current_health = minf(player.current_health + heal_amount, player.max_health)
	_set_status("Restore used. Healed %.0f HP." % heal_amount)

func _get_live_player() -> Player:
	if RunManager == null:
		return null
	if RunManager._player == null or not is_instance_valid(RunManager._player):
		return null
	return RunManager._player as Player

func _get_live_room() -> ProceduralRoomController:
	if RunManager == null:
		return null
	if RunManager._current_room == null or not is_instance_valid(RunManager._current_room):
		return null
	return RunManager._current_room as ProceduralRoomController

func _on_buy_rank1_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var success: bool
	if reaction["sinh"]:
		success = UpgradeManager.purchase_sinh_rank1(pair)
	else:
		success = UpgradeManager.purchase_khac_rank1(pair)
	_set_status("Rank 1 purchased." if success else "Rank 1 unavailable or not enough Qi.")

func _on_buy_sinh_rank1_pressed() -> void:
	_on_buy_rank1_pressed()

func _on_buy_sinh_rank2_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var success := UpgradeManager.purchase_sinh_rank2(pair, Elements.sinh_generated_element(pair))
	_set_status("Sinh Rank 2 purchased." if success else "Sinh Rank 1 first and check your Qi.")

func _on_buy_sinh_rank2_other_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var generated := Elements.sinh_generated_element(pair)
	var favored: StringName = pair[0] if pair[1] == generated else pair[1]
	var success := UpgradeManager.purchase_sinh_rank2(pair, favored)
	_set_status("Sinh Rank 2 (other element) purchased." if success else "Sinh Rank 1 first and check your Qi.")

func _on_buy_khac_rank1_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var success := UpgradeManager.purchase_khac_rank1(pair)
	_set_status("Khắc Rank 1 purchased." if success else "Khắc Rank 1 unavailable or not enough Qi.")

func _on_buy_khac_rank2_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var success := UpgradeManager.purchase_khac_rank2(pair)
	_set_status("Khắc Rank 2 purchased." if success else "Khắc Rank 1 first and check your Qi.")

func _on_buy_playstyle_pressed() -> void:
	var playstyle_id := _selected_playstyle_id()
	if playstyle_id == &"":
		_set_status("Select a playstyle upgrade first.")
		return
	var success := UpgradeManager.purchase_playstyle(playstyle_id)
	if success:
		var name := str(UpgradeManager.playstyle_def(playstyle_id).get("name", playstyle_id))
		_set_status("%s is now Rank %d." % [name, UpgradeManager.playstyle_rank(playstyle_id)])
	else:
		_set_status("Not enough Qi or this playstyle is already Rank 2.")


func _on_set_playstyle_rank0_pressed() -> void:
	_set_playstyle_rank(0)


func _on_set_playstyle_rank1_pressed() -> void:
	_set_playstyle_rank(1)


func _on_set_playstyle_rank2_pressed() -> void:
	_set_playstyle_rank(2)


func _set_playstyle_rank(rank: int) -> void:
	var playstyle_id := _selected_playstyle_id()
	if playstyle_id == &"":
		_set_status("Select a playstyle upgrade first.")
		return
	if not UpgradeManager.debug_set_playstyle_rank(playstyle_id, rank):
		_set_status("Could not set the selected playstyle rank.")
		return
	var name := str(UpgradeManager.playstyle_def(playstyle_id).get("name", playstyle_id))
	_set_status("%s set to Rank %d." % [name, rank])


func _selected_playstyle_id() -> StringName:
	if _playstyle_target == null or _playstyle_target.item_count == 0:
		return &""
	return StringName(_playstyle_target.get_item_metadata(_playstyle_target.selected))


func _on_buy_rank2_pressed() -> void:
	var reaction: Dictionary = REACTIONS[_reaction_target.selected]
	var pair := _selected_reaction_pair(reaction)
	var success: bool
	if reaction["sinh"]:
		success = UpgradeManager.purchase_sinh_rank2(pair, Elements.sinh_generated_element(pair))
	else:
		success = UpgradeManager.purchase_khac_rank2(pair)
	_set_status("Rank 2 purchased." if success else "Buy Rank 1 first and check your Qi.")


func _selected_reaction_pair(reaction: Dictionary) -> Array[StringName]:
	var pair: Array[StringName] = []
	for element in reaction["pair"]:
		pair.append(StringName(element))
	return pair


func _set_status(message: String) -> void:
	_status.text = message
