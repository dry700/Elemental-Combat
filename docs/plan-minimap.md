# P21 — In-game minimap

Updated 21 December 2026. Phases 1–4 are implemented; a rendered run capture found and fixed the off-screen panel placement. This plan uses the current 4×3 `MapGenerator` layout and the always-on HUD autoload.

## Goal

Show players where they are in the current procedural map and how its connected chunks fit together. Place a compact minimap at the top right of the screen during procedural combat rooms.

## Decisions

- Show the full generated layout from room entry; do not add fog-of-war or map discovery state in this pass.
- Show the minimap only while the current room is a `ProceduralRoomController`. Hide it in the Start Room, fixed ShopRooms, boss room, menus, and other scenes.
- Draw each generated cell and its open connections. Distinguish the start, finish, reward branch, and current player cell with clear symbols and a small legend.
- Show reward type (chest or mini-boss) and cleared state. Do not show individual enemies or chunk art.
- Anchor the panel to the viewport, below the existing top-right Qi label, so camera movement does not move it. Keep the layout legible at the project’s half-resolution HUD scale.
- Use shape, outline, or icon cues alongside color so cell roles remain distinguishable without color perception.

## Implementation

### Phase 1 — Map data and player cell

- [x] Add a small minimap data accessor to `ProceduralRoomController` that returns copied cell masks, start/finish/reward positions, reward kind, and cleared state.
- [x] Convert the player’s global position into the procedural room’s local coordinates, then into the 416×320 cell grid. Ignore positions outside generated cells.
- [x] Keep this adapter read-only; the minimap does not alter map generation or save data.

Done when map data and player-cell mapping have focused tests for normal cells, grid edges, empty cells, and offset room transforms.

### Phase 2 — Minimap widget

- [x] Add a dedicated `Control`/script for drawing the compact map graph rather than adding drawing and layout logic to the already large HUD script.
- [x] Fit all generated cells to a bounded panel size while preserving cell proportions and readable connectors.
- [x] Draw each open link from the cell door mask, then add role symbols, current-cell outline, reward type/cleared cue, and a compact legend.
- [x] Ignore mouse input and position below the Qi label, clear of the boss health panel.

Done when the widget draws deterministic snapshots and resizes within the intended corner area.

Phase verification: `test_minimap.gd` passes 6/6 tests and 43 assertions; the existing map snapshot suite passes 15/15 tests.

### Phase 3 — HUD lifecycle and room visibility

- [x] Have `Hud` create and own the widget, then resolve the current room through `RunManager._current_room`.
- [x] Bind it to the current procedural room and player; hide it as the room changes.
- [x] Refresh the player-cell marker only when the player enters another chunk. Redraw map state only when reward state changes or a new procedural room is loaded.
- [x] Preserve HUD process behavior across pause and scene transitions; the minimap must not capture input.

Done when entering and leaving procedural, shop, start, and boss rooms shows or hides the panel correctly and the marker follows chunk transitions.

Phase verification: `test_minimap_hud.gd` passes 2/2 tests and 8 assertions for procedural room visibility, cell movement, reward updates, and fixed-room hiding. `test_minimap.gd` remains 6/6 tests and 43 assertions. Headless GUT reports existing orphan/resource leak warnings at shutdown.

### Phase 4 — Verification and tuning

- [x] Add focused unit tests for mask-to-connector drawing data, role markers, player-cell conversion, and panel bounds.
- [x] Add integration coverage for procedural-room visibility, reward cleared/type updates, fixed-room hiding, and viewport bounds.
- [x] Run the focused HUD/map tests and full GUT suite; record unrelated failures separately.
- [x] Check fit at the configured 576×324 viewport / 1152×648 window scale; the 188×150 panel stays within the viewport with a 10 px right margin and 38 px top offset. Existing text and cell sizing fit the compact panel, so no size change was needed.

Done when the minimap stays in the top-right HUD area, accurately reflects generated connections and current cell, and never appears outside procedural combat rooms.

Phase verification: focused minimap suites pass 9/9 tests and 59 assertions. The full GUT suite previously ran 536 tests across 78 scripts: 532 passed and 4 unrelated tests failed. The failures were `test_save_mid_run_persists_equipment_and_current_room` and two `test_save_manager.gd` persistence tests (this sandbox cannot write `user://`), plus `test_scattershot_resource_has_five_projectiles_across_thirty_degree_cone` (existing weapon-stat expectation mismatch). Headless Godot also reports existing resource/orphan warnings at shutdown.

Reported issue follow-up: a real rendered run probe showed the widget was visible and held map data, but its screen rectangle was at x = -198, outside the viewport. The top-right anchor combined with `position`/`size` initialization had left the offsets in top-left coordinates. The widget now sets explicit top-right offsets; a rendered probe placed it at x = 378..566 and y = 38..188 in the 576×324 viewport, and the integration test asserts those bounds. The updater also no longer gates on `_run_active` during room startup. Stale HUD and pickup-card script UID warnings were fixed; the remaining certificate-store and shutdown resource messages are headless-environment warnings.

## Out of scope

- Fog-of-war, visited-cell persistence, zoom/pan, full-screen map, enemy markers, map interaction, and bespoke map art.
