# P18 — Start Room, Loadout Randomizer, and Tutorial Merge

Source of truth: [Design.md](docs/Design.md). Execution log: [plan.md](plan.md). Repo rules: [AGENT_PLAN.md](AGENT_PLAN.md).

This phase supersedes P4 (tutorial onboarding) and removes `loadout_select` from the normal run flow.

## Goal

Every fresh run (loop 1) begins in one **StartRoom**. The player rolls a random loadout once at a **Loadout Station** (2 weapons, 2 active skills, optional passive, drawn from the unlocked pools). If the tutorial has not been completed, an extended section with two punching-bag dummies opens after the roll. Otherwise the exit unlocks right after the roll.

## Locked decisions

| Topic | Decision |
|---|---|
| Room structure | One scene and script; tutorial is an extended section of the Start Room |
| Tutorial dummies | `TestDummy` with no `enemy_stats`: never die, no drops, not in `enemies` group, full reaction pipeline |
| Tutorial text | Movement prompts only (A/D, Space) plus roll prompt and stage text. No attack, skill, or dodge prompts |
| Skip option | None. Tutorial shows until completed once |
| Manual loadout | None in the standard flow. `loadout_select` stays dormant (not deleted) |
| Custom run | Future intent only. Seam: `RunManager._should_include_start_room()` |
| Passive | Always rolled if any is unlocked, otherwise none |
| Element variety | Soft constraint, relaxed automatically on small pools |
| Pre-roll loadout | Placeholder greatsword and hammer from `procedural_run.tscn`, overwritten by the roll |
| Rerolls | None |
| Loop > 1 | No Start Room. Loadout carries over via `pending_*` |

## Flow

1. `main_menu` goes straight to `procedural_run.tscn` (tutorial branch removed).
2. `RunManager.start_run` builds `[START_ROOM, (room, shop) x3, boss, boss_shop]` when `_should_include_start_room()` is true.
3. Player walks to the Loadout Station and presses F. The roll applies the loadout, sets `RunManager.loadout_rolled`, and autosaves.
4. **Tutorial required:** the gate opens and the dummies activate. Reactions on two distinct dummies set `stage_index` to 2, which unlocks the far exit.
5. **Tutorial completed:** `TutorialSection` and the gate are freed, `BoundaryRight` and `Exit` move to the short layout, and the exit unlocks on roll.
6. Exit calls `mark_tutorial_completed()` (if required) and advances to the first procedural room with the same player.

## Implementation steps

### Step 1 — `LoadoutRoller` (pure logic)
File: `scripts/run/loadout_roller.gd` (`class_name LoadoutRoller`, `RefCounted`).

- `static build_pools() -> Dictionary` returns `{weapons, skills, passives}` from `STARTING_*` plus `SaveManager.get_unlocked_*`. Passives are split by `is_passive or function == PASSIVE`.
- Refactor `loadout_select.gd` (`_build_pools`, `_add_skill_to_loadout_pool`) to call it so the two cannot drift.
- `roll(pools, rng := null, must_react_with := Elements.NONE) -> Dictionary` returns `{weapon_1, weapon_2, skill_1, skill_2, passive}` as resource paths (same shape as `RunManager.pending_*`).
- Rules:
  - Skip `runed_*` debug weapons (as the shop does).
  - Weapons are distinct; skills are distinct.
  - Prefer differing `innate_element`s; relax if the pool is too small.
  - Passives never enter active slots.
  - If `must_react_with` is set, at least one weapon's `innate_element` differs from it (prevents a tutorial soft-lock against Kim dummies).

### Step 2 — `LoadoutStation`
File: `scripts/items/loadout_station.gd` (`Area2D`, modeled on `ShopStation` / `RoomExit`).

- Joins group `loadout_stations`, tracks `_player_in_range`.
- Exposes `is_prompt_visible()` and `request_use()`; emits `loadout_rolled`.
- Prompt: "F Roll Loadout" before the roll, "Loadout locked" after.
- `request_use()` rejects a second use. Otherwise it rolls, applies via `swap_weapon`, `swap_skill`, `swap_passive_skill`, clears `_skill_cooldowns` and `_skill_energy`, resets both weapon runes, sets `RunManager.loadout_rolled = true`, and calls `RunManager.save_mid_run()`.
- Starts spent if `RunManager.loadout_rolled` is already true (resume).

### Step 3 — `StartRoom` scene and script
Files: `scenes/world/rooms/start_room.tscn`, `scripts/world/start_room.gd` (`class_name StartRoom`, extends `RoomController`).

- Scene is authored in full tutorial layout: ground, left/right `unclimbable_walls` boundaries, `PlayerSpawn`, `LoadoutStation`, `Gate` (solid `StaticBody2D`), `TutorialSection` (two punching-bag `TestDummy` instances), `Exit`.
- `tutorial_required` is read before `super._ready()` from `SaveManager.has_completed_tutorial()`; tests may override it before `add_child`.
  - Not required: free `TutorialSection` and `Gate`, move `BoundaryRight` and `Exit` to the short layout, use short camera limits.
  - Required: keep everything, use long camera limits.
- Override `_check_cleared()` as a no-op and stop the base poll, so no baseline rune spawns and nothing auto-unlocks. Force `exit.locked = true` after `super._ready()`.
- Exit rule: unlocked when `rolled and (not tutorial_required or stage_index >= 2)`.
- Port reaction wiring (`_connect_enemy_status_signals`, `_on_enemy_reaction_triggered`, `_refresh_stage_prompt`) from `tutorial_room.gd`. Delete the respawn system (`_dummy_slots`, `_respawn_dummy`, `_process` polling).
- Spawn markers under `TutorialSection` are ignored by `RoomController._ready` (it only scans root children). The script enables the dummies itself on roll.
- Prompts live in a room-owned `CanvasLayer` that tracks the player's position. Nothing is parented to the persistent Player.
  - "Stage 0 - Roll your loadout" before the roll.
  - Move (A/D), then jump (Space), hidden when both are done.
  - Stage text for the two reactions.

### Step 4 — Hud hook
File: `autoloads/hud.gd`. All F-input stays on Hud.

- `_refresh_active_pickups()` scans `loadout_stations` into `_active_loadout_station`.
- In `_handle_pickup_overlay_input`, in the no-pickup branch, call `_active_loadout_station.request_use()` before `_active_room_exit.request_enter()`, so one F press never triggers both.
- Keep the station and exit physically apart in the scene.

### Step 5 — `RunManager`
File: `autoloads/run_manager.gd`.

- Add `START_ROOM_SCENE_PATH`, `var loadout_rolled: bool`, and `_should_include_start_room()` (fresh run and not `_continue_loop`).
- Prepend the Start Room in `start_run` after `_generate_sequence()` so `test_run_manager_sequence` stays valid.
- `_count_combat_rooms_before` and `_log_room_completed` skip the Start Room path (keeps `rooms_cleared` and `[RUNLOG]` numbering correct).
- Death guard: in `_on_player_died`, if the current room is a `StartRoom`, respawn at the spawn with full health instead of finishing the run.
- Reset `loadout_rolled` on a new run and in `_finish_run`.

### Step 6 — Save and resume
Files: `autoloads/save_manager.gd`, `autoloads/run_manager.gd`.

- Add an optional trailing `loadout_rolled: bool = false` parameter to `save_in_progress_run`, stored in the snapshot.
- `_autosave` passes it; `_resume_from_save` reads it with default `false`.
- Old saves lack the key and the Start Room and resume unchanged.
- Resume mid-tutorial: gate open, dummies live, tutorial restarts at stage 0.

### Step 7 — Menu routing and retirement

- `main_menu._start_new_run` always changes to `procedural_run.tscn`.
- Delete `scenes/world/tutorial_room.tscn`, `scripts/world/tutorial_room.gd`, and their `.uid` files. Remove the `STARTER_*` constants with them.
- `scripts/ui/loadout_select.gd` and its scene stay dormant (only the shared pool builder changes).

## Tests (GUT)

**`test/unit/test_loadout_roller.gd`**
- Distinct weapons and distinct skills.
- Soft element variety and tiny-pool fallback.
- Passives never in active slots.
- Seeded determinism.
- Empty passive pool returns no passive.
- `must_react_with` guarantees a differing weapon element.

**`test/integration/test_start_room.gd`** (style of `test_shop_room`)
- Boundaries exist and are tall enough; exit stays inside them.
- No baseline rune spawns.
- Tutorial variant:
  - Gate present and exit locked before the roll.
  - Gate removed and dummies active after the roll.
  - Exit unlocks only after two distinct dummy reactions.
  - Completion is marked on exit.
- Completed variant: no `TutorialSection`; exit unlocks right after the roll.
- Second roll is rejected.
- Roll fills all slots on a real `Player`, and clears cooldowns and energy.
- Resume with `loadout_rolled = true` restores the open gate and spent station; the tutorial exit remains locked until two distinct dummy reactions.
- Dummies never die and spamming them produces no `qi_orbs` or pickups.
- No prompt label remains on the Player after leaving the room.

**RunManager tests**
- Start Room is first on a fresh run; absent when `_continue_loop` is true.
- A fresh run after a loss includes the Start Room.
- `_count_combat_rooms_before` ignores it.
- `loadout_rolled` snapshot round-trips; a legacy snapshot loads cleanly.
- Death in the Start Room records no loss.

**Hud tests**
- F near the station triggers the roll and the same press does not trigger the exit.

**Regression**
- Full suite run. Confirm `test_loadout_passive_column` and `test_run_manager_sequence` still pass.
- Remove or update any test referencing `tutorial_room`.

## Docs to update

- `docs/Design.md`: Start Room, sequence description, `loadout_rolled` save key.
- `plan.md`: add P18 to phase status and a verification gate. Mark P4 as superseded.
- `AGENT_PLAN.md`: add the P18 checklist.
- `README.md`: run flow, controls (F rolls loadout), test counts.

## Risks to watch

- **Spawn markers:** `RoomController._ready` ignores markers under `TutorialSection`. Intentional, but the script must enable the dummies itself.
- **Combatant membership:** a `TestDummy` with no `enemy_stats` never joins `enemies` but stays in `elemental_combatants`. Verify `SteamCloud` and other AoE effects still treat it as a target and that room logic does not wait on it.
- **Camera limits:** `_apply_camera_horizontal_limits` needs `RunManager._player` set first. The Start Room is now the first room, so check ordering in `procedural_run.gd` (`consume_pending_loadout` then `start_run`).
- **Placeholder loadout:** the pre-roll greatsword and hammer are recorded as meta-progression unlocks only if routed through `swap_weapon`. Starting values set on the scene are not, which is the intended behavior. The rolled weapons do count as unlocks.
- **Soft-lock:** guarded by `must_react_with`. Keep the dummy element and the roller constraint in sync if the dummy element ever changes.

## Verification gate

- [x] Full GUT suite passes with the new tests (495 tests, 3,116 assertions).
- [ ] Manual: fresh profile gets Start Room with tutorial section; second run gets the short room.
- [ ] Manual: quitting after the roll and resuming restores the gate open and the loadout.
- [ ] Manual: winning a run and going deeper (loop 2) skips the Start Room and keeps the loadout.
- [x] Docs reconciled.

## Suggested build order

1. Step 1 (`LoadoutRoller` and tests), pure logic.
2. Step 6 and the `RunManager` fields from Step 5 (data layer).
3. Steps 2 and 3 (station and room).
4. Step 4 (Hud).
5. Step 7 (menu and retirement), then docs.
