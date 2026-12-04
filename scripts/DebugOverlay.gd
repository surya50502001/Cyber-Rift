# Node Path: Test_CityBlock/DebugOverlay
# Scene Tree: Test_CityBlock/DebugOverlay
class_name DebugOverlay
extends CanvasLayer

@export var player_path: NodePath = NodePath("../Player")

@onready var panel: PanelContainer = $PanelContainer
@onready var label: Label = $PanelContainer/MarginContainer/DebugLabel

var _player: PlayerController = null
var _status_banner: String = ""


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	panel.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		panel.visible = not panel.visible


func set_status_banner(text: String) -> void:
	_status_banner = text


func _process(_delta: float) -> void:
	if not panel.visible or _player == null:
		return

	var sm: MovementStateMachine = _player.sm
	var gear: GearComponent = _player.gear
	var cam: CameraRig = _player.camera_rig
	var vel: Vector3 = _player.velocity
	var horiz_speed: float = Vector3(vel.x, 0.0, vel.z).length()

	var boost_tier: String = gear.get_boost_tier_label(horiz_speed, sm.top_speed)
	var lines: PackedStringArray = [
		"CYBER RIFT — Phase 2.1 Debug (Click canvas to look | F3 HUD | F4 §11 Check)",
		"WASD Move | Space Jump | C/Ctrl Slide | Q/Shift Boost | E JumpGear | R Combat",
		"State: %s (prev: %s) | OnFloor: %s" % [sm.get_state_name(), sm.get_state_name(sm.previous_state), str(_player.is_on_floor())],
		"Gear: %s | TransformTimer: %.2fs | BehaviorActive: %s | Tier: %s" % [
			gear.get_gear_name(),
			gear.transform_timer,
			str(gear.behavior_active),
			boost_tier,
		],
		"Two-Phase Guard: %s (violations=%d)" % [
			"PASS" if gear.two_phase_violation_count == 0 else "FAIL",
			gear.two_phase_violation_count,
		],
		"Speed: %.2f m/s (Horiz: %.2f m/s)" % [vel.length(), horiz_speed],
		"Velocity: (%.2f, %.2f, %.2f)" % [vel.x, vel.y, vel.z],
		"Camera FOV: %.2f deg | Delta/s: %.2f m/s, %.1f deg/s (FOV/frame: %.2f)" % [
			cam.camera.fov,
			cam.last_pos_delta_per_sec,
			cam.last_rot_delta_per_sec,
			cam.last_fov_delta_per_frame,
		],
		"Timers -> Coyote: %.3fs | JumpBuf: %.3fs | SlideJumpBuf: %.3fs | GearQ: %.3fs" % [
			sm.coyote_timer,
			sm.jump_buffer_timer,
			sm.slide_jump_buffer_timer,
			gear.queue_timer,
		],
		"Snap Violations: %d | Rejected Transitions: %d" % [cam.snap_violation_count, sm.invalid_transition_count],
	]
	if not _status_banner.is_empty():
		lines.append(_status_banner)

	label.text = "\n".join(lines)

