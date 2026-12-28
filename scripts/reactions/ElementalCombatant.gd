class_name ElementalCombatant
extends Node2D
const WildfireOverloadBurstScript = preload("res://scripts/reactions/wildfire_overload_burst.gd")
const ShieldEllipseVFXScript = preload("res://scripts/reactions/shield_ellipse_vfx.gd")
const ArmorBuffVFXScript = preload("res://scripts/reactions/armor_buff_vfx.gd")
const RustShellEffectScript = preload("res://scripts/reactions/rust_shell_effect.gd")
const RustShellVisualScript = preload("res://scripts/reactions/rust_shell_visual.gd")
## Composed component — NOT a base class. Player is a CharacterBody2D and
## TestDummy is a StaticBody2D (PatrolDummy is CharacterBody2D too, but
## the split already rules out a single shared ancestor), so inheritance
## doesn't reach across all three. This holds everything about an
## entity's elemental reaction state instead: status, DoT/Slow/Disable,
## armor, the A.1 element-pattern indicator, and the A.7 Overgrowth/
## Wildfire Link tag. All ten reactions' unique effects live in
## handle_hit() — previously duplicated nearly verbatim across Player,
## TestDummy, and PatrolDummy; this is the single copy.
##
## Usage: create with .new(), optionally set indicator_offset and armor,
## add_child() it onto the owner, then each physics frame call tick(delta)
## and apply the returned DoT damage to the owner's own health/display,
## and call handle_hit(hit_data) from the owner's hurtbox callback.
##
## Deliberately NOT responsible for: raw hit damage, health, or how it's
## displayed — those differ too much between Player (a health float) and
## the dummies (a damage-taken counter + label + flash) to unify without
## a bigger health-system refactor nobody's asked for. bonus_damage_dealt
## exists specifically to hand Wildfire's chain damage back up to
## whichever health system the owner actually uses.

## Wildfire's chain (A.7 Link) landed on this combatant — owner applies
## the amount to its own health/display however it normally does.
signal bonus_damage_dealt(amount: float)

## Fires the instant DisableEffect actually ends — natural decay, or
## Break-Free reducing it all the way past zero (only possible if a
## reaction's floor is 0; every currently-wired one has floor > 0, so in
## practice this only fires from natural decay right now). Deliberately
## NOT fired just for reaching the floor — reaching the floor means
## Break-Free is done helping, not that the lock is over (A.3's "never
## erase it entirely"). Re-exposes DisableEffect's own `expired` signal
## so the owner reacts the instant it fires rather than depending on
## polling elemental.is_disabled() at the right point in _physics_process.
signal disabled_expired

## Emitted when a hit results in an actual reaction (not NO_REACTION).
signal reaction_triggered(outcome: Reactions.Outcome, reaction_pair: Array[StringName])

## Emitted when a hit triggers KHAC_VU (Reversed).
signal reversed_hit_taken

## Sever shreds this. How armor mitigates incoming damage isn't specified
## anywhere in Appendix A (which only covers the elemental system, not a
## general stat/defense model) — it exists purely so Sever has something
## real to shred, same reasoning as current_health existing purely so
## DotEffect had something real to damage.
@export var armor: float = 10.0
var base_armor: float = 10.0

## Local offset for the A.1 element-pattern indicator above this entity.
## Set this right after ElementalCombatant.new(), before add_child() —
## it's read once in _ready().
@export var indicator_offset: Vector2 = Vector2(0, -15)

## DEBUG ONLY — shows remaining duration of each active timed effect
## (Disable/Slow/DoT) above the entity, stacked above the element
## indicator. Purely a debugging aid: doesn't affect any actual game
## logic, and costs nothing when an entity has no effects active (label
## just stays hidden). Flip off once this stops being actively useful —
## nothing else in the class depends on it existing.
@export var show_debug_readout: bool = true

## A.6: elemental spirits carry one element as an innate, self-sustaining
## trait, not just a one-off status pickup. Whenever their status is
## empty (natural decay, OR a player successfully Khắc'd it away), this
## re-tags them after a short delay rather than leaving them permanently
## blank. That delay IS the "vulnerable window" A.6 implies by calling
## Khắc "a natural tutorial for one reaction" — a real, visible beat
## where the reaction just worked, before the creature re-arms itself.
@export var innate_element: StringName = Elements.NONE
@export var innate_charge: int = 1
const INNATE_RECHARGE_DELAY: float = 1.5
var _innate_recharge_timer: float = 0.0

## A.7 Link footprint: not physical geometry, just a group membership
## used as a status tag. Overgrowth adds a combatant to this group;
## Wildfire radius-queries it to chain outward and clear the tag. Fixed
## now that every combatant is the same class — no more owner-side
## duplication of this constant.
const OVERGROWTH_GROUP: StringName = &"overgrowth_linked"
const WILDFIRE_CHAIN_RADIUS: float = 110.0

## Every ElementalCombatant joins this in _ready(), tagged or not — lets
## an AoE effect (currently just Overgrowth) radius-query "every nearby
## combatant" generically. Distinct from OVERGROWTH_GROUP, which only
## holds combatants ALREADY tagged — Overgrowth needs to reach ones that
## aren't tagged yet in order to tag them in the first place.
const ALL_COMBATANTS_GROUP: StringName = &"elemental_combatants"

## AoE range for Overgrowth's root/DoT/tag spread. A.2's own wording is
## "roots ENEMIES in place" (plural) and "tags ROOTED ENEMIES for chain
## propagation" (also plural) — this was previously single-target only,
## which undersold exactly what makes Wildfire's chain worth building at
## all. No radius is given in the proposal; this is a reasonable pick,
## deliberately smaller than WILDFIRE_CHAIN_RADIUS above (Overgrowth
## roots what's immediately around the hit; Wildfire's payoff reaches
## further out through the tagged group afterward).
const OVERGROWTH_RADIUS: float = 75.0

var status := ElementalStatus.new()
var dot_effect := DotEffect.new()
var slow_effect := SlowEffect.new()
var disable_effect := DisableEffect.new()
var armor_buff := ArmorBuffEffect.new()
var cc_resistance = preload("res://scripts/reactions/cc_resistance.gd").new()
## §4.8.7 — Wildfire Overload tracker. Only does anything when the player
## has purchased favor-Hỏa for the Mộc+Hỏa (Wildfire) pair.
var wildfire_overload := preload("res://scripts/reactions/wildfire_overload.gd").new()
var shield := ShieldEffect.new()
var sweep_buff := SweepBuffEffect.new()
var rust_shell: RustShellEffect = RustShellEffectScript.new()

var _element_indicator: ElementIndicator
var _dot_indicator: DotIndicator
var _debug_label: Label
var _shield_explosion_enabled: bool = false
var _shield_explosion_damage: float = 0.0
var _shield_explosion_radius: float = 0.0
var _shield_explosion_stagger: float = 0.0
var _shield_explosion_bystander: ElementalCombatant
var _shield_explosion_attacker: Node
var _shield_ellipse_vfx: Node2D
var _armor_buff_vfx: Node2D
var _rust_shell_visual: RustShellVisual


func _ready() -> void:
	base_armor = armor
	add_to_group(ALL_COMBATANTS_GROUP)
	_element_indicator = ElementIndicator.new()
	_element_indicator.position = indicator_offset
	add_child(_element_indicator)
	status.status_applied.connect(func(element: StringName, charge: int) -> void: _element_indicator.set_status(element, charge))
	status.status_cleared.connect(func(_element: StringName) -> void: _element_indicator.set_status(Elements.NONE, 0))
	status.charge_changed.connect(func(charge: int) -> void: _element_indicator.set_status(status.element, charge))
	disable_effect.expired.connect(func() -> void: disabled_expired.emit())
	reversed_hit_taken.connect(func(): _spawn_text_popup("Reversed!", Color(1.0, 0.8, 0.2)))
	# §4.8.7 — when Overload reaches level 3 it fires this signal.
	wildfire_overload.exploded.connect(_on_wildfire_overload_exploded)
	wildfire_overload.changed.connect(_on_wildfire_overload_changed)
	reaction_triggered.connect(_on_reaction_triggered)
	shield.broken.connect(_on_shield_broken)
	shield.expired.connect(_on_shield_expired)
	bonus_damage_dealt.connect(_on_bonus_damage_dealt_to_rust_shell)
	rust_shell.changed.connect(_update_rust_shell_visual)
	rust_shell.broken.connect(_on_rust_shell_broken)
	rust_shell.expired.connect(_on_rust_shell_expired)
	_shield_ellipse_vfx = ShieldEllipseVFXScript.new()
	_shield_ellipse_vfx.name = "ShieldEllipseVFX"
	add_child(_shield_ellipse_vfx)
	shield.changed.connect(_shield_ellipse_vfx.set_active)
	_armor_buff_vfx = ArmorBuffVFXScript.new()
	_armor_buff_vfx.name = "ArmorBuffVFX"
	add_child(_armor_buff_vfx)
	armor_buff.changed.connect(_armor_buff_vfx.set_active)

	_dot_indicator = DotIndicator.new()
	_dot_indicator.position = indicator_offset + Vector2(10, -6)
	add_child(_dot_indicator)
	dot_effect.applied.connect(func(source: StringName) -> void: _dot_indicator.set_source_element(source))
	dot_effect.expired.connect(func() -> void: _dot_indicator.set_source_element(Elements.NONE))

	if show_debug_readout:
		_debug_label = Label.new()
		_debug_label.custom_minimum_size = Vector2(50, 0)
		_debug_label.position = indicator_offset + Vector2(-25, -15)
		_debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_debug_label.add_theme_font_size_override("font_size", 6)
		_debug_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.4))
		_debug_label.add_theme_color_override("font_outline_color", Color.BLACK)
		_debug_label.add_theme_constant_override("outline_size", 3)
		_debug_label.visible = false
		add_child(_debug_label)


func _spawn_text_popup(text: String, color: Color) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 12)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	
	# Small random jitter so multiple popups don't perfectly overlap
	var offset_x = randf_range(-8, 8)
	var offset_y = randf_range(-12, -4)
	lbl.position = indicator_offset + Vector2(offset_x, offset_y)
	add_child(lbl)
	
	var tween := create_tween()
	tween.tween_property(lbl, "position:y", lbl.position.y - 15.0, 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.parallel().tween_property(lbl, "modulate:a", 0.0, 1.0).set_ease(Tween.EASE_IN).set_delay(0.5)
	tween.tween_callback(lbl.queue_free)


func _on_reaction_triggered(outcome: Reactions.Outcome, pair: Array[StringName]) -> void:
	var reaction_name: String = Reactions.get_reaction_name(outcome, pair)
	if reaction_name.is_empty():
		return

	var color := Color(0.8, 0.8, 0.8)
	if outcome in [Reactions.Outcome.SINH_TIER_1, Reactions.Outcome.SINH_TIER_2]:
		color = ElementIndicator.ELEMENT_COLOR.get(Elements.sinh_generated_element(pair), color)
	elif outcome in [Reactions.Outcome.KHAC_FULL_CLEAR, Reactions.Outcome.KHAC_THUA, Reactions.Outcome.KHAC_PARTIAL, Reactions.Outcome.KHAC_VU]:
		color = ElementIndicator.ELEMENT_COLOR.get(pair[0], color)

	var rank: int = UpgradeManager.reaction_rank(pair)
	if rank == 1:
		reaction_name += " I"
	elif rank >= 2:
		reaction_name += " II"
	_spawn_text_popup(reaction_name, color)
	if rank > 0:
		_spawn_reaction_glow(color, rank)


func _spawn_reaction_glow(color: Color, rank: int) -> void:
	var ring := Line2D.new()
	ring.width = 2.5 if rank == 1 else 4.0
	ring.default_color = color
	ring.closed = true
	ring.z_index = 5
	var points := PackedVector2Array()
	for index in 32:
		var angle := TAU * float(index) / 32.0
		points.append(Vector2(cos(angle), sin(angle)) * 24.0)
	ring.points = points
	ring.scale = Vector2(0.7, 0.7)
	ring.modulate.a = 0.9 if rank == 1 else 1.0
	add_child(ring)

	var duration := 0.38 if rank == 1 else 0.52
	var expansion := Vector2(1.6, 1.6) if rank == 1 else Vector2(1.9, 1.9)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", expansion, duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(ring, "modulate:a", 0.0, duration)
	tween.chain().tween_callback(ring.queue_free)

## Call once per physics frame from the owner. Ticks status/slow/disable
## and returns any DoT damage due this frame.
func tick(delta: float) -> float:
	status.tick(delta)
	slow_effect.tick(delta)
	disable_effect.tick(delta)
	rust_shell.tick(delta)
	armor_buff.tick(delta)
	cc_resistance.tick(delta)
	wildfire_overload.tick(delta)
	shield.tick(delta)
	sweep_buff.tick(delta)
	_tick_icd(delta)
	_tick_remnant_cooldowns(delta)
	var dot_damage := dot_effect.tick(delta)
	if show_debug_readout:
		_update_debug_readout()
	if innate_element != Elements.NONE:
		if status.has_status():
			_innate_recharge_timer = INNATE_RECHARGE_DELAY
		else:
			_innate_recharge_timer -= delta
			if _innate_recharge_timer <= 0.0:
				status.apply(innate_element, innate_charge)
	return dot_damage


## DEBUG ONLY — one line per active timed effect, hidden entirely when
## nothing is active. Reads the getters added to each effect component
## specifically to support this (DisableEffect already had one for
## Break-Free's own debug print; Slow/DoT didn't need one until now).
func _update_debug_readout() -> void:
	var lines: Array[String] = []
	if disable_effect.is_active():
		lines.append("Disable: %.1fs" % disable_effect.get_remaining_duration())
	if slow_effect.active:
		lines.append("Slow: %.1fs" % slow_effect.get_remaining_duration())
	if dot_effect.active:
		lines.append("DoT: %.1fs" % dot_effect.get_remaining_duration())
	if rust_shell.active:
		lines.append("Rust: %.1fs %.0f HP" % [
			rust_shell.get_remaining_duration(),
			rust_shell.shell_health
		])
	_debug_label.text = "\n".join(lines)
	_debug_label.visible = not lines.is_empty()


func is_disabled() -> bool:
	return disable_effect.is_active() or rust_shell.active


## Shared one-hit shield gate for player and enemy hurtbox callbacks. An
## absorbed hit must stop before damage, knockback, or reaction handling.
func try_absorb_hit(attacker: Node = null) -> bool:
	return shield.absorb_hit(attacker)


func is_slowed() -> bool:
	return slow_effect.active


func get_speed_multiplier() -> float:
	return slow_effect.get_speed_multiplier()


func mitigate_damage(raw_damage: float, passive_armor_bonus: float = 0.0) -> float:
	var effective_armor := armor + armor_buff.get_bonus_armor() + rust_shell.get_bonus_armor() + passive_armor_bonus
	return raw_damage * (100.0 / (100.0 + effective_armor))


func apply_rust_shell(source: Node, owner_max_health: float, control_multiplier: float) -> bool:
	if get_parent() is Player:
		return false
	var duration_multiplier := control_multiplier
	if _is_player_source(source):
		duration_multiplier *= _player_control_multiplier(source)
	var duration := RustShellEffectScript.calculate_duration(owner_max_health, duration_multiplier)
	if duration <= 0.0:
		return false
	return rust_shell.apply(owner_max_health, duration, source, get_parent())


func damage_rust_shell(amount: float, source: Node = null) -> void:
	rust_shell.damage(amount, source)


func _on_bonus_damage_dealt_to_rust_shell(amount: float) -> void:
	if rust_shell.active:
		call_deferred("_damage_rust_shell_from_bonus", amount)


func _damage_rust_shell_from_bonus(amount: float) -> void:
	damage_rust_shell(amount)


func _update_rust_shell_visual() -> void:
	if not rust_shell.active or not is_instance_valid(get_parent()):
		return
	if _rust_shell_visual == null or not is_instance_valid(_rust_shell_visual):
		_rust_shell_visual = RustShellVisualScript.new()
		_rust_shell_visual.name = "RustShellVisual"
		_rust_shell_visual.position = Vector2(0.0, -1.0)
		get_parent().add_child(_rust_shell_visual)
	_rust_shell_visual.set_health_ratio(rust_shell.get_health_ratio())
	_rust_shell_visual.set_duration_ratio(rust_shell.get_duration_ratio())


func _on_rust_shell_broken(burst_damage: float, _source: Node) -> void:
	_release_rust_shell_visual(true)
	if burst_damage > 0.0:
		bonus_damage_dealt.emit(burst_damage)
	if not disable_effect.is_active():
		disabled_expired.emit()


func _on_rust_shell_expired() -> void:
	_release_rust_shell_visual(false)
	if not disable_effect.is_active():
		disabled_expired.emit()


func _release_rust_shell_visual(broken: bool) -> void:
	if _rust_shell_visual != null and is_instance_valid(_rust_shell_visual):
		_rust_shell_visual.release(broken)
	_rust_shell_visual = null


func shred_armor_to_floor(amount: float, floor_ratio: float) -> void:
	var armor_floor := maxf(base_armor, 0.0) * clampf(floor_ratio, 0.0, 1.0)
	var applied_shred := minf(maxf(amount, 0.0), maxf(armor - armor_floor, 0.0))
	armor = maxf(armor - applied_shred, 0.0)


## For an owner's starting/default status (e.g. TestDummy's Kim start).
func apply_starting_status(element: StringName, charge: int) -> void:
	if element != Elements.NONE:
		status.apply(element, charge)


## The "universal graze/stagger" that both KHAC_PARTIAL and KHAC_VU use
## (A.3) — deliberately generic and reaction-agnostic. A.3 is explicit
## that Vũ is "no new effect to design, only a redirected target," so
## this is the ONE graze implementation both outcomes call into, not two
## separate ones. Floor equals duration: there's no Thừa-style second
## tier a graze could ever be extended from, so Break-Free has nothing
## to claw back here — consistent with how a non-Thừa stagger elsewhere
## in this file already sits at its own floor.
const GRAZE_DURATION: float = 0.25


func apply_graze(attacker: Node = null) -> void:
	apply_control(GRAZE_DURATION, GRAZE_DURATION, attacker)


func apply_control(duration: float, floor_duration: float = 0.0, attacker: Node = null) -> void:
	var multiplier := cc_resistance.consume_and_get_multiplier()
	if multiplier <= 0.0:
		return
	var resisted_duration := duration * multiplier
	var resisted_floor := minf(floor_duration, resisted_duration)
	var playstyle_multiplier := _player_control_multiplier(attacker)
	disable_effect.apply(resisted_duration * playstyle_multiplier, resisted_floor * playstyle_multiplier)


func apply_control_slow(speed_multiplier: float, duration: float, attacker: Node = null) -> float:
	var multiplier := cc_resistance.consume_and_get_multiplier()
	if multiplier <= 0.0:
		return 0.0
	slow_effect.apply(speed_multiplier, duration * multiplier * _player_control_multiplier(attacker))
	return multiplier


func _is_player_source(attacker: Node) -> bool:
	return is_instance_valid(attacker) and attacker is Player


func _player_control_multiplier(attacker: Node) -> float:
	if _is_player_source(attacker):
		return UpgradeManager.control_duration_multiplier()
	return 1.0


func _player_dot_duration(attacker: Node, duration: float) -> float:
	if _is_player_source(attacker):
		return duration * UpgradeManager.dot_duration_multiplier()
	return duration


func _player_dot_damage(attacker: Node, damage_per_tick: float) -> float:
	if _is_player_source(attacker):
		return damage_per_tick * UpgradeManager.dot_tick_damage_multiplier()
	return damage_per_tick


func _apply_dot(damage_per_tick: float, tick_interval: float, duration: float,
		source_element: StringName, attacker: Node, spread_burn: bool = true) -> void:
	var scaled_damage := _player_dot_damage(attacker, damage_per_tick)
	var scaled_duration := _player_dot_duration(attacker, duration)
	dot_effect.apply(scaled_damage, tick_interval, scaled_duration, source_element)
	if not spread_burn or source_element != Elements.HOA or not _is_player_source(attacker):
		return
	if not UpgradeManager.slow_burn_spread_enabled():
		return
	var owner_node := get_parent()
	if owner_node == null or not owner_node.is_in_group("enemies"):
		return
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == self:
			continue
		var other_owner := other.get_parent()
		if other_owner == null or not other_owner.is_in_group("enemies"):
			continue
		if global_position.distance_to(other.global_position) <= UpgradeManager.slow_burn_spread_radius():
			other.dot_effect.apply(scaled_damage * 0.5, tick_interval, scaled_duration, source_element)


## Resolves an attacker Node to its ElementalCombatant for splash-exclusion
## purposes only. Returns null — meaning "nothing to exclude" — both when
## there's no attacker at all, AND when the attacker IS this very
## combatant (a genuine self-inflicted application, e.g. a future
## self-cast skill routed through this same handle_hit() pipeline, should
## still react against its own caster normally, never be treated as a
## bystander to exclude). Only an attacker that is some OTHER combatant,
## incidentally caught in splash from a hit that landed on someone else,
## gets excluded. Used by both Overgrowth's AoE and Wildfire's chain.
func _bystander_attacker(attacker: Node) -> ElementalCombatant:
	if attacker == null:
		return null
	var attacker_elemental := attacker.get("elemental") as ElementalCombatant
	if attacker_elemental == self:
		return null
	return attacker_elemental


## Internal Cooldown on Element Application (ICD, A.3). Keyed on
## (attacker, element) only — "target" is implicit, since this table
## lives on the target's own ElementalCombatant, so per-target tracking
## (A.3: "per-target, not global") falls out for free: each target only
## ever sees hits landing on itself, independent of every other target.
## A different element from the same attacker is a different key
## entirely and is never blocked by this — that's what keeps legitimate
## Sinh combos (two different elements landing close together) working;
## keying on attacker+target alone would block the combo the whole
## system is built around, not just the spam it's meant to stop.
##
## Duration sits between a Light weapon's attack cycle (the dagger:
## 0.25s) and a Heavy weapon's (greatsword/hammer: 0.45s+): long enough
## that a fast Light weapon spamming the SAME element WILL clip its own
## cooldown swing-to-swing — matching A.3's "light weapons trade potency
## for hit frequency, not reaction frequency" — but short enough that a
## Heavy weapon's naturally slower rhythm is never gated by this at all.
const ICD_DURATION: float = 0.4

var _icd_windows: Dictionary = {}  ## "<attacker instance id>:<element>" -> remaining seconds


func _tick_icd(delta: float) -> void:
	var expired: Array = []
	for key in _icd_windows:
		_icd_windows[key] -= delta
		if _icd_windows[key] <= 0.0:
			expired.append(key)
	for key in expired:
		_icd_windows.erase(key)


## §4.8.8 — Per-attacker cooldown for WildfireRemnant drops. Keyed by
## attacker instance id. Distinct from _icd_windows (which is per
## attacker+element and gates status application) — this gates world-
## object spawning, not status, so it lives separately. 1.0s cooldown.
const REMNANT_DROP_COOLDOWN: float = 1.0
var _remnant_drop_cooldowns: Dictionary = {}  ## attacker instance id -> remaining seconds


func _tick_remnant_cooldowns(delta: float) -> void:
	var expired: Array = []
	for key in _remnant_drop_cooldowns:
		_remnant_drop_cooldowns[key] -= delta
		if _remnant_drop_cooldowns[key] <= 0.0:
			expired.append(key)
	for key in expired:
		_remnant_drop_cooldowns.erase(key)


func _remnant_drop_on_cooldown(attacker: Node) -> bool:
	if attacker == null:
		return false
	return _remnant_drop_cooldowns.has(attacker.get_instance_id())


func _remnant_drop_start_cooldown(attacker: Node) -> void:
	if attacker == null:
		return
	_remnant_drop_cooldowns[attacker.get_instance_id()] = REMNANT_DROP_COOLDOWN


func _icd_key(attacker: Node, element: StringName) -> String:
	return "%d:%s" % [attacker.get_instance_id(), element]


## Runs the full reaction resolution for an incoming hit. Call from the
## owner's hurtbox-hit callback, after the owner has already applied raw
## hit_data.damage and knockback itself (this method is elemental-only —
## ICD below gates everything in here, never the damage the owner already
## dealt before calling this).
func handle_hit(hit_data: HitData, bypass_icd: bool = false) -> void:
	if hit_data.element == Elements.NONE:
		return

	if not bypass_icd and hit_data.source != null:
		var icd_key := _icd_key(hit_data.source, hit_data.element)
		if _icd_windows.has(icd_key):
			print("ICD: ", hit_data.element, " from ", hit_data.source.name, " blocked — still on cooldown")
			return
		_icd_windows[icd_key] = ICD_DURATION

	var result := Reactions.resolve(hit_data.element, hit_data.charge, status)

	# §4.8.3 — Khắc graze erasure: if the player has specialized into this
	# reaction pair at Rank 1, KHAC_PARTIAL is rewritten to KHAC_FULL_CLEAR
	# before dispatch. Reactions.resolve() still returns PARTIAL honestly;
	# only the caller's dispatch is upgraded. Never touches KHAC_VU.
	if result.outcome == Reactions.Outcome.KHAC_PARTIAL \
			and UpgradeManager.khac_graze_erased(result.reaction_pair):
		result.outcome = Reactions.Outcome.KHAC_FULL_CLEAR

	if result.outcome != Reactions.Outcome.NO_REACTION:
		reaction_triggered.emit(result.outcome, result.reaction_pair)
		# §7.1 — duck-typed energy-fill hook: the attacker (hit_data.source)
		# gets told a reaction it caused just resolved, so an energy-gated
		# skill whose element is in the pair can fill its meter. Only the
		# attacker's own method is called, so enemy-caused reactions never
		# reach the Player's meter (enemies have no such method). The Vũ
		# exclusion is the Player's responsibility (it knows the tier).
		if hit_data.source != null and hit_data.source.has_method("on_reaction_caused"):
			hit_data.source.on_reaction_caused(result.outcome, result.reaction_pair)

	match result.outcome:
		Reactions.Outcome.NO_REACTION:
			status.apply(hit_data.element, hit_data.charge)
			# §4.8.7 — if this is a Hỏa hit on a Hỏa-carrying target and
			# Overload is active (favor-Hỏa purchased for Wildfire), increment
			# the level. The check uses status.element BEFORE apply() here,
			# but status.apply() refreshes same-element, so we check after:
			# if the target was already Hỏa, this was same-element — NO_REACTION
			# is the correct outcome. Increment only when overload is active.
			if hit_data.element == Elements.HOA and status.element == Elements.HOA \
					and wildfire_overload.active:
				wildfire_overload.increment(hit_data.source)
			# §4.8.8 — Mộc hit on a Hỏa-carrying target drops a WildfireRemnant
			# when the player has purchased favor-Mộc for the Wildfire pair.
			# Gated by per-attacker 1.0s cooldown (not the ICD — that gates
			# status application; this gates world-object spawning separately).
			if hit_data.element == Elements.MOC and status.element == Elements.HOA \
					and not _remnant_drop_on_cooldown(hit_data.source):
				var wildfire_pair: Array[StringName] = [Elements.MOC, Elements.HOA]
				var wf_favored := UpgradeManager.sinh_favored_element(wildfire_pair)
				# generated element for Wildfire is HOA; favor-Moc = the other element
				var wf_generated := Elements.sinh_generated_element(wildfire_pair)
				if wf_favored != &"" and wf_favored != wf_generated:
					_remnant_drop_start_cooldown(hit_data.source)
					var WildfireRemnantScript := load("res://scripts/reactions/wildfire_remnant.gd")
					if WildfireRemnantScript:
						WildfireRemnantScript.spawn(RunManager.get_room_effect_parent(get_parent()), self)
		Reactions.Outcome.SINH_TIER_1, Reactions.Outcome.SINH_TIER_2:
			print("Sinh: ", result.reaction_pair, " -> ", Reactions.Outcome.keys()[result.outcome])
			# §4.8.3 — force Tier 2 if the player has Rank 1 for this pair.
			var sinh_tier2 := result.outcome == Reactions.Outcome.SINH_TIER_2 \
					or UpgradeManager.sinh_tier2_forced(result.reaction_pair)
			var favored := UpgradeManager.sinh_favored_element(result.reaction_pair)
			# Every branch below applies the GENERATED element — fixed by
			# the Ngũ Hành cycle direction (e.g. Thủy sinh Mộc always
			# leaves Mộc behind) — rather than hit_data.element, whichever
			# element happened to be incoming. A Kim weapon triggering
			# Condensation against a Thủy-carrying target should leave
			# Thủy behind, not Kim, since Thủy is literally what that
			# generation produces; is_sinh_pair matches the pair in
			# either direction, but the generation itself is one-way.
			var generated := Elements.sinh_generated_element(result.reaction_pair)
			if Elements.pair_is(result.reaction_pair, Elements.KIM, Elements.THUY):
				# Condensation: slows the target, and the Water status this
				# hit just applied sticks around longer than the default
				# 5s decay (A.2). Tier 2 scales both numbers, same effect
				# only — Sinh only ever has two tiers, no Thừa/Vũ equivalent.
				status.apply(generated, hit_data.charge, ElementalStatus.DECAY_SECONDS * (1.6 if sinh_tier2 else 1.3))
				var control_multiplier := apply_control_slow(
					0.5 if sinh_tier2 else 0.7,
					3.5 if sinh_tier2 else 2.5,
					hit_data.source
				)
				# §4.8 Rank 2 — Tidal Wave (favor generated/Thủy): AoE burst at
				# the reaction point: 10 damage + Condensation's Tier 2 slow to
				# every combatant within 65px, bystander-excluded (§4.4).
				if favored == generated:
					_apply_condensation_tidal_wave(hit_data.source)
				elif favored == Elements.KIM and _is_player_source(hit_data.source):
					_apply_condensation_rust_shell(hit_data.source, control_multiplier)
			elif Elements.pair_is(result.reaction_pair, Elements.THUY, Elements.MOC):
				# Overgrowth: roots ENEMIES (plural, A.2's own wording) in
				# place around wherever this triggered, with a DoT for as
				# long as each stays rooted, and tags each one for
				# Wildfire to chain into later (A.7 Link) — an AoE spread,
				# not just the single directly-hit target. Every affected
				# combatant, including the direct target, now also picks
				# up the generated Mộc status itself — the whole area
				# should read as "now carrying Wood," not just "rooted."
				# The attacker is excluded from the AoE as a bystander —
				# UNLESS the attacker is this very combatant (a genuine
				# self-inflicted case), which is never excluded.
				var base_root := 1.6
				var root_duration := 2.5 if sinh_tier2 else base_root
				var root_dot_dps := 2.5 if sinh_tier2 else 1.5
				var rooted := _apply_overgrowth_aoe(root_duration, base_root, root_dot_dps, generated, hit_data.charge, hit_data.source)
				# §4.8 Rank 2 — The Vine (both branches) — §4.8.6.
				if favored != &"":
					var VineScript := load("res://scripts/reactions/vine.gd")
					if VineScript:
						# explode_branch = true when the player favored the
						# generated element (Mộc); false = favor-Thủy (water path).
						VineScript.spawn(RunManager.get_room_effect_parent(get_parent()), self, rooted, favored == generated)
			elif Elements.pair_is(result.reaction_pair, Elements.MOC, Elements.HOA):
				# Wildfire: applies its own (generated Hỏa) status, plus a
				# DoT — A.2's table text only says "bonus damage" without
				# specifying a DoT, but this is a Hỏa reaction and every
				# other Hỏa effect here (Molten, Overgrowth's rooted DoT)
				# burns over time rather than hitting once. Then chains
				# outward to any Overgrowth-linked (Mộc-carrying)
				# combatants within radius (A.7 Link) — each one
				# effectively catches fire the same way the direct target
				# did, not just takes a lump of damage. Attacker excluded
				# from the chain as a bystander, same caveat as Overgrowth.
				status.apply(generated, hit_data.charge)
				# §4.8.7 — a fresh Wildfire trigger always resets Overload
				# to 0 (§1 refresh-only: new base application wins over
				# accumulated auxiliary state).
				wildfire_overload.reset()
				# DoT base magnitude; scaled by Overload level if favor-Hỏa.
				var wf_base_dps := 3.5 if sinh_tier2 else 2.5
				var wf_duration := 4.5 if sinh_tier2 else 3.5
				if favored == generated:
					wildfire_overload.start(wf_base_dps, wf_duration, hit_data.source)
				else:
					_apply_dot(wf_base_dps, 1.0, wf_duration, Elements.HOA, hit_data.source)
				_propagate_wildfire(sinh_tier2, generated, hit_data.charge, hit_data.source)
				# §4.8 Rank 2 — Remnant→Spiked Ground (favor-Mộc) — §4.8.8.
				# No spawn on the Wildfire trigger itself — Remnants drop on
				# *subsequent* Mộc hits against this target while it carries
				# Hỏa status. That logic lives in the NO_REACTION path above.
			elif Elements.pair_is(result.reaction_pair, Elements.HOA, Elements.THO):
				# Cinder Bloom: "AoE burn; scorched terrain spreads Earth
				# status to enemies who stand on it" (A.2) — two distinct
				# parts. The AoE burn is an immediate DoT to everyone
				# currently nearby (bystander attacker excluded, same
				# caveat as Overgrowth/Wildfire). The scorched terrain is
				# a genuine A.7 Zone: it persists after this hit and can
				# still affect combatants that walk into it much later,
				# which a one-shot radius check can't represent.
				status.apply(generated, hit_data.charge)
				_apply_cinder_bloom_burn(sinh_tier2, hit_data.source)
				spawn_zone(generated)
				# §4.8.9 — Cinderstorm favors Hỏa; Boulder favors Thổ.
				if favored == Elements.HOA:
					_spawn_cinderstorm_motes(self, hit_data.source)
				elif favored == Elements.THO:
					var BoulderScript := load("res://scripts/reactions/boulder.gd")
					if BoulderScript:
						BoulderScript.spawn(RunManager.get_room_effect_parent(get_parent()), self, hit_data.source)
			elif Elements.pair_is(result.reaction_pair, Elements.THO, Elements.KIM):
				# Ore Surge: "Armor-shredding projectiles pierce multiple
				# enemies, spreading Metal status to each hit" (A.2) — a
				# genuine traveling, piercing hit, not a radius check;
				# "pierce multiple enemies" describes something that
				# flies and can hit several different targets along its
				# path, which is exactly what Projectile does and Hitbox
				# (one swing, one resolved hit) doesn't. A.7 separately
				# classifies Ore Surge's FOOTPRINT as Zone (Metal) too —
				# the scattered debris left behind, distinct from the
				# fragments themselves.
				status.apply(generated, hit_data.charge)
				# §4.8.10 — pass branch fields into fragments based on favored element.
				# generated = Kim; favor-Kim = Armor Sunder, favor-Tho = Caltrops.
				var ore_sunder := 6.0 if favored == generated else 0.0
				var ore_caltrops := favored != &"" and favored != generated
				_spawn_ore_surge_fragments(generated, hit_data.charge, hit_data.source,
						ore_sunder, ore_caltrops)
				spawn_zone(generated)
		Reactions.Outcome.KHAC_FULL_CLEAR, Reactions.Outcome.KHAC_THUA:
			print("Khắc: ", result.reaction_pair, " -> ", Reactions.Outcome.keys()[result.outcome])
			status.clear()
			# §4.8.3 — force overwhelm-tier if the player has Rank 2 for this pair.
			var thua := result.outcome == Reactions.Outcome.KHAC_THUA \
					or UpgradeManager.khac_overwhelm_forced(result.reaction_pair)
			if Elements.pair_is(result.reaction_pair, Elements.HOA, Elements.KIM):
				# Molten: removes metal armor (status.clear() above) + DoT.
				if thua:
					_apply_dot(5.0, 1.0, 6.0, Elements.HOA, hit_data.source)
				else:
					_apply_dot(3.0, 1.0, 4.0, Elements.HOA, hit_data.source)
			elif Elements.pair_is(result.reaction_pair, Elements.THO, Elements.THUY):
				# Silt: slows movement. Telegraph-obscure deferred (A.7 —
				# no telegraph system exists yet).
				apply_control_slow(0.4 if thua else 0.6, 5.0 if thua else 3.5, hit_data.source)
			elif Elements.pair_is(result.reaction_pair, Elements.MOC, Elements.THO):
				# Root Break: removes earth shield (status.clear() above),
				# then staggers — floor always the base duration, since
				# Break-Free (A.3) can only claw an overwhelmed lock back
				# to baseline, never past it. A.7: Burst footprint — an
				# instant radius pulse, not just the single directly-hit
				# target (previously single-target only; no longer
				# deferred now that rooms spawn multiple enemies).
				var base_stagger := 0.6
				var thua_stagger := 1.1
				_apply_root_break_burst(thua_stagger if thua else base_stagger, base_stagger, hit_data.source)
			elif Elements.pair_is(result.reaction_pair, Elements.KIM, Elements.MOC):
				# Sever: strips Wood status (status.clear() above), then
				# shreds armor. A.7: Burst footprint — same AoE upgrade
				# as Root Break above.
				var shred_amount := 6.0 if thua else 3.0
				_apply_sever_burst(shred_amount, hit_data.source)
			elif Elements.pair_is(result.reaction_pair, Elements.THUY, Elements.HOA):
				# Douse: removes burn (status.clear() above), then emits
				# a steam cloud (A.2). The stun is AoE now, not just the
				# direct target — same bystander-exclusion pattern as
				# every other AoE here — and its DisableEffect duration
				# (0.3s base) IS the "stuns for the first 0.3s it exists"
				# window; the cloud keeps existing, purely visually, for
				# the rest of its 5s lifetime after that. Thừa scales per
				# A.2's own table: "Larger cloud radius, longer stun."
				_spawn_steam_cloud(thua, hit_data.source)
		Reactions.Outcome.KHAC_PARTIAL:
			print("Khắc partial: ", result.reaction_pair)
			var new_charge := maxi(status.charge - hit_data.charge, 0)
			if new_charge <= 0:
				status.clear()
			else:
				status.set_charge(new_charge)
			apply_graze(hit_data.source)
		Reactions.Outcome.KHAC_VU:
			print("Vũ! Reversed — attacker takes the graze instead.")
			reversed_hit_taken.emit()
			# Target's status is deliberately untouched — no status.apply()
			# or .clear() here, per A.3 ("the target's status is
			# untouched, and the attacker instead takes the ... graze").
			# hit_data.source is the attacking Node (Player/TestDummy/
			# PatrolDummy) — reach its ElementalCombatant via duck-typed
			# get(), since those three share no common base class. Safe:
			# get() returns null (not an error) if the property doesn't
			# exist, and `as ElementalCombatant` on a mismatched type
			# also yields null rather than crashing.
			if hit_data.source != null:
				var attacker_elemental := hit_data.source.get("elemental") as ElementalCombatant
				if attacker_elemental != null:
					attacker_elemental.apply_graze(get_parent())


## §4.8.7 — Overload explosion handler. Fired by wildfire_overload.exploded
## when level reaches 3. Clears the Hỏa status entirely, then emits AoE
## bonus damage in a ~55px burst. Deliberately includes _source (the attacker
## who pushed it to 3) — §1's documented exception, not bystander-excluded.
func _on_wildfire_overload_exploded(_source: Node) -> void:
	var burst: Node2D = WildfireOverloadBurstScript.new()
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root != null:
		scene_root.add_child(burst)
		burst.global_position = global_position
	else:
		add_child(burst)
		burst.position = Vector2.ZERO

	status.clear()
	wildfire_overload.reset()
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null:
			continue
		if global_position.distance_to(other.global_position) <= wildfire_overload.EXPLODE_RADIUS:
			other.bonus_damage_dealt.emit(wildfire_overload.EXPLODE_DAMAGE)


func _on_wildfire_overload_changed() -> void:
	if wildfire_overload.active:
		_apply_dot(wildfire_overload.current_damage_per_tick(), 1.0,
				wildfire_overload.current_duration(), Elements.HOA,
				wildfire_overload.get_source())
	elif dot_effect.source_element == Elements.HOA:
		dot_effect.clear()


## Condensation Tidal Wave (§4.8 Rank 2, favor-Thủy): instant AoE burst at
## the reaction point — 10 damage + Condensation Tier 2 slow (×0.5 for 3.5s)
## to every combatant within 65px, bystander-excluded per §4.4.
## Reuses bonus_damage_dealt (no new signal needed, same as Wildfire chain).
const TIDAL_WAVE_RADIUS: float = 65.0
const TIDAL_WAVE_DAMAGE: float = 10.0

func _apply_condensation_tidal_wave(attacker: Node) -> void:
	var bystander := _bystander_attacker(attacker)
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= TIDAL_WAVE_RADIUS:
			other.bonus_damage_dealt.emit(TIDAL_WAVE_DAMAGE)
			other.apply_control_slow(0.5, 3.5, attacker)


func _apply_condensation_rust_shell(attacker: Node, control_multiplier: float) -> void:
	var owner_node := get_parent()
	if owner_node == null:
		push_error("ElementalCombatant._apply_condensation_rust_shell: target has no owner")
		return
	var owner_max_health := 0.0
	if "max_health" in owner_node:
		owner_max_health = float(owner_node.get("max_health"))
	var stats := owner_node.get("enemy_stats") as EnemyStats if "enemy_stats" in owner_node else null
	if stats == null and "boss_stats" in owner_node:
		stats = owner_node.get("boss_stats") as EnemyStats
	if owner_max_health <= 0.0 and stats != null:
		owner_max_health = stats.max_health
	if owner_max_health <= 0.0:
		push_error("ElementalCombatant._apply_condensation_rust_shell: target max health is unavailable")
		return
	apply_rust_shell(attacker, owner_max_health, control_multiplier)


## Overgrowth's AoE spread (A.2: "roots enemies in place" / "tags rooted
## enemies", both plural). Radius-queries every combatant in the scene
## (ALL_COMBATANTS_GROUP, not just already-tagged ones — that's the whole
## point, this is what DOES the tagging) and roots/DoTs/tags/applies the
## generated element to anything within range, including self: distance
## from self to self is 0, so the directly-hit combatant is naturally
## included without a separate special case. The attacker is excluded as
## a bystander — see _bystander_attacker for why a genuine self-inflicted
## case is never excluded even though it looks the same at first glance.
## Returns every combatant that was actually rooted — used by Vine (§4.8.6)
## to know whose root it is authorized to release early. Existing callers
## that don't need the Vine simply ignore the return value.
func _apply_overgrowth_aoe(root_duration: float, base_root: float, dot_dps: float, generated_element: StringName, charge: int, attacker: Node) -> Array[ElementalCombatant]:
	var bystander := _bystander_attacker(attacker)
	var rooted: Array[ElementalCombatant] = []
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= OVERGROWTH_RADIUS:
			other.apply_control(root_duration, base_root, attacker)
			other._apply_dot(dot_dps, 0.5, root_duration, Elements.MOC, attacker)
			other.add_to_group(OVERGROWTH_GROUP)
			other.status.apply(generated_element, charge)
			rooted.append(other)
	return rooted


## A.7 Link: radius-queries the Overgrowth tag group from wherever this
## combatant's Wildfire just triggered, chains bonus damage into anything
## nearby still carrying the tag. Every combatant is the same class now,
## so this is a typed call, not has_method() duck typing. Each chained
## target gets the instant burst (bonus_damage_dealt, A.2's "bonus
## damage"), a DoT (fire chaining through Overgrowth-linked enemies
## should keep burning them, not just tick once and move on), and now
## the generated Hỏa status itself — status.apply() naturally overwrites
## whatever Mộc status Overgrowth left, which is the correct outcome
## here: the target's Wood catches fire and becomes Fire, it doesn't go
## blank. Attacker excluded as a bystander, same caveat as Overgrowth's
## AoE (_bystander_attacker never excludes a genuine self-inflicted case).
func _propagate_wildfire(tier2: bool, generated_element: StringName, charge: int, attacker: Node) -> void:
	var bystander := _bystander_attacker(attacker)
	var bonus_damage := 12.0 if tier2 else 8.0
	for node in get_tree().get_nodes_in_group(OVERGROWTH_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == self or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= WILDFIRE_CHAIN_RADIUS:
			other.remove_from_group(OVERGROWTH_GROUP)
			other.status.apply(generated_element, charge)
			other.bonus_damage_dealt.emit(bonus_damage)
			other._apply_dot(3.5 if tier2 else 2.5, 1.0, 4.5 if tier2 else 3.5, Elements.HOA, attacker)


## Cinder Bloom's immediate half — an AoE burn to everyone currently
## nearby the hit, same bystander-exclusion pattern as Overgrowth's AoE
## and Wildfire's chain. The OTHER half, the lingering scorched terrain,
## is _spawn_zone() below — this only covers "AoE burn," not "scorched
## terrain spreads Earth status" (A.2).
const CINDER_BLOOM_BURN_RADIUS: float = 65.0

func _apply_cinder_bloom_burn(tier2: bool, attacker: Node) -> void:
	var bystander := _bystander_attacker(attacker)
	var burn_dps := 4.0 if tier2 else 2.5
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= CINDER_BLOOM_BURN_RADIUS:
			other._apply_dot(burn_dps, 1.0, 3.0, Elements.HOA, attacker)

## A.7 Burst: "an instant radius pulse with no duration or spawned
## object lifetime to manage" — Sever's armor shred and Root Break's
## stagger both use this footprint (A.7's own table). Deliberately
## smaller than Overgrowth/Cinder Bloom's own AoE radii — a "pulse"
## should read as tighter and more immediate than a lingering AoE, and
## Khắc reactions are meant to read as disruption, not a big area clear.
const BURST_RADIUS: float = 25.0


## Sever's Burst: shreds armor on everyone caught in the pulse, not just
## the single directly-hit target — the Wood-status STRIP itself stays
## single-target (only the reacting entity had that status to strip;
## status.clear() above already handled that), but the armor-shred half
## of the effect radiates outward, same bystander-exclusion pattern as
## every other AoE in this file. Distance-to-self is 0, so the direct
## target is naturally included without a separate special case.
func _apply_sever_burst(shred_amount: float, attacker: Node) -> void:
	var bystander := _bystander_attacker(attacker)
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= BURST_RADIUS:
			other.armor = maxf(other.armor - shred_amount, 0.0)


## Root Break's Burst — same shape as Sever's above, staggering instead
## of shredding. The earth-shield status REMOVAL stays single-target
## (status.clear() above); the stagger radiates.
func _apply_root_break_burst(stagger_duration: float, base_stagger: float, attacker: Node) -> void:
	var bystander := _bystander_attacker(attacker)
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == bystander:
			continue
		if global_position.distance_to(other.global_position) <= BURST_RADIUS:
			other.apply_control(stagger_duration, base_stagger, attacker)

## Spawns an A.7 Zone at this combatant's current position — the
## "scorched terrain" (Cinder Bloom) / scattered debris (Ore Surge's own
## footprint classification, separate from its projectile burst) both
## reactions leave behind. Per A.7's own definition: Charge fixed at 1
## (never scaled by the triggering hit), decaying after ~6-10s (8s used
## here, the middle of that range) — this reads the definition literally
## rather than reusing the triggering hit's own charge/duration numbers.
func spawn_zone(
	element: StringName,
	radius: float = -1.0,
	lifetime: float = -1.0,
	tags_overgrowth_link: bool = false,
	armor_shred_amount: float = 0.0,
	armor_shred_floor_ratio: float = 0.5
) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return
	var zone := ReactionZone.new()
	zone.global_position = global_position
	zone.element = element
	if radius > 0.0:
		zone.radius = radius
	if lifetime > 0.0:
		zone.lifetime = lifetime
	zone.tags_overgrowth_link = tags_overgrowth_link
	zone.armor_shred_amount = armor_shred_amount
	zone.armor_shred_floor_ratio = armor_shred_floor_ratio
	scene_root.add_child(zone)


## Ore Surge's piercing burst — fragments radiate outward in an even
## spread (not a single directional shot) since A.2 describes "fragments"
## piercing "multiple enemies", which reads as shrapnel bursting outward
## rather than one aimed projectile. Each fragment can independently
## pierce several different combatants along its own path (Projectile
## handles the piercing itself, not this loop).
const ORE_SURGE_FRAGMENT_COUNT: int = 6
const ORE_SURGE_FRAGMENT_SPEED: float = 280.0
const ORE_SURGE_FRAGMENT_LIFETIME: float = 1.2
const ORE_SURGE_SHRED_PER_FRAGMENT: float = 2.0

func _spawn_ore_surge_fragments(element: StringName, charge: int, attacker: Node,
		p_sunder_bonus_damage: float = 0.0, p_leaves_hazard: bool = false) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return
	for dir in Projectile.upward_burst(ORE_SURGE_FRAGMENT_COUNT):
		var fragment := Projectile.new()
		# Use local position (same fix as QiOrb.spawn_burst — global_position
		# has no effect before the node enters the scene tree in Godot 4).
		if scene_root is Node2D:
			fragment.position = (scene_root as Node2D).to_local(global_position)
		else:
			fragment.position = global_position
		fragment.direction = dir
		fragment.configure_arc_fragment(ORE_SURGE_FRAGMENT_SPEED)
		fragment.element = element
		fragment.charge = charge
		fragment.shred_amount = ORE_SURGE_SHRED_PER_FRAGMENT
		fragment.attacker = attacker
		fragment.sunder_bonus_damage = p_sunder_bonus_damage
		fragment.leaves_hazard_on_expiry = p_leaves_hazard
		scene_root.add_child(fragment)


## Cinderstorm (§4.8.9 Rank 2, favor-Hỏa): spawns up to 4 Projectile motes,
## each aimed at a DIFFERENT nearby enemy within 90px, excluding the direct
## Cinder Bloom target (already hit) and any enemy an earlier mote already
## claimed. Smart-aim-at-spawn — same nearest-target resolution Player uses
## for Ignite Dart — not true homing. Fewer eligible targets → fewer motes,
## never a wasted aimless one.
const CINDERSTORM_RANGE: float = 90.0
const CINDERSTORM_MAX_MOTES: int = 4
const CINDERSTORM_DAMAGE: float = 4.0
const CINDERSTORM_SPEED: float = 220.0
const CINDERSTORM_LIFETIME: float = 0.5

func _spawn_cinderstorm_motes(direct_target: ElementalCombatant, attacker: Node) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return

	# Build a sorted list of eligible targets — nearby, not the direct target,
	# not the player, within range. Each mote claims one and removes it.
	var eligible: Array[ElementalCombatant] = []
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var other := node as ElementalCombatant
		if other == null or other == direct_target or other == self:
			continue
		if other.get_parent() is Player:
			continue
		if global_position.distance_to(other.global_position) <= CINDERSTORM_RANGE:
			eligible.append(other)

	# Sort by distance so closest enemies are claimed first.
	eligible.sort_custom(func(a: ElementalCombatant, b: ElementalCombatant) -> bool:
		return global_position.distance_to(a.global_position) \
			< global_position.distance_to(b.global_position)
	)

	var spawn_count := mini(eligible.size(), CINDERSTORM_MAX_MOTES)
	for i in spawn_count:
		var target := eligible[i]
		var dir := (target.global_position - global_position).normalized()
		if dir.is_zero_approx():
			dir = Vector2.RIGHT

		var mote := Projectile.new()
		mote.direction = dir
		mote.speed = CINDERSTORM_SPEED
		mote.lifetime = CINDERSTORM_LIFETIME
		mote.element = Elements.HOA
		mote.charge = 1
		mote.shred_amount = 0.0
		mote.damage_amount = CINDERSTORM_DAMAGE
		mote.attacker = attacker
		if scene_root is Node2D:
			mote.position = (scene_root as Node2D).to_local(global_position)
		else:
			mote.position = global_position
		scene_root.add_child(mote)


## Douse's steam cloud spawn. Radius/stun both scale on Thừa per A.2's
## own table row for Douse ("Larger cloud radius, longer stun") — 0.3s
## base stun matches "the first 0.3s it exists" exactly; Thừa's longer
## version and the larger radius are my own reasonable scaling, since
## A.2 only says "larger"/"longer" without giving numbers.
const STEAM_CLOUD_LIFETIME: float = 5.0
const STEAM_CLOUD_BASE_RADIUS: float = 45.0
const STEAM_CLOUD_THUA_RADIUS: float = 65.0
const STEAM_CLOUD_BASE_STUN: float = 0.3
const STEAM_CLOUD_THUA_STUN: float = 0.5

func _spawn_steam_cloud(thua: bool, attacker: Node) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return
	var cloud := SteamCloud.new()
	cloud.global_position = global_position
	cloud.lifetime = STEAM_CLOUD_LIFETIME
	cloud.radius = STEAM_CLOUD_THUA_RADIUS if thua else STEAM_CLOUD_BASE_RADIUS
	cloud.stun_duration = STEAM_CLOUD_THUA_STUN if thua else STEAM_CLOUD_BASE_STUN
	cloud.excluded_combatant = _bystander_attacker(attacker)
	cloud.attacker = attacker
	scene_root.add_child(cloud)


## DEBUG ONLY — mirrors what used to be Player's own debug key handler
## exactly, just relocated here so owners don't need direct access to
## slow_effect/disable_effect/dot_effect anymore.
func debug_apply_test_effects() -> void:
	slow_effect.apply(0.5, 3.0)
	disable_effect.apply(1.5, 0.5)
	dot_effect.apply(5.0, 0.5, 3.0)


## A.3 Break-Free: each genuine (non-echo) press removes this much
## remaining lock duration, regardless of pacing — the whole point is
## that spacing presses out across the lock reduces it exactly as much
## as a rapid burst would (WCAG 2.2.1, see player.gd's input handler for
## why this is event-based rather than a polled just-pressed check).
## The floor itself already lives in DisableEffect (set per-reaction at
## apply time), so this never needs to know which reaction caused the
## lock — matches A.3's "one rule, no per-reaction special-casing."
const BREAK_FREE_REDUCTION: float = 0.4


## Input detection deliberately does NOT live here: every ElementalCombatant
## in the scene shares this class, and if this method were called from a
## global key listener on the component itself, one Space press would
## reduce every disabled combatant's lock at once — player and staggered
## enemies alike. The owner (Player) detects its own input and calls this;
## non-player combatants simply never call it.
func break_free_press() -> void:
	disable_effect.reduce_duration(BREAK_FREE_REDUCTION)
	
	## --- A.5 Skill effects ---
## Player-facing entry points, called from player.gd's Q/E handling.
## Kept here rather than on Player because every one touches state that
## already lives on this component — and A.5 frames skills as shared
## between player and elemental enemies/bosses, so a future enemy
## skill-caster reuses these exact methods instead of duplicating them.

## Stoneguard: applies straight to THIS combatant's own status, bypassing
## Reactions.resolve() — building a status on yourself, not reacting to
## an incoming hit. This is what makes the A.3 Wu-bait case possible:
## self-apply at Charge 3, then a later weak enemy hit resolves as Vũ
## (reversed) against this pre-set status via the normal handle_hit path.
func cast_apply_self(element: StringName, charge: int) -> void:
	status.apply(element, charge)


func cast_apply_shield(
	duration: float,
	explosion_damage: float = 12.0,
	explosion_radius: float = 45.0,
	stagger_duration: float = 0.5
) -> void:
	_shield_explosion_damage = explosion_damage
	_shield_explosion_radius = explosion_radius
	_shield_explosion_stagger = stagger_duration
	_shield_explosion_attacker = get_parent()
	_shield_explosion_enabled = true
	shield.apply(duration)


## Maid's Sweep (plan-shop-and-skills §7.2): refresh-only timed buff read at
## Player._configure_hitbox_for_current_swing() — forces Thổ swings with
## bigger reach/hitbox and a damage multiplier. Never touches raw Charge.
func cast_sweep_buff(duration: float, damage_mult: float = 1.0, reach_mult: float = 1.0, hitbox_mult: float = -1.0) -> void:
	sweep_buff.apply(duration, damage_mult, reach_mult, hitbox_mult)


func _on_shield_broken(attacker: Node) -> void:
	_shield_explosion_bystander = _bystander_attacker(attacker)
	_detonate_shield()


func _on_shield_expired() -> void:
	_shield_explosion_bystander = null
	_detonate_shield()


func _detonate_shield() -> void:
	if not _shield_explosion_enabled:
		return
	_shield_explosion_enabled = false
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var target := node as ElementalCombatant
		if target == null or target == self or target == _shield_explosion_bystander:
			continue
		var target_owner := target.get_parent()
		if target_owner == null or not target_owner.is_in_group("enemies"):
			continue
		if global_position.distance_to(target.global_position) > _shield_explosion_radius:
			continue
		target.bonus_damage_dealt.emit(_shield_explosion_damage)
		target.apply_control(_shield_explosion_stagger, 0.0, _shield_explosion_attacker)
	_shield_explosion_attacker = null


## Cleansing Tide. A.3 draws a hard line between cleanse (answers the
## elemental status itself) and Break-Free (answers the lock/disable
## component) — "two tools for two different problems" — so this only
## ever touches `status`, never slow/disable/dot, same as every Khắc
## handler above already leaves those alone unless it explicitly applies
## its own. Clearing first means the follow-up apply can't itself trigger
## a reaction — nothing left to react against.
func cast_cleanse_and_apply_self(element: StringName, charge: int) -> void:
	status.clear()
	status.apply(element, charge)


## Ignite Dart, cast on an enemy: routed through the SAME handle_hit()
## pipeline a weapon swing uses, via a synthetic zero-damage HitData —
## A.5 only says "no weapon hit needed" to deliver it, not that it skips
## reaction resolution. This is the cross-source "weapon + skill" combo
## A.4 calls out as the reward for coordinating tools. ICD bypassed per
## A.3 ("skills... self-limit via their own cooldowns"). get_parent() is
## the owning Node, matching how Hitbox sets HitData.source to its owner.
func cast_apply_enemy(target: ElementalCombatant, element: StringName, charge: int) -> void:
	var hit_data := HitData.new(0.0, Vector2.ZERO, get_parent())
	hit_data.element = element
	hit_data.charge = charge
	target.handle_hit(hit_data, true)


## Ignite Dart's actual cast path (A.5) as of its projectile conversion —
## spawns a traveling SkillProjectile aimed in `direction` instead of
## resolving instantly via cast_apply_enemy above. cast_apply_enemy
## itself is unchanged and still the generic "apply straight through the
## full reaction pipeline onto an already-known target" primitive — it's
## also still exactly what SkillProjectile calls (via handle_hit()) the
## moment it actually connects. This method only changes WHEN and
## WHETHER that resolution happens, not how. `direction` is resolved by
## the caller (Player — see _try_cast_skill) since no aim/targeting
## system exists anywhere else in this project, same reasoning
## SkillData.cast_range's own doc comment already gives.
const IGNITE_DART_SPEED: float = 260.0
const IGNITE_DART_LIFETIME: float = 0.6

func cast_apply_projectile(element: StringName, charge: int, direction: Vector2) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return
	var dart := SkillProjectile.new()
	dart.global_position = global_position
	dart.direction = direction
	dart.speed = IGNITE_DART_SPEED
	dart.lifetime = IGNITE_DART_LIFETIME
	dart.element = element
	dart.charge = charge
	dart.attacker = get_parent()
	scene_root.add_child(dart)


## Rending Edge: strips the target's status outright — "bypasses Charge,
## no damage" (A.5), same cleanse-exemption family as Cleansing Tide,
## aimed instead of self-cast. Only touches status, same reasoning above.
func cast_remove_enemy(target: ElementalCombatant) -> void:
	target.status.clear()


## Overgrowth Snare: spawns an A.7 Zone centred on the caster — no
## separately-aimed location, since nothing else in this project aims
## (Hitbox is melee-proximity, Ore Surge radiates in a fixed spread).
func cast_apply_area(
	element: StringName,
	radius: float,
	lifetime: float,
	tags_overgrowth_link: bool = false,
	armor_shred_amount: float = 0.0,
	armor_shred_floor_ratio: float = 0.5
) -> void:
	spawn_zone(element, radius, lifetime, tags_overgrowth_link, armor_shred_amount, armor_shred_floor_ratio)


func cast_area_burst(element: StringName, radius: float, damage: float = 0.0, control_duration: float = 0.0, slow_multiplier: float = 1.0, slow_duration: float = 0.0, charge: int = 2) -> void:
	for node in get_tree().get_nodes_in_group(ALL_COMBATANTS_GROUP):
		var target := node as ElementalCombatant
		if target == null or target == self or global_position.distance_to(target.global_position) > radius:
			continue
		if damage > 0.0:
			target.bonus_damage_dealt.emit(damage)
		if control_duration > 0.0:
			target.apply_control(control_duration, 0.0, get_parent())
		if slow_duration > 0.0 and slow_multiplier < 1.0:
			target.apply_control_slow(slow_multiplier, slow_duration, get_parent())
		if element != Elements.NONE:
			var hit := HitData.new(0.0, Vector2.ZERO, get_parent())
			hit.element = element
			hit.charge = charge
			target.handle_hit(hit, true)


func cast_projectile_fan(element: StringName, charge: int, direction: Vector2, projectile_count: int, spread_deg: float, damage: float, speed: float, lifetime: float, pierce: bool, shred_amount: float) -> void:
	var scene_root := RunManager.get_room_effect_parent(get_parent())
	if scene_root == null:
		return
	var count := maxi(1, projectile_count)
	for index in count:
		var angle := 0.0
		if count > 1:
			angle = lerpf(-spread_deg * 0.5, spread_deg * 0.5, float(index) / float(count - 1))
		var shot_direction := direction.rotated(deg_to_rad(angle)).normalized()
		var projectile: BaseProjectile
		if pierce:
			var piercing := Projectile.new()
			piercing.shred_amount = shred_amount
			piercing.damage_amount = damage
			projectile = piercing
		else:
			var skill_projectile := SkillProjectile.new()
			skill_projectile.damage = damage
			projectile = skill_projectile
		projectile.element = element
		projectile.charge = charge
		projectile.speed = speed
		projectile.lifetime = lifetime
		projectile.direction = shot_direction
		projectile.attacker = get_parent()
		projectile.global_position = global_position
		scene_root.add_child(projectile)


func cast_buff_armor(amount: float, duration: float) -> void:
	armor_buff.apply(amount, duration)
