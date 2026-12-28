class_name MapGenerator
extends RefCounted

const MapLayoutScript := preload("res://scripts/world/map_gen/map_layout.gd")
const ChunkCatalogueScript := preload("res://scripts/world/map_gen/chunk_catalogue.gd")

const CHUNK_W := 416.0
const CHUNK_H := 320.0

const DIR_UP := 1
const DIR_RIGHT := 2
const DIR_DOWN := 4
const DIR_LEFT := 8

enum RewardKind { SMALL_CACHE, BIG_CACHE, MINI_BOSS, SWARM }
enum RewardState { SEALED, OPENING, OPEN, ENCOUNTER_ACTIVE, PRIZE_READY, COMPLETE }

const REWARD_KIND_NAMES := [&"small_cache", &"big_cache", &"mini_boss", &"swarm"]
const REWARD_STATE_NAMES := [&"sealed", &"opening", &"open", &"encounter_active", &"prize_ready", &"complete"]
const SMALL_CACHE_ROLL_CUTOFF := 50
const BIG_CACHE_ROLL_CUTOFF := 80
const MINI_BOSS_ROLL_CUTOFF := 90

var grid_w: int
var grid_h: int
var grid: Dictionary # Vector2i -> int (mask)

var start_cell: Vector2i
var finish_cell: Vector2i
var shop_cell: Vector2i = Vector2i(-1, -1)
var reward_cell: Vector2i = Vector2i(-1, -1)
var reward_kind: String = "chest"
var reward_cleared: bool = false
var reward_seed: int = 0
var reward_payload: Dictionary = {}
var reward_state: String = "sealed"
var chunk_paths: Dictionary = {} # Vector2i -> selected PackedScene path; empty until assigned or for emergency fallback.

# A dictionary mapping mask (int) -> Array[PackedScene]
var chunk_pool: Dictionary = {}
var chunk_entries: Dictionary = {} # resource path -> catalogue metadata
var seed: int = 0
var rng := RandomNumberGenerator.new()

func _init(w: int, h: int) -> void:
	grid_w = w
	grid_h = h
	grid = {}


static func roll_reward_kind(rng: RandomNumberGenerator) -> int:
	assert(rng != null, "MapGenerator.roll_reward_kind requires a seeded RNG")
	var roll := rng.randi_range(0, 99)
	if roll < SMALL_CACHE_ROLL_CUTOFF:
		return RewardKind.SMALL_CACHE
	if roll < BIG_CACHE_ROLL_CUTOFF:
		return RewardKind.BIG_CACHE
	if roll < MINI_BOSS_ROLL_CUTOFF:
		return RewardKind.MINI_BOSS
	return RewardKind.SWARM


static func reward_kind_name(kind: int) -> StringName:
	if kind < 0 or kind >= REWARD_KIND_NAMES.size():
		push_error("MapGenerator: invalid reward kind %d" % kind)
		return &""
	return REWARD_KIND_NAMES[kind]


static func is_valid_reward_kind(value: Variant) -> bool:
	if not (value is String or value is StringName):
		return false
	return REWARD_KIND_NAMES.has(StringName(value))


static func is_valid_reward_state(value: Variant) -> bool:
	if not (value is String or value is StringName):
		return false
	return REWARD_STATE_NAMES.has(StringName(value))


static func is_valid_reward_payload(payload: Variant) -> bool:
	if not payload is Dictionary:
		return false
	var qi_amount: Variant = payload.get("qi_amount")
	if not (qi_amount is int or qi_amount is float):
		return false
	if not is_finite(float(qi_amount)) or float(qi_amount) < 0.0:
		return false
	var qi_claimed: Variant = payload.get("qi_claimed")
	if not qi_claimed is bool:
		return false
	var runes: Variant = payload.get("runes")
	var claimed_rune_ids: Variant = payload.get("claimed_rune_ids")
	if not (runes is Array and claimed_rune_ids is Array):
		return false

	var known_rune_ids: Dictionary = {}
	for rune_entry in runes:
		if not rune_entry is Dictionary:
			return false
		var raw_id: Variant = rune_entry.get("id")
		if not (raw_id is String or raw_id is StringName):
			return false
		var rune_id := String(raw_id)
		if rune_id.is_empty() or known_rune_ids.has(rune_id):
			return false
		var raw_rune: Variant = rune_entry.get("rune")
		if not raw_rune is Dictionary:
			return false
		var rune := RuneData.from_dict(raw_rune)
		if rune == null or rune.target != RuneData.Target.WEAPON or not Elements.ALL.has(rune.element):
			return false
		known_rune_ids[rune_id] = true

	var claimed_ids: Dictionary = {}
	for raw_claimed_id in claimed_rune_ids:
		if not (raw_claimed_id is String or raw_claimed_id is StringName):
			return false
		var claimed_id := String(raw_claimed_id)
		if not known_rune_ids.has(claimed_id) or claimed_ids.has(claimed_id):
			return false
		claimed_ids[claimed_id] = true
	return true


func load_pool_from_dir(_path: String) -> void:
	chunk_pool.clear()
	chunk_entries.clear()
	for entry in ChunkCatalogueScript.ENTRIES:
		var scene_path := str(entry["path"])
		if ResourceLoader.exists(scene_path):
			var scene: PackedScene = load(scene_path) as PackedScene
			if scene == null:
				continue
			var mask := int(entry["door_mask"])
			chunk_entries[scene_path] = entry
			if not chunk_pool.has(mask):
				chunk_pool[mask] = []
			chunk_pool[mask].append(scene)

func generate(requested_seed: int = -1) -> void:
	chunk_paths.clear()
	reward_cleared = false
	if requested_seed >= 0:
		seed = requested_seed
	else:
		seed = Time.get_ticks_usec()
	rng.seed = seed
	# Reward generation uses its own stream so chunk selection cannot perturb it.
	var reward_rng := RandomNumberGenerator.new()
	reward_rng.seed = seed ^ 0x5f3759df
	reward_seed = reward_rng.randi()
	reward_rng.seed = reward_seed
	reward_kind = String(reward_kind_name(roll_reward_kind(reward_rng)))
	reward_state = "encounter_active" if reward_kind in ["mini_boss", "swarm"] else "sealed"
	reward_payload = _roll_reward_payload(reward_kind, reward_rng)

	var layout := MapLayoutScript.new(grid_w, grid_h)
	if not layout.generate(rng):
		push_error("MapGenerator: layout generation failed")
		grid.clear()
		return
	grid = layout.grid.duplicate(true)
	start_cell = layout.start_cell
	finish_cell = layout.finish_cell
	reward_cell = layout.reward_cell
	shop_cell = reward_cell


func _roll_reward_payload(kind: String, loot_rng: RandomNumberGenerator) -> Dictionary:
	var qi_amount := 15.0 if kind == "small_cache" else (40.0 if kind in ["mini_boss", "swarm"] else 30.0)
	var rune_count := 1 if kind == "small_cache" else 2
	var runes: Array[Dictionary] = []
	var roller := RuneRoller.default()
	for index in range(rune_count):
		var element := Elements.ALL[loot_rng.randi_range(0, Elements.ALL.size() - 1)]
		var rune := roller.roll(element, RuneData.Target.WEAPON, loot_rng)
		runes.append({"id": "reward_%d" % index, "rune": rune.to_dict()})
	return {"qi_amount": qi_amount, "qi_claimed": false, "runes": runes, "claimed_rune_ids": []}

func build_map(parent: Node2D) -> void:
	for cell in grid:
		var mask: int = grid[cell]
		var chunk_node: Node2D = null
		var has_saved_assignment: bool = chunk_paths.has(cell)
		var scene_path := str(chunk_paths.get(cell, ""))
		var scene: PackedScene
		if scene_path != "" and ResourceLoader.exists(scene_path):
			scene = load(scene_path) as PackedScene
		if scene == null and has_saved_assignment and scene_path != "":
			push_warning("MapGenerator: saved chunk '%s' is unavailable; using fallback" % scene_path)
		if scene == null and (not has_saved_assignment or scene_path.is_empty()):
			var candidates: Array[PackedScene] = _get_superset_candidates(mask, get_cell_role(cell))
			var varied: Array[PackedScene] = []
			for candidate in candidates:
				if not _has_adjacent_chunk_path(cell, candidate.resource_path):
					varied.append(candidate)
			if not varied.is_empty():
				candidates = varied
			if not candidates.is_empty():
				scene = _pick_weighted_chunk(candidates)
				chunk_paths[cell] = scene.resource_path
		if scene != null:
			chunk_node = scene.instantiate() as Node2D
		else:
			push_error("MapGenerator: no authored chunk available for cell %s mask %d; building emergency fallback" % [cell, mask])
			chunk_paths[cell] = ""
			chunk_node = _build_fallback_chunk(mask)
			
		chunk_node.position = Vector2(cell.x * CHUNK_W, cell.y * CHUNK_H)
		parent.add_child(chunk_node)
		_seal_extra_doors(chunk_node, mask)
		_add_seam_bridges(chunk_node, mask)
		
		if cell == start_cell:
			chunk_node.add_to_group("start_chunk")
		if cell == finish_cell:
			chunk_node.add_to_group("finish_chunk")
		if cell == reward_cell or cell == shop_cell:
			chunk_node.add_to_group("reward_chunk")


func _get_superset_candidates(mask: int, preferred_role: String = "") -> Array[PackedScene]:
	var exact: Array[PackedScene] = []
	var supersets: Array[PackedScene] = []
	var role_exact: Array[PackedScene] = []
	var role_supersets: Array[PackedScene] = []
	for pool_mask in chunk_pool:
		var scenes: Array = chunk_pool[pool_mask]
		var chunk_mask := int(pool_mask)
		for scene in scenes:
			var entry: Dictionary = chunk_entries.get(scene.resource_path, {})
			var roles: Array = entry.get("roles", [])
			var role_matches := preferred_role.is_empty() or roles.has(preferred_role)
			if chunk_mask == mask:
				exact.append(scene)
				if role_matches:
					role_exact.append(scene)
			elif (chunk_mask & mask) == mask:
				supersets.append(scene)
				if role_matches:
					role_supersets.append(scene)
	if not role_exact.is_empty():
		return role_exact
	if not role_supersets.is_empty():
		return role_supersets
	return exact if not exact.is_empty() else supersets


func _has_adjacent_chunk_path(cell: Vector2i, resource_path: String) -> bool:
	for neighbor in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		if str(chunk_paths.get(cell + neighbor, "")) == resource_path:
			return true
	return false


func _pick_weighted_chunk(candidates: Array[PackedScene]) -> PackedScene:
	var total_weight := 0
	for candidate in candidates:
		var entry: Dictionary = chunk_entries.get(candidate.resource_path, {})
		total_weight += maxi(1, int(entry.get("weight", 1)))
	var roll := rng.randi_range(1, maxi(1, total_weight))
	for candidate in candidates:
		var entry: Dictionary = chunk_entries.get(candidate.resource_path, {})
		roll -= maxi(1, int(entry.get("weight", 1)))
		if roll <= 0:
			return candidate
	return candidates.back()


func _seal_extra_doors(chunk_node: Node2D, mask: int) -> void:
	var tile_map: TileMapLayer = null
	for child in chunk_node.get_children():
		if child is TileMapLayer:
			tile_map = child as TileMapLayer
			break
	if tile_map == null:
		return
	var w_tiles := 26
	var h_tiles := 20
	var h_door_start := 10
	var h_door_end := 16
	var v_door_start := 13
	var v_door_end := 18
	for x in range(w_tiles):
		var has_top_door := (mask & DIR_UP) != 0 and x >= h_door_start and x < h_door_end
		var has_bottom_door := (mask & DIR_DOWN) != 0 and x >= h_door_start and x < h_door_end
		for y in range(2):
			if not has_top_door:
				tile_map.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)
		for y in range(h_tiles - 2, h_tiles):
			if not has_bottom_door:
				tile_map.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)
	for y in range(h_tiles):
		var has_left_door := (mask & DIR_LEFT) != 0 and y >= v_door_start and y < v_door_end
		var has_right_door := (mask & DIR_RIGHT) != 0 and y >= v_door_start and y < v_door_end
		for x in range(2):
			if not has_left_door:
				tile_map.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)
		for x in range(w_tiles - 2, w_tiles):
			if not has_right_door:
				tile_map.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)


func _add_seam_bridges(chunk_node: Node2D, mask: int) -> void:
	var plat_scene := load("res://scenes/world/one_way_platform.tscn") as PackedScene
	if plat_scene == null:
		push_warning("MapGenerator: could not load seam bridge platform scene")
		return
	if (mask & DIR_UP) != 0:
		var top_bridge = plat_scene.instantiate()
		top_bridge.name = "AssemblerTopSeamBridge"
		top_bridge.set("width_tiles", 6)
		top_bridge.position = Vector2(10 * 16.0, 0.0)
		chunk_node.add_child(top_bridge)
	if (mask & DIR_DOWN) != 0:
		var bottom_bridge = plat_scene.instantiate()
		bottom_bridge.name = "AssemblerBottomSeamBridge"
		bottom_bridge.set("width_tiles", 6)
		bottom_bridge.position = Vector2(10 * 16.0, 304.0)
		chunk_node.add_child(bottom_bridge)


func get_map_bounds() -> Rect2:
	if grid.is_empty():
		return Rect2()

	var min_cell := Vector2i(grid_w, grid_h)
	var max_cell := Vector2i(-1, -1)
	for cell: Vector2i in grid:
		min_cell.x = mini(min_cell.x, cell.x)
		min_cell.y = mini(min_cell.y, cell.y)
		max_cell.x = maxi(max_cell.x, cell.x)
		max_cell.y = maxi(max_cell.y, cell.y)

	var position := Vector2(min_cell.x * CHUNK_W, min_cell.y * CHUNK_H)
	var size := Vector2(
			(max_cell.x - min_cell.x + 1) * CHUNK_W,
			(max_cell.y - min_cell.y + 1) * CHUNK_H)
	return Rect2(position, size)


func get_cell_role(cell: Vector2i) -> String:
	if cell == start_cell:
		return "start"
	if cell == finish_cell:
		return "finish"
	if cell == reward_cell:
		return "reward"
	var mask := int(grid.get(cell, 0))
	if (mask & (DIR_UP | DIR_DOWN)) != 0:
		return "traversal"
	return "combat"


func to_dict() -> Dictionary:
	var cells: Array[Dictionary] = []
	for y in range(grid_h):
		for x in range(grid_w):
			var cell := Vector2i(x, y)
			if not grid.has(cell):
				continue
			cells.append({
				"x": x,
				"y": y,
				"mask": int(grid[cell]),
				"chunk_path": str(chunk_paths.get(cell, "")),
			})
	return {
		"version": 2,
		"seed": seed,
		"grid_w": grid_w,
		"grid_h": grid_h,
		"start_cell": [start_cell.x, start_cell.y],
		"finish_cell": [finish_cell.x, finish_cell.y],
		"reward_cell": [reward_cell.x, reward_cell.y],
		"shop_cell": [reward_cell.x, reward_cell.y],
		"reward_kind": reward_kind,
		"reward_cleared": reward_cleared,
		"reward_seed": reward_seed,
		"reward_payload": reward_payload.duplicate(true),
		"reward_state": reward_state,
		"cells": cells,
	}


func load_layout(data: Dictionary) -> bool:
	var version := int(data.get("version", 1))
	if version < 1 or version > 2:
		push_warning("MapGenerator: legacy or missing map_structure version; saved layout may be incompatible")
		return false
	var saved_width := int(data.get("grid_w", 0))
	var saved_height := int(data.get("grid_h", 0))
	var saved_cells: Variant = data.get("cells", [])
	var saved_start: Variant = data.get("start_cell", [])
	var saved_finish: Variant = data.get("finish_cell", [])
	var saved_reward: Variant = data.get("reward_cell", data.get("shop_cell", [-1, -1]))
	if saved_width != grid_w or saved_height != grid_h:
		return false
	if not saved_cells is Array or not saved_start is Array or not saved_finish is Array:
		return false
	if saved_start.size() != 2 or saved_finish.size() != 2:
		return false
	if "reward_cell" in data and not saved_reward is Array:
		return false
	if "shop_cell" in data and not data["shop_cell"] is Array:
		return false
	if saved_reward is Array and saved_reward.size() != 2:
		return false
	var restored_grid: Dictionary = {}
	var restored_paths: Dictionary = {}
	for entry in saved_cells:
		if not entry is Dictionary:
			return false
		var cell := Vector2i(int(entry.get("x", -1)), int(entry.get("y", -1)))
		if cell.x < 0 or cell.x >= grid_w or cell.y < 0 or cell.y >= grid_h or restored_grid.has(cell):
			return false
		restored_grid[cell] = int(entry.get("mask", 0))
		restored_paths[cell] = str(entry.get("chunk_path", ""))
	var restored_start := Vector2i(int(saved_start[0]), int(saved_start[1]))
	var restored_finish := Vector2i(int(saved_finish[0]), int(saved_finish[1]))
	if not restored_grid.has(restored_start) or not restored_grid.has(restored_finish):
		return false
	var restored_reward: Vector2i = Vector2i(-1, -1)
	if saved_reward is Array:
		restored_reward = Vector2i(int(saved_reward[0]), int(saved_reward[1]))
		if restored_reward != Vector2i(-1, -1) and (not restored_grid.has(restored_reward)):
			return false
	grid = restored_grid
	chunk_paths = restored_paths
	start_cell = restored_start
	finish_cell = restored_finish
	reward_cell = restored_reward
	shop_cell = restored_reward
	reward_cleared = bool(data.get("reward_cleared", false))
	seed = int(data.get("seed", 0))
	rng.seed = seed
	var saved_kind: Variant = data.get("reward_kind", "chest")
	if version == 1:
		reward_kind = "mini_boss" if str(saved_kind) == "mini_boss" else "small_cache"
		reward_state = "complete" if reward_cleared else ("encounter_active" if reward_kind == "mini_boss" else "sealed")
		reward_seed = seed ^ 0x5f3759df
		reward_payload = _roll_reward_payload(reward_kind, _rng_for_seed(reward_seed))
		if reward_cleared:
			reward_payload["qi_claimed"] = true
			var claimed_ids: Array[String] = []
			for rune_entry in reward_payload.get("runes", []):
				claimed_ids.append(str(rune_entry.get("id", "")))
			reward_payload["claimed_rune_ids"] = claimed_ids
	else:
		if not is_valid_reward_kind(saved_kind) or not is_valid_reward_state(data.get("reward_state")) or not is_valid_reward_payload(data.get("reward_payload")):
			return false
		reward_kind = str(saved_kind)
		reward_seed = int(data.get("reward_seed", seed))
		reward_state = str(data["reward_state"])
		reward_payload = (data["reward_payload"] as Dictionary).duplicate(true)
	return true


static func _rng_for_seed(value: int) -> RandomNumberGenerator:
	var seeded := RandomNumberGenerator.new()
	seeded.seed = value
	return seeded

func _build_fallback_chunk(mask: int) -> Node2D:
	var root := Node2D.new()
	var tm := TileMapLayer.new()
	var ts := load("res://scenes/world/chunks/chunk_tileset.tres") as TileSet
	tm.tile_set = ts
	root.add_child(tm)
	
	var w_tiles = 26
	var h_tiles = 20
	var thickness = 2
	
	# Horizontal doors (top/bottom) centered
	var h_door_start = (w_tiles - 6) / 2
	var h_door_end = h_door_start + 6
	
	# Vertical doors (left/right) placed at floor level
	var v_door_end = h_tiles - thickness
	var v_door_start = v_door_end - 5
	
	for x in range(w_tiles):
		for y in range(h_tiles):
			var is_wall = false
			if y < thickness:
				if (mask & DIR_UP) == 0 or (x < h_door_start or x >= h_door_end):
					is_wall = true
			elif y >= h_tiles - thickness:
				if (mask & DIR_DOWN) == 0 or (x < h_door_start or x >= h_door_end):
					is_wall = true
			elif x < thickness:
				if (mask & DIR_LEFT) == 0 or (y < v_door_start or y >= v_door_end):
					is_wall = true
			elif x >= w_tiles - thickness:
				if (mask & DIR_RIGHT) == 0 or (y < v_door_start or y >= v_door_end):
					is_wall = true
			
			if is_wall:
				tm.set_cell(Vector2i(x, y), 1, Vector2i(0, 0), 0)
				
	var plat_scene := load("res://scenes/world/one_way_platform.tscn") as PackedScene
	var add_plat = func(px: float, py: float, pw: int):
		var p = plat_scene.instantiate()
		p.set("width_tiles", pw)
		p.position = Vector2(px * 16.0, py * 16.0)
		root.add_child(p)
	
	# Create a zigzag staircase if the player needs to climb UP
	if mask & DIR_UP:
		add_plat.call(4, 16.5, 7)
		add_plat.call(15, 15.0, 7)
		add_plat.call(4, 13.5, 7)
		add_plat.call(15, 12.0, 7)
		add_plat.call(4, 10.5, 7)
		add_plat.call(15, 9.0, 7)
		add_plat.call(4, 7.5, 7)
		add_plat.call(15, 6.0, 7)
		add_plat.call(4, 4.5, 7)
		add_plat.call(h_door_start - 1, 3.0, h_door_end - h_door_start + 3)
	if (mask & DIR_DOWN) and not (mask & DIR_UP):
		add_plat.call(float(h_door_start), 18.0, 6)

	return root
