class_name LoadoutStation
extends Area2D

const LoadoutRollerScript := preload("res://scripts/run/loadout_roller.gd")

signal loadout_rolled

const HALF_SIZE: float = 12.0
const PROMPT_COLOR := Color(1.0, 1.0, 1.0, 0.9)

var _player_in_range: Player = null
var _used: bool = false


func _ready() -> void:
	add_to_group("loadout_stations")
	monitoring = true
	collision_layer = 0
	collision_mask = 1

	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(HALF_SIZE, HALF_SIZE) * 2.0
	shape.shape = rect
	add_child(shape)

	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func is_prompt_visible() -> bool:
	return _player_in_range != null and is_instance_valid(_player_in_range)


func request_use() -> bool:
	if _used or not is_prompt_visible():
		return false

	var roll := LoadoutRollerScript.roll(
		LoadoutRollerScript.build_pools(),
		null,
		Elements.KIM
	)
	var player := _player_in_range

	var weapon_1 := load(roll.weapon_1) as WeaponStats
	var weapon_2 := load(roll.weapon_2) as WeaponStats
	var skill_1 := load(roll.skill_1) as SkillData
	var skill_2 := load(roll.skill_2) as SkillData
	var passive := load(roll.passive) as SkillData if not str(roll.passive).is_empty() else null

	if weapon_1 != null:
		player.swap_weapon(true, weapon_1)
	if weapon_2 != null:
		player.swap_weapon(false, weapon_2)
	if skill_1 != null:
		player.swap_skill(true, skill_1)
	if skill_2 != null:
		player.swap_skill(false, skill_2)
	player.swap_passive_skill(passive)

	player._skill_cooldowns.clear()
	player._skill_energy.clear()

	RunManager.loadout_rolled = true
	RunManager.save_mid_run()
	_used = true
	loadout_rolled.emit()
	queue_redraw()
	return true


func start_spent() -> void:
	_used = true
	queue_redraw()


func reset_for_tutorial() -> void:
	_used = false
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	var player := body as Player
	if player == null:
		return
	_player_in_range = player
	queue_redraw()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		queue_redraw()


func _draw() -> void:
	var s := HALF_SIZE
	draw_rect(Rect2(Vector2(-s, -s), Vector2(s * 2.0, s * 2.0)), Color(0.95, 0.75, 0.25, 0.9), true)
	draw_rect(Rect2(Vector2(-s, -s), Vector2(s * 2.0, s * 2.0)), Color.BLACK, false, 1.5)
	if _player_in_range != null and is_instance_valid(_player_in_range):
		var prompt := "F Roll Loadout" if not _used else "Loadout locked"
		draw_string(ThemeDB.fallback_font, Vector2(-55, -s - 12), prompt, HORIZONTAL_ALIGNMENT_CENTER, 110, 12, PROMPT_COLOR)
