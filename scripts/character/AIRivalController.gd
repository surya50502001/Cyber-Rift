class_name AIRivalController
extends CharacterBody3D
## Reactive AI Rival Cyborg Runner:
## - Follows TrackSpline with dynamic lane weaving & obstacle-aware navigation
## - Detects upcoming obstacles (group proximity + forward raycast whiskers), steers into open lanes,
##   jumps over Electric Floors & Collapsing Roads, slides under Laser Gates, and paces Mechanical Doors
## - Smoothly recovers if impeded so rivals never get permanently stuck on containers or doors
## - Dodges laterally when locked-on, activates Hex Energy Shield under pressure, and telegraphs attacks

enum AIState {
	RACING,
	DODGING,
	TELEGRAPHING,
	ATTACKING,
	STAGGERED,
	RECOVERING,
}

var racer_name: String = "VoltX"
var character_id: String = "rival_voltx"
var portrait_path: String = "res://assets/ui/portraits/rival_volt.jpg"
var minimap_color: Color = Color(1.0, 0.34, 0.72, 1.0)
var shield_color: Color = Color(0.15, 0.90, 1.0, 1.0)

var base_cruise_speed: float = 12.6
var spline: TrackSpline = null
var track_distance: float = 0.0
var preferred_lane: float = 0.0

var char_loader: RiggedCharacterLoader = null
var combat: CombatController = null
var controls_locked: bool = true

var _ai_state: AIState = AIState.RACING
var _state_timer: float = 0.0
var _dodge_cooldown: float = 1.5
var _attack_cooldown: float = 3.0
var _lock_exposure_time: float = 0.0
var _target_lane: float = 0.0
var _current_lane: float = 0.0
var _facing_yaw: float = 0.0
var _knockback_vel: Vector3 = Vector3.ZERO
var _is_telegraphing_attack: bool = false
var _rng := RandomNumberGenerator.new()

# Obstacle navigation, jumping, sliding & stuck-recovery state
var _col_shape: CollisionShape3D = null
var _capsule: CapsuleShape3D = null
var _ai_jump_cooldown: float = 0.0
var _ai_slide_timer: float = 0.0
var _pending_jump_vel: float = 0.0
var _obstacle_lane_override: float = 0.0
var _has_obstacle_lane_override: bool = false
var _door_speed_mult: float = 1.0
var _stuck_check_accum: float = 0.0
var _stuck_timer: float = 0.0
var _last_progress_dist: float = 0.0
var _stuck_hop_done: bool = false


func _ready() -> void:
	_rng.randomize()
	add_to_group("combat_racer")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = 0.87

	_col_shape = CollisionShape3D.new()
	_capsule = CapsuleShape3D.new()
	_capsule.radius = 0.40
	_capsule.height = 1.80
	_col_shape.shape = _capsule
	_col_shape.position.y = 0.90
	add_child(_col_shape)

	char_loader = RiggedCharacterLoader.new()
	char_loader.character_id = character_id
	add_child(char_loader)

	combat = CombatController.new()
	combat.name = "CombatController"
	combat.is_player = false
	combat.beam_range = 19.0
	combat.shield_tint = shield_color
	add_child(combat)

	_target_lane = preferred_lane
	_current_lane = preferred_lane


func set_controls_locked(locked: bool) -> void:
	controls_locked = locked
	if locked and combat != null:
		combat.set_telegraph_glow(false)
	if not locked and spline != null:
		_last_progress_dist = spline.get_closest_offset(global_position)
		_stuck_timer = 0.0
		_stuck_hop_done = false


func _physics_process(dt: float) -> void:
	if spline == null or dt <= 0.0:
		return

	if _dodge_cooldown > 0.0:
		_dodge_cooldown = maxf(0.0, _dodge_cooldown - dt)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - dt)
	if _ai_jump_cooldown > 0.0:
		_ai_jump_cooldown = maxf(0.0, _ai_jump_cooldown - dt)
	if _ai_slide_timer > 0.0:
		_ai_slide_timer = maxf(0.0, _ai_slide_timer - dt)
	_update_slide_capsule()

	if controls_locked:
		velocity = Vector3(0.0, velocity.y - 28.0 * dt if not is_on_floor() else -0.2, 0.0)
		move_and_slide()
		if char_loader != null:
			char_loader.update_animation(dt, MovementStateMachine.State.IDLE, Vector3.ZERO, 0.0, false)
		return

	_evaluate_reactive_ai(dt)

	# Compute spline navigation target slightly ahead on circuit
	track_distance = spline.get_closest_offset(global_position)
	var f_here: Dictionary = spline.sample_track(track_distance)
	var look_ahead_d: float = track_distance + 6.0
	var f_ahead: Dictionary = spline.sample_track(look_ahead_d)

	# Scan upcoming dedicated obstacles + forward whiskers
	_scan_upcoming_obstacles(f_here)
	_check_forward_whiskers(f_here)

	var active_target_lane: float = _obstacle_lane_override if _has_obstacle_lane_override else _target_lane
	active_target_lane = clampf(active_target_lane, -6.0, 6.0)

	var lane_lerp_rate: float = 9.5 if (_ai_state == AIState.DODGING or _has_obstacle_lane_override) else (6.0 if _ai_state == AIState.RECOVERING else 3.4)
	_current_lane = lerpf(_current_lane, active_target_lane, clampf(lane_lerp_rate * dt, 0.0, 1.0))
	var desired_pt: Vector3 = f_ahead["pos"] + f_ahead["right"] * _current_lane

	var to_desired: Vector3 = desired_pt - global_position
	var flat_dir := Vector3(to_desired.x, 0.0, to_desired.z)
	if flat_dir.length_squared() > 0.001:
		flat_dir = flat_dir.normalized()
	else:
		flat_dir = f_ahead["forward"]

	var speed_mult: float = combat.get_speed_multiplier() if combat != null else 1.0
	speed_mult *= _door_speed_mult
	if _ai_state == AIState.RECOVERING:
		speed_mult *= 1.24 # Post-hit recovery thruster surge!
	elif _ai_state == AIState.DODGING:
		speed_mult *= 1.15
	elif _ai_state == AIState.STAGGERED:
		speed_mult *= 0.45
	elif _ai_slide_timer > 0.0:
		speed_mult *= 1.08

	var target_spd: float = base_cruise_speed * speed_mult
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if _ai_state == AIState.STAGGERED:
		horiz_vel = horiz_vel.move_toward(flat_dir * target_spd, 14.0 * dt)
	else:
		horiz_vel = horiz_vel.move_toward(flat_dir * target_spd, 30.0 * dt)

	var vy: float = velocity.y
	if _pending_jump_vel > 0.0 and is_on_floor():
		vy = _pending_jump_vel
		_pending_jump_vel = 0.0
		_ai_jump_cooldown = 0.72
	elif not is_on_floor():
		vy = maxf(vy - 28.0 * dt, -36.0)
	else:
		vy = -0.35

	velocity = Vector3(horiz_vel.x, vy, horiz_vel.z)
	if _knockback_vel.length_squared() > 0.05:
		velocity += _knockback_vel * dt * 5.0
		_knockback_vel = _knockback_vel.move_toward(Vector3.ZERO, 24.0 * dt)

	move_and_slide()

	# Smoothly orient visual rig toward travel direction
	if flat_dir.length_squared() > 0.01 and char_loader != null:
		var want_yaw: float = atan2(-flat_dir.x, -flat_dir.z)
		_facing_yaw = lerp_angle(_facing_yaw, want_yaw, clampf(12.0 * dt, 0.0, 1.0))
		char_loader.rotation.y = _facing_yaw

	# Step combat (channel beam only during ATTACKING state)
	if combat != null:
		var wants_beam: bool = (_ai_state == AIState.ATTACKING)
		combat.step_combat(dt, flat_dir, wants_beam)

	if char_loader != null:
		var anim_state: int = MovementStateMachine.State.AIR if not is_on_floor() else (
			MovementStateMachine.State.SLIDE if _ai_slide_timer > 0.0 else MovementStateMachine.State.RUN
		)
		var boost_vis: bool = (_ai_state == AIState.RECOVERING or _ai_state == AIState.DODGING)
		char_loader.update_animation(dt, anim_state, velocity, 0.0, boost_vis)

	# Stuck detection & smooth recovery
	_update_stuck_recovery(dt, f_here)

	# Safety respawn onto track if knocked off the elevated highway
	if global_position.y < -15.0:
		var snap_f: Dictionary = spline.sample_track(track_distance)
		global_position = snap_f["pos"] + Vector3(0.0, 1.2, 0.0)
		velocity = Vector3.ZERO
		_enter_ai_state(AIState.RECOVERING, 0.85)


func _update_slide_capsule() -> void:
	if _capsule == null or _col_shape == null:
		return
	var target_h: float = 0.88 if _ai_slide_timer > 0.0 else 1.80
	if absf(_capsule.height - target_h) > 0.01:
		_capsule.height = target_h
		_col_shape.position.y = target_h * 0.5


func _trigger_ai_jump(jump_speed: float = 11.2) -> void:
	if _ai_jump_cooldown <= 0.0 and is_on_floor():
		_pending_jump_vel = jump_speed


func _scan_upcoming_obstacles(f_here: Dictionary) -> void:
	_has_obstacle_lane_override = false
	_door_speed_mult = 1.0

	var tree := get_tree()
	if tree == null:
		return
	var obstacles: Array = tree.get_nodes_in_group("track_obstacle")
	if obstacles.is_empty():
		return

	var fwd: Vector3 = f_here["forward"]
	var right: Vector3 = f_here["right"]
	var track_pos: Vector3 = f_here["pos"]
	var my_lat: float = (global_position - track_pos).dot(right)

	var closest_steer_dist: float = 999.0

	for obs_node in obstacles:
		var obs := obs_node as Node3D
		if obs == null or not is_instance_valid(obs):
			continue
		var to_obs: Vector3 = obs.global_position - global_position
		var ahead: float = to_obs.dot(fwd)
		if ahead < -1.5 or ahead > 20.0:
			continue
		# Ignore obstacles on a distant curve branch
		if to_obs.length_squared() > 484.0:
			continue

		var obs_lat: float = (obs.global_position - track_pos).dot(right)
		var lat_gap: float = absf(my_lat - obs_lat)

		# 1. Laser Gate -> slide underneath!
		if obs.is_in_group("obstacle_laser_gate"):
			if ahead > -0.5 and ahead < 8.5 and lat_gap < 7.8:
				_ai_slide_timer = maxf(_ai_slide_timer, 0.55)
			continue

		# 2. Mechanical Door -> steer to center gap and pace if closed
		if obs.is_in_group("obstacle_mechanical_door"):
			if ahead > 0.0 and ahead < 18.0:
				if ahead < closest_steer_dist:
					closest_steer_dist = ahead
					_obstacle_lane_override = clampf(my_lat, -2.4, 2.4)
					_has_obstacle_lane_override = true
				var door_open: bool = true
				if obs.has_method("is_open"):
					door_open = bool(obs.call("is_open"))
				if not door_open and ahead > 1.2 and ahead < 7.5:
					_door_speed_mult = 0.28
			continue

		# 3. Electric Floor & Collapsing Road -> jump over or steer around!
		if obs.is_in_group("obstacle_electric_floor") or obs.is_in_group("obstacle_collapsing_road"):
			if ahead > 0.2 and ahead < 7.8 and lat_gap < 4.2:
				_trigger_ai_jump(11.4)
			if ahead > 3.5 and ahead < 16.0 and lat_gap < 4.0 and ahead < closest_steer_dist:
				closest_steer_dist = ahead
				_obstacle_lane_override = -5.2 if obs_lat >= 0.0 else 5.2
				_has_obstacle_lane_override = true
			continue

		# 4. Cargo Container -> steer cleanly into the open lane (or vault if very close)
		if obs.is_in_group("obstacle_cargo_container"):
			if ahead > -0.5 and ahead < 16.5 and lat_gap < 4.0:
				if ahead < closest_steer_dist:
					closest_steer_dist = ahead
					_obstacle_lane_override = -5.0 if obs_lat >= 0.0 else 5.0
					_has_obstacle_lane_override = true
				if ahead < 4.0 and lat_gap < 2.6:
					_trigger_ai_jump(10.8)
			continue

		# 5. Rotating Blades, Crushing Pistons, Falling Structures -> steer to wider open flank
		if obs.is_in_group("obstacle_rotating_blades") or obs.is_in_group("obstacle_crushing_piston") or obs.is_in_group("obstacle_falling_structure"):
			if ahead > -0.5 and ahead < 16.0 and lat_gap < 4.6 and ahead < closest_steer_dist:
				closest_steer_dist = ahead
				_obstacle_lane_override = -5.2 if obs_lat >= 0.0 else 5.2
				_has_obstacle_lane_override = true
			continue


func _check_forward_whiskers(f_here: Dictionary) -> void:
	if _has_obstacle_lane_override:
		return
	var world := get_world_3d()
	if world == null:
		return
	var space := world.direct_space_state
	if space == null:
		return

	var fwd: Vector3 = f_here["forward"]
	var right: Vector3 = f_here["right"]
	var origin: Vector3 = global_position + Vector3(0.0, 0.95, 0.0)

	var q_center := PhysicsRayQueryParameters3D.create(origin, origin + fwd * 6.5, 1, [get_rid()])
	var hit_c: Dictionary = space.intersect_ray(q_center)
	if hit_c.is_empty():
		return

	# Something solid is directly ahead — probe left and right whiskers to pick clear lane
	var dir_left: Vector3 = (fwd - right * 0.42).normalized()
	var dir_right: Vector3 = (fwd + right * 0.42).normalized()
	var hit_l: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir_left * 6.0, 1, [get_rid()]))
	var hit_r: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(origin, origin + dir_right * 6.0, 1, [get_rid()]))

	var my_lat: float = (global_position - f_here["pos"]).dot(right)
	if hit_l.is_empty() and not hit_r.is_empty():
		_obstacle_lane_override = clampf(my_lat - 4.0, -5.6, 5.6)
		_has_obstacle_lane_override = true
	elif hit_r.is_empty() and not hit_l.is_empty():
		_obstacle_lane_override = clampf(my_lat + 4.0, -5.6, 5.6)
		_has_obstacle_lane_override = true
	else:
		_obstacle_lane_override = -4.8 if my_lat >= 0.0 else 4.8
		_has_obstacle_lane_override = true


func _update_stuck_recovery(dt: float, f_here: Dictionary) -> void:
	_stuck_check_accum += dt
	if _stuck_check_accum < 0.25:
		return
	var step_dt: float = _stuck_check_accum
	_stuck_check_accum = 0.0

	var delta_d: float = track_distance - _last_progress_dist
	# Handle spline wraparound
	if delta_d < -spline.loop_length * 0.5:
		delta_d += spline.loop_length
	elif delta_d > spline.loop_length * 0.5:
		delta_d -= spline.loop_length
	_last_progress_dist = track_distance

	if delta_d < 0.45 and _door_speed_mult > 0.5:
		_stuck_timer += step_dt
		if _stuck_timer >= 1.25 and not _stuck_hop_done:
			_stuck_hop_done = true
			var my_lat: float = (global_position - f_here["pos"]).dot(f_here["right"])
			_target_lane = -4.6 if my_lat >= 0.0 else 4.6
			_trigger_ai_jump(10.5)
			_enter_ai_state(AIState.RECOVERING, 0.9)
		elif _stuck_timer >= 2.6:
			# Smooth forward track nudge onto clear centerline so rival never stays wedged
			var recover_f: Dictionary = spline.sample_track(track_distance + 4.0)
			global_position = recover_f["pos"] + Vector3(0.0, 0.75, 0.0)
			velocity = recover_f["forward"] * (base_cruise_speed * 0.7)
			_current_lane = 0.0
			_target_lane = clampf(preferred_lane, -4.5, 4.5)
			_stuck_timer = 0.0
			_stuck_hop_done = false
			_enter_ai_state(AIState.RECOVERING, 0.85)
	else:
		_stuck_timer = maxf(0.0, _stuck_timer - step_dt * 1.5)
		if _stuck_timer <= 0.1:
			_stuck_hop_done = false


func _evaluate_reactive_ai(dt: float) -> void:
	if _state_timer > 0.0:
		_state_timer -= dt
		if _state_timer <= 0.0:
			match _ai_state:
				AIState.STAGGERED:
					_target_lane = clampf(preferred_lane, -4.8, 4.8)
					_enter_ai_state(AIState.RECOVERING, 0.85)
				AIState.TELEGRAPHING:
					_is_telegraphing_attack = false
					if combat != null:
						combat.set_telegraph_glow(false)
						if combat.locked_target != null and global_position.distance_to(combat.locked_target.global_position) < 4.0:
							combat.try_blade_slash(_get_facing_dir())
							_enter_ai_state(AIState.RACING, 0.0)
						else:
							_enter_ai_state(AIState.ATTACKING, 0.58)
					else:
						_enter_ai_state(AIState.RACING, 0.0)
				AIState.ATTACKING, AIState.DODGING, AIState.RECOVERING:
					_enter_ai_state(AIState.RACING, 0.0)
		return

	if combat == null:
		return

	# 1. React to incoming lock-on warning: Dodge laterally or pop Hex Shield!
	if combat.incoming_lock_warning_timer > 0.0:
		_lock_exposure_time += dt
		if _lock_exposure_time > 0.34:
			_lock_exposure_time = 0.0
			if combat.hp < 72.0 and combat.try_activate_shield():
				return
			if _dodge_cooldown <= 0.0:
				_trigger_lateral_dodge()
				return
	else:
		_lock_exposure_time = maxf(0.0, _lock_exposure_time - dt)

	# 2. Periodic natural lane weaving while racing
	if _rng.randf() < dt * 0.45:
		_target_lane = clampf(preferred_lane + _rng.randf_range(-2.8, 2.8), -5.6, 5.6)

	# 3. Initiate telegraphed attack when a rival or player is locked ahead
	if _attack_cooldown <= 0.0 and combat.locked_target != null and combat.energy >= 32.0:
		var d: float = global_position.distance_to(combat.locked_target.global_position)
		if d <= 16.5:
			_attack_cooldown = _rng.randf_range(3.6, 5.8)
			_is_telegraphing_attack = true
			combat.set_telegraph_glow(true)
			_enter_ai_state(AIState.TELEGRAPHING, 0.48)


func _trigger_lateral_dodge() -> void:
	_dodge_cooldown = 3.2
	var step_dir: float = -1.0 if _current_lane > 0.5 else (1.0 if _current_lane < -0.5 else (1.0 if _rng.randf() > 0.5 else -1.0))
	_target_lane = clampf(_current_lane + step_dir * 3.6, -5.8, 5.8)
	_enter_ai_state(AIState.DODGING, 0.32)


func _enter_ai_state(new_state: AIState, duration: float) -> void:
	_ai_state = new_state
	_state_timer = duration
	if new_state != AIState.TELEGRAPHING:
		_is_telegraphing_attack = false
		if combat != null:
			combat.set_telegraph_glow(false)


func notify_attack_pose(is_slash: bool) -> void:
	if char_loader != null:
		char_loader.trigger_attack_pose(is_slash)


func on_combat_damaged(_damage: float, knockback: Vector3) -> void:
	if char_loader != null:
		char_loader.trigger_hit_flinch()
	if combat != null and combat.hp < 65.0:
		combat.try_activate_shield()
	if knockback.length_squared() > 0.01:
		velocity += Vector3(knockback.x * 0.45, maxf(knockback.y, 1.8), knockback.z * 0.45)
		_knockback_vel = Vector3(knockback.x * 0.55, 0.0, knockback.z * 0.55)
		_enter_ai_state(AIState.STAGGERED, 0.34)


func receive_mystery_powerup(p_type: int, _banner_text: String) -> void:
	if combat == null:
		return
	match p_type:
		MysteryCrate.PowerUpType.SHIELD_DOME:
			combat.force_grant_shield(3.8)
		MysteryCrate.PowerUpType.SPEED_SURGE:
			_enter_ai_state(AIState.RECOVERING, 1.1)
		_:
			combat.energy = combat.max_energy


func collect_rift_coin(_value: int, en_bonus: float) -> void:
	if combat != null:
		combat.energy = minf(combat.max_energy, combat.energy + en_bonus)


func get_weapon_muzzle_pos() -> Vector3:
	return char_loader.get_weapon_muzzle_global_pos() if char_loader != null else (global_position + Vector3(0.3, 1.15, -0.3))


func get_torso_target_pos() -> Vector3:
	return char_loader.get_torso_target_global_pos() if char_loader != null else (global_position + Vector3(0.0, 1.15, 0.0))


func get_head_nameplate_pos() -> Vector3:
	return char_loader.get_head_nameplate_global_pos() if char_loader != null else (global_position + Vector3(0.0, 2.05, 0.0))


func _get_facing_dir() -> Vector3:
	return Vector3(-sin(_facing_yaw), 0.0, -cos(_facing_yaw)).normalized()
