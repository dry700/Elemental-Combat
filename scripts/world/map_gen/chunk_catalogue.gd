class_name ChunkCatalogue
extends RefCounted

const CHUNK_SIZE := Vector2i(26, 20)
const TILE_SIZE := 16
const DOOR_COLUMNS := Vector2i(10, 16)
const DOOR_ROWS := Vector2i(13, 18)

const ENTRIES: Array[Dictionary] = [
	{"path": "res://scenes/world/chunks/chunk_start.tscn", "door_mask": 2, "roles": ["start"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_end.tscn", "door_mask": 8, "roles": ["finish"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_dead_end_up.tscn", "door_mask": 1, "roles": ["traversal", "reward"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_dead_end_up_v2.tscn", "door_mask": 1, "roles": ["traversal", "reward"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_dead_end_down.tscn", "door_mask": 4, "roles": ["traversal", "reward"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_dead_end_down_v2.tscn", "door_mask": 4, "roles": ["traversal", "reward"], "difficulty": 0, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_vertical.tscn", "door_mask": 5, "roles": ["traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_vertical_v2.tscn", "door_mask": 5, "roles": ["traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_ur.tscn", "door_mask": 3, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_ur_v2.tscn", "door_mask": 3, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_rd.tscn", "door_mask": 6, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_rd_v2.tscn", "door_mask": 6, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_dl.tscn", "door_mask": 12, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_dl_v2.tscn", "door_mask": 12, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_lu.tscn", "door_mask": 9, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_corner_lu_v2.tscn", "door_mask": 9, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_junction_urd.tscn", "door_mask": 7, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_junction_urd_v2.tscn", "door_mask": 7, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_junction_uld.tscn", "door_mask": 13, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_junction_uld_v2.tscn", "door_mask": 13, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_hallway.tscn", "door_mask": 10, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_hallway_v2.tscn", "door_mask": 10, "roles": ["combat", "traversal"], "difficulty": 1, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_climb.tscn", "door_mask": 11, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_climb_v2.tscn", "door_mask": 11, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_drop.tscn", "door_mask": 14, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_drop_v2.tscn", "door_mask": 14, "roles": ["combat", "traversal"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_crossroads.tscn", "door_mask": 15, "roles": ["combat", "traversal", "reward"], "difficulty": 2, "weight": 1},
	{"path": "res://scenes/world/chunks/chunk_crossroads_v2.tscn", "door_mask": 15, "roles": ["combat", "traversal", "reward"], "difficulty": 2, "weight": 1},
]


static func validate_chunk(chunk: Node2D, expected_mask: int) -> Array[String]:
	var errors: Array[String] = []
	if chunk.get("door_mask") == null or int(chunk.get("door_mask")) != expected_mask:
		errors.append("door_mask does not match catalogue")
	var tile_map: TileMapLayer = null
	for child in chunk.get_children():
		if child is TileMapLayer:
			tile_map = child as TileMapLayer
			break
	if tile_map == null:
		errors.append("missing TileMapLayer")
	else:
		for cell in tile_map.get_used_cells():
			if cell.x < 0 or cell.x >= CHUNK_SIZE.x or cell.y < 0 or cell.y >= CHUNK_SIZE.y:
				errors.append("tile outside 26x20 bounds: %s" % cell)
				break
		_validate_opening(tile_map, expected_mask, MapGenerator.DIR_UP, Vector2i(DOOR_COLUMNS.x, 0), Vector2i(DOOR_COLUMNS.y, 2), errors)
		_validate_opening(tile_map, expected_mask, MapGenerator.DIR_DOWN, Vector2i(DOOR_COLUMNS.x, CHUNK_SIZE.y - 2), Vector2i(DOOR_COLUMNS.y, CHUNK_SIZE.y), errors)
		_validate_opening(tile_map, expected_mask, MapGenerator.DIR_LEFT, Vector2i(0, DOOR_ROWS.x), Vector2i(2, DOOR_ROWS.y), errors)
		_validate_opening(tile_map, expected_mask, MapGenerator.DIR_RIGHT, Vector2i(CHUNK_SIZE.x - 2, DOOR_ROWS.x), Vector2i(CHUNK_SIZE.x, DOOR_ROWS.y), errors)
	for node in chunk.find_children("*", "EnemySpawnPoint", true, false):
		var marker := node as EnemySpawnPoint
		if marker.position.x < 0.0 or marker.position.x > CHUNK_SIZE.x * TILE_SIZE or marker.position.y < 0.0 or marker.position.y > CHUNK_SIZE.y * TILE_SIZE:
			errors.append("spawn marker outside chunk: %s" % marker.name)
		if marker.spawn_role not in [0, 1, 2]:
			errors.append("invalid spawn role on %s" % marker.name)
		if marker.spawn_role == 0 and tile_map != null and not _has_ground_support(tile_map, marker):
			errors.append("ground marker has no support below: %s" % marker.name)
		if marker.spawn_role == 1 and not _has_platform_support(marker):
			errors.append("platform marker has no platform support: %s" % marker.name)
	return errors


static func can_jump_gap(from_height_px: float, to_height_px: float, jump_velocity: float = 210.0, gravity: float = 700.0, double_jump: bool = true) -> bool:
	var rise := from_height_px - to_height_px
	var max_rise := jump_velocity * jump_velocity / (2.0 * gravity)
	if double_jump:
		max_rise *= 2.0
	return rise <= max_rise


static func door_graph_is_connected(chunk: Node2D, door_mask: int, jump_velocity: float, gravity: float, horizontal_jump_range: float = 144.0) -> bool:
	var nodes: Array[Dictionary] = [{"left": 32.0, "right": MapGenerator.CHUNK_W - 32.0, "y": MapGenerator.CHUNK_H - 32.0}]
	for child in chunk.get_children():
		if child is StaticBody2D:
			var platform := child as StaticBody2D
			var width_tiles := maxi(1, int(platform.get("width_tiles")))
			nodes.append({"left": platform.position.x, "right": platform.position.x + width_tiles * TILE_SIZE, "y": platform.position.y})
	var door_indices: Array[int] = []
	var door_points := {
		MapGenerator.DIR_UP: Vector2(MapGenerator.CHUNK_W / 2.0, 0.0),
		MapGenerator.DIR_RIGHT: Vector2(MapGenerator.CHUNK_W, MapGenerator.CHUNK_H * 0.75),
		MapGenerator.DIR_DOWN: Vector2(MapGenerator.CHUNK_W / 2.0, MapGenerator.CHUNK_H),
		MapGenerator.DIR_LEFT: Vector2(0.0, MapGenerator.CHUNK_H * 0.75),
	}
	for direction in [MapGenerator.DIR_UP, MapGenerator.DIR_RIGHT, MapGenerator.DIR_DOWN, MapGenerator.DIR_LEFT]:
		if (door_mask & direction) == 0:
			continue
		var point: Vector2 = door_points[direction]
		door_indices.append(nodes.size())
		nodes.append({"left": point.x - 4.0, "right": point.x + 4.0, "y": point.y})
	var max_rise := jump_velocity * jump_velocity / gravity
	for start_index in door_indices:
		var reachable := {start_index: true}
		var pending: Array[int] = [start_index]
		while not pending.is_empty():
			var current: int = pending.pop_front()
			for next_index in nodes.size():
				if reachable.has(next_index):
					continue
				var a: Dictionary = nodes[current]
				var b: Dictionary = nodes[next_index]
				var horizontal_gap := maxf(0.0, maxf(float(a["left"]) - float(b["right"]), float(b["left"]) - float(a["right"])))
				var rise := float(a["y"]) - float(b["y"])
				if horizontal_gap > horizontal_jump_range or rise > max_rise:
					continue
				reachable[next_index] = true
				pending.append(next_index)
		for target_index in door_indices:
			if not reachable.has(target_index):
				return false
	return true


static func _validate_opening(tile_map: TileMapLayer, mask: int, direction: int, start: Vector2i, end: Vector2i, errors: Array[String]) -> void:
	var should_be_open := (mask & direction) != 0
	if not should_be_open:
		return # Superset chunks are sealed by MapGenerator when assembled.
	for y in range(start.y, end.y):
		for x in range(start.x, end.x):
			var occupied := tile_map.get_cell_source_id(Vector2i(x, y)) != -1
			if occupied:
				errors.append("door opening contract mismatch for direction %d at (%d,%d)" % [direction, x, y])
				return


static func _has_ground_support(tile_map: TileMapLayer, marker: EnemySpawnPoint) -> bool:
	for drop in range(4, 37, 4):
		for side in [-8.0, 0.0, 8.0]:
			var map_cell := tile_map.local_to_map(marker.position + Vector2(side, float(drop)))
			if tile_map.get_cell_source_id(map_cell) != -1:
				return true
	return false


static func _has_platform_support(marker: EnemySpawnPoint) -> bool:
	for node in marker.get_parent().get_children():
		if node is StaticBody2D and node != marker:
			var body := node as StaticBody2D
			var width_tiles := maxi(1, int(body.get("width_tiles")))
			var overlaps_x := marker.position.x >= body.position.x - 16.0 and marker.position.x <= body.position.x + width_tiles * TILE_SIZE + 16.0
			if overlaps_x and absf(body.position.y - marker.position.y) <= 48.0:
				return true
	return false
