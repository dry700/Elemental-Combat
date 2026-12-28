# Plan: Individual Black and White Weapon Icons

## Goal

Give every weapon resource in `scripts/resources/weapons/` its own distinct black pixel-art HUD and pickup icon, outlined in white. This is a separate plan from `plan-weapon-sprites.md`, which covers the horizontal `weapon_texture` art used during attacks.

## Project fit

- There are 14 weapon `.tres` resources in `scripts/resources/weapons/`.
- Weapon icons display in HUD and pickup contexts through each resource's `weapon_icon` field.
- Existing weapon icons use 16×16 atlas regions. Keep that cell size and use transparent backgrounds, hard pixel edges, and nearest-neighbor scaling.
- Assign a unique icon to every resource, including training weapons and runed variants. Do not point two weapon resources at the same icon region.
- Use black fill (`#101014` or black), a continuous 1-pixel white (`#FFFFFF`) outer outline, and only sparse black-and-white interior detail.

## Per-resource icon list

Create one 16×16 icon for each resource below. The suggested visual cues keep each icon recognizable when shown at native size.

| Resource | Display name | Distinct silhouette / details |
| --- | --- | --- |
| `dao.tres` | Saber | Single gently curved saber blade with a short guard and grip. |
| `dinh_nam_dao.tres` | Southern Pacification Saber | Long pole with a broad, sweeping blade; visibly different from the hand-held saber. |
| `lien_chau_no.tres` | Repeating Crossbow | Compact stock, cross-limbs, bowstring, and a small top rail. |
| `mau.tres` | Lance | Long straight shaft with a narrow pointed lance head. |
| `quan_dao.tres` | Glaive | Long shaft and broad hooked blade, distinct from the lance and pole saber. |
| `runed_dagger.tres` | Runed Dagger (Fire/Earth) | Short dagger with a clear guard and two small contrasting rune marks. |
| `runed_greatsword.tres` | Runed Greatsword (Metal/Metal) | Broad long blade with a heavy guard and a distinct rune pattern. |
| `song_kiem.tres` | Twin Swords | Two separate short blades crossing or side by side, with both tips visible. |
| `training_bow.tres` | Training Bow | Curved bow with a clearly visible taut string; no crossbow stock. |
| `training_dagger.tres` | Training Dagger | Simple compact blade with a plain grip and guard, distinct from the runed dagger. |
| `training_greatsword.tres` | Training Greatsword | One broad, long blade with a simple guard and no rune marks. |
| `training_hammer.tres` | Training Hammer | Short handle and large rectangular hammer head. |
| `training_spear.tres` | Training Spear | Long narrow shaft with a small symmetrical spear point. |
| `training_staff.tres` | Training Staff | Plain straight staff with blunt ends and no blade or head. |

## Asset and resource approach

1. Draw a 14-cell icon sheet with transparent background, using a 16×16 cell for each icon and consistent spacing/alignment.
2. Keep the sheet's ordering aligned with the table above and add one `AtlasTexture` resource per cell under `assets/sprites/weapons/icons/`.
3. Name the icon resources after their weapon resource, such as `dao_icon.tres`, `training_bow_icon.tres`, and `runed_dagger_icon.tres`.
4. Set the `weapon_icon` field in all 14 weapon resources to that resource's unique atlas region. This includes resources that currently have no explicit icon and would otherwise fall back to `weapon_texture`.
5. Do not change combat stats or attack texture references as part of this icon work.

## Review checklist

- Every one of the 14 weapon resources has a non-null, unique `weapon_icon` reference.
- The 14 regions are exactly 16×16, transparent outside the weapon, and use the same black fill and white outline treatment.
- Every weapon remains identifiable at native resolution; similar weapons differ by silhouette, not merely by small interior markings.
- Training and runed versions have recognizably different details.
- Icons remain legible on light and dark UI backgrounds.
- Existing `weapon_texture` references and combat behavior are unchanged.
