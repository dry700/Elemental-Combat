extends GutTest
## Integration tests for Hud's weapon/skill pickup selection overlay —
## opening on "pickup" (F), navigating, confirming via F/1/2/click, and
## closing without equipping. Uses the real Hud singleton (same
## reasoning as test_hud_pickup_prompts.gd) and forces Hud._player
## directly rather than waiting a frame for _refresh_player_ref().

var player: Player
var pickup: WeaponPickup

const SaveTestIsolation := preload("res://test/helpers/save_test_isolation.gd")

var _original_save_path: String

func before_all():
	_original_save_path = SaveManager._save_path

func after_all():
	SaveTestIsolation.restore(_original_save_path)

func before_each():
	SaveTestIsolation.isolate()
	var player_scene: PackedScene = load("res://scenes/player/player.tscn")
	player = player_scene.instantiate()
	add_child_autofree(player)
	pickup = WeaponPickup.new()
	pickup.weapon = WeaponStats.new()
	pickup.weapon.weapon_name = "Test Blade"
	add_child_autofree(pickup)
	Hud._player = player

func after_each():
	Hud._close_overlay()
	Hud._active_weapon_pickup = null
	Hud._player = null

func test_opening_overlay_sets_active_and_targets_the_pickup():
	pickup._on_body_entered(player)
	Hud._open_overlay(pickup, true)
	assert_true(Hud.is_overlay_active())
	assert_eq(Hud._overlay_pickup, pickup)

func test_confirm_equips_the_selected_slot_and_closes_overlay():
	var original := player.weapon
	Hud._open_overlay(pickup, true)
	Hud._overlay_selected_primary = true
	Hud._confirm_overlay_selection()
	assert_eq(player.weapon, pickup.weapon)
	assert_ne(player.weapon, original)
	assert_false(Hud.is_overlay_active())

func test_confirm_targeting_secondary_leaves_primary_untouched():
	var original_primary := player.weapon
	Hud._open_overlay(pickup, true)
	Hud._overlay_selected_primary = false
	Hud._confirm_overlay_selection()
	assert_eq(player.secondary_weapon, pickup.weapon)
	assert_eq(player.weapon, original_primary)

func test_mouse_click_on_an_option_selects_and_confirms_immediately():
	Hud._open_overlay(pickup, true)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	Hud._on_overlay_option_gui_input(event, false)
	assert_eq(player.secondary_weapon, pickup.weapon)
	assert_false(Hud.is_overlay_active())

func test_skill_slot_renders_icon_and_cooldown_overlay_ratio():
	var skill := SkillData.new()
	skill.skill_name = "Icon Skill"
	skill.cooldown = 10.0
	skill.icon = GradientTexture2D.new()
	player.skill_1 = skill
	Hud._update_skill_slots()
	var box: Control = Hud._skill_1_box
	var icon := box.find_child("SkillIcon", false, false) as TextureRect
	var overlay := box.find_child("SkillCooldownOverlay", false, false) as ColorRect
	assert_eq(icon.texture, skill.icon)
	assert_false(overlay.visible, "ready skills should have no cooldown fill")
	player._skill_cooldowns[skill] = 5.0
	Hud._update_skill_slots()
	assert_true(overlay.visible)
	assert_almost_eq(overlay.size.y, box.size.y * 0.5, 0.1)

func test_passive_pickup_shows_single_card_and_replaces_passive_slot():
	var previous := SkillData.new()
	previous.skill_name = "Current Passive"
	previous.is_passive = true
	previous.function = SkillData.Function.PASSIVE
	player.passive_skill = previous
	var passive_pickup := SkillPickup.new()
	passive_pickup.skill = SkillData.new()
	passive_pickup.skill.skill_name = "New Passive"
	passive_pickup.skill.is_passive = true
	passive_pickup.skill.function = SkillData.Function.PASSIVE
	passive_pickup._on_body_entered(player)
	add_child_autofree(passive_pickup)

	Hud._open_overlay(passive_pickup, false)
	Hud._update_overlay_visuals()

	assert_eq(Hud._overlay_kind, Hud.OverlayKind.PASSIVE)
	assert_false(Hud._overlay_row_2.visible, "passive pickup should only show one replace card")
	assert_false(Hud._overlay_card_2.visible)
	assert_true(Hud._overlay_card_1.visible)
	Hud._confirm_overlay_selection()

	assert_eq(player.passive_skill, passive_pickup.skill)
	assert_false(Hud.is_overlay_active())

func test_passive_hud_slot_has_marker_but_no_key_or_cooldown_overlay():
	var passive := SkillData.new()
	passive.skill_name = "Passive Test"
	passive.is_passive = true
	passive.function = SkillData.Function.PASSIVE
	player.passive_skill = passive

	Hud._update_skill_slots()

	var marker := Hud._passive_box.find_child("PassiveMarker", false, false) as Label
	assert_not_null(marker)
	assert_eq(marker.text, "PASSIVE")
	assert_null(Hud._passive_box.find_child("SkillCooldownOverlay", false, false))
	assert_null(Hud._passive_box.find_child("SkillKeyLabel", false, false))

func test_passive_pickup_prompt_does_not_show_active_skill_key_prompts():
	var passive_pickup := SkillPickup.new()
	passive_pickup.skill = SkillData.new()
	passive_pickup.skill.is_passive = true
	passive_pickup.skill.function = SkillData.Function.PASSIVE
	add_child_autofree(passive_pickup)
	Hud._active_skill_pickup = passive_pickup

	Hud._update_pickup_prompts()

	assert_true(Hud._passive_prompt.visible)
	assert_false(Hud._skill_1_prompt.visible)
	assert_false(Hud._skill_2_prompt.visible)
	Hud._active_skill_pickup = null

func test_close_overlay_does_not_equip_anything():
	var original := player.weapon
	Hud._open_overlay(pickup, true)
	Hud._close_overlay()
	assert_eq(player.weapon, original)
	assert_false(Hud.is_overlay_active())

func test_cannot_open_overlay_while_player_is_attacking():
	player.state = Player.State.ATTACK
	assert_false(Hud._can_open_overlay())
