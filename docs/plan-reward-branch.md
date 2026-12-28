# Reward Branch Upgrade Plan

Follow-up to [P17 - Map generation rework plan](P17%20%E2%80%94%20Map%20generation%20rework%20plan.md). This plan improves the existing optional reward branch without changing the map layout or fixed shop sequence.

## Goal

Give the reward branch three clear outcomes:

1. A small cache: modest Qi and one weapon rune.
2. A big cache: more Qi and two weapon runes.
3. A combat challenge: a seeded choice between the existing mini-boss rotation and a small enemy swarm, followed by the big-cache reward.

The room's outcome and loot must remain the same after save/resume or leaving and returning to the room. Rewards must not be granted twice.

## Implementation status

- [x] Phase 0 - reward outcome/state enums, seeded outcome roll, and payload validation are implemented. Unit suite passes (259 tests).
- [x] Phase 1 - roll and persist branch outcomes.
- [x] Phase 2 - cache tiers, opening chest, and claim persistence implemented; full GUT suite passes (558 tests).
- [x] Phase 3 - seeded mini-boss/swarm encounters and defeat-gated final cache implemented; full GUT suite passes (562 tests).
- [ ] Phase 4 - final reward balance and manual verification remain.

## Decisions and starting balance

- **Equipment:** Reuse the current `RunePickup` and weapon-target `RuneData`; do not add weapons, skills, passive slots, or a new inventory.
- **Combat branch:** Choose either one mini-boss or one enemy swarm using the saved map seed.
- **Initial outcome weights:** 50% small cache, 30% big cache, 20% combat challenge. Split the combat outcome evenly between mini-boss and swarm.
- **Starting Qi amounts:** 15 Qi for the small cache, 30 Qi for the big cache, and 40 Qi in the final challenge cache. These are tuning starting points, not permanent balance requirements. Enemy kill drops remain separate.
- **Big-cache equipment:** Two independently rolled weapon runes, each assigned a stable pickup identity. Avoid a new rune rarity system for this pass.
- **Chest presentation:** Add a short, one-shot opening animation using simple layered/vector art; do not require new sprite assets.
- **Scope:** Keep the existing reward dead-end and room geometry. Do not change the fixed shop sequence or ordinary combat-room population.

## Current behavior and gaps

- `MapGenerator.generate()` currently chooses only `"chest"` or `"mini_boss"` and persists that kind plus a single `reward_cleared` flag.
- The chest branch creates a decorative chest and one weapon-rune pickup. It does not award Qi.
- The current chest is a single static `Polygon2D`; it has no lid, open state, or animation.
- The mini-boss branch uses the existing seeded mini-boss rotation and mini-boss stats (currently 20 Qi), but does not produce a follow-up cache.
- The mini-boss is treated as cleared on `tree_exiting`; room cleanup or another non-defeat removal can therefore be mistaken for victory.
- Rune element selection uses the map RNG, but `RuneRoller.default().roll()` uses its own randomized RNG unless one is passed. Rebuilding the room can therefore change the actual rune.
- A single cleared flag cannot represent an opened chest with Qi already claimed but rune pickups still waiting to be collected.

## Data and state design

Extend the saved `map_structure` with a backward-compatible reward payload:

- `reward_kind`: `small_cache`, `big_cache`, `mini_boss`, or `swarm`.
- `reward_seed` or equivalent deterministic seed for generating the payload.
- `reward_payload`: Qi amount and serialized rune data for each equipment pickup.
- `reward_state`: enough state to distinguish a sealed cache, active encounter, post-encounter cache, and fully claimed branch.
- Per-reward claim state so Qi is awarded once and each rune pickup is restored only while it remains unclaimed.

Roll and serialize the payload once. Pass a deterministic `RandomNumberGenerator` into `RuneRoller.roll()`; do not depend on the default randomized RNG when creating persistent branch loot.

Increment the map-structure schema version and continue loading version-1 saves:

- Map legacy `"chest"` saves to the small-cache path while preserving their existing `reward_cleared` value.
- Map legacy `"mini_boss"` saves to the mini-boss path. If already cleared, do not create a new post-boss cache for that old save.
- Preserve saved layout/chunk assignments and never reroll a saved reward payload during load.

## Implementation phases

### Phase 0 - Define and validate reward data

- Add typed constants or an enum for reward outcomes and branch states.
- Define and validate the serialized payload shape, including Qi amount, rune dictionaries, and claim flags.
- Add a pure seeded roll helper for the three top-level outcomes and the mini-boss/swarm subtype.
- Validate unknown reward kinds and malformed optional data safely while retaining legacy load behavior.

**Gate:** Same seed and inputs yield the same outcome and payload; old version-1 maps still load.

### Phase 1 - Roll and persist branch outcomes [x]

- Update `MapGenerator.generate()`, `to_dict()`, and `load_layout()` to store the selected reward kind, subtype, payload, and progress.
- Keep the reward branch selection deterministic and independent of chunk scene load order.
- Ensure `RunManager`'s existing map-structure save path carries the new fields without adding a separate save mechanism.

**Gate:** Save/load round-trips the outcome and payload exactly, including partially claimed rewards.

### Phase 2 - Implement the two cache tiers [x]

- Replace the inline decorative chest setup in `ProceduralRoomController._populate_reward_branch()` with a small reusable reward-chest component.
- Reuse the existing F-interaction/pickup conventions; do not add a new HUD menu.
- Build the visual from a chest base and a lid on a hinge pivot. Add a one-shot `open` animation with a brief lid rotation and small visual reveal; keep all animated tracks visual-only.
- Trigger the animation once after a valid interaction. Disable further interaction while opening, and spawn the saved prize when the animation finishes.
- Persist the closed/opening/open state. If a save or room unload interrupts the animation, restore the chest in its open state and finish any unclaimed reward delivery without replaying or duplicating Qi.
- On the first successful open, award the chest's Qi once through `UpgradeManager.award_qi()` and spawn the saved rune pickup(s).
- Small cache: 15 Qi and one rune. Big cache: 30 Qi and two runes.
- Track successful rune pickups explicitly. Do not infer a pickup from `tree_exiting`, since a room transition also frees nodes.
- On re-entry, restore only unclaimed rune pickups and never re-award Qi already granted.

**Gate:** Both tiers play the open animation once, deliver exactly their configured rewards, and resume correctly after partial collection and save/resume.

### Phase 3 - Add the combat challenge outcomes [x]

- Keep the current mini-boss rotation for the mini-boss subtype.
- Add a small, fixed-size swarm assembled from existing enemy scenes/stats; use deterministic composition and normal loop scaling. Keep the challenge out of the regular room population budget.
- Expose a reliable defeat signal for tracked encounter enemies. Complete the challenge only when all required enemies are defeated, not when the room or enemy nodes are merely freed.
- After either encounter is defeated, transition the branch to its post-encounter big cache (40 Qi and two weapon runes).
- Prevent the cache from spawning until the encounter is complete; preserve encounter and reward state across save/resume.

**Gate:** Mini-boss and swarm branches cannot grant the final prize early or more than once; leaving/reloading an active encounter does not count as a victory.

### Phase 4 - Tests and balance check

Add focused coverage in `test/unit/test_map_generator_snapshot.gd`, `test/unit/test_chunk_diversity.gd`, and a reward-branch integration test:

- Deterministic outcome and loot rolls for a given seed; outcome proportions remain within a broad tolerance over a large seed sample.
- Version-1 migration and version-2 round-trip for every outcome and progress state.
- Small and big cache Qi and rune counts, including the no-duplicate Qi and partial-pickup cases.
- Chest starts closed; a valid interaction plays the opening animation once, then reveals the reward; repeated input and interrupted/reloaded opening do not duplicate rewards.
- Mini-boss and swarm completion unlock the same final cache only after all enemies are defeated.
- Room teardown, save/resume, and re-entry do not mark encounters complete or duplicate rewards.

Run focused tests followed by the full GUT suite. Manually play each outcome and tune the proposed weights and Qi values against existing upgrade costs and the mini-boss's current 20 Qi drop.

**Completion gate:** All automated tests pass; each branch is understandable in play; saved branches retain their outcome and unclaimed rewards.

## Out of scope

- New equipment categories or a new inventory/choice screen.
- Changes to normal enemy drops, the main-path enemy budget, map dimensions, room geometry, or the fixed shop sequence.
- A new general-purpose wave/quest framework; the swarm controller should be local to this reward branch.

## Relevant files

- `scripts/world/map_gen/map_generator.gd`
- `scripts/world/map_gen/procedural_room_controller.gd`
- `autoloads/run_manager.gd`
- `autoloads/upgrade_manager.gd`
- `scripts/world/reward_chest.gd` (new)
- `scenes/world/reward_chest.tscn` (new)
- `scripts/items/rune_pickup.gd`
- `scripts/resources/runes/rune_roller.gd`
- `scenes/world/enemy_spawn_point.gd`
- `scripts/resources/enemies/mini_boss_stats.tres`
- `test/unit/test_map_generator_snapshot.gd`
- `test/unit/test_chunk_diversity.gd`
- New reward-branch integration tests
