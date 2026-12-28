class_name RustShellVisual
extends Node2D

enum State { ACTIVE, BREAKING, EXPIRING }

const SHELL_FILL := Color(0.52, 0.34, 0.22, 0.62)
const SHELL_EDGE := Color(0.9, 0.67, 0.39, 0.95)
const SHELL_CRACK := Color(0.24, 0.16, 0.12, 0.9)
const BURST_COLOR := Color(1.0, 0.76, 0.42, 0.9)
const RELEASE_TIME: float = 0.2

var _state: State = State.ACTIVE
var _health_ratio: float = 1.0
var _duration_ratio: float = 1.0
var _release_timer: float = 0.0


func _ready() -> void:
	z_index = 5
	set_process(false)


func set_health_ratio(value: float) -> void:
	_health_ratio = clampf(value, 0.0, 1.0)
	queue_redraw()


func set_duration_ratio(value: float) -> void:
	_duration_ratio = clampf(value, 0.0, 1.0)
	queue_redraw()


func release(broken: bool) -> void:
	if _state != State.ACTIVE:
		return
	_state = State.BREAKING if broken else State.EXPIRING
	_release_timer = 0.0
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	_release_timer += delta
	if _release_timer >= RELEASE_TIME:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var release_progress := clampf(_release_timer / RELEASE_TIME, 0.0, 1.0)
	if _state == State.BREAKING:
		for index in 8:
			var angle := TAU * float(index) / 8.0
			var direction := Vector2.RIGHT.rotated(angle)
			draw_line(direction * 5.0, direction * (10.0 + release_progress * 7.0), BURST_COLOR, 2.0)
		return

	var shrink := 1.0 - release_progress * 0.55 if _state == State.EXPIRING else 1.0
	var fade := 1.0 - release_progress if _state != State.ACTIVE else 1.0
	var points := PackedVector2Array([
		Vector2(0.0, -13.0),
		Vector2(9.0, -8.0),
		Vector2(11.0, 2.0),
		Vector2(6.0, 11.0),
		Vector2(-6.0, 11.0),
		Vector2(-11.0, 2.0),
		Vector2(-9.0, -8.0),
	])
	for index in points.size():
		points[index] *= shrink
	var fill := SHELL_FILL
	var edge := SHELL_EDGE
	fill.a *= fade
	edge.a *= fade
	draw_colored_polygon(points, fill)
	var outline := points.duplicate()
	outline.append(points[0])
	draw_polyline(outline, edge, 1.5, true)

	if _state == State.ACTIVE:
		var bar_width := 10.0
		var bar_left := -bar_width * 0.5
		draw_rect(Rect2(bar_left, -17.0, bar_width, 1.5), Color(0.12, 0.09, 0.07, 0.85))
		draw_rect(Rect2(bar_left, -17.0, bar_width * _health_ratio, 1.5), SHELL_EDGE)
		draw_rect(Rect2(bar_left, 14.0, bar_width, 1.5), Color(0.12, 0.09, 0.07, 0.85))
		draw_rect(Rect2(bar_left, 14.0, bar_width * _duration_ratio, 1.5), Color(0.8, 0.72, 0.54, 0.9))
		if _health_ratio < 0.65:
			draw_line(Vector2(-4.0, -7.0), Vector2(0.0, -2.0), SHELL_CRACK, 1.0)
		if _health_ratio < 0.3:
			draw_line(Vector2(0.0, -2.0), Vector2(4.0, 4.0), SHELL_CRACK, 1.0)
