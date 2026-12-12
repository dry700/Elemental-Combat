class_name StartRoom
extends RoomController

func _enter_tree() -> void:
	add_to_group("StartRoom")

const LoadoutStationScript := preload("res://scripts/items/loadout_station.gd")
const TestDummyScript := preload("res://scenes/enemies/test_dummy.gd")
const PlayerScene := preload("res://scenes/player/player.tscn")

const TUTORIAL_MARKER_PATHS: Array[String] = ["DummySpawnOne", "DummySpawnTwo"]
const PLAYER_PROMPT_OFFSET := Vector2(-40, -46)

signal stage_changed(stage_index: int)

@export var tutorial_required_override: Variant = null
@export var exit_scene_path: String = "res://scenes/world/procedural_run.tscn"

@onready var stage_label: Label = get_node_or_null("CanvasLayer/StageLabel") as Label
@onready var helper_label: Label = get_node_or_null("CanvasLayer/HelperLabel") as Label

var tutorial_required: bool = true
var _stage_index: int = 0
var _rolled: bool = false
var _tutorial_completed: bool = false
var _triggered_dummies: Array[Node] = []
var _dummies: Array[Node] = []
var _player_prompt_label: Label = null
var _has_moved: bool = false
var _has_jumped: bool = false


func _ready() -> void:
	tutorial_required = SaveManager.has_completed_tutorial() == false
	if RunManager.debug_tutorial_override:
		tutorial_required = true
	if tutorial_required_override is bool:
		tutorial_required = tutorial_required_override

	_spawn_player_if_needed()

	_tutorial_completed = not tutorial_required
	super._ready()

	_force_start_room_layout()
	_connect_loadout_station()
	_connect_exit()
	if tutorial_required:
		_setup_movement_prompt()
	_refresh_stage_prompt()


func _spawn_player_if_needed() -> void:
	var existing := get_node_or_null("Player") as Player
	if existing == null:
		existing = get_tree().get_first_node_in_group("player") as Player
	if existing != null:
		RunManager._player = existing
		return
	var player := PlayerScene.instantiate() as Player
	player.position = get_player_spawn_position()
	player.weapon = load("res://scripts/resources/weapons/training_greatsword.tres")
	player.secondary_weapon = load("res://scripts/resources/weapons/training_hammer.tres")
	add_child(player)
	RunManager._player = player


func _force_start_room_layout() -> void:
	if exit != null:
		exit.locked = true

	var tutorial_section := get_node_or_null("TutorialSection")
	var gate := get_node_or_null("Gate")
	var boundary_right := get_node_or_null("BoundaryRight") as StaticBody2D

	if not tutorial_required:
		if tutorial_section != null:
			tutorial_section.free()
		if gate != null:
			gate.free()
		if boundary_right != null:
			boundary_right.position.x = 225.0
		if exit != null:
			exit.position.x = 205.0
		var short_camera := camera_horizontal_limits
		short_camera.x = -225.0
		short_camera.y = 225.0
		camera_horizontal_limits = short_camera
		_apply_camera_horizontal_limits(camera_horizontal_limits)
	else:
		_disable_dummies()


func _disable_dummies() -> void:
	for marker_name in TUTORIAL_MARKER_PATHS:
		var marker := get_node_or_null("TutorialSection/" + marker_name)
		if marker == null:
			continue
		for child in marker.get_children():
			if child is TestDummy:
				child.visible = false
				child.process_mode = Node.PROCESS_MODE_DISABLED


func _connect_loadout_station() -> void:
	var station := get_node_or_null("LoadoutStation") as LoadoutStationScript
	if station == null:
		for node in get_children():
			if node is LoadoutStationScript:
				station = node
				break
	if station == null:
		push_error("StartRoom is missing a LoadoutStation")
		return
	if RunManager.loadout_rolled:
		station.start_spent()
		_on_loadout_rolled()
	else:
		station.loadout_rolled.connect(_on_loadout_rolled)


func _connect_exit() -> void:
	if exit != null:
		exit.player_entered.connect(_on_exit_entered, CONNECT_ONE_SHOT)


func _on_loadout_rolled() -> void:
	if _rolled:
		_refresh_exit_rule()
		return
	_rolled = true
	var gate := get_node_or_null("Gate")
	if gate != null:
		gate.queue_free()
	if tutorial_required:
		_activate_dummies()
	_refresh_exit_rule()


func _activate_dummies() -> void:
	var section := get_node_or_null("TutorialSection")
	if section == null:
		return
	for marker_name in TUTORIAL_MARKER_PATHS:
		var marker := section.get_node_or_null(marker_name)
		if marker == null:
			continue
		var dummy: Node = load("res://scenes/enemies/test_dummy.tscn").instantiate()
		dummy.set("enemy_stats", null)
		dummy.set("starting_element", Elements.KIM)
		dummy.set("starting_charge", 1)
		dummy.set("starting_armor", 10.0)
		marker.add_child(dummy)
		dummy.position = Vector2.ZERO
		_dummies.append(dummy)
		var combatant := dummy.get("elemental") as ElementalCombatant
		if combatant != null and not combatant.reaction_triggered.is_connected(_on_dummy_reaction):
			combatant.reaction_triggered.connect(_on_dummy_reaction.bind(dummy))


func _on_dummy_reaction(_outcome: int, _pair: Array, dummy: Node) -> void:
	if not tutorial_required or _tutorial_completed or dummy == null:
		return
	if _triggered_dummies.has(dummy):
		return
	_triggered_dummies.append(dummy)
	_stage_index = mini(_stage_index + 1, 2)
	stage_changed.emit(_stage_index)
	_refresh_stage_prompt()
	if _stage_index >= 2:
		_tutorial_completed = true
		_refresh_exit_rule()


func _refresh_stage_prompt() -> void:
	if stage_label == null or helper_label == null:
		return
	stage_label.visible = tutorial_required
	helper_label.visible = tutorial_required
	if not tutorial_required:
		return
	match _stage_index:
		0:
			stage_label.text = "Stage 0 - Roll your loadout"
			helper_label.text = "Walk to the station and press F."
		1:
			stage_label.text = "Stage 1 - Reaction"
			helper_label.text = "Trigger a reaction on the other dummy."
		_:
			stage_label.text = "Tutorial complete"
			helper_label.text = "The exit is unlocked."


func _setup_movement_prompt() -> void:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null:
		player = find_child("Player", true, false) as Player
	if player == null:
		return
	_player_prompt_label = Label.new()
	_player_prompt_label.text = "Use A/D to Move"
	_player_prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_player_prompt_label.position = PLAYER_PROMPT_OFFSET
	_player_prompt_label.size = Vector2(80, 16)
	_player_prompt_label.add_theme_font_size_override("font_size", 10)
	player.add_child(_player_prompt_label)


func _process(delta: float) -> void:
	if _player_prompt_label == null:
		return
	if not _has_moved and Input.get_axis("move_left", "move_right") != 0.0:
		_has_moved = true
	if not _has_jumped and Input.is_action_just_pressed("jump"):
		_has_jumped = true
	if _has_moved and _has_jumped:
		_player_prompt_label.visible = false
	elif _has_moved:
		_player_prompt_label.text = "Use Space Bar to Jump"


func _refresh_exit_rule() -> void:
	if exit == null:
		return
	exit.locked = not (_rolled and (not tutorial_required or _tutorial_completed))


func debug_set_tutorial_stage(stage: int) -> void:
	if not tutorial_required:
		tutorial_required = true
		_tutorial_completed = false
		_force_start_room_layout()

	for dummy in _dummies:
		if is_instance_valid(dummy):
			dummy.queue_free()
	_dummies.clear()
	_triggered_dummies.clear()

	var station := get_node_or_null("LoadoutStation") as LoadoutStationScript
	stage = clampi(stage, 0, 2)

	if stage == 0:
		_rolled = false
		_stage_index = 0
		_tutorial_completed = false
		if station != null:
			station.reset_for_tutorial()
	else:
		_rolled = true
		if station != null:
			station.start_spent()
		_activate_dummies()
		_stage_index = stage
		_tutorial_completed = stage >= 2
		if stage == 1:
			_triggered_dummies.append(_dummies[0] if not _dummies.is_empty() else null)

	_refresh_stage_prompt()
	_refresh_exit_rule()


func _check_cleared() -> void:
	pass


func _on_exit_entered() -> void:
	if tutorial_required and not RunManager.debug_tutorial_override:
		SaveManager.mark_tutorial_completed()
	if RunManager._run_active:
		return
	if RunManager.debug_tutorial_override:
		RunManager.debug_tutorial_override = false
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
