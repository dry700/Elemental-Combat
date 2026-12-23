extends SceneTree
## Scaffold tool for the chunk-diversity rework. Emits NEW chunk scene
## variants built by scripts/editor_tools/chunk_scaffold.gd and refuses to
## overwrite any existing scene, so hand-authored chunks are never clobbered.
## Run headless with:
##   <godot> --headless --path <project> -s res://scripts/editor_tools/scaffold_chunks.gd

const ChunkScaffoldScript := preload("res://scripts/editor_tools/chunk_scaffold.gd")

const TARGETS := [
	{"name": "chunk_vertical_v2", "mask": 5, "archetype": "twin_towers", "seed": 501},
	{"name": "chunk_dead_end_up_v2", "mask": 1, "archetype": "central_pillar", "seed": 502},
	{"name": "chunk_dead_end_down_v2", "mask": 4, "archetype": "sunken_pit", "seed": 503},
	{"name": "chunk_corner_ur_v2", "mask": 3, "archetype": "staggered_steps", "seed": 504},
	{"name": "chunk_corner_rd_v2", "mask": 6, "archetype": "sunken_pit", "seed": 505},
	{"name": "chunk_corner_lu_v2", "mask": 9, "archetype": "zigzag_climb", "seed": 506},
	{"name": "chunk_corner_dl_v2", "mask": 12, "archetype": "twin_towers", "seed": 507},
	{"name": "chunk_junction_urd_v2", "mask": 7, "archetype": "zigzag_climb", "seed": 508},
	{"name": "chunk_junction_uld_v2", "mask": 13, "archetype": "staggered_steps", "seed": 509},
	{"name": "chunk_drop_v2", "mask": 14, "archetype": "central_pillar", "seed": 510},
]


func _init() -> void:
	var written := 0
	for target in TARGETS:
		var scene_name := str(target["name"])
		var mask := int(target["mask"])
		var archetype := str(target["archetype"])
		var seed_value := int(target["seed"])
		var path := "res://scenes/world/chunks/%s.tscn" % scene_name
		if ResourceLoader.exists(path) or FileAccess.file_exists(path):
			push_warning("scaffold_chunks: refusing to overwrite existing scene %s" % path)
			continue
		var chunk: Node2D = ChunkScaffoldScript.build_chunk(mask, archetype, seed_value, false)
		if chunk == null:
			push_error("scaffold_chunks: builder returned nothing for %s" % scene_name)
			continue
		var errors := _structural_errors(chunk, mask)
		chunk.free()
		if not errors.is_empty():
			push_error("scaffold_chunks: %s failed validation: %s; not saved" % [scene_name, errors])
			continue
		var fresh := ChunkScaffoldScript.build_chunk(mask, archetype, seed_value, false)
		var packed := PackedScene.new()
		packed.pack(fresh)
		var err := ResourceSaver.save(packed, path)
		fresh.free()
		if err != OK:
			push_error("scaffold_chunks: failed to save %s (error %d)" % [path, err])
		else:
			_patch_marker_scripts(path)
			written += 1
			print("scaffold_chunks: wrote %s" % path)
	print("scaffold_chunks: wrote %d new scene(s)" % written)
	quit()


func _patch_marker_scripts(path: String) -> void:
	## The tool process has no project autoloads, so EnemySpawnPoint.gd
	## cannot compile here and PackedScene.pack() drops the marker script
	## and its exported spawn_role. The saved scene text is patched instead:
	## marker names carry the role ("..._r<role>") and this rewrites each
	## marker node with the script reference and persisted property, both of
	## which resolve fine wherever autoloads exist (game, editor, GUT).
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("scaffold_chunks: could not read saved scene %s for patching" % path)
		return
	var script_resource := '[ext_resource type="Script" path="res://scripts/world/enemy_spawn_point.gd" id="5_spawn"]'
	var first_node := text.find("[node ")
	if first_node == -1:
		push_error("scaffold_chunks: %s has no nodes to patch" % path)
		return
	text = text.insert(first_node, script_resource + "\n\n")
	var lines := text.split("\n")
	var patched: PackedStringArray = PackedStringArray()
	for line in lines:
		patched.append(line)
		if line.begins_with("[node name=\"SpawnPoint_"):
			patched.append("script = ExtResource(\"5_spawn\")")
			patched.append("spawn_role = %d" % _role_from_node_line(line))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("scaffold_chunks: could not reopen %s for patching" % path)
		return
	file.store_string("\n".join(patched))
	file.close()


func _role_from_node_line(line: String) -> int:
	var role_tag := line.find("_r")
	if role_tag == -1:
		return 0
	var tail := line.substr(role_tag + 2)
	var digits := ""
	for character in tail:
		if String(character).is_valid_int():
			digits += character
		else:
			break
	return int(digits) if digits.is_valid_int() else 0


## Self-contained door-contract check: the catalogue validator cannot run
## under `-s` tools (its script depends on project autoloads), so the tool
## verifies the authored boundary contract directly on the built chunk.
func _structural_errors(chunk: Node2D, mask: int) -> Array[String]:
	var errors: Array[String] = []
	var tm: TileMapLayer = null
	for child in chunk.get_children():
		if child is TileMapLayer:
			tm = child as TileMapLayer
			break
	if tm == null:
		errors.append("missing TileMapLayer")
		return errors
	var up := (mask & 1) != 0
	var right := (mask & 2) != 0
	var down := (mask & 4) != 0
	var left := (mask & 8) != 0
	for x in range(26):
		for y in [0, 1]:
			var occupied := tm.get_cell_source_id(Vector2i(x, y)) != -1
			var expected := not up or not (x >= 10 and x < 16)
			if occupied != expected:
				errors.append("top boundary mismatch at (%d,%d)" % [x, y])
		for y in [18, 19]:
			var bottom_occupied := tm.get_cell_source_id(Vector2i(x, y)) != -1
			var bottom_expected := not down or not (x >= 10 and x < 16)
			if bottom_occupied != bottom_expected:
				errors.append("bottom boundary mismatch at (%d,%d)" % [x, y])
	for y in range(13, 18):
		for x in [0, 1]:
			var left_occupied := tm.get_cell_source_id(Vector2i(x, y)) != -1
			if left_occupied == left:
				errors.append("left boundary mismatch at (%d,%d)" % [x, y])
		for x in [24, 25]:
			var right_occupied := tm.get_cell_source_id(Vector2i(x, y)) != -1
			if right_occupied == right:
				errors.append("right boundary mismatch at (%d,%d)" % [x, y])
	if (mask & 1) != 0:
		var has_high_platform := false
		for child in chunk.get_children():
			if child is StaticBody2D and (child as StaticBody2D).position.y <= 72.0:
				has_high_platform = true
				break
		if not has_high_platform:
			errors.append("up door without a reachable top platform")
	return errors
