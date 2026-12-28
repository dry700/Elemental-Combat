class_name EnemyAbilityTelegraph
extends Node2D

var element: StringName = Elements.NONE
var radius: float = 32.0
var progress: float = 0.0


func _draw() -> void:
	var color: Color = ElementIndicator.ELEMENT_COLOR.get(element, Color(1.0, 0.85, 0.3))
	color.a = 0.22
	draw_circle(Vector2.ZERO, radius, color)
	color.a = 0.8
	draw_arc(Vector2.ZERO, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, color, 2.0)
