extends Node
## Sequences a single run's rooms (Section 2.3: "run-based progression").
## Deliberately linear, not branching — a small, contained addition
## rather than a full level-graph system. Paths listed as constants,
## matching this project's existing autoload convention (input_setup.gd's
## KEYCODE constants) — a script-only autoload has no Inspector to set
## exports on anyway.
##
## Save/resume (SaveManager, Section 6.2): every successful room
## transition autosaves the room sequence, current index, elapsed time,
## and the player's health/armor/equipped weapons+skills. Deliberately
## NOT mid-room precise — enemy state (which are alive, their current
## HP/status) is never captured, so resuming always re-enters a room
## fresh from its EnemySpawnPoints, same as if the player had just
## walked in. Saving full enemy state would mean serializing
## ElementalStatus/DoT/Disable timers mid-tick for an arbitrary number
## of enemies — a much bigger surface than "resume where I left off"
## actually needs; most roguelikes checkpoint at room/floor boundaries
## for exactly this reason.

const ROOM_SCENE_PATHS: Array[String] = [
	"res://scenes/world/rooms/procedural_room.tscn",
]

## Guaranteed final combat encounter — never part of the random pool
## above or eligible for its "no immediate repeats" shuffle. The boss
## shop follows it as the run's Stop / Go deeper decision room.
const BOSS_ROOM_SCENE_PATH: String = "res://scenes/world/rooms/room_boss.tscn"
const SHOP_ROOM_SCENE_PATH: String = "res://scenes/world/rooms/shop_room.tscn"
const BOSS_SHOP_ROOM_SCENE_PATH: String = "res://scenes/world/rooms/boss_shop_room.tscn"
const START_ROOM_SCENE_PATH: String = "res://scenes/world/rooms/start_room.tscn"

const ROOMS_PER_RUN: int = 3  ## Normal combat rooms, each followed by a shop; boss and boss shop are appended.

var _sequence: Array[String] = []
var _current_index: int = -1
var _current_room: Node = null
var _room_container: Node = null
var _player: Player = null
var _elapsed_sec: float = 0.0
var _run_active: bool = false
var _map_structure_to_restore: Dictionary = {}
var _shop_state_to_restore: Dictionary = {}

var loop: int = 1
var _continue_loop: bool = false
var loadout_rolled: bool = false
var debug_tutorial_override: bool = false

var pending_weapon_path: String = ""
var pending_secondary_weapon_path: String = ""
var pending_skill_1_path: String = ""
var pending_skill_2_path: String = ""
var pending_passive_path: String = ""
var pending_weapon_rune: Dictionary = {}
var pending_secondary_weapon_rune: Dictionary = {}

var _room_start_time: float = 0.0
var _room_start_hp: float = 0.0
var _room_start_qi_earned: float = 0.0
var _room_start_qi_spent: float = 0.0


func get_room_effect_parent(source: Node = null) -> Node:
	var ancestor := source
	while ancestor != null:
		if ancestor is RoomController:
			return ancestor
		ancestor = ancestor.get_parent()

	if _run_active and _current_room != null and is_instance_valid(_current_room):
		return _current_room

	var scene_root := get_tree().current_scene
	if scene_root != null:
		return scene_root
	return null


func consume_pending_loadout(player: Player) -> void:
	if pending_weapon_path != "":
		var w := load(pending_weapon_path) as WeaponStats
		if w != null:
			player.weapon = w
	if pending_secondary_weapon_path != "":
		var w2 := load(pending_secondary_weapon_path) as WeaponStats
		if w2 != null:
			player.secondary_weapon = w2
	if pending_skill_1_path != "":
		var s1 := load(pending_skill_1_path) as SkillData
		if s1 != null:
			player.skill_1 = s1
	if pending_skill_2_path != "":
		var s2 := load(pending_skill_2_path) as SkillData
		if s2 != null:
			player.skill_2 = s2
	player.passive_skill = null
	if pending_passive_path != "":
		var passive := load(pending_passive_path) as SkillData
		if passive == null or not (passive.is_passive or passive.function == SkillData.Function.PASSIVE):
			push_warning("RunManager: pending passive skill is invalid: %s" % pending_passive_path)
		else:
			player.passive_skill = passive
	if not pending_weapon_rune.is_empty():
		var r := RuneData.from_dict(pending_weapon_rune)
		if r != null:
			player.weapon_rune = r
	if not pending_secondary_weapon_rune.is_empty():
		var r2 := RuneData.from_dict(pending_secondary_weapon_rune)
		if r2 != null:
			player.secondary_weapon_rune = r2
	pending_weapon_path = ""
	pending_secondary_weapon_path = ""
	pending_skill_1_path = ""
	pending_skill_2_path = ""
	pending_passive_path = ""
	pending_weapon_rune = {}
	pending_secondary_weapon_rune = {}


func start_run(room_container: Node, player: Player) -> void:
	_room_container = room_container
	_player = player
	if not _player.died.is_connected(_on_player_died):
		_player.died.connect(_on_player_died)

	var saved: Variant = SaveManager.load_in_progress_run()
	if saved is Dictionary:
		_resume_from_save(saved)
	else:
		var include_start_room := false
		if _continue_loop:
			_continue_loop = false
		else:
			UpgradeManager.reset()
			loop = 1
			include_start_room = _should_include_start_room()
		_sequence = _generate_sequence()
		if include_start_room:
			_sequence.insert(0, START_ROOM_SCENE_PATH)
		loadout_rolled = false
		_elapsed_sec = 0.0
		_current_index = -1
		_advance()

	_run_active = true
	set_process(true)


func _process(delta: float) -> void:
	if _run_active:
		_elapsed_sec += delta


func _generate_sequence() -> Array[String]:
	var sequence: Array[String] = []
	var last_path := ""
	for i in range(ROOMS_PER_RUN):
		var choices := ROOM_SCENE_PATHS.duplicate()
		if choices.size() > 1 and last_path != "":
			choices.erase(last_path)  ## No immediate repeats.
		var pick: String = choices[randi() % choices.size()]
		sequence.append(pick)
		sequence.append(SHOP_ROOM_SCENE_PATH)
		last_path = pick
	sequence.append(BOSS_ROOM_SCENE_PATH)
	sequence.append(BOSS_SHOP_ROOM_SCENE_PATH)
	return sequence


func _should_include_start_room() -> bool:
	return loop == 1 and not _continue_loop


func _count_combat_rooms_before(sequence: Array[String], sequence_index: int) -> int:
	var combat_rooms := 0
	var end_index := mini(maxi(sequence_index, 0), sequence.size())
	for index in range(end_index):
		if sequence[index] != SHOP_ROOM_SCENE_PATH \
				and sequence[index] != BOSS_SHOP_ROOM_SCENE_PATH \
				and sequence[index] != START_ROOM_SCENE_PATH:
			combat_rooms += 1
	return combat_rooms


## Rebuilds sequence/elapsed time/player state from a SaveManager
## snapshot, then re-enters whichever room the player was actually on —
## _advance() always increments _current_index first, so this deliberately
## sets it one behind the saved value to land back on the same room
## rather than skipping past it.
func _resume_from_save(saved: Dictionary) -> void:
	var loaded_sequence: Array = saved.get("sequence", [])
	_sequence = []
	for path in loaded_sequence:
		_sequence.append(str(path))
	_elapsed_sec = saved.get("elapsed_sec", 0.0)
	var saved_map_structure: Variant = saved.get("map_structure", {})
	_map_structure_to_restore = saved_map_structure.duplicate(true) if saved_map_structure is Dictionary else {}
	var saved_shop_state: Variant = saved.get("shop_state", {})
	_shop_state_to_restore = saved_shop_state.duplicate(true) if saved_shop_state is Dictionary else {}
	loadout_rolled = bool(saved.get("loadout_rolled", false))
	# Restore upgrade state before the player state so the vitality bonus is
	# already included when the save snapshot applies the player's health.
	UpgradeManager.apply_save_state(saved.get("upgrade_state", {}))
	_player.apply_save_state(saved.get("player", {}))
	loop = int(saved.get("loop", 1))
	_current_index = int(saved.get("current_index", -1)) - 1
	_advance()
	print("Resumed run at room %d/%d (loop %d)" % [_current_index + 1, _sequence.size(), loop])


func advance_room() -> void:
	# Deferred: this is called from RoomExit's player_entered signal,
	# which fires while the physics server is still mid "flush queries"
	# (body_entered is a physics-engine callback). Everything _advance()
	# does downstream — freeing the old room, instantiating the new one,
	# and spawning enemies that add_child() new Area2Ds and toggle their
	# monitoring flag — is disallowed synchronously in that context.
	# Deferring runs the actual swap once the current physics step ends.
	call_deferred("_advance")


func regenerate_current_room() -> bool:
	if not OS.is_debug_build() or not _current_room is ProceduralRoomController or _current_index < 0:
		return false
	call_deferred("_regenerate_current_room")
	return true


func _regenerate_current_room() -> void:
	if not _current_room is ProceduralRoomController:
		return
	var old_room: Node = _current_room
	var old_parent := old_room.get_parent()
	_current_room = null
	_map_structure_to_restore.clear()
	if old_parent != null:
		old_parent.remove_child(old_room)
	old_room.queue_free()
	_current_index -= 1
	_advance()


func teleport_player_to_playtest_target(target: Variant) -> bool:
	if not OS.is_debug_build() or _player == null or not _current_room is ProceduralRoomController:
		return false
	var destination: Variant = _current_room.get_playtest_teleport_position(target)
	if not destination is Vector2:
		return false
	_player.global_position = destination
	_player.velocity = Vector2.ZERO
	return true


func _snapshot_room_start() -> void:
	_room_start_time = _elapsed_sec
	_room_start_hp = _player.current_health if _player != null else 0.0
	_room_start_qi_earned = UpgradeManager.qi_earned_total
	_room_start_qi_spent = UpgradeManager.qi_spent_total


func _log_room_completed(room_num: int) -> void:
	if not OS.is_debug_build():
		return
	var completed_index := room_num - 1
	if completed_index >= 0 and completed_index < _sequence.size():
		if _sequence[completed_index] == START_ROOM_SCENE_PATH:
			return
	var displayed_room_num := room_num
	if _sequence.has(START_ROOM_SCENE_PATH) and completed_index > _sequence.find(START_ROOM_SCENE_PATH):
		displayed_room_num -= 1
	var time_delta := _elapsed_sec - _room_start_time
	var current_hp := int(_player.current_health) if _player != null else 0
	var start_hp := int(_room_start_hp)
	var qi_earned_delta := int(UpgradeManager.qi_earned_total - _room_start_qi_earned)
	var qi_spent_delta := int(UpgradeManager.qi_spent_total - _room_start_qi_spent)
	print("[RUNLOG] loop=%d room=%d time=%.1f hp=%d->%d qi_earned=%d qi_spent=%d" % [
		loop, displayed_room_num, time_delta, start_hp, current_hp, qi_earned_delta, qi_spent_delta
	])


func _advance() -> void:
	if _current_index >= 0:
		_log_room_completed(_current_index + 1)

	_current_index += 1
	if _current_room != null:
		_current_room.queue_free()
		_current_room = null

	if _current_index >= _sequence.size():
		print("Run complete!")  ## No hub/meta-progression yet (out of scope, Section 7.1) — a finished run just stops here.
		_finish_run("win", _count_combat_rooms_before(_sequence, _sequence.size()))
		return

	var room_scene: PackedScene = load(_sequence[_current_index])
	_current_room = room_scene.instantiate()
	if _current_room is ProceduralRoomController and not _map_structure_to_restore.is_empty():
		_current_room.saved_map_structure = _map_structure_to_restore.duplicate(true)
	_map_structure_to_restore.clear()
	_room_container.add_child(_current_room)
	if Hud != null and not _shop_state_to_restore.is_empty():
		Hud.apply_shop_stock_save_state(_shop_state_to_restore)
	_shop_state_to_restore.clear()

	var controller := _current_room as RoomController
	if controller == null:
		push_error("Room %s has no RoomController on its root" % _sequence[_current_index])
		return

	controller.cleared.connect(_on_room_cleared.bind(controller), CONNECT_ONE_SHOT)
	for node in _current_room.find_children("*", "RoomExit", true, false):
		var room_exit := node as RoomExit
		if room_exit != null:
			room_exit.player_entered.connect(_on_room_exit_requested.bind(room_exit), CONNECT_ONE_SHOT)

	_player.global_position = controller.get_player_spawn_position()
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()
	_autosave()
	_snapshot_room_start()


func _on_room_exit_requested(room_exit: RoomExit) -> void:
	if room_exit == null:
		return
	match room_exit.exit_kind:
		RoomExit.ExitKind.STOP:
			_finish_run("win", _count_combat_rooms_before(_sequence, _sequence.size()))
		RoomExit.ExitKind.DEEPER:
			start_next_loop()
		_:
			advance_room()


func _on_room_cleared(_controller: RoomController) -> void:
	print("Room cleared — exit unlocked")


func _on_player_died() -> void:
	if not _run_active:
		return
	if _is_start_room_current():
		_respawn_player_in_start_room()
		return
	var rooms_cleared := _count_combat_rooms_before(_sequence, _current_index)
	var total_combat_rooms := _count_combat_rooms_before(_sequence, _sequence.size())
	print("Run failed — you died. (%d/%d rooms reached, %.1fs)" % [rooms_cleared, total_combat_rooms, _elapsed_sec])
	_finish_run("loss", rooms_cleared)


func _is_start_room_current() -> bool:
	return _current_index >= 0 \
		and _current_index < _sequence.size() \
		and _sequence[_current_index] == START_ROOM_SCENE_PATH


func _respawn_player_in_start_room() -> void:
	if _player == null or not is_instance_valid(_player) or _current_room == null:
		return
	var controller := _current_room as RoomController
	if controller == null:
		push_error("RunManager: Start Room does not have a RoomController")
		return
	_player.global_position = controller.get_player_spawn_position()
	_player.velocity = Vector2.ZERO
	_player.current_health = _player.max_health
	_player._is_dead = false
	_player.state = Player.State.IDLE
	_player.hurtbox.invulnerable = false
	_player.visuals.modulate = Color.WHITE
	var camera := _player.get_node_or_null("Camera2D") as Camera2D
	if camera != null:
		camera.reset_smoothing()


var last_run_outcome: String = ""
var last_run_rooms_cleared: int = 0
var last_run_duration_sec: float = 0.0

## Set to true in tests to prevent change_scene_to_file from being called.
var skip_scene_transitions: bool = false

## Shared by both a completed run (win) and a player death (loss) — logs
## the result, clears the resumable save (a finished run has nothing
## left to resume INTO), and stops the elapsed-time clock.
func _finish_run(outcome: String, rooms_cleared: int) -> void:
	if outcome == "loss" and _current_index >= 0:
		_log_room_completed(_current_index + 1)
	_run_active = false
	set_process(false)
	SaveManager.record_run_result(outcome, rooms_cleared, _elapsed_sec)
	SaveManager.clear_in_progress_run()
	loadout_rolled = false
	if outcome != "win":
		UpgradeManager.reset()
		loop = 1
		_continue_loop = false
	
	last_run_outcome = outcome
	last_run_rooms_cleared = rooms_cleared
	last_run_duration_sec = _elapsed_sec
	
	if outcome == "win" and _player != null:
		pending_weapon_path = _player.weapon.resource_path if _player.weapon != null else ""
		pending_secondary_weapon_path = _player.secondary_weapon.resource_path if _player.secondary_weapon != null else ""
		pending_skill_1_path = _player.skill_1.resource_path if _player.skill_1 != null else ""
		pending_skill_2_path = _player.skill_2.resource_path if _player.skill_2 != null else ""
		pending_passive_path = _player.passive_skill.resource_path if _player.passive_skill != null else ""
		pending_weapon_rune = _player.weapon_rune.to_dict() if _player.weapon_rune != null else {}
		pending_secondary_weapon_rune = _player.secondary_weapon_rune.to_dict() if _player.secondary_weapon_rune != null else {}
	
	if not skip_scene_transitions:
		get_tree().change_scene_to_file("res://scenes/ui/run_summary.tscn")

func start_next_loop() -> void:
	if _run_active and _player != null:
		_capture_pending_loadout()
		_run_active = false
		set_process(false)
		SaveManager.clear_in_progress_run()
	_continue_loop = true
	loop += 1
	if skip_scene_transitions:
		return
	get_tree().change_scene_to_file("res://scenes/world/procedural_run.tscn")


func _capture_pending_loadout() -> void:
	if _player == null:
		return
	pending_weapon_path = _player.weapon.resource_path if _player.weapon != null else ""
	pending_secondary_weapon_path = _player.secondary_weapon.resource_path if _player.secondary_weapon != null else ""
	pending_skill_1_path = _player.skill_1.resource_path if _player.skill_1 != null else ""
	pending_skill_2_path = _player.skill_2.resource_path if _player.skill_2 != null else ""
	pending_passive_path = _player.passive_skill.resource_path if _player.passive_skill != null else ""
	pending_weapon_rune = _player.weapon_rune.to_dict() if _player.weapon_rune != null else {}
	pending_secondary_weapon_rune = _player.secondary_weapon_rune.to_dict() if _player.secondary_weapon_rune != null else {}


func save_mid_run() -> bool:
	if not _run_active:
		push_warning("RunManager: cannot save because no run is active")
		return false
	return _autosave()

func _autosave() -> bool:
	if _player == null or _current_room == null:
		push_warning("RunManager: cannot save without an active player and room")
		return false
	var map_structure: Dictionary = {}
	if _current_room is ProceduralRoomController and _current_room.map_gen != null:
		map_structure = _current_room.map_gen.to_dict()
	var shop_state: Dictionary = {}
	if Hud != null:
		shop_state = Hud.get_shop_stock_save_state()
	return SaveManager.save_in_progress_run(
		_sequence,
		_current_index,
		_player.to_save_state(),
		_elapsed_sec,
		map_structure,
		UpgradeManager.to_save_state(),
		loop,
		shop_state,
		loadout_rolled
	)
