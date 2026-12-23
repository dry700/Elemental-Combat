# P17 — Map generation rework plan

Draft, 13 December 2026. Based on reading the source; nothing here has been run or playtested.

## Recommendation

Keep the chunk-on-a-grid approach and rework what sits around it. Split generation into three seeded steps (layout, chunk selection, population), and fix the traversal and coverage problems before adding variety.

## What is wrong today

| # | Finding | Effect | Where |
| --- | --- | --- | --- |
| 1 | Authored chunks cover masks 2, 8, 10, 11, 14 and 15 only | Every corner and vertical shaft (1, 3–7, 9, 12, 13) is a fallback chunk with no enemies | `map_generator.gd` |
| 2 | Fallback chunks have no platforms at the vertical seams | Upward links leave a gap of about 80–104 px, likely impassable | `_build_fallback_chunk()` |
| 3 | The pool is found by listing `.tscn` files with `DirAccess` | Exported builds list `.tscn.remap`, so the pool would be empty and every chunk a fallback | `load_pool_from_dir()` |
| 4 | Enemies are positioned after `add_child()` | `PatrolDummy` records `_spawn_x` at the chunk origin and patrols around the wrong point | `enemy_spawn_point.gd` |
| 5 | The in-map shop is repopulated on every load | Quit and Continue gives duplicate shop loot and restocks bought items | `_populate_shop()` |
| 6 | Layout and chunk picks use global `randi()` | A layout cannot be reproduced from a seed | `generate()`, `build_map()` |
| 7 | `chunk_lr.tscn` is 800×600 and never enters the pool | Dead content | `scenes/world/chunks` |
| 8 | `build_chunks.gd` overwrites chunk scenes that have since been hand-edited | Running it loses work, such as the moving platform in `chunk_drop` | `scripts/editor_tools` |

Finding 2 assumes default gravity (980), which gives roughly 22 px per jump and 45 px with the double jump. `project.godot` was not included, so check this first. Several authored chunks already have platforms near y=1 and y=313 that bridge the seam.

## Decisions for you

1. **No shop inside the procedural map.** The run already puts a `ShopRoom` after each combat room, so remove all in-map shop population and stations. Turn the dead-end branch into either a mini-boss room or a chest room, selected once per seeded layout and persisted with the map.
2. **Main goal after the fixes.** Proposed order: traversal reliability, then combat pacing, then layout variety.
3. **Map size.** Proposed: keep 4×3 until chunk coverage and pacing are sound.

## Target design

### Layout

A pure-data `MapLayout`: cells, connections and a role for each (start, combat, traversal, reward, finish). It takes a `RandomNumberGenerator` and touches no scenes, so it can be tested across thousands of seeds.

### Chunk selection

- An explicit catalogue resource listing each chunk with its door mask, allowed roles, difficulty and weight. This replaces directory scanning.
- Prefer an exact mask match. Otherwise use a chunk whose doors are a superset and seal the extra doors with tiles. The two mask-15 crossroads chunks can then cover every shape straight away.
- Avoid placing the same chunk twice in a row.

### Door contract

Match the sockets that `build_chunks.gd` and the fallback already use, in 16 px tiles on a 26×20 chunk:

- Top and bottom doors span columns 10–15.
- Side doors span rows 13–17.
- The assembler, not the chunk author, adds the bridge platforms at each vertical seam.

### Population

- Chunks hold spawn markers tagged ground, platform or air.
- A spawner fills them from an enemy budget based on role, distance along the main path and loop number.
- The start cell and the area around each door stay clear.

## Phases

Each phase should leave the game playable and the test suite passing.

### Phase 0 — Fix what is broken

- Load chunks in an export-safe way (`ResourceLoader.list_directory`, or the catalogue from Phase 2).
- Set the enemy position before `add_child()`, converted to the parent’s local space.
- Add seam bridge platforms in the assembler and remove the hand-placed duplicates.
- Remove in-map shop population and save/reward state for the replacement branch.
- Delete `chunk_lr.tscn` and retire `build_chunks.gd`.

Done when an exported build shows authored chunks, every vertical link can be climbed, and reloading never recreates in-map shop loot.

- [x] Replace directory scanning with export-safe chunk loading or an explicit catalogue.
- [x] Fix patrol/spawn origin in `enemy_spawn_point.gd`.
- [x] Add vertical seam bridges in `MapGenerator.build_map()` and suppress duplicates.
- [x] Remove procedural shop rune, station and paid stall population.
- [x] Persist mini-boss/chest branch state so reloads do not reroll or restore cleared loot.
- [x] Keep the fixed `ShopRoom` sequence unchanged.
- [x] Remove `chunk_lr.tscn` and mark `build_chunks.gd` as retired.
- [x] Add focused P0 regression tests.

### Phase 1 — Seeded layout

- Move path and branch generation from `MapGenerator` into `MapLayout`.
- Pass one RNG through layout, selection and mini-boss/chest reward rolls.
- Add `version` and `seed` to the saved `map_structure`. Keep saving chosen chunk paths, so later catalogue changes do not reshuffle a saved map. Old saves should still load, or regenerate with a warning.

Done when one seed always gives the same map, and 1,000 seeds all have a reachable finish and a persisted mini-boss-or-chest branch.

- [x] Add a pure `MapLayout` class that generates only data.
- [x] Add a seeded `RandomNumberGenerator` to `MapGenerator`.
- [x] Route layout, chunk selection and reward rolls through that RNG.
- [x] Serialize `version`, `seed`, exact chunk paths and branch state.
- [x] Accept legacy `map_structure` saves and regenerate them with a warning.
- [x] Add determinism and 1,000-layout reachability tests.

### Phase 2 — Catalogue and door sealing

- Add the `ChunkCatalogue` resource and superset selection.
- Keep the generated fallback only as a logged error path.

Done when 1,000 seeds produce no fallback combat or traversal cells.

- [x] Create `ChunkCatalogue` entries for every intended authored chunk.
- [x] Record door mask, roles, difficulty and weight for each entry.
- [x] Prefer exact mask matches and otherwise use supersets.
- [x] Seal all extra authored doors with the shared tile contract.
- [x] Avoid repeated chunk resources in adjacent compatible cells.
- [x] Add catalogue coverage tests for every reachable mask.

### Phase 3 — Validation

- Add a test for every chunk: size, door openings match the mask, spawn markers are valid and ground markers have floor under them.
- Check reachability between every pair of doors using the real jump values. Start with a simple platform-gap graph and confirm by hand in playtest mode.

Done when a badly authored chunk fails the suite.

- [ ] Add chunk size and `door_mask` validation.
- [ ] Validate spawn markers and tagged ground/platform/air roles.
- [ ] Verify ground markers have floor directly below them.
- [ ] Generate a platform-gap reachability graph for each authored chunk.
- [ ] Add two seeded cross-chunk seam and vertical traversal tests.

### Phase 4 — Population and pacing

- Replace baked-in enemy scenes with tagged markers and the budgeted spawner.
- Add spawn tables for brawlers, spirits, flyers, shooters and supports.
- Allow at most one support enemy per chunk as a starting rule.

Done when combat density rises along the main path and no cell that should have enemies is empty.

- [x] Tag chunk spawn markers as ground, platform or air.
- [x] Implement role, main-path distance and loop-based enemy budgets.
- [ ] Add deterministic enemy tables for each planned enemy family.
- [x] Keep start, finish and door-adjacent areas clear.
- [x] Enforce one support enemy per chunk initially.
- [ ] Add no-empty-combat-cell and distance-pacing tests.

### Phase 5 — Content and variety

- Author chunks for the most frequent shapes first: straight, vertical shaft and the four corners.
- Add one or two optional reward branches that are mini-boss or chest rooms, never shops.
- Revisit grid size.

Reward-tier expansion for the existing branch is tracked separately in [plan-reward-branch.md](plan-reward-branch.md).

Mirroring left and right would roughly halve the work for side-facing shapes. Do it in an editor tool that rewrites tile and marker positions rather than with negative scale on physics nodes.

- [ ] Add authored coverage for straight and vertical shaft shapes.
- [ ] Add authored coverage for the four corner shapes.
- [ ] Prefer mirrored editor-tool variants over negative physics scale.
- [x] Add one or two optional reward branches using the MapLayout role; roll each branch as mini-boss or chest.
- [ ] Revisit 4x3 only after P0-P4 gates pass.

## Tests to update

- `test_map_generator_snapshot.gd`: replace shop assertions with mini-boss/chest branch assertions and update the snapshot format.
- `test_run_manager_persistence.gd`: seed, branch and reward-cleared state round trips.
- `test_playtest_mode.gd` and the teleport positions, if cell geometry changes.
- New tests: seed determinism, catalogue coverage, chunk validation and patrol spawn origin.

## Out of scope

The boss room, fixed shop rooms, tutorial room and tile art stay as they are.
