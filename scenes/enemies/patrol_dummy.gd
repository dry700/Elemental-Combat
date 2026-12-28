class_name PatrolDummy
extends CharacterBody2D

signal defeated
## Moving test target — same reaction handling as TestDummy, plus actual
## movement, now doubling as a chasing melee enemy (A.6) when enemy_stats
## is assigned. Patrols normally until the player enters aggro_range, at
## which point combat_ai takes over movement entirely until the player
## leaves range again.

@export var patrol_speed: float = 60.0
@export var patrol_distance: float = 120.0
@export var flash_duration: float = 0.08
@export var starting_element: StringName = Elements.NONE
@export var starting_charge: int = 1
@export var starting_armor: float = 10.0
@export var enemy_stats: EnemyStats  ## A.6 — null keeps this a pure patrol-and-take-damage target, same as before.

const SLOWED_TINT: Color = Color(0.55, 0.75, 1.0)
const DISABLED_TINT: Color = Color(1.0, 0.55, 0.25)
const TELEGRAPH_TINT: Color = Color(1.0, 0.9, 0.3)
const SPECIAL_TELEGRAPH_TINT: Color = Color(1.0, 0.5, 0.9)

@onready var hurtbox: Hurtbox = $Hurtbox
@onready var visual_polygon: Polygon2D = $PlaceholderVisual
@onready var visual: SpriteVisual = $SpriteVisual
const DamagePopup = preload("res://scripts/ui/damage_number.gd")
@onready var health_bar: ProgressBar = $HealthBar

var elemental := ElementalCombatant.new()
var combat_ai: EnemyCombatAI
var _signature_ability: EnemyAbilityController
var _current_health: float = 0.0
var _is_dead: bool = false

var _total_damage_taken: float = 0.0
var _base_color: Color
var _is_flashing: bool = false
var _is_telegraphing: bool = false
var _telegraph_is_special: bool = false
var _spawn_x: float
var _patrol_direction: int = 1
var facing: int = 1:
	set(value):
		var new_val := 1 if value >= 0 else -1
		if new_val != facing:
			facing = new_val
			_update_facing()


func _ready() -> void:
	_update_facing()
	hurtbox.hit_received.connect(_on_hurtbox_hit)
	_base_color = visual_polygon.color
	_spawn_x = global_position.x

	elemental.indicator_offset = Vector2(0, -14)
	elemental.armor = starting_armor
	elemental.innate_element = starting_element
	add_child(elemental)
	elemental.cc_resistance.configure(999, 8.0)
	elemental.bonus_damage_dealt.connect(_on_bonus_damage_dealt)
	elemental.apply_starting_status(starting_element, starting_charge)

	if enemy_stats != null:
		elemental.cc_resistance.configure(enemy_stats.cc_free_hits, enemy_stats.cc_window_seconds)
		_current_health = enemy_stats.max_health
		health_bar.value = 100.0
		add_to_group("enemies")
		combat_ai = EnemyCombatAI.new()
		combat_ai.stats = enemy_stats
		combat_ai.can_chase = true
		add_child(combat_ai)
		combat_ai.telegraph_started.connect(_on_telegraph_started)
		if starting_element != Elements.NONE:
			_signature_ability = EnemyAbilityController.new()
			_signature_ability.ability = EnemyAbilityData.signature_for(
				starting_element,
				EnemyAbilityData.Role.SPIRIT,
				enemy_stats.damage,
				enemy_stats.knockback_strength,
				enemy_stats.aggro_range
			)
			add_child(_signature_ability)
	else:
		health_bar.visible = false


func _physics_process(delta: float) -> void:
	if _is_dead:
		return
	var dot_damage := elemental.tick(delta)
	if dot_damage > 0.0:
		_apply_damage(dot_damage)

	if not _is_flashing:
		visual.set_tint(_resting_color())

	if not is_on_floor():
		var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
		velocity.y += gravity * delta

	var player := get_tree().get_first_node_in_group("player") as Node2D
	var ability_target: Node2D
	if player != null and combat_ai != null and not elemental.is_disabled():
		var distance := global_position.distance_to(player.global_position)
		if distance <= enemy_stats.aggro_range and distance > enemy_stats.attack_range:
			ability_target = player
	if _signature_ability != null:
		_signature_ability.update_for_target(delta, ability_target, _is_dead or elemental.is_disabled())
	if combat_ai != null and player != null and (_signature_ability == null or not _signature_ability.is_busy()):
		combat_ai.update(delta, player.global_position)
	if _signature_ability != null and _signature_ability.is_busy():
		velocity.x = 0.0
		move_and_slide()
		return

	if combat_ai != null and combat_ai.is_engaged():
		_process_combat_movement(player)
	else:
		_process_patrol()

	move_and_slide()


## Aggroed (chasing, telegraphing, or attacking) — overrides ordinary
## patrol movement entirely, same override relationship
## elemental.is_disabled() already has over patrol below.
func _process_combat_movement(player: Node2D) -> void:
	if elemental.is_disabled() or (_signature_ability != null and _signature_ability.is_busy()):
		velocity.x = 0.0
		return
	if player != null:
		var dir_val: float = sign(player.global_position.x - global_position.x)
		if dir_val != 0.0:
			facing = int(dir_val)
	if combat_ai.should_chase() and player != null:
		var dir: float = sign(player.global_position.x - global_position.x)
		velocity.x = dir * combat_ai.stats.chase_speed * elemental.get_speed_multiplier()
	else:
		velocity.x = 0.0  ## Telegraphing/attacking/in-range-on-cooldown — holds position.


func _process_patrol() -> void:
	if elemental.is_disabled():
		velocity.x = 0.0
		return

	if global_position.x >= _spawn_x + patrol_distance:
		_patrol_direction = -1
	elif global_position.x <= _spawn_x - patrol_distance:
		_patrol_direction = 1

	if _patrol_direction != 0:
		facing = _patrol_direction

	velocity.x = _patrol_direction * patrol_speed * elemental.get_speed_multiplier()


func _update_facing() -> void:
	if visual != null:
		visual.scale.x = absf(visual.scale.x) * facing
	if visual_polygon != null:
		visual_polygon.scale.x = absf(visual_polygon.scale.x) * facing


func _resting_color() -> Color:
	if _is_telegraphing:
		return SPECIAL_TELEGRAPH_TINT if _telegraph_is_special else TELEGRAPH_TINT
	if elemental.is_disabled():
		return DISABLED_TINT
	if elemental.is_slowed():
		return SLOWED_TINT
	var elem := elemental.innate_element if elemental != null else starting_element
	if elem != Elements.NONE and ElementIndicator.ELEMENT_COLOR.has(elem):
		return _base_color.lerp(ElementIndicator.ELEMENT_COLOR[elem], 0.32)
	return _base_color


func get_health_ratio() -> float:
	if enemy_stats == null or enemy_stats.max_health <= 0.0:
		return 1.0
	return clampf(_current_health / enemy_stats.max_health, 0.0, 1.0)


func _on_hurtbox_hit(hit_data: HitData) -> void:
	if elemental.try_absorb_hit(hit_data.source):
		var absorbed_weight: StringName = &"heavy" if hit_data.perfect else hit_data.weapon_weight
		HitStop.freeze_for_weight(absorbed_weight)
		ScreenShake.shake(3.0, 0.12)
		return
	_apply_damage(hit_data.damage, hit_data.perfect)
	var weight: StringName = &"heavy" if hit_data.perfect else hit_data.weapon_weight
	HitStop.freeze_for_weight(weight)
	ScreenShake.shake_for_weight(weight)
	elemental.handle_hit(hit_data)


func _on_bonus_damage_dealt(amount: float) -> void:
	if _is_dead or hurtbox.invulnerable:
		return
	if elemental.try_absorb_hit():
		return
	_apply_damage(amount)


func _apply_damage(amount: float, is_perfect: bool = false) -> void:
	var mitigated := elemental.mitigate_damage(amount)
	_total_damage_taken += mitigated
	DamagePopup.spawn(self, mitigated, Vector2(0, -10), is_perfect)
	_flash()
	if enemy_stats != null and not _is_dead:
		_current_health -= mitigated
		health_bar.value = (_current_health / enemy_stats.max_health) * 100.0
		if _current_health <= 0.0:
			_die()


const DEATH_TINT: Color = Color(0.3, 0.3, 0.3)
const DEATH_FADE_DELAY: float = 0.3

func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	if _signature_ability != null:
		_signature_ability.cancel()
	defeated.emit()
	hurtbox.invulnerable = true
	visual.set_tint(DEATH_TINT)
	health_bar.visible = false
	if enemy_stats != null:
		QiOrb.spawn_burst(get_parent(), global_position, enemy_stats.qi_reward)
		if enemy_stats.element != Elements.NONE:
			var rune := RunePickup.new()
			rune.set_rune(RuneRoller.default().roll(RunePickup.roll_spirit_element(enemy_stats.element), RuneData.Target.WEAPON))
			rune.global_position = global_position
			get_parent().add_child.call_deferred(rune)
			SkillPickup.spawn_drop(get_parent(), global_position, enemy_stats.element, 0.08)
	await get_tree().create_timer(DEATH_FADE_DELAY).timeout
	queue_free()


func _flash() -> void:
	_is_flashing = true
	visual.set_tint(Color.WHITE)
	await get_tree().create_timer(flash_duration).timeout
	_is_flashing = false
	visual.set_tint(_resting_color())


func _on_telegraph_started(is_special: bool) -> void:
	_is_telegraphing = true
	_telegraph_is_special = is_special
	var total := (combat_ai.stats.special_telegraph_duration if is_special else combat_ai.stats.telegraph_duration) + combat_ai.stats.active_window
	await get_tree().create_timer(total).timeout
	_is_telegraphing = false
