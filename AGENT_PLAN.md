# AGENT_PLAN.md

This is the working checklist for the project. It remains intentionally lightweight while the detailed mechanics live in [Design.md](docs/Design.md).

## Status legend

- [ ] Not started
- [ ] In progress
- [x] Complete

## Rules

- Work on one phase at a time.
- Do not mark a task complete without the relevant verification result.
- Keep design decisions and blockers in the notes section.
- Use [Design.md](docs/Design.md) as the implementation source of truth.

## Phase order

P0 â†’ P1 â†’ P2 â†’ P3 â†’ P4 â†’ P5 â†’ P6 â†’ P7 â†’ P8 â†’ P9 â†’ P10 â†’ P11 â†’ P12 â†’ P13 (Perfect Hit) â†’ P14 (Skill system) â†’ Shop & Skills Expansion (docs/plan-shop-and-skills.md) â†’ P15 (Boss Overhaul: Thá»• NgÆ°u, plan-boss.md) â†’ P16 (Skills Rework, plan-skills.md) â†’ P17 (Playstyle Upgrades, plan-upgrades.md)
P18 manual verification (plan-start-room.md) is deferred; P19 (Physics for Projectiles and Reaction Objects, plan-physics.md) is active at the user's direction. P20 (Map Generation Rework; see [P17 — Map generation rework plan.md](P17%20%E2%80%94%20Map%20generation%20rework%20plan.md)) has implementation and automated tests complete; traversal playtest remains. P21 is the in-game minimap workstream (see [plan-minimap.md](plan-minimap.md)); rendered verification fixed the off-screen panel offsets and focused viewport assertions pass.

## Playstyle Upgrades (plan-upgrades.md)

### Status
- [x] Design is drafted and tracked in `plan-upgrades.md`.
- [x] Step 1: `UpgradeManager` â€” `_playstyle_ranks`, definition table, per-read-site getters, `purchase_playstyle()`, save/restore/reset, and `playstyle_ranks_changed` signal.
- [x] Step 2: Finisher rework â€” single-step weapons count as `FINISHER` only on a charged heavy hit; update greatsword tests accordingly.
- [x] Step 3: Perfect Hit threshold upgrades (Streak, Aerial, Point-blank, Range control, Execute, Evasion) and shared `Player._effective_perfect_multiplier()` helper (1.25 floor).
- [x] Step 4: Finisher upgrade (heavy hold time scaling gated on `FINISHER` weapons).
- [x] Step 5: Control and Slow Burn helpers in `ElementalCombatant` (player-sourced scaling, rank 2 Slow Burn spread, Wildfire Overload scaling). Verified by focused effect tests and the full GUT suite (474 tests, 2,985 assertions).
- [x] Step 6: HUD cards, equipped-weapon filtering, grouped layout, purchase handling, playtest panel selector, and four-card shop with 5 Qi refresh.
- [ ] Step 7: Automated verification is green (475/475 tests, 3,000 assertions); in-game balance tuning remains.

## Start Room, Loadout Randomizer, and Tutorial Merge (plan-start-room.md)

### Status
- [x] Design is drafted and tracked in `plan-start-room.md`.
- [x] Step 1: Implement shared loadout pools and deterministic random loadout roller. Unit suite passes (226/226 tests, 2,001 assertions).
- [x] Steps 2–4: Add the loadout station, Start Room/tutorial variants, and HUD interaction. Integration suite passes (260/260 tests, 1,078 assertions).
- [x] Debug access: the F12 playtest panel can open the Start Room tutorial and set Stage 0, 1, or 2. Unit/integration suites pass.
- [x] Step 5: Add RunManager flow, room accounting, and Start Room death handling. Unit suite passes (229/229 tests, 2,009 assertions); integration suite passes (263/263 tests, 1,092 assertions).
- [x] Step 6: Persist and restore `loadout_rolled` state. Unit suite passes (230/230 tests, 2,011 assertions); integration suite passes (265/265 tests, 1,105 assertions), including rolled and legacy Start Room resume.
- [x] Step 7: Route fresh runs through the Start Room and retire the old tutorial flow.
- [x] Add focused tests, run the full suite, and reconcile docs. Full GUT suite passes (495/495 tests, 3,116 assertions).
- [ ] Manual verification: fresh/completed profiles, resume after rolling, and loop 2 bypass.

## Physics for Projectiles and Reaction Objects (plan-physics.md)

### Status
- [x] Design and implementation phases are drafted in `plan-physics.md`.
- [x] Phase 1: Fix prerequisite reaction-object ownership; move projectile and shockwave updates to physics ticks; add the `WorldMotion` foundation. Full GUT suite passes (497 tests, 3,128 assertions).
- [x] Phase 2: Add persistent projectile velocity, terrain-hit expiry, and one-way-platform pass-through. Full GUT suite passes (499 tests, 3,132 assertions).
- [x] Phase 3: Add gravity, landing, and resting behavior for reaction objects (full GUT: 505 tests, 3,151 assertions).
- [x] Phase 4: Add fragment arcs/bounces and bow effective range (full GUT: 513 tests, 3,217 assertions).
- [x] Phase 5: Tune grounded hazards and snap reaction zones to the floor (full GUT: 515 tests, 3,222 assertions).
- [x] Phase 6: Implement optional moving-platform carry (full GUT: 516 tests, 3,227 assertions).
- [x] Phase 7: Automated final verification complete (517 tests, 3,230 assertions); manual playtest per `plan-physics.md` remains.

## Skills Rework (plan-skills.md)

### Status
- [x] Design is drafted and tracked in `plan-skills.md`.
- [x] Step 1: `SkillData` fields (`is_passive`, passive effect fields); `_try_cast_skill()` skips passives.
- [x] Step 2: Passive slot on `Player` (`passive_skill`, separate swap function `swap_passive_skill`, duplicate prevention across all 3 slots, save/restore persistence).
- [x] Step 3: HUD passive slot (no key label or cooldown overlay), single-card pickup replace path, playtest panel entry.
- [x] Step 4: Passive effects â€” Barkskin (+5 armor via mitigation term, avoiding save mutation) and Throwing Blades (0.5 armor shred on weapon hit down to 50% base armor floor; melee and arrow hits; skill projectiles excluded).
- [x] Step 5: Flame Dash ram (body-sized dash hitbox, first-hit stop, 14 damage, 300 forward knockback, Há»a reaction, early-exit cleanup, Dodge Perfect Hit window).
- [x] Step 6: Zone gimmicks (Overgrowth Snare tags enemies for the existing Wildfire link chain; Shard Field shreds 0.5 armor per tick down to 50% of base armor).
- [x] Step 7: Tests and automated suite verification across all skill changes (450 tests, 2,752 assertions, 0 failures; manual balance playtest remains).
- [x] Step 8a: Add the optional passive column to Loadout Select; passives stay separate from active skill choices and carry through run hand-off. Full GUT suite passes (455 tests, 2,773 assertions).
- [ ] Step 8b: Design and add the new Má»™c and Kim active skills; deferred by the user for a later step.

## Boss Overhaul: Thá»• NgÆ°u (plan-boss.md)

### Status
- [x] Design is drafted and tracked in `plan-boss.md`.
- [x] Implement the phase split, wave windows, element swap, and arena changes.
- [x] Add the boss move set, charge/shockwave logic, and projectile behavior.
- [x] Wire wave spawns, early-clear stagger logic, and boss-death cleanup; existing rewards remain wired.
- [x] Verify the full GUT suite (420 tests, 2,608 assertions, 0 failures).
- [x] Aim rocks at elevated players with a visible trajectory tell; add warning/crumble/recovery behavior to boss-room platforms.
- [x] Move Thá»• NgÆ°u to the arena center and have it fly during each invulnerability window; verify movement in an integration test (9/9 boss tests pass).
- [x] Add element-tinted diamond ground sparks along the travelling shockwave, reusing and intensifying the plunge particle effect.
- [x] Give boss melee, charge, rock, and shockwave hits heavy-weight impact feedback; verify hit data and melee configuration.
- [x] Make Thá»• NgÆ°u intangible during passive invulnerability windows and restore body collision when the window ends.
- [x] Add element-reactive motion ribbon trail and fading afterimage shadows for the boss charge attack.
- [x] Tune and verify the boss interactively.

## Shop & Skills Expansion (docs/plan-shop-and-skills.md)

### Step 1 â€” Rune modifier assets and effect read-sites
- [x] Author starter `RuneModifierDef` `.tres` assets (`damage_pct`, `reach`, `hitbox_size`, `knockback`, `attack_speed`) under `scripts/resources/runes/modifiers/`.
- [x] Wire default catalogue loading into `RuneRoller.default()`.
- [x] Add effect read-sites in `Player._configure_hitbox_for_current_swing()` without altering raw Charge.
- [x] Verification: Unit tests in `test_rune_modifiers.gd` and `test_rune_roller.gd` pass; 308/308 total tests pass.

### Step 2 â€” Interactive exits (press F)
- [x] Rework `RoomExit` to require proximity + F press to trigger `player_entered`.
- [x] Add pickup-over-exit interaction priority.
- [x] Add unit and integration tests in `test_room_exit.gd` (5 focused tests pass).
- [ ] Full-suite verification is blocked by parse errors in existing modified `swooper_enemy.gd` and `test_dummy.gd`; focused exit tests pass.

### Step 3a â€” Shop room and station foundation
- [x] Add enemy-free `shop_room.tscn` and suppress the combat room's baseline rune drop there.
- [x] Add four categorized stations and a boss-shop scene with Stop / Go deeper exits.
- [x] Route exit kinds through `RunManager` and verify both shop scenes load and unlock correctly (3 focused tests pass).

### Step 3b â€” Category-specific offers
- [x] Generate three offers each for Weapon, Skill, and Rune stations; use the existing upgrade offers for Upgrade.
- [x] Purchase weapons and skills through priced pickups and the slot chooser; charge Qi for runes and mark purchased offers.
- [x] Keep station stock stable for the room visit and verify shop/upgrade/exit tests (33 focused tests pass, including chooser purchases and active-shop loop handoff).
- [x] Preserve the existing no-refresh decision (D19); shop offers do not reroll during a visit.

### Step 4.1 â€” Interleaved shop-room sequence
- [x] Generate normal room/shop pairs followed by the boss and final boss shop.
- [x] Keep shop rooms out of cleared-combat-room statistics; the boss shop exits handle Stop / Go deeper.
- [x] Remove room-clear and swap-key routes to the upgrade menu; only a shop station opens it.
- [x] Verify sequence, shop-menu, shop-death, and boss-shop Stop accounting with focused GUT tests (26/26 passed, 196 assertions).

### Step 7 â€” Energy system and Maid's Sweep
- [x] Add `uses_energy`/`energy_max` and `APPLY_SWEEP_BUFF` to `SkillData`; add the `SweepBuffEffect` refresh-only component (mirrors `ShieldEffect`) on `ElementalCombatant`.
- [x] Fill energy meters from player-triggered reactions involving the skill's element (duck-typed `on_reaction_caused` hook in `handle_hit`); exclude TÆ°Æ¡ng VÅ© and enemy-caused reactions; amounts 5/10/20 by tier.
- [x] Maid's Sweep cast consumes the full meter (no cooldown), forces Thá»• swings at Ã—1.4 damage, Ã—2 reach, and Ã—1.5 hitbox thickness at the hitbox-config read-site only, and skips rune alternation while active.
- [x] Persist meters across save/resume; HUD radial energy ring with a non-color full cue.
- [x] Verification: `test_maid_sweep.gd` (15 focused tests); full GUT suite 370/370 passed, 2,280 assertions, 0 failures.

## Phase status

### P0 â€” Repo hygiene and design cleanup
- [x] Remove stale resource fragments and invalid authoring leftovers.
- [x] Clean up drift between docs and implementation.
- [x] Confirm the repository is stable before gameplay work resumes.

### P1 â€” Combat stability and mitigation
- [x] Apply armor mitigation consistently in each `_apply_damage()` path.
- [x] Implement `ArmorBuffEffect` with refresh-only semantics.
- [x] Verify enemy DoT application follows the design intent.

### P2 â€” Player death timing and state transitions
- [x] Delay the player `died` signal so the tint is visible before scene transition.
- [x] Update assertions to wait on the `died` signal before checking emission state.
- [x] Verify run-manager loss tracking does not double-record outcomes.

### P3 â€” Control resistance and CC handling
- [x] Add `CCResistance` and wire it through `ElementalCombatant`.
- [x] Replace direct control-effect applications with the shared resistance chokepoints.
- [x] Configure enemy default and boss-specific CC thresholds correctly.
- [x] Verification: CC tests and related integration tests pass.

### P4 â€” Tutorial onboarding
- [x] Add the tutorial room and controller.
- [x] Implement stage progression and prompt gating.
- [x] Persist tutorial completion in `SaveManager` with an idempotent write path.
- [x] Route exits to the correct scene target.

### P5 â€” Runes, pickup swap HUD, and Charge readability

#### P5a â€” Rune data and pickup foundation
- [x] Add `RuneData`, `RuneModifierDef`, and `RuneRoller`.
- [x] Add targeted `RunePickup` behavior and `rune_pickups` grouping.
- [x] Wire room, boss, and spirit drops to full rune rolls.
- [x] Verification: focused rune tests pass.

#### P5b â€” Player slot runes and persistence
- [x] Add `weapon_rune` and `secondary_weapon_rune` to `Player`.
- [x] Add `apply_rune`, `can_apply_rune`, and slot-aware weapon swap logic.
- [x] Persist rune dictionaries in save/apply state with compatibility guards.
- [x] Verification: rune, swap, and save/load tests pass.

#### P5c â€” Pickup swap HUD, inputs, and font
- [x] Add Tab-based swap and I-based inspect flow in `InputSetup`.
- [x] Keep F direct-equip non-destructive and never overwrite valid slots.
- [x] Implement chooser cards, rune inspect pane, and Monogram theming.
- [x] Verification: overlay and pick-up prompt tests pass without signature churn.

#### P5d â€” Charge and VÅ© readability
- [x] Add `ElementalStatus.set_charge()` and the charge-change signal.
- [x] Render 1â€“3 Charge pips in `ElementIndicator`.
- [x] Add the reversed-hit popup and playtest checkpoint.
- [x] Verification: status and VÅ© reaction tests pass.

### P6 â€” Loadout selection
- [x] Add the loadout selection scene and controller.
- [x] Consume pending selections before run startup.
- [x] Enforce duplicate-weapon and duplicate-skill restrictions.
- [x] Verification: loadout tests pass.

### P7 â€” Run summary and finish flow
- [x] Add the run summary scene and summary logic.
- [x] Gate scene transitions behind a safe finish flag for testing.
- [x] Reset per-run state cleanly before new runs or resumes.
- [x] Verification: summary and run-manager tests pass.

### P8 â€” Main menu and startup scene
- [x] Move the project entry point to the menu scene.
- [x] Add the abandon/confirm flow without recording a bogus result.
- [x] Keep menu and gameplay HUD visibility consistent.
- [x] Verification: menu flow and start-run tests pass.

### P9 â€” Procedural map generation and room overhaul
- [x] Implement the 4x3 chunk-based generator and `procedural_room` flow.
- [x] Create the chunk variants and collisions/drop-through platform logic.
- [x] Verify room generation, resume, and combat integration behavior.

### P10 â€” Qi and upgrade economy
- [x] P10a â€” Add `UpgradeManager`, per-run Qi tracking, and purchase APIs.
- [x] P10a â€” Reward Qi from enemy deaths and reset it correctly at run boundaries.
- [x] P10a â€” Add reaction rank and stat-upgrade logic without mutating the resolver.
- [x] P10a follow-up â€” persist procedural map structure and restore it on resume.
- [x] Playtest infrastructure â€” debug-only panel for invincibility, regeneration, teleport, Qi grants, and purchases.
- [x] P10b â€” Implement the room-cleared upgrade menu and completed the active upgrade flow for the current phase.

### P11 â€” Final verification and closeout
- [x] Run the full GUT suite.
- [x] Confirm static diagnostics are clean.
- [x] Update [Design.md](docs/Design.md) only if the implemented contract diverges from design.
- [x] Capture blockers and decisions before the final handoff.

### P12 â€” Run optimization and economy tuning
- [x] Implement the run-optimization pass described in [P12_RUN_OPTIMIZATION_PLAN.md](docs/P12_RUN_OPTIMIZATION_PLAN.md) and keep the work aligned with [Design.md](docs/Design.md).
- [x] Fix the bug sweep in Phase 1: boss armor/charge wiring, restore-via-vitality, refresh removal, resume-order HP loss, and test hygiene.
- [x] Move Qi economy costs and purchase logic behind `UpgradeManager` API getters and spend tracking.
- [x] Open the gate and generator changes for procedural-room flow, shop dead-end placement, and normal-room transitions.
- [x] Complete P12 Phase 5 shop contents: station interaction, Restore, free rune, and two priced distinct weapon stalls; full GUT suite passes.
- [x] Implement loop persistence and scaling in Phase 6: carry upgrades/weapons/runes, scale enemy HP/damage `1 + 0.25 * (loop - 1)`.
- [x] Apply economy numbers in Phase 7: tuned Qi rewards and costs.
- [x] Add Phase 8 instrumentation: per-room delta logging in debug builds.
- [x] Phase 9 documentation reconciliation and final verification.

### P13 â€” Perfect Hit and weapon window expansion
- [x] Implement the shared Perfect Hit hit/window resolution, feedback, and dagger streak behavior.
- [x] Add the existing-weapon windows and multiplier bands without altering Charge or the reaction resolver.
- [x] Add six shop-only weapon resources, shop stock wiring, and target health getters.
- [x] Cover window behavior, multiplier handling, scattershot spread, and streak edge cases.
- [x] Verification: 269/269 GUT tests passed, 1,760 assertions, 0 failures; two expected headless warnings.

### P14 â€” Skill system expansion
- [x] Implement the skill roadmap in [SKILL_PLAN.md](SKILL_PLAN.md) after the run optimization work is stable.
- [x] Add the expanded `SkillData` schema, duplicate guards, cooldown readout, and `SkillPool` loader.
- [x] Add the new cast behaviors, HUD slot rendering, and skill roster in phase order.
- [x] Add shared element-tinted cast feedback for active skills.
- [x] Add a directional wave visual to Undertow.
- [x] Change Seismic Slam to leap before a ground impact that resolves its area effect, impact burst, and screen shake.
- [x] Verify all new skill behaviors and compatibility checks with the full GUT suite: 299/299 passed, 1,898 assertions, 0 failures.

## Active decision log

- [x] D1 â€” Weapon Might and Vitality are repeatable per-run upgrades with escalating prices.
- [x] D2 â€” `UpgradeManager` getter names are stable and the resolver remains unchanged.
- [x] D3 â€” ShopStation proximity interaction (F) replaces room-cleared Tab menu.
- [x] D4 â€” The upgrade flow remains player-owned and scoped to the current run's player state path.
- [x] D9 â€” Rune modifiers are rolled at drop time and saved with the run.
- [x] D10 â€” Runes carry 1â€“2 modifiers and weapon resources remain unduplicated.
- [x] D11 â€” Same-element Charge overwrite remains intentional and is communicated visually.
- [x] D12 â€” Weapon and skill pickup shapes stay separate and the inspect flow remains keyboard-only.
- [x] D13 â€” Runes live on player slots, not in duplicated weapon resources.
- [x] D14 â€” Monogram UI and plain DPS stay in place; hidden invalid slots remain the default.
- [x] D15 â€” Normal procedural room exit is open from the start; boss room locked until defeat.
- [x] D16 â€” Shop is placed on a guaranteed dead-end branch with an empty fallback chunk (no enemies).
- [x] D17 â€” Paid Restore card provides run sustain (30% max HP, 20 + 10/use Qi, free/no-op at full HP).
- [x] D18 â€” Loop scaling persists Qi/upgrades/runes on victory, scales stats by `1 + 0.25 * (loop - 1)`, resets on death.
- [x] D19 â€” Refresh Shop is permanently removed; multi-purchases allowed in a single visit.

## Notes and blockers

- `docs/Design.md` remains the source of truth for behavior and architecture.
- `PlaytestMode` remains debug-only and does not replace the in-run shop flow.
- P12 is fully verified and documented. No blockers remaining.
- P12 verification: 257/257 tests passed, 1,658 assertions, 0 failures, 2 expected warnings.
- P13 verification: 269/269 tests passed, 1,760 assertions, 0 failures, 2 expected warnings.
- P14 verification: 287/287 tests passed, 1,841 assertions, 0 failures, 2 expected warnings; headless shutdown emits resource leak diagnostics. Manual gameplay checkpoint remains pending.
- Latest full-suite run: 437/437 tests passed, 2,686 assertions, 0 failures. Headless output includes the expected SpriteVisual fallback error from its negative-path test and existing shutdown resource diagnostics.
- Shop & Skills Expansion Step 4.2 is implemented: shop state survives save/resume, purchases autosave, and legacy snapshots remain supported. Focused persistence tests pass (6 tests, 34 assertions).
- Shop & Skills Expansion Step 5 is implemented: reaction ranks are shown on upgrade cards, combat popups, and the HUD strip. Focused UpgradeManager, shop HUD, combat reaction, and persistence tests pass; the full suite passes.
- Shop & Skills Expansion Step 6 (Maid's Guard) is implemented. Focused shield tests pass (9 tests), including shielded bonus-damage and Overgrowth turret regressions; DoT remains unblocked.
- Shop & Skills Expansion Step 7 (Energy system and Maid's Sweep) is implemented. Focused `test_maid_sweep.gd` tests pass (15 tests); the full suite passes (370/370).
- P16 Skills Rework Steps 1â€“3 are implemented; Step 3 adds the passive HUD slot, one-card passive replacement, and playtest-panel equipping. Focused tests pass (39 tests, 148 assertions); full GUT suite passes (437 tests, 2,686 assertions).
- Shop & Skills Expansion Step 8 (Heavy Hit) is implemented; focused tests pass (6 tests, 32 assertions).
- Shop & Skills Expansion Step 9 (shielder support enemy) is implemented; focused tests pass (6 tests, 26 assertions), including a platform-edge regression and shield visual checks. Full GUT suite: 382/382 passed, 2,338 assertions, 0 failures.
- Manual playtest setup: `scenes/world/test_arena.tscn` now includes a Bow pickup and the shielder with nearby enemy allies. Retreat movement checks for ground ahead; the arena starts in a headless smoke check. Human gameplay timing/spacing feedback remains pending.

### Step 8 â€” Heavy Hit
- [x] Add per-weapon heavy settings to the bow, greatsword, and hammer; short presses remain normal swings.
- [x] Add thresholded hold/release, scaling damage and impact reach/knockback (plus bow projectile speed), and cap charge time.
- [x] Make dodge and disable cancel windup; preserve reaction Charge and non-heavy weapon behavior.
- [x] Add the weapon tell and tap-to-charge accessibility option.
- [x] Verification: focused `test_heavy_attack.gd` passes (6 tests, 32 assertions).

### Step 9 â€” Support enemies
- [x] Add `SupportAI` and authored `EnemyStats` support fields; the shielder shields the nearest unshielded enemy ally and keeps its distance from the player.
- [x] Add the shielder as a killable enemy and place it in `chunk_crossroads_v2` and the chunk builder.
- [x] Route Player and every enemy direct-hit and bonus-damage callback through the shared one-hit shield gate; absorbed hits skip damage, knockback, and reaction resolution while DoT continues to bypass shields.
- [x] Add the pulsing shield ellipse and brief lightning link VFX.

### Step 10 â€” Armor buffer support enemy
- [x] Extend `SupportAI` to find allies without an active shield or armor buff and apply the configured effect.
- [x] Add a killable armor buffer enemy with authored stats, a gold active-buff outline, and a spawn in `chunk_hallway_v2`.
- [x] Reproduce its spawn in the (now retired) chunk builder; P23 replaces that tooling with `scripts/editor_tools/scaffold_chunks.gd`, and enemy scenes/stats are assigned at runtime by the controller's composition planner.
- [ ] Verify the armor application, mitigation, refresh behavior, and room placement.

## Immediate next action

- P19 automated implementation is complete. Manual playtest remains for bow feel, Ore Surge/Boulder ground effectiveness, and chunk-drop hazards. P18 manual verification, P17 balance tuning, P16 Step 8b, and P16 Step 10 armor-buffer verification remain deferred/open.

## P20 — Map Generation Rework (P17 — Map generation rework plan.md)

### Status
- [x] Phase 0: Fix broken loading, spawn origin, vertical seams, procedural shop state, and retired chunk tooling; add focused regressions.
- [x] Phase 1: Seed layout, chunk selection, and branch rewards; persist seed, version, chunk paths, and branch state; retain legacy-save compatibility.
- [x] Phase 2: Add the chunk catalogue, exact/superset selection, extra-door sealing, and adjacent-repeat avoidance.
- [x] Phase 3: Validate chunk size, doors, spawn markers and floor support; verify within-chunk and cross-chunk traversal in the platform-gap model (playtest pending).
- [x] Phase 4: Add deterministic enemy-family spawn tables and tests for combat-cell population and distance pacing.
- [x] Phase 5: Add horizontal straight, vertical shaft, and four corner mask variants; keep 4x3 after reviewing the gate results.
- [ ] Manual playtest: confirm authored traversal and vertical seams; mirrored editor-tool variants remain a follow-up.
## P21 — In-game Minimap (plan-minimap.md)

### Status
- [x] Phase 1: Add a read-only map snapshot and player-to-cell conversion.
- [x] Phase 2: Build a compact, top-right minimap widget with connections and role markers.
- [x] Phase 3: Connect widget visibility and updates to the current procedural room and HUD lifecycle.
- [x] Phase 4: Add focused tests and tune readability at the configured viewport scale.
- Focused verification: minimap unit and integration suites pass 9/9 tests (59 assertions); `test_map_generator_snapshot.gd` passes 16/16 tests (15,638 assertions). Full GUT previously had four unrelated failures: three persistence tests cannot write `user://` in the sandbox and one scattershot weapon-stat expectation fails.

## P22 — Minimap Remake (plan-minimap-remake.md)

### Status
- [x] Phase 0: track visited cells per procedural room without save persistence; snapshots contain only visited cells and copied exits (7 unit tests / 51 assertions; 3 HUD integration tests / 17 assertions).
- [x] Remake the minimap as a compact visited-room graph with exits and a player marker; hide unexplored rooms and raise the panel to 12 px from the top.
- [x] Verify the rendered panel and focused/full test suites at the configured viewport scale (`576×324`, `2×` window scale; tuned exit stubs; `test_minimap.gd` 8/8, `test_minimap_hud.gd` 4/4; full GUT suite 540/541 with only unrelated `test_weapon_stats.gd::test_scattershot_resource_has_five_projectiles_across_thirty_degree_cone` failing).

## P23 — Chunk Diversity + Role-Aware Enemy Composition

### Status
- [x] Replace the retired `scripts/editor_tools/build_chunks.gd` with a write-new-only scaffolder (`chunk_scaffold.gd` + `scaffold_chunks.gd`): five seeded layout archetypes (staggered steps, central pillar, twin towers, sunken pit, zigzag climb), pure in-memory builders, self-contained door-contract validation, and a saved-text patch step that persists `EnemySpawnPoint` scripts and `spawn_role` (autoload-dependent scripts cannot compile under `-s` tools, so packed scenes are patched after save).
- [x] Scaffold and catalogue a second authored variant for every previously single-variant mask: vertical (5), dead-end up (1) / down (4) for reward-branch variety, all four corners (3/6/9/12), both junctions (7/13), and drop (14). Every mask except start (2) and finish (8) now has ≥2 exact catalogue entries; all multi-variant weights are evened to 1 so variants alternate.
- [x] Rework `ProceduralRoomController` population into a two-phase, geometry-aware planner: markers are culled per existing rules (start/finish/reward roles, door clearance), grouped per chunk, then assigned families deterministically via `composition_assignment` — air markers always flyers, platform markers lean shooter, ground markers alternate brawler/spirit, vertical-door chunks guarantee a flyer quota, and support stays capped at one marker gated to path distance ≥ 1. `SPAWN_TABLES` determinism, budget pacing (`regular_enemy_budget`), loop scaling, and door clearance are unchanged.
- [x] Rotate the mini-boss reward branch among armor buffer, shielder, and stat-loaded test dummy using the new scaled `scripts/resources/enemies/mini_boss_stats.tres` (tier ELITE, 90 HP, 20 Qi), seeded by the persisted map seed; chest runs and the empty shop fallback are untouched, and `map_structure` v1 keeps loading (a legacy payload test proves saved `chunk_path` assignments never reshuffle).
- [x] Restore the Training Bow's documented `effective_range = 180.0` in `scripts/resources/weapons/training_bow.tres`; the missing line was the one pre-existing red test (`test_scattershot_resource_has_five_projectiles_across_thirty_degree_cone`) and is unrelated to map generation.
- [x] Verification: new `test/unit/test_chunk_diversity.gd` passes 6/6 (scaffold validation + door connectivity for every mask × archetype, catalogue variant counts, 100-seed variant-share balance < 80%, composition-planner rules, mini-boss rotation determinism/resources, legacy v1 snapshot load); `test_map_generator_snapshot.gd` passes 16/16 including the 1000-seed authored-chunk sweeps; full GUT suite passes 547/547 tests across 79 scripts with 0 failures.
- [ ] Manual playtest: confirm v2 chunk variety in-editor, hand-tune any scaffolded layout that feels off, and check mini-boss rotation pacing against the reward loop.
