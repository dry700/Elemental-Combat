# Elemental Enemy Variants Plan

Created 25 December 2026. Expands the enemy roster across all five Ngũ Hành elements (`kim`, `hoa`, `thuy`, `moc`, `tho`) using the existing `EnemyStats`, `Elements`, `EnemySpawnPoint`, `SPAWN_TABLES`, and `GreatswordEnemy` architecture.

## Current State

- **`spirit` family** has only 1 elemental variant: `kim_spirit_stats.tres` (`&"kim"`) on stationary `test_dummy.tscn`.
- **`brawler`, `flyer`, `shooter`** spawn neutral (`Elements.NONE`), even though their scripts already support `starting_element`, `starting_charge`, `elemental.apply_starting_status(...)`, and elemental rune/skill drops.
- **`greatsword_enemy.tscn`** (`GreatswordEnemy`) is implemented with `greatsword.png`, normal cleave (Charge 1), rhythmic charged cleave (Charge 2), `"!"` telegraphs, and element-tinted weapon/slash VFX, using neutral `greatsword_enemy_stats.tres`. It is not yet registered in `SPAWN_TABLES`.
- **`ProceduralRoomController._configure_family_spawn()`** already reads an optional `"element"` key from `SPAWN_TABLES` entries.

## Phases

### Phase 1 — Complete the 5 Ngũ Hành Spirit Variants

Add `.tres` `EnemyStats` resources under `scripts/resources/enemies/` for the four missing elements:

| Element | Resource | Role / Stat Identity |
|---|---|---|
| `kim` (Metal) | `kim_spirit_stats.tres` *(exists)* | Stationary, balanced (`50 HP`, `6 dmg`, `1.4s cd`) |
| `hoa` (Fire) | `hoa_spirit_stats.tres` | Faster telegraph & cooldown, lower HP (`38 HP`, `8 dmg`, `0.3s` telegraph, `1.1s cd`, `special_attack_every = 2`) |
| `thuy` (Water) | `thuy_spirit_stats.tres` | Standard HP, steady tempo (`45 HP`, `6 dmg`, `1.5s cd`) |
| `moc` (Wood) | `moc_spirit_stats.tres` | Higher HP/attrition, slower cadence (`60 HP`, `5 dmg`, `1.6s cd`) |
| `tho` (Earth) | `tho_spirit_stats.tres` | Tanky, high knockback, heavy telegraph (`70 HP`, `9 dmg`, `0.55s` telegraph, `1.8s cd`) |

- [x] Create the 4 missing spirit `.tres` resources.
- [x] Register all 5 in `SPAWN_TABLES["spirit"]` with their matching `"element"` field.
- [x] Pair selected spirits (e.g., `hoa`, `tho`) with `patrol_dummy.tscn` so not every spirit is stationary.

Phase verification: `test_enemy_variants.gd` passes 3/3 (62 assertions in 0.418s).

### Phase 2 — Greatsword Enemy Variants & Spawn Integration

Reuse `scenes/enemies/greatsword_enemy.tscn` (holding `greatsword.png`) with neutral + elemental `EnemyStats` resources under `scripts/resources/enemies/`:

| Element | Resource | Cleave Identity |
|---|---|---|
| `none` (Neutral) | `greatsword_enemy_stats.tres` *(exists)* | Baseline (`55 HP`, `12 dmg`, `150 kb`, `1.4s cd`, charged every 3rd attack) |
| `kim` (Metal) | `kim_greatsword_stats.tres` | Crisp/duelist (`55 HP`, `13 dmg`, `0.35s`/`0.75s` telegraph, `1.25s cd`, charged every 2nd or 3rd attack) |
| `hoa` (Fire) | `hoa_greatsword_stats.tres` | Aggressive glass-cannon (`46 HP`, `15 dmg`, `0.32s`/`0.70s` telegraph, `1.15s cd`, charged every 2nd attack) |
| `thuy` (Water) | `thuy_greatsword_stats.tres` | Flowing reach/cadence (`52 HP`, `12 dmg`, `0.40s`/`0.80s` telegraph, `1.35s cd`, charged every 3rd attack) |
| `moc` (Wood) | `moc_greatsword_stats.tres` | Durable bruiser (`68 HP`, `11 dmg`, `0.45s`/`0.85s` telegraph, `1.50s cd`, charged every 3rd attack) |
| `tho` (Earth) | `tho_greatsword_stats.tres` | Juggernaut (`80 HP`, `16 dmg`, `210 kb`, `0.55s`/`1.00s` telegraph, `1.75s cd`, charged every 3rd attack) |

- [x] Add elemental greatsword `.tres` resources (tuning `starting_armor` per element if desired, e.g. higher on `kim`/`tho`).
- [x] Register `greatsword_enemy.tscn` (neutral + elemental variants) in `SPAWN_TABLES["brawler"]` and/or a dedicated `"heavy"` / `"greatsword"` family in `composition_assignment()`.
- [x] Optionally include a greatsword variant in `REWARD_SWARM_TABLE` or `MINI_BOSS_ROTATION` (using `mini_boss_stats.tres` scaling).
- [x] Verify the neutral and elemental greatswords tint `greatsword.png` and `SlashVFX` clearly without losing charged-telegraph visibility.

Phase verification: `test_enemy_variants.gd` passes 6/6 and `test_greatsword_enemy.gd` passes 3/3 (9/9, 163 assertions in 0.432s). Also fixed `_reset_weapon_pose()` in `greatsword_enemy.gd` to reset `weapon_sprite.modulate = Color.WHITE` after windup telegraphs.

### Phase 3 — Elemental Variants for Flyers & Shooters

Reuse existing `flying_enemy.tscn`, `swooper_enemy.tscn`, `shooter_enemy.tscn`, and `shooter_enemy_still.tscn`:

- [x] Assign elements deterministically via `SPAWN_TABLES` entries (or a seeded helper keyed by `map_seed`, `cell`, and `marker_name`):
  - `flying_enemy`: `thuy`, `hoa`, `moc`
  - `swooper_enemy`: `kim`, `hoa`
  - `shooter_enemy` / `shooter_enemy_still`: `hoa`, `thuy`, `tho`, `kim`
- [x] Confirm `ElementIndicator` reads clearly on each enemy before the player commits.
- [x] Check elemental `RunePickup` / `SkillPickup` drop rates so rooms with multiple elemental enemies don't over-flood loot.

Phase verification: `test_enemy_variants.gd` passes 8/8 and `test_greatsword_enemy.gd` passes 3/3 (11/11, 201 assertions in 0.579s). Added `RUNE_DROP_CHANCE := 0.35` on `flying_enemy`, `swooper_enemy`, `shooter_enemy`, and `greatsword_enemy` (keeping `SkillPickup` drop at `0.08`).

### Phase 4 — Visual Readability & Charged Attack Feedback

- [x] Add a subtle resting tint/aura derived from `ElementIndicator.ELEMENT_COLOR` while keeping hit-flash, slow/disabled, and attack-telegraph tint priority intact.
- [x] Tint enemy projectiles (`ArrowProjectile`) and charged greatsword slash/lunge trails by `starting_element`.
- [x] Keep `AttackSignal` `"!"` high-contrast amber (normal) and magenta (charged/special).

Phase verification: `test_enemy_variants.gd` (9/9), `test_greatsword_enemy.gd` (3/3), `test_swooper_enemy.gd` (2/2), and `test_attack_signal.gd` (4/4) pass (18/18, 239 assertions in 0.655s). `ArrowProjectile._draw()` and `SlashVFX` already tint by `element`.

### Phase 5 — Element-Distinct Behaviors (Optional Follow-up)

Keep driven by `starting_element` / `EnemyStats` without new scene hierarchies:

- [x] **`hoa`:** Shorter telegraph or ember trail on charged greatsword lunge / swoop.
- [x] **`thuy`:** Faster projectile spacing or 2-shot burst on higher loops.
- [x] **`moc`:** Short slow zone or light regen on bruiser/greatsword.
- [x] **`kim`:** Higher armor and crisp fast normal/charged rhythm.
- [x] **`tho`:** Higher starting armor and heavier knockback / brief ground shake on charged greatsword swing.

Phase verification: `test_enemy_variants.gd` (10/10), `test_greatsword_enemy.gd` (3/3), `test_swooper_enemy.gd` (2/2), and `test_attack_signal.gd` (4/4) pass (19/19, 243 assertions in 0.629s).

### Phase 6 — Testing & Verification

- [x] Unit-test that all spirit and greatsword `.tres` resources load cleanly with valid `element`, `max_health > 0`, `damage > 0`, and `qi_reward > 0`.
- [x] Test deterministic `SPAWN_TABLES` coverage across seeds for all 5 elements (spirits, greatswords, flyers, shooters).
- [x] Verify elemental `GreatswordEnemy` variants preserve `starting_element` through `EnemySpawnPoint.spawn()`, tint the weapon/slash VFX, and emit normal vs. charged `"!"` signals.
- [x] Sanity-check drop rates and manually playtest a procedural run at `576×324`.
