class_name ArrowProjectile
extends BaseProjectile
## Bow arrow. Unlike SkillProjectile (zero-damage, calls handle_hit directly)
## this builds a full HitData and goes through Hurtbox.take_hit(), so damage,
## knockback, hit-stop, screen shake, ICD and reactions behave exactly like a
## melee Hitbox hit. Single-target: consumed on first hit.

const SHAFT_LENGTH: float = 8.0
const HEAD_SIZE: float = 2.5
const COLLISION_RADIUS: float = 5.0
const FALLOFF_DISTANCE: float = 50.0
const MIN_DAMAGE_RATIO: float = 0.4
const PAST_RANGE_GRAVITY_SCALE: float = 1.0

var damage: float = 10.0
var knockback_strength: float = 80.0
var weapon_weight: StringName = &"medium"
var perfect_condition: WeaponStats.PerfectCondition = WeaponStats.PerfectCondition.NONE
var perfect_multiplier: float = 1.5
var effective_range: float = 0.0
var spawn_position: Vector2 = Vector2.ZERO

var _spent: bool = false


func _init() -> void:
	super._init()
	radius = COLLISION_RADIUS
	speed = 240.0
	lifetime = 0.6


func _physics_process(delta: float) -> void:
	if effective_range > 0.0 and spawn_position.distance_to(global_position) >= effective_range:
		motion.gravity_scale = PAST_RANGE_GRAVITY_SCALE
	super._physics_process(delta)
	if _motion_initialized and not motion.velocity.is_zero_approx():
		direction = motion.velocity.normalized()
	queue_redraw()


func _damage_ratio(distance: float) -> float:
	if effective_range <= 0.0 or distance <= effective_range:
		return 1.0
	var t := clampf((distance - effective_range) / FALLOFF_DISTANCE, 0.0, 1.0)
	return lerpf(1.0, MIN_DAMAGE_RATIO, t)


func _resolve_hit(hurtbox: Hurtbox) -> void:
	if _spent:
		return
	_spent = true
	var safe_attacker = attacker if is_instance_valid(attacker) else null
	var use_player_upgrades := (safe_attacker == null or safe_attacker is Player) and UpgradeManager != null
	var dist := spawn_position.distance_to(hurtbox.global_position)
	var is_perfect := false
	if perfect_condition == WeaponStats.PerfectCondition.LONG_RANGE:
		var long_limit := UpgradeManager.long_range_distance() if use_player_upgrades else 110.0
		var within_effective := effective_range <= 0.0 or dist <= effective_range
		if within_effective and dist >= long_limit:
			is_perfect = true
	elif perfect_condition == WeaponStats.PerfectCondition.CLOSE_RANGE:
		var close_limit := UpgradeManager.close_range_distance() if use_player_upgrades else 40.0
		if dist <= close_limit:
			is_perfect = true
	var final_damage := damage * _damage_ratio(dist)
	if is_perfect:
		final_damage *= perfect_multiplier

	var hit_data := HitData.new(final_damage, direction.normalized() * knockback_strength, safe_attacker, is_perfect)
	hit_data.weapon_weight = weapon_weight
	hit_data.element = element
	hit_data.charge = charge
	hurtbox.take_hit(hit_data)
	if not hurtbox.invulnerable and safe_attacker != null and safe_attacker.has_method("on_weapon_hit_landed"):
		safe_attacker.call("on_weapon_hit_landed", hurtbox)
	queue_free()


func _draw() -> void:
	var color: Color = ElementIndicator.ELEMENT_COLOR.get(element, Color(0.9, 0.85, 0.7))
	var dir := direction.normalized()
	var perp := Vector2(-dir.y, dir.x)
	var tip := dir * SHAFT_LENGTH * 0.5
	var tail := -dir * SHAFT_LENGTH * 0.5
	draw_line(tail, tip, color, 1.2)
	draw_colored_polygon(PackedVector2Array([
		tip + dir * HEAD_SIZE,
		tip + perp * HEAD_SIZE * 0.6,
		tip - perp * HEAD_SIZE * 0.6,
	]), color)
