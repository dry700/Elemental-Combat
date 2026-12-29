class_name WeaponPickup
extends Area2D
## A weapon lying in the world (A.4's loadout, made physically pickable).
## All pickup INPUT now lives on the Hud autoload (see hud.gd's pickup
## selection overlay) — this script only tracks proximity
## (_player_in_range, via body_entered/body_exited) and draws the
## in-world prompt/visual. Hud reads _player_in_range and calls
## _do_pickup()/_default_target_is_primary() directly once the player
## has chosen a slot through the overlay (keyboard nav, numeric
## shortcut, or a mouse click on one of its two options).
##
## The weapon PREVIOUSLY in the chosen slot is left behind as a new
## pickup at this same spot — a swap is always reversible, never a
## one-way trade the player didn't mean to make.
##
## Built entirely in code (_ready()/_draw()), same convention as
## Projectile/ReactionZone/SteamCloud/ElementIndicator already use in
## this project, rather than depending on a hand-authored .tscn.

enum Slot { PRIMARY, SECONDARY }

@export var weapon: WeaponStats
## Which slot this pickup is visually marked as ("1"/"2" on its sprite),
## and which slot the overlay highlights BY DEFAULT when it opens —
## overridden entirely once the player actually navigates or clicks a
## different option.
@export var slot: Slot = Slot.PRIMARY

var rune: RuneData = null

const HALF_SIZE: float = 5.0
const PRIMARY_COLOR := Color(0.85, 0.75, 0.3)
const SECONDARY_COLOR := Color(0.4, 0.75, 0.85)
const PROMPT_COLOR := Color(1.0, 1.0, 1.0, 0.9)

var _picked_up: bool = false
var _player_in_range: Player = null


func _ready() -> void:
	add_to_group("weapon_pickups")
	monitoring = true
	collision_layer = 0
	collision_mask = 1  ## Player's own body layer — CharacterBody2D, not an Area2D, so this side must do the watching.
	var shape := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(HALF_SIZE, HALF_SIZE) * 2.0
	shape.shape = rect
	add_child(shape)
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	queue_redraw()


func _on_body_entered(body: Node2D) -> void:
	if _picked_up or weapon == null:
		return
	var player := body as Player
	if player == null:
		return
	_player_in_range = player
	queue_redraw()  ## Draws the "Press F" prompt.


func _on_body_exited(body: Node2D) -> void:
	if body == _player_in_range:
		_player_in_range = null
		queue_redraw()  ## Hides the prompt again.


## The overlay's initial highlight when it opens: prefer whichever slot
## is currently EMPTY (so the common case needs no navigation at all —
## just an immediate confirm), falling back to this pickup's own `slot`
## once both are already full.
func _default_target_is_primary(player: Player) -> bool:
	if player.weapon == null:
		return true
	if player.secondary_weapon == null:
		return false
	return slot == Slot.PRIMARY


## Called by Hud once the player has chosen a slot (keyboard confirm,
## numeric shortcut, or a click on one of the overlay's two options) —
## never called directly from this script's own input handling anymore.
func _do_pickup(player: Player, is_primary: bool) -> bool:
	if _picked_up or weapon == null:
		return false
	_picked_up = true
	var old_rune := player.get_weapon_rune(is_primary)
	var previous := player.swap_weapon(is_primary, weapon, rune)
	if previous != null:
		_spawn_dropped(previous, is_primary, old_rune)
	queue_free()
	return true


## from_slot_primary marks the dropped replacement pickup with whichever
## slot it just vacated, so its own "1"/"2" visual and its own default
## stay accurate to where it actually came from, not to this pickup's
## original `slot`.
func _spawn_dropped(old_weapon: WeaponStats, from_slot_primary: bool, old_rune: RuneData = null) -> void:
	var scene_root := get_parent()
	if scene_root == null:
		return
	var dropped := WeaponPickup.new()
	dropped.weapon = old_weapon
	dropped.rune = old_rune
	dropped.slot = Slot.PRIMARY if from_slot_primary else Slot.SECONDARY
	dropped.global_position = global_position
	scene_root.add_child(dropped)


func _draw() -> void:
	var color := PRIMARY_COLOR if slot == Slot.PRIMARY else SECONDARY_COLOR
	var s := HALF_SIZE
	var pickup_element: StringName = Elements.NONE
	var display_tex: Texture2D = null
	if weapon != null:
		pickup_element = rune.element if rune != null else weapon.innate_element
		display_tex = weapon.weapon_icon if weapon.weapon_icon != null else weapon.weapon_texture
	PickupElementGlow.draw_halo(self, pickup_element, Vector2.ZERO, 8.0)
	if weapon != null and display_tex != null:
		# Draw the actual weapon icon!
		var tex_size = display_tex.get_size()
		var dest_rect = Rect2(-tex_size / 2.0, tex_size)
		draw_texture_rect(display_tex, dest_rect, false)
	else:
		# Fallback to the old colored square if no icon is set
		draw_rect(Rect2(Vector2(-s, -s), Vector2(s, s) * 2.0), color)
		draw_rect(Rect2(Vector2(-s, -s), Vector2(s, s) * 2.0), Color.BLACK, false, 1.5)
		var label := "1" if slot == Slot.PRIMARY else "2"
		draw_string(ThemeDB.fallback_font, Vector2(-4, 5), label, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color.BLACK)
	PickupElementGlow.draw_badge(self, pickup_element, Vector2(12.5, -7.5))
		
	if _player_in_range != null:
		draw_string(ThemeDB.fallback_font, Vector2(-_prompt_width() / 2.0, -s - 14),
				_prompt_text(), HORIZONTAL_ALIGNMENT_CENTER, _prompt_width(), 12, _prompt_color())


func _prompt_text() -> String:
	return "F Pick up"


func _prompt_color() -> Color:
	return PROMPT_COLOR


func _prompt_width() -> float:
	return 60.0
