class_name AIRivalController
extends CharacterBody3D
## Reactive AI Rival Cyborg Runner (Addition #2):
## - Follows TrackSpline with dynamic lane weaving & rubber-band pacing
## - Dodges laterally when locked-on or taking fire
## - Activates Hex Energy Shield under pressure
## - Telegraphs attacks (0.48s glowing charge) before firing Plasma Beam or Blade Slash
## - Plays stagger reaction on knockback and fires a recovery thruster surge back onto track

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


func _ready() -> void:
	_rng.randomize()
	add_to_group("combat_racer")
	collision_layer = 2
	collision_mask = 1
	floor_max_angle = 0.87

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.40
	cap.height = 1.80
	col.shape = cap
	col.position.y = 0.90
	add_child(col)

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


func _physics_process(dt: float) -> void:
	if spline == null or dt <= 0.0:
		return

	if _dodge_cooldown > 0.0:
		_dodge_cooldown = maxf(0.0, _dodge_cooldown - dt)
	if _attack_cooldown > 0.0:
		_attack_cooldown = maxf(0.0, _attack_cooldown - dt)

	if controls_locked:
		velocity = Vector3(0.0, velocity.y - 28.0 * dt if not is_on_floor() else -0.2, 0.0)
		move_and_slide()
		if char_loader != null:
			char_loader.update_animation(dt, MovementStateMachine.State.IDLE, Vector3.ZERO, 0.0, false)
		return

	_evaluate_reactive_ai(dt)

	# Compute spline navigation target slightly ahead on circuit
	track_distance = spline.get_closest_offset(global_position)
	var look_ahead_d: float = track_distance + 5.5
	var f_ahead: Dictionary = spline.sample_track(look_ahead_d)

	var lane_lerp_rate: float = 9.5 if _ai_state == AIState.DODGING else (5.5 if _ai_state == AIState.RECOVERING else 3.2)
	_current_lane = lerpf(_current_lane, _target_lane, clampf(lane_lerp_rate * dt, 0.0, 1.0))
	var desired_pt: Vector3 = f_ahead["pos"] + f_ahead["right"] * _current_lane

	var to_desired: Vector3 = desired_pt - global_position
	var flat_dir := Vector3(to_desired.x, 0.0, to_desired.z)
	if flat_dir.length_squared() > 0.001:
		flat_dir = flat_dir.normalized()
	else:
		flat_dir = f_ahead["forward"]

	var speed_mult: float = combat.get_speed_multiplier() if combat != null else 1.0
	if _ai_state == AIState.RECOVERING:
		speed_mult *= 1.24 # Post-hit recovery thruster surge!
	elif _ai_state == AIState.DODGING:
		speed_mult *= 1.15
	elif _ai_state == AIState.STAGGERED:
		speed_mult *= 0.45

	var target_spd: float = base_cruise_speed * speed_mult
	var horiz_vel := Vector3(velocity.x, 0.0, velocity.z)
	if _ai_state == AIState.STAGGERED:
		horiz_vel = horiz_vel.move_toward(flat_dir * target_spd, 14.0 * dt)
	else:
		horiz_vel = horiz_vel.move_toward(flat_dir * target_spd, 28.0 * dt)

	var vy: float = velocity.y
	if not is_on_floor():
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
		var anim_state: int = MovementStateMachine.State.AIR if not is_on_floor() else MovementStateMachine.State.RUN
		var boost_vis: bool = (_ai_state == AIState.RECOVERING or _ai_state == AIState.DODGING)
		char_loader.update_animation(dt, anim_state, velocity, 0.0, boost_vis)

	# Safety respawn onto track if knocked off the elevated highway
	if global_position.y < -15.0:
		var snap_f: Dictionary = spline.sample_track(track_distance)
		global_position = snap_f["pos"] + Vector3(0.0, 1.2, 0.0)
		velocity = Vector3.ZERO
		_enter_ai_state(AIState.RECOVERING, 0.85)


func _evaluate_reactive_ai(dt: float) -> void:
	if _state_timer > 0.0:
		_state_timer -= dt
		if _state_timer <= 0.0:
			match _ai_state:
				AIState.STAGGERED:
					# Automatically fire post-hit recovery thruster back onto ideal lane!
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

