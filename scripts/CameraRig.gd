# Node Path: Player/CameraRig
# Scene Tree: Test_CityBlock/Player/CameraRig
class_name CameraRig
extends Node3D

@export_group("Camera Feel")
@export var run_offset: Vector3 = Vector3(0.0, 2.2, 5.0)
@export var run_pos_damping: float = 0.18
@export var run_rot_damping: float = 0.12
@export var run_fov: float = 70.0
@export var sprint_max_fov: float = 86.0
@export var speed_for_max_fov: float = 18.5
@export var look_ahead_scale: float = 0.35
@export var chase_turn_assist: float = 1.85
@export var manual_look_override_sec: float = 1.20

@export var boost_offset: Vector3 = Vector3(0.0, 1.4, 6.5)
@export var boost_pos_damping: float = 0.22
@export var boost_fov: float = 85.0
@export var boost_fov_time: float = 0.40

@export var air_pos_damping: float = 0.20
@export var air_fov: float = 72.0

@export var slide_offset: Vector3 = Vector3(0.0, 0.9, 3.8)
@export var slide_pos_damping: float = 0.15
@export var slide_fov: float = 74.0

@export var bank_accel_scale: float = 0.6
@export var max_bank_deg: float = 12.0
@export var bank_rot_damping: float = 0.12

@export var max_angular_velocity_deg: float = 180.0
@export var max_pos_speed: float = 12.0
@export var max_fov_delta_per_frame: float = 20.0
@export var default_fov_smooth_time: float = 0.20
@export var look_deadzone: float = 0.08
@export var shake_amplitude_deg: float = 0.0
@export var shake_duration: float = 0.0

@export_group("Look Controls")
@export var mouse_sensitivity_deg_per_px: float = 0.15
@export var stick_sensitivity_deg_per_sec: float = 140.0
@export var pitch_min_deg: float = -55.0
@export var pitch_max_deg: float = 65.0
@export var assert_on_snap_in_debug: bool = true

@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var spring_arm: SpringArm3D = $YawPivot/PitchPivot/SpringArm3D
@onready var camera: Camera3D = $YawPivot/PitchPivot/SpringArm3D/Camera3D

var _target_node: Node3D = null
var _target_yaw_rad: float = 0.0
var _target_pitch_rad: float = deg_to_rad(-10.0)
var _current_yaw_rad: float = 0.0
var _current_pitch_rad: float = deg_to_rad(-10.0)
var _current_bank_rad: float = 0.0
var _yaw_vel: float = 0.0
var _pitch_vel: float = 0.0
var _bank_vel: float = 0.0

var _current_offset: Vector3 = Vector3(0.0, 2.2, 5.0)
var _offset_vel: Vector3 = Vector3.ZERO
var _current_look_ahead: Vector3 = Vector3.ZERO
var _look_ahead_vel: Vector3 = Vector3.ZERO
var _follow_y: float = 0.0
var _follow_y_vel: float = 0.0

var _current_fov: float = 70.0
var _fov_vel: float = 0.0

var _trauma: float = 0.0
var _shake_time: float = 0.0
var _shake_bias: Vector2 = Vector2.ZERO
var _manual_look_cooldown: float = 0.0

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
	if _target_node != null:
		global_position = _target_node.global_position
		_follow_y = _target_node.global_position.y
		if _target_node is CollisionObject3D:
			spring_arm.add_excluded_object((_target_node as CollisionObject3D).get_rid())
	_apply_rig_transforms()


func add_look_delta_mouse(relative_px: Vector2) -> void:
	if relative_px.length() < look_deadzone:
		return
	_manual_look_cooldown = manual_look_override_sec
	_target_yaw_rad -= deg_to_rad(relative_px.x * mouse_sensitivity_deg_per_px)
	_target_pitch_rad -= deg_to_rad(relative_px.y * mouse_sensitivity_deg_per_px)
	_target_pitch_rad = clampf(_target_pitch_rad, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func add_look_delta_stick(stick_input: Vector2, dt: float) -> void:
	if stick_input.length() < look_deadzone:
		return
	_manual_look_cooldown = manual_look_override_sec
	var rate_rad: float = deg_to_rad(stick_sensitivity_deg_per_sec) * dt
	_target_yaw_rad -= stick_input.x * rate_rad
	_target_pitch_rad -= stick_input.y * rate_rad
	_target_pitch_rad = clampf(_target_pitch_rad, deg_to_rad(pitch_min_deg), deg_to_rad(pitch_max_deg))


func add_trauma(amount: float, world_impulse_dir: Vector3 = Vector3.ZERO) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)
	if world_impulse_dir.length_squared() > 0.001:
		var local_dir: Vector3 = get_yaw_basis().inverse() * world_impulse_dir.normalized()
		_shake_bias = Vector2(local_dir.x, local_dir.y).limit_length(1.0)


func get_yaw_basis() -> Basis:
	return Basis(Vector3.UP, _current_yaw_rad)


func update_camera(dt: float, move_state: int, velocity: Vector3, lateral_accel: float, boost_active: bool) -> void:
	if _target_node == null or dt <= 0.0:
		return

	var prev_offset := _current_offset
	var prev_yaw := _current_yaw_rad
	var prev_pitch := _current_pitch_rad
	var prev_bank := _current_bank_rad
	var prev_fov := _current_fov

	# 1. Select independent targets per state + continuous speed-based FOV.
	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()
	var speed_t: float = clampf(horiz_speed / maxf(speed_for_max_fov, 1.0), 0.0, 1.0)
	var target_offset: Vector3 = run_offset
	var pos_smooth: float = run_pos_damping
	var target_fov: float = lerpf(run_fov, sprint_max_fov, speed_t * speed_t)
	var fov_smooth: float = default_fov_smooth_time

	if move_state == MovementStateMachine.State.SLIDE:
		target_offset = slide_offset
		pos_smooth = slide_pos_damping
		target_fov = maxf(target_fov, slide_fov)
	elif move_state == MovementStateMachine.State.AIR:
		pos_smooth = air_pos_damping
		target_fov = maxf(target_fov, air_fov)

	if boost_active:
		target_offset = boost_offset
		pos_smooth = boost_pos_damping
		target_fov = maxf(target_fov, boost_fov + 4.0)
		fov_smooth = boost_fov_time

	# Smooth velocity-aligned chase turning around circuit curves when manual look is idle
	if _manual_look_cooldown > 0.0:
		_manual_look_cooldown = maxf(0.0, _manual_look_cooldown - dt)
	elif horiz_speed > 2.2 and chase_turn_assist > 0.0:
		var vel_yaw: float = atan2(-velocity.x, -velocity.z)
		var yaw_diff: float = angle_difference(_target_yaw_rad, vel_yaw)
		_target_yaw_rad += yaw_diff * clampf(chase_turn_assist * dt, 0.0, 0.25)

	# Trauma decay for impact camera shake
	if _trauma > 0.0:
		_shake_time += dt * 34.0
		_trauma = maxf(0.0, _trauma - dt * 1.9)

	# 2. Smooth position components independently (pivot Y, look-ahead, local offset).
	var target_pos: Vector3 = _target_node.global_position
	var y_res := smooth_damp_float(_follow_y, target_pos.y, _follow_y_vel, pos_smooth, INF, dt)
	_follow_y = y_res.x
	_follow_y_vel = y_res.y

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var vel_dir := horiz_vel.normalized() if horiz_vel.length() > 0.1 else Vector3.ZERO
	var target_look_ahead := vel_dir * look_ahead_scale * clampf(horiz_vel.length() / 12.0, 0.0, 1.4)
	var la_res := _smooth_damp_vec3(_current_look_ahead, target_look_ahead, _look_ahead_vel, pos_smooth, max_pos_speed, dt)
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

	global_position = Vector3(target_pos.x, _follow_y, target_pos.z) + _current_look_ahead

	# 3. Smooth rotation independently (yaw, pitch, banking), clamped to max angular velocity.
	var max_ang_rad: float = deg_to_rad(max_angular_velocity_deg)
	var yaw_res := smooth_damp_angle_rad(_current_yaw_rad, _target_yaw_rad, _yaw_vel, run_rot_damping, max_ang_rad, dt)
	_current_yaw_rad = _clamp_angle_step(prev_yaw, yaw_res.x, max_ang_rad * dt)
	_yaw_vel = yaw_res.y

	var pitch_res := smooth_damp_angle_rad(_current_pitch_rad, _target_pitch_rad, _pitch_vel, run_rot_damping, max_ang_rad, dt)
	_current_pitch_rad = _clamp_angle_step(prev_pitch, pitch_res.x, max_ang_rad * dt)
	_pitch_vel = pitch_res.y

	var target_bank_deg: float = clampf(-lateral_accel * bank_accel_scale, -max_bank_deg, max_bank_deg)
	var bank_res := smooth_damp_angle_rad(_current_bank_rad, deg_to_rad(target_bank_deg), _bank_vel, bank_rot_damping, max_ang_rad, dt)
	_current_bank_rad = _clamp_angle_step(prev_bank, bank_res.x, max_ang_rad * dt)
	_bank_vel = bank_res.y

	# 4. Smooth FOV independently with motion-sickness clamp (<= 20 deg/frame).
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
	if _trauma > 0.001:
		var mag: float = _trauma * _trauma * 0.26
		camera.h_offset = (sin(_shake_time * 1.3) * 0.75 + _shake_bias.x * 0.45) * mag
		camera.v_offset = (cos(_shake_time * 1.7) * 0.75 + _shake_bias.y * 0.45) * mag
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

