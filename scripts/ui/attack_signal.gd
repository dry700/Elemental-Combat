class_name AttackSignal
extends RefCounted
## Brief high-contrast "!" telegraph emitted above an enemy when it begins an attack.

const NORMAL_COLOR := Color(1.0, 0.90, 0.25, 1.0)
const SPECIAL_COLOR := Color(1.0, 0.50, 0.90, 1.0)
const OUTLINE_COLOR := Color(0.0, 0.0, 0.0, 1.0)
const MIN_DURATION := 0.25
const DEFAULT_OFFSET := Vector2(0.0, -28.0)


static func spawn(
	parent: Node2D,
	offset: Vector2 = DEFAULT_OFFSET,
	duration: float = 0.45,
	is_special: bool = false
) -> Label:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return null

	var lbl := Label.new()
	lbl.name = "AttackSignal"
	lbl.text = "!"
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.grow_horizontal = Control.GROW_DIRECTION_BOTH
	lbl.grow_vertical = Control.GROW_DIRECTION_BOTH
	lbl.z_index = 20
	lbl.add_theme_font_size_override("font_size", 16 if is_special else 14)
	lbl.add_theme_color_override("font_color", SPECIAL_COLOR if is_special else NORMAL_COLOR)
	lbl.add_theme_color_override("font_outline_color", OUTLINE_COLOR)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = offset
	lbl.pivot_offset = Vector2(4.0, 8.0)
	lbl.scale = Vector2(0.6, 0.6)
	lbl.add_to_group("attack_signals")
	parent.add_child(lbl)

	var total := maxf(duration, MIN_DURATION)
	var pop_time := minf(0.09, total * 0.28)
	var settle_time := minf(0.07, total * 0.20)
	var fade_time := maxf(0.10, total * 0.35)
	var fade_delay := maxf(0.0, total - pop_time - fade_time)

	var tween := lbl.create_tween()
	tween.tween_property(lbl, "scale", Vector2(1.25, 1.25), pop_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(lbl, "position:y", offset.y - 6.0, pop_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tween.tween_property(lbl, "scale", Vector2.ONE, settle_time).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(lbl, "modulate:a", 0.0, fade_time).set_ease(Tween.EASE_IN).set_delay(fade_delay)
	tween.tween_callback(lbl.queue_free)
	return lbl
