extends Node
## Upgrade Manager — per-run Qi economy and reaction specialization state.
##
## P10a scope: Qi accumulation, reset, and the public getter API that
## ElementalCombatant.handle_hit() reads. No UI purchase flow yet —
## that lands in a later sub-phase once the data layer is verified.
##
## Constraints (§4.8):
##  - Per-run ONLY. Never touches SaveManager. Resets on run start/end.
##  - Never mutates raw Charge. Never touches reaction_resolver.gd.
##  - All upgrade reads happen AFTER Reactions.resolve() returns, as
##    flags/multipliers in ElementalCombatant — not inside the resolver.
##
## Reaction-id mapping: a "reaction pair" is a sorted Array[StringName]
## of the two elements involved (e.g. [&"hoa", &"kim"]).  Sorting both
## before lookup means callers never need to worry about order.

## ── Qi ────────────────────────────────────────────────────────────────
var qi: float = 0.0
var qi_earned_total: float = 0.0
var qi_spent_total: float = 0.0
var _restore_uses: int = 0

## Called by enemy _die() for every kill — EnemyStats.qi_reward is 0.0
## for neutral/training dummies by default, so those never add Qi.
func award_qi(amount: float) -> void:
	if amount <= 0.0:
		return
	qi += amount
	qi_earned_total += amount
	qi_changed.emit(qi)

## Fully reset per-run state (called by RunManager on start and finish).
func reset() -> void:
	qi = 0.0
	qi_earned_total = 0.0
	qi_spent_total = 0.0
	_restore_uses = 0
	_sinh_ranks.clear()
	_sinh_favored_elements.clear()
	_khac_ranks.clear()
	_playstyle_ranks.clear()
	_weapon_might_rank = 0
	_vitality_rank = 0
	qi_changed.emit(qi)
	reaction_ranks_changed.emit()
	playstyle_ranks_changed.emit()

signal qi_changed(new_total: float)
signal reaction_ranks_changed
signal playstyle_ranks_changed

## ── Upgrade costs (§4.8 values) ──────────────────────────────────────
const SINH_RANK1_COST: float  = 25.0
const SINH_RANK2_COST: float  = 55.0
const KHAC_RANK1_COST: float  = 25.0
const KHAC_RANK2_COST: float  = 55.0
const WEAPON_MIGHT_BASE_COST: float = 20.0
const WEAPON_MIGHT_COST_STEP: float = 12.0
const VITALITY_BASE_COST: float     = 20.0
const VITALITY_COST_STEP: float     = 12.0
const RESTORE_BASE_COST: float = 20.0
const RESTORE_COST_STEP: float = 10.0
const RESTORE_HEAL_FRACTION: float = 0.3

const PLAYSTYLE_MAX_RANK: int = 2
const PLAYSTYLE_RANK1_COST: float = 30.0
const PLAYSTYLE_RANK2_COST: float = 60.0
const PERFECT_MULTIPLIER_FLOOR: float = 1.25
const PLAYSTYLE_ORDER: Array[StringName] = [
	&"streak",
	&"finisher",
	&"control",
	&"aerial",
	&"point_blank",
	&"range_control",
	&"evasion",
	&"execute",
	&"slow_burn",
]
const PLAYSTYLE_DEFS: Dictionary = {
	&"streak": {
		"name": "Streak",
		"matching_conditions": [WeaponStats.PerfectCondition.STREAK],
		"always_offered": false,
		"rank1_summary": "Streak requires 5 hits (-0.1 Perfect mult)",
		"rank2_summary": "Streak requires 4 hits (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"finisher": {
		"name": "Finisher",
		"matching_conditions": [WeaponStats.PerfectCondition.FINISHER],
		"always_offered": false,
		"rank1_summary": "Heavy hold time -15% (-0.1 Perfect mult)",
		"rank2_summary": "Heavy hold time -30% (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"control": {
		"name": "Control",
		"matching_conditions": [WeaponStats.PerfectCondition.TARGET_SLOWED, WeaponStats.PerfectCondition.TARGET_DISABLED],
		"always_offered": false,
		"rank1_summary": "Slow & stagger duration +20% (-0.1 Perfect mult)",
		"rank2_summary": "Slow & stagger duration +40% (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"aerial": {
		"name": "Aerial",
		"matching_conditions": [WeaponStats.PerfectCondition.PLUNGE, WeaponStats.PerfectCondition.AIRBORNE],
		"always_offered": false,
		"rank1_summary": "Plunge threshold 0.5, +0.15s airborne grace (-0.1 Perfect mult)",
		"rank2_summary": "Plunge threshold 0.42, +0.3s airborne grace (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"point_blank": {
		"name": "Point-blank",
		"matching_conditions": [WeaponStats.PerfectCondition.CLOSE_RANGE],
		"always_offered": false,
		"rank1_summary": "Close range up to 48px (-0.1 Perfect mult)",
		"rank2_summary": "Close range up to 56px (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"range_control": {
		"name": "Range control",
		"matching_conditions": [WeaponStats.PerfectCondition.LONG_RANGE],
		"always_offered": false,
		"rank1_summary": "Long range from 95px (-0.1 Perfect mult)",
		"rank2_summary": "Long range from 80px (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"evasion": {
		"name": "Evasion",
		"matching_conditions": [WeaponStats.PerfectCondition.DODGE],
		"always_offered": false,
		"rank1_summary": "Dodge window 0.6s, +0.04s i-frames (+0.1s dodge cd)",
		"rank2_summary": "Dodge window 0.7s, +0.08s i-frames (+0.2s dodge cd)",
		"multiplier_penalties": [0.0, 0.0, 0.0],
	},
	&"execute": {
		"name": "Execute",
		"matching_conditions": [WeaponStats.PerfectCondition.LOW_HEALTH],
		"always_offered": false,
		"rank1_summary": "Execute below 35% HP (-0.1 Perfect mult)",
		"rank2_summary": "Execute below 40% HP (-0.2 Perfect mult)",
		"multiplier_penalties": [0.0, 0.1, 0.2],
	},
	&"slow_burn": {
		"name": "Slow Burn",
		"matching_conditions": [],
		"always_offered": true,
		"rank1_summary": "DoT duration +40% (tick damage -10%)",
		"rank2_summary": "DoT duration +80%, ignites nearby at 30px (tick damage -10%)",
		"multiplier_penalties": [0.0, 0.0, 0.0],
	},
}

## ── Reaction Mastery state ────────────────────────────────────────────
## Keyed by sorted element-pair string (e.g. "hoa|kim").
## Value = 0 (unpurchased), 1 (Rank 1), 2 (Rank 2).
var _sinh_ranks: Dictionary = {}
var _khac_ranks: Dictionary = {}

## ── Playstyle upgrade state ───────────────────────────────────────────
## Keyed by StringName id from PLAYSTYLE_ORDER. Missing key means rank 0.
var _playstyle_ranks: Dictionary = {}

## ── Stat upgrade state ────────────────────────────────────────────────
var _weapon_might_rank: int = 0
var _vitality_rank: int     = 0

## ── Internal helpers ──────────────────────────────────────────────────
static func _pair_key(pair: Array) -> String:
	var sorted: Array = pair.duplicate()
	sorted.sort()
	return "%s|%s" % [sorted[0], sorted[1]]

## ── Public getter API (§4.8.3) ────────────────────────────────────────
## All read sites are in ElementalCombatant.handle_hit() — never in
## reaction_resolver.gd.

## B. Reaction Mastery — Sinh Branching
func sinh_tier2_forced(reaction_pair: Array) -> bool:
	return _sinh_ranks.get(_pair_key(reaction_pair), 0) >= 1

func sinh_favored_element(reaction_pair: Array) -> StringName:
	if _sinh_ranks.get(_pair_key(reaction_pair), 0) < 2:
		return &""
	return _sinh_favored_elements.get(_pair_key(reaction_pair), &"")

func reaction_rank(reaction_pair: Array) -> int:
	if reaction_pair.size() != 2:
		return 0
	var key := _pair_key(reaction_pair)
	return maxi(int(_sinh_ranks.get(key, 0)), int(_khac_ranks.get(key, 0)))

## B. Reaction Mastery — Khắc Specialization
func khac_graze_erased(reaction_pair: Array) -> bool:
	return _khac_ranks.get(_pair_key(reaction_pair), 0) >= 1

func khac_overwhelm_forced(reaction_pair: Array) -> bool:
	return _khac_ranks.get(_pair_key(reaction_pair), 0) >= 2

## A. Weapon Might
func weapon_might_cost() -> float:
	return WEAPON_MIGHT_BASE_COST + _weapon_might_rank * WEAPON_MIGHT_COST_STEP

func weapon_might_multiplier() -> float:
	return 1.0 + _weapon_might_rank * 0.1

## C. Vitality
func vitality_cost() -> float:
	return VITALITY_BASE_COST + _vitality_rank * VITALITY_COST_STEP

func vitality_hp_bonus() -> float:
	return _vitality_rank * 10.0

func restore_cost() -> float:
	return RESTORE_BASE_COST + _restore_uses * RESTORE_COST_STEP

func restore_uses() -> int:
	return _restore_uses

## D. Playstyle Upgrades (plan-upgrades.md)
func playstyle_ids() -> Array[StringName]:
	return PLAYSTYLE_ORDER.duplicate()

func playstyle_def(id: StringName) -> Dictionary:
	return PLAYSTYLE_DEFS.get(id, {})

func playstyle_rank(id: StringName) -> int:
	return clampi(int(_playstyle_ranks.get(id, 0)), 0, PLAYSTYLE_MAX_RANK)

func playstyle_cost(id: StringName, target_rank: int = -1) -> float:
	if not PLAYSTYLE_DEFS.has(id):
		return 0.0
	var rank_to_price: int = target_rank if target_rank > 0 else (playstyle_rank(id) + 1)
	if rank_to_price == 1:
		return PLAYSTYLE_RANK1_COST
	if rank_to_price == 2:
		return PLAYSTYLE_RANK2_COST
	return 0.0

func can_purchase_playstyle(id: StringName) -> bool:
	if not PLAYSTYLE_DEFS.has(id):
		return false
	var current_rank := playstyle_rank(id)
	if current_rank >= PLAYSTYLE_MAX_RANK:
		return false
	return qi >= playstyle_cost(id, current_rank + 1)

func is_playstyle_offered_for_weapons(id: StringName, weapons: Array) -> bool:
	var def: Dictionary = PLAYSTYLE_DEFS.get(id, {})
	if def.is_empty():
		return false
	if bool(def.get("always_offered", false)):
		return true
	var matching: Array = def.get("matching_conditions", [])
	for weapon_item in weapons:
		var weapon := weapon_item as WeaponStats
		if weapon != null and matching.has(weapon.perfect_condition):
			return true
	return false

func _ranked_playstyle_value(id: StringName, values: Array) -> Variant:
	var rank := clampi(playstyle_rank(id), 0, values.size() - 1)
	return values[rank]

func streak_hits_required() -> int:
	return int(_ranked_playstyle_value(&"streak", [6, 5, 4]))

func finisher_heavy_hold_multiplier() -> float:
	return float(_ranked_playstyle_value(&"finisher", [1.0, 0.85, 0.70]))

func control_duration_multiplier() -> float:
	return float(_ranked_playstyle_value(&"control", [1.0, 1.2, 1.4]))

func aerial_plunge_perfect_threshold() -> float:
	return float(_ranked_playstyle_value(&"aerial", [0.6, 0.5, 0.42]))

func aerial_airborne_grace_sec() -> float:
	return float(_ranked_playstyle_value(&"aerial", [0.0, 0.15, 0.30]))

func close_range_distance() -> float:
	return float(_ranked_playstyle_value(&"point_blank", [40.0, 48.0, 56.0]))

func long_range_distance() -> float:
	return float(_ranked_playstyle_value(&"range_control", [110.0, 95.0, 80.0]))

func evasion_dodge_window_sec() -> float:
	return float(_ranked_playstyle_value(&"evasion", [0.5, 0.6, 0.7]))

func evasion_iframe_bonus_sec() -> float:
	return float(_ranked_playstyle_value(&"evasion", [0.0, 0.04, 0.08]))

func evasion_dodge_cooldown_bonus_sec() -> float:
	return float(_ranked_playstyle_value(&"evasion", [0.0, 0.1, 0.2]))

func execute_health_threshold() -> float:
	return float(_ranked_playstyle_value(&"execute", [0.30, 0.35, 0.40]))

func dot_duration_multiplier() -> float:
	return float(_ranked_playstyle_value(&"slow_burn", [1.0, 1.4, 1.8]))

func dot_tick_damage_multiplier() -> float:
	return float(_ranked_playstyle_value(&"slow_burn", [1.0, 0.9, 0.9]))

func slow_burn_spread_enabled() -> bool:
	return playstyle_rank(&"slow_burn") >= 2

func slow_burn_spread_radius() -> float:
	return 30.0 if slow_burn_spread_enabled() else 0.0

func perfect_multiplier_penalty(condition: WeaponStats.PerfectCondition) -> float:
	for id in PLAYSTYLE_ORDER:
		var def: Dictionary = PLAYSTYLE_DEFS[id]
		var matching: Array = def.get("matching_conditions", [])
		if matching.has(condition):
			var penalties: Array = def.get("multiplier_penalties", [0.0, 0.0, 0.0])
			return float(_ranked_playstyle_value(id, penalties))
	return 0.0

func effective_perfect_multiplier(weapon: WeaponStats) -> float:
	if weapon == null:
		return 1.0
	var penalty := perfect_multiplier_penalty(weapon.perfect_condition)
	if penalty <= 0.0:
		return weapon.perfect_multiplier
	return maxf(weapon.perfect_multiplier - penalty, PERFECT_MULTIPLIER_FLOOR)

func spend_qi(amount: float) -> bool:
	if amount < 0.0:
		return false
	if amount == 0.0:
		return true
	if qi < amount:
		return false
	qi -= amount
	qi_spent_total += amount
	qi_changed.emit(qi)
	return true

## ── Purchase API ──────────────────────────────────────────────────────
func purchase_sinh_rank1(reaction_pair: Array) -> bool:
	var key := _pair_key(reaction_pair)
	if _sinh_ranks.get(key, 0) >= 1:
		return false
	if not spend_qi(SINH_RANK1_COST):
		return false
	_sinh_ranks[key] = 1
	reaction_ranks_changed.emit()
	return true

func purchase_sinh_rank2(reaction_pair: Array, favored_element: StringName) -> bool:
	var key := _pair_key(reaction_pair)
	if _sinh_ranks.get(key, 0) < 1:
		return false
	if _sinh_ranks.get(key, 0) >= 2:
		return false
	if not spend_qi(SINH_RANK2_COST):
		return false
	_sinh_ranks[key] = 2
	_sinh_favored_elements[key] = favored_element
	reaction_ranks_changed.emit()
	return true

func purchase_khac_rank1(reaction_pair: Array) -> bool:
	var key := _pair_key(reaction_pair)
	if _khac_ranks.get(key, 0) >= 1:
		return false
	if not spend_qi(KHAC_RANK1_COST):
		return false
	_khac_ranks[key] = 1
	reaction_ranks_changed.emit()
	return true

func purchase_khac_rank2(reaction_pair: Array) -> bool:
	var key := _pair_key(reaction_pair)
	if _khac_ranks.get(key, 0) < 1:
		return false
	if _khac_ranks.get(key, 0) >= 2:
		return false
	if not spend_qi(KHAC_RANK2_COST):
		return false
	_khac_ranks[key] = 2
	reaction_ranks_changed.emit()
	return true

func purchase_weapon_might() -> bool:
	var cost := weapon_might_cost()
	if not spend_qi(cost):
		return false
	_weapon_might_rank += 1
	return true

func purchase_vitality() -> bool:
	var cost := vitality_cost()
	if not spend_qi(cost):
		return false
	_vitality_rank += 1
	return true

func purchase_restore() -> bool:
	var cost := restore_cost()
	if not spend_qi(cost):
		return false
	_restore_uses += 1
	return true

func purchase_playstyle(id: StringName) -> bool:
	if not PLAYSTYLE_DEFS.has(id):
		return false
	var current_rank := playstyle_rank(id)
	if current_rank >= PLAYSTYLE_MAX_RANK:
		return false
	var cost := playstyle_cost(id, current_rank + 1)
	if not spend_qi(cost):
		return false
	_playstyle_ranks[id] = current_rank + 1
	playstyle_ranks_changed.emit()
	return true


func debug_set_playstyle_rank(id: StringName, rank: int) -> bool:
	if not OS.is_debug_build() or not PLAYSTYLE_DEFS.has(id):
		return false
	if rank < 0 or rank > PLAYSTYLE_MAX_RANK:
		return false
	if rank == 0:
		_playstyle_ranks.erase(id)
	else:
		_playstyle_ranks[id] = rank
	playstyle_ranks_changed.emit()
	return true

func _serialize_playstyle_ranks() -> Dictionary:
	var out: Dictionary = {}
	for id in _playstyle_ranks:
		var rank := clampi(int(_playstyle_ranks[id]), 0, PLAYSTYLE_MAX_RANK)
		if rank > 0:
			out[String(id)] = rank
	return out

## ── Save / restore (mid-run resume) ──────────────────────────────────
## Captures per-run upgrade state into a plain Dictionary suitable for
## JSON serialization in SaveManager's in_progress_run snapshot.
## Only used for mid-run quit/resume — never for cross-run persistence.
## reset() is still called on run end; this merely survives a quit mid-run.

func to_save_state() -> Dictionary:
	return {
		"qi": qi,
		"qi_earned_total": qi_earned_total,
		"qi_spent_total": qi_spent_total,
		"weapon_might_rank": _weapon_might_rank,
		"vitality_rank": _vitality_rank,
		"restore_uses": _restore_uses,
		"sinh_ranks": _sinh_ranks.duplicate(),
		"sinh_favored_elements": _sinh_favored_elements.duplicate(),
		"khac_ranks": _khac_ranks.duplicate(),
		"playstyle_ranks": _serialize_playstyle_ranks(),
	}


func apply_save_state(saved: Dictionary) -> void:
	if saved.is_empty():
		return
	qi = float(saved.get("qi", 0.0))
	qi_earned_total = float(saved.get("qi_earned_total", 0.0))
	qi_spent_total = float(saved.get("qi_spent_total", 0.0))
	_restore_uses = int(saved.get("restore_uses", 0))
	_weapon_might_rank = int(saved.get("weapon_might_rank", 0))
	_vitality_rank = int(saved.get("vitality_rank", 0))
	_sinh_ranks = {}
	for k in saved.get("sinh_ranks", {}):
		_sinh_ranks[str(k)] = int(saved["sinh_ranks"][k])
	_sinh_favored_elements = {}
	for k in saved.get("sinh_favored_elements", {}):
		_sinh_favored_elements[str(k)] = StringName(saved["sinh_favored_elements"][k])
	_khac_ranks = {}
	for k in saved.get("khac_ranks", {}):
		_khac_ranks[str(k)] = int(saved["khac_ranks"][k])
	_playstyle_ranks = {}
	for k in saved.get("playstyle_ranks", {}):
		var id := StringName(str(k))
		if PLAYSTYLE_DEFS.has(id):
			var rank := clampi(int(saved["playstyle_ranks"][k]), 0, PLAYSTYLE_MAX_RANK)
			if rank > 0:
				_playstyle_ranks[id] = rank
	qi_changed.emit(qi)
	reaction_ranks_changed.emit()
	playstyle_ranks_changed.emit()

## ── Internal favored-element storage ─────────────────────────────────
var _sinh_favored_elements: Dictionary = {}
