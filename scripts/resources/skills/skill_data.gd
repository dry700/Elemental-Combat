class_name SkillData
extends Resource
## Describes one active skill (Appendix A.5) or passive skill (plan-skills.md).
## Resource-based, same reasoning as WeaponStats — authored/tuned as .tres
## assets rather than hardcoded.

enum Function {
	APPLY_SELF,          ## Stoneguard: status.apply() straight to self, no reaction check (A.3's Wu-bait case — building up your OWN status, not reacting to a hit).
	REMOVE_APPLY_SELF,   ## Cleansing Tide: clears own status (bypasses Charge), then applies a fresh one.
	APPLY_SINGLE_TARGET, ## Ignite Dart: fires a traveling SkillProjectile that resolves through the full Sinh/Khắc pipeline on its first hit, same as a weapon hit — no longer an instant hitscan (see SkillProjectile).
	REMOVE_ENEMY,        ## Rending Edge: strips a target enemy's status, bypasses Charge, no damage.
	APPLY_AREA,          ## Overgrowth Snare: spawns an A.7 Zone at the caster's position.
	AREA_BURST,
	PROJECTILE_FAN,
	DASH,
	BUFF_ARMOR,
	JUMP_SLAM,
	APPLY_SHIELD,
	APPLY_SWEEP_BUFF,    ## Maid's Sweep: energy-gated self-buff that makes weapon swings Thổ with bigger reach/hitbox and a damage multiplier (plan-shop-and-skills §7).
	PASSIVE,             ## Passive skills (plan-skills §2): never cast, active while equipped in the passive slot.
}

enum CastVFXStyle {
	BURST,
	WAVE,
}

@export var skill_name: String = "Skill"
@export_multiline var description: String = ""
@export var icon: Texture2D
@export var element: StringName = &"none"
@export var function: Function = Function.APPLY_SELF
## Passive skills (plan-skills §2): works while equipped, never cast.
@export var is_passive: bool = false
@export var cast_vfx_style: CastVFXStyle = CastVFXStyle.BURST
@export var cooldown: float = 10.0
## Energy-gated skills (plan-shop-and-skills §7): no cooldown — cast only
## when the per-skill energy meter is full, then reset it. Filled by
## player-triggered reactions involving this skill's element.
@export var uses_energy: bool = false
@export var energy_max: float = 100.0
## APPLY_SWEEP_BUFF (Maid's Sweep): multipliers read at the hitbox-config
## read-site only, never applied to raw reaction Charge (§7.2).
@export var sweep_damage_mult: float = 1.0
@export var sweep_reach_mult: float = 1.0
@export var sweep_hitbox_mult: float = 1.0
@export var damage: float = 0.0
@export var radius: float = 0.0
@export var control_duration: float = 0.0
@export var slow_multiplier: float = 1.0
@export var slow_duration: float = 0.0
@export var projectile_count: int = 1
@export var spread_deg: float = 0.0
@export var projectile_speed: float = 220.0
@export var projectile_lifetime: float = 0.5
@export var pierce: bool = false
@export var shred_amount: float = 0.0
@export var armor_bonus: float = 0.0
@export var buff_duration: float = 0.0
@export var dash_distance: float = 0.0
@export var dash_iframes: float = 0.0
@export var clear_slow: bool = false

## Passive effect fields (plan-skills §3)
@export var passive_armor_bonus: float = 0.0
@export var passive_shred_amount: float = 0.0
@export var passive_shred_floor_ratio: float = 0.5

## Flame Dash ram fields (plan-skills §4)
@export var dash_damage: float = 0.0
@export var dash_knockback: float = 0.0
@export var dash_stops_on_hit: bool = false

## APPLY_SINGLE_TARGET / REMOVE_ENEMY only. No aim/targeting system
## exists anywhere else in this project (Hitbox is melee-proximity,
## Projectile fires in a fixed spread) — see Player._find_skill_target().
@export var cast_range: float = 110.0

## APPLY_AREA only.
@export var zone_radius: float = 60.0
@export var zone_lifetime: float = 9.0
@export var zone_tags_overgrowth_link: bool = false
@export var zone_shred_amount: float = 0.0
@export var zone_shred_floor_ratio: float = 0.5
