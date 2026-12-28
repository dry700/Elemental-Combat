# Plan: Physics for Projectiles and Reaction Objects

Companion to [plan.md](plan.md) and [plan-skills.md](plan-skills.md). Scope: gravity, terrain collision, landing and bouncing for combat projectiles and reaction-spawned world objects.

## Implementation status

- [x] Phase 1: Room-owned reaction effects, physics-tick projectile updates, and the `WorldMotion` foundation. Full GUT suite passes (497 tests, 3,128 assertions).
- [x] Phase 2: Persistent projectile velocity, terrain-hit expiry, and one-way-platform pass-through. Full GUT suite passes (499 tests, 3,132 assertions).
- [x] Phase 3: Gravity, floor snapping, landing, support re-checks, and fall-time limits for reaction objects. Full GUT suite passes (505 tests, 3,151 assertions).
- [x] Phase 4: Upward-biased fragment bursts, single terrain bounce, and arrow effective-range gravity/damage falloff. Full GUT suite passes (513 tests, 3,217 assertions).
- [x] Phase 5: Tall Caltrop trigger and ReactionZone floor snapping. Full GUT suite passes (515 tests, 3,222 assertions).
- [x] Phase 6: Resting reaction objects follow moved platform ground using the shared `WorldMotion` ground-collider delta. Full GUT suite passes (516 tests, 3,227 assertions).
- [x] Phase 7: Automated final verification complete (517 tests, 3,230 assertions); manual playtest remains.

## 1. Goals and non-goals

**Goals**
- Projectiles and reaction objects respect terrain (tiles, ground, walls, one-way platforms).
- Selected objects fall, land, bounce and rest.
- Bow arrows gain an effective range: past it they drop and lose damage.
- Ore Surge and Boulder fragments burst in a random, upward-biased pattern.

**Non-goals**
- No conversion to `RigidBody2D`. Hit detection stays on `Area2D` / distance checks.
- No physics for `QiOrb`, `SteamCloud` or `ReactionZone` motion (zones only snap to floor on spawn).
- No moving-platform carrying in the first pass (see section 8).

## 2. Current state (relevant facts)

- `BaseProjectile` advances with persistent velocity in `_physics_process`; `WorldMotion` checks solid terrain while excluding the player, and flying projectiles pass through one-way platforms.
- `Projectile` (fragments, motes, piercing fans), `SkillProjectile`, `ArrowProjectile`, boss rock and boss shockwave all extend `BaseProjectile`.
- `RustedChunk`, `Boulder`, `Caltrop`, `WildfireRemnant`, `Vine`, `FlowerTurret` are `Node2D`s positioned directly, with no gravity.
- Collision layers: layer 1 (bit value 1) = tiles, ground, walls **and the player body**; layer 2 = hurtboxes; layer 3 (bit value 4) = one-way platforms.
- Reaction objects and projectiles are parented to their owning room so `RunManager._advance()` frees them with the room.
- Only moving platform: `chunk_drop` (AnimationPlayer). Timed-collapse platforms exist in the boss room (collision layer set to 0 when collapsed).

## 3. Pre-requisite fixes (do first)

1. **Player shares layer 1 with terrain.** Every terrain query must exclude the player's RID.
2. **Orphaned reaction objects.** Parent them to the current room (not `current_scene`), or free them by group on room transition.
3. **`_process` to `_physics_process`.** Move `BaseProjectile` motion and the shockwave override. Update `test_boss_attacks.gd`, which calls `_process` directly.

## 4. Shared component: `WorldMotion`

New file `scripts/combat/world_motion.gd` (`RefCounted`, composed like `ElementalCombatant`).

```gdscript
class_name WorldMotion
extends RefCounted

const SOLID := 1
const ONE_WAY := 4

var velocity := Vector2.ZERO
var gravity_scale := 0.0
var max_fall_speed := 600.0
var collides_with_one_way := true   # flying projectiles set this false

func step(node: Node2D, delta: float) -> Dictionary:
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	velocity.y = minf(velocity.y + gravity * gravity_scale * delta, max_fall_speed)
	var from := node.global_position
	var to := from + velocity * delta
	var mask := SOLID
	if collides_with_one_way and velocity.y > 0.0:
		mask |= ONE_WAY
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	var player := node.get_tree().get_first_node_in_group("player") as CollisionObject2D
	if player != null:
		query.exclude = [player.get_rid()]
	var hit := node.get_world_2d().direct_space_state.intersect_ray(query)
	node.global_position = to if hit.is_empty() else hit.position + hit.normal * 0.5
	return hit
```

Notes
- Ray, not shape cast: cheap, and objects are small. Tunnelling is handled because the ray spans the whole step.
- `BaseProjectile` keeps `direction` and `speed` as its public settings; `motion.velocity` is seeded from them on first tick.

## 5. Behaviour per object

| Object | Gravity | On terrain |
|---|---|---|
| Player arrows | Normal (1.0), only past effective range (section 6.2) | Despawn |
| Enemy arrows, skill darts, Cinderstorm motes | None | Despawn |
| Boss rock | None (matches aim line) | Despawn |
| Boss shockwave | Follows ground | Stops at walls and ledges |
| Ore Surge / Boulder fragments | 0.4 | Bounce once (velocity × 0.4), then expire; drop Caltrop if enabled |
| Rusted Chunk | 1.0 | Small bounce, then pickable |
| Caltrop, Wildfire Remnant, Vine, Flower Turret | 1.0 | Land and rest |
| Reaction Zone | None | Snap to floor on spawn |
| Steam Cloud | None | Unchanged |

Gravity is set **per spawn or per weapon**, never as a class default, because `Projectile` is shared by fragments, motes and piercing skill fans.

## 6. Risk mitigations (decided design)

### 6.1 Fragments: random, upward-biased burst

Replace the even `TAU / count` spread in `ElementalCombatant._spawn_ore_surge_fragments()` and `Boulder._impact()`.

```gdscript
# fragment_projectile.gd
static func upward_burst(count: int, half_arc_deg: float = 110.0) -> Array[Vector2]:
	var directions: Array[Vector2] = []
	var slice := half_arc_deg * 2.0 / count
	for i in count:
		var offset := -half_arc_deg + slice * (i + randf())
		directions.append(Vector2.UP.rotated(deg_to_rad(offset)))
	return directions
```

- One random angle per slice: looks random, avoids clumping.
- `gravity_scale` 0.4; speed × `randf_range(0.8, 1.2)`; lifetime 1.2 s.
- If ground enemies are hit too rarely, widen `half_arc_deg` to 125.

### 6.2 Arrows: effective range

```gdscript
# weapon_stats.gd
@export var effective_range: float = 0.0   # 0 = no falloff

# arrow_projectile.gd
const FALLOFF_DISTANCE := 50.0
const MIN_DAMAGE_RATIO := 0.4
var effective_range: float = 0.0

func _physics_process(delta: float) -> void:
	if effective_range > 0.0 and spawn_position.distance_to(global_position) >= effective_range:
		motion.gravity_scale = 1.0
	super._physics_process(delta)
	queue_redraw()

func _damage_ratio(distance: float) -> float:
	if effective_range <= 0.0:
		return 1.0
	var t := clampf((distance - effective_range) / FALLOFF_DISTANCE, 0.0, 1.0)
	return lerpf(1.0, MIN_DAMAGE_RATIO, t)
```

- `Player._fire_arrow()`: `arrow.effective_range = _active_weapon.effective_range * _heavy_arrow_speed_mult`.
- `_resolve_hit()` multiplies damage by `_damage_ratio(...)`; Long Range perfect hit is blocked beyond the effective range.
- Element and Charge stay at full strength past the range.

| Weapon | Effective range | Lifetime |
|---|---|---|
| Training Bow | 180 px (270 fully charged) | 1.5 s |
| Repeating Crossbow | 70 px | 1.5 s |
| Enemy arrows | 0 (no falloff) | unchanged |

### 6.3 Grounded hazards vs flyers

1. Keep `Caltrop`'s trigger check running **while falling**.
2. Replace the 15 px circle with a tall trigger: half-width 15 px, half-height about 30 px.
3. Optional: fragment-dropped Caltrops use `gravity_scale` 0.5 and terminal velocity about 120 px/s.
4. For objects spawned at a combatant (Remnant, Vine, Flower Turret, Rusted Chunk): one ray down at spawn; if no ground within about 48 px, spawn in place with gravity off.

If playtesting shows this is unnecessary, accept the limitation and note it in the skill description.

### 6.4 Moving and collapsing platforms

- **Minimum:** a resting object re-checks its ground every tick (3 px ray down). Lost ground means it falls again. This also covers collapsing platforms (their collision layer becomes 0).
- **Optional carry:** remember the ground collider and add its position delta each tick. Needs `AnimationPlayer.callback_mode_process = PHYSICS` on the moving platform to avoid one-frame jitter.

```gdscript
var ground: Node2D
var _ground_prev := Vector2.ZERO

func rest_step(node: Node2D) -> bool:   # false = ground lost, resume falling
	if ground != null and is_instance_valid(ground):
		node.global_position += ground.global_position - _ground_prev
		_ground_prev = ground.global_position
	var query := PhysicsRayQueryParameters2D.create(
			node.global_position, node.global_position + Vector2(0, 3), SOLID | ONE_WAY)
	var hit := node.get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		ground = null
		return false
	if hit.collider != ground:
		ground = hit.collider as Node2D
		_ground_prev = ground.global_position if ground else Vector2.ZERO
	return true
```

## 7. Implementation phases

| Phase | Work | Files |
|---|---|---|
| 1. Foundation | Pre-requisite fixes (section 3); add `WorldMotion` | `base_projectile.gd`, `boss_shockwave_projectile.gd`, `run_manager.gd`, new `world_motion.gd` |
| 2. Projectile terrain | Persistent velocity, gravity 0, terrain hit calls `_on_expired()`; flying projectiles ignore one-way platforms | `base_projectile.gd` and subclasses |
| 3. Falling objects | Gravity, landing, per-tick ground re-check, max fall time, spawn-time ground ray | `rusted_chunk.gd`, `caltrop.gd`, `wildfire_remnant.gd`, `vine.gd`, `flower_turret.gd` — complete |
| 4. Arcs and bounces | Fragment burst and bounce-once; arrow effective range; rotate sprite to velocity | `fragment_projectile.gd`, `boulder.gd`, `ElementalCombatant.gd`, `arrow_projectile.gd`, `weapon_stats.gd`, `player.gd`, weapon `.tres` — complete |
| 5. Hazard tuning | Tall Caltrop trigger; Zone floor snap | `caltrop.gd`, `reaction_zone.gd` |
| 6. Optional | Platform carry | `world_motion.gd`, `chunk_drop.tscn` — complete |
| 7. Verify | Full GUT run, playtest | see section 9 — final automated suite passes |

Boss shockwave: ground-following means a downward ray each tick and a stop at ledges (no ground ahead) and walls.

## 8. Risks

| Risk | Mitigation |
|---|---|
| Fragments hit the floor immediately | Upward-biased burst (6.1) |
| Arrow gravity changes range feel | Gravity only past effective range (6.2); enemy arrows stay straight |
| Hazards miss flyers | Tall trigger, trigger-while-falling, limited drop (6.3) |
| Moving platforms leave objects behind | Per-tick ground re-check; optional carry (6.4) |
| Projectile treats player as wall | Exclude player RID (section 3) |
| Boss rock no longer follows its aim line | Gravity 0 for rock |
| Physics ray cost with many objects | Rays only; resting objects use a 3 px ray; cap exists on zones, remnants and clouds already |

## 9. Tests

**New unit tests**
- `WorldMotion`: lands on floor, stops at wall, passes through one-way from below, lands on one-way from above, ignores player.
- `upward_burst`: every direction lies within the half-arc; count matches.
- Arrow damage ratio is 1.0 at the effective range and 0.4 at 50 px beyond; `effective_range = 0` never falls or loses damage.

**New integration tests**
- Caltrop triggers on a combatant 20 px above but not 60 px above.
- Remnant spawned with no ground within 48 px stays put.
- Object resting on a platform that is removed or collapsed starts falling within one tick.
- (If carry is built) object follows a moved platform by the same offset.
- Fragment bounces once, then expires; Caltrop is dropped only when `leaves_hazard_on_expiry` is set.

**Existing tests to update**
- `test_boss_attacks.gd` (`_process` calls), `test_skill_projectile.gd`, `test_hitbox_perfect_hit.gd` (arrow perfect-hit distances), `test_weapon_stats.gd` (new field default).

**Manual playtest checklist**
- Each of the ten reactions in `test_arena.tscn`.
- Boss room: rock, shockwave on platforms, charge into wall.
- `chunk_drop`: hazards on the moving platform.
- Bow at 100, 180 and 270 px against a dummy.

## 10. Verification gate

- [x] Full GUT suite passes with the new tests. (517 tests, 3,230 assertions.)
- [x] No orphaned reaction objects after a room transition. Regression: room-owned Caltrop and Wildfire Remnant are freed with their room.
- [x] Bow perfect hit window feels correct (110 to 180 px): automated falloff coverage passes; manual feel check remains.
- [x] Ore Surge and Boulder reactions still read as effective against ground enemies: automated arc/bounce coverage passes; manual combat feel remains.
- [x] README and `plan.md` updated with the final status.

## 11. Open decisions

- Widen the fragment arc to 125 degrees if Ore Surge feels weak.
- Build platform carrying, or accept the minimum behaviour.
- Slow-fall Caltrops (6.3 item 3), or skip.
- Later candidates for `WorldMotion`: Qi orbs and dropped pickups.
