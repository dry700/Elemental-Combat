class_name SwooperEnemy
extends CharacterBody2D
## A fragile, aggressive flying melee enemy. It hovers above the player,
## telegraphs, and then violently dashes (swoops) through the air with a
## melee hitbox, punishing players who don't roll or parry.

@export var max_health: float = 12.0
@export var float_speed: float = 55.0
@export var swoop_speed: float = 350.0
@export var aggro_range: float = 264.0
@export var attack_range: float = 140.0
@export var attack_cooldown: float = 3.0
@export var telegraph_duration: float = 0.4
@export var swoop_duration: float = 0.35
@export var recover_duration: float = 0.7
@export var damage: float = 12.0
@export var knockback_strength: float = 150.0
@export var hover_offset_x: float = 85.0
@export var align_height_tolerance: float = 14.0
@export var starting_element: StringName = Elements.NONE
@export var starting_charge: int = 1
@export var qi_reward: float = 3.0
@export var starting_armor: float = 0.0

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
var _state_timer: float = 0.0
var _base_color: Color
var _is_flashing: bool = false
var facing: int = 1:
	set(value):
		var new_val := 1 if value >= 0 else -1
		if new_val != facing:
			facing = new_val
			_update_facing()

enum State { HOVER, TELEGRAPH, SWOOP, RECOVER }
var _state: State = State.HOVER
var _swoop_dir: Vector2 = Vector2.ZERO

var _hitbox: Hitbox
var _dash_line: Line2D
var _signature_ability: EnemyAbilityController
const DamagePopup = preload("res://scripts/ui/damage_number.gd")
const AttackSignalPopup = preload("res://scripts/ui/attack_signal.gd")

func _ready() -> void:
	_update_facing()
	hurtbox.hit_received.connect(_on_hurtbox_hit)
	_base_color = visual_polygon.color
	
	elemental.indicator_offset = Vector2(0, -14)
	if starting_element == Elements.KIM:
		starting_armor = maxf(starting_armor, 15.0)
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
		_signature_ability.ability = EnemyAbilityData.signature_for(
			starting_element,
			EnemyAbilityData.Role.MOBILE_MELEE,
			damage,
			knockback_strength,
			minf(aggro_range, attack_range)
		)
		add_child(_signature_ability)
	
	# Setup native Hitbox for the swoop attack
	_hitbox = Hitbox.new()
	_hitbox.monitoring = false
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2  # Hurtbox layer
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	_hitbox.add_child(shape)
	add_child(_hitbox)
	_hitbox.owner = self

	_dash_line = Line2D.new()
	_dash_line.name = "DashTelegraphLine"
	_dash_line.width = 2.0
	var line_color: Color = ElementIndicator.ELEMENT_COLOR.get(starting_element, Color(1.0, 0.55, 0.2))
	_dash_line.default_color = Color(line_color.r, line_color.g, line_color.b, 0.85)
	_dash_line.add_point(Vector2.ZERO)
	_dash_line.add_point(Vector2.ZERO)
	_dash_line.visible = false
	add_child(_dash_line)

func _physics_process(delta: float) -> void:
	if _is_dead:
		return
		
	var dot_damage := elemental.tick(delta)
	if dot_damage > 0.0:
		_apply_damage(dot_damage)
		
	if not _is_flashing:
		visual.set_tint(_resting_color())
		
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	
	if elemental.is_disabled():
		if _signature_ability != null:
			_signature_ability.update(delta, null, true)
		if _dash_line != null:
			_dash_line.visible = false
		velocity = Vector2.ZERO
		move_and_slide()
		return

	if _signature_ability != null:
		_signature_ability.update(delta, null, _is_dead)
		if _signature_ability.is_busy():
			if _dash_line != null:
				_dash_line.visible = false
			velocity = Vector2.ZERO
			move_and_slide()
			return
		
	var player := get_tree().get_first_node_in_group("player") as Node2D
	
	match _state:
		State.HOVER:
			_process_hover(player, delta)
		State.TELEGRAPH:
			_state_timer -= delta
			velocity = Vector2.ZERO
			if _state_timer <= 0.0:
				_start_swoop(player)
		State.SWOOP:
			_state_timer -= delta
			# Keeps flying in the swoop direction
			velocity = _swoop_dir * swoop_speed * elemental.get_speed_multiplier()
			if _state_timer <= 0.0:
				_end_swoop()
		State.RECOVER:
			_state_timer -= delta
			# Skid to a stop (looks more natural than instantly freezing)
			velocity = velocity.move_toward(Vector2.ZERO, swoop_speed * delta * 3.0)
			if _state_timer <= 0.0:
				_state = State.HOVER
				_cooldown_timer = attack_cooldown
				
	move_and_slide()

func _process_hover(player: Node2D, delta: float) -> void:
	if player == null:
		velocity = velocity.move_toward(Vector2.ZERO, float_speed * delta * 5.0)
		return
		
	var dir_val: float = sign(player.global_position.x - global_position.x)
	if dir_val != 0.0:
		facing = int(dir_val)

	var dist = global_position.distance_to(player.global_position)
	var sight_blocked := SteamCloud.blocks_vision(global_position, player.global_position)
	
	if not sight_blocked and dist <= aggro_range:
		var side := -1.0 if global_position.x < player.global_position.x else 1.0
		var hover_target := Vector2(player.global_position.x + side * hover_offset_x, player.global_position.y)
		var dist_to_hover := global_position.distance_to(hover_target)
		var height_aligned := absf(global_position.y - player.global_position.y) <= align_height_tolerance

		# Must fly to the player's height level before telegraphing a horizontal ram.
		if height_aligned and dist <= attack_range and _cooldown_timer <= 0.0:
			if _signature_ability != null and _signature_ability.try_start(player):
				velocity = Vector2.ZERO
				return
			_start_telegraph(player)
			return

		# Otherwise, fly toward the side hover point at the player's height level.
		if dist_to_hover > 10.0:
			var dir := (hover_target - global_position).normalized()
			velocity = dir * float_speed * elemental.get_speed_multiplier()
		else:
			velocity = velocity.move_toward(Vector2.ZERO, float_speed * delta * 5.0)
	else:
		velocity = velocity.move_toward(Vector2.ZERO, float_speed * delta * 5.0)


func _start_telegraph(player: Node2D) -> void:
	_state = State.TELEGRAPH
	_state_timer = telegraph_duration * (0.85 if starting_element == Elements.HOA else 1.0)
	var dir_x := 1.0 if player.global_position.x >= global_position.x else -1.0
	_swoop_dir = Vector2(dir_x, 0.0)
	facing = int(dir_x)
	if _dash_line != null:
		var line_len := swoop_speed * swoop_duration
		_dash_line.set_point_position(0, Vector2.ZERO)
		_dash_line.set_point_position(1, _swoop_dir * line_len)
		_dash_line.visible = true
	AttackSignalPopup.spawn(self, Vector2(0.0, -26.0), telegraph_duration)

func _start_swoop(_player: Node2D) -> void:
	if _dash_line != null:
		_dash_line.visible = false
	_state = State.SWOOP
	_state_timer = swoop_duration
	if _swoop_dir.x == 0.0:
		_swoop_dir = Vector2(float(facing), 0.0)
	_swoop_dir = Vector2(sign(_swoop_dir.x), 0.0)
	facing = int(_swoop_dir.x)
		
	# Enable the melee hitbox
	_hitbox.damage = damage
	_hitbox.knockback_strength = knockback_strength
	_hitbox.element = starting_element
	_hitbox.charge = starting_charge
	_hitbox.weapon_weight = &"medium"
	_hitbox.enable()

func _end_swoop() -> void:
	_hitbox.disable()
	_state = State.RECOVER
	_state_timer = recover_duration

func _resting_color() -> Color:
	if _state == State.TELEGRAPH:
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
	_is_dead = true
	if _signature_ability != null:
		_signature_ability.cancel()
	hurtbox.invulnerable = true
	_hitbox.disable()
	if _dash_line != null:
		_dash_line.visible = false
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
