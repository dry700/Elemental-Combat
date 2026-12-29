class_name SkillPickup
extends Area2D
## A skill lying in the world (A.5's loadout, made physically pickable).
## All pickup INPUT now lives on the Hud autoload (see hud.gd's pickup
## selection overlay) — mirrors WeaponPickup exactly: this script only
## tracks proximity (_player_in_range) and draws the in-world prompt.
## Circle shape with Q/E labels rather than WeaponPickup's square with
## 1/2 — the actual cast keys ARE Q/E (input_setup.gd), so labelling by
## the real key the player will press to USE it (after equipping) is
## more useful here than a slot index, and the shape difference means
## the two pickup types read apart at a glance in the world.

enum Slot { PRIMARY, SECONDARY, PASSIVE }
const SkillPoolScript := preload("res://scripts/resources/skills/skill_pool.gd")

static func spawn_drop(parent: Node, position: Vector2, element: StringName, chance: float = 1.0) -> SkillPickup:
	if parent == null or randf() > chance:
		return null
	var rolled_skill := SkillPoolScript.roll([], element)
	if rolled_skill == null:
		return null
	var pickup := SkillPickup.new()
	pickup.skill = rolled_skill
	pickup.global_position = position
	parent.add_child.call_deferred(pickup)
	return pickup

@export var skill: SkillData
@export var slot: Slot = Slot.PRIMARY

const RADIUS: float = 5.0
const ICON_SIZE: float = 16.0
const PRIMARY_COLOR := Color(0.45, 0.8, 0.75)
const SECONDARY_COLOR := Color(0.75, 0.45, 0.8)
const PROMPT_COLOR := Color(1.0, 1.0, 1.0, 0.9)

var _picked_up: bool = false
var _player_in_range: Player = null


func _ready() -> void:
	add_to_group("skill_pickups")
	monitoring = true
	collision_layer = 0
	collision_mask = 1
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = RADIUS
	shape.shape = circle
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _picked_up or skill == null:
		return
	var player := body as Player
	if player == null:
		return
	_player_in_range = player
	queue_redraw()


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		queue_redraw()


func _default_target_is_primary(player: Player) -> bool:
	if is_passive_skill():
		return true
	if player.skill_1 == null:
		return true
	if player.skill_2 == null:
		return false
	return slot == Slot.PRIMARY


func is_passive_skill() -> bool:
	return skill != null and (skill.is_passive or skill.function == SkillData.Function.PASSIVE)


func _do_pickup(player: Player, is_primary: bool) -> bool:
	if player == null or skill == null:
		return false
	if is_passive_skill():
		if player.would_duplicate_passive_skill(skill) or player.is_passive_skill_equipped(skill):
			return false
		var old_passive := player.swap_passive_skill(skill)
		if old_passive != null:
			_spawn_dropped(old_passive, Slot.PASSIVE)
	else:
		if player.would_duplicate_skill(is_primary, skill):
			return false
		var target_slot := Slot.PRIMARY if is_primary else Slot.SECONDARY
		var previous := player.swap_skill(is_primary, skill)
		if previous != null:
			_spawn_dropped(previous, target_slot)
	_picked_up = true
	queue_free()
	return true


func _spawn_dropped(old_skill: SkillData, slot_to_preserve: Slot) -> void:
	var scene_root := get_parent()
	if scene_root == null:
		return
	var dropped := SkillPickup.new()
	dropped.skill = old_skill
	dropped.slot = slot_to_preserve
	dropped.global_position = global_position
	scene_root.add_child(dropped)


func _draw() -> void:
	var color := PRIMARY_COLOR if slot == Slot.PRIMARY else SECONDARY_COLOR
	var pickup_element: StringName = skill.element if skill != null else Elements.NONE
	PickupElementGlow.draw_halo(self, pickup_element, Vector2.ZERO, ICON_SIZE * 0.5)
	if skill != null and skill.icon != null:
		draw_texture_rect(skill.icon, Rect2(Vector2(-ICON_SIZE * 0.5, -ICON_SIZE * 0.5), Vector2.ONE * ICON_SIZE), false)
	else:
		draw_circle(Vector2.ZERO, RADIUS, color)
		draw_arc(Vector2.ZERO, RADIUS, 0, TAU, 24, Color.BLACK, 1.5)
		var is_passive := slot == Slot.PASSIVE
		var label := "PASSIVE" if is_passive else ("Q" if slot == Slot.PRIMARY else "E")
		var label_position := Vector2(-14, 3) if is_passive else Vector2(-4, 5)
		var font_size := 7 if is_passive else 14
		draw_string(ThemeDB.fallback_font, label_position, label, HORIZONTAL_ALIGNMENT_CENTER, -1, font_size, Color.BLACK)
	PickupElementGlow.draw_badge(self, pickup_element, Vector2(12.5, -7.5))
	if _player_in_range != null:
		draw_string(ThemeDB.fallback_font, Vector2(-40, -RADIUS - 6), _prompt_text(), HORIZONTAL_ALIGNMENT_CENTER, 80, 12, PROMPT_COLOR)

func _prompt_text() -> String:
	return "F Pick up"
