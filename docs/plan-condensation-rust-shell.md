# P23 — Condensation Favor-Kim: Rust Shell Rework

Replace only Condensation's Rank 2 Kim-favor Rusted Chunk with a temporary
rust shell that locks the reacting enemy. Keep the base Condensation reaction,
the Thủy-favor Tidal Wave, and other reaction favors unchanged.

## Agreed behavior

- On a successful Condensation reaction with Rank 2 Kim favor, encase the
  directly reacting enemy in a rust shell.
- The shell disables the enemy while active. It has its own HP scaled from the
  captured enemy's max HP.
- While encased, the enemy gains temporary armor and continues taking reduced
  incoming damage. External hits also damage the shell.
- If external damage depletes shell HP, the enemy is released and takes a
  one-time burst of damage.
- If the shell timer expires, release the enemy without burst damage.
- Scale shell duration using enemy max HP and existing `CCResistance`: higher
  max HP increases duration; stronger/recent control resistance reduces it.
  Respect a zero resistance multiplier rather than bypassing control immunity.
- Apply the control-resistance diminishing-returns charge once per shell
  application. Remove the shell's temporary armor on either release path.

## Proposed tuning model

Treat these as starting values for implementation and playtesting, not final
balance:

- Shell HP: `enemy_max_health * 0.25`, clamped to `8–40`.
- Base duration: `3.0s`; multiply by a bounded max-HP factor and the existing
  control-resistance multiplier, then clamp the result to `0.6–4.0s`.
- Temporary armor: `+20` while the shell is active, applied as shell-owned
  mitigation rather than a refresh-only armor buff.
- Break burst: `40%` of shell max HP, capped at `10%` of enemy max HP.
- Keep both HP and duration bounded so ordinary enemies remain interactable
  and high-health enemies cannot be locked indefinitely. Adjust after testing
  against low-HP, high-HP, high-armor, CC-resistant, and boss targets.

## Scope and compatibility

- Replace the Rank 2 Kim-favor spawn in `ElementalCombatant.handle_hit`; the
  old Rusted Chunk pickup/armor-buff behavior is no longer part of this favor.
- Keep the new shell effect on the existing `ElementalCombatant` composition
  so all supported enemy families share one lifecycle and damage policy.
- Keep ordinary enemy damage flowing through existing mitigation and health
  handling. Feed the shell the same external hit and resolve its HP separately;
  shell break adds one bonus hit to the released enemy.
- Use the existing disable/control lifecycle and `CCResistance`; avoid a second
  independent CC tracker or duplicate resistance consumption.
- Expiry and break must both clear the shell state, temporary armor, visuals,
  and lock exactly once. Expiry never emits burst damage.
- Do not change Thủy-favor's Tidal Wave, Rank 1/normal Condensation, other
  reaction favors, or the Rusted Chunk behavior for any unrelated caller.

## Phases

### Phase 0 — Confirm integration seams

- [x] Trace the supported enemy families' common `ElementalCombatant`, damage,
  health, and disable paths; identify any actors that cannot use the shared
  shell lifecycle. Combatants expose `ElementalCombatant`; direct Hitbox hits
  arrive through `Hurtbox.take_hit`, and reaction bursts arrive through
  `bonus_damage_dealt`. Enemy movement generally checks `is_disabled()`;
  `EnemyCombatAI.update()` needs an explicit disabled-state interruption.
- [x] Choose the initial max-HP normalization/reference point and validate the
  proposed clamps against current enemy and boss stats. Use 50 HP as the
  duration reference, with `clamp(max_health / 50, 0.75, 1.5)`. Current enemy
  stats span roughly 10–90 HP, with bosses at 700 HP; shell HP and duration
  clamps bound both ends.
- [x] Define how the shell hit side-channel receives damage without causing a
  hit to damage the shell twice or bypassing existing enemy mitigation.
  `Hurtbox.take_hit` forwards direct Hitbox damage once; the combatant's own
  `bonus_damage_dealt` signal forwards reaction-burst damage once. Damage
  remains mitigated and applied by the owner's existing health handler.

### Phase 1 — Add shared Rust Shell state

- [x] Implement a focused shell effect with `apply`, `tick`, `damage`,
  `release_expired`, and `break_shell` lifecycle operations.
- [x] Store captured owner/source, shell HP, remaining duration, and temporary
  armor in the effect; make terminal transitions idempotent.
- [x] Consume control resistance once when applying; skip capture when the
  resulting multiplier is zero. Condensation's existing slow application
  returns the consumed diminishing-returns multiplier for the shell to reuse.
- [x] Integrate shell ticking and armor contribution with `ElementalCombatant`
  and its existing damage-mitigation path.

### Phase 2 — Replace the Kim-favor reaction result

- [x] Swap the Rusted Chunk spawn for shell application only in the
  Condensation Rank 2 Kim-favor branch.
- [x] Capture only the directly reacting target; do not turn this into an AoE
  or alter other Rank 2 branches.
- [x] Add readable rust-shell visuals and a clear visual distinction between
  an active shell, shell break, and natural expiry.
- [x] On shell break, release the enemy and emit one bounded burst hit; on
  expiry, release without damage.

### Phase 3 — Focused verification and balance

- [x] Unit-test shell HP scaling/clamps, duration scaling, resistance rejection,
  temporary armor, and idempotent cleanup.
- [x] Integration-test Rank 2 Kim favor capture, disabled state, reduced
  incoming damage, external shell damage, break burst, and no-burst expiry.
- [x] Verify ordinary Condensation, Thủy favor, Rank 1, non-player reactions,
  CC-resistant targets, and existing damage/health bars retain their behavior.
- [x] Run focused GUT tests and the full suite; all 597 tests pass.
- [x] Manually tune on low-HP, tanky, and boss enemies.

## Completion gate

- [x] Focused tests pass with no duplicate burst or lingering armor/disable.
- [x] Natural expiry releases with zero burst; shell break releases with one
  burst and no persistent shell state.
- [x] Manual playtest confirms shell HP and duration scale legibly without
  creating a long lock or an excessive damage spike.
