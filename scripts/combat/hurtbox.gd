class_name Hurtbox
extends Area2D
## Receives hits from a Hitbox and forwards them via signal. Decoupled from
## its owner's exact script — whoever owns this (Player, TestDummy, a
## future enemy) connects to `hit_received` in their own _ready().

signal hit_received(hit_data: HitData)

@export var invulnerable: bool = false


func take_hit(hit_data: HitData) -> void:
	if invulnerable:
		return
	var target := owner if owner != null else get_parent()
	var elemental: ElementalCombatant
	var shell_was_active := false
	if target != null and "elemental" in target:
		elemental = target.get("elemental") as ElementalCombatant
		shell_was_active = elemental != null and elemental.rust_shell.active
	hit_received.emit(hit_data)
	if shell_was_active and is_instance_valid(elemental):
		elemental.damage_rust_shell(hit_data.damage, hit_data.source)
