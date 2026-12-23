extends GutTest

const CaltropScript := preload("res://scripts/reactions/caltrop.gd")
const ReactionZoneScript := preload("res://scripts/reactions/reaction_zone.gd")
const RustedChunkScript := preload("res://scripts/reactions/rusted_chunk.gd")
const WildfireRemnantScript := preload("res://scripts/reactions/wildfire_remnant.gd")
const WorldMotionScript := preload("res://scripts/combat/world_motion.gd")


func _add_floor(top: float) -> StaticBody2D:
	var floor := StaticBody2D.new()
	floor.collision_layer = WorldMotionScript.SOLID
	floor.collision_mask = 0
	floor.position = Vector2(0.0, top + 5.0)
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(200.0, 10.0)
	shape.shape = rectangle
	floor.add_child(shape)
	add_child_autofree(floor)
	return floor


func test_spawn_snap_finds_nearby_floor_and_rejects_distant_floor() -> void:
	_add_floor(100.0)
	var near_object := Node2D.new()
	near_object.position = Vector2(0.0, 80.0)
	add_child_autofree(near_object)
	var motion = WorldMotionScript.new()
	await get_tree().physics_frame

	assert_true(motion.snap_to_ground(near_object))
	assert_almost_eq(near_object.global_position.y, 99.5, 0.1)

	var far_object := Node2D.new()
	far_object.position = Vector2(0.0, 40.0)
	add_child_autofree(far_object)
	assert_false(motion.snap_to_ground(far_object))


func test_resting_object_resumes_falling_when_support_is_removed() -> void:
	var floor := _add_floor(100.0)
	var object := Node2D.new()
	object.position = Vector2(0.0, 99.5)
	add_child_autofree(object)
	var motion = WorldMotionScript.new()
	await get_tree().physics_frame

	assert_true(motion.rest_step(object))
	floor.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	assert_false(motion.rest_step(object))

	motion.gravity_scale = 1.0
	motion.step(object, 0.1)
	assert_gt(object.global_position.y, 99.5)


func test_resting_object_follows_moved_platform() -> void:
	var platform := load("res://scenes/world/one_way_platform.tscn").instantiate() as OneWayPlatform
	platform.width_tiles = 12
	platform.position = Vector2(0.0, 96.0)
	add_child_autofree(platform)

	var object := Node2D.new()
	object.position = Vector2(96.0, 95.5)
	add_child_autofree(object)
	var motion = WorldMotionScript.new()
	await get_tree().physics_frame

	assert_true(motion.snap_to_ground(object))
	assert_true(motion.rest_step(object))
	var start := object.global_position
	platform.position += Vector2(24.0, -6.0)
	await get_tree().physics_frame

	assert_true(motion.rest_step(object))
	assert_almost_eq(object.global_position.x, start.x + 24.0, 0.1)
	assert_almost_eq(object.global_position.y, start.y - 6.0, 0.1)


func test_resting_object_falls_when_one_way_platform_collapses() -> void:
	var platform := load("res://scenes/world/one_way_platform.tscn").instantiate() as OneWayPlatform
	platform.position = Vector2(0.0, 100.0)
	add_child_autofree(platform)

	var object := Node2D.new()
	object.position = Vector2(24.0, 99.5)
	add_child_autofree(object)
	var motion = WorldMotionScript.new()
	await get_tree().physics_frame

	assert_true(motion.snap_to_ground(object))
	assert_true(motion.rest_step(object))
	platform._collapse_platform()
	await get_tree().physics_frame

	assert_false(motion.rest_step(object))
	motion.gravity_scale = 1.0
	motion.step(object, 0.1)
	assert_gt(object.global_position.y, 99.5)


func test_character_body_is_carried_by_one_way_platform() -> void:
	while not is_equal_approx(Engine.time_scale, 1.0):
		await get_tree().process_frame

	var physics_viewport := SubViewport.new()
	physics_viewport.size = Vector2(256.0, 256.0)
	physics_viewport.world_2d = World2D.new()
	add_child_autofree(physics_viewport)

	var platform := load("res://scenes/world/one_way_platform.tscn").instantiate() as OneWayPlatform
	platform.position = Vector2(0.0, 100.0)
	physics_viewport.add_child(platform)

	var rider := CharacterBody2D.new()
	rider.collision_layer = 0
	rider.collision_mask = WorldMotionScript.ONE_WAY
	rider.platform_floor_layers = WorldMotionScript.ONE_WAY
	rider.position = Vector2(24.0, 96.0)
	var rider_shape := CollisionShape2D.new()
	var rider_rectangle := RectangleShape2D.new()
	rider_rectangle.size = Vector2(8.0, 8.0)
	rider_shape.shape = rider_rectangle
	rider.add_child(rider_shape)
	physics_viewport.add_child(rider)

	await get_tree().physics_frame
	rider.velocity = Vector2.DOWN * 30.0
	rider.move_and_slide()
	assert_true(rider.is_on_floor())

	var starting_position := rider.global_position
	platform.global_position += Vector2(6.0, 0.0)
	await get_tree().physics_frame
	rider.velocity = Vector2.ZERO
	rider.move_and_slide()

	assert_almost_eq(rider.global_position.x, starting_position.x + 6.0, 0.5)
	var position_before_collapse := rider.global_position
	platform._collapse_platform()
	await get_tree().physics_frame
	rider.velocity = Vector2.DOWN * 30.0
	rider.move_and_slide()
	assert_false(rider.is_on_floor())
	assert_gt(rider.global_position.y, position_before_collapse.y)


func test_caltrop_falls_to_floor_then_rests() -> void:
	var floor := _add_floor(100.0)
	var caltrop := CaltropScript.new()
	caltrop.position = Vector2(0.0, 80.0)
	add_child_autofree(caltrop)
	caltrop.set_physics_process(false)
	await get_tree().physics_frame

	caltrop._physics_process(0.5)
	assert_true(caltrop._resting)
	assert_almost_eq(caltrop.global_position.y, 99.5, 0.1)

	var landed_y := caltrop.global_position.y
	caltrop._physics_process(0.1)
	assert_almost_eq(caltrop.global_position.y, landed_y, 0.01)

	floor.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	caltrop._physics_process(0.1)
	assert_false(caltrop._resting)
	assert_gt(caltrop.global_position.y, landed_y)


func test_rusted_chunk_becomes_pickable_on_terrain_contact() -> void:
	_add_floor(100.0)
	var chunk := RustedChunkScript.new()
	chunk._direction = Vector2.DOWN
	chunk.position = Vector2(0.0, 80.0)
	add_child_autofree(chunk)
	chunk.set_physics_process(false)
	await get_tree().physics_frame

	chunk._physics_process(0.1)

	assert_eq(chunk._state, RustedChunkScript.State.LANDED)
	assert_almost_eq(chunk.global_position.y, 99.5, 0.1)


func test_remnant_without_nearby_floor_stays_at_spawn_position() -> void:
	var remnant := WildfireRemnantScript.new()
	remnant.position = Vector2(0.0, 40.0)
	add_child_autofree(remnant)
	remnant.set_physics_process(false)
	await get_tree().process_frame

	assert_false(remnant._resting)
	remnant._physics_process(0.1)
	assert_almost_eq(remnant.global_position.y, 40.0, 0.01)


func test_remnant_snaps_to_floor_and_falls_if_support_is_removed() -> void:
	var floor := _add_floor(100.0)
	var remnant := WildfireRemnantScript.new()
	remnant.position = Vector2(0.0, 80.0)
	add_child_autofree(remnant)
	remnant.set_physics_process(false)
	await get_tree().process_frame

	assert_true(remnant._resting)
	assert_almost_eq(remnant.global_position.y, 99.5, 0.1)

	floor.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	remnant._physics_process(0.1)
	assert_false(remnant._resting)
	assert_gt(remnant.global_position.y, 99.5)


func test_caltrop_triggers_20_px_above_but_not_60_px_above() -> void:
	var caltrop := CaltropScript.new()
	caltrop.position = Vector2(0.0, 100.0)
	add_child_autofree(caltrop)

	var near := ElementalCombatant.new()
	near.show_debug_readout = false
	near.position = Vector2(10.0, 80.0)
	add_child_autofree(near)
	caltrop._process(0.1)
	assert_true(caltrop.is_queued_for_deletion())
	near.queue_free()
	await get_tree().process_frame

	var far_caltrop := CaltropScript.new()
	far_caltrop.position = Vector2(0.0, 100.0)
	add_child_autofree(far_caltrop)
	var far := ElementalCombatant.new()
	far.show_debug_readout = false
	far.position = Vector2(10.0, 40.0)
	add_child_autofree(far)
	far_caltrop._process(0.1)
	assert_false(far_caltrop.is_queued_for_deletion())
	assert_false(far.slow_effect.active)


func test_reaction_zone_snaps_to_nearby_floor_and_stays_when_floor_is_distant() -> void:
	_add_floor(100.0)
	var near_zone := ReactionZoneScript.new()
	near_zone.position = Vector2(0.0, 80.0)
	add_child_autofree(near_zone)

	var far_zone := ReactionZoneScript.new()
	far_zone.position = Vector2(0.0, 40.0)
	add_child_autofree(far_zone)
	await get_tree().process_frame

	assert_almost_eq(near_zone.global_position.y, 99.5, 0.1)
	assert_almost_eq(far_zone.global_position.y, 40.0, 0.01)


func test_room_owned_reaction_objects_are_freed_with_the_room() -> void:
	var room := RoomController.new()
	var exit_node := RoomExit.new()
	exit_node.name = "Exit"
	room.add_child(exit_node)
	var effect_parent := RunManager.get_room_effect_parent(room)
	assert_eq(effect_parent, room)
	add_child_autofree(room)

	var caltrop := CaltropScript.new()
	var remnant := WildfireRemnantScript.new()
	room.add_child(caltrop)
	room.add_child(remnant)

	room.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame

	assert_false(is_instance_valid(caltrop))
	assert_false(is_instance_valid(remnant))
