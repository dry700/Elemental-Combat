class_name RustShellTestOwner
extends Node2D

var max_health: float = 100.0
var health: float = 1000.0
var elemental: ElementalCombatant
var hurtbox: Hurtbox


func _ready() -> void:
	elemental = ElementalCombatant.new()
	elemental.show_debug_readout = false
	add_child(elemental)
	elemental.bonus_damage_dealt.connect(_on_bonus_damage_dealt)

	hurtbox = Hurtbox.new()
	add_child(hurtbox)
	hurtbox.owner = self
	hurtbox.hit_received.connect(_on_hurtbox_hit)


func _on_hurtbox_hit(hit_data: HitData) -> void:
	health -= elemental.mitigate_damage(hit_data.damage)
	elemental.handle_hit(hit_data)


func _on_bonus_damage_dealt(amount: float) -> void:
	health -= elemental.mitigate_damage(amount)
