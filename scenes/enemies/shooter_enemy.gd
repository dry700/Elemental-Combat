class_name ShooterEnemy
extends CharacterBody2D

signal defeated

@export var max_health: float = 25.0
@export var move_speed: float = 50.0
@export var aggro_range: float = 240.0
@export var attack_range: float = 160.0
@export var can_move: bool = true
@export var attack_cooldown_moving: float = 2.5
@export var attack_cooldown_still: float = 1.0
@export var telegraph_duration: float = 0.5
@export var damage: float = 10.0
@export var projectile_speed: float = 200.0
@export var starting_element: StringName = Elements.NONE
@export var starting_charge: int = 1
@export var qi_reward: float = 3.0
@export var starting_armor: float = 5.0

const SLOWED_TINT: Color = Color(0.55, 0.75, 1.0)
const DISABLED_TINT: Color = Color(1.0, 0.55, 0.25)
const TELEGRAPH_TINT: Color = Color(1.0, 0.9, 0.3)
const DEATH_TINT: Color = Color(0.3, 0.3, 0.3)
const RUNE_DROP_CHANCE: float = 0.35

@onready var hurtbox: Hurtbox = $Hurtbox
@onready var visual_polygon: Polygon2D = $PlaceholderVisual
@onready var visual: SpriteVisual = $SpriteVisual
@onready var health_bar: ProgressBar = $HealthBar

var elemental := ElementalCombatant.new()
var _current_health: float = 0.0
var _is_dead: bool = false
var _cooldown_timer: float = 0.0
var _is_telegraphing: bool = false
var _signature_ability: EnemyAbilityController
var _base_color: Color
var _is_flashing: bool = false
const DamagePopup = preload("res://scripts/ui/damage_number.gd")
const AttackSignalPopup = preload("res://scripts/ui/attack_signal.gd")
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
	
	elemental.indicator_offset = Vector2(0, -14)
	elemental.armor = starting_armor
	elemental.innate_element = starting_element
	add_child(elemental)
	elemental.cc_resistance.configure(999, 8.0)
	elemental.bonus_damage_dealt.connect(_on_bonus_damage_dealt)
	elemental.apply_starting_status(starting_element, starting_charge)
	
	_current_health = max_health
	health_bar.value = 100.0
	add_to_group("enemies")
	if starting_element != Elements.NONE:
		_signature_ability = EnemyAbilityController.new()
		var role := EnemyAbilityData.Role.STATIONARY_RANGED if not can_move else EnemyAbilityData.Role.MOBILE_RANGED
		_signature_ability.ability = EnemyAbilityData.signature_for(
			starting_element,
			role,
			damage,
			55.0,
			minf(aggro_range, attack_range)
		)
		add_child(_signature_ability)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
		
	var dot_damage := elemental.tick(delta)
	if dot_damage > 0.0:
		_apply_damage(dot_damage)
		
	if not _is_flashing:
		visual.set_tint(_resting_color())
		
	if not is_on_floor():
		velocity.y += ProjectSettings.get_setting("physics/2d/default_gravity") * delta
		
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if _signature_ability != null:
		var ability_target: Node2D
		if player != null and not elemental.is_disabled() and not _is_telegraphing:
			var distance := global_position.distance_to(player.global_position)
			var can_target := distance <= aggro_range and distance <= attack_range
			if can_target and not SteamCloud.blocks_vision(global_position, player.global_position):
				ability_target = player
		_signature_ability.update_for_target(delta, ability_target, _is_dead or elemental.is_disabled())
		if _signature_ability.is_busy():
			velocity.x = 0.0
			move_and_slide()
			return
	
	if elemental.is_disabled() or _is_telegraphing:
		velocity.x = 0.0
		move_and_slide()
		return
		
	if player != null:
		var dir_val: float = sign(player.global_position.x - global_position.x)
		if dir_val != 0.0:
			facing = int(dir_val)
		var dist = global_position.distance_to(player.global_position)
		var sight_blocked := SteamCloud.blocks_vision(global_position, player.global_position)
		
		if not sight_blocked and dist <= aggro_range:
			if dist <= attack_range:
				velocity.x = 0.0
				if _cooldown_timer <= 0.0:
					_start_attack(player)
			elif can_move:
				var dir = sign(player.global_position.x - global_position.x)
				velocity.x = dir * move_speed * elemental.get_speed_multiplier()
			else:
				velocity.x = 0.0
		else:
			velocity.x = 0.0
	else:
		velocity.x = 0.0
		
	move_and_slide()

func _start_attack(player: Node2D) -> void:
	_is_telegraphing = true
	AttackSignalPopup.spawn(self, Vector2(0.0, -28.0), telegraph_duration)
	await get_tree().create_timer(telegraph_duration).timeout
	if _is_dead or elemental.is_disabled():
		_is_telegraphing = false
		return
		
	if is_instance_valid(player):
		var raw_dir = player.global_position - global_position
		var snapped_dir: Vector2
		# Snap to 4-way cardinal direction
		if abs(raw_dir.x) > abs(raw_dir.y):
			snapped_dir = Vector2(sign(raw_dir.x), 0)
		else:
			snapped_dir = Vector2(0, sign(raw_dir.y))
			
		_shoot(snapped_dir)
		if starting_element == Elements.THUY and RunManager != null and RunManager.loop >= 2:
			await get_tree().create_timer(0.14).timeout
			if not _is_dead and not elemental.is_disabled():
				_shoot(snapped_dir)
		
	_is_telegraphing = false
	_cooldown_timer = attack_cooldown_moving if can_move else attack_cooldown_still

func _shoot(dir: Vector2) -> void:
	var proj = ArrowProjectile.new()
	proj.global_position = global_position
	proj.direction = dir
	proj.speed = projectile_speed
	proj.damage = damage
	proj.element = starting_element
	proj.attacker = self
	proj.weapon_weight = &"light"
	proj.charge = 1
	get_tree().current_scene.add_child(proj)

func _resting_color() -> Color:
	if _is_telegraphing:
		return TELEGRAPH_TINT
	if elemental.is_disabled():
		return DISABLED_TINT
	if elemental.is_slowed():
		return SLOWED_TINT
	if starting_element != Elements.NONE and ElementIndicator.ELEMENT_COLOR.has(starting_element):
		return _base_color.lerp(ElementIndicator.ELEMENT_COLOR[starting_element], 0.32)
	return _base_color

func get_health_ratio() -> float:
	if max_health <= 0.0:
		return 1.0
	return clampf(_current_health / max_health, 0.0, 1.0)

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
	_flash()
	DamagePopup.spawn(self, mitigated, Vector2(0, -10), is_perfect)
	if not _is_dead:
		_current_health -= mitigated
		health_bar.value = (_current_health / max_health) * 100.0
		if _current_health <= 0.0:
			_die()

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
	QiOrb.spawn_burst(get_parent(), global_position, qi_reward)
	if starting_element != Elements.NONE:
		if randf() < RUNE_DROP_CHANCE:
			var rune := RunePickup.new()
			rune.set_rune(RuneRoller.default().roll(RunePickup.roll_spirit_element(starting_element), RuneData.Target.WEAPON))
			rune.global_position = global_position
			get_parent().add_child.call_deferred(rune)
		SkillPickup.spawn_drop(get_parent(), global_position, starting_element, 0.08)
	await get_tree().create_timer(0.3).timeout
	queue_free()

func _flash() -> void:
	_is_flashing = true
	visual.set_tint(Color.WHITE)
	await get_tree().create_timer(0.08).timeout
	_is_flashing = false
	visual.set_tint(_resting_color())

func _update_facing() -> void:
	if visual != null:
		visual.scale.x = absf(visual.scale.x) * facing
	if visual_polygon != null:
		visual_polygon.scale.x = absf(visual_polygon.scale.x) * facing


