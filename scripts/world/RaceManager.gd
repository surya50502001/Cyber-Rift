class_name RaceManager
extends Node
## 3-Lap Multi-Racer Battle Race Director & Legacy Checkpoint Manager.
## Spawns 7 named AI Rivals on the NeonDistrictCircuit grid, tracks real-time 1/8..8/8 standings,
## counts laps (1/3..3/3) around TrackSpline, handles safe track respawns, and emits finish standings.

enum RaceState {
	COUNTDOWN,
	RACING,
	FINISHED,
}

signal state_changed(new_state: int)
signal banner_requested(text: String, duration: float)
signal checkpoint_reached(index: int, total: int)
signal credits_changed(total_credits: int)
signal race_finished(elapsed_time: float, total_credits: int)

@export var player_path: NodePath = NodePath("../Player")
@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var total_laps: int = 3
@export var total_checkpoints: int = 4
@export var fall_respawn_y: float = -16.0
@export var spawn_ai_rivals: bool = true

var state: RaceState = RaceState.COUNTDOWN
var elapsed_time: float = 0.0
var credits: int = 0
var current_checkpoint: int = 0
var player_lap: int = 1
var player_rank: int = 1
var total_racers: int = 1
var last_respawn_pos: Vector3 = Vector3(0.0, 0.5, 4.0)

# Sorted standings entries: { "node": Node3D, "name": String, "portrait": String, "is_player": bool, "lap": int, "score": float, "color": Color }
var standings: Array[Dictionary] = []
var rivals: Array[AIRivalController] = []

var _player: PlayerController = null
var _spline: TrackSpline = null
var _racer_progress: Dictionary = {}
var _countdown_timer: float = 2.4
var _last_countdown_num: int = 4
var _discovered_shortcuts: Dictionary = {}


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_spline = get_node_or_null(spline_path) as TrackSpline

	if _player != null:
		if _spline != null:
			var start_f: Dictionary = _spline.sample_track(2.0)
			_player.global_position = start_f["pos"] - start_f["right"] * 1.8 + Vector3(0.0, 0.3, 0.0)
		last_respawn_pos = _player.global_position
		_register_racer(_player, _player.racer_name, _player.portrait_path, true, _player.minimap_color)

	if _spline != null and spawn_ai_rivals:
		_spawn_rival_grid()

	total_racers = maxi(1, _racer_progress.size())
	_start_countdown()


func _spawn_rival_grid() -> void:
	var roster: Array = [
		{"name": "VoltX", "id": "rival_voltx", "port": "res://assets/ui/portraits/rival_volt.jpg", "col": Color(0.25, 0.86, 1.0), "shield": Color(0.15, 0.92, 1.0), "spd": 13.0, "lane": 0.4, "dist": 21.0},
		{"name": "NeoRun", "id": "rival_neorun", "port": "res://assets/ui/portraits/rival_volt.jpg", "col": Color(1.0, 0.84, 0.22), "shield": Color(0.15, 0.90, 1.0), "spd": 12.7, "lane": -3.2, "dist": 13.5},
		{"name": "Rival_07", "id": "rival_07", "port": "res://assets/ui/portraits/rival_pink.jpg", "col": Color(1.0, 0.28, 0.72), "shield": Color(1.0, 0.28, 0.68), "spd": 12.5, "lane": 3.2, "dist": 9.5},
		{"name": "Kira_9", "id": "rival_kira", "port": "res://assets/ui/portraits/rival_pink.jpg", "col": Color(0.95, 0.45, 0.85), "shield": Color(0.95, 0.35, 0.80), "spd": 12.2, "lane": 3.6, "dist": -7.5},
		{"name": "Astra", "id": "rival_astra", "port": "res://assets/ui/portraits/rival_volt.jpg", "col": Color(0.35, 1.0, 0.68), "shield": Color(0.20, 0.95, 0.65), "spd": 12.0, "lane": -3.6, "dist": -8.5},
		{"name": "Vex", "id": "rival_vex", "port": "res://assets/ui/portraits/hero_surya.jpg", "col": Color(0.68, 0.36, 1.0), "shield": Color(0.68, 0.30, 1.0), "spd": 11.8, "lane": -1.8, "dist": -12.5},
		{"name": "Zero", "id": "rival_zero", "port": "res://assets/ui/portraits/rival_volt.jpg", "col": Color(1.0, 0.56, 0.20), "shield": Color(1.0, 0.55, 0.18), "spd": 11.6, "lane": 2.2, "dist": -14.0},
	]

	var parent_scene: Node = get_parent()
	for info: Dictionary in roster:
		var rival := AIRivalController.new()
		rival.name = "Rival_" + str(info["name"])
		rival.racer_name = str(info["name"])
		rival.character_id = str(info["id"])
		rival.portrait_path = str(info["port"])
		rival.minimap_color = info["col"]
		rival.shield_color = info["shield"]
		rival.base_cruise_speed = float(info["spd"])
		rival.preferred_lane = float(info["lane"])
		rival.spline = _spline

		var start_d: float = fposmod(float(info["dist"]), _spline.loop_length)
		var f: Dictionary = _spline.sample_track(start_d)
		rival.position = f["pos"] + f["right"] * float(info["lane"]) + Vector3(0.0, 0.3, 0.0)
		parent_scene.call_deferred("add_child", rival)
		rivals.append(rival)
		_register_racer(rival, rival.racer_name, rival.portrait_path, false, rival.minimap_color)

	# Give NeoRun a starting cyan shield just like Reference Image 2!
	call_deferred("_grant_opening_rival_shield")


func _grant_opening_rival_shield() -> void:
	if rivals.size() >= 2 and rivals[1].combat != null:
		rivals[1].combat.force_grant_shield(5.5)


func _register_racer(node: Node3D, r_name: String, port: String, is_plr: bool, col: Color) -> void:
	_racer_progress[node] = {
		"node": node,
		"name": r_name,
		"portrait": port,
		"is_player": is_plr,
		"color": col,
		"lap": 1,
		"last_norm": 0.0,
		"unwrapped_laps": 0,
		"score": 0.0,
	}


func _process(dt: float) -> void:
	if state == RaceState.FINISHED and Input.is_action_just_pressed("ui_accept"):
		get_tree().reload_current_scene()
		return

	if _player != null and _player.global_position.y < fall_respawn_y:
		_respawn_player()

	match state:
		RaceState.COUNTDOWN:
			_countdown_timer -= dt
			var step: int = int(ceil(_countdown_timer))
			if step != _last_countdown_num and step >= 1:
				_last_countdown_num = step
				banner_requested.emit("READY  %d" % step, 0.85)
			if _countdown_timer <= 0.0:
				_begin_race()
		RaceState.RACING:
			elapsed_time += dt

	if _spline != null:
		_update_circuit_standings()


func _update_circuit_standings() -> void:
	standings.clear()
	var L: float = _spline.loop_length

	for node_key in _racer_progress.keys():
		var node := node_key as Node3D
		if node == null or not is_instance_valid(node) or not node.is_inside_tree():
			continue
		var entry: Dictionary = _racer_progress[node]
		var d: float = _spline.get_closest_offset(node.global_position)
		var norm: float = clampf(d / L, 0.0, 1.0)
		var prev_norm: float = float(entry["last_norm"])

		# Detect clean wrap across Finish Portal (0.85+ -> 0.0..0.18) or reverse wrap
		if prev_norm > 0.82 and norm < 0.18:
			entry["unwrapped_laps"] = int(entry["unwrapped_laps"]) + 1
		elif prev_norm < 0.18 and norm > 0.82:
			entry["unwrapped_laps"] = int(entry["unwrapped_laps"]) - 1

		entry["last_norm"] = norm
		var cur_lap: int = maxi(1, int(entry["unwrapped_laps"]) + 1)
		entry["lap"] = mini(cur_lap, total_laps)
		entry["score"] = float(int(entry["unwrapped_laps"])) + norm

		if bool(entry["is_player"]):
			if cur_lap > player_lap and cur_lap <= total_laps:
				player_lap = cur_lap
				last_respawn_pos = _spline.sample_track(2.0)["pos"]
				banner_requested.emit("LAP %d / %d!" % [player_lap, total_laps], 1.35)
			elif cur_lap > total_laps and state == RaceState.RACING:
				finish_race()

			# Keep safe respawn anchor updated smoothly behind player
			var safe_f: Dictionary = _spline.sample_track(d)
			if node.global_position.y > -2.0:
				last_respawn_pos = safe_f["pos"]

		standings.append(entry)

	standings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)

	total_racers = maxi(1, standings.size())
	for i in range(standings.size()):
		if bool(standings[i]["is_player"]):
			player_rank = i + 1
			break


func _start_countdown() -> void:
	state = RaceState.COUNTDOWN
	elapsed_time = 0.0
	current_checkpoint = 0
	player_lap = 1
	_countdown_timer = 2.2
	_last_countdown_num = 4
	_set_all_racers_locked(true)
	state_changed.emit(state)


func _begin_race() -> void:
	state = RaceState.RACING
	_set_all_racers_locked(false)
	banner_requested.emit("BATTLE RACE — GO!", 1.05)
	state_changed.emit(state)


func _set_all_racers_locked(locked: bool) -> void:
	if _player != null and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(locked)
	for r: AIRivalController in rivals:
		if is_instance_valid(r):
			r.set_controls_locked(locked)


func register_checkpoint(index: int, respawn_pos: Vector3) -> void:
	if state != RaceState.RACING:
		return
	if index > current_checkpoint:
		current_checkpoint = index
		last_respawn_pos = respawn_pos
		add_credits(25)
		checkpoint_reached.emit(current_checkpoint, total_checkpoints)
		banner_requested.emit("CHECKPOINT %d / %d" % [current_checkpoint, total_checkpoints], 1.15)


func register_shortcut(shortcut_id: String, bonus_credits: int) -> void:
	if state != RaceState.RACING or _discovered_shortcuts.has(shortcut_id):
		return
	_discovered_shortcuts[shortcut_id] = true
	add_credits(bonus_credits)
	banner_requested.emit("SHORTCUT DISCOVERED! +%d CREDITS" % bonus_credits, 1.5)


func add_credits(amount: int) -> void:
	credits += amount
	credits_changed.emit(credits)


func finish_race() -> void:
	if state != RaceState.RACING:
		return
	state = RaceState.FINISHED
	_set_all_racers_locked(true)
	add_credits(150 if player_rank == 1 else 80)
	state_changed.emit(state)
	race_finished.emit(elapsed_time, credits)
	banner_requested.emit("FINISH — P%d / %d!  %s  |  +%d CREDITS" % [
		player_rank, total_racers, format_race_clock(elapsed_time), credits
	], 999.0)


func _respawn_player() -> void:
	if _player == null:
		return
	_player.global_position = last_respawn_pos + Vector3(0.0, 1.0, 0.0)
	_player.velocity = Vector3.ZERO
	banner_requested.emit("TRACK RECOVERY", 0.85)


static func format_race_clock(t_sec: float) -> String:
	var total_ms: int = maxi(0, int(round(t_sec * 1000.0)))
	var mins: int = total_ms / 60000
	var secs: int = (total_ms / 1000) % 60
	var ms: int = total_ms % 1000
	return "%02d:%02d.%03d" % [mins, secs, ms]
