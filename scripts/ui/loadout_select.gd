extends Control

const LoadoutRollerScript := preload("res://scripts/run/loadout_roller.gd")
const STARTING_WEAPON_PATHS: Array[String] = LoadoutRollerScript.STARTING_WEAPON_PATHS

## Novel weapons enter the loadout pool after being purchased from a shop.
const SHOP_ONLY_WEAPON_PATHS: Array[String] = [
	"res://scripts/resources/weapons/dao.tres",
	"res://scripts/resources/weapons/song_kiem.tres",
	"res://scripts/resources/weapons/mau.tres",
	"res://scripts/resources/weapons/quan_dao.tres",
	"res://scripts/resources/weapons/lien_chau_no.tres",
	"res://scripts/resources/weapons/dinh_nam_dao.tres",
]

const STARTING_SKILL_PATHS: Array[String] = LoadoutRollerScript.STARTING_SKILL_PATHS

@onready var weapon_1_vbox: VBoxContainer = $MarginContainer/VBoxContainer/HBoxContainer/Weapon1/VBoxContainer
@onready var weapon_2_vbox: VBoxContainer = $MarginContainer/VBoxContainer/HBoxContainer/Weapon2/VBoxContainer
@onready var skill_1_vbox: VBoxContainer = $MarginContainer/VBoxContainer/HBoxContainer/Skill1/VBoxContainer
@onready var skill_2_vbox: VBoxContainer = $MarginContainer/VBoxContainer/HBoxContainer/Skill2/VBoxContainer
@onready var passive_vbox: VBoxContainer = $MarginContainer/VBoxContainer/HBoxContainer/Passive/VBoxContainer

@onready var start_button: Button = $MarginContainer/VBoxContainer/BottomRow/StartButton
@onready var error_label: Label = $MarginContainer/VBoxContainer/BottomRow/ErrorLabel

var _weapon_pool: Array[String] = []
var _skill_pool: Array[String] = []
var _passive_pool: Array[String] = []

var _selected_weapon_1: String = ""
var _selected_weapon_2: String = ""
var _selected_skill_1: String = ""
var _selected_skill_2: String = ""
var _selected_passive: String = ""

func _ready() -> void:
	_build_pools()
	_populate_column(weapon_1_vbox, _weapon_pool, func(path): _selected_weapon_1 = path; _validate())
	_populate_column(weapon_2_vbox, _weapon_pool, func(path): _selected_weapon_2 = path; _validate())
	_populate_column(skill_1_vbox, _skill_pool, func(path): _selected_skill_1 = path; _validate())
	_populate_column(skill_2_vbox, _skill_pool, func(path): _selected_skill_2 = path; _validate())
	_populate_passive_column()
	
	start_button.pressed.connect(_on_start_pressed)
	_validate()


func _build_pools() -> void:
	var pools := LoadoutRollerScript.build_pools()
	_weapon_pool = _string_array(pools.get("weapons", []))
	_skill_pool = _string_array(pools.get("skills", []))
	_passive_pool = _string_array(pools.get("passives", []))


func _add_skill_to_loadout_pool(path: String) -> void:
	var skills: Array[String] = _skill_pool
	var passives: Array[String] = _passive_pool
	LoadoutRollerScript._add_skill_to_pool(path, skills, passives)
	_skill_pool = skills
	_passive_pool = passives


func _string_array(values: Variant) -> Array[String]:
	var result: Array[String] = []
	if values is Array:
		for value in values:
			result.append(str(value))
	return result


func _populate_passive_column() -> void:
	_populate_column(passive_vbox, _passive_pool, func(path): _selected_passive = path; _validate(), true)


func _populate_column(
	vbox: VBoxContainer,
	pool: Array[String],
	on_selected: Callable,
	include_none: bool = false
) -> void:
	if include_none:
		var none_button := Button.new()
		none_button.text = "None"
		none_button.toggle_mode = true
		none_button.set_meta("path", "")
		none_button.pressed.connect(func():
			for child in vbox.get_children():
				if child is Button and child != none_button:
					child.button_pressed = false
			none_button.button_pressed = true
			on_selected.call("")
		)
		vbox.add_child(none_button)
	for path in pool:
		var btn := Button.new()
		# Load the resource to get its name
		var res_name = path.get_file().get_basename().replace("_", " ").capitalize()
		var res = load(path)
		if res != null:
			if "weapon_name" in res:
				res_name = res.weapon_name
			elif "skill_name" in res:
				res_name = res.skill_name
				
		btn.text = res_name
		btn.toggle_mode = true
		btn.set_meta("path", path)
		btn.pressed.connect(func():
			# Untoggle other buttons in the same column
			for child in vbox.get_children():
				if child is Button and child != btn:
					child.button_pressed = false
			# If user tries to untoggle, force it back to pressed
			if not btn.button_pressed:
				btn.button_pressed = true
			on_selected.call(path)
		)
		vbox.add_child(btn)


func _validate() -> void:
	var ready_to_start := true
	var error_msg := ""
	
	_update_column_disabled(weapon_1_vbox, _selected_weapon_2)
	_update_column_disabled(weapon_2_vbox, _selected_weapon_1)
	_update_column_disabled(skill_1_vbox, _selected_skill_2)
	_update_column_disabled(skill_2_vbox, _selected_skill_1)
	_update_column_disabled(passive_vbox, "")
	
	if _selected_weapon_1 == "" or _selected_weapon_2 == "" or _selected_skill_1 == "" or _selected_skill_2 == "":
		ready_to_start = false
		error_msg = "Please select an option for all 4 slots."
	elif _selected_weapon_1 == _selected_weapon_2:
		ready_to_start = false
		error_msg = "Pick two different weapons."
	elif _selected_skill_1 == _selected_skill_2:
		ready_to_start = false
		error_msg = "Pick two different skills."
		
	start_button.disabled = not ready_to_start
	error_label.text = error_msg

func _update_column_disabled(vbox: VBoxContainer, selected_in_other: String) -> void:
	for child in vbox.get_children():
		if child is Button and child.has_meta("path"):
			var path = child.get_meta("path")
			child.disabled = (path == selected_in_other and selected_in_other != "")


func _on_start_pressed() -> void:
	_set_pending_loadout()
	get_tree().change_scene_to_file("res://scenes/world/procedural_run.tscn")


func _set_pending_loadout() -> void:
	RunManager.pending_weapon_path = _selected_weapon_1
	RunManager.pending_secondary_weapon_path = _selected_weapon_2
	RunManager.pending_skill_1_path = _selected_skill_1
	RunManager.pending_skill_2_path = _selected_skill_2
	RunManager.pending_passive_path = _selected_passive
