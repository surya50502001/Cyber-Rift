# Node Path: NeonDistrictCircuit/TouchControls (or Test_GearBlock/TouchControls)
# Scene Tree: NeonDistrictCircuit/TouchControls
class_name TouchControlsUI
extends CanvasLayer
## Reference Image 2 Multi-Touch & Desktop Ability Arc + Virtual Joystick + Cooldown Feedback:
## - Bottom-Left: Translucent circular Virtual Joystick + live frame-time ms pill
## - Bottom-Right: Glossy circular ability buttons (Q Blade, E Shield, F EMP [charges], Space Jump, C Slide, LMB Beam)
##   with live cooldown countdowns, radial/dim cooldown state, and simultaneous multi-touch finger tracking.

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

# Virtual joystick UI nodes
var _joy_zone: Control = null
var _joy_base: Panel = null
var _joy_knob: Panel = null
var _perf_pill_label: Label = null
var _joy_center: Vector2 = Vector2.ZERO
var _joy_finger_id: int = -1
var _joy_mouse_active: bool = false
var _joy_vector: Vector2 = Vector2.ZERO

# Extra Battle Race buttons matching Reference Image 2 (Shield E, EMP F, Primary Beam LMB)
var _btn_shield: Button = null
var _btn_emp: Button = null
var _btn_restart: Button = null

# Multi-touch tracking
var _touch_mode: bool = false
var _look_finger_id: int = -1
var _button_fingers: Dictionary = {}
var _all_buttons: Array[Button] = []


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_race_manager = get_node_or_null(race_manager_path) as RaceManager

	_build_virtual_joystick_and_ping_pill()
	_upgrade_action_cluster_to_battle_race()
	_build_restart_button()

	_all_buttons = [_btn_restart, btn_jump, btn_slide, btn_boost, btn_sprint, btn_skill, _btn_shield, _btn_emp]
	for btn: Button in _all_buttons:
		if btn != null:
			_wire_desktop_mouse_signals(btn)

	if _race_manager != null:
		_race_manager.race_finished.connect(_on_race_finished)


func _upgrade_action_cluster_to_battle_race() -> void:
	# Relabel & style existing buttons to match Reference Image 2 ability arc + keybind badges:
	# btn_skill -> Q BLADE (Gold)
	# _btn_shield -> E SHIELD (Cyan)
	# _btn_emp -> F EMP x2 (Orange)
	# btn_jump -> SPACE JUMP (Cyan)
	# btn_slide -> C SLIDE (Teal)
	# btn_sprint -> SHIFT BOOST (Violet)
	# btn_boost -> LMB PLASMA (Large Primary Cyan-Blue)
	btn_skill.text = "BLADE\n[Q]"
	btn_skill.add_theme_stylebox_override("normal", _make_circle_btn_style(Color(0.22, 0.16, 0.04, 0.82), Color(1.0, 0.78, 0.18, 0.95)))
	btn_jump.text = "JUMP\n[Space]"
	btn_jump.custom_minimum_size = Vector2(68, 68)
	btn_slide.text = "SLIDE\n[C]"
	btn_sprint.text = "BOOST\n[Shift]"
	btn_boost.text = "PLASMA\n[LMB]"
	btn_boost.custom_minimum_size = Vector2(84, 84)
	btn_boost.add_theme_stylebox_override("normal", _make_circle_btn_style(Color(0.05, 0.14, 0.28, 0.88), Color(0.18, 0.94, 1.0, 1.0)))

	var top_row: HBoxContainer = $SafeArea/BottomRight/ActionCluster/TopRow
	_btn_shield = _create_arc_button("SHIELD\n[E]", Vector2(66, 66), Color(0.04, 0.18, 0.26, 0.85), Color(0.12, 0.94, 1.0, 0.98))
	top_row.add_child(_btn_shield)
	top_row.move_child(_btn_shield, 0)

	_btn_emp = _create_arc_button("EMP (2)\n[F]", Vector2(64, 64), Color(0.24, 0.11, 0.04, 0.85), Color(1.0, 0.56, 0.16, 0.96))
	top_row.add_child(_btn_emp)
	top_row.move_child(_btn_emp, 1)


func _create_arc_button(txt: String, min_sz: Vector2, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 11)
	var st := _make_circle_btn_style(bg, border)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	return b


func _make_circle_btn_style(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = border
	s.set_corner_radius_all(999)
	s.shadow_color = Color(border.r, border.g, border.b, 0.35)
	s.shadow_size = 7
	return s


func _build_virtual_joystick_and_ping_pill() -> void:
	var bl_vbox := VBoxContainer.new()
	bl_vbox.name = "BottomLeftCluster"
	bl_vbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bl_vbox.size_flags_vertical = Control.SIZE_SHRINK_END
	bl_vbox.add_theme_constant_override("separation", 6)
	bl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_area.add_child(bl_vbox)

	_joy_zone = Control.new()
	_joy_zone.name = "VirtualJoystick"
	_joy_zone.custom_minimum_size = Vector2(172, 172)
	_joy_zone.mouse_filter = Control.MOUSE_FILTER_STOP
	bl_vbox.add_child(_joy_zone)

	_joy_base = Panel.new()
	_joy_base.name = "JoyBase"
	_joy_base.custom_minimum_size = Vector2(144, 144)
	_joy_base.size = Vector2(144, 144)
	_joy_base.position = Vector2(14, 14)
	_joy_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base_style := StyleBoxFlat.new()
	base_style.bg_color = Color(0.06, 0.08, 0.16, 0.36)
	base_style.border_width_left = 2
	base_style.border_width_top = 2
	base_style.border_width_right = 2
	base_style.border_width_bottom = 2
	base_style.border_color = Color(0.75, 0.86, 1.0, 0.55)
	base_style.set_corner_radius_all(999)
	_joy_base.add_theme_stylebox_override("panel", base_style)
	_joy_zone.add_child(_joy_base)

	_joy_knob = Panel.new()
	_joy_knob.name = "JoyKnob"
	_joy_knob.custom_minimum_size = Vector2(56, 56)
	_joy_knob.size = Vector2(56, 56)
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var knob_style := StyleBoxFlat.new()
	knob_style.bg_color = Color(0.65, 0.76, 0.92, 0.55)
	knob_style.border_width_left = 2
	knob_style.border_width_top = 2
	knob_style.border_width_right = 2
	knob_style.border_width_bottom = 2
	knob_style.border_color = Color(1.0, 1.0, 1.0, 0.78)
	knob_style.set_corner_radius_all(999)
	_joy_knob.add_theme_stylebox_override("panel", knob_style)
	_joy_base.add_child(_joy_knob)

	# Bottom-Left frame-time / FPS pill matching "48 ms" pill in Reference Image 2
	_perf_pill_label = Label.new()
	_perf_pill_label.text = "  ● 16.7 ms"
	_perf_pill_label.add_theme_font_size_override("font_size", 12)
	_perf_pill_label.add_theme_color_override("font_color", Color(0.38, 0.98, 0.62, 0.92))
	bl_vbox.add_child(_perf_pill_label)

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
	style.bg_color = Color(0.12, 0.06, 0.24, 0.92)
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


func _process(dt: float) -> void:
	if _perf_pill_label != null and dt > 0.0:
		var ms: float = dt * 1000.0
		var fps: int = Engine.get_frames_per_second()
		_perf_pill_label.text = "  ● %.1f ms  (%d FPS)" % [ms, fps]

	# Live Ability Cooldown & Energy Dim Feedback (Addition #5!)
	if _player == null or _player.combat == null:
		return
	var cc: CombatController = _player.combat

	if btn_skill != null:
		if cc.blade_cd > 0.01:
			btn_skill.text = "%.1fs\n[Q]" % cc.blade_cd
			btn_skill.modulate = Color(0.55, 0.55, 0.62, 0.85)
		else:
			btn_skill.text = "BLADE\n[Q]"
			btn_skill.modulate = Color.WHITE if cc.energy >= 16.0 else Color(0.6, 0.6, 0.7, 0.8)

	if _btn_shield != null:
		if cc.shield_active_timer > 0.01:
			_btn_shield.text = "ACTIVE\n%.1fs" % cc.shield_active_timer
			_btn_shield.modulate = Color(1.35, 1.45, 1.5, 1.0)
		elif cc.shield_cd > 0.01:
			_btn_shield.text = "%.1fs\n[E]" % cc.shield_cd
			_btn_shield.modulate = Color(0.52, 0.55, 0.62, 0.85)
		else:
			_btn_shield.text = "SHIELD\n[E]"
			_btn_shield.modulate = Color.WHITE if cc.energy >= 20.0 else Color(0.6, 0.6, 0.7, 0.8)

	if _btn_emp != null:
		if cc.emp_cd > 0.01:
			_btn_emp.text = "%.1fs\n[F]" % cc.emp_cd
			_btn_emp.modulate = Color(0.55, 0.55, 0.6, 0.85)
		else:
			_btn_emp.text = "EMP (%d)\n[F]" % cc.emp_charges
			_btn_emp.modulate = Color.WHITE if cc.emp_charges > 0 else Color(0.45, 0.45, 0.5, 0.7)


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
		elif _joy_finger_id == -1 and (_is_in_joystick_area(ev.position) or ev.position.x < vp_size.x * 0.42):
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
	for btn: Button in _all_buttons:
		if btn != null and btn.visible and btn.get_global_rect().grow(8.0).has_point(screen_pos):
			return btn
	return null


func _is_in_joystick_area(screen_pos: Vector2) -> bool:
	if _joy_zone == null:
		return false
	return _joy_zone.get_global_rect().grow(22.0).has_point(screen_pos)


func _get_joy_global_center() -> Vector2:
	if _joy_base == null:
		return Vector2(96.0, 620.0)
	return _joy_base.get_global_rect().get_center()


func _update_joystick_from_pos(screen_pos: Vector2) -> void:
	var delta: Vector2 = screen_pos - _joy_center
	var dist: float = delta.length()
	var clamped: Vector2 = delta if dist <= joystick_radius else delta.normalized() * joystick_radius
	var norm: Vector2 = clamped / maxf(joystick_radius, 1.0)
	_joy_vector = Vector2.ZERO if norm.length() < joystick_deadzone else norm

	if _joy_knob != null and _joy_base != null:
		_joy_knob.position = (_joy_base.size - _joy_knob.size) * 0.5 + clamped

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
	if btn == _btn_restart:
		get_tree().reload_current_scene()
	elif btn == btn_jump:
		if _player != null:
			_player.trigger_touch_jump()
	elif btn == btn_slide:
		if _player != null:
			_player.set_touch_slide(true)
	elif btn == btn_sprint:
		if _player != null:
			_player.gear.request_gear(GearType.Type.BOOST, true)
	elif btn == btn_boost:
		if _player != null:
			_player.set_touch_beam(true)
	elif btn == btn_skill:
		if _player != null:
			_player.trigger_combat_ability("blade")
	elif btn == _btn_shield:
		if _player != null:
			_player.trigger_combat_ability("shield")
	elif btn == _btn_emp:
		if _player != null:
			_player.trigger_combat_ability("emp")


func _release_button(btn: Button) -> void:
	btn.scale = Vector2.ONE
	if btn == btn_slide and _player != null:
		_player.set_touch_slide(false)
	elif btn == btn_boost and _player != null:
		_player.set_touch_beam(false)
