# Node Path: NeonDistrictCircuit/DebugOverlay (or Test_CityBlock/DebugOverlay)
# Scene Tree: NeonDistrictCircuit/DebugOverlay
class_name DebugOverlay
extends CanvasLayer
## Empirical WebGL & Desktop Telemetry Profiler + Quality Tier Scaler (F3 Toggle | F2 Quality Preset).
## Preserves set_status_banner() for Phase1Verification.gd compatibility.

@export var player_path: NodePath = NodePath("../Player")
@export var start_visible: bool = false

@onready var panel: PanelContainer = $PanelContainer
@onready var label: Label = $PanelContainer/MarginContainer/DebugLabel

var _player: PlayerController = null
var _status_banner: String = ""
var _mobile_balanced_preset: bool = false
var _frame_ms_samples: PackedFloat32Array = PackedFloat32Array()
var _sorted_samples: Array[float] = []
var _sample_cursor: int = 0
var _samples_filled: int = 0
var _startup_frames_seen: int = 0
const SAMPLE_WINDOW: int = 90
const STARTUP_SKIP_FRAMES: int = 20


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_frame_ms_samples.resize(SAMPLE_WINDOW)
	_frame_ms_samples.fill(0.0)
	panel.visible = start_visible

	# Auto-enable balanced mobile preset on touch web browsers for smooth mobile frame times
	if OS.has_feature("web_android") or OS.has_feature("web_ios"):
		_apply_quality_preset(true)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_debug"):
		panel.visible = not panel.visible
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F2:
		_apply_quality_preset(not _mobile_balanced_preset)


func _apply_quality_preset(mobile_balanced: bool) -> void:
	_mobile_balanced_preset = mobile_balanced
	var scene := get_tree().current_scene
	if scene == null:
		return
	var atmos := scene.get_node_or_null("HighwayAtmosphere")
	if atmos != null and atmos.has_method("set_quality_mobile_balanced"):
		atmos.call("set_quality_mobile_balanced", mobile_balanced)
	var vfx := get_tree().get_first_node_in_group("combat_vfx_manager")
	if vfx != null and vfx.has_method("set_quality_mobile_balanced"):
		vfx.call("set_quality_mobile_balanced", mobile_balanced)
	var sun := scene.get_node_or_null("SunLight") as DirectionalLight3D
	if sun != null:
		sun.shadow_enabled = not mobile_balanced


func set_status_banner(text: String) -> void:
	_status_banner = text


func _process(delta: float) -> void:
	if delta > 0.0:
		if _startup_frames_seen < STARTUP_SKIP_FRAMES:
			_startup_frames_seen += 1
		else:
			_frame_ms_samples[_sample_cursor] = delta * 1000.0
			_sample_cursor = (_sample_cursor + 1) % SAMPLE_WINDOW
			_samples_filled = mini(_samples_filled + 1, SAMPLE_WINDOW)

	if not panel.visible or _player == null:
		return

	var avg_ms: float = 0.0
	var p99_ms: float = 0.0
	if _samples_filled > 0:
		_sorted_samples.resize(_samples_filled)
		for i in range(_samples_filled):
			var s: float = _frame_ms_samples[i]
			avg_ms += s
			_sorted_samples[i] = s
		avg_ms /= float(_samples_filled)
		_sorted_samples.sort()
		var p99_idx: int = mini(_samples_filled - 1, int(floor(float(_samples_filled - 1) * 0.99)))
		p99_ms = _sorted_samples[p99_idx]
	else:
		avg_ms = maxf(delta * 1000.0, 0.1)
		p99_ms = avg_ms
	var avg_fps: float = 1000.0 / maxf(avg_ms, 0.1)
	var low_fps: float = 1000.0 / maxf(p99_ms, 0.1)

	var draw_calls: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	var primitives: int = int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))

	var sm: MovementStateMachine = _player.sm
	var gear: GearComponent = _player.gear
	var cam: CameraRig = _player.camera_rig
	var vel: Vector3 = _player.velocity
	var horiz_speed: float = Vector3(vel.x, 0.0, vel.z).length()
	var preset_lbl: String = "MOBILE_BALANCED" if _mobile_balanced_preset else "HIGH"

	var lines: PackedStringArray = [
		"CYBER RIFT — Empirical WebGL Telemetry (F3 Toggle | F2 Quality: %s)" % preset_lbl,
		"FPS Avg: %.1f | 1%% Low: %.1f | Frame: %.2f ms | DrawCalls: %d | Prims: %d" % [
			avg_fps, low_fps, avg_ms, draw_calls, primitives
		],
		"State: %s | OnFloor: %s | Speed: %.2f m/s | FOV: %.1f deg" % [
			sm.get_state_name(), str(_player.is_on_floor()), horiz_speed, cam.camera.fov
		],
		"Gear: %s (%s) | TwoPhaseViolations: %d | CamSnapViolations: %d" % [
			gear.get_gear_name(), gear.get_phase_label(), gear.two_phase_violation_count, cam.snap_violation_count
		],
	]
	if _player.char_loader != null:
		lines.append("Character Rig: %s" % ("Imported .glb" if _player.char_loader.is_using_glb else "Dev Proxy (awaiting assets/characters/*.glb)"))
	if not _status_banner.is_empty():
		lines.append(_status_banner)

	label.text = "\n".join(lines)
