# Current Implementation Plan

Source of truth: [Design.md](docs/Design.md). Execution order and repository rules are tracked in [AGENT_PLAN.md](AGENT_PLAN.md). The completed shop-and-skills work is detailed in [plan-shop-and-skills.md](docs/plan-shop-and-skills.md). The boss overhaul plan is detailed in [plan-boss.md](plan-boss.md). The active skills rework plan is detailed in [plan-skills.md](plan-skills.md). The playstyle upgrades plan is detailed in [plan-upgrades.md](plan-upgrades.md). The Start Room, loadout randomizer, and tutorial merge are detailed in [plan-start-room.md](plan-start-room.md). Projectile and reaction-object physics are planned in [plan-physics.md](plan-physics.md). Map generation rework is tracked in [P17 — Map generation rework plan.md](P17%20%E2%80%94%20Map%20generation%20rework%20plan.md) (P20).

The moving-platform carry follow-up is documented in [plan-moving-platform-carry.md](plan-moving-platform-carry.md). The reward branch upgrade is tracked in [plan-reward-branch.md](plan-reward-branch.md).
The Condensation favor-Kim rework is planned in [plan-condensation-rust-shell.md](plan-condensation-rust-shell.md).
The minimap visual follow-up is planned in [plan-minimap-visual-revamp.md](plan-minimap-visual-revamp.md).
The enemy perception and elemental-ability follow-up is tracked in [plan-enemy-ai-soft-upgrade.md](plan-enemy-ai-soft-upgrade.md).

## Phase status

- [x] P0 — Repo hygiene and design cleanup
- [x] P1 — Combat stability and mitigation
- [x] P2 — Player death timing and state transitions
- [x] P3 — Control resistance and CC handling
- [x] P4 — Tutorial onboarding
- [x] P5 — Runes, pickup swap HUD, and Charge readability
- [x] P6 — Loadout selection
- [x] P7 — Run summary and finish flow
- [x] P8 — Main menu and startup flow
- [x] P9 — Procedural map generation and room overhaul
- [x] P10a — Qi economy and upgrade-manager foundations
- [x] P10b — Room-cleared upgrade menu, input flow, and remaining effect hooks
- [x] P11 — Final verification and documentation closeout
- [x] P12 — Run optimization and economy tuning (Phases 1–9 complete)
- [x] P13 — Perfect Hit and weapon window expansion
- [x] P14 — Skill system expansion (automated verification complete; interactive playtest checkpoint pending)
- [x] P15 — Boss Overhaul: Thổ Ngưu (automated verification complete; interactive tuning remains; see [plan-boss.md](plan-boss.md))
- [x] P16 — Skills Rework: passive slot, Flame Dash ram, unique signatures (see [plan-skills.md](plan-skills.md))
- [x] P17 — Playstyle Upgrades: 9 playstyle upgrades, Finisher rework, shop card filtering (see [plan-upgrades.md](plan-upgrades.md))
- [x] P18 — Start Room, Loadout Randomizer, and Tutorial Merge — automated implementation complete; manual verification remains (see [plan-start-room.md](plan-start-room.md); supersedes P4 tutorial onboarding)
- [x] P19 — Physics for Projectiles and Reaction Objects — automated implementation and verification complete; manual playtest remains (see [plan-physics.md](plan-physics.md))
- [ ] P20 — Map Generation Rework — Phases 0–2 complete; validation, pacing tests, and authored shape coverage remain (see [P17 — Map generation rework plan.md](P17%20%E2%80%94%20Map%20generation%20rework%20plan.md))
- [x] P21 — Moving Platform Carry Follow-up — physics-synchronized one-way platforms carry `CharacterBody2D` actors; reaction-object carry and collapse behavior verified.
- [ ] P22 — Reward Branch Upgrade — Phase 0 complete; seeded reward data validation is implemented, Phase 1 persistence is next (see [plan-reward-branch.md](plan-reward-branch.md))
- [x] P23 — Condensation Favor-Kim Rust Shell Rework — implementation and automated verification complete; in-game balance pass remains (see [plan-condensation-rust-shell.md](plan-condensation-rust-shell.md))
- [ ] P24 — Enemy AI Soft Upgrade — Phases 1–4 perception and elemental-ability coverage are implemented and verified; combat-path and safety/tuning checks remain (see [plan-enemy-ai-soft-upgrade.md](plan-enemy-ai-soft-upgrade.md))

## Verified current state

- `CCResistance` is implemented and wired through `ElementalCombatant`.
- `UpgradeManager` owns per-run Qi, upgrade rank curves, and spend tracking; safe getters `weapon_might_cost()` and `vitality_cost()` eliminate duplicate logic.
- Procedural room exits are open from the start (`exit.locked = false`, Dead Cells style); boss room remains locked until defeat.
- Procedural map generation has a seeded layout, export-safe chunk catalogue, superset door sealing, and a persisted mini-boss/chest reward branch; the fixed ShopRoom sequence remains unchanged.
- Moving-platform follow-up: `OneWayPlatform` is an `AnimatableBody2D` synchronized to physics, and `chunk_drop`'s animation uses physics callbacks. Platform carry/collapse integration tests passed; the full GUT suite passed (551/551) at completion.
- Reward branch Phase 0: typed reward kinds/states, deterministic 50/30/10/10 outcome roll, and validation for serialized Qi/rune/claim data are implemented; the unit suite passes (259/259). Save-state integration is the next phase.
- P23 replaces Condensation's Rank 2 Kim-favor Rusted Chunk with a timed, HP-scaled Rust Shell: +20 armor while captured, shell HP at 25% of target max HP (clamped 8–40), resistance-scaled duration (0.6–4.0s), and a bounded break burst. Shell expiry releases without a burst. Full GUT suite: 597/597; in-game balance playtest remains.
- P24 Phase 1 widens ordinary-enemy aggro ranges by 20% without changing boss profiles or SteamCloud occlusion; boundary and stationary-enemy tests pass (6/6).
- P24 Phase 2 adds an enemy-only ability descriptor/controller with element-tinted area tells, a target position committed at tell end, cooldowns, control-effect hooks, and interruption cleanup; focused tests pass (3/3).
- P24 Phase 3 adds Thổ Greatsword's committed Seismic Slam and element-tuned stationary-shooter ground AoEs; targeted signature-attack and existing greatsword tests pass.
- P24 Phase 4 gives every elemental variant in the active spawn tables a matching role-based signature ability through shared area/projectile templates; neutral variants remain unchanged and the roster-coverage test passes.
- Shop contains `ShopStation` (F interaction opens card menu), 30% max HP Restore option (`20 + 10 * uses`, no-op/free at full HP), a free baseline weapon rune, and two distinct priced weapon stalls (Light: 35, Medium: 45, Heavy: 55 Qi).
- Refresh Shop fee is removed; continuous multi-purchases are supported in a single shop visit.
- Loop persistence and scaling: `RunManager` tracks loops (`loop`); winning runs carry Qi, upgrades, held weapons, and equipped runes (`pending_weapon_rune`, `pending_secondary_weapon_rune`); enemy and boss HP and damage scale by `1.0 + 0.25 * (loop - 1)` via `EnemySpawnPoint.spawn()`; death resets to loop 1.
- Tuned Qi economy: Normal brawler 5 Qi, Elemental spirit 8 Qi (Kim Spirit HP tuned to 50), Flying/Shooter/Swooper 3 Qi, Boss 30 Qi; Weapon Might and Vitality cost `20 + 12 * rank`; Sinh/Khắc Rank 1 costs 25 Qi, Rank 2 costs 55 Qi.
- Instrumentation: `[RUNLOG] loop=%d room=%d time=%.1f hp=%d->%d qi_earned=%d qi_spent=%d` logs delta metrics per completed room in debug builds.
- Documentation fully reconciled across `docs/Design.md`, `plan.md`, `AGENT_PLAN.md`, `plan-elemental_roguelike.md`, and `README.md`.
- Perfect Hit windows now resolve for the existing and six shop-only weapons; the weapon card displays each window and perfect hits preserve Charge and reaction inputs.
- P13 GUT verification: 269 tests passed, 1,760 assertions, 0 failures; 2 expected headless warnings.
- P14 adds ten skills (15 total), five cast behaviors, cooldown HUD, duplicate prevention, a shared element-tinted cast burst, a directional water wave for Undertow, Seismic Slam's jump-and-ground-impact attack with screen shake, a 60 Qi shop stall, and matching-element spirit/boss drops.
- P14 GUT verification: 299 tests passed, 1,898 assertions, 0 failures; existing headless diagnostics remain.
- P15 automated implementation adds Thổ Ngưu's phase swap, three clamped wave thresholds, passive/invulnerable windows, room wave spawning and cleanup, rock/charge/shockwave attacks, and HUD ticks/countdown. During invulnerability, the boss moves to the arena center, flies to a hover position, and is intangible. Rock aims in 2D with a trajectory tell; all boss attacks use heavy hit feedback; shockwaves pierce each target once and emit intensified, element-tinted diamond sparks along the ground; boss-room platforms warn, crumble on the player's timer, then recover. Full GUT suite: 419 tests, 2,596 assertions, 0 failures; interactive playtest remains.
- In-run pause menu: Esc pauses gameplay and displays both equipped weapon and skill slots; Continue resumes, while Save and Exit persists a resumable snapshot and returns to the main menu. Save failures keep the pause menu open.
- P16 Skills Rework Steps 1–3 are implemented: passive data/slot persistence, the HUD passive slot, single-card passive replacement, and playtest-panel equipping.
- P16 Step 4 is implemented: Barkskin adds +5 armor through mitigation without changing saved armor; Throwing Blades shreds 0.5 armor on melee and arrow hits to a 50% base-armor floor, while skill projectiles do not shred. Full GUT suite: 443 tests, 2,697 assertions, 0 failures.
- P16 Step 5 is implemented: Flame Dash rams using a temporary body-sized hitbox, deals 14 damage with 300 forward knockback and the normal Hỏa reaction/charge pipeline, and stops on the first enemy hit (including shielded targets). Misses complete the dash; early stops clean up the hitbox, i-frames and afterimages and retain the Dodge Perfect Hit window. Full GUT suite: 447 tests, 2,736 assertions, 0 failures.
- P16 Step 6 is implemented: Overgrowth Snare tags enemies inside its zone for the existing Wildfire link chain; Shard Field shreds 0.5 armor per tick down to half of base armor. Existing reaction zones retain their prior behavior. Full GUT suite: 450 tests, 2,752 assertions, 0 failures.
- P16 Step 7 test gate is complete: passive slot/effects, Flame Dash, and zone gimmicks have focused automated coverage; full GUT suite passes (450 tests across 68 scripts, 2,752 assertions, 0 failures). Manual balance playtest remains.
- Step 7 energy system and Maid's Sweep: each energy-gated skill has a per-skill meter filled only by player-triggered reactions involving its element (Vũ and enemy-caused reactions excluded; 5/10/20 by tier); Maid's Sweep consumes the full meter to apply a refresh-only Thổ weapon buff (×1.4 damage, ×1.5 reach/hitbox, ~15s) read only at the hitbox-config site, never on raw Charge. Meters persist across save/resume; the HUD shows a radial energy ring with a non-color full cue.
- Step 8 Heavy Hit adds capped hold-and-release attacks for bow, greatsword, and hammer. Step 9 adds a shielder support enemy, shared one-hit shield handling, and a chunk spawn point.
- P17 Step 1 is implemented: `UpgradeManager` owns `_playstyle_ranks`, `PLAYSTYLE_DEFS` (all 9 upgrades), neutral rank-0 getters, `purchase_playstyle()`, `is_playstyle_offered_for_weapons()`, `effective_perfect_multiplier()` (1.25 floor), save/restore/reset, and `playstyle_ranks_changed`. Focused `test_upgrade_manager.gd` passes (20/20); full GUT suite passes (461 tests across 69 scripts, 2,879 assertions, 0 failures).
- P17 Step 2 (Finisher rework) is implemented: `Player._configure_hitbox_for_current_swing()` requires `_heavy_charged` for single-step `FINISHER` weapons while multi-step weapons keep last-step behavior. Focused `test_heavy_attack.gd` passes (8/8); full GUT suite passes (463 tests across 69 scripts, 2,888 assertions, 0 failures).
- P17 Step 3 is implemented: wired Streak, Aerial (including airborne grace and keeping raw Charge plunge threshold at 0.6), Point-blank, Range control (both `Hitbox` and `ArrowProjectile`), Execute, Evasion (window, i-frames, and dodge cooldown), and `Player._effective_perfect_multiplier()` (1.25 floor) across melee, arrows, and plunge; enemy hitboxes remain isolated. Focused `test_playstyle_perfect_upgrades.gd` passes (5/5); full GUT suite passes (469 tests across 70 scripts, 2,951 assertions, 0 failures).
- P17 Step 4 is implemented: Finisher upgrade scales `heavy_threshold` and `heavy_max_hold` via `Player._effective_heavy_timings()` strictly for `PerfectCondition.FINISHER` weapons (Bow and Hammer remain unchanged), and charging windup starts at the weapon's opening swing angle (`_step_start_rotation()`). Focused `test_heavy_attack.gd` passes (10/10); full GUT suite passes (470 tests across 70 scripts, 2,967 assertions, 0 failures).
- P19 Phase 4 is implemented: Ore Surge and Boulder fragments launch in an upward-biased random arc (`Projectile.upward_burst()`), use `gravity_scale = 0.4` with single terrain bounce (`velocity × 0.4`), and drop Caltrops on expiry only when enabled; `WeaponStats.effective_range` (`180` on Training Bow, `70` on Repeating Crossbow, scaled by heavy shot speed) drives past-range gravity, arrow rotation along velocity, linear damage falloff to `0.4` over `50 px`, and `LONG_RANGE` Perfect Hit cutoff while keeping element/Charge intact. Full GUT suite passes (513 tests across 76 scripts, 3,217 assertions, 0 failures).

## Verification gate

- [x] Full GUT suite: 291/291 tests passed, 1,845 assertions, 0 failures.
- [x] Boss phase transitions, armor/charge wiring, and stats verified.
- [x] Loop scaling and persistence verified with dedicated unit tests.
- [x] Final docs/Design.md reconciliation complete.

## Exact next item

- P22 — Reward Branch Upgrade ([plan-reward-branch.md](plan-reward-branch.md)): Phase 0 is complete; next implement Phase 1, rolling and persisting reward outcomes and payloads. P20 map-validation tasks and P19 manual playtest remain tracked separately.

## Deferred work

- P17 — Playstyle Upgrades: implementation and automated verification are complete; in-game balance tuning remains.
- P18 — Start Room, Loadout Randomizer, and Tutorial Merge: implementation, full automated suite, and docs are complete; manual verification remains deferred in [plan-start-room.md](plan-start-room.md).
- P19 — Physics for Projectiles and Reaction Objects: implementation is in progress in [plan-physics.md](plan-physics.md).
- P21 — Moving Platform Carry Follow-up: implementation and automated verification are complete; manual playtest remains.
- P22 — Reward Branch Upgrade: Phase 0 is complete; continue with Phase 1 in [plan-reward-branch.md](plan-reward-branch.md).
- P23 — Condensation Favor-Kim Rust Shell Rework: implementation and automated tests are complete; manual balance playtest remains in [plan-condensation-rust-shell.md](plan-condensation-rust-shell.md).
- Minimap Visual Revamp: implementation and automated verification are complete; rendered contrast check remains (see [plan-minimap-visual-revamp.md](plan-minimap-visual-revamp.md)).
- Enemy AI Soft Upgrade: Phases 1–4 are verified; combat-path coverage, visibility safeguards, and final tuning remain (see [plan-enemy-ai-soft-upgrade.md](plan-enemy-ai-soft-upgrade.md)).

- P16 — Skills Rework: design and add the 2 new actives (Mộc/Kim); loadout passive column is implemented. Balance playtest remains.
- P15 — Boss Overhaul: Thổ Ngưu automated build order complete; interactive pass for attack timing, jumpability, and wave/support spacing remains.
- P14 implementation and test-arena playtest tooling are complete; finish the recorded interactive checkpoint before gameplay balance tuning.
- Shop and Skills Expansion: Steps 1–3, Step 4.1 (interleaved room/shop run sequence), Step 4.2 (shop-state persistence), Step 5 (reaction-upgrade visual clues), Step 6 (Maid's Guard one-hit shield), and Step 7 (energy system and Maid's Sweep) are implemented.
- Shop & Skills Expansion Steps 8–9 (Heavy Hit and the shielder support enemy) are implemented. Step 9 focused tests pass (6 tests, 22 assertions), including the cliff-edge regression.
- Shop & Skills Expansion Step 5 (reaction-upgrade visual clues) is implemented. Its focused UpgradeManager, shop HUD, combat reaction, and run-persistence tests pass. At Step 5 completion, the suite had 340/340 tests and 2,109 assertions; the SpriteVisual fallback error is expected by its negative-path test.
- Step 6 (Maid's Guard) passes 7 focused tests with 27 assertions. Latest full suite: 355/355 tests, 2,236 assertions, 0 failures.
- Shop & Skills Expansion Step 3 adds hand-authored shop and boss-shop rooms, categorized stations, category-specific offers and slot-chooser purchases. Focused shop, upgrade-menu, exit, and active-shop loop-handoff tests pass (33 tests, 163 assertions); per-visit offers remain fixed under D19's no-refresh decision.
- Refine the tutorial room's layout and presentation in a later pass.
- Retired unused hand-placed normal-room scenes; procedural rooms remain the active run path.

## Key verification record

- Full suite command: `& "E:\game-engine\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe" --headless --path "E:\FYP\elemental_roguelike\elemental_roguelike" -s addons/gut/gut_cmdln.gd -gdir=res://test -ginclude_subdirs -gexit`
- Latest full suite: 437 tests passed, 2,686 assertions, 0 failures. The SpriteVisual fallback error is expected by its negative-path test; headless shutdown reports existing resource diagnostics.
- P13 result: 269 passing tests, 1,756 assertions, 0 failures. Two expected headless warnings remain.
- Static analysis: clean across all workspace files.
