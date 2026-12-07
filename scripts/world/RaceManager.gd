class_name RaceManager
extends Node
## Phase 2 Race & Maze Manager: countdown, sequential checkpoints, respawn, shortcuts, credits, and finish state.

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
@export var total_checkpoints: int = 4
@export var fall_respawn_y: float = -16.0

var state: RaceState = RaceState.COUNTDOWN
var elapsed_time: float = 0.0
var credits: int = 0
var current_checkpoint: int = 0
var last_respawn_pos: Vector3 = Vector3(0.0, 0.5, 4.0)

var _player: PlayerController = null
var _countdown_timer: float = 2.4
var _last_countdown_num: int = 4
var _discovered_shortcuts: Dictionary = {}


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	if _player != null:
		last_respawn_pos = _player.global_position
	_start_countdown()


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


func _start_countdown() -> void:
	state = RaceState.COUNTDOWN
	elapsed_time = 0.0
	current_checkpoint = 0
	_countdown_timer = 2.4
	_last_countdown_num = 4
	if _player != null and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(true)
	state_changed.emit(state)


func _begin_race() -> void:
	state = RaceState.RACING
	if _player != null and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(false)
	banner_requested.emit("RIFT OPEN — GO!", 1.1)
	state_changed.emit(state)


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
	if _player != null and _player.has_method("set_controls_locked"):
		_player.set_controls_locked(true)
	add_credits(100)
	state_changed.emit(state)
	race_finished.emit(elapsed_time, credits)
	banner_requested.emit("FINISH!  %.2fs  |  %d CREDITS\nPress ENTER / SPACE to Race Again" % [elapsed_time, credits], 999.0)


func _respawn_player() -> void:
	if _player == null:
		return
	_player.global_position = last_respawn_pos + Vector3(0.0, 0.8, 0.0)
	_player.velocity = Vector3.ZERO
	banner_requested.emit("RESPAWNED AT CHECKPOINT", 0.9)
