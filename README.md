# Elemental Roguelike

A Godot 4.7 action-combat roguelike built around elemental reactions, charge resolution, procedural room generation, and a per-run Qi upgrade economy.

## Current implementation status

The project is beyond the initial prototype stage. The verified codebase includes:

- Fresh loop-1 runs start in the Start Room; F rolls the loadout, then the tutorial opens if it has not been completed
- Armor mitigation and `ArmorBuffEffect`
- Delayed player death and run-loss tracking
- Shared `CCResistance` handling for control effects
- Rune data, pickups, and slot-based rune persistence
- HUD pickup flow, loadout selection, run summary, and main menu
- Procedural room generation with open exits and guaranteed dead-end shop branches
- In-world shop containing `ShopStation` upgrade menu, paid Restore card, free baseline rune, and priced weapon stalls
- Fifteen active skills across five elements, with burst, fan, dash, armor buffs, cooldown HUD, shop stock, and elemental drops
- Run loop persistence and enemy/boss scaling across loops (`1.0 + 0.25 * (loop - 1)`)
- `UpgradeManager` with tuned Qi economy numbers and spend tracking
- Perfect Hit windows for the weapon roster, including six shop-unlock weapons and a five-arrow scattershot crossbow
- Hold-and-release Heavy Hits for the bow, greatsword, and hammer
- Support enemies, starting with a shielder that protects nearby allies and retreats from the player
- Runtime debug instrumentation (`[RUNLOG]`) logging room performance metrics
- P19 projectile and reaction physics: terrain-safe physics ticks, falling and resting objects, upward fragment arcs, arrow effective range, grounded hazard tuning, and moving-platform carry

P14 (Skill system expansion) is implemented. The implementation matches the design contract in [Design.md](docs/Design.md); an interactive playtest checkpoint remains for the next game session.

## Opening the project

1. Open Godot 4.7.x.
2. Import this folder as a project.
3. Run the project from the editor or from the root startup scene.

## Controls

- Move: A/D or Left/Right
- Jump: Space
- Dodge: Left Shift
- Attack: left click / right click
- Skills: Q / E
- Pickup / Shop / Loadout Station interaction: F (proximity-driven; pickups prioritize)
- Choose slot / Swap: Tab
- Inspect rune: I

## Testing

Run the full suite in headless mode with:

`& "E:\game-engine\Godot_v4.7.1-stable_win64.exe\Godot_v4.7.1-stable_win64_console.exe" --headless --path "E:\FYP\elemental_roguelike\elemental_roguelike" -s addons/gut/gut_cmdln.gd -gdir=res://test -ginclude_subdirs -gexit`

Current verification status: 495/495 tests passed, 3,116 assertions, 0 failures. Godot reports existing headless shutdown resource diagnostics.

## Save data

Save data is handled by `SaveManager` and includes meta-progression, run history, and in-progress run state (including the procedural map layout, loop count, active upgrade state, and whether the Start Room loadout has been rolled). Qi and purchased ranks remain per-run state and are intentionally excluded from persistent meta-progression.

## Design and planning docs

- [Design.md](docs/Design.md) — the implementation source of truth
- [AGENT_PLAN.md](AGENT_PLAN.md) — active checklist for phase work
- [plan.md](plan.md) — current execution log and verified status
- [plan-boss.md](plan-boss.md) — Boss Overhaul: Thổ Ngưu specification
- [plan-skills.md](plan-skills.md) — Skills Rework specification (passive slot, Flame Dash ram, unique signatures)
- [plan-upgrades.md](plan-upgrades.md) — Playstyle Upgrades specification (9 playstyle upgrades, Finisher rework, shop card filtering)
- [docs/plan-elemental_roguelike.md](docs/plan-elemental_roguelike.md) — roadmap summary aligned with the current design contract
- [docs/P12_RUN_OPTIMIZATION_PLAN.md](docs/P12_RUN_OPTIMIZATION_PLAN.md) — run optimization and economy tuning specification
