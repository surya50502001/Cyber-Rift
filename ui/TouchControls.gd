# Node Path: Test_GearBlock/TouchControls
# Scene Tree: Test_GearBlock/TouchControls
class_name TouchControlsUI
extends CanvasLayer

@export var player_path: NodePath = NodePath("../Player")
@export var pressed_scale: float = 1.12

@onready var btn_sprint: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnSprint
@onready var btn_jump: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnJump
@onready var btn_boost: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnBoost
@onready var btn_slide: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSlide
@onready var btn_skill: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSkill

var _player: PlayerController = null


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_wire_action_button(btn_jump, "jump")
	_wire_action_button(btn_slide, "slide")
	_wire_gear_button(btn_sprint, GearType.Type.BOOST)
	_wire_gear_button(btn_boost, GearType.Type.BOOST)
	_wire_gear_button(btn_skill, GearType.Type.GRAPPLE)


func _wire_action_button(btn: Button, action_name: String) -> void:
	btn.pivot_offset = btn.custom_minimum_size * 0.5
	btn.button_down.connect(func() -> void:
		btn.scale = Vector2(pressed_scale, pressed_scale)
		btn.modulate = Color(1.3, 1.35, 1.4, 1.0)
		Input.action_press(action_name)
	)
	btn.button_up.connect(func() -> void:
		btn.scale = Vector2.ONE
		btn.modulate = Color.WHITE
		Input.action_release(action_name)
	)


func _wire_gear_button(btn: Button, gear_type: GearType.Type) -> void:
	btn.pivot_offset = btn.custom_minimum_size * 0.5
	btn.button_down.connect(func() -> void:
		btn.scale = Vector2(pressed_scale, pressed_scale)
		btn.modulate = Color(1.3, 1.35, 1.4, 1.0)
		if _player != null:
			_player.gear.request_gear(gear_type, true)
	)
	btn.button_up.connect(func() -> void:
		btn.scale = Vector2.ONE
		btn.modulate = Color.WHITE
	)
