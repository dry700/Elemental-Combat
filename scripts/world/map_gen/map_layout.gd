class_name MapLayout
extends RefCounted

const DIR_UP := 1
const DIR_RIGHT := 2
const DIR_DOWN := 4
const DIR_LEFT := 8

var grid_w: int
var grid_h: int
var grid: Dictionary = {}
var start_cell: Vector2i
var finish_cell: Vector2i
var reward_cell: Vector2i = Vector2i(-1, -1)


func _init(w: int, h: int) -> void:
	grid_w = w
	grid_h = h


func generate(rng: RandomNumberGenerator) -> bool:
	for attempt in range(8):
		grid.clear()
		reward_cell = Vector2i(-1, -1)
		var path := _generate_main_path(rng)
		if not path.is_empty() and _try_place_reward(path, attempt >= 7, rng):
			return true
	grid.clear()
	return false


func _generate_main_path(rng: RandomNumberGenerator) -> Array[Vector2i]:
	var current := Vector2i(0, rng.randi_range(0, grid_h - 1))
	start_cell = current
	grid[current] = 0
	var path: Array[Vector2i] = [current]

	while current.x < grid_w - 1:
		var choices: Array[Vector2i] = [
			Vector2i(1, 0),
			Vector2i(1, 0),
			Vector2i(1, 0),
		]
		if current.y > 0 and not grid.has(current + Vector2i(0, -1)):
			choices.append(Vector2i(0, -1))
		if current.y < grid_h - 1 and not grid.has(current + Vector2i(0, 1)):
			choices.append(Vector2i(0, 1))

		var step: Vector2i = choices[rng.randi_range(0, choices.size() - 1)]
		var next_cell := current + step
		var dir_bit := _dir_bit_from_step(step)
		grid[current] = int(grid[current]) | dir_bit
		grid[next_cell] = int(grid.get(next_cell, 0)) | _opposite_dir_bit(dir_bit)
		current = next_cell
		path.append(current)

	finish_cell = current
	return path


func _try_place_reward(path: Array[Vector2i], allow_vertical: bool, rng: RandomNumberGenerator) -> bool:
	var candidates: Array[Dictionary] = []
	for cell in path:
		if cell == start_cell or cell == finish_cell:
			continue
		for step in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			if not allow_vertical and step.y != 0:
				continue
			var neighbor: Vector2i = cell + step
			if neighbor.x < 0 or neighbor.x >= grid_w or neighbor.y < 0 or neighbor.y >= grid_h:
				continue
			if grid.has(neighbor):
				continue
			candidates.append({"cell": cell, "dir": step})
	if candidates.is_empty():
		return false

	var choice: Dictionary = candidates[rng.randi_range(0, candidates.size() - 1)]
	var parent: Vector2i = choice["cell"]
	var step: Vector2i = choice["dir"]
	var dir_bit := _dir_bit_from_step(step)
	grid[parent] = int(grid[parent]) | dir_bit
	reward_cell = parent + step
	grid[reward_cell] = _opposite_dir_bit(dir_bit)
	return true


func _dir_bit_from_step(step: Vector2i) -> int:
	if step == Vector2i(1, 0):
		return DIR_RIGHT
	if step == Vector2i(-1, 0):
		return DIR_LEFT
	if step == Vector2i(0, -1):
		return DIR_UP
	if step == Vector2i(0, 1):
		return DIR_DOWN
	return 0


func _opposite_dir_bit(dir_bit: int) -> int:
	match dir_bit:
		DIR_UP:
			return DIR_DOWN
		DIR_RIGHT:
			return DIR_LEFT
		DIR_DOWN:
			return DIR_UP
		DIR_LEFT:
			return DIR_RIGHT
	return 0
