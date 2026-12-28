extends GutTest

const SwooperScene := preload("res://scenes/enemies/swooper_enemy.tscn")


func test_swooper_must_align_to_player_height_before_telegraphing() -> void:
	var swooper := SwooperScene.instantiate() as Node2D
	swooper.global_position = Vector2(0.0, -80.0)
	add_child_autofree(swooper)

	var player := Node2D.new()
	player.global_position = Vector2(60.0, 0.0)
	add_child_autofree(player)

	swooper.call("_process_hover", player, 0.016)
	assert_eq(int(swooper.get("_state")), int(SwooperEnemy.State.HOVER), "must not telegraph while above player height")
	assert_gt((swooper as CharacterBody2D).velocity.y, 0.0, "should fly downward toward player height level")
	assert_false((swooper.get("_dash_line") as Line2D).visible)


func test_swooper_telegraphs_horizontal_line_and_rams_horizontally() -> void:
	var swooper := SwooperScene.instantiate() as Node2D
	swooper.global_position = Vector2(0.0, 4.0)
	add_child_autofree(swooper)

	var player := Node2D.new()
	player.global_position = Vector2(90.0, 0.0)
	add_child_autofree(player)

	swooper.call("_process_hover", player, 0.016)
	assert_eq(int(swooper.get("_state")), int(SwooperEnemy.State.TELEGRAPH))
	var line := swooper.get("_dash_line") as Line2D
	assert_true(line.visible, "telegraph line should be visible during windup")
	var start_pt := line.get_point_position(0)
	var end_pt := line.get_point_position(1)
	assert_almost_eq(end_pt.y, start_pt.y, 0.001, "telegraph line must be strictly horizontal")
	assert_gt(end_pt.x, start_pt.x, "telegraph line should point toward the player on the right")

	var swoop_dir: Vector2 = swooper.get("_swoop_dir")
	assert_eq(swoop_dir, Vector2.RIGHT)

	# Even if the player jumps vertically during windup, the ram stays strictly horizontal.
	player.global_position = Vector2(90.0, -120.0)
	swooper.call("_start_swoop", player)
	assert_false(line.visible, "telegraph line hides when dash begins")
	assert_eq(int(swooper.get("_state")), int(SwooperEnemy.State.SWOOP))
	assert_eq(swooper.get("_swoop_dir"), Vector2.RIGHT)
	assert_almost_eq((swooper.get("_swoop_dir") as Vector2).y, 0.0, 0.001)
