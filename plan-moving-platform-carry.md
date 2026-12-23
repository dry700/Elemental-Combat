# Moving Platform Rider Carry Plan

Companion to [plan-physics.md](plan-physics.md). This plan addresses moving platforms failing to carry gameplay actors and resting physics-related objects.

## Implementation status

- [x] Phase 0: confirmed the player and grounded enemies include one-way platform layer 3 (bit 4) in their collision masks, and the chunk catalogue accepts `AnimatableBody2D` through its `StaticBody2D` base type.
- [x] Phase 1: changed `OneWayPlatform` to `AnimatableBody2D` with `sync_to_physics = true`; changed `chunk_drop`'s animation callback mode from IDLE (`1`) to PHYSICS (`0`).
- [x] Phase 2: verified a `CharacterBody2D` rides a moving one-way platform and falls when that platform collapses. Actor collision masks already included the platform layer, so no actor-scene changes were needed.
- [x] Phase 3: retained `WorldMotion.rest_step()` for reaction objects and verified they follow the actual one-way platform once, then fall when it collapses.
- [x] Phase 4: focused integration tests and full GUT suite pass (551 tests, 0 failures).

## Goal

When a moving platform travels, grounded riders should travel with it. When the platform stops, reverses, collapses, or leaves them without support, riders should behave naturally.

### In scope

- Grounded `CharacterBody2D` actors, including the player and grounded enemies.
- Resting reaction objects that use `WorldMotion.rest_step()`.
- The animated one-way platform in `chunk_drop`.
- Falling when support disappears, including timed platform collapse.

### Out of scope

- Airborne actors, projectiles, and objects that are not resting on a platform.
- Redesigning platform paths, timing, visuals, or collision geometry.
- Adding `RigidBody2D` gameplay behavior unless such objects are introduced.

## Current behavior and gap

- `OneWayPlatform` extends `StaticBody2D`; the moving platform is animated in `chunk_drop.tscn`.
- `chunk_drop`'s `AnimationPlayer` was configured for IDLE processing (`callback_mode_process = 1`), which could desynchronize animated platform motion from physics.
- The one-way platform body was static and did not opt into animation-to-physics synchronization.
- `WorldMotion.rest_step()` manually applies the remembered ground collider's position delta. Only reaction objects that call this method benefit.
- `test_resting_object_follows_moved_platform()` moves a test `StaticBody2D` directly. It does not exercise the animated platform scene or a `CharacterBody2D` rider.
- Consequently, the current carry test can pass while ordinary actors remain behind or exhibit jitter.

## Implementation decisions

1. Use Godot's native moving-platform handling for physics bodies where supported; do not also apply a manual platform delta to those bodies.
2. Keep explicit ground-delta carry for resting reaction objects that are `Node2D`s and do not participate in body contacts.
3. Keep the platform animation and physics-body synchronization aligned to physics ticks.
4. Preserve one-way collision behavior, existing collision layers, and timed-collapse behavior.
5. On loss of support, clear the stored ground and let the existing actor/object fall behavior resume.

## Phases

### Phase 0 — Confirm engine and scene behavior

- Verify the project's Godot version and `AnimatableBody2D` properties relevant to animation-driven movement and physics synchronization.
- Check the `CharacterBody2D` platform-floor layer configuration for the player and enemy scenes. Confirm the platform's collision layer is included.
- Confirm how the platform's one-way collision shape behaves after changing its body type.
- Check all uses of `OneWayPlatform` and the map chunk catalogue's expectations before changing the shared scene/script.

**Gate:** Choose the smallest compatible platform change. If converting the shared one-way platform affects static instances unnecessarily, use a dedicated moving-platform scene/script for `chunk_drop`.

### Phase 1 — Make the moving platform physics-aware

- Use `AnimatableBody2D` for the moving platform (or a dedicated moving variant if Phase 0 identifies compatibility concerns).
- Enable the required physics synchronization for animation-driven motion.
- Keep `AnimationPlayer.callback_mode_process` set to physics processing.
- Preserve the platform's collision layer, one-way shape, width configuration, visual, and animated path.
- Verify timed-collapse platforms still disable and restore collision as before.

**Gate:** The platform moves consistently during physics frames, and existing one-way/static-platform behavior is unchanged.

### Phase 2 — Carry physics-body actors natively

- Inspect the player's and grounded enemy `CharacterBody2D` movement and platform-floor layer settings.
- Ensure actors can identify the moving platform as a floor and receive its motion through Godot's platform handling.
- Do not add a second manual position offset to actors already carried natively.
- Confirm actors can jump off normally and retain the intended velocity when leaving a moving platform.

**Gate:** A grounded player and a grounded enemy remain on the platform while it moves, without visible jitter or duplicate displacement.

### Phase 3 — Keep resting reaction objects carried

- Retain `WorldMotion.rest_step()` for supported non-body reaction objects.
- Confirm the remembered ground collider remains valid while the platform moves and that the small ground re-check still detects support.
- Ensure the manual offset is applied only to these non-body objects, not to nodes receiving native platform motion.
- Clear ground state and resume falling when the platform is removed, collapsed, or no longer supports the object.

**Gate:** A reaction object follows the platform's full movement once, then falls when support is lost.

### Phase 4 — Regression tests and verification

Add or update focused tests in `test/integration/test_reaction_object_physics.gd` and an appropriate platform integration test:

- Instantiate the actual moving-platform scene and verify its animated motion carries a `CharacterBody2D`.
- Verify a resting reaction object follows the same platform without jitter or double movement.
- Verify support loss and timed collapse release riders and resting objects.
- Verify one-way passage from below and landing from above still work.
- Retain a regression for the existing manually moved-platform `WorldMotion` behavior if it remains useful.

Run the focused tests first, then the full GUT suite. Report any existing unrelated failures separately rather than weakening the test gate.

**Completion gate:** Focused platform and reaction-object tests pass; the full GUT suite passes; the `chunk_drop` scene and timed-collapse platforms retain their existing behavior.

## Risks and mitigations

| Risk | Mitigation |
|---|---|
| Native and manual carry both move an object | Keep native carry for physics bodies and manual carry only for non-body reaction objects; test displacement explicitly. |
| Animation updates out of sync with physics | Use physics processing for the animation and the platform's physics synchronization. |
| Changing the shared platform type affects static chunks | Audit scene/catalogue consumers in Phase 0; create a dedicated moving variant if needed. |
| One-way collision changes with the body type | Preserve the one-way collision shape and add tests for landing and upward pass-through. |
| Collapse leaves stale ground state | Verify the existing ground re-check clears support and causes falling within the expected physics tick. |

## Related files

- `scripts/world/one_way_platform.gd`
- `scenes/world/one_way_platform.tscn`
- `scenes/world/chunks/chunk_drop.tscn`
- `scripts/combat/world_motion.gd`
- `scenes/player/player.gd` and grounded enemy movement scripts
- `test/integration/test_reaction_object_physics.gd`
- `test/integration/test_boss_timed_platform.gd`
- Full GUT suite: 551/551 tests passed; the existing SpriteVisual fallback error and headless resource diagnostics remain expected test-run output.
