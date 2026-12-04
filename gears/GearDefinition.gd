# Resource definition for each gear (res://gears/GearDefinition.gd)
class_name GearDefinition
extends Resource

@export var gear_type: GearType.Type = GearType.Type.NONE
@export var display_name: String = "None"
@export var transform_duration: float = 0.35
@export var neon_color: Color = Color(0.0, 0.9, 1.0, 1.0)
@export var blend_in_time: float = 0.12
@export var blend_out_time: float = 0.15
@export var anim_deploy_state: StringName = &"Idle"
@export var anim_loop_state: StringName = &"Idle"
