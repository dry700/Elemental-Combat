class_name RustShellEffect
extends RefCounted

signal expired
signal broken(burst_damage: float, source: Node)
signal changed

const SHELL_HP_RATIO: float = 0.25
const MIN_SHELL_HP: float = 8.0
const MAX_SHELL_HP: float = 40.0
const BASE_DURATION: float = 3.0
const HP_DURATION_REFERENCE: float = 50.0
const MIN_DURATION: float = 0.6
const MAX_DURATION: float = 4.0
const BONUS_ARMOR: float = 20.0
const BREAK_BURST_RATIO: float = 0.4
const BREAK_BURST_MAX_HEALTH_CAP: float = 0.1

var active: bool = false
var shell_health: float = 0.0
var max_shell_health: float = 0.0
var max_owner_health: float = 0.0
var captured_owner: Node
var _remaining_duration: float = 0.0
var _max_duration: float = 0.0
var _source: Node


static func calculate_shell_health(owner_max_health: float) -> float:
	return clampf(owner_max_health * SHELL_HP_RATIO, MIN_SHELL_HP, MAX_SHELL_HP)


static func calculate_duration(owner_max_health: float, control_multiplier: float) -> float:
	if owner_max_health <= 0.0 or control_multiplier <= 0.0:
		return 0.0
	var health_factor := clampf(owner_max_health / HP_DURATION_REFERENCE, 0.75, 1.5)
	return clampf(BASE_DURATION * health_factor * control_multiplier, MIN_DURATION, MAX_DURATION)


static func calculate_break_burst(owner_max_health: float, shell_health_value: float) -> float:
	return minf(shell_health_value * BREAK_BURST_RATIO, owner_max_health * BREAK_BURST_MAX_HEALTH_CAP)


func apply(
	owner_max_health: float,
	duration: float,
	source: Node,
	owner: Node = null
) -> bool:
	if owner_max_health <= 0.0 or duration <= 0.0:
		return false

	if active:
		_remaining_duration = duration
		_max_duration = duration
		_source = source
		captured_owner = owner
		changed.emit()
		return true

	active = true
	max_owner_health = owner_max_health
	max_shell_health = calculate_shell_health(owner_max_health)
	shell_health = max_shell_health
	_remaining_duration = duration
	_max_duration = duration
	_source = source
	captured_owner = owner
	changed.emit()
	return true


func tick(delta: float) -> void:
	if not active:
		return
	_remaining_duration -= delta
	if _remaining_duration <= 0.0:
		release_expired()
	else:
		changed.emit()


func damage(amount: float, source: Node = null) -> void:
	if not active or amount <= 0.0:
		return
	shell_health = maxf(shell_health - amount, 0.0)
	if shell_health <= 0.0:
		break_shell(source)
	else:
		changed.emit()


func release_expired() -> void:
	if active:
		_finish_expired()


func break_shell(source: Node = null) -> void:
	if not active:
		return
	var burst_damage := calculate_break_burst(max_owner_health, max_shell_health)
	var burst_source := source if source != null else _source
	active = false
	_remaining_duration = 0.0
	changed.emit()
	broken.emit(burst_damage, burst_source)
	captured_owner = null
	_source = null


func _finish_expired() -> void:
	active = false
	_remaining_duration = 0.0
	changed.emit()
	expired.emit()
	captured_owner = null
	_source = null


func get_bonus_armor() -> float:
	return BONUS_ARMOR if active else 0.0


func get_remaining_duration() -> float:
	return maxf(_remaining_duration, 0.0)


func get_health_ratio() -> float:
	if max_shell_health <= 0.0:
		return 0.0
	return clampf(shell_health / max_shell_health, 0.0, 1.0)


func get_duration_ratio() -> float:
	if _max_duration <= 0.0:
		return 0.0
	return clampf(_remaining_duration / _max_duration, 0.0, 1.0)
