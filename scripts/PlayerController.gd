# Node Path: Player
# Scene Tree: Test_CityBlock/Player
class_name PlayerController
extends CharacterBody3D

@onready var sm: MovementStateMachine = $MovementStateMachine
@onready var gear: GearComponent = $GearComponent
@onready var camera_rig: CameraRig = $CameraRig
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var skeleton_rig: CyborgSkeletonRig = $VisualRoot/CyborgSkeletonRig
@onready var thruster_vfx_anchor: Node3D = $VisualRoot/ThrusterPack

var _facing_yaw_rad: float = 0.0
var _slide_timer: float = 0.0
var _current_collider_height: float = 1.8
var _prev_horiz_vel: Vector3 = Vector3.ZERO
var _lateral_accel: float = 0.0
var _controls_locked: bool = false

# Mobile touch input state
var _touch_move: Vector2 = Vector2.ZERO
var _touch_jump_queued: bool = false
var _touch_slide_held: bool = false

# Optional scripted input hook for Phase 1 automated verification
var _use_scripted_input: bool = false
var _scripted_move: Vector2 = Vector2.ZERO
var _scripted_jump_just_pressed: bool = false
var _scripted_slide_held: bool = false
var _scripted_boost_just_pressed: bool = false


func _is_mobile_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _ready() -> void:
	if not _is_mobile_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_current_collider_height = sm.standing_collider_height
	_apply_collider_height(_current_collider_height)


func _unhandled_input(event: InputEvent) -> void:
	if _is_mobile_touch():
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		camera_rig.add_look_delta_mouse(event.relative)
	elif event is InputEventMouseButton and event.pressed and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _physics_process(dt: float) -> void:
	if dt <= 0.0:
		return

	_handle_gear_inputs()
	gear.update_gear(dt)
	sm.update_timers(dt, is_on_floor())

	var move_input: Vector2 = Vector2.ZERO
	var wants_jump: bool = false
	var wants_slide: bool = false
	if not _controls_locked:
		if _use_scripted_input:
			move_input = _scripted_move.limit_length(1.0)
			wants_jump = _scripted_jump_just_pressed
			wants_slide = _scripted_slide_held
		else:
			var kb_move: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
			move_input = _touch_move.limit_length(1.0) if _touch_move.length_squared() > kb_move.length_squared() else kb_move
			wants_jump = Input.is_action_just_pressed("jump") or _touch_jump_queued
			wants_slide = Input.is_action_pressed("slide") or _touch_slide_held
	if wants_jump:
		sm.buffer_jump()

	var wish_dir: Vector3 = _compute_wish_dir(move_input)
	_update_state_transitions(wish_dir, wants_slide)

	match sm.current_state:
		MovementStateMachine.State.IDLE, MovementStateMachine.State.RUN:
			_step_ground(dt, wish_dir)
		MovementStateMachine.State.AIR:
			_step_air(dt, wish_dir)
		MovementStateMachine.State.SLIDE:
			_step_slide(dt, wish_dir)
		_:
			_step_air(dt, wish_dir)

	if sm.can_consume_jump():
		_execute_jump()

	_update_collider_height(dt)
	move_and_slide()

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var accel_vec: Vector3 = (horiz_vel - _prev_horiz_vel) / dt
	var cam_right: Vector3 = camera_rig.get_yaw_basis().x
	_lateral_accel = accel_vec.dot(cam_right)
	_prev_horiz_vel = horiz_vel

	camera_rig.update_camera(dt, sm.current_state, velocity, _lateral_accel, gear.is_boost_visual_active())
	if skeleton_rig != null:
		skeleton_rig.update_animation(dt, sm.current_state, velocity, _lateral_accel, gear.is_boost_visual_active())
		if thruster_vfx_anchor != null and skeleton_rig.thruster_anchor != null:
			thruster_vfx_anchor.global_transform = skeleton_rig.thruster_anchor.global_transform
	_scripted_jump_just_pressed = false
	_scripted_boost_just_pressed = false
	_touch_jump_queued = false


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked


func set_touch_move(vec: Vector2) -> void:
	_touch_move = vec


func trigger_touch_jump() -> void:
	_touch_jump_queued = true


func set_touch_slide(held: bool) -> void:
	_touch_slide_held = held


func set_scripted_input(move_vec: Vector2, jump_just_pressed: bool, slide_held: bool, boost_just_pressed: bool) -> void:
	_use_scripted_input = true
	_scripted_move = move_vec
	_scripted_jump_just_pressed = jump_just_pressed
	_scripted_slide_held = slide_held
	_scripted_boost_just_pressed = boost_just_pressed


func clear_scripted_input() -> void:
	set_scripted_input(Vector2.ZERO, false, false, false)
	_use_scripted_input = false


func _handle_gear_inputs() -> void:
	if _use_scripted_input:
		if _scripted_boost_just_pressed:
			gear.request_gear(GearType.Type.BOOST, false)
		return
	var action_map: Dictionary = {
		"gear_boost": GearType.Type.BOOST,
		"gear_jump": GearType.Type.JUMP,
		"gear_combat": GearType.Type.COMBAT,
		"gear_grapple": GearType.Type.GRAPPLE,
	}
	for action_name: String in action_map:
		if Input.is_action_just_pressed(action_name):
			gear.request_gear(action_map[action_name], true)
			return


func _compute_wish_dir(move_input: Vector2) -> Vector3:
	if move_input.length_squared() < 0.0001:
		return Vector3.ZERO
	var cam_basis: Basis = camera_rig.get_yaw_basis()
	var raw_dir: Vector3 = (cam_basis.x * move_input.x) + (cam_basis.z * move_input.y)
	raw_dir.y = 0.0
	return raw_dir.normalized() if raw_dir.length_squared() > 0.0001 else Vector3.ZERO


func _update_state_transitions(wish_dir: Vector3, wants_slide: bool) -> void:
	var on_floor: bool = is_on_floor()
	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()

	if not on_floor:
		if sm.current_state != MovementStateMachine.State.AIR:
			_transition_to(MovementStateMachine.State.AIR, on_floor)
		return

	match sm.current_state:
		MovementStateMachine.State.AIR:
			if wants_slide and horiz_speed >= sm.slide_min_entry_speed:
				_enter_slide(horiz_speed, on_floor)
			else:
				_transition_to(MovementStateMachine.State.RUN, on_floor)
		MovementStateMachine.State.IDLE:
			if wish_dir != Vector3.ZERO or horiz_speed > sm.stop_snap_speed:
				_transition_to(MovementStateMachine.State.RUN, on_floor)
		MovementStateMachine.State.RUN:
			if wants_slide and horiz_speed >= sm.slide_min_entry_speed:
				_enter_slide(horiz_speed, on_floor)
			elif wish_dir == Vector3.ZERO and horiz_speed <= sm.stop_snap_speed:
				_transition_to(MovementStateMachine.State.IDLE, on_floor)
		MovementStateMachine.State.SLIDE:
			if _slide_timer <= 0.0 and not _is_overhead_blocked():
				_transition_to(MovementStateMachine.State.RUN, on_floor)


func _enter_slide(horiz_speed: float, on_floor: bool) -> void:
	if _transition_to(MovementStateMachine.State.SLIDE, on_floor):
		_slide_timer = sm.compute_slide_duration(horiz_speed)


func _transition_to(target_state: MovementStateMachine.State, on_floor: bool) -> bool:
	var res: Dictionary = sm.try_transition(target_state, velocity, on_floor)
	if res["changed"]:
		velocity = res["velocity"]
		return true
	return false


func _step_ground(dt: float, wish_dir: Vector3) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var max_spd: float = gear.get_effective_top_speed(sm.top_speed, dt)
	var accel: float = sm.top_speed / maxf(sm.time_to_top_speed, 0.05)

	if wish_dir != Vector3.ZERO:
		_rotate_facing_toward(wish_dir, dt, 1.0)
		var facing_dir := _get_facing_dir()
		if horiz_vel.length() > 0.05:
			var align_t: float = clampf(dt / maxf(sm.velocity_align_time, 0.001), 0.0, 1.0)
			var aligned_dir: Vector3 = horiz_vel.normalized().lerp(facing_dir, align_t).normalized()
			horiz_vel = aligned_dir * horiz_vel.length()
		if not gear.is_boost_behavior_active():
			horiz_vel = horiz_vel.move_toward(wish_dir * max_spd, accel * dt)
	else:
		var spd: float = horiz_vel.length()
		spd = maxf(0.0, spd * exp(-sm.ground_friction_k * dt) - sm.stop_tail_decel * dt)
		if spd <= sm.stop_snap_speed:
			spd = 0.0
		horiz_vel = horiz_vel.normalized() * spd if spd > 0.0 else Vector3.ZERO

	velocity = Vector3(horiz_vel.x, maxf(velocity.y, -0.5), horiz_vel.z)
	var boost_dir: Vector3 = wish_dir if wish_dir != Vector3.ZERO else _get_facing_dir()
	gear.apply_active_behavior(self, boost_dir, sm.top_speed, dt)


func _step_air(dt: float, wish_dir: Vector3) -> void:
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var ground_accel: float = sm.top_speed / maxf(sm.time_to_top_speed, 0.05)
	var air_accel: float = ground_accel * sm.air_control_multiplier

	if wish_dir != Vector3.ZERO:
		_rotate_facing_toward(wish_dir, dt, sm.air_control_multiplier)
		var cap_speed: float = maxf(gear.get_effective_top_speed(sm.top_speed, dt), horiz_vel.length())
		horiz_vel += wish_dir * air_accel * dt
		if horiz_vel.length() > cap_speed:
			horiz_vel = horiz_vel.normalized() * cap_speed
	elif sm.air_friction > 0.0:
		horiz_vel *= exp(-sm.air_friction * dt)

	var vy: float = maxf(velocity.y + sm.gravity * dt, sm.terminal_velocity)
	velocity = Vector3(horiz_vel.x, vy, horiz_vel.z)
	gear.apply_active_behavior(self, wish_dir if wish_dir != Vector3.ZERO else _get_facing_dir(), sm.top_speed, dt)


func _step_slide(dt: float, wish_dir: Vector3) -> void:
	_slide_timer = maxf(0.0, _slide_timer - dt)
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if wish_dir != Vector3.ZERO:
		_rotate_facing_toward(wish_dir, dt, sm.slide_turn_scale)
		if horiz_vel.length() > 0.1:
			var steer_dir := horiz_vel.normalized().lerp(wish_dir, sm.slide_turn_scale * dt * 6.0).normalized()
			horiz_vel = steer_dir * horiz_vel.length()

	horiz_vel *= exp(-sm.slide_friction_k * dt)
	if is_on_floor():
		var slope_down: Vector3 = Vector3.DOWN.slide(get_floor_normal())
		if slope_down.y < -0.05:
			horiz_vel += Vector3(slope_down.x, 0.0, slope_down.z) * sm.slide_slope_accel * dt

	velocity = Vector3(horiz_vel.x, velocity.y + sm.gravity * dt, horiz_vel.z)
	gear.apply_active_behavior(self, horiz_vel.normalized() if horiz_vel.length() > 0.1 else _get_facing_dir(), sm.top_speed, dt)


func _execute_jump() -> void:
	sm.consume_jump()
	_transition_to(MovementStateMachine.State.AIR, false)
	velocity.y = sm.jump_velocity


func _rotate_facing_toward(dir: Vector3, dt: float, turn_scale: float) -> void:
	var target_yaw: float = atan2(-dir.x, -dir.z)
	var max_step: float = deg_to_rad(sm.turn_rate_deg * turn_scale) * dt
	var diff: float = angle_difference(_facing_yaw_rad, target_yaw)
	_facing_yaw_rad += clampf(diff, -max_step, max_step)
	visual_root.rotation.y = _facing_yaw_rad


func _get_facing_dir() -> Vector3:
	return Vector3(-sin(_facing_yaw_rad), 0.0, -cos(_facing_yaw_rad)).normalized()


func _update_collider_height(dt: float) -> void:
	var target_h: float = sm.slide_collider_height if sm.current_state == MovementStateMachine.State.SLIDE else sm.standing_collider_height
	var step: float = absf(sm.standing_collider_height - sm.slide_collider_height) / maxf(sm.collider_lerp_time, 0.01)
	_current_collider_height = move_toward(_current_collider_height, target_h, step * dt)
	_apply_collider_height(_current_collider_height)


func _apply_collider_height(height_m: float) -> void:
	var cap := collision_shape.shape as CapsuleShape3D
	if cap != null:
		cap.height = height_m
	collision_shape.position.y = height_m * 0.5
	if skeleton_rig == null:
		var ratio: float = height_m / maxf(sm.standing_collider_height, 0.01)
		visual_root.scale = Vector3(1.0, ratio, 1.0)


func _is_overhead_blocked() -> bool:
	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(
		global_position + Vector3(0.0, 0.4, 0.0),
		global_position + Vector3(0.0, sm.standing_collider_height + 0.05, 0.0),
		1,
		[get_rid()]
	)
	return not space.intersect_ray(query).is_empty()
