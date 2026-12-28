class_name RewardChest
extends Area2D

signal opened
signal opening_started

var opening := false
var is_open := false
var _player_in_range: Player
var _lid: Polygon2D

func _ready() -> void:
	name = "RewardChest"
	add_to_group("reward_chests")
	collision_layer = 0
	collision_mask = 1
	monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 26.0
	shape.shape = circle
	add_child(shape)
	var base := Polygon2D.new()
	base.name = "Base"
	base.polygon = PackedVector2Array([Vector2(-18, -9), Vector2(18, -9), Vector2(18, 10), Vector2(-18, 10)])
	base.color = Color(0.55, 0.29, 0.08)
	add_child(base)
	_lid = Polygon2D.new()
	_lid.name = "Lid"
	_lid.position = Vector2(0, -9)
	_lid.polygon = PackedVector2Array([Vector2(-18, -1), Vector2(-14, -9), Vector2(14, -9), Vector2(18, -1)])
	_lid.color = Color(0.85, 0.65, 0.25)
	add_child(_lid)
	body_entered.connect(func(body: Node2D):
		_player_in_range = body as Player
		queue_redraw()
	)
	body_exited.connect(func(body: Node2D):
		if body == _player_in_range:
			_player_in_range = null
			queue_redraw()
	)
	set_open_state(is_open)

func set_open_state(value: bool) -> void:
	is_open = value
	opening = false
	if _lid != null:
		_lid.rotation = -1.15 if value else 0.0
	queue_redraw()

func open_chest() -> void:
	if opening or is_open:
		return
	opening = true
	opening_started.emit()
	queue_redraw()
	var tween := create_tween()
	tween.tween_property(_lid, "rotation", -1.15, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func():
		opening = false
		is_open = true
		queue_redraw()
		opened.emit()
	)

func _draw() -> void:
	if _player_in_range != null and is_instance_valid(_player_in_range) and not opening and not is_open:
		draw_string(ThemeDB.fallback_font, Vector2(-28, -22), "F Open", HORIZONTAL_ALIGNMENT_CENTER, 56, 12, Color.WHITE)
