# Node Path: Player/CameraRig
# Scene Tree: NeonDistrictCircuit/Player/CameraRig
class_name CameraRig
extends Node3D

signal camera_settings_changed

@export_group("Camera Settings")
@export_range(0.2, 3.0, 0.05) var mouse_sensitivity: float = 1.0:
	set(value):
		mouse_sensitivity = clampf(value, 0.2, 3.0)
		camera_settings_changed.emit()
@export_range(0.2, 3.0, 0.05) var touch_sensitivity: float = 1.0:
	set(value):
		touch_sensitivity = clampf(value, 0.2, 3.0)
		camera_settings_changed.emit()
@export_range(0.3, 2.0, 0.05) var follow_smoothing: float = 1.0:
	set(value):
		follow_smoothing = clampf(value, 0.3, 2.0)
		camera_settings_changed.emit()
@export_range(0.0, 1.2, 0.05) var shake_intensity: float = 0.75:
	set(value):
		shake_intensity = clampf(value, 0.0, 1.2)
		if shake_intensity <= 0.001:
			_clear_shake()
		camera_settings_changed.emit()

@export_group("Camera Feel")
@export var run_offset: Vector3 = Vector3(0.0, 2.15, 5.2)
@export var run_pos_damping: float = 0.16
@export var run_rot_damping: float = 0.14
@export var manual_rot_damping: float = 0.035
@export var run_fov: float = 70.0
@export var sprint_max_fov: float = 82.0
@export var speed_for_max_fov: float = 20.0
@export var look_ahead_scale: float = 0.22
@export var chase_turn_assist: float = 1.85
@export var track_align_smooth_time: float = 0.26
@export var manual_look_override_sec: float = 1.60
@export var chase_resume_blend_sec: float = 0.80

@export var boost_offset: Vector3 = Vector3(0.0, 2.0, 5.55)
@export var boost_pos_damping: float = 0.22
@export var boost_fov: float = 86.0
@export var boost_fov_time: float = 0.32

@export var air_pos_damping: float = 0.24
@export var air_y_damping: float = 0.26
@export var air_y_deadzone: float = 0.22
@export var air_fov: float = 71.5

@export var slide_offset: Vector3 = Vector3(0.0, 1.65, 5.0)
@export var slide_pos_damping: float = 0.18
@export var slide_fov: float = 73.5

@export var wallrun_offset: Vector3 = Vector3(0.0, 2.10, 5.3)
@export var wallrun_pos_damping: float = 0.18

@export var xz_follow_damping: float = 0.075
@export var ground_y_damping: float = 0.14
@export var max_xz_lag: float = 1.15
@export var max_y_lag: float = 1.75
@export var teleport_snap_distance: float = 8.0

@export var bank_accel_scale: float = 0.16
@export var max_bank_deg: float = 3.5
@export var bank_rot_damping: float = 0.26
@export var bank_accel_deadzone: float = 2.0

@export var max_angular_velocity_deg: float = 180.0
@export var max_pos_speed: float = 12.0
@export var max_fov_delta_per_frame: float = 20.0
@export var default_fov_smooth_time: float = 0.26
@export var look_deadzone: float = 0.08

@export_group("Impact Shake")
@export var max_shake_offset: float = 0.10
@export var trauma_threshold: float = 0.13
@export var trauma_decay_rate: float = 5.2
@export var shake_frequency: float = 28.0

@export_group("Look Controls")
@export var mouse_sensitivity_deg_per_px: float = 0.15
@export var stick_sensitivity_deg_per_sec: float = 140.0
@export var pitch_min_deg: float = -45.0
@export var pitch_max_deg: float = 55.0
@export var assert_on_snap_in_debug: bool = true

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var spring_arm: SpringArm3D = $YawPivot/PitchPivot/SpringArm3D
@onready var camera: Camera3D = $YawPivot/PitchPivot/SpringArm3D/Camera3D

var _target_node: Node3D = null
var _target_yaw_rad: float = 0.0
var _target_pitch_rad: float = deg_to_rad(-11.0)
var _current_yaw_rad: float = 0.0
var _current_pitch_rad: float = deg_to_rad(-11.0)
var _current_bank_rad: float = 0.0
var _yaw_vel: float = 0.0
var _pitch_vel: float = 0.0
var _bank_vel: float = 0.0
var _filtered_lateral_accel: float = 0.0

var _current_offset: Vector3 = Vector3(0.0, 2.15, 5.2)
var _offset_vel: Vector3 = Vector3.ZERO
var _current_look_ahead: Vector3 = Vector3.ZERO
var _look_ahead_vel: Vector3 = Vector3.ZERO
var _follow_xz: Vector2 = Vector2.ZERO
var _follow_xz_vel: Vector2 = Vector2.ZERO
var _follow_y: float = 0.0
var _follow_y_vel: float = 0.0

var _current_fov: float = 70.0
var _fov_vel: float = 0.0

var _trauma: float = 0.0
var _shake_time: float = 0.0
var _shake_bias: Vector2 = Vector2.ZERO
var _manual_look_cooldown: float = 0.0
var _chase_blend_timer: float = 1.0
var _track_forward_hint: Vector3 = Vector3.ZERO
var _has_track_forward_hint: bool = false
var _track_yaw_vel: float = 0.0

# Telemetry exposed for DebugOverlay (F3) and Phase 1 verification
var last_pos_delta_per_sec: float = 0.0
var last_rot_delta_per_sec: float = 0.0
var last_fov_delta_per_frame: float = 0.0
var snap_violation_count: int = 0


func _ready() -> void:
	top_level = true
	_target_node = get_parent() as Node3D
	_current_offset = run_offset
	_current_fov = run_fov
	camera.fov = _current_fov
	_clear_shake()
	if _target_node != null:
		var pos: Vector3 = _target_node.global_position
		global_position = pos
		_follow_xz = Vector2(pos.x, pos.z)
		_follow_y = pos.y
		if _target_node is CollisionObject3D:
			spring_arm.add_excluded_object((_target_node as CollisionObject3D).get_rid())
	_apply_rig_transforms()


func add_look_delta_mouse(relative_px: Vector2) -> void:
	if relative_px.length() < look_deadzone:
		return
	var is_touch_env: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")
	var sens_mult: float = touch_sensitivity if is_touch_env else mouse_sensitivity
	_apply_manual_look_px(relative_px, sens_mult)


func add_look_delta_touch(relative_px: Vector2) -> void:
	if relative_px.length() < look_deadzone:
		return
	_apply_manual_look_px(relative_px, touch_sensitivity)


func _apply_manual_look_px(relative_px: Vector2, sens_mult: float) -> void:
	_manual_look_cooldown = manual_look_override_sec
	_chase_blend_timer = 0.0
	_track_yaw_vel = 0.0
	var deg_scale: float = mouse_sensitivity_deg_per_px * sens_mult
	_target_yaw_rad -= deg_to_rad(relative_px.x * deg_scale)
	_target_pitch_rad -= deg_to_rad(relative_px.y * deg_scale)
	_target_pitch_rad = clampf(_target_pitch_rad, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func add_look_delta_stick(stick_input: Vector2, dt: float) -> void:
	if stick_input.length() < look_deadzone:
		return
	_manual_look_cooldown = manual_look_override_sec
	_chase_blend_timer = 0.0
	_track_yaw_vel = 0.0
	var rate_rad: float = deg_to_rad(stick_sensitivity_deg_per_sec) * mouse_sensitivity * dt
	_target_yaw_rad -= stick_input.x * rate_rad
	_target_pitch_rad -= stick_input.y * rate_rad
	_target_pitch_rad = clampf(_target_pitch_rad, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func set_track_forward_hint(world_fwd: Vector3) -> void:
	var flat := Vector3(world_fwd.x, 0.0, world_fwd.z)
	if flat.length_squared() > 0.0001:
		_track_forward_hint = flat.normalized()
		_has_track_forward_hint = true
	else:
		_track_forward_hint = Vector3.ZERO
		_has_track_forward_hint = false
		_track_yaw_vel = 0.0


func add_trauma(amount: float, world_impulse_dir: Vector3 = Vector3.ZERO) -> void:
	# Only meaningful impact events trigger subtle, fast-decaying camera impulse.
	if shake_intensity <= 0.001 or amount < trauma_threshold:
		return
	var scaled: float = clampf(amount, 0.0, 1.0)
	_trauma = clampf(maxf(_trauma, scaled), 0.0, 1.0)
	_shake_time = 0.0
	if world_impulse_dir.length_squared() > 0.001:
		var local_dir: Vector3 = get_yaw_basis().inverse() * world_impulse_dir.normalized()
		_shake_bias = Vector2(local_dir.x, local_dir.y).limit_length(1.0)
	else:
		_shake_bias = Vector2(0.0, -0.5)


func _clear_shake() -> void:
	_trauma = 0.0
	_shake_time = 0.0
	_shake_bias = Vector2.ZERO
	if camera != null:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, _current_yaw_rad)


func get_camera_settings() -> Dictionary:
	return {
		"mouse_sensitivity": mouse_sensitivity,
		"touch_sensitivity": touch_sensitivity,
		"follow_smoothing": follow_smoothing,
		"shake_intensity": shake_intensity,
	}


func apply_camera_settings(settings: Dictionary) -> void:
	if settings.has("mouse_sensitivity"):
		mouse_sensitivity = float(settings["mouse_sensitivity"])
	if settings.has("touch_sensitivity"):
		touch_sensitivity = float(settings["touch_sensitivity"])
	if settings.has("follow_smoothing"):
		follow_smoothing = float(settings["follow_smoothing"])
	if settings.has("shake_intensity"):
		shake_intensity = float(settings["shake_intensity"])


func apply_camera_preset(preset_name: String) -> void:
	match preset_name.to_lower():
		"competitive", "snappy":
			mouse_sensitivity = 1.25
			touch_sensitivity = 1.20
			follow_smoothing = 0.65
			shake_intensity = 0.35
		"cinematic", "smooth":
			mouse_sensitivity = 0.85
			touch_sensitivity = 0.90
			follow_smoothing = 1.45
			shake_intensity = 0.60
		"comfort", "no_shake":
			mouse_sensitivity = 0.90
			touch_sensitivity = 0.95
			follow_smoothing = 1.30
			shake_intensity = 0.0
		_:
			# balanced default
			mouse_sensitivity = 1.0
			touch_sensitivity = 1.0
			follow_smoothing = 1.0
			shake_intensity = 0.75


func update_camera(dt: float, move_state: int, velocity: Vector3, lateral_accel: float, boost_active: bool) -> void:
	if _target_node == null or dt <= 0.0:
		return

	var prev_offset := _current_offset
	var prev_yaw := _current_yaw_rad
	var prev_pitch := _current_pitch_rad
	var prev_bank := _current_bank_rad
	var prev_fov := _current_fov
	var smooth_scale: float = clampf(follow_smoothing, 0.3, 2.0)

	# 1. Select stable state targets + continuous smooth speed-based FOV.
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var horiz_speed: float = horiz_vel.length()
	var speed_t: float = clampf(horiz_speed / maxf(speed_for_max_fov, 1.0), 0.0, 1.0)
	var speed_curve: float = speed_t * speed_t * (3.0 - 2.0 * speed_t) # smoothstep

	var target_offset: Vector3 = run_offset
	var pos_smooth: float = run_pos_damping * smooth_scale
	var y_smooth: float = ground_y_damping * smooth_scale
	var target_fov: float = lerpf(run_fov, sprint_max_fov, speed_curve)
	var fov_smooth: float = default_fov_smooth_time * smooth_scale

	if move_state == MovementStateMachine.State.SLIDE:
		target_offset = slide_offset
		pos_smooth = slide_pos_damping * smooth_scale
		target_fov = maxf(target_fov, slide_fov)
	elif move_state == MovementStateMachine.State.AIR:
		pos_smooth = air_pos_damping * smooth_scale
		y_smooth = air_y_damping * smooth_scale
		target_fov = maxf(target_fov, air_fov)
	elif move_state == MovementStateMachine.State.WALLRUN:
		target_offset = wallrun_offset
		pos_smooth = wallrun_pos_damping * smooth_scale
		y_smooth = ground_y_damping * 1.15 * smooth_scale

	if boost_active:
		target_offset = boost_offset
		pos_smooth = boost_pos_damping * smooth_scale
		target_fov = maxf(target_fov, boost_fov)
		fov_smooth = boost_fov_time * smooth_scale

	# 2. Smooth track-aligned / velocity-aligned turning around circuit curves, yielding immediately to manual look.
	var manual_active: bool = _manual_look_cooldown > 0.0
	if manual_active:
		_manual_look_cooldown = maxf(0.0, _manual_look_cooldown - dt)
		_chase_blend_timer = 0.0
		_track_yaw_vel = 0.0
	else:
		_chase_blend_timer = minf(1.0, _chase_blend_timer + dt / maxf(chase_resume_blend_sec, 0.05))
		if chase_turn_assist > 0.0:
			var resume_blend: float = _chase_blend_timer * _chase_blend_timer * (3.0 - 2.0 * _chase_blend_timer)
			if _has_track_forward_hint:
				var hint_yaw: float = atan2(-_track_forward_hint.x, -_track_forward_hint.z)
				var assist_scale: float = maxf(chase_turn_assist / 1.85, 0.25)
				var align_time: float = (track_align_smooth_time * smooth_scale) / maxf(resume_blend * assist_scale, 0.12)
				var max_track_turn_rad: float = deg_to_rad(max_angular_velocity_deg * 0.75)
				var align_res := smooth_damp_angle_rad(_target_yaw_rad, hint_yaw, _track_yaw_vel, align_time, max_track_turn_rad, dt)
				_target_yaw_rad = align_res.x
				_track_yaw_vel = align_res.y
			elif horiz_speed > 2.5:
				var vel_yaw: float = atan2(-velocity.x, -velocity.z)
				var yaw_diff: float = angle_difference(_target_yaw_rad, vel_yaw)
				var speed_weight: float = clampf((horiz_speed - 2.5) / 8.0, 0.0, 1.0)
				var assist_rate: float = chase_turn_assist * resume_blend * speed_weight
				_target_yaw_rad += yaw_diff * (1.0 - exp(-assist_rate * dt))

	# 3. Clean, fast-decaying impact-only trauma (strictly zero when idle).
	if _trauma > 0.001 and shake_intensity > 0.001:
		_shake_time += dt * shake_frequency
		_trauma = maxf(0.0, _trauma - dt * trauma_decay_rate)
		if _trauma <= 0.001:
			_clear_shake()
	else:
		_clear_shake()

	# 4. Critically-damped world follow (XZ + jump-stabilized Y + subtle look-ahead).
	var target_pos: Vector3 = _target_node.global_position
	var current_follow_3d := Vector3(_follow_xz.x, _follow_y, _follow_xz.y)
	if current_follow_3d.distance_to(target_pos) > teleport_snap_distance:
		_follow_xz = Vector2(target_pos.x, target_pos.z)
		_follow_xz_vel = Vector2.ZERO
		_follow_y = target_pos.y
		_follow_y_vel = 0.0
		_current_look_ahead = Vector3.ZERO
		_look_ahead_vel = Vector3.ZERO
	else:
		var xz_smooth: float = xz_follow_damping * smooth_scale
		var rx := smooth_damp_float(_follow_xz.x, target_pos.x, _follow_xz_vel.x, xz_smooth, INF, dt)
		var rz := smooth_damp_float(_follow_xz.y, target_pos.z, _follow_xz_vel.y, xz_smooth, INF, dt)
		_follow_xz = Vector2(rx.x, rz.x)
		_follow_xz_vel = Vector2(rx.y, rz.y)

		var target_xz := Vector2(target_pos.x, target_pos.z)
		var xz_err: Vector2 = _follow_xz - target_xz
		if xz_err.length() > max_xz_lag:
			_follow_xz = target_xz + xz_err.normalized() * max_xz_lag

		# Soft vertical deadzone in AIR to eliminate vertical jitter on short hops/landings
		var desired_y: float = target_pos.y
		if move_state == MovementStateMachine.State.AIR:
			var dy: float = target_pos.y - _follow_y
			if absf(dy) < air_y_deadzone:
				desired_y = _follow_y
			else:
				desired_y = target_pos.y - signf(dy) * air_y_deadzone

		var y_res := smooth_damp_float(_follow_y, desired_y, _follow_y_vel, y_smooth, INF, dt)
		_follow_y = clampf(y_res.x, target_pos.y - max_y_lag, target_pos.y + max_y_lag)
		_follow_y_vel = y_res.y

		var vel_dir := horiz_vel.normalized() if horiz_speed > 0.25 else Vector3.ZERO
		var target_look_ahead := vel_dir * look_ahead_scale * clampf(horiz_speed / 14.0, 0.0, 1.2)
		var la_res := _smooth_damp_vec3(_current_look_ahead, target_look_ahead, _look_ahead_vel, pos_smooth * 1.25, max_pos_speed, dt)
		_current_look_ahead = la_res[0]
		_look_ahead_vel = la_res[1]

	var off_res := _smooth_damp_vec3(_current_offset, target_offset, _offset_vel, pos_smooth, max_pos_speed, dt)
	var next_offset: Vector3 = off_res[0]
	var max_step: float = max_pos_speed * dt
	var off_delta: Vector3 = next_offset - prev_offset
	if off_delta.length() > max_step:
		next_offset = prev_offset + off_delta.normalized() * max_step
	_current_offset = next_offset
	_offset_vel = off_res[1]

	global_position = Vector3(_follow_xz.x, _follow_y, _follow_xz.y) + _current_look_ahead

	# 5. Smooth rotation (crisp manual look, smooth chase follow, subtle filtered banking).
	var max_ang_rad: float = deg_to_rad(max_angular_velocity_deg)
	var active_rot_damping: float = lerpf(manual_rot_damping, run_rot_damping * smooth_scale, _chase_blend_timer)
	var yaw_res := smooth_damp_angle_rad(_current_yaw_rad, _target_yaw_rad, _yaw_vel, active_rot_damping, max_ang_rad, dt)
	_current_yaw_rad = _clamp_angle_step(prev_yaw, yaw_res.x, max_ang_rad * dt)
	_yaw_vel = yaw_res.y

	var pitch_res := smooth_damp_angle_rad(_current_pitch_rad, _target_pitch_rad, _pitch_vel, active_rot_damping, max_ang_rad, dt)
	_current_pitch_rad = _clamp_angle_step(prev_pitch, pitch_res.x, max_ang_rad * dt)
	_pitch_vel = pitch_res.y

	# Low-pass filter lateral_accel to prevent sudden tilt spikes on bumps/key taps
	var clamped_lat: float = clampf(lateral_accel, -22.0, 22.0)
	_filtered_lateral_accel = lerpf(_filtered_lateral_accel, clamped_lat, 1.0 - exp(-6.0 * dt))
	var eff_lat: float = 0.0
	if absf(_filtered_lateral_accel) > bank_accel_deadzone:
		eff_lat = _filtered_lateral_accel - signf(_filtered_lateral_accel) * bank_accel_deadzone
	var target_bank_deg: float = clampf(-eff_lat * bank_accel_scale, -max_bank_deg, max_bank_deg)
	var bank_res := smooth_damp_angle_rad(_current_bank_rad, deg_to_rad(target_bank_deg), _bank_vel, bank_rot_damping * smooth_scale, max_ang_rad, dt)
	_current_bank_rad = _clamp_angle_step(prev_bank, bank_res.x, max_ang_rad * dt)
	_bank_vel = bank_res.y

	# 6. Smooth FOV independently with motion-sickness clamp (<= 20 deg/frame).
	var fov_res := smooth_damp_float(_current_fov, target_fov, _fov_vel, fov_smooth, INF, dt)
	var fov_step: float = clampf(fov_res.x - prev_fov, -max_fov_delta_per_frame, max_fov_delta_per_frame)
	_current_fov = prev_fov + fov_step
	_fov_vel = fov_res.y

	_apply_rig_transforms()
	_record_and_verify_rates(dt, prev_offset, prev_yaw, prev_pitch, prev_bank, prev_fov)


func _apply_rig_transforms() -> void:
	yaw_pivot.rotation.y = _current_yaw_rad
	pitch_pivot.rotation.x = _current_pitch_rad
	spring_arm.position = Vector3(_current_offset.x, _current_offset.y, 0.0)
	spring_arm.spring_length = _current_offset.z
	camera.rotation.z = _current_bank_rad
	camera.fov = _current_fov
	if _trauma > 0.001 and shake_intensity > 0.001:
		var env: float = _trauma * _trauma
		var mag: float = minf(max_shake_offset * shake_intensity, 0.12) * env
		camera.h_offset = (sin(_shake_time) * 0.65 + _shake_bias.x * 0.35) * mag
		camera.v_offset = (cos(_shake_time * 1.25) * 0.65 + _shake_bias.y * 0.35) * mag
	else:
		camera.h_offset = 0.0
		camera.v_offset = 0.0


func _record_and_verify_rates(dt: float, prev_offset: Vector3, prev_yaw: float, prev_pitch: float, prev_bank: float, prev_fov: float) -> void:
	last_pos_delta_per_sec = (_current_offset - prev_offset).length() / dt
	var max_angle_delta: float = maxf(
		absf(angle_difference(prev_yaw, _current_yaw_rad)),
		maxf(absf(angle_difference(prev_pitch, _current_pitch_rad)), absf(angle_difference(prev_bank, _current_bank_rad)))
	)
	last_rot_delta_per_sec = rad_to_deg(max_angle_delta) / dt
	last_fov_delta_per_frame = absf(_current_fov - prev_fov)

	var eps: float = 0.05
	var pos_violated := last_pos_delta_per_sec > max_pos_speed + eps
	var rot_violated := last_rot_delta_per_sec > max_angular_velocity_deg + eps
	var fov_violated := last_fov_delta_per_frame > max_fov_delta_per_frame + eps
	if pos_violated or rot_violated or fov_violated:
		snap_violation_count += 1
		var msg := "Camera snap violation! pos=%.2f rot=%.2f fov=%.2f" % [
			last_pos_delta_per_sec, last_rot_delta_per_sec, last_fov_delta_per_frame
		]
		push_error(msg)
		if assert_on_snap_in_debug and OS.is_debug_build():
			assert(false, msg)


func _clamp_angle_step(prev_rad: float, next_rad: float, max_step_rad: float) -> float:
	var diff: float = angle_difference(prev_rad, next_rad)
	return prev_rad + clampf(diff, -max_step_rad, max_step_rad)


static func smooth_damp_float(current: float, target: float, current_velocity: float, smooth_time: float, max_speed: float, delta: float) -> Vector2:
	smooth_time = maxf(0.0001, smooth_time)
	var omega: float = 2.0 / smooth_time
	var x: float = omega * delta
	var exp_factor: float = 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var change: float = current - target
	var original_to: float = target
	var max_change: float = max_speed * smooth_time
	change = clampf(change, -max_change, max_change)
	target = current - change
	var temp: float = (current_velocity + omega * change) * delta
	var new_velocity: float = (current_velocity - omega * temp) * exp_factor
	var output: float = target + (change + temp) * exp_factor
	if (original_to - current > 0.0) == (output > original_to):
		output = original_to
		new_velocity = (output - original_to) / maxf(delta, 0.0001)
	return Vector2(output, new_velocity)


static func smooth_damp_angle_rad(current: float, target: float, current_velocity: float, smooth_time: float, max_speed: float, delta: float) -> Vector2:
	var diff: float = angle_difference(current, target)
	return smooth_damp_float(current, current + diff, current_velocity, smooth_time, max_speed, delta)


static func _smooth_damp_vec3(current: Vector3, target: Vector3, current_velocity: Vector3, smooth_time: float, max_speed: float, delta: float) -> Array:
	var rx := smooth_damp_float(current.x, target.x, current_velocity.x, smooth_time, max_speed, delta)
	var ry := smooth_damp_float(current.y, target.y, current_velocity.y, smooth_time, max_speed, delta)
	var rz := smooth_damp_float(current.z, target.z, current_velocity.z, smooth_time, max_speed, delta)
	return [Vector3(rx.x, ry.x, rz.x), Vector3(rx.y, ry.y, rz.y)]
