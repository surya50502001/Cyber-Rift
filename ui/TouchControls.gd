# Node Path: NeonDistrictArena/TouchControls (or Test_GearBlock/TouchControls)
# Scene Tree: NeonDistrictArena/TouchControls
class_name TouchControlsUI
extends CanvasLayer
## Full multi-touch mobile controller overlay for Cyber Rift:
## - Bottom-left analog neon virtual joystick (360° movement & sprint)
## - Right-side touch-drag camera look (independent finger tracking)
## - Bottom-right multi-touch action buttons (Jump, Slide, Boost, Grapple)
## - Mobile tap-to-restart button when a race completes

@export var player_path: NodePath = NodePath("../Player")
@export var race_manager_path: NodePath = NodePath("../RaceManager")
@export var pressed_scale: float = 1.12
@export var joystick_radius: float = 64.0
@export var joystick_deadzone: float = 0.12
@export var touch_look_sensitivity: float = 1.35

@onready var safe_area: MarginContainer = $SafeArea
@onready var btn_sprint: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnSprint
@onready var btn_jump: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnJump
@onready var btn_boost: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnBoost
@onready var btn_slide: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSlide
@onready var btn_skill: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSkill

var _player: PlayerController = null
var _race_manager: RaceManager = null

# Virtual joystick UI nodes (built dynamically so existing scene trees stay compatible)
var _joy_zone: Control = null
var _joy_base: Panel = null
var _joy_knob: Panel = null
var _joy_center: Vector2 = Vector2.ZERO
var _joy_finger_id: int = -1
var _joy_mouse_active: bool = false
var _joy_vector: Vector2 = Vector2.ZERO

# Multi-touch tracking (touch_mode prevents duplicate emulated-mouse firing)
var _touch_mode: bool = false
var _look_finger_id: int = -1
var _button_fingers: Dictionary = {}

# Mobile Race Again button
var _btn_restart: Button = null


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_race_manager = get_node_or_null(race_manager_path) as RaceManager

	_build_virtual_joystick()
	_build_restart_button()

	for btn: Button in [btn_sprint, btn_jump, btn_boost, btn_slide, btn_skill, _btn_restart]:
		if btn != null:
			_wire_desktop_mouse_signals(btn)

	if _race_manager != null:
		_race_manager.race_finished.connect(_on_race_finished)


func _build_virtual_joystick() -> void:
	_joy_zone = Control.new()
	_joy_zone.name = "VirtualJoystick"
	_joy_zone.custom_minimum_size = Vector2(180, 180)
	_joy_zone.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_joy_zone.size_flags_vertical = Control.SIZE_SHRINK_END
	_joy_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	safe_area.add_child(_joy_zone)

	_joy_base = Panel.new()
	_joy_base.name = "JoyBase"
	_joy_base.custom_minimum_size = Vector2(148, 148)
	_joy_base.size = Vector2(148, 148)
	_joy_base.position = Vector2(16, 16)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.04, 0.08, 0.18, 0.45)
	base_style.border_width_left = 3
	base_style.border_width_top = 3
	base_style.border_width_right = 3
	base_style.border_width_bottom = 3
	base_style.border_color = Color(0.10, 0.92, 1.0, 0.85)
	base_style.set_corner_radius_all(999)
	base_style.shadow_color = Color(0.0, 0.85, 1.0, 0.28)
	base_style.shadow_size = 10
	_joy_base.add_theme_stylebox_override("panel", base_style)
	_joy_zone.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.name = "JoyKnob"
	_joy_knob.custom_minimum_size = Vector2(58, 58)
	_joy_knob.size = Vector2(58, 58)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.18, 0.94, 1.0, 0.82)
	knob_style.border_width_left = 2
	knob_style.border_width_top = 2
	knob_style.border_width_right = 2
	knob_style.border_width_bottom = 2
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.95)
	knob_style.set_corner_radius_all(999)
	knob_style.shadow_color = Color(0.15, 0.95, 1.0, 0.5)
	knob_style.shadow_size = 8
	_joy_knob.add_theme_stylebox_override("panel", knob_style)
	_joy_base.add_child(_joy_knob)

	_reset_knob_visual()


func _build_restart_button() -> void:
	_btn_restart = Button.new()
	_btn_restart.name = "BtnMobileRestart"
	_btn_restart.text = "RACE AGAIN"
	_btn_restart.visible = false
	_btn_restart.focus_mode = Control.FOCUS_NONE
	_btn_restart.custom_minimum_size = Vector2(210, 56)
	_btn_restart.anchors_preset = Control.PRESET_CENTER
	_btn_restart.offset_left = -105.0
	_btn_restart.offset_right = 105.0
	_btn_restart.offset_top = 24.0
	_btn_restart.offset_bottom = 80.0
	_btn_restart.add_theme_font_size_override("font_size", 20)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.12, 0.06, 0.24, 0.90)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(1.0, 0.86, 0.24, 1.0)
	style.set_corner_radius_all(14)
	_btn_restart.add_theme_stylebox_override("normal", style)
	_btn_restart.add_theme_stylebox_override("hover", style)
	_btn_restart.add_theme_stylebox_override("pressed", style)
	add_child(_btn_restart)


func _on_race_finished(_elapsed: float, _credits: int) -> void:
	if _btn_restart != null:
		_btn_restart.visible = true


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_touch_mode = true
		_handle_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_touch_mode = true
		_handle_screen_drag(event as InputEventScreenDrag)
	elif not _touch_mode:
		if event is InputEventMouseButton:
			_handle_mouse_joy_button(event as InputEventMouseButton)
		elif event is InputEventMouseMotion and _joy_mouse_active:
			_update_joystick_from_pos((event as InputEventMouseMotion).position)


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if ev.pressed:
		var hit_btn: Button = _hit_test_action_button(ev.position)
		if hit_btn != null:
			_button_fingers[ev.index] = hit_btn
			_press_button(hit_btn)
			get_viewport().set_input_as_handled()
		elif _joy_finger_id == -1 and (_is_in_joystick_area(ev.position) or ev.position.x < vp_size.x * 0.44):
			_joy_finger_id = ev.index
			_joy_center = _get_joy_global_center()
			_update_joystick_from_pos(ev.position)
			get_viewport().set_input_as_handled()
		elif _look_finger_id == -1:
			_look_finger_id = ev.index
	else:
		if _button_fingers.has(ev.index):
			var released_btn: Button = _button_fingers[ev.index] as Button
			_button_fingers.erase(ev.index)
			if released_btn != null:
				_release_button(released_btn)
		if ev.index == _joy_finger_id:
			_joy_finger_id = -1
			_clear_joystick()
		if ev.index == _look_finger_id:
			_look_finger_id = -1


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _joy_finger_id:
		_update_joystick_from_pos(ev.position)
	elif ev.index == _look_finger_id and _player != null and _player.camera_rig != null:
		_player.camera_rig.add_look_delta_mouse(ev.relative * touch_look_sensitivity)


func _handle_mouse_joy_button(ev: InputEventMouseButton) -> void:
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if ev.pressed and _is_in_joystick_area(ev.position):
		_joy_mouse_active = true
		_joy_center = _get_joy_global_center()
		_update_joystick_from_pos(ev.position)
		get_viewport().set_input_as_handled()
	elif not ev.pressed and _joy_mouse_active:
		_joy_mouse_active = false
		_clear_joystick()


func _hit_test_action_button(screen_pos: Vector2) -> Button:
	for btn: Button in [_btn_restart, btn_jump, btn_slide, btn_boost, btn_sprint, btn_skill]:
		if btn != null and btn.visible and btn.get_global_rect().grow(10.0).has_point(screen_pos):
			return btn
	return null


func _is_in_joystick_area(screen_pos: Vector2) -> bool:
	if _joy_zone == null:
		return false
	return _joy_zone.get_global_rect().grow(24.0).has_point(screen_pos)


func _get_joy_global_center() -> Vector2:
	if _joy_base == null:
		return Vector2(96.0, 620.0)
	return _joy_base.get_global_rect().get_center()


func _update_joystick_from_pos(screen_pos: Vector2) -> void:
	var delta: Vector2 = screen_pos - _joy_center
	var dist: float = delta.length()
	var clamped: Vector2 = delta if dist <= joystick_radius else delta.normalized() * joystick_radius
	var norm: Vector2 = clamped / maxf(joystick_radius, 1.0)
	if norm.length() < joystick_deadzone:
		_joy_vector = Vector2.ZERO
	else:
		_joy_vector = norm

	if _joy_knob != null and _joy_base != null:
		var base_half: Vector2 = _joy_base.size * 0.5
		var knob_half: Vector2 = _joy_knob.size * 0.5
		_joy_knob.position = base_half - knob_half + clamped

	if _player != null and _player.has_method("set_touch_move"):
		_player.set_touch_move(_joy_vector)


func _clear_joystick() -> void:
	_joy_vector = Vector2.ZERO
	_reset_knob_visual()
	if _player != null and _player.has_method("set_touch_move"):
		_player.set_touch_move(Vector2.ZERO)


func _reset_knob_visual() -> void:
	if _joy_knob != null and _joy_base != null:
		_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5


func _wire_desktop_mouse_signals(btn: Button) -> void:
	btn.pivot_offset = btn.custom_minimum_size * 0.5
	btn.button_down.connect(func() -> void:
		if _touch_mode:
			return
		_press_button(btn)
	)
	btn.button_up.connect(func() -> void:
		if _touch_mode:
			return
		_release_button(btn)
	)


func _press_button(btn: Button) -> void:
	btn.scale = Vector2(pressed_scale, pressed_scale)
	btn.modulate = Color(1.3, 1.35, 1.4, 1.0)
	if btn == _btn_restart:
		get_tree().reload_current_scene()
	elif btn == btn_jump:
		if _player != null and _player.has_method("trigger_touch_jump"):
			_player.trigger_touch_jump()
		else:
			Input.action_press("jump")
	elif btn == btn_slide:
		if _player != null and _player.has_method("set_touch_slide"):
			_player.set_touch_slide(true)
		else:
			Input.action_press("slide")
	elif btn == btn_sprint or btn == btn_boost:
		if _player != null:
			_player.gear.request_gear(GearType.Type.BOOST, true)
	elif btn == btn_skill:
		if _player != null:
			_player.gear.request_gear(GearType.Type.GRAPPLE, true)


func _release_button(btn: Button) -> void:
	btn.scale = Vector2.ONE
	btn.modulate = Color.WHITE
	if btn == btn_jump:
		Input.action_release("jump")
	elif btn == btn_slide:
		if _player != null and _player.has_method("set_touch_slide"):
			_player.set_touch_slide(false)
		Input.action_release("slide")
