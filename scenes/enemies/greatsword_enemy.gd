class_name GreatswordEnemy
extends CharacterBody2D
## Heavy melee enemy wielding a greatsword. Alternates between a normal
## cleave (Charge 1) and a rhythmic charged heavy cleave (Charge 2) with
## longer windup, forward lunge, wider reach, and higher damage/knockback.

signal defeated

@export var patrol_speed: float = 40.0
@export var patrol_distance: float = 90.0
@export var flash_duration: float = 0.08
@export var starting_element: StringName = Elements.NONE
@export var starting_charge: int = 1
@export var starting_armor: float = 12.0
@export var enemy_stats: EnemyStats

@export_group("Greatsword Tuning")
@export var normal_reach: float = 20.0
@export var normal_hitbox_radius: float = 11.0
@export var normal_lunge_speed: float = 80.0
@export var charged_damage_mult: float = 1.7
@export var charged_reach_mult: float = 1.35
@export var charged_knockback_mult: float = 1.6
@export var charged_lunge_speed: float = 160.0
@export var recover_duration: float = 0.35

const SLOWED_TINT: Color = Color(0.55, 0.75, 1.0)
const DISABLED_TINT: Color = Color(1.0, 0.55, 0.25)
const TELEGRAPH_TINT: Color = Color(1.0, 0.9, 0.3)
const CHARGED_TELEGRAPH_TINT: Color = Color(1.0, 0.5, 0.9)
const DEATH_TINT: Color = Color(0.3, 0.3, 0.3)
const DEATH_FADE_DELAY: float = 0.3
const RUNE_DROP_CHANCE: float = 0.35

const DamagePopup = preload("res://scripts/ui/damage_number.gd")
const AttackSignalPopup = preload("res://scripts/ui/attack_signal.gd")
const SlashVFXScene = preload("res://scripts/combat/slash_vfx.gd")

enum State { PATROL, CHASE, WINDUP, SWING, RECOVER, COOLDOWN }

@onready var hurtbox: Hurtbox = $Hurtbox
@onready var visual_polygon: Polygon2D = $PlaceholderVisual
@onready var visual: SpriteVisual = $SpriteVisual
@onready var health_bar: ProgressBar = $HealthBar
@onready var weapon_pivot: Node2D = $WeaponPivot
@onready var weapon_sprite: Sprite2D = $WeaponPivot/WeaponSprite

var elemental := ElementalCombatant.new()
var _state: State = State.PATROL
var _state_timer: float = 0.0
var _cooldown_timer: float = 0.0
var _attack_count: int = 0
var _current_is_charged: bool = false
var _is_elemental_slam: bool = false
var _attack_direction: float = 1.0

var _current_health: float = 0.0
var _is_dead: bool = false
var _is_flashing: bool = false
var _base_color: Color
var _spawn_x: float
var _patrol_direction: int = 1
var _hitbox: Hitbox
var _hitbox_shape: CircleShape2D
var _lunge_trail: Line2D
var _signature_ability: EnemyAbilityController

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

	var resolved_element := _active_element()
	if resolved_element == Elements.KIM:
		starting_armor = maxf(starting_armor, 20.0)
	elif resolved_element == Elements.THO:
		starting_armor = maxf(starting_armor, 28.0)
	elemental.indicator_offset = Vector2(0.0, -18.0)
	elemental.armor = starting_armor
	elemental.innate_element = resolved_element
	add_child(elemental)
	elemental.cc_resistance.configure(
		enemy_stats.cc_free_hits if enemy_stats != null else 999,
		enemy_stats.cc_window_seconds if enemy_stats != null else 8.0
	)
	elemental.bonus_damage_dealt.connect(_on_bonus_damage_dealt)
	elemental.apply_starting_status(resolved_element, starting_charge)

	if weapon_sprite != null:
		ElementIndicator.apply_element_tint(weapon_sprite, resolved_element)

	if enemy_stats != null:
		_current_health = enemy_stats.max_health
		health_bar.value = 100.0
		add_to_group("enemies")
	else:
		health_bar.visible = false
	if resolved_element != Elements.NONE:
		_signature_ability = EnemyAbilityController.new()
		var slam := EnemyAbilityData.signature_for(
			resolved_element,
			EnemyAbilityData.Role.HEAVY_MELEE,
			enemy_stats.damage if enemy_stats != null else 15.0,
			enemy_stats.knockback_strength if enemy_stats != null else 180.0,
			enemy_stats.aggro_range if enemy_stats != null else 108.0
		)
		slam.telegraph_duration = enemy_stats.special_telegraph_duration if enemy_stats != null else 0.9
		_signature_ability.ability = slam
		add_child(_signature_ability)

	_hitbox = Hitbox.new()
	_hitbox.monitoring = false
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	var shape := CollisionShape2D.new()
	_hitbox_shape = CircleShape2D.new()
	_hitbox_shape.radius = normal_hitbox_radius
	shape.shape = _hitbox_shape
	_hitbox.add_child(shape)
	add_child(_hitbox)
	_hitbox.owner = self

	_lunge_trail = Line2D.new()
	_lunge_trail.name = "ChargedLungeTrail"
	_lunge_trail.width = 4.0
	_lunge_trail.top_level = true
	_lunge_trail.visible = false
	add_child(_lunge_trail)


func _physics_process(delta: float) -> void:
	if _is_dead:
		return

	var dot_damage := elemental.tick(delta)
	if dot_damage > 0.0:
		_apply_damage(dot_damage)
	if _active_element() == Elements.MOC and enemy_stats != null and _current_health > 0.0 and _current_health < enemy_stats.max_health:
		_current_health = minf(enemy_stats.max_health, _current_health + 1.5 * delta)
		health_bar.value = (_current_health / enemy_stats.max_health) * 100.0

	if not _is_flashing:
		visual.set_tint(_resting_color())

	if not is_on_floor():
		var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
		velocity.y += gravity * delta

	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	if _signature_ability != null:
		_signature_ability.update(delta, null, _is_dead or elemental.is_disabled())

	if elemental.is_disabled():
		if _state == State.WINDUP or _state == State.SWING:
			interrupt_attack()
		velocity.x = 0.0
		move_and_slide()
		return

	var player := get_tree().get_first_node_in_group("player") as Node2D
	if enemy_stats == null:
		_process_patrol()
		move_and_slide()
		return

	match _state:
		State.PATROL:
			_process_patrol()
			if _can_see_player(player):
				_state = State.CHASE
		State.CHASE:
			if not _can_see_player(player):
				_state = State.PATROL
				return
			var dx := player.global_position.x - global_position.x
			if dx != 0.0:
				facing = int(sign(dx))
			var dist := global_position.distance_to(player.global_position)
			if dist <= enemy_stats.attack_range:
				if _cooldown_timer <= 0.0:
					_start_windup(player)
				else:
					velocity.x = 0.0
					_state = State.COOLDOWN
			else:
				velocity.x = float(facing) * enemy_stats.chase_speed * elemental.get_speed_multiplier()
		State.WINDUP:
			velocity.x = 0.0
			_state_timer -= delta
			_update_weapon_windup_pose()
			if _state_timer <= 0.0:
				_start_swing()
		State.SWING:
			_state_timer -= delta
			if _is_elemental_slam:
				velocity.x = 0.0
			else:
				var lunge := charged_lunge_speed if _current_is_charged else normal_lunge_speed
				velocity.x = _attack_direction * lunge * elemental.get_speed_multiplier()
			if _current_is_charged and _lunge_trail != null and _lunge_trail.visible:
				_lunge_trail.add_point(global_position)
				if _lunge_trail.get_point_count() > 10:
					_lunge_trail.remove_point(0)
			if _state_timer <= 0.0:
				_end_swing()
		State.RECOVER:
			velocity.x = move_toward(velocity.x, 0.0, 520.0 * delta)
			_state_timer -= delta
			if _state_timer <= 0.0:
				_reset_weapon_pose()
				_state = State.COOLDOWN
		State.COOLDOWN:
			velocity.x = 0.0
			if not _can_see_player(player):
				_state = State.PATROL
			elif _cooldown_timer <= 0.0:
				_state = State.CHASE

	move_and_slide()


func _process_patrol() -> void:
	if global_position.x >= _spawn_x + patrol_distance:
		_patrol_direction = -1
	elif global_position.x <= _spawn_x - patrol_distance:
		_patrol_direction = 1
	if _patrol_direction != 0:
		facing = _patrol_direction
	velocity.x = _patrol_direction * patrol_speed * elemental.get_speed_multiplier()


func _can_see_player(player: Node2D) -> bool:
	if player == null or enemy_stats == null:
		return false
	if global_position.distance_to(player.global_position) > enemy_stats.aggro_range:
		return false
	return not SteamCloud.blocks_vision(global_position, player.global_position)


func _start_windup(player: Node2D = null) -> void:
	_attack_count += 1
	var every := maxi(1, enemy_stats.special_attack_every)
	_current_is_charged = (_attack_count % every) == 0
	_is_elemental_slam = (
		_current_is_charged
		and _signature_ability != null
		and _signature_ability.try_start(player)
	)
	_attack_direction = float(facing)
	_state = State.WINDUP
	_state_timer = enemy_stats.special_telegraph_duration if _current_is_charged else enemy_stats.telegraph_duration
	if _active_element() == Elements.KIM:
		_state_timer *= 0.9
	velocity.x = 0.0
	AttackSignalPopup.spawn(self, Vector2(0.0, -30.0), _state_timer, _current_is_charged)
	_update_weapon_windup_pose()


func _start_swing() -> void:
	_state = State.SWING
	if _is_elemental_slam:
		_state_timer = maxf(_signature_ability.ability.active_duration, 0.1)
		velocity.x = 0.0
		ScreenShake.shake(4.5, 0.16)
		return
	_state_timer = maxf(enemy_stats.active_window, 0.1)

	var reach := normal_reach * (charged_reach_mult if _current_is_charged else 1.0)
	var radius := normal_hitbox_radius * (1.3 if _current_is_charged else 1.0)
	_hitbox_shape.radius = radius
	_hitbox.position = Vector2(_attack_direction * reach, -2.0)
	_hitbox.damage = enemy_stats.damage * (charged_damage_mult if _current_is_charged else 1.0)
	_hitbox.knockback_strength = enemy_stats.knockback_strength * (charged_knockback_mult if _current_is_charged else 1.0)
	_hitbox.weapon_weight = &"heavy"
	_hitbox.element = _active_element()
	_hitbox.charge = 2 if _current_is_charged else 1
	_hitbox.enable()

	if weapon_pivot != null:
		weapon_pivot.rotation_degrees = 75.0 * _attack_direction
		weapon_pivot.scale = Vector2(facing, 1.0)

	_spawn_slash_vfx()
	if _current_is_charged and _active_element() == Elements.THO:
		ScreenShake.shake(4.5, 0.16)
	if _current_is_charged and _lunge_trail != null:
		var trail_color: Color = ElementIndicator.ELEMENT_COLOR.get(_active_element(), CHARGED_TELEGRAPH_TINT)
		_lunge_trail.width = 6.0 if _active_element() == Elements.HOA else 4.0
		_lunge_trail.default_color = Color(trail_color.r, trail_color.g, trail_color.b, 0.72)
		_lunge_trail.clear_points()
		_lunge_trail.add_point(global_position)
		_lunge_trail.visible = true


func _end_swing() -> void:
	if _hitbox != null:
		_hitbox.disable()
	_is_elemental_slam = false
	if _lunge_trail != null:
		_lunge_trail.visible = false
		_lunge_trail.clear_points()
	_cooldown_timer = enemy_stats.attack_cooldown if enemy_stats != null else 1.2
	_state = State.RECOVER
	_state_timer = recover_duration * (1.25 if _current_is_charged else 1.0)


func interrupt_attack() -> void:
	if _hitbox != null:
		_hitbox.disable()
	if _signature_ability != null:
		_signature_ability.cancel()
	_is_elemental_slam = false
	if _lunge_trail != null:
		_lunge_trail.visible = false
		_lunge_trail.clear_points()
	_reset_weapon_pose()
	_cooldown_timer = maxf(_cooldown_timer, 0.35)
	_state = State.COOLDOWN


func _update_weapon_windup_pose() -> void:
	if weapon_pivot == null:
		return
	var target_deg := -125.0 if _current_is_charged else -95.0
	weapon_pivot.rotation_degrees = target_deg * _attack_direction
	var charge_scale := 1.18 if _current_is_charged else 1.0
	weapon_pivot.scale = Vector2(facing * charge_scale, charge_scale)
	if weapon_sprite != null:
		if _current_is_charged:
			weapon_sprite.modulate = CHARGED_TELEGRAPH_TINT
		else:
			weapon_sprite.modulate = TELEGRAPH_TINT


func _reset_weapon_pose() -> void:
	if weapon_pivot == null:
		return
	weapon_pivot.rotation_degrees = -25.0 * facing
	weapon_pivot.scale = Vector2(facing, 1.0)
	if weapon_sprite != null:
		weapon_sprite.modulate = Color.WHITE
		ElementIndicator.apply_element_tint(weapon_sprite, _active_element())


func _spawn_slash_vfx() -> void:
	var slash := SlashVFXScene.new()
	slash.element = _active_element()
	slash.scale = Vector2(_attack_direction * (1.35 if _current_is_charged else 1.0), 1.35 if _current_is_charged else 1.0)
	_hitbox.add_child(slash)


func _active_element() -> StringName:
	if starting_element != Elements.NONE:
		return starting_element
	if enemy_stats != null:
		return enemy_stats.element
	return Elements.NONE


func _update_facing() -> void:
	if visual != null:
		visual.scale.x = absf(visual.scale.x) * facing
	if visual_polygon != null:
		visual_polygon.scale.x = absf(visual_polygon.scale.x) * facing
	if weapon_pivot != null and _state != State.WINDUP and _state != State.SWING:
		weapon_pivot.rotation_degrees = -25.0 * facing
		weapon_pivot.scale = Vector2(facing, 1.0)


func _resting_color() -> Color:
	if _state == State.WINDUP:
		return CHARGED_TELEGRAPH_TINT if _current_is_charged else TELEGRAPH_TINT
	if elemental.is_disabled():
		return DISABLED_TINT
	if elemental.is_slowed():
		return SLOWED_TINT
	var elem := _active_element()
	if elem != Elements.NONE and ElementIndicator.ELEMENT_COLOR.has(elem):
		return _base_color.lerp(ElementIndicator.ELEMENT_COLOR[elem], 0.32)
	return _base_color


func get_health_ratio() -> float:
	if enemy_stats == null or enemy_stats.max_health <= 0.0:
		return 1.0
	return clampf(_current_health / enemy_stats.max_health, 0.0, 1.0)


func is_charged_attack() -> bool:
	return _current_is_charged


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
	DamagePopup.spawn(self, mitigated, Vector2(0.0, -14.0), is_perfect)
	_flash()
	if enemy_stats != null and not _is_dead:
		_current_health -= mitigated
		health_bar.value = (_current_health / enemy_stats.max_health) * 100.0
		if _current_health <= 0.0:
			_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	defeated.emit()
	interrupt_attack()
	hurtbox.invulnerable = true
	visual.set_tint(DEATH_TINT)
	health_bar.visible = false
	if enemy_stats != null:
		QiOrb.spawn_burst(get_parent(), global_position, enemy_stats.qi_reward)
		var elem := _active_element()
		if elem != Elements.NONE:
			if randf() < RUNE_DROP_CHANCE:
				var rune := RunePickup.new()
				rune.set_rune(RuneRoller.default().roll(RunePickup.roll_spirit_element(elem), RuneData.Target.WEAPON))
				rune.global_position = global_position
				get_parent().add_child.call_deferred(rune)
			SkillPickup.spawn_drop(get_parent(), global_position, elem, 0.08)
	await get_tree().create_timer(DEATH_FADE_DELAY).timeout
	queue_free()


func _flash() -> void:
	_is_flashing = true
	visual.set_tint(Color.WHITE)
	await get_tree().create_timer(flash_duration).timeout
	_is_flashing = false
	if not _is_dead:
		visual.set_tint(_resting_color())
