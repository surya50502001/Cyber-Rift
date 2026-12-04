# Node Path: Player/GearComponent
# Scene Tree: Test_CityBlock/Player/GearComponent
class_name GearComponent
extends Node

signal gear_transform_started(gear: int)
signal gear_behavior_activated(gear: int)

enum Gear {
	NONE,
	BOOST,
	GRAPPLE,
	JUMP,
	COMBAT,
}

const GEAR_NAMES: Dictionary = {
	Gear.NONE: "NONE",
	Gear.BOOST: "BOOST",
	Gear.GRAPPLE: "GRAPPLE",
	Gear.JUMP: "JUMP",
	Gear.COMBAT: "COMBAT",
}

@export_group("Gear Transform Timings")
@export var boost_transform_time: float = 0.35
@export var grapple_transform_time: float = 0.45
@export var jump_transform_time: float = 0.30
@export var combat_transform_time: float = 0.40
@export var blend_in_time: float = 0.12
@export var blend_out_time: float = 0.15
@export var gear_input_queue_time: float = 0.10

@export_group("Phase 1 Boost-Lite Stub")
@export var enable_phase1_boost_lite: bool = true
@export var boost_top_speed_multiplier: float = 1.4
@export var boost_forward_accel: float = 36.0

var active_gear: Gear = Gear.NONE
var queued_gear: Gear = Gear.NONE
var queue_timer: float = 0.0
var is_transforming: bool = false
var transform_timer: float = 0.0
var behavior_active: bool = false


func update_gear(dt: float) -> void:
	if queue_timer > 0.0:
		queue_timer = maxf(0.0, queue_timer - dt)
		if queue_timer == 0.0:
			queued_gear = Gear.NONE

	if is_transforming:
		transform_timer -= dt
		if transform_timer <= 0.0:
			transform_timer = 0.0
			is_transforming = false
			behavior_active = (active_gear != Gear.NONE)
			if behavior_active:
				gear_behavior_activated.emit(active_gear)

	if not is_transforming and queued_gear != Gear.NONE:
		var next_gear: Gear = queued_gear
		queued_gear = Gear.NONE
		queue_timer = 0.0
		_begin_transform(next_gear)


func request_gear(gear: Gear) -> void:
	if gear == active_gear and (is_transforming or behavior_active):
		return
	if is_transforming:
		# Queue during transformation using the 0.10s gear input queue window.
		queued_gear = gear
		queue_timer = gear_input_queue_time
		return
	_begin_transform(gear)


func clear_gear() -> void:
	active_gear = Gear.NONE
	queued_gear = Gear.NONE
	queue_timer = 0.0
	is_transforming = false
	transform_timer = 0.0
	behavior_active = false


func is_boost_behavior_active() -> bool:
	return enable_phase1_boost_lite and active_gear == Gear.BOOST and behavior_active and not is_transforming


func is_boost_visual_active() -> bool:
	return active_gear == Gear.BOOST and (is_transforming or behavior_active)


func get_gear_name(gear: int = -1) -> String:
	var key: int = active_gear if gear < 0 else gear
	return str(GEAR_NAMES.get(key, "UNKNOWN"))


func get_phase_label() -> String:
	if active_gear == Gear.NONE:
		return "IDLE"
	if is_transforming:
		return "TRANSFORM (%.2fs)" % transform_timer
	if behavior_active:
		return "BEHAVIOR"
	return "ARMED"


func _begin_transform(gear: Gear) -> void:
	active_gear = gear
	behavior_active = false
	var duration: float = _get_transform_duration(gear)
	if duration <= 0.0:
		is_transforming = false
		transform_timer = 0.0
		behavior_active = (gear != Gear.NONE)
		if behavior_active:
			gear_behavior_activated.emit(gear)
		return
	is_transforming = true
	transform_timer = duration
	gear_transform_started.emit(gear)


func _get_transform_duration(gear: Gear) -> float:
	match gear:
		Gear.BOOST:
			return boost_transform_time
		Gear.GRAPPLE:
			return grapple_transform_time
		Gear.JUMP:
			return jump_transform_time
		Gear.COMBAT:
			return combat_transform_time
		_:
			return 0.0
