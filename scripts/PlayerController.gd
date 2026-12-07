# Node Path: Player
# Scene Tree: NeonDistrictCircuit/Player
class_name PlayerController
extends CharacterBody3D

@onready var sm: MovementStateMachine = $MovementStateMachine
@onready var gear: GearComponent = $GearComponent
@onready var camera_rig: CameraRig = $CameraRig
@onready var collision_shape: CollisionShape3D = $CollisionShape3D
@onready var visual_root: Node3D = $VisualRoot
@onready var char_loader: RiggedCharacterLoader = $VisualRoot/RiggedCharacterLoader
@onready var thruster_vfx_anchor: Node3D = $VisualRoot/ThrusterPack
@onready var combat: CombatController = get_node_or_null("CombatController") as CombatController

@export var auto_run_on_circuit: bool = true

var racer_name: String = "RiftSurya"
var portrait_path: String = "res://assets/ui/portraits/hero_surya.jpg"
var minimap_color: Color = Color(0.15, 0.95, 1.0, 1.0)
var magnet_timer: float = 0.0
var coins_collected: int = 0

var _spline: TrackSpline = null
var _facing_yaw_rad: float = 0.0
var _slide_timer: float = 0.0
var _current_collider_height: float = 1.8
var _prev_horiz_vel: Vector3 = Vector3.ZERO
var _lateral_accel: float = 0.0
var _controls_locked: bool = false
var _can_double_jump: bool = true
var _wallrun_normal: Vector3 = Vector3.ZERO
var _knockback_vel: Vector3 = Vector3.ZERO
var _is_telegraphing_attack: bool = false

# Mobile touch input state
var _touch_move: Vector2 = Vector2.ZERO
var _touch_steer_x: float = 0.0
var _touch_jump_queued: bool = false
var _touch_slide_held: bool = false
var _touch_beam_held: bool = false

# Optional scripted input hook for Phase 1 automated verification
var _use_scripted_input: bool = false
var _scripted_move: Vector2 = Vector2.ZERO
var _scripted_jump_just_pressed: bool = false
var _scripted_slide_held: bool = false
var _scripted_boost_just_pressed: bool = false


func _is_mobile_touch() -> bool:
	return DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _ready() -> void:
	add_to_group("combat_racer")
	if not _is_mobile_touch():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var cur_scene := get_tree().current_scene
	if cur_scene != null:
		_spline = cur_scene.get_node_or_null("TrackSpline") as TrackSpline
	if _spline == null and get_parent() != null:
		_spline = get_parent().get_node_or_null("TrackSpline") as TrackSpline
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

	if magnet_timer > 0.0:
		magnet_timer = maxf(0.0, magnet_timer - dt)

	_handle_gear_inputs()
	gear.update_gear(dt)
	sm.update_timers(dt, is_on_floor())

	if is_on_floor():
		_can_double_jump = true

	var move_input: Vector2 = Vector2.ZERO
	var wants_jump: bool = false
	var wants_slide: bool = false
	var wants_beam: bool = false
	var wish_dir: Vector3 = Vector3.ZERO

	var is_auto_run: bool = auto_run_on_circuit and _spline != null and not _use_scripted_input
	if is_auto_run:
		var closest_d: float = _spline.get_closest_offset(global_position)
		var track_f: Dictionary = _spline.sample_track(closest_d)
		var track_fwd: Vector3 = track_f["forward"]
		track_fwd.y = 0.0
		track_fwd = track_fwd.normalized() if track_fwd.length_squared() > 0.0001 else Vector3.FORWARD
		var track_right: Vector3 = track_f["right"]
		track_right.y = 0.0
		track_right = track_right.normalized() if track_right.length_squared() > 0.0001 else Vector3.RIGHT

		if camera_rig != null and camera_rig.has_method("set_track_forward_hint"):
			camera_rig.call("set_track_forward_hint", track_fwd)

		if not _controls_locked:
			var kb_steer: float = Input.get_axis("move_left", "move_right")
			var steer_x: float = _touch_steer_x if absf(_touch_steer_x) >= absf(kb_steer) else kb_steer
			wish_dir = (track_fwd + track_right * (steer_x * 0.68)).normalized()
			wants_jump = Input.is_action_just_pressed("jump") or _touch_jump_queued
			wants_slide = Input.is_action_pressed("slide") or Input.is_action_pressed("move_backward") or _touch_slide_held
			wants_beam = _touch_beam_held or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or Input.is_action_pressed("combat_beam")
			_handle_combat_hotkeys()
	else:
		if camera_rig != null and camera_rig.has_method("set_track_forward_hint"):
			camera_rig.call("set_track_forward_hint", Vector3.ZERO)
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
				wants_beam = _touch_beam_held or (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or Input.is_action_pressed("combat_beam")
				_handle_combat_hotkeys()
		wish_dir = _compute_wish_dir(move_input)

	if wants_jump:
		sm.buffer_jump()

	_update_state_transitions(wish_dir, wants_slide)

	match sm.current_state:
		MovementStateMachine.State.IDLE, MovementStateMachine.State.RUN:
			_step_ground(dt, wish_dir)
		MovementStateMachine.State.AIR:
			_step_air(dt, wish_dir)
		MovementStateMachine.State.SLIDE:
			_step_slide(dt, wish_dir)
		MovementStateMachine.State.WALLRUN:
			_step_wallrun(dt, wish_dir)
		_:
			_step_air(dt, wish_dir)

	if sm.can_consume_jump():
		_execute_jump()
	elif wants_jump and not is_on_floor() and not _use_scripted_input:
		if sm.current_state == MovementStateMachine.State.WALLRUN:
			_execute_wall_kick()
		elif _can_double_jump:
			_execute_double_jump()

	# Blend and decay external combat knockback velocity
	if _knockback_vel.length_squared() > 0.05:
		velocity += _knockback_vel * dt * 5.0
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 26.0 * dt)

	_update_collider_height(dt)
	move_and_slide()

	if combat != null:
		var aim_fwd: Vector3 = -camera_rig.get_yaw_basis().z
		combat.step_combat(dt, aim_fwd if aim_fwd.length_squared() > 0.01 else _get_facing_dir(), wants_beam)

	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	var accel_vec: Vector3 = (horiz_vel - _prev_horiz_vel) / dt
	var cam_right: Vector3 = camera_rig.get_yaw_basis().x
	_lateral_accel = accel_vec.dot(cam_right)
	_prev_horiz_vel = horiz_vel

	camera_rig.update_camera(dt, sm.current_state, velocity, _lateral_accel, gear.is_boost_visual_active())
	if char_loader != null:
		char_loader.update_animation(dt, sm.current_state, velocity, _lateral_accel, gear.is_boost_visual_active())
		if thruster_vfx_anchor != null:
			thruster_vfx_anchor.global_transform = char_loader.get_thruster_global_transform()

	_scripted_jump_just_pressed = false
	_scripted_boost_just_pressed = false
	_touch_jump_queued = false


func _handle_combat_hotkeys() -> void:
	if combat == null or _use_scripted_input:
		return
	var fwd: Vector3 = _get_facing_dir()
	if Input.is_action_just_pressed("combat_blade"):
		combat.try_blade_slash(fwd)
	if Input.is_action_just_pressed("combat_shield"):
		combat.try_activate_shield()
	if Input.is_action_just_pressed("combat_emp"):
		combat.try_emp_burst()


func trigger_combat_ability(ability_id: String) -> void:
	if combat == null or _controls_locked:
		return
	match ability_id:
		"blade":
			combat.try_blade_slash(_get_facing_dir())
		"shield":
			combat.try_activate_shield()
		"emp":
			combat.try_emp_burst()


func set_touch_beam(held: bool) -> void:
	_touch_beam_held = held


func set_controls_locked(locked: bool) -> void:
	_controls_locked = locked
	if locked:
		_touch_beam_held = false


func set_touch_move(vec: Vector2) -> void:
	_touch_move = vec
	_touch_steer_x = clampf(vec.x, -1.0, 1.0)


func set_touch_steer(x_val: float) -> void:
	_touch_steer_x = clampf(x_val, -1.0, 1.0)


func trigger_touch_jump() -> void:
	_touch_jump_queued = true


func set_touch_slide(held: bool) -> void:
	_touch_slide_held = held


func notify_attack_pose(is_slash: bool) -> void:
	if char_loader != null:
		char_loader.trigger_attack_pose(is_slash)


func on_combat_damaged(_damage: float, knockback: Vector3) -> void:
	if char_loader != null:
		char_loader.trigger_hit_flinch()
	if knockback.length_squared() > 0.01:
		velocity += Vector3(knockback.x * 0.45, maxf(knockback.y, 2.0), knockback.z * 0.45)
		_knockback_vel = Vector3(knockback.x * 0.55, 0.0, knockback.z * 0.55)
	if camera_rig != null:
		camera_rig.add_trauma(0.36, knockback)


func on_obstacle_hazard_hit(damage: float, knockback: Vector3, shake_strength: float, hit_pos: Vector3) -> void:
	if combat != null:
		var was_shielded: bool = combat.is_shielded()
		combat.receive_hit(damage, knockback, hit_pos, damage >= 18.0)
		if not was_shielded and camera_rig != null and shake_strength > 0.36:
			camera_rig.add_trauma(shake_strength - 0.36, knockback)
		return
	if char_loader != null:
		char_loader.trigger_hit_flinch()
	if knockback.length_squared() > 0.01:
		velocity += Vector3(knockback.x * 0.45, maxf(knockback.y, 2.0), knockback.z * 0.45)
		_knockback_vel = Vector3(knockback.x * 0.55, 0.0, knockback.z * 0.55)
	if camera_rig != null and shake_strength > 0.0:
		camera_rig.add_trauma(shake_strength, knockback)


func receive_mystery_powerup(p_type: int, banner_text: String) -> void:
	match p_type:
		MysteryCrate.PowerUpType.SPEED_SURGE:
			var dir: Vector3 = _get_facing_dir()
			velocity.x = dir.x * 23.0
			velocity.z = dir.z * 23.0
			gear.request_gear(GearType.Type.BOOST, false)
			if camera_rig != null:
				camera_rig.add_trauma(0.22)
		MysteryCrate.PowerUpType.SHIELD_DOME:
			if combat != null:
				combat.force_grant_shield(4.2)
		MysteryCrate.PowerUpType.EMP_AMMO:
			if combat != null:
				combat.emp_charges = mini(combat.emp_charges + 1, 5)
		MysteryCrate.PowerUpType.ENERGY_FULL:
			if combat != null:
				combat.energy = combat.max_energy
		MysteryCrate.PowerUpType.COIN_MAGNET:
			magnet_timer = 8.0

	var vfx := get_tree().get_first_node_in_group("combat_vfx_manager") as CombatVFXManager
	if vfx != null:
		vfx.emit_damage_popup(global_position + Vector3(0, 1.9, 0), banner_text, Color(1.0, 0.86, 0.20), true)


func collect_rift_coin(value: int, en_bonus: float) -> void:
	coins_collected += value
	if combat != null:
		combat.energy = minf(combat.max_energy, combat.energy + en_bonus)
	var scene := get_tree().current_scene
	if scene != null and scene.has_node("RaceManager"):
		var rm := scene.get_node("RaceManager")
		if rm.has_method("add_credits"):
			rm.call("add_credits", value)


func get_weapon_muzzle_pos() -> Vector3:
	return char_loader.get_weapon_muzzle_global_pos() if char_loader != null else (global_position + Vector3(0.3, 1.15, -0.3))


func get_torso_target_pos() -> Vector3:
	return char_loader.get_torso_target_global_pos() if char_loader != null else (global_position + Vector3(0.0, 1.15, 0.0))


func get_head_nameplate_pos() -> Vector3:
	return char_loader.get_head_nameplate_global_pos() if char_loader != null else (global_position + Vector3(0.0, 2.05, 0.0))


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
	if _controls_locked:
		return
	if Input.is_action_just_pressed("gear_boost"):
		gear.request_gear(GearType.Type.BOOST, true)


func _compute_wish_dir(move_input: Vector2) -> Vector3:
	if move_input.length_squared() < 0.0001:
		return Vector3.ZERO
	var cam_basis: Basis = camera_rig.get_yaw_basis()
	var raw_dir: Vector3 = (cam_basis.x * move_input.x) + (cam_basis.z * move_input.y)
	raw_dir.y = 0.0
	return raw_dir.normalized() if raw_dir.length_squared() > 0.0001 else Vector3.ZERO


func _detect_wallrun_surface() -> Vector3:
	if is_on_floor() or not is_on_wall():
		return Vector3.ZERO
	for i in range(get_slide_collision_count()):
		var col: KinematicCollision3D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is Node and (collider as Node).is_in_group("wallrun_surface"):
			return col.get_normal()
	return Vector3.ZERO


func _update_state_transitions(wish_dir: Vector3, wants_slide: bool) -> void:
	var on_floor: bool = is_on_floor()
	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()

	if not on_floor:
		var wall_n: Vector3 = _detect_wallrun_surface()
		if wall_n != Vector3.ZERO and horiz_speed > 5.0:
			_wallrun_normal = wall_n
			if sm.current_state != MovementStateMachine.State.WALLRUN:
				_transition_to(MovementStateMachine.State.WALLRUN, false)
			return
		elif sm.current_state != MovementStateMachine.State.AIR:
			_transition_to(MovementStateMachine.State.AIR, on_floor)
		return

	match sm.current_state:
		MovementStateMachine.State.AIR, MovementStateMachine.State.WALLRUN:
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
	var spd_mult: float = combat.get_speed_multiplier() if combat != null else 1.0
	var max_spd: float = gear.get_effective_top_speed(sm.top_speed, dt) * spd_mult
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


func _step_wallrun(dt: float, wish_dir: Vector3) -> void:
	var tangent: Vector3 = velocity.slide(_wallrun_normal)
	tangent.y = 0.0
	if tangent.length_squared() < 0.1:
		tangent = _get_facing_dir()
	else:
		tangent = tangent.normalized()
	_rotate_facing_toward(tangent, dt, 1.0)
	var wr_spd: float = maxf(sm.top_speed * 1.18, Vector3(velocity.x, 0.0, velocity.z).length())
	var vy: float = maxf(velocity.y + sm.gravity * 0.22 * dt, -1.8)
	velocity = Vector3(tangent.x * wr_spd, vy, tangent.z * wr_spd) - _wallrun_normal * 1.5
	if wish_dir == Vector3.ZERO and _detect_wallrun_surface() == Vector3.ZERO:
		_transition_to(MovementStateMachine.State.AIR, false)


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


func _execute_double_jump() -> void:
	_can_double_jump = false
	sm.jump_buffer_timer = 0.0
	velocity.y = sm.jump_velocity * 0.96
	if camera_rig != null:
		camera_rig.add_trauma(0.12)


func _execute_wall_kick() -> void:
	_can_double_jump = true
	sm.jump_buffer_timer = 0.0
	_transition_to(MovementStateMachine.State.AIR, false)
	velocity += _wallrun_normal * 8.5
	velocity.y = sm.jump_velocity * 1.05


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
	if char_loader == null:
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
