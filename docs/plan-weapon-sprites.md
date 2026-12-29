# Plan: Black and White Weapon Attack Sprites

## Goal

Create horizontal black pixel-art attack sprites with crisp white outlines for the bow, crossbow, dagger, sword, hammer, axe, and staff. Keep each weapon immediately recognizable at the project's existing sprite scale and readable over gameplay backgrounds. HUD and pickup icons are planned separately in `plan-weapon-icons.md`.

## Existing project fit

- Weapon resources use `weapon_texture` images for horizontal attack animations. HUD and pickup display uses `weapon_icon` and is covered by the separate icon plan.
- Current attack textures vary from 12×3 to 50×20 pixels.
- Preserve the established attack texture paths under `assets/sprites/weapons/` when integrating the final art.
- Use transparent backgrounds and hard pixel edges; avoid filtering, antialiasing, gradients, or soft shadows.

## Visual rules

- Fill weapon shapes with near-solid black (`#101014` or black), with a clean, continuous 1-pixel white (`#FFFFFF`) outside outline.
- Keep internal detail sparse and black/white only: small white glints or divisions may clarify blade, grip, bowstring, and head shapes without weakening the silhouette.
- Use consistent outline thickness and pixel scale across all seven designs.
- Keep each weapon horizontally oriented and centered in its attack texture canvas, with enough transparent margin to prevent clipping.
- Give each silhouette a distinct profile: curved bow and visible string; compact crossbow with clear stock, cross-limbs, and string; pointed dagger; longer straight sword; broad-headed hammer; recognizable crescent or wedge axe head; and a plain straight staff with blunt ends.

## Attack texture set

Create seven horizontal attack textures using the current pool's proportions as a guide. Choose the canvas per silhouette within the existing range (12×3 to 50×20), keeping the visible weapon fully inside the canvas. Use `greatsword.png` (35×10) as the length reference for the hammer and axe; do not use `kim_greatsword.png` (16×5) as their size reference. Suggested starting canvases are dagger 25×6, sword 35×10, hammer 35×10, axe 35×12, bow 20×16, crossbow 24×14, and staff 16×5; adjust height a few pixels if needed for clean outlines and clear shapes.

Suggested attack texture names: `bow.png`, `crossbow.png`, `dagger.png`, `sword.png`, `hammer.png`, and `axe.png`. The staff already uses `moc_staff.png` in `training_staff.tres`; update that image in place and preserve its existing resource path. For other weapons, if an existing path already serves a resource, update it in place only after confirming all references.

## Generation workflow

1. Draft the seven horizontal silhouettes as a visual set, with consistent black fill and white outline.
2. Review silhouettes at native size and at the game's integer-scaled display size. Simplify details that merge or disappear.
3. Keep each texture's proportions suited to its weapon and current animation use.
4. Export lossless PNGs with transparency and nearest-neighbor scaling only. Verify the palette contains only transparent pixels, black, and white.
5. Connect bow, crossbow, saber/sword, dagger, hammer, and staff textures to their matching weapon resources, preserving combat behavior and other resource fields. Keep the axe image as a standalone asset until the project has an axe `WeaponStats` resource.

## Review checklist

- All seven weapons are distinguishable by silhouette at their attack texture size without relying on color.
- Attack textures read horizontally and fit their selected canvas without clipping.
- Black interiors remain legible against both light and dark UI/game backgrounds because the white outline stays continuous.
- No weapon resource points at a missing or unintended image.
- Existing palette and pixel-art rules in `assets/sprites/ART_DIRECTION.md` are checked for compatibility before final integration; this set intentionally uses the requested black-and-white treatment.
