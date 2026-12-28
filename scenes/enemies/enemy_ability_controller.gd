class_name EnemyAbilityController
extends Node2D

enum State { READY, TELEGRAPH, ACTIVE }

@export var ability: EnemyAbilityData

var _state: State = State.READY
var _timer: float = 0.0
var _cooldown_timer: float = 0.0
var _target: Node2D
var _committed_position: Vector2 = Vector2.ZERO
var _telegraph: EnemyAbilityTelegraph
var _hitbox: Hitbox
var _hitbox_shape: CollisionShape2D


func _ready() -> void:
	_telegraph = EnemyAbilityTelegraph.new()
	_telegraph.visible = false
	add_child(_telegraph)

	_hitbox = Hitbox.new()
	_hitbox.monitoring = false
	_hitbox.collision_layer = 0
	_hitbox.collision_mask = 2
	_hitbox.top_level = true
	_hitbox_shape = CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = ability.radius if ability != null else 32.0
	_hitbox_shape.shape = circle
	_hitbox.add_child(_hitbox_shape)
	add_child(_hitbox)
	_hitbox.owner = get_parent()
	_hitbox.hit_landed.connect(_on_hit_landed)


func update(delta: float, target: Node2D, interrupted: bool = false) -> void:
	_cooldown_timer = maxf(_cooldown_timer - delta, 0.0)
	if interrupted:
		cancel()
		return

	match _state:
		State.TELEGRAPH:
			if not is_instance_valid(_target):
				cancel()
				return
			_telegraph.global_position = _target.global_position
			_timer -= delta
			_telegraph.progress = 1.0 - clampf(_timer / maxf(ability.telegraph_duration, 0.001), 0.0, 1.0)
			_telegraph.queue_redraw()
			if _timer <= 0.0:
				_activate(_target.global_position)
		State.ACTIVE:
			_timer -= delta
			if _timer <= 0.0:
				_hitbox.disable()
				_state = State.READY
		State.READY:
			if is_instance_valid(target):
				try_start(target)


func update_for_target(delta: float, target: Node2D, interrupted: bool = false) -> void:
	if is_instance_valid(target) and ability != null:
		if global_position.distance_to(target.global_position) > ability.activation_range:
			target = null
		elif SteamCloud.blocks_vision(global_position, target.global_position):
			target = null
	update(delta, target, interrupted)


func try_start(target: Node2D) -> bool:
	if ability == null or _state != State.READY or _cooldown_timer > 0.0:
		return false
	if not is_instance_valid(target):
		return false

	_target = target
	_state = State.TELEGRAPH
	_timer = maxf(ability.telegraph_duration, 0.0)
	_telegraph.element = ability.element
	_telegraph.radius = ability.radius
	_telegraph.progress = 0.0
	_telegraph.global_position = target.global_position
	_telegraph.visible = true
	_telegraph.queue_redraw()
	if _timer <= 0.0:
		_activate(target.global_position)
	return true


func cancel() -> void:
	if _hitbox != null:
		_hitbox.disable()
	if _telegraph != null:
		_telegraph.visible = false
	_state = State.READY
	_timer = 0.0
	_target = null


func is_busy() -> bool:
	return _state != State.READY


func get_committed_position() -> Vector2:
	return _committed_position


func _activate(impact_position: Vector2) -> void:
	_committed_position = impact_position
	_target = null
	_telegraph.visible = false
	if ability.delivery == EnemyAbilityData.Delivery.PROJECTILE:
		_hitbox.disable()
		_spawn_projectile(_committed_position)
	else:
		(_hitbox_shape.shape as CircleShape2D).radius = ability.radius
		_hitbox.global_position = _committed_position
		_hitbox.damage = ability.damage
		_hitbox.knockback_strength = ability.knockback_strength
		_hitbox.weapon_weight = &"medium"
		_hitbox.element = ability.element
		_hitbox.charge = ability.charge
		_hitbox.enable()
	_state = State.ACTIVE
	_timer = maxf(ability.active_duration, 0.05)
	_cooldown_timer = maxf(ability.cooldown, 0.1)


func _spawn_projectile(impact_position: Vector2) -> void:
	var owner := get_parent() as Node2D
	if owner == null:
		push_error("Enemy ability projectile has no Node2D owner")
		return
	var projectile := ArrowProjectile.new()
	projectile.global_position = owner.global_position
	projectile.direction = (impact_position - owner.global_position).normalized()
	if projectile.direction.is_zero_approx():
		projectile.direction = Vector2.RIGHT
	projectile.speed = ability.projectile_speed
	projectile.lifetime = ability.projectile_lifetime
	projectile.radius = 4.0
	projectile.damage = ability.damage
	projectile.knockback_strength = ability.knockback_strength
	projectile.element = ability.element
	projectile.charge = ability.charge
	projectile.attacker = owner
	projectile.weapon_weight = &"light"
	projectile.add_to_group("enemy_ability_projectiles")
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	scene_root.add_child(projectile)


func _on_hit_landed(hurtbox: Hurtbox) -> void:
	if ability.control_effect == EnemyAbilityData.ControlEffect.NONE or ability.control_duration <= 0.0:
		return
	var target := hurtbox.owner if hurtbox.owner != null else hurtbox.get_parent()
	if target == null or not "elemental" in target:
		return
	var elemental := target.get("elemental") as ElementalCombatant
	if elemental == null:
		return
	match ability.control_effect:
		EnemyAbilityData.ControlEffect.SLOW:
			elemental.apply_control_slow(ability.slow_speed_multiplier, ability.control_duration, get_parent())
		EnemyAbilityData.ControlEffect.DISABLE:
			elemental.apply_control(ability.control_duration, 0.0, get_parent())
