class_name ProceduralRoomController
extends RoomController

const MINI_BOSS_STATS_PATH := "res://scripts/resources/enemies/mini_boss_stats.tres"
const MINI_BOSS_ROTATION := [
	{"scene": "res://scenes/enemies/armor_buffer_enemy.tscn"},
	{"scene": "res://scenes/enemies/shielder_enemy.tscn"},
	{"scene": "res://scenes/enemies/test_dummy.tscn"},
]

const SPAWN_TABLES := {
	"brawler": [
		{"scene": "res://scenes/enemies/patrol_dummy.tscn", "stats": "res://scripts/resources/enemies/neutral_brawler_stats.tres"},
		{"scene": "res://scenes/enemies/test_dummy.tscn", "stats": "res://scripts/resources/enemies/neutral_brawler_stats.tres"},
	],
	"spirit": [
		{"scene": "res://scenes/enemies/test_dummy.tscn", "stats": "res://scripts/resources/enemies/kim_spirit_stats.tres", "element": "kim"},
	],
	"flyer": [
		{"scene": "res://scenes/enemies/flying_enemy.tscn", "stats": ""},
		{"scene": "res://scenes/enemies/swooper_enemy.tscn", "stats": ""},
	],
	"shooter": [
		{"scene": "res://scenes/enemies/shooter_enemy.tscn", "stats": ""},
		{"scene": "res://scenes/enemies/shooter_enemy_still.tscn", "stats": ""},
	],
	"support": [
		{"scene": "res://scenes/enemies/shielder_enemy.tscn", "stats": "res://scripts/resources/enemies/shielder_stats.tres"},
		{"scene": "res://scenes/enemies/armor_buffer_enemy.tscn", "stats": "res://scripts/resources/enemies/armor_buffer_stats.tres"},
	],
}

var map_gen: MapGenerator
var start_chunk: Node2D
var finish_chunk: Node2D
var saved_map_structure: Dictionary = {}
var visited_cells: Dictionary = {} # Vector2i -> true; runtime-only minimap discovery state.

func _init() -> void:
	pass

func _enter_tree() -> void:
	map_gen = MapGenerator.new(4, 3)
	map_gen.load_pool_from_dir("res://scenes/world/chunks")
	if saved_map_structure.is_empty() or not map_gen.load_layout(saved_map_structure):
		if not saved_map_structure.is_empty():
			push_warning("ProceduralRoomController: saved map structure is invalid; generating a new layout")
		map_gen.generate()
	map_gen.build_map(self)
	visited_cells.clear()
	mark_cell_visited(map_gen.start_cell)
	
	# Find start and finish chunks among immediate children
	for child in get_children():
		if child.is_in_group("start_chunk"):
			start_chunk = child as Node2D
		if child.is_in_group("finish_chunk"):
			finish_chunk = child as Node2D
			
	var floor_y = MapGenerator.CHUNK_H - (2 * 16) - 15
	
	# Create PlayerSpawn
	if start_chunk != null:
		var ps = Node2D.new()
		ps.add_to_group("player_spawn")
		ps.position = Vector2(MapGenerator.CHUNK_W / 2, floor_y)
		start_chunk.add_child(ps)
		
	# Create Exit
	if finish_chunk != null:
		# Need to use the RoomExit script
		var exit_script = preload("res://scripts/world/room_exit.gd")
		var exit_node = Area2D.new()
		exit_node.set_script(exit_script)
		exit_node.name = "Exit"
		exit_node.set("label", "Next")
		exit_node.set("exit_kind", RoomExit.ExitKind.NEXT)
		exit_node.collision_layer = 0
		exit_node.collision_mask = 1
		
		var shape = CollisionShape2D.new()
		var rect = RectangleShape2D.new()
		rect.size = Vector2(10, 30)
		shape.shape = rect
		exit_node.add_child(shape)
		
		var visual = Polygon2D.new()
		visual.name = "Visual"
		visual.polygon = PackedVector2Array([
			Vector2(-5, -15), Vector2(5, -15), Vector2(5, 15), Vector2(-5, 15)
		])
		exit_node.add_child(visual)
		
		exit_node.position = Vector2(MapGenerator.CHUNK_W / 2, floor_y - 15)
		finish_chunk.add_child(exit_node)
		
		# Assign to parent's exit property
		exit = exit_node

func _ready() -> void:
	var map_bounds := map_gen.get_map_bounds()
	_apply_camera_horizontal_limits(Vector2(map_bounds.position.x, map_bounds.end.x))

	# RoomController._ready has already run and looked for immediate children.
	# But our chunks hold the EnemySpawnPoints as grandchildren!
	_spawn_points.clear()
	_find_spawn_points(self)
	_baseline_rune_spawned = true
	
	if exit != null:
		exit.locked = false
		
	_spawn_population_budgeted()
		
	_populate_reward_branch()
	_check_cleared()


func _spawn_population_budgeted() -> void:
	# Phase 1 — cull unusable markers and group survivors by owning chunk.
	var by_chunk: Dictionary = {}
	var chunk_order: Array[int] = []
	for spawn_point in _spawn_points:
		var chunk: Node = spawn_point.get_parent()
		var cell := Vector2i.ZERO
		if chunk is Node2D:
			cell = Vector2i(roundi((chunk as Node2D).position.x / MapGenerator.CHUNK_W), roundi((chunk as Node2D).position.y / MapGenerator.CHUNK_H))
		var role: String = map_gen.get_cell_role(cell)
		if role in ["start", "finish", "reward"]:
			spawn_point.queue_free()
			continue
		if is_near_open_door(int(map_gen.grid.get(cell, 0)), spawn_point.position):
			spawn_point.queue_free()
			continue
		var key := chunk.get_instance_id() if chunk != null else spawn_point.get_instance_id()
		if not by_chunk.has(key):
			by_chunk[key] = {"cell": cell, "role": role, "points": []}
			chunk_order.append(key)
		(by_chunk[key]["points"] as Array).append(spawn_point)
	# Phase 2 — plan each chunk's composition from geometry, then spawn within caps.
	for key in chunk_order:
		var info: Dictionary = by_chunk[key]
		var cell: Vector2i = info["cell"]
		var role: String = info["role"]
		var points: Array = info["points"]
		var mask := int(map_gen.grid.get(cell, 0))
		var marker_roles: Array = []
		for point in points:
			marker_roles.append(int((point as EnemySpawnPoint).spawn_role))
		var families := composition_assignment(map_gen.seed, cell, mask, marker_roles, cell.x >= 1)
		var budget := regular_enemy_budget(role, cell.x, RunManager.loop)
		var support_spawned := false
		var regular_spawned := 0
		for index in points.size():
			var point := points[index] as EnemySpawnPoint
			var family: String = families[index]
			if family == "support":
				if support_spawned:
					point.queue_free()
					continue
				support_spawned = true
			else:
				if regular_spawned >= budget:
					point.queue_free()
					continue
				regular_spawned += 1
			_configure_family_spawn(point, family, cell)
			point.spawn()


func _configure_family_spawn(point: EnemySpawnPoint, family: String, cell: Vector2i) -> void:
	if not SPAWN_TABLES.has(family):
		return
	var choice := deterministic_family_entry(family, map_gen.seed, cell, point.name)
	if choice.is_empty():
		return
	point.enemy_scene = load(str(choice["scene"])) as PackedScene
	if not str(choice.get("stats", "")).is_empty():
		point.enemy_stats = load(str(choice["stats"])) as EnemyStats
	point.starting_element = StringName(str(choice.get("element", point.starting_element)))
	if family == "flyer":
		point.spawn_role = 2


## Deterministic, geometry-aware family plan for one chunk's markers.
## Air markers always spawn flyers; platform markers lean shooter;
## ground markers alternate brawler/spirit; chunks with a vertical door
## always end up with at least one flyer; support is capped at one
## marker and only when the chunk sits at path distance >= 1.
static func composition_assignment(map_seed: int, cell: Vector2i, mask: int, marker_roles: Array, allow_support: bool = true) -> Array[String]:
	var assignments: Array[String] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("compose:%d:%d:%d:%d" % [map_seed, cell.x, cell.y, marker_roles.size()])
	var ground_seen := 0
	for entry_role in marker_roles:
		var role := int(entry_role)
		var family := ""
		if role == 2:
			family = "flyer"
		elif role == 1:
			family = "shooter" if rng.randf() < 0.6 else "spirit"
		else:
			family = "brawler" if ground_seen % 2 == 0 else "spirit"
			ground_seen += 1
		assignments.append(family)
	var has_vertical_door := (mask & (MapGenerator.DIR_UP | MapGenerator.DIR_DOWN)) != 0
	if has_vertical_door and not assignments.has("flyer") and not assignments.is_empty():
		var forced := false
		for index in marker_roles.size():
			if int(marker_roles[index]) == 1:
				assignments[index] = "flyer"
				forced = true
				break
		if not forced:
			assignments[0] = "flyer"
	if allow_support and not assignments.is_empty() and rng.randf() < 0.5:
		for index in range(assignments.size() - 1, -1, -1):
			if int(marker_roles[index]) != 2 and assignments[index] != "flyer":
				assignments[index] = "support"
				break
	return assignments


static func mini_boss_rotation_entry(map_seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("mini_boss:%d" % map_seed)
	var table: Array = MINI_BOSS_ROTATION
	return (table[rng.randi_range(0, table.size() - 1)] as Dictionary).duplicate(true)


static func regular_enemy_budget(role: String, distance_along_path: int, loop_number: int) -> int:
	if role in ["start", "finish", "reward"]:
		return 0
	return mini(4, 1 + maxi(distance_along_path, 0) / 2 + maxi(loop_number - 1, 0) / 2)


static func is_near_open_door(door_mask: int, marker_position: Vector2, clearance: float = 56.0) -> bool:
	var doors := {
		MapGenerator.DIR_UP: Vector2(MapGenerator.CHUNK_W / 2.0, 0.0),
		MapGenerator.DIR_RIGHT: Vector2(MapGenerator.CHUNK_W, MapGenerator.CHUNK_H * 0.75),
		MapGenerator.DIR_DOWN: Vector2(MapGenerator.CHUNK_W / 2.0, MapGenerator.CHUNK_H),
		MapGenerator.DIR_LEFT: Vector2(0.0, MapGenerator.CHUNK_H * 0.75),
	}
	for direction in doors:
		if (door_mask & int(direction)) != 0 and marker_position.distance_to(doors[direction]) < clearance:
			return true
	return false


static func deterministic_family_entry(family: String, map_seed: int, cell: Vector2i, marker_name: String) -> Dictionary:
	var table: Array = SPAWN_TABLES.get(family, [])
	if table.is_empty():
		return {}
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = hash("%d:%d:%d:%s" % [map_seed, cell.x, cell.y, marker_name])
	return table[local_rng.randi_range(0, table.size() - 1)].duplicate(true)


static func family_variant_count(family: String) -> int:
	return (SPAWN_TABLES.get(family, []) as Array).size()


func _populate_reward_branch() -> void:
	if map_gen == null or map_gen.reward_cleared:
		return
	var reward_chunk: Node2D = null
	for child in get_children():
		if child.is_in_group("reward_chunk"):
			reward_chunk = child as Node2D
			break
	if reward_chunk == null:
		return
	var floor_y := MapGenerator.CHUNK_H - 32.0 - 15.0
	if map_gen.reward_kind == "mini_boss":
		var rotation := mini_boss_rotation_entry(map_gen.seed)
		var spawn := EnemySpawnPoint.new()
		spawn.position = Vector2(MapGenerator.CHUNK_W / 2.0, floor_y)
		spawn.enemy_scene = load(str(rotation["scene"])) as PackedScene
		spawn.enemy_stats = load(MINI_BOSS_STATS_PATH) as EnemyStats
		reward_chunk.add_child(spawn)
		var enemy := spawn.spawn()
		if enemy != null:
			enemy.tree_exiting.connect(func():
				if is_instance_valid(map_gen):
					map_gen.reward_cleared = true
			)
		return

	var chest := Node2D.new()
	chest.name = "RewardChest"
	chest.position = Vector2(MapGenerator.CHUNK_W / 2.0, floor_y + 9.0)
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([
		Vector2(-18, -10), Vector2(18, -10), Vector2(18, 10), Vector2(-18, 10)
	])
	visual.color = Color(0.85, 0.65, 0.25)
	chest.add_child(visual)
	reward_chunk.add_child(chest)

	var rune := RunePickup.new()
	var element_index := map_gen.rng.randi_range(0, Elements.ALL.size() - 1)
	rune.set_rune(RuneRoller.default().roll(Elements.ALL[element_index], RuneData.Target.WEAPON))
	rune.position = Vector2(MapGenerator.CHUNK_W / 2.0, floor_y - 16.0)
	reward_chunk.add_child(rune)
	rune.tree_exiting.connect(func():
		if is_instance_valid(map_gen):
			map_gen.reward_cleared = true
	)

func _find_spawn_points(node: Node) -> void:
	for child in node.get_children():
		if child is EnemySpawnPoint:
			_spawn_points.append(child)
		_find_spawn_points(child)

func get_player_spawn_position() -> Vector2:
	if start_chunk != null:
		for child in start_chunk.get_children():
			if child.is_in_group("player_spawn"):
				return child.global_position
	return Vector2.ZERO


func world_position_to_cell(world_position: Vector2) -> Vector2i:
	if map_gen == null:
		return Vector2i(-1, -1)
	var room_position := to_local(world_position)
	var epsilon := 0.001
	var local_x := room_position.x + epsilon if room_position.x >= 0.0 else room_position.x
	var local_y := room_position.y + epsilon if room_position.y >= 0.0 else room_position.y
	var cell := Vector2i(floori(local_x / MapGenerator.CHUNK_W), floori(local_y / MapGenerator.CHUNK_H))
	return cell if map_gen.grid.has(cell) else Vector2i(-1, -1)


func mark_cell_visited(cell: Vector2i) -> bool:
	if map_gen == null or not map_gen.grid.has(cell) or visited_cells.has(cell):
		return false
	visited_cells[cell] = true
	return true


func get_minimap_snapshot(player_world_position: Variant = null) -> Dictionary:
	if map_gen == null or map_gen.grid.is_empty():
		return {}
	var copied_cells: Dictionary = {}
	var copied_exits: Dictionary = {}
	var copied_visited: Array[Vector2i] = []
	for cell in visited_cells:
		if not map_gen.grid.has(cell):
			continue
		copied_cells[cell] = int(map_gen.grid[cell])
		copied_exits[cell] = int(map_gen.grid[cell])
		copied_visited.append(cell)
	copied_visited.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	var current_cell := Vector2i(-1, -1)
	if player_world_position is Vector2:
		current_cell = world_position_to_cell(player_world_position)
	return {
		"grid_w": map_gen.grid_w,
		"grid_h": map_gen.grid_h,
		"cells": copied_cells,
		"visited_cells": copied_visited,
		"exits": copied_exits,
		"start_cell": map_gen.start_cell,
		"finish_cell": map_gen.finish_cell,
		"reward_cell": map_gen.reward_cell,
		"reward_kind": map_gen.reward_kind,
		"reward_cleared": map_gen.reward_cleared,
		"current_cell": current_cell,
	}


func get_playtest_cells() -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	if map_gen == null:
		return cells
	for cell in map_gen.grid:
		cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	return cells


func get_playtest_teleport_position(target: Variant) -> Variant:
	if target is String and target == "start":
		return get_player_spawn_position()
	var floor_y := MapGenerator.CHUNK_H - (2 * 16) - 15
	if target is String and target == "finish" and finish_chunk != null:
		return finish_chunk.to_global(Vector2(MapGenerator.CHUNK_W / 2.0 - 35.0, floor_y))
	if target is Vector2i and map_gen != null and map_gen.grid.has(target):
		var local_position := Vector2(target.x * MapGenerator.CHUNK_W + MapGenerator.CHUNK_W / 2.0, target.y * MapGenerator.CHUNK_H + floor_y)
		return to_global(local_position)
	return null
