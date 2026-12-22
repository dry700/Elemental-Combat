# P22 — Minimap Remake

Updated 21 December 2026. This plan replaces the current full-map, role-heavy minimap with a compact visited-room graph.

## Goal

Show the player a small, readable graph of rooms they have already explored, the exits available from those rooms, and their current position. Keep it in the top-right corner and move it higher than the current y=38 placement.

## Locked decisions

- Keep a compact room graph at the current top-right corner and approximately the current panel width.
- Show visited rooms only. Do not draw unexplored room nodes or reveal the full generated route.
- Show basic room nodes, exits, and the player marker. Remove start/finish/reward roles, reward type/state, and their legend text.
- For a visited room, draw connected exits to another visited room as a link. Draw an exit toward an unvisited room as a short open stub at the edge of the visited node, without drawing the unknown destination.
- Mark the current room with a high contrast outline and player symbol. Use shapes or line styles with color so the graph remains readable without color perception.
- Keep discovery state for the lifetime of the current procedural room. Start with the player's entry room visited; add a room when the player enters its chunk. Do not persist discovery across room reloads or saves in this pass.
- Raise the top offset from 38 px to 12 px, retaining a 10 px right margin. Verify the top-right area at the configured 576×324 viewport and 2× window scale.
- Keep the panel non-interactive and hide it outside procedural combat rooms.

## Phases

### Phase 0 — Discovery model

- [x] Add runtime visited-cell tracking to `ProceduralRoomController`.
- [x] Mark the player's entry cell visited and update the set only when the player enters another generated cell.
- [x] Return copied visited cells, exits, and current cell in the minimap snapshot; omit unrevealed cell nodes.
- [x] Cover entry, revisit, room edge, and empty snapshot behavior with focused tests.

Done when the snapshot contains exactly the visited rooms and their open exits, with no mutable references into generation data.

Phase verification: minimap unit tests pass 7/7 (51 assertions); HUD integration tests pass 3/3 (17 assertions). Discovery is runtime-only and the copied snapshot contains only visited cells.

### Phase 1 — Graph widget redesign

- [x] Redraw only visited cells as neutral room nodes with clear connector spacing.
- [x] Draw links between visited rooms and short stubs toward unvisited neighbors.
- [x] Remove start, finish, reward, cleared-state, and text legend rendering.
- [x] Retain a distinct current-room/player marker that does not rely on color alone.
- [x] Fit node size and spacing to the compact panel at all supported viewport sizes.
- [x] Test render-model determinism, hidden neighbors, exit stubs, revisit behavior, and panel bounds.

Done when the render model contains no unrevealed rooms and clearly distinguishes the current room and its exits.

Phase verification: `test_minimap.gd` passes 8/8; `test_minimap_hud.gd` passes 3/3 (full GUT suite 539/540; only unrelated failure in `test_weapon_stats.gd::test_scattershot_resource_has_five_projectiles_across_thirty_degree_cone`).

### Phase 2 — HUD placement and update lifecycle

- [x] Raise the panel's top offset to 12 px and retain the 10 px right margin.
- [x] Keep the panel visible only for the current procedural combat room and preserve the corrected startup lifecycle behavior.
- [x] Refresh only when the player enters a new cell or the room changes.
- [x] Test top-right placement against the actual viewport and hide behavior in fixed rooms and menus.

Done when the widget stays within the viewport, appears higher in the corner, and discovery follows the player without per-frame map rebuilds.

Phase verification: `test_minimap.gd` passes 8/8 and `test_minimap_hud.gd` passes 4/4 (12/12, 99 assertions). Note for Phase 3 rendered check: verify `_qi_label` placement against the raised `y = 12` minimap panel in the top-right corner.

### Phase 3 — Rendered verification

- [x] Capture the actual procedural run at the configured viewport scale.
- [x] Check readability for an entry room, a one-room exploration, and a multi-room explored route.
- [x] Tune panel height, node spacing, connector stubs, and marker size from the rendered capture.
- [x] Run focused minimap/map tests and the full GUT suite; record unrelated failures separately.

Done when the rendered map shows visited rooms only, visible exits, and the player's room at a glance, without overlapping HUD elements.

Phase verification: Rendered captures at `576×324` (`2×` window scale) confirmed readable visited-only graphs for entry room, one-room exploration, and 6-room explored route with zero HUD overlap (`QiLabel` sits bottom-left in `custom_hud.tscn`). Tuned exit stubs (`STUB_GAP_RATIO` `0.42` → `0.58`, width `1.5` → `2.0`, brighter contrast) so stubs read clearly outside the current-room double border. Full GUT suite: **540/541 passed** (`17945/17946` assertions; `test_minimap.gd` 8/8, `test_minimap_hud.gd` 4/4). Unrelated pre-existing failure: `test_weapon_stats.gd::test_scattershot_resource_has_five_projectiles_across_thirty_degree_cone` (`0.00` expected `180.0 ± 0.01`).

## Out of scope

- Full map reveal, fog simulation, reward/enemy markers, room names, map interaction, panning, and persistent exploration state.
