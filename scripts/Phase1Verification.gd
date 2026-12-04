# Node Path: Test_CityBlock/Phase1Verification
# Scene Tree: Test_CityBlock/Phase1Verification
class_name Phase1Verification
extends Node

@export var player_path: NodePath = NodePath("../Player")
@export var debug_overlay_path: NodePath = NodePath("../DebugOverlay")

var _player: PlayerController = null
var _overlay: DebugOverlay = null
var _running: bool = false


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_overlay = get_node_or_null(debug_overlay_path) as DebugOverlay


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("run_phase1_test") and not _running:
		run_all_checks()


func run_all_checks() -> void:
	if _player == null or _running:
		return
	_running = true
	_run_sequence_async()


func _run_sequence_async() -> void:
	var sm: MovementStateMachine = _player.sm
	var gear: GearComponent = _player.gear
	var cam: CameraRig = _player.camera_rig

	_log_banner("Running §11 Phase 1 automated checks...")
	cam.snap_violation_count = 0

	# Check 1: State machine invalid transition rejection + <= 1 frame valid transition
	var saved_state: MovementStateMachine.State = sm.current_state
	sm.current_state = MovementStateMachine.State.IDLE
	var bad_res: Dictionary = sm.try_transition(MovementStateMachine.State.WALLRUN, Vector3.ZERO, true)
	var bad_air_slide: Dictionary = sm.try_transition(MovementStateMachine.State.SLIDE, Vector3.ZERO, false)
	sm.current_state = MovementStateMachine.State.AIR
	var bad_air_to_slide: Dictionary = sm.try_transition(MovementStateMachine.State.SLIDE, Vector3.ZERO, false)
	var good_res: Dictionary = sm.try_transition(MovementStateMachine.State.RUN, Vector3.ZERO, true)
	var sm_pass: bool = (not bad_res["changed"]) and (not bad_air_slide["changed"]) and (not bad_air_to_slide["changed"]) and good_res["changed"]
	sm.current_state = saved_state

	# Reset player to open flat runway for scripted run -> slide -> jump -> boost
	_player.global_position = Vector3(-16.0, 0.2, 26.0)
	_player.velocity = Vector3.ZERO
	gear.clear_gear()
	await get_tree().physics_frame

	var peak_horiz_speed: float = 0.0
	# Phase A: Run forward for 0.65s (reaches top_speed 12 m/s within <= 0.45s)
	var t: float = 0.0
	while t < 0.65:
		_player.set_scripted_input(Vector2(0.0, -1.0), false, false, false)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		peak_horiz_speed = maxf(peak_horiz_speed, _horiz_speed())

	# Phase B: Slide for 0.20s
	t = 0.0
	while t < 0.20:
		_player.set_scripted_input(Vector2(0.0, -1.0), false, true, false)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		peak_horiz_speed = maxf(peak_horiz_speed, _horiz_speed())

	# Phase C: Jump out of slide + trigger Boost mid-air.
	# Hold zero directional input during 0.35s transform to verify §11 #3 (exact velocity preservation).
	_player.set_scripted_input(Vector2(0.0, -1.0), true, false, true)
	await get_tree().physics_frame
	var pre_transform_horiz := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var transform_intact: bool = true

	t = 0.0
	while t < 0.80:
		var hold_dir := Vector2.ZERO if gear.is_transforming else Vector2(0.0, -1.0)
		_player.set_scripted_input(hold_dir, false, false, false)
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if gear.is_transforming:
			if gear.is_boost_behavior_active():
				transform_intact = false
			var cur_horiz := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
			if pre_transform_horiz.distance_to(cur_horiz) > 0.01:
				transform_intact = false
		peak_horiz_speed = maxf(peak_horiz_speed, _horiz_speed())

	var end_horiz_speed: float = _horiz_speed()
	_player.clear_scripted_input()

	var ratio: float = end_horiz_speed / maxf(peak_horiz_speed, 0.01)
	var momentum_pass: bool = ratio >= 0.80
	var no_snap_pass: bool = cam.snap_violation_count == 0
	var all_pass: bool = sm_pass and transform_intact and momentum_pass and no_snap_pass

	var summary := "§11 Check %s | SM:%s | 2Phase:%s | Momentum:%.1f%% (>=80%%:%s) | NoSnap:%s (violations=%d)" % [
		"PASS" if all_pass else "FAIL",
		"PASS" if sm_pass else "FAIL",
		"PASS" if transform_intact else "FAIL",
		ratio * 100.0,
		"PASS" if momentum_pass else "FAIL",
		"PASS" if no_snap_pass else "FAIL",
		cam.snap_violation_count,
	]
	print(summary)
	_log_banner(summary)
	_running = false


func _horiz_speed() -> float:
	return Vector3(_player.velocity.x, 0.0, _player.velocity.z).length()


func _log_banner(msg: String) -> void:
	if _overlay != null:
		_overlay.set_status_banner(msg)
