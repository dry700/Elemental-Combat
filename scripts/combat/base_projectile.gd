class_name BaseProjectile
extends Area2D
## Shared travel/lifetime/collision plumbing for every traveling combat
## projectile in this project — previously duplicated near-verbatim
## across Projectile (Ore Surge's fragments) and SkillProjectile
## (Ignite Dart): movement, lifetime countdown, collision shape setup,
## and the "never hit your own wielder" guard. Size (`radius`), speed,
## lifetime, element/charge, and travel `direction` are all set per
## spawn call or defaulted per child class — nothing here is hardcoded
## to one projectile's numbers.
##
## Subclasses implement two things only:
##   _resolve_hit(hurtbox) — what a valid hit actually does, and
##                            whether this projectile is spent or keeps
##                            flying (Ore Surge pierces multiple
##                            targets per A.2; Ignite Dart resolves once
##                            through the full reaction pipeline and is
##                            done) — a genuine behavioural difference,
##                            deliberately not unified here.
##   _draw()               — its own visual.
##
const WorldMotionScript := preload("res://scripts/combat/world_motion.gd")

@export var speed: float = 200.0
@export var lifetime: float = 0.8
@export var element: StringName = Elements.NONE
@export var charge: int = 1
@export var radius: float = 2.5  ## Collision shape size — set per spawn call, or defaulted in a child's _init().

var direction: Vector2 = Vector2.RIGHT
var attacker: Node = null  ## Never hits its own wielder — same guard on every projectile type.

var motion = WorldMotionScript.new()
var _motion_initialized: bool = false
var _lifetime_timer: float = 0.0


func _init() -> void:
	motion.collides_with_one_way = false


func _ready() -> void:
	# Deferred: a projectile can be spawned from WITHIN a physics
	# callback (e.g. Ore Surge's fragments — ElementalCombatant.
	# _spawn_ore_surge_fragments() is called from handle_hit(), itself
	# called from Hitbox._on_area_entered()), meaning this add_child()
	# can run while the physics server is still mid "flush queries" from
	# that very collision. Registering a new CollisionShape2D
	# synchronously in that state throws "Can't change this state while
	# flushing queries" — same underlying issue run_manager.gd's
	# advance_room() already works around with call_deferred(), applied
	# here to whichever specific call actually touches the physics
	# server rather than the whole room-swap.
	call_deferred("_setup_collision")
	area_entered.connect(_on_area_entered)
	queue_redraw()


func _setup_collision() -> void:
	collision_layer = 0
	collision_mask = 2  ## Hurtbox layer — matches Hitbox's own convention.
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = radius
	shape.shape = circle
	add_child(shape)


func _physics_process(delta: float) -> void:
	if not _motion_initialized:
		motion.velocity = direction.normalized() * speed
		_motion_initialized = true
	var terrain_hit: Dictionary = motion.step(self, delta)
	if not terrain_hit.is_empty():
		if _handle_terrain_hit(terrain_hit):
			return
	_lifetime_timer += delta
	if _lifetime_timer >= lifetime:
		_on_expired()


## Virtual — returns true when the projectile expires on terrain contact.
func _handle_terrain_hit(_terrain_hit: Dictionary) -> bool:
	_on_expired()
	return true


## Virtual — called when lifetime runs out. Default frees the node.
## Override in subclasses to run cleanup before (or instead of) freeing.
## SkillProjectile and un-branched Ore Surge fragments are unaffected —
## neither overrides this, so they get the same queue_free() as before.
func _on_expired() -> void:
	queue_free()


func _on_area_entered(area: Area2D) -> void:
	if not (area is Hurtbox):
		return
	var hurtbox := area as Hurtbox
	# Guard: attacker may have been freed (e.g. enemy died while its arrow
	# was still in flight). Skip the owner check if so — orphaned projectiles
	# can hit anyone.
	if attacker != null and is_instance_valid(attacker) and hurtbox.owner != null:
		if hurtbox.owner == attacker:
			return  # Never hit your own wielder.
		if attacker.is_in_group("enemies") and hurtbox.owner.is_in_group("enemies"):
			return  # Friendly fire prevention
			
	_resolve_hit(hurtbox)


## Override point. Base does nothing — a projectile with no override
## simply flies through everything until its lifetime expires.
func _resolve_hit(_hurtbox: Hurtbox) -> void:
	pass
