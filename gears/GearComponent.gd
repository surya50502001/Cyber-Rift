# Node Path: Player/GearComponent
# Scene Tree: Test_GearBlock/Player/GearComponent
class_name GearComponent
extends Node

signal gear_transform_started(gear_type: int)
signal gear_transform_completed(gear_type: int)
signal gear_behavior_activated(gear_type: int)
signal gear_deactivated(gear_type: int)

# Phase 1 enum alias kept so Phase1Verification.gd runs without edits
const Gear = GearType.Type
const FALLBACK_DURATIONS: Dictionary = {
	GearType.Type.BOOST: 0.35,
	GearType.Type.JUMP: 0.30,
	GearType.Type.COMBAT: 0.40,
	GearType.Type.GRAPPLE: 0.45,
}

@export_group("Gear Architecture")
@export var boost_def: GearDefinition = preload("res://gears/defs/boost.tres")
@export var anim_tree_path: NodePath = NodePath("../AnimationTree")
@export var gear_input_queue_time: float = 0.10
@export var blend_in_time: float = 0.12
@export var blend_out_time: float = 0.15
@export var assert_two_phase_rule: bool = true

@onready var gear_boost: GearBoost = $GearBoost

var current_gear: GearType.Type = GearType.Type.NONE
var previous_gear: GearType.Type = GearType.Type.NONE
var transform_timer: float = 0.0
var behavior_active: bool = false
var is_transforming: bool = false

var queued_gear: GearType.Type = GearType.Type.NONE
var queue_timer: float = 0.0
var two_phase_violation_count: int = 0

var _defs: Dictionary = {}
var _anim_tree: AnimationTree = null
var _playback: AnimationNodeStateMachinePlayback = null
var _armed_this_tick: bool = false


func _ready() -> void:
	_defs[GearType.Type.BOOST] = boost_def
	_anim_tree = get_node_or_null(anim_tree_path) as AnimationTree
	if _anim_tree != null:
		_anim_tree.active = true
		_playback = _anim_tree.get("parameters/playback") as AnimationNodeStateMachinePlayback
		_apply_anim_blend_times()


func request_gear(gear_type: int, toggle_if_active: bool = false) -> void:
	if gear_type == GearType.Type.NONE:
		deactivate_gear()
		return
	if gear_type == current_gear:
		if behavior_active and toggle_if_active:
			deactivate_gear()
		return
	if is_transforming:
		queued_gear = gear_type as GearType.Type
		queue_timer = gear_input_queue_time
		return
	_begin_transform(gear_type as GearType.Type)


func deactivate_gear() -> void:
	_notify_boost_deactivated()
	var old_gear: GearType.Type = current_gear
	previous_gear = current_gear
	current_gear = GearType.Type.NONE
	transform_timer = 0.0
	is_transforming = false
	behavior_active = false
	_travel_anim(&"Idle")
	if old_gear != GearType.Type.NONE:
		gear_deactivated.emit(old_gear)


func clear_gear() -> void:
	deactivate_gear()
	queued_gear = GearType.Type.NONE
	queue_timer = 0.0


func update_gear(dt: float) -> void:
	_armed_this_tick = false
	if queue_timer > 0.0:
		queue_timer = maxf(0.0, queue_timer - dt)
		if queue_timer == 0.0:
			queued_gear = GearType.Type.NONE

	if is_transforming:
		transform_timer -= dt
		if transform_timer <= 0.0:
			transform_timer = 0.0
			is_transforming = false
			behavior_active = (current_gear != GearType.Type.NONE)
			_armed_this_tick = behavior_active
			gear_transform_completed.emit(current_gear)
			if behavior_active:
				_activate_behavior(current_gear)
				gear_behavior_activated.emit(current_gear)

	if not is_transforming and queued_gear != GearType.Type.NONE:
		var next_gear: GearType.Type = queued_gear
		queued_gear = GearType.Type.NONE
		queue_timer = 0.0
		_begin_transform(next_gear)


func apply_active_behavior(body: CharacterBody3D, forward_dir: Vector3, base_top_speed: float, dt: float) -> void:
	if is_transforming:
		# Mandatory two-phase guard: velocity untouched while transform_timer > 0.
		if assert_two_phase_rule and behavior_active:
			two_phase_violation_count += 1
			assert(false, "Two-phase violation: behavior_active true during transform")
		return
	if not behavior_active or _armed_this_tick:
		return
	if current_gear == GearType.Type.BOOST:
		gear_boost.apply_physics(body, forward_dir, base_top_speed, dt)


func get_effective_top_speed(base_top_speed: float, dt: float) -> float:
	if current_gear == GearType.Type.BOOST and behavior_active:
		return base_top_speed * gear_boost.top_speed_multiplier
	return gear_boost.step_decel_cap(base_top_speed, dt)


func is_boost_behavior_active() -> bool:
	return current_gear == GearType.Type.BOOST and behavior_active and not is_transforming

func is_boost_visual_active() -> bool:
	return current_gear == GearType.Type.BOOST and (is_transforming or behavior_active)

func get_gear_name(gear_type: int = -1) -> String:
	return GearType.get_label(current_gear if gear_type < 0 else gear_type)

func get_phase_label() -> String:
	if current_gear == GearType.Type.NONE:
		return "IDLE"
	return ("TRANSFORM (%.2fs)" % transform_timer) if is_transforming else ("BEHAVIOR" if behavior_active else "ARMED")

func get_boost_tier_label(horiz_speed: float, base_top_speed: float) -> String:
	return gear_boost.get_tier_label(horiz_speed, base_top_speed, is_boost_behavior_active())


func _begin_transform(gear_type: GearType.Type) -> void:
	if gear_type != GearType.Type.BOOST:
		_notify_boost_deactivated()
	previous_gear = current_gear
	current_gear = gear_type
	behavior_active = false
	var def: GearDefinition = _defs.get(gear_type, null)
	var duration: float = def.transform_duration if def != null else float(FALLBACK_DURATIONS.get(gear_type, 0.0))
	is_transforming = duration > 0.0
	transform_timer = maxf(0.0, duration)
	if gear_type == GearType.Type.BOOST:
		gear_boost.on_transform_started()
	_travel_anim(def.anim_deploy_state if def != null else &"Idle")
	gear_transform_started.emit(gear_type)


func _notify_boost_deactivated() -> void:
	if current_gear != GearType.Type.BOOST:
		return
	var owner_body := get_parent() as CharacterBody3D
	var horiz_spd: float = Vector3(owner_body.velocity.x, 0.0, owner_body.velocity.z).length() if owner_body else 0.0
	gear_boost.on_deactivated(horiz_spd, _get_base_top_speed(owner_body))


func _activate_behavior(gear_type: GearType.Type) -> void:
	var def: GearDefinition = _defs.get(gear_type, null)
	if gear_type == GearType.Type.BOOST:
		gear_boost.on_behavior_activated()
	_travel_anim(def.anim_loop_state if def != null else &"Idle")

func _travel_anim(state_name: StringName) -> void:
	if _playback != null:
		_playback.travel(state_name)

func _apply_anim_blend_times() -> void:
	var sm_root := _anim_tree.tree_root as AnimationNodeStateMachine
	if sm_root == null:
		return
	for idx in sm_root.get_transition_count():
		var trans: AnimationNodeStateMachineTransition = sm_root.get_transition(idx)
		trans.xfade_time = blend_out_time if sm_root.get_transition_to(idx) == &"Idle" else blend_in_time

func _get_base_top_speed(owner_body: CharacterBody3D) -> float:
	if owner_body != null and owner_body.has_node("MovementStateMachine"):
		return (owner_body.get_node("MovementStateMachine") as MovementStateMachine).top_speed
	return 12.0
