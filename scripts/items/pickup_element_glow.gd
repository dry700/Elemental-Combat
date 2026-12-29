class_name PickupElementGlow
extends RefCounted
## Shared low-key elemental halo and badge for in-world pickups.

static func draw_halo(canvas_item: CanvasItem, element: StringName, center: Vector2 = Vector2.ZERO, radius: float = 8.0) -> void:
	if canvas_item == null or element == Elements.NONE:
		return

	var color: Color = ElementIndicator.ELEMENT_COLOR.get(element, Color.WHITE)
	var outer := color
	outer.a = 0.045
	canvas_item.draw_circle(center, radius + 5.0, outer)

	var middle := color
	middle.a = 0.075
	canvas_item.draw_circle(center, radius + 3.0, middle)

	var inner := color
	inner.a = 0.24
	canvas_item.draw_arc(center, radius + 1.5, 0.0, TAU, 32, inner, 1.0)

	var rim := color
	rim.a = 0.5
	canvas_item.draw_arc(center, radius + 0.5, 0.0, TAU, 32, rim, 1.0)


static func draw_badge(canvas_item: CanvasItem, element: StringName, center: Vector2) -> void:
	if canvas_item == null or element == Elements.NONE:
		return

	var color: Color = ElementIndicator.ELEMENT_COLOR.get(element, Color.WHITE)
	canvas_item.draw_circle(center, 3.4, Color(0.02, 0.02, 0.025, 0.9))
	canvas_item.draw_arc(center, 3.4, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.85), 1.0)
	ElementIndicator.draw_glyph(canvas_item, element, center, 2.1, 1.0, color)
