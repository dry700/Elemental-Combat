class_name ArrowProjectile
extends BaseProjectile
## Bow arrow. Unlike SkillProjectile (zero-damage, calls handle_hit directly)
## this builds a full HitData and goes through Hurtbox.take_hit(), so damage,
## knockback, hit-stop, screen shake, ICD and reactions behave exactly like a
## melee Hitbox hit. Single-target: consumed on first hit.

const SHAFT_LENGTH: float = 8.0
const HEAD_SIZE: float = 2.5

var damage: float = 10.0
var knockback_strength: float = 80.0
var weapon_weight: StringName = &"medium"
var perfect_condition: WeaponStats.PerfectCondition = WeaponStats.PerfectCondition.NONE
var perfect_multiplier: float = 1.5
var spawn_position: Vector2 = Vector2.ZERO

var _spent: bool = false


func _init() -> void:
	radius = 2.0
	speed = 240.0
	lifetime = 0.6


func _resolve_hit(hurtbox: Hurtbox) -> void:
	if _spent:
		return
	_spent = true
	var safe_attacker = attacker if is_instance_valid(attacker) else null
	var use_player_upgrades := (safe_attacker == null or safe_attacker is Player) and UpgradeManager != null
	var is_perfect := false
	if perfect_condition == WeaponStats.PerfectCondition.LONG_RANGE:
		var long_limit := UpgradeManager.long_range_distance() if use_player_upgrades else 110.0
		if spawn_position.distance_to(hurtbox.global_position) >= long_limit:
			is_perfect = true
	elif perfect_condition == WeaponStats.PerfectCondition.CLOSE_RANGE:
		var close_limit := UpgradeManager.close_range_distance() if use_player_upgrades else 40.0
		if spawn_position.distance_to(hurtbox.global_position) <= close_limit:
			is_perfect = true
	var final_damage := damage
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
