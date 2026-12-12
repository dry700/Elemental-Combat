# Plan: Playstyle Upgrades

Status: **implementation complete; playtest tuning pending.** Steps 1–6 are implemented and the automated suite is green. Step 7 gameplay tuning remains. Every number is a placeholder to tune in playtesting.
Where these are bought: the shop's Upgrade station (see [plan-shop-and-skills.md](docs/plan-shop-and-skills.md)), next to Weapon Might, Vitality, Restore and the reaction ranks.

---

## 0. Why and what

Today only the reaction ranks change how you play. Weapon Might and Vitality are flat stats. Playstyle upgrades change **what a build is good at**. Each Perfect Hit condition is broken out into its own playstyle, plus one DoT upgrade.

Rules every upgrade must follow:
1. **Never touch raw reaction Charge** (§4.8). Scale damage, duration, radius or thresholds at the effect layer.
2. **Every upgrade has a tradeoff.**
3. **Player-sourced only.** It applies only when the player caused the effect. Enemy attacks on the player must not benefit (check `hit_data.source` is the Player; `UpgradeManager` is a single per-run singleton).
4. **Rank 0 behaves exactly as today**, so existing tests and balance are untouched until a rank is bought.
5. **Perfect multiplier floor:** never below 1.25.

---

## 1. Decisions at a glance

| Decision | Answer |
|---|---|
| Keen Eye (generic Perfect Hit upgrade) | **Dropped.** It could not improve yes/no conditions. |
| Structure | Each Perfect Hit condition becomes its own playstyle upgrade. |
| Spacing | Split into **Point-blank** (close range) and **Range control** (long range). |
| Tip | **No upgrade.** The Lance keeps its Perfect Hit as is. |
| Rhythm | Split into **Streak** and **Finisher**. |
| Quake, Quick Step | Folded into **Aerial** and **Evasion**. |
| Finisher rule | For single-step weapons, a **charged heavy hit counts as the finisher**. |
| Upgrade count | 9 upgrades, 2 ranks each. |
| Effects | Accepted as listed in section 2. |

---

## 2. The upgrades

| # | Upgrade | Weapons it helps | Rank 1 | Rank 2 | Tradeoff |
|---|---|---|---|---|---|
| 1 | **Streak** | Training Dagger | Needs 5 hits | Needs 4 hits | Perfect multiplier -0.1 / -0.2 |
| 2 | **Finisher** | Training Greatsword | Heavy hold time -15% | -30% | Perfect multiplier -0.1 / -0.2 |
| 3 | **Control** | Training Spear, Training Staff, Glaive | Slow and stagger you apply last +20% | +40% | Perfect multiplier -0.1 / -0.2 |
| 4 | **Aerial** | Training Hammer, Twin Swords | Plunge Perfect threshold 0.6 to 0.5; airborne also counts ~0.15s after landing | 0.42; ~0.3s | Perfect multiplier -0.1 / -0.2 |
| 5 | **Point-blank** | Repeating Crossbow | Range 40px to 48px | 56px | Perfect multiplier -0.1 / -0.2 |
| 6 | **Range control** | Training Bow | Range 110px to 95px | 80px | Perfect multiplier -0.1 / -0.2 |
| 7 | **Evasion** | Saber | Dodge window 0.5s to 0.6s; i-frames +0.04s | 0.7s; +0.08s | Dodge cooldown +0.1s / +0.2s |
| 8 | **Execute** | Southern Pacification Saber | Low-health threshold 30% to 35% | 40% | Perfect multiplier -0.1 / -0.2 |
| 9 | **Slow Burn** | Any (DoT) | DoT durations +40%, tick damage -10% | +80%, tick -10%, burning enemies ignite neighbors within ~30px at half strength (refresh-only) | Lower tick damage |

Notes:
- The Lance (Tip) has no upgrade.
- The multiplier penalty applies only to the weapon whose condition matches the upgrade (Streak penalizes only the dagger, and so on), and never below 1.25.
- Weapon list uses the `weapon_name` values from the `.tres` files; the Dagger, Spear and similar files' default names may differ in game.

---

## 3. Finisher rework (prerequisite for upgrade 2)

**Problem found:** `is_finisher` is true when the combo step equals the combo length. The Training Greatsword has a single step, so **every swing counts as a finisher** and its Perfect Hit (x1.75) triggers on every hit.

**Decision:** for weapons with a single combo step, only a **charged heavy hit** counts as the finisher. Multi-step weapons keep "the last step".
- Change at `Player._configure_hitbox_for_current_swing()`: `is_finisher = (_combo_step == combo_steps.size())` becomes "the last step, and, if the weapon has only one step, `_heavy_charged`".
- The Finisher upgrade scales `heavy_threshold` and `heavy_max_hold`, **only for weapons whose Perfect condition is FINISHER** (otherwise it would also buff the bow and hammer's heavy hits).
- This makes the greatsword's Perfect Hit a reward for charging, and tests heavy hit properly.
- Tests that need updating: anything assuming the greatsword's Perfect Hit fires on a normal swing.

---

## 4. Read-sites (per upgrade)

| Upgrade | Where it is read |
|---|---|
| Streak | `Player._advance_perfect_streak_and_check()` (the hard-coded 6). |
| Finisher | `_start_heavy_windup()`, `_process_heavy_windup()`, `_release_heavy()`, `_update_heavy_tell()` (threshold and max hold), gated on the weapon's condition. |
| Control | The slow and stagger applications in `ElementalCombatant` (`apply_control`, `apply_control_slow`), through one helper that takes the attacker and only scales for the Player. Covers weapon-triggered reactions **and skills**: `cast_area_burst` (Undertow, Seismic Slam) and the Maid's Guard shield explosion stagger. Applies after CC resistance. |
| Aerial | Plunge Perfect threshold: `Hitbox._resolve_perfect_hit()` (PLUNGE) and `Player._trigger_plunge_impact()`. Airborne grace: track time since last airborne in `_update_timers()` and feed `hitbox.wielder_is_airborne`. |
| Point-blank | `Hitbox._resolve_perfect_hit()` (CLOSE_RANGE) and `ArrowProjectile._resolve_hit()`. |
| Range control | `Hitbox._resolve_perfect_hit()` (LONG_RANGE) and `ArrowProjectile._resolve_hit()`. |
| Evasion | `Hitbox` dodge window (`time_since_dodge <= 0.5`), `Player._try_start_dodge()` (`dodge_iframe_window`, `dodge_cooldown`). Skill dashes keep their own i-frames. |
| Execute | `Hitbox._resolve_perfect_hit()` (LOW_HEALTH 0.30). |
| Slow Burn | Every enemy-targeting `dot_effect.apply(...)` in `ElementalCombatant.handle_hit()` (Molten, Wildfire, Overgrowth root DoT, Cinder Bloom burn, Wildfire chain), through one helper. It also scales the **Wildfire Overload** burn (`current_damage_per_tick()` and `current_duration()`). `DotEffect` stays refresh-only. |

Perfect multiplier: set in `Player._configure_hitbox_for_current_swing()` (arrows copy it from the hitbox), but `_trigger_plunge_impact()` reads `_active_weapon.perfect_multiplier` directly. Route both through one helper, `Player._effective_perfect_multiplier(weapon)`, which subtracts the matching upgrade's penalty and applies the 1.25 floor.

**Charge trap (Aerial):** a plunge at intensity 0.6 or more currently applies reaction **Charge 2** (`plunge_charge = 2 if intensity >= 0.6`). Aerial must lower only the **Perfect Hit** threshold. Keep the Charge threshold at 0.6, or the upgrade would raise reaction Charge, which breaks rule 1.

---

## 5. Costs and the shop

- Placeholder costs: rank 1 = 30 Qi, rank 2 = 60 Qi (reaction ranks are 25 and 55).
- With 9 playstyle cards plus the stat and reaction cards, the Upgrade station list gets long. Offer only the playstyle cards that match an **equipped weapon** (primary or secondary), plus Slow Burn, so a card is never dead. Group cards visually (Stats, Reactions, Playstyle).
- If you swap away from the matching weapon after buying, the upgrade does nothing until you find one again. Accepted.
- Qi economy needs a re-check: shops after every room mean more spending chances than the original ~90 to 130 Qi per run estimate.
- Cards show rank pips and a short effect-plus-tradeoff line.

---

## 6. Technical plan

`UpgradeManager` already owns ranks, getters, purchases and save state.
- `_playstyle_ranks: Dictionary` (id to rank) and a constant definition table (id, name, costs, description, matching Perfect condition). Rank 0 means "not bought".
- One small getter per read-site value (for example `streak_hits_required()`, `long_range_distance()`, `dot_duration_multiplier()`), so read-sites never hardcode rank math.
- `purchase_playstyle(id)` through the existing `spend_qi()`; fails at max rank.
- Include in `reset()`, `to_save_state()`, `apply_save_state()` (missing keys mean rank 0, so old saves load).
- New signal `playstyle_ranks_changed` for the HUD.
- `Hud._rebuild_all_upgrade_options()` adds the cards (`playstyle_rank1` / `playstyle_rank2`) filtered by equipped weapons; `_confirm_upgrade_selection()` handles the purchase like reaction ranks.
- Playtest panel: add a selector to buy or set a rank for testing.

---

## 7. Interactions to watch

- **Slow Burn and Wildfire Overload:** Slow Burn scales the Overload burn too, so check the combined duration and tick numbers in playtests.
- **Slow Burn spread and Overgrowth Link:** the spread must only apply a DoT and must not tag enemies for Wildfire chains.
- **Control and CC resistance:** scale durations after the resistance multiplier so enemies' diminishing returns still apply.
- **Control and skills:** Undertow, Seismic Slam and the Maid's Guard stagger are now affected, so re-check that Control doesn't make stagger chains too strong, especially against the boss (its charge stun is separate from CC).
- **Aerial and Hammer plunge:** the hammer's Perfect Hit becomes easier; watch for it becoming mandatory.
- **Weapon Might and playstyle upgrades:** multipliers stack; watch for a dominant combination.

---

## 8. Tests

- Rank 0: every getter returns the neutral value, so existing behavior is unchanged.
- Purchase: cost, max rank, insufficient Qi, save and restore round trip, old save without the key loads as rank 0.
- Each upgrade's threshold at rank 0, 1 and 2 (the table in section 2), including arrows for Point-blank and Range control.
- Perfect multiplier: penalty applies only to the matching weapon, floored at 1.25, and plunge impact uses the same value.
- Finisher: a single-step weapon is a finisher only on a charged heavy hit; multi-step weapons keep last-step behavior; upgrade scales hold time only for FINISHER weapons.
- Aerial: Perfect threshold lowers but the plunge reaction Charge threshold stays at 0.6.
- Slow Burn: player-sourced DoT durations scale (including the Wildfire Overload burn), enemy-sourced DoTs on the player do not, spread only at rank 2, no stacking.
- Control: durations scale for player-sourced effects only, including skill casts (Undertow, Seismic Slam, Maid's Guard stagger).
- Hud: only playstyle cards matching an equipped weapon appear; purchase goes through the normal flow.

---

## 9. Build order

1. `UpgradeManager`: ranks, definitions, getters, purchase, save and reset, signal.
2. Finisher rework (section 3), since the greatsword test fixtures depend on it.
3. Perfect Hit threshold upgrades: Streak, Aerial, Point-blank, Range control, Execute, Evasion, with the shared multiplier helper.
4. Finisher upgrade (heavy hold time).
5. Control and Slow Burn helpers in `ElementalCombatant`. **[Done — player-sourced effect scaling is applied after CC resistance; Slow Burn affects reaction/skill DoTs, scales Wildfire Overload, and rank 2 spreads half-strength burns without adding Overgrowth tags. Focused tests and the full suite pass.]**
6. HUD cards, equipped-weapon filtering, purchase handling, grouped Stats / Reactions / Playstyle offers, the playtest panel selector, and the four-card shop layout with a 5 Qi refresh. **[Done; user confirmed the shop step is okay.]**
7. Run the focused and full test suites, then do a playtest pass to tune numbers and costs. **[Automated verification done: focused shop tests 14/14; full suite 475/475, 3,000 assertions. Human gameplay tuning remains.]**

Docs to update when built: Design.md (new upgrade section and the read-site list in §4.8.3), plan.md, README, and the Qi economy numbers.

---

## 10. Resolved decisions

| Question | Answer |
|---|---|
| Playstyle card filtering | Only cards matching an equipped weapon, plus Slow Burn. |
| Costs | 30 Qi for rank 1, 60 Qi for rank 2. |
| Slow Burn and Wildfire Overload | Yes, Slow Burn also scales the Overload burn. |
| Control and skills | Yes, Control also scales skill-applied slows and staggers (Undertow, Seismic Slam, Maid's Guard). |

No open questions remain. Numbers are placeholders for playtesting.
