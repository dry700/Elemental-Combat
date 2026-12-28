class_name EnemyAbilityData
extends Resource

enum ControlEffect { NONE, SLOW, DISABLE }
enum Delivery { AREA, PROJECTILE }
enum Role { STATIONARY_RANGED, MOBILE_RANGED, HEAVY_MELEE, SPIRIT, MOBILE_MELEE }

@export var element: StringName = Elements.NONE
@export var delivery: Delivery = Delivery.AREA
@export var activation_range: float = 140.0
@export_range(0.1, 30.0, 0.1) var cooldown: float = 5.0
@export_range(0.0, 5.0, 0.05) var telegraph_duration: float = 0.8
@export_range(0.05, 1.0, 0.05) var active_duration: float = 0.15
@export_range(1.0, 200.0, 1.0) var radius: float = 32.0
@export_range(0.0, 100.0, 0.5) var damage: float = 8.0
@export_range(0.0, 500.0, 1.0) var knockback_strength: float = 60.0
@export_range(1, 2, 1) var charge: int = 1
@export var control_effect: ControlEffect = ControlEffect.NONE
@export_range(0.0, 5.0, 0.05) var control_duration: float = 0.0
@export_range(0.1, 1.0, 0.05) var slow_speed_multiplier: float = 0.6
@export_range(50.0, 400.0, 1.0) var projectile_speed: float = 180.0
@export_range(0.2, 2.0, 0.05) var projectile_lifetime: float = 0.85


static func signature_for(
	element_type: StringName,
	role: Role,
	base_damage: float,
	base_knockback: float,
	trigger_range: float
) -> EnemyAbilityData:
	var data := EnemyAbilityData.new()
	data.element = element_type
	data.activation_range = trigger_range
	data.charge = 1
	match role:
		Role.STATIONARY_RANGED:
			data.cooldown = 5.5
			data.telegraph_duration = 0.85
			data.radius = 36.0
			data.damage = base_damage * 0.55
			data.knockback_strength = base_knockback * 0.7
		Role.MOBILE_RANGED:
			data.delivery = Delivery.PROJECTILE
			data.cooldown = 5.0
			data.telegraph_duration = 0.65
			data.active_duration = 0.08
			data.radius = 20.0
			data.damage = base_damage * 0.7
			data.knockback_strength = base_knockback * 0.75
			data.projectile_speed = 175.0
		Role.HEAVY_MELEE:
			data.cooldown = 4.5
			data.telegraph_duration = 0.9
			data.active_duration = 0.16
			data.radius = 44.0
			data.damage = base_damage * 0.8
			data.knockback_strength = base_knockback * 0.75
			data.charge = 2
		Role.SPIRIT:
			data.cooldown = 4.0
			data.telegraph_duration = 0.75
			data.active_duration = 0.14
			data.radius = 32.0
			data.damage = base_damage * 0.6
			data.knockback_strength = base_knockback * 0.65
		Role.MOBILE_MELEE:
			data.cooldown = 4.5
			data.telegraph_duration = 0.65
			data.active_duration = 0.14
			data.radius = 34.0
			data.damage = base_damage * 0.6
			data.knockback_strength = base_knockback * 0.7

	match element_type:
		Elements.KIM:
			data.radius *= 0.9
			data.damage *= 0.9
		Elements.HOA:
			data.radius *= 0.95
			data.damage *= 1.1
		Elements.THUY:
			data.radius *= 1.1
			data.damage *= 0.9
			data.control_effect = ControlEffect.SLOW
			data.control_duration = 1.1
			data.slow_speed_multiplier = 0.6
		Elements.MOC:
			data.radius *= 0.9
			data.damage *= 0.8
			data.control_effect = ControlEffect.SLOW
			data.control_duration = 1.3
			data.slow_speed_multiplier = 0.5
		Elements.THO:
			data.radius *= 1.1
			data.damage *= 1.15
			data.knockback_strength *= 1.1
	return data
