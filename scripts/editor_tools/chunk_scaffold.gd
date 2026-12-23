class_name ChunkScaffold
extends RefCounted
## Pure, side-effect-free chunk scaffolding for the chunk-diversity rework.
## build_chunk() returns an in-memory Node2D honouring the 26x20 door
## contract (walls 2 tiles thick, horizontal door columns 10-16, vertical
## door rows 13-18). scripts/editor_tools/scaffold_chunks.gd persists the
## chosen variants as NEW scene files; GUT tests validate builder output
## directly without touching the filesystem.

const W_TILES := 26
const H_TILES := 20
const THICKNESS := 2
const H_DOOR_START := 10
const H_DOOR_END := 16
const V_DOOR_START := 13
const V_DOOR_END := 18
const TILE := 16

const DIR_UP := 1
const DIR_RIGHT := 2
const DIR_DOWN := 4
const DIR_LEFT := 8

const ARCHETYPES := [
	"staggered_steps",
	"central_pillar",
	"twin_towers",
	"sunken_pit",
	"zigzag_climb",
]

## NOTE: only preload resources whose scripts compile without project
## autoloads (RunManager/HitStop are absent under `-s` SceneTree tools).
## Marker nodes are therefore emitted as plain Node2D children whose names
## encode the spawn role ("SpawnPoint_<id>_r<role>"); scaffold_chunks.gd
## patches the saved scene text with the EnemySpawnPoint script and the
## persisted spawn_role property, which compile fine in the real game.
const ChunkScript := preload("res://scripts/world/map_gen/chunk_base.gd")
const PlatScene := preload("res://scenes/world/one_way_platform.tscn")
const TileSetRes := preload("res://scenes/world/chunks/chunk_tileset.tres")


static func build_chunk(mask: int, archetype: String, variant_seed: int = 0, attach_marker_script: bool = true) -> Node2D:
	var root := Node2D.new()
	root.name = "Node2D"
	root.set_script(ChunkScript)
	root.set("door_mask", mask)
	var tm := TileMapLayer.new()
	tm.name = "TileMapLayer"
	tm.tile_set = TileSetRes
	root.add_child(tm)
	tm.owner = root
	_build_walls(tm, mask)

	var rng := RandomNumberGenerator.new()
	rng.seed = variant_seed if variant_seed != 0 else mask * 31 + archetype.hash()
	var platforms: Array[Dictionary] = []
	_apply_archetype(tm, root, mask, archetype, platforms)
	if (mask & DIR_UP) != 0:
		_add_top_door_ladder(root, archetype, platforms)
	_add_markers(root, mask, platforms, rng, attach_marker_script)
	return root


static func archetype_names() -> Array[String]:
	var names: Array[String] = []
	for archetype in ARCHETYPES:
		names.append(str(archetype))
	return names


static func _build_walls(tm: TileMapLayer, mask: int) -> void:
	for x in range(W_TILES):
		for y in range(H_TILES):
			var is_wall := false
			if y < THICKNESS:
				if (mask & DIR_UP) == 0 or (x < H_DOOR_START or x >= H_DOOR_END):
					is_wall = true
			elif y >= H_TILES - THICKNESS:
				if (mask & DIR_DOWN) == 0 or (x < H_DOOR_START or x >= H_DOOR_END):
					is_wall = true
			elif x < THICKNESS:
				if (mask & DIR_LEFT) == 0 or (y < V_DOOR_START or y >= V_DOOR_END):
					is_wall = true
			elif x >= W_TILES - THICKNESS:
				if (mask & DIR_RIGHT) == 0 or (y < V_DOOR_START or y >= V_DOOR_END):
					is_wall = true
			if is_wall:
				tm.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)


static func _fill_rect(tm: TileMapLayer, x: int, y: int, w: int, h: int) -> void:
	for i in range(x, x + w):
		for j in range(y, y + h):
			tm.set_cell(Vector2i(i, j), 1, Vector2i(0, 0), 0)


static func _add_platform(root: Node2D, x_tiles: float, y_tiles: float, width_tiles: int, platforms: Array[Dictionary]) -> void:
	var platform := PlatScene.instantiate()
	platform.set("width_tiles", width_tiles)
	platform.position = Vector2(x_tiles * float(TILE), y_tiles * float(TILE))
	root.add_child(platform)
	platform.owner = root
	platforms.append({
		"x": platform.position.x,
		"y": platform.position.y,
		"width_tiles": width_tiles,
	})


static func _apply_archetype(tm: TileMapLayer, root: Node2D, mask: int, archetype: String, platforms: Array[Dictionary]) -> void:
	match archetype:
		"staggered_steps":
			_fill_rect(tm, 8, 2, 2, 4)
			_fill_rect(tm, 16, 2, 2, 3)
			_add_platform(root, 4, 15.0, 4, platforms)
			_add_platform(root, 18, 15.0, 4, platforms)
			_add_platform(root, 10, 13.5, 6, platforms)
		"central_pillar":
			_fill_rect(tm, 11, 5, 4, 7)
			_add_platform(root, 10, 15.0, 6, platforms)
			_add_platform(root, 3, 13.0, 4, platforms)
			_add_platform(root, 19, 13.0, 4, platforms)
		"twin_towers":
			_fill_rect(tm, 4, 3, 2, 10)
			_fill_rect(tm, 20, 3, 2, 10)
			_add_platform(root, 8, 15.0, 8, platforms)
			_add_platform(root, 8, 9.0, 8, platforms)
		"sunken_pit":
			_fill_rect(tm, 2, 10, 2, 2)
			_fill_rect(tm, 22, 10, 2, 2)
			_add_platform(root, 10, 16.5, 6, platforms)
			_add_platform(root, 3, 12.5, 4, platforms)
			_add_platform(root, 19, 12.5, 4, platforms)
		"zigzag_climb":
			_add_platform(root, 6, 15.0, 4, platforms)
			_add_platform(root, 17, 13.5, 4, platforms)
			_add_platform(root, 6, 12.0, 4, platforms)
			_add_platform(root, 17, 10.5, 4, platforms)
		_:
			push_warning("ChunkScaffold: unknown archetype '%s'; using staggered_steps" % archetype)
			_apply_archetype(tm, root, mask, "staggered_steps", platforms)
			return
	if (mask & DIR_DOWN) != 0 and (mask & DIR_UP) == 0:
		_add_platform(root, 10, 18.0, 6, platforms)


static func _add_top_door_ladder(root: Node2D, archetype: String, platforms: Array[Dictionary]) -> void:
	var left_anchor := 6
	var right_anchor := 17
	var width := 4
	match archetype:
		"central_pillar":
			left_anchor = 5
			right_anchor = 16
			width = 3
		"twin_towers", "sunken_pit":
			left_anchor = 7
			right_anchor = 16
	var row := 16.5
	var side := 0
	while row > 3.0:
		var anchor := left_anchor if side == 0 else right_anchor
		_add_platform(root, anchor, row, width, platforms)
		side = 1 - side
		row -= 1.5
	_add_platform(root, H_DOOR_START - 1, 3.0, (H_DOOR_END - H_DOOR_START) + 3, platforms)


static func _pick_perch(platforms: Array[Dictionary]) -> Dictionary:
	var candidates: Array[Dictionary] = []
	for platform in platforms:
		var y := float(platform["y"])
		if y >= 80.0 and y <= 240.0 and int(platform["width_tiles"]) >= 3:
			candidates.append(platform)
	if candidates.is_empty():
		return {}
	return candidates[candidates.size() / 2]


static func _add_markers(root: Node2D, mask: int, platforms: Array[Dictionary], rng: RandomNumberGenerator, attach_marker_script: bool) -> void:
	# Column range 10-15 is the bottom-door gap; ground markers must sit on
	# columns whose ±8px probe window still hits solid floor tiles.
	var ground_x: Array[float] = [128.0, 280.0, 304.0]
	var first_x: float = ground_x[rng.randi_range(0, ground_x.size() - 1)]
	_add_marker(root, Vector2(first_x, 272.0), 0, rng, attach_marker_script)
	if _bit_count(mask) >= 2:
		var remaining: Array[float] = []
		for candidate in ground_x:
			if candidate != first_x:
				remaining.append(candidate)
		_add_marker(root, Vector2(remaining[rng.randi_range(0, remaining.size() - 1)], 272.0), 0, rng, attach_marker_script)
	var perch := _pick_perch(platforms)
	if not perch.is_empty():
		var perch_x := float(perch["x"]) + minf(48.0, int(perch["width_tiles"]) * 8.0)
		_add_marker(root, Vector2(perch_x, float(perch["y"]) - 12.0), 1, rng, attach_marker_script)
	if (mask & (DIR_UP | DIR_DOWN)) != 0:
		var air_x := 160.0 if rng.randi_range(0, 1) == 0 else 232.0
		_add_marker(root, Vector2(air_x, 96.0), 2, rng, attach_marker_script)
	if _bit_count(mask) >= 3:
		_add_marker(root, Vector2(296.0, 272.0), 0, rng, attach_marker_script)


static func _add_marker(root: Node2D, position: Vector2, spawn_role: int, rng: RandomNumberGenerator, attach_marker_script: bool) -> void:
	var marker := Node2D.new()
	marker.name = "SpawnPoint_%d_r%d" % [rng.randi_range(0, 99999), spawn_role]
	marker.position = position
	if attach_marker_script:
		var spawn_script := load("res://scripts/world/enemy_spawn_point.gd") as GDScript
		if spawn_script != null:
			marker.set_script(spawn_script)
			marker.set("spawn_role", spawn_role)
	root.add_child(marker)
	marker.owner = root


static func _bit_count(mask: int) -> int:
	var count := 0
	var bits := mask
	while bits != 0:
		count += bits & 1
		bits >>= 1
	return count
