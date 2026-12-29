# Plan: Elemental Glow for Pickup Items

## Goal

Give in-world weapon, skill, and rune pickups a restrained pixel-style glow that signals the item's element before the player opens the pickup overlay. Keep the item silhouette and current pickup-slot markers easy to read.

## Existing project fit

- `WeaponPickup` draws a weapon icon or weapon texture and a primary/secondary slot frame.
- `SkillPickup` draws the skill icon or a circle fallback. Shop skill and weapon pickups inherit these visuals.
- `RunePickup` draws a target-type shape and already displays an `ElementIndicator` glyph above itself.
- `ElementIndicator.ELEMENT_COLOR` is the source of truth for element colors. Reuse its colors and glyphs instead of making another palette.
- The current pickup visuals are built in code, so implement the glow as a small reusable pickup visual helper rather than requiring a new scene for each pickup type.

## Element source

Resolve the glow element from the item data:

| Pickup | Element used for glow |
| --- | --- |
| Weapon | The carried rune's element when the pickup includes a rune; otherwise `weapon.innate_element`. |
| Skill or passive | `skill.element`. |
| Rune | `rune.element`. |

`Elements.NONE` gets no elemental tint or glyph. Keep its existing neutral pickup appearance.

## Visual direction

- Draw a compact, layered halo behind the pickup: a close bright rim and a wider, low-opacity outer band. Keep it within a few pixels of the item's 16×16 icon or current world silhouette.
- Use the exact element color from `ElementIndicator.ELEMENT_COLOR` and preserve the current black silhouette and white icon outlines above the halo.
- Add a small element glyph next to or just above weapon and skill pickups, using `ElementIndicator.draw_glyph`. Keep RunePickup's existing glyph and place the halo behind it.
- Preserve WeaponPickup's primary/secondary frame colors and SkillPickup's Q/E or passive identity. These show slot/type; the glow shows element.
- Keep the glow steady or give it a slow, low-amplitude breathing pulse. Avoid flashing, rapid hue cycling, or a halo bright enough to obscure nearby pickups and VFX.
- Do not recolor the item art itself. The element cue should remain separate from the weapon/skill silhouette.

## Implementation outline

1. Add a reusable `PickupElementGlow` visual helper that accepts an element and draws the halo plus optional glyph from the shared element palette.
2. Add one element-resolution function or a small shared utility so weapon, skill, and rune pickups choose their tint consistently, including rune-equipped weapon drops.
3. Place the helper behind each pickup's icon/shape in `WeaponPickup`, `SkillPickup`, and `RunePickup`; shop variants inherit the same behavior.
4. Refresh the helper when pickup data changes, such as `RunePickup.set_rune()` or a dropped weapon carrying a rune. Keep `Elements.NONE` neutral.
5. Keep pickup prompts and selection behavior unchanged. Check the glow against primary/secondary slot frames and the existing `ElementIndicator` glyph.

## Review checklist

- Each of the five elements uses the exact shared color and matching glyph.
- Weapon, skill, passive, and rune pickups show the correct item element, including a weapon pickup carrying a rune.
- Non-elemental items show no elemental glow.
- Black/white sprite silhouettes, pickup prompts, and slot/type markers remain readable over bright and dark room backgrounds.
- RunePickup does not show duplicate or overlapping element glyphs.
- The pulse remains subtle during combat and does not distract from active VFX.
- Shop pickup variants receive the glow through their existing inheritance.
