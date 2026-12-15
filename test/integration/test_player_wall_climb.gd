extends GutTest

const PLAYER_SCENE_PATH := "res://scenes/player/player.tscn"

var player: Player
var _world: Node2D


func before_each() -> void:
	_world = Node2D.new()
	add_child_autofree(_world)

	# Ground at y = 100 (top surface at y = 90)
	var floor_body := StaticBody2D.new()
	floor_body.collision_layer = 1
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(400.0, 20.0)
	floor_shape.shape = floor_rect
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(0.0, 100.0)
	_world.add_child(floor_body)

	# Vertical wall on the right at x = 60 (left surface at x = 50)
	var wall_body := StaticBody2D.new()
	wall_body.collision_layer = 1
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(20.0, 400.0)
	wall_shape.shape = wall_rect
	wall_body.add_child(wall_shape)
	wall_body.position = Vector2(60.0, -50.0)
	_world.add_child(wall_body)

	player = (load(PLAYER_SCENE_PATH) as PackedScene).instantiate() as Player
	player.position = Vector2(0.0, 82.0)
	_world.add_child(player)
	player.set_physics_process(false)


func after_each() -> void:
	Input.action_release("move_right")
	Input.action_release("move_left")
	Input.action_release("jump")


func _step_physics(frames: int, delta: float = 1.0 / 60.0) -> void:
	for _i in frames:
		player._physics_process(delta)
		await get_tree().physics_frame


func _slide_against_right_wall() -> void:
	Input.action_press("move_right")
	player.position = Vector2(44.0, 0.0)
	player.velocity = Vector2(player.max_speed, 40.0)
	player.state = Player.State.FALL
	await get_tree().physics_frame
	for _i in 10:
		player._physics_process(1.0 / 60.0)
		await get_tree().physics_frame
		if player.state == Player.State.WALL_SLIDE:
			return


func test_wall_climb_limits_to_two_jumps_and_does_not_reset_air_jumps_on_wall() -> void:
	assert_eq(player.max_wall_jumps, 2)
	player._air_jumps_used = 1

	# First wall slide & jump
	await _slide_against_right_wall()
	assert_eq(player.state, Player.State.WALL_SLIDE)
	assert_eq(player._air_jumps_used, 1, "entering wall slide must not reset air jumps")

	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	assert_eq(player._wall_jumps_used, 1)
	assert_eq(player.state, Player.State.JUMP)
	assert_almost_eq(player.velocity.y, -player.wall_jump_up_force, 20.0)

	# Second wall slide & jump
	await _slide_against_right_wall()
	assert_eq(player.state, Player.State.WALL_SLIDE)
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	assert_eq(player._wall_jumps_used, 2)
	assert_eq(player.state, Player.State.JUMP)

	# Third attempt on the wall must not wall jump or reset counters
	await _slide_against_right_wall()
	assert_eq(player.state, Player.State.WALL_SLIDE)
	var vy_before := player.velocity.y
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	assert_eq(player._wall_jumps_used, 2)
	assert_eq(player.state, Player.State.WALL_SLIDE)
	assert_true(player.velocity.y >= vy_before, "no upward wall jump impulse after 2 jumps")


func test_wall_climb_resets_only_after_standing_on_ground() -> void:
	await _slide_against_right_wall()
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	await _slide_against_right_wall()
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	assert_eq(player._wall_jumps_used, 2)

	# Detaching in mid-air does not reset wall jumps
	Input.action_release("move_right")
	player.position = Vector2(20.0, 20.0)
	player.state = Player.State.FALL
	player.velocity = Vector2(0.0, 10.0)
	await _step_physics(5)
	assert_false(player.is_on_floor())
	assert_eq(player._wall_jumps_used, 2)

	# Standing on ground resets wall jumps and air jumps
	player.position = Vector2(0.0, 82.0)
	player.velocity = Vector2(0.0, 20.0)
	await _step_physics(5)
	assert_true(player.is_on_floor())
	assert_eq(player._wall_jumps_used, 0)
	assert_eq(player._air_jumps_used, 0)

	# Jump off the ground cleanly before sliding against the wall again
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	await get_tree().physics_frame
	assert_false(player.is_on_floor())

	# Can wall jump again after landing
	await _slide_against_right_wall()
	assert_eq(player.state, Player.State.WALL_SLIDE)
	player._jump_buffer_timer = player.jump_buffer_time
	player._physics_process(1.0 / 60.0)
	assert_eq(player._wall_jumps_used, 1)
	assert_eq(player.state, Player.State.JUMP)
