class_name WorldMotion
extends RefCounted

const SOLID := 1
const ONE_WAY := 4

var velocity := Vector2.ZERO
var gravity_scale := 0.0
var max_fall_speed := 600.0
var collides_with_one_way := true
var ground: Node2D
var _ground_prev := Vector2.ZERO


func step(node: Node2D, delta: float) -> Dictionary:
	var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
	velocity.y = minf(velocity.y + gravity * gravity_scale * delta, max_fall_speed)
	var from := node.global_position
	var to := from + velocity * delta
	if from.is_equal_approx(to):
		node.global_position = to
		return {}
	var mask := SOLID
	if collides_with_one_way and velocity.y > 0.0:
		mask |= ONE_WAY
	var query := PhysicsRayQueryParameters2D.create(from, to, mask)
	var player := node.get_tree().get_first_node_in_group("player") as CollisionObject2D
	if player != null:
		query.exclude = [player.get_rid()]
	var hit: Dictionary = node.get_world_2d().direct_space_state.intersect_ray(query)
	node.global_position = to if hit.is_empty() else hit.position + hit.normal * 0.5
	return hit


func snap_to_ground(node: Node2D, max_distance: float = 48.0) -> bool:
	var hit := _ground_query(node, max_distance)
	if hit.is_empty():
		ground = null
		_ground_prev = Vector2.ZERO
		return false
	node.global_position = hit.position + hit.normal * 0.5
	_set_ground(hit)
	return true


func rest_step(node: Node2D) -> bool:
	if ground != null and is_instance_valid(ground):
		node.global_position += ground.global_position - _ground_prev
		_ground_prev = ground.global_position
	var hit := _ground_query(node, 3.0)
	if hit.is_empty():
		ground = null
		_ground_prev = Vector2.ZERO
		return false
	velocity = Vector2.ZERO
	_set_ground(hit)
	return true


func _set_ground(hit: Dictionary) -> void:
	var collider := hit.get("collider") as Node2D
	if collider != ground:
		ground = collider
		_ground_prev = ground.global_position if ground != null else Vector2.ZERO


func _ground_query(node: Node2D, distance: float) -> Dictionary:
	var from := node.global_position
	var to := from + Vector2.DOWN * distance
	var query := PhysicsRayQueryParameters2D.create(from, to, SOLID | ONE_WAY)
	var player := node.get_tree().get_first_node_in_group("player") as CollisionObject2D
	if player != null:
		query.exclude = [player.get_rid()]
	return node.get_world_2d().direct_space_state.intersect_ray(query)
