# Plan: Audit Enemy Attacks for Unavoidable Casts

## Goal

Check every enemy ability and attack for a practical player response after its first clear tell. For any attack with no reliable counterplay, choose the smallest pattern change that makes it readable and avoidable while preserving its combat role.

This audit covers enemy attacks and abilities. Enemies use their own attack state machines and `EnemyAbilityController`; player `SkillData` cast behavior is not part of this pass.

## Existing systems to inspect

- `EnemyCombatAI` drives normal melee telegraphs and active hitboxes using each `EnemyStats` timing.
- `ShooterEnemy`, `FlyingEnemy`, `SwooperEnemy`, and `GreatswordEnemy` have role-specific telegraphs and attack movement.
- `EnemyAbilityController` handles stationary/mobile signature abilities, ground tells, committed areas, and projectiles.
- `BossAttackController` handles the boss charge lane, rock aim line, and shockwave tell.
- `AttackSignal` adds the brief `!` cue; it is supplemental feedback and should not be the only way a dangerous hitbox is communicated.
- Elemental slow/disable effects, SteamCloud vision blocking, walls, platforms, and other enemies can change whether the player can use a response.

## What counts as unavoidable

Mark an attack as unavoidable when the player has no reliable action after the first actionable cue to avoid its damage in an ordinary play state. Check more than the nominal telegraph duration:

- Was the tell visible and distinct from other effects?
- Did the tell communicate the actual danger shape, direction, and timing?
- Did the attack continue tracking after the player could reasonably react?
- Could normal movement, jump, dash, wall movement, attack interrupt, or a defensive resource create a safe position in time?
- Did the active hitbox extend beyond the visible tell or last after the safe window closed?
- Did a wall, platform edge, forced slow, previous hitstun, or overlapping attack remove every response?

A hard-to-avoid attack is not automatically unfair. Record intended trade-offs such as spending dash, giving up an attack, or choosing a safer position before the tell. A response should be feasible and communicated, not free.

## Audit procedure

1. **Inventory the roster.** List each active enemy and boss attack by source, attack type, element, trigger range, telegraph, active duration, hit shape, damage/control effect, tracking rule, and recovery.
2. **Trace the commitment point.** For each attack, record when aim or target position becomes fixed, whether it changes during the tell, and whether movement can still redirect it after release.
3. **Compare tell to danger.** Capture the telegraph and active hitbox/projectile path at the same scale. Check that the warning boundary, direction, and impact timing match what can hurt the player.
4. **Measure the response window.** From the first reliable cue, estimate how far the player can move or act before impact. Compare that with attack radius, projectile speed, charge speed, active duration, and required dodge distance.
5. **Playtest boundary situations.** Check close and far range, grounded and airborne states, near walls/platform edges, slowed or recovering from hitstun, and with a second enemy attack overlapping. Include both a normal run and a low-mobility setup.
6. **Classify each attack.** Use `Fair`, `Borderline`, or `Unavoidable`, with a short reason and the scenario that produced the result. Do not label an attack unavoidable from its timing value alone.
7. **Choose an alternative only for failed cases.** Select the smallest targeted change from the response table below, then replay the same scenarios.

## High-priority screening candidates

These are audit priorities, not confirmed problems:

- Short normal melee tells in `EnemyStats`, including values around 0.30–0.35 seconds. Check whether the hitbox range and owner movement leave a reachable escape route.
- Scripted shooter, flyer, and swooper attacks with roughly 0.4–0.5 second cues. Check aim locking, movement during wind-up, and projectile travel time.
- Greatsword normal/charged swings and the enemy ability slam. Check whether the visible wind-up length and attack area match the player-facing tell.
- Ground-targeted abilities whose marker follows the player until release. Confirm that the marker remains legible and that the final lock gives enough time to leave the committed area.
- Boss charge, rock, and shockwave attacks. Check lane/aim tells, attack travel, arena boundaries, and whether one attack can cover every safe route.
- Slow/control attacks followed by another enemy's hit. Confirm that the control effect does not leave the player with no response to a follow-up.

## Alternative patterns

| Failure found | Candidate alternative |
| --- | --- |
| Tell is too short or visually easy to miss | Lengthen the tell, make its shape higher contrast, or add a clear directional cue. Keep `AttackSignal` secondary to an attack-specific tell. |
| Area tracks until impact and leaves no escape | Lock the impact position earlier, reduce the radius, or leave a visible safe lane. Avoid tracking after the player has committed to an evade. |
| Projectile arrives before the player can respond | Reduce speed, add a readable travel path, narrow its hit radius, or add a defendable interaction such as terrain cover. |
| Charge covers the whole reachable lane | Telegraph and lock the lane, cap its distance, add a lane break/safe pocket, or give the charge a clear recovery window. |
| Several attacks close every route | Stagger attack timing, reduce simultaneous area coverage, or reserve one safe route. |
| Control effect makes the follow-up unavoidable | Lower control duration/strength, create a protected recovery beat, or prevent the follow-up from triggering immediately. |
| Tell communicates timing but not hit geometry | Make the telegraph match the active hitbox and keep it visible through the hit's start. |

## Result record

Create one row per attack with these fields:

`Enemy / attack | delivery | tell and first cue | commitment point | hit shape and timing | response available | tested edge case | verdict | chosen alternative`

Keep screenshots or short clips for borderline/unavoidable cases so tuning decisions can be reviewed later.

## Completion criteria

- Every active normal, signature, and boss attack has a recorded verdict.
- Each `Unavoidable` case has a specific alternative and passes the same scenario that exposed it after the change.
- Every attack has at least one feasible, visible response in ordinary play; intended resource costs and punish windows are recorded.
- The player can distinguish nearby attack tells during common multi-enemy encounters.
- Enemy damage, elemental/control effects, and difficulty remain appropriate to the enemy role.
- Existing SteamCloud interruption rules and attack cleanup on disable/death remain intact.

## Audit run: 2026-12-29

### Scope and test evidence

- Reviewed the normal melee, shooter, flyer, swooper, greatsword, signature-ability, and boss attack paths and their timing resources.
- Ran the focused GUT enemy suite: 9 scripts, 58 tests, 549 assertions; all passed. This covers attack/tell state behavior, target locking, hit delivery, enemy variants, and perception. It does not prove that every attack can be escaped in live play.
- Ran the full GUT suite: 610/615 tests passed. The five failures are outside enemy counterplay: two `test_player_skill_charge` cases load the currently absent `runed_greatsword.tres`, and three save/pause cases cannot write their `user://` save file in this environment.
- No live input playtest was available in this headless pass, so `Borderline` findings below need a room playtest before they can be promoted to confirmed failures.

### Findings

| Attack family | Result | Evidence and potential alternative |
| --- | --- | --- |
| Normal `EnemyCombatAI` melee | Fair, with short-tell risk | The shortest authored normal tell is 0.30 seconds. The attack signal communicates timing, and the centered hitbox is active for a short window. Check the fastest variants in a crowded room; if the cue is lost, add a visible attack pose or lengthen only the affected tell. |
| Shooter cardinal shots | Borderline | The shooter waits 0.5 seconds, then aims at the player's current position and fires a cardinal projectile. The projectile has travel time, but the tell does not show the final lane. If playtest shows point-blank hits before reaction, freeze the lane briefly before firing and draw that lane during the final tell. |
| Swooper ram | Fair | Direction is selected at telegraph start and a dash line shows the horizontal path. The unit tests verify that the lane is shown and the ram follows that locked direction. Recheck against a wall and during another enemy's attack. |
| Greatsword melee and charged swing | Fair, with short-tell risk | The weapon pose and tint change during wind-up; the direction is stored before the hitbox activates. Fast elemental variants can start around 0.32 seconds. If playtest shows the pose is hidden by effects, improve the pose contrast before changing damage. |
| Signature area attack (`EnemyAbilityController`, `AREA`) | Borderline; movement-only escape is absent | Its marker follows the player for the entire telegraph, then the area hitbox activates immediately at the player's current position. Existing tests confirm this commit behavior. A timed dodge iframe is the current reliable counter. Alternative: lock the marked point about 0.45–0.50 seconds before impact and visibly change the marker to a locked state, or add a short, clearly signaled impact delay after lock. |
| Signature projectile (`EnemyAbilityController`, `PROJECTILE`) | Fair, with close-range risk | The aim point is fixed when the telegraph ends, then the projectile travels toward it. Projectile travel provides another response window. If the closest-range playtest shows it reaches the player before a response, lock and show the firing lane earlier. |
| Boss charge | Fair | The charge lane and direction are shown during the 0.8-second default tell and remain fixed until the charge begins. Preserve this lane cue. |
| Boss rock throw | Fair | The aim line is built at telegraph start and the projectile uses that fixed direction. Existing boss tests cover upward/downward aim and the visible path clue. |
| Boss shockwave | Borderline for cue clarity | The boss gives a special `!` and telegraph tint, then releases waves in both horizontal directions after a 0.6-second default tell. The waves travel after release, and jumping or dodging can answer them, but the tell does not show the two ground lanes. Alternative: add a brief floor-level directional pulse before release if playtesters misread the attack. |

### Current conclusion

No attack was proven in this pass to be inescapable when the player's dodge is ready. The ground-targeted signature area is the strongest concern: ordinary movement cannot outrun its tracking marker, so it currently asks for a timed dodge. The recommended first live-play check is to test that ability with dodge both ready and cooling down, at the largest area radius and beside a wall. If the cooling-down case feels like a guaranteed hit, use the early-lock alternative above.
