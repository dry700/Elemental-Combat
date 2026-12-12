class_name WorldMotion
extends RefCounted

const SOLID := 1
const ONE_WAY := 4

var velocity := Vector2.ZERO
var gravity_scale := 0.0
var max_fall_speed := 600.0
var collides_with_one_way := true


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
