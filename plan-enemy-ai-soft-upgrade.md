# Enemy AI Soft Upgrade

Phase 1 is implemented and verified. The remaining phases build on the
elemental roster currently present in the project.

## Goal

Make ordinary enemies notice the player from a modestly greater distance and
give elemental variants a readable, element-matched signature action that fits
their combat role. Preserve the current enemy roster, core attacks, and
counterplay; this is not a boss or combat-system overhaul.

## Current state

- `EnemyStats.aggro_range` defaults to 90 and is used by `EnemyCombatAI`,
  including the stationary `TestDummy`, chasing `PatrolDummy`, and boss
  component. `GreatswordEnemy` also uses its `EnemyStats` range.
- Other families use their own exported ranges: `ShooterEnemy` 200,
  `FlyingEnemy` 180, and `SwooperEnemy` 220.
- These AI paths already check `SteamCloud.blocks_vision`; preserve that
  occlusion rule and the existing per-frame state machines.
- `ShooterEnemy` with `can_move = false` is the stationary ranged archetype.
  It currently aims cardinal projectiles after a telegraph; it has no area
  attack.
- Enemy attacks do not have a general skill-cast system. `SkillData` and the
  player's cast path include player-specific behavior (for example loadout
  cooldowns, self buffs, and debuffs), so they should be references for
  element/theme and starting balance only, not invoked directly by enemies.
- Existing element-themed skill references include Shard Field (Kim),
  Ember Burst (Hỏa), Undertow (Thủy), Overgrowth Snare (Mộc), and Seismic
  Slam (Thổ).

## Guardrails

- Start with a modest 1.2x aggro-range tuning target per ordinary enemy
  archetype, preserving role-specific differences. For example, 90 becomes
  about 108 and 200 becomes 240; final values remain subject to playtest.
- Do not widen boss aggro as a side effect of changing shared `EnemyStats` or
  `EnemyCombatAI` defaults. Keep boss profiles explicit and unchanged unless a
  separate boss decision is made.
- Keep existing sight blocking, attack commitment, and enemy movement rules.
  A stationary enemy can notice/challenge the player from farther away but
  must not begin chasing.
- Enemy abilities use readable tells, a committed target/area after telegraph,
  independent cooldowns, and interruption/cleanup when disabled or killed.
- Keep damage and elemental effects on existing enemy-to-player combat paths.
  Do not apply player-only skill effects such as armor shred without a
  deliberate balance decision.
- Keep loot, Qi rewards, spawn weights, and room composition unchanged.

## Phases

### Phase 0 — Inventory and scope

- [x] Identify the shared and per-archetype aggro implementations and their
  current range values.
- [x] Confirm stationary shooter behavior and inspect existing element-themed
  skill resources for reusable design references.
- [x] Keep bosses, loot, and spawn composition outside the initial behavior
  change.

### Phase 1 — Wider perception

- [x] Apply the proposed 1.2x range increase to ordinary enemy archetypes,
  including resource-authored variants and script-configured ranges.
- [x] Preserve boss aggro values explicitly where `EnemyCombatAI` or
  `EnemyStats` is shared.
- [x] Keep distance and SteamCloud visibility checks in the existing AI update
  paths; do not add expensive polling or cross-room detection.
- [x] Add boundary tests for noticing, retaining/loss of aggro, sight blocked
  by SteamCloud, and stationary enemies remaining in place.

### Phase 2 — Enemy ability foundation

- [x] Add a small enemy-only ability descriptor/controller for element,
  cooldown, tell duration, target/area, damage, and control effect.
- [x] Reuse existing hitbox/projectile/AoE primitives where appropriate, while
  keeping enemy targeting and cooldown state separate from player loadouts.
- [x] Add a clear ground/area tell, then lock the aimed point for the active
  window so the attack does not track unfairly after commitment.
- [x] Reuse the existing disable/death interruption rules; ensure active
  hitboxes and telegraph VFX are cleaned up.

### Phase 3 — First role-specific abilities

- [x] Give the Thổ GreatswordEnemy a telegraphed Seismic Slam: a ground tell,
  bounded shockwave/area hit, Thổ damage, and a recovery window.
- [x] Give stationary elemental shooters a ground-targeted AoE signature that
  supplements rather than replaces their existing aimed shot.
- [x] Use element-matched enemy tuning for each active stationary-shooter
  variant: Kim shard burst, Hỏa ember burst, Thủy wave/pull, Mộc root patch
  where that variant is spawned, and Thổ tremor.
- [x] Keep enemy ability damage, radius, cooldown, and control weaker or slower
  than player versions as appropriate; the player must have time to evade.

### Phase 4 — Elemental roster coverage

- [x] Build a coverage table from the active `SPAWN_TABLES` entries and ensure
  every spawned elemental variant has at least one ability matching its
  element.
- [x] Adapt the delivery to the enemy role: heavy melee uses a committed
  close-range/ground attack, stationary ranged uses a marked area, and mobile
  ranged enemies use a bounded projectile or swoop pattern.
- [x] Share a small set of data-driven behavior templates rather than creating
  a separate AI script for every element/family pair.
- [x] Preserve neutral variants' existing attacks without granting elemental
  abilities unless explicitly authored.

### Phase 5 — Verification and tuning

- [ ] Unit-test range boundaries, boss exclusions, telegraph timing, target
  lock, cooldown, element propagation, and interruption cleanup.
- [ ] Integration-test one melee slam and each active stationary elemental AoE
  against the player hurtbox.
- [ ] Verify no cross-room aggro, no attacks through SteamCloud, and no
  stationary-enemy chase behavior.
- [ ] Playtest a procedural run at 576×324; tune aggro and ability frequency
  so wider notice feels responsive without making rooms oppressive.

## Out of scope

- Boss attack design or boss aggro changes.
- Replacing existing enemy state machines, attack patterns, or telegraph
  conventions.
- New enemy families, spawn weights, loot, Qi, or player skill balance.
- Reusing player skill casts directly on enemies.
