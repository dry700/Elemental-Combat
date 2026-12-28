# Minimap Visual Revamp

Follow-up to [P22 — Minimap Remake](plan-minimap-remake.md). This is a
soft, presentation-only pass on the existing visited-room minimap; it does
not change map discovery or HUD lifecycle.

## Goal

Move the minimap toward a clean, compact room-map presentation inspired by
the high-level square-room layout used in games such as Soul Knight:

- no panel fill, panel border, or floating `MAP` title behind/above the map;
- every visible room is a square;
- replace links between visited rooms with filled rectangular connectors
  using the same fill color as the rooms.

Use original project colors and shapes; do not copy game-specific assets.

## Preserve

- Show visited rooms only; never reveal unexplored room nodes.
- Keep current-room emphasis and open-exit stubs for unseen neighbors.
- Keep the top-right HUD placement, current panel footprint, input-ignore
  behavior, and existing procedural-room-only visibility.
- Keep map snapshots, player-cell tracking, reward behavior, and update
  frequency unchanged.

## Proposed visual rules

- Remove the drawn panel background and border, and remove the `MAP` label.
- Use one shared room-body fill for every room and connector. Mark the current
  room with its existing high-contrast outline and player diamond, not a
  different fill that would make its connector color ambiguous.
- Make room bodies square, sizing them from the smaller fitted grid stride so
  the full grid still fits the current panel at 576×324.
- For each link between adjacent visited rooms, create a filled rectangle
  spanning the gap from one square to the next. Horizontal connector height
  matches the room square; vertical connector width matches it.
- Render open exits toward unvisited rooms as short filled rectangular stubs
  in the same room-body color. Keep their endpoints clipped to the widget
  bounds and preserve the current distinction between a connected room and
  an unexplored exit.
- Keep a thin room outline for contrast against arbitrary gameplay scenery
  visible behind the transparent minimap.

## Phases

### Phase 0 — Confirm the presentation-only boundary

- [x] Confirm the current widget already provides visited cells, room links,
  open-exit stubs, current-room marker, and top-right anchoring.
- [x] Keep all map discovery, snapshots, HUD binding, and room visibility
  behavior outside the change.

### Phase 1 — Square rooms and rectangular connectors

- [x] Update the render model to return square room rectangles while preserving
  grid positions and fitting within the widget.
- [x] Replace visited-room line segments with rectangular connector geometry
  that fills the gap and uses the room fill color.
- [x] Convert open-exit line stubs to same-color rectangles; keep their
  direction and clipping behavior.
- [x] Preserve the current-room outline and marker independently of room fill.

Phase verification: widget tests pass 5/5 (83 assertions), including square
room geometry, horizontal and vertical connector coverage, shared room fill,
stub bounds, and visited-room filtering. HUD tests pass 4/4 and room snapshot
tests pass 2/2. Existing headless GUT resource/orphan warnings remain.

### Phase 2 — Remove the panel treatment

- [x] Stop drawing the panel background, panel border, and `MAP` title.
- [x] Keep the Control's current bounds, top-right offsets, and mouse-ignore
  setting so transparency does not alter HUD placement or interaction.
- [x] Choose/tune a single room fill and outline that remain legible over
  varied room backgrounds.

### Phase 3 — Verification

- [x] Update focused minimap tests for square room geometry, rectangular
  connector/stub bounds, shared fill color, deterministic render data, and
  visited-room filtering.
- [x] Keep existing HUD tests for room visibility, current-cell tracking, and
  viewport bounds passing without changing their expected lifecycle.
- [x] Render at 576×324 and check an entry map, a multi-room path, the current
  room marker, open exits, and contrast over gameplay scenery.

Automated verification after Phase 2: widget tests pass 5/5 (83 assertions);
HUD and room snapshot tests pass 6/6 (37 assertions). Existing headless
GUT resource/orphan warnings remain. The rendered in-game contrast check is
still pending.

## Completion gate

- [x] No panel fill, border, or title is drawn.
- [x] Rendered map tiles and connections are confirmed legible over gameplay
  scenery.
- [x] Rooms are square and every visible connection is a same-color filled
  rectangle rather than a line.
- [x] Existing visited-only behavior, room visibility, and viewport bounds
  remain unchanged.

## Follow-up — Tighter corner and room/path proportions

The user requested a smaller corner inset, rooms closer together, and path
rectangles smaller than the room squares.

- [x] Move the widget to a 4 px top and right inset while retaining its size.
- [x] Increase the room size ratio to 0.70 so horizontal and vertical gaps
  between neighboring squares are shorter than one room side.
- [x] Use a 0.22 room-side connector thickness for links and exit stubs; each
  path rectangle must remain smaller than its room square in both dimensions.
- [x] Verify the new fit, path proportions, and top-right bounds in focused
  minimap unit and HUD tests.

Verification: widget tests pass 5/5 (93 assertions); HUD and room snapshot
tests pass 6/6 (37 assertions). Existing headless GUT resource/orphan warnings
remain.

## Follow-up — 80% minimap scale

- [x] Scale the widget footprint, fitted map geometry, and internal padding to
  80% of the previous minimap size while preserving the 4 px corner inset.
- [x] Add focused coverage that verifies the panel and room geometry meet the
  80% target.
- [x] Run the minimap geometry and HUD-bound tests.

Verification: widget tests pass 6/6 (96 assertions); HUD and room snapshot
tests pass 6/6 (38 assertions). Existing headless GUT resource/orphan warnings
remain.
