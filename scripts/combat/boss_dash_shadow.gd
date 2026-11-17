class_name BossDashShadow
extends Node2D
## Short-lived, element-tinted afterimage silhouette for the Boss dash/charge attack.

const LIFETIME: float = 0.22
const INITIAL_OPACITY: float = 0.45

var _elapsed: float = 0.0
var _visual_node: CanvasItem


func setup(boss: Boss, tint: Color) -> void:
	add_to_group("boss_dash_shadows")
	if boss == null:
		return
	global_position = boss.global_position

	var sprite_source: Sprite2D = null
	if boss.visual != null:
		for child in boss.visual.get_children():
			if child is Sprite2D and child.visible and child.texture != null:
				sprite_source = child
				break

	if sprite_source != null:
		var ghost_sprite := Sprite2D.new()
		ghost_sprite.texture = sprite_source.texture
		ghost_sprite.region_enabled = sprite_source.region_enabled
		ghost_sprite.region_rect = sprite_source.region_rect
		ghost_sprite.offset = sprite_source.offset
		ghost_sprite.scale = sprite_source.scale * boss.visual.scale
		ghost_sprite.centered = sprite_source.centered
		ghost_sprite.modulate = Color(tint.r, tint.g, tint.b, INITIAL_OPACITY)
		ghost_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_visual_node = ghost_sprite
		add_child(ghost_sprite)
	else:
		var poly := Polygon2D.new()
		if boss.visual_polygon != null:
			poly.polygon = boss.visual_polygon.polygon
			poly.scale = boss.visual_polygon.scale
		else:
			poly.polygon = PackedVector2Array([Vector2(-8, -12), Vector2(8, -12), Vector2(8, 12), Vector2(-8, 12)])
			poly.scale = Vector2(float(boss.facing), 1.0)
		poly.color = Color(tint.r, tint.g, tint.b, INITIAL_OPACITY)
		_visual_node = poly
		add_child(poly)


func _process(delta: float) -> void:
	_elapsed += delta
	var fade := clampf(1.0 - _elapsed / LIFETIME, 0.0, 1.0)
	if _visual_node != null:
		_visual_node.modulate.a = fade
	if _elapsed >= LIFETIME:
		queue_free()
