# Node Path: Player/MovementStateMachine
# Scene Tree: Test_CityBlock/Player/MovementStateMachine
class_name MovementStateMachine
extends Node

signal state_changed(from_state: int, to_state: int)
signal invalid_transition_rejected(from_state: int, to_state: int, reason: String)

enum State {
	IDLE,
	RUN,
	AIR,
	SLIDE,
	GRAPPLE,
	COMBAT,
	WALLRUN,
}

const STATE_NAMES: Dictionary = {
	State.IDLE: "IDLE",
	State.RUN: "RUN",
	State.AIR: "AIR",
	State.SLIDE: "SLIDE",
	State.GRAPPLE: "GRAPPLE",
	State.COMBAT: "COMBAT",
	State.WALLRUN: "WALLRUN",
}

const TRANSITIONS: Dictionary = {
	State.IDLE: [State.RUN, State.AIR, State.SLIDE, State.GRAPPLE, State.COMBAT],
	State.RUN: [State.IDLE, State.AIR, State.SLIDE, State.GRAPPLE, State.COMBAT, State.WALLRUN],
	State.AIR: [State.RUN, State.SLIDE, State.GRAPPLE, State.COMBAT, State.WALLRUN],
	State.SLIDE: [State.RUN, State.AIR, State.GRAPPLE, State.COMBAT],
	State.GRAPPLE: [State.AIR, State.RUN, State.COMBAT],
	State.COMBAT: [State.RUN, State.AIR, State.SLIDE, State.GRAPPLE],
	State.WALLRUN: [State.AIR, State.RUN, State.GRAPPLE],
}

@export_group("Ground Movement")
@export var top_speed: float = 12.0
@export var time_to_top_speed: float = 0.40
@export var decel_time_to_stop: float = 0.28
@export var turn_rate_deg: float = 900.0
@export var velocity_align_time: float = 0.10
@export var ground_friction_k: float = 6.0
@export var stop_tail_decel: float = 14.5
@export var stop_snap_speed: float = 0.25

@export_group("Air Movement")
@export var air_control_multiplier: float = 0.35
@export var air_friction: float = 0.0
@export var gravity: float = -28.0
@export var jump_velocity: float = 10.0
@export var terminal_velocity: float = -40.0

@export_group("Forgiveness Windows")
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.15
@export var gear_input_queue_time: float = 0.10
@export var slide_jump_buffer_time: float = 0.12

@export_group("Slide Feel")
@export var slide_entry_retention: float = 0.90
@export var slide_min_duration: float = 0.60
@export var slide_max_duration: float = 0.90
@export var slide_min_entry_speed: float = 6.0
@export var slide_friction_k: float = 1.5
@export var slide_slope_accel: float = 18.0
@export var slide_turn_scale: float = 0.25
@export var standing_collider_height: float = 1.8
@export var slide_collider_height: float = 0.9
@export var collider_lerp_time: float = 0.12

var current_state: State = State.IDLE
var previous_state: State = State.IDLE
var state_elapsed: float = 0.0

var coyote_timer: float = 0.0
var jump_buffer_timer: float = 0.0
var slide_jump_buffer_timer: float = 0.0
var invalid_transition_count: int = 0


func update_timers(dt: float, on_floor: bool) -> void:
	state_elapsed += dt
	if on_floor and current_state != State.AIR:
		coyote_timer = coyote_time
	else:
		coyote_timer = maxf(0.0, coyote_timer - dt)
	jump_buffer_timer = maxf(0.0, jump_buffer_timer - dt)
	slide_jump_buffer_timer = maxf(0.0, slide_jump_buffer_timer - dt)


func buffer_jump() -> void:
	jump_buffer_timer = jump_buffer_time
	if current_state == State.SLIDE:
		slide_jump_buffer_timer = slide_jump_buffer_time


func can_consume_jump() -> bool:
	return coyote_timer > 0.0 and (jump_buffer_timer > 0.0 or slide_jump_buffer_timer > 0.0)


func consume_jump() -> void:
	coyote_timer = 0.0
	jump_buffer_timer = 0.0
	slide_jump_buffer_timer = 0.0


func get_state_name(state: int = -1) -> String:
	var key: int = current_state if state < 0 else state
	return str(STATE_NAMES.get(key, "UNKNOWN"))


func can_transition(to_state: State, on_floor: bool, log_on_fail: bool = true) -> bool:
	if to_state == current_state:
		return false
	var allowed: Array = TRANSITIONS.get(current_state, [])
	if not allowed.has(to_state):
		if log_on_fail:
			_reject(to_state, "Not in TRANSITIONS[%s]" % get_state_name())
		return false
	if current_state == State.AIR and to_state == State.SLIDE and not on_floor:
		if log_on_fail:
			_reject(to_state, "AIR -> SLIDE requires ground contact")
		return false
	if to_state == State.WALLRUN:
		if log_on_fail:
			_reject(to_state, "WALLRUN physics deferred past Phase 1")
		return false
	return true


func try_transition(to_state: State, velocity: Vector3, on_floor: bool, log_on_fail: bool = true) -> Dictionary:
	if not can_transition(to_state, on_floor, log_on_fail):
		return {"changed": false, "velocity": velocity}
	var from_state: State = current_state
	var updated_vel: Vector3 = _apply_exit_velocity_rule(from_state, to_state, velocity)
	updated_vel = _apply_enter_velocity_rule(from_state, to_state, updated_vel)
	previous_state = from_state
	current_state = to_state
	state_elapsed = 0.0
	state_changed.emit(from_state, to_state)
	return {"changed": true, "velocity": updated_vel}


func compute_slide_duration(entry_speed: float) -> float:
	var t: float = clampf(entry_speed / maxf(top_speed, 0.01), 0.0, 1.0)
	return lerpf(slide_min_duration, slide_max_duration, t)


func _apply_exit_velocity_rule(from_state: State, to_state: State, vel: Vector3) -> Vector3:
	match from_state:
		State.SLIDE:
			if to_state == State.IDLE:
				# Spec: Exit into run or jump; never idle.
				return vel
			return vel
		_:
			return vel


func _apply_enter_velocity_rule(_from_state: State, to_state: State, vel: Vector3) -> Vector3:
	match to_state:
		State.IDLE:
			return Vector3(0.0, vel.y, 0.0)
		State.SLIDE:
			var horiz := Vector3(vel.x, 0.0, vel.z)
			var retained := horiz * clampf(slide_entry_retention, 0.85, 1.0)
			return Vector3(retained.x, vel.y, retained.z)
		State.AIR:
			return vel
		State.RUN:
			return vel
		_:
			return vel


func _reject(to_state: State, reason: String) -> void:
	invalid_transition_count += 1
	var msg := "Rejected transition %s -> %s: %s" % [get_state_name(), get_state_name(to_state), reason]
	push_warning(msg)
	invalid_transition_rejected.emit(current_state, to_state, reason)
