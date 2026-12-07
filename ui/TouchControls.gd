# Node Path: NeonDistrictCircuit/TouchControls (or Test_GearBlock/TouchControls)
# Scene Tree: NeonDistrictCircuit/TouchControls
class_name TouchControlsUI
extends CanvasLayer
## Auto-Run Glassmorphic Neon Multi-Touch & Desktop Controls:
## - Bottom-Left: Two large glassmorphic neon steering pads (LEFT / RIGHT, 132x96px each) supporting
##   multi-touch hold, seamless thumb-slide across Left <-> Right, and desktop mouse click/drag,
##   plus live frame-time / FPS pill.
## - Bottom-Right: Larger (78px-96px) jewel-toned glassmorphic neon circular ability/action buttons
##   (PLASMA LMB, JUMP Space, SLIDE C, BLADE Q, SHIELD E, EMP F, BOOST Shift) with 3px glowing borders,
##   live cooldown countdowns, energy-dim states, and simultaneous multi-touch finger tracking.

@export var player_path: NodePath = NodePath("../Player")
@export var race_manager_path: NodePath = NodePath("../RaceManager")
@export var pressed_scale: float = 1.09
@export var touch_look_sensitivity: float = 1.35

@onready var safe_area: MarginContainer = $SafeArea
@onready var btn_sprint: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnSprint
@onready var btn_jump: Button = $SafeArea/BottomRight/ActionCluster/TopRow/BtnJump
@onready var btn_boost: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnBoost
@onready var btn_slide: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSlide
@onready var btn_skill: Button = $SafeArea/BottomRight/ActionCluster/SkillRow/BtnSkill

var _player: PlayerController = null
var _race_manager: RaceManager = null

# Bottom-Left large glassmorphic steering pads
var _steer_zone: HBoxContainer = null
var _btn_steer_left: Button = null
var _btn_steer_right: Button = null
var _steer_style_idle: StyleBoxFlat = null
var _steer_style_active: StyleBoxFlat = null
var _steer_finger_id: int = -1
var _steer_mouse_active: bool = false
var _steer_value: float = 0.0
var _perf_pill_label: Label = null

# Extra Battle Race buttons (Shield E, EMP F, Race Again)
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

	_build_steering_pads_and_ping_pill()
	_upgrade_action_cluster_to_battle_race()
	_build_restart_button()

	_all_buttons = [_btn_restart, btn_jump, btn_slide, btn_boost, btn_sprint, btn_skill, _btn_shield, _btn_emp]
	for btn: Button in _all_buttons:
		if btn != null:
			_wire_desktop_mouse_signals(btn)

	if _race_manager != null:
		_race_manager.race_finished.connect(_on_race_finished)


func _build_steering_pads_and_ping_pill() -> void:
	var bl_vbox := VBoxContainer.new()
	bl_vbox.name = "BottomLeftCluster"
	bl_vbox.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bl_vbox.size_flags_vertical = Control.SIZE_SHRINK_END
	bl_vbox.add_theme_constant_override("separation", 10)
	bl_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe_area.add_child(bl_vbox)

	_steer_style_idle = _make_steer_pad_style(
		Color(0.05, 0.08, 0.22, 0.80),
		Color(0.08, 0.94, 1.0, 0.96),
		Color(0.05, 0.88, 1.0, 0.44),
		14
	)
	_steer_style_active = _make_steer_pad_style(
		Color(0.08, 0.34, 0.54, 0.94),
		Color(0.72, 1.0, 1.0, 1.0),
		Color(0.14, 0.96, 1.0, 0.78),
		20
	)

	_steer_zone = HBoxContainer.new()
	_steer_zone.name = "SteeringPads"
	_steer_zone.add_theme_constant_override("separation", 14)
	_steer_zone.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bl_vbox.add_child(_steer_zone)

	_btn_steer_left = _create_steer_pad("BtnSteerLeft", "◄\nLEFT")
	_steer_zone.add_child(_btn_steer_left)

	_btn_steer_right = _create_steer_pad("BtnSteerRight", "►\nRIGHT")
	_steer_zone.add_child(_btn_steer_right)

	# Bottom-Left live frame-time / FPS pill
	_perf_pill_label = Label.new()
	_perf_pill_label.name = "PerfPill"
	_perf_pill_label.text = "  ● 16.7 ms  (60 FPS)"
	_perf_pill_label.add_theme_font_size_override("font_size", 12)
	_perf_pill_label.add_theme_color_override("font_color", Color(0.38, 0.98, 0.62, 0.92))
	bl_vbox.add_child(_perf_pill_label)


func _create_steer_pad(node_name: String, label_text: String) -> Button:
	var pad := Button.new()
	pad.name = node_name
	pad.text = label_text
	pad.custom_minimum_size = Vector2(132, 96)
	pad.focus_mode = Control.FOCUS_NONE
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.pivot_offset = Vector2(66.0, 48.0)
	pad.add_theme_font_size_override("font_size", 18)
	pad.add_theme_color_override("font_color", Color(0.88, 0.99, 1.0, 1.0))
	pad.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	pad.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	pad.add_theme_stylebox_override("normal", _steer_style_idle)
	pad.add_theme_stylebox_override("hover", _steer_style_idle)
	pad.add_theme_stylebox_override("pressed", _steer_style_active)
	return pad


func _make_steer_pad_style(bg: Color, border: Color, shadow: Color, shadow_px: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 3
	s.border_width_top = 3
	s.border_width_right = 3
	s.border_width_bottom = 3
	s.border_color = border
	s.set_corner_radius_all(24)
	s.shadow_color = shadow
	s.shadow_size = shadow_px
	return s


func _upgrade_action_cluster_to_battle_race() -> void:
	# Jewel-toned larger (78px-96px) glassmorphic neon circular buttons with crisp 3px glowing borders:
	# PLASMA [LMB]: 96x96 primary glowing electric-cyan/blue circle
	_style_circle_button(
		btn_boost, "PLASMA\n[LMB]", Vector2(96, 96), 15,
		Color(0.04, 0.14, 0.30, 0.88), Color(0.14, 0.94, 1.0, 1.0)
	)
	# JUMP [Space]: 86x86 bright aqua-cyan circle
	_style_circle_button(
		btn_jump, "JUMP\n[Space]", Vector2(86, 86), 14,
		Color(0.04, 0.20, 0.28, 0.84), Color(0.22, 1.0, 0.94, 0.98)
	)
	# SLIDE [C]: 82x82 sleek neon-teal circle
	_style_circle_button(
		btn_slide, "SLIDE\n[C]", Vector2(82, 82), 13,
		Color(0.04, 0.22, 0.22, 0.84), Color(0.12, 0.96, 0.72, 0.96)
	)
	# BLADE [Q]: 82x82 radiant gold/amber circle
	_style_circle_button(
		btn_skill, "BLADE\n[Q]", Vector2(82, 82), 13,
		Color(0.24, 0.15, 0.03, 0.85), Color(1.0, 0.82, 0.16, 0.98)
	)
	# BOOST [Shift]: 78x78 vibrant neon-violet/magenta gear circle
	_style_circle_button(
		btn_sprint, "BOOST\n[Shift]", Vector2(78, 78), 13,
		Color(0.18, 0.05, 0.28, 0.85), Color(0.90, 0.28, 1.0, 0.98)
	)

	var top_row: HBoxContainer = $SafeArea/BottomRight/ActionCluster/TopRow
	# SHIELD [E]: 82x82 glowing ice-blue defense circle
	_btn_shield = _create_arc_button(
		"BtnShield", "SHIELD\n[E]", Vector2(82, 82), 13,
		Color(0.05, 0.18, 0.32, 0.86), Color(0.42, 0.88, 1.0, 0.98)
	)
	top_row.add_child(_btn_shield)
	top_row.move_child(_btn_shield, 0)

	# EMP (2) [F]: 78x78 fiery orange circle with charge count
	_btn_emp = _create_arc_button(
		"BtnEMP", "EMP (2)\n[F]", Vector2(78, 78), 13,
		Color(0.26, 0.10, 0.03, 0.86), Color(1.0, 0.48, 0.12, 0.98)
	)
	top_row.add_child(_btn_emp)
	top_row.move_child(_btn_emp, 1)


func _style_circle_button(b: Button, txt: String, min_sz: Vector2, font_sz: int, bg: Color, border: Color) -> void:
	b.text = txt
	b.custom_minimum_size = min_sz
	b.pivot_offset = min_sz * 0.5
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_sz)
	b.add_theme_color_override("font_color", Color(0.95, 0.99, 1.0, 1.0))
	b.add_theme_color_override("font_hover_color", Color(1.0, 1.0, 1.0, 1.0))
	b.add_theme_color_override("font_pressed_color", Color(1.0, 1.0, 1.0, 1.0))
	var st_norm := _make_circle_btn_style(bg, border, 12)
	var st_hover := _make_circle_btn_style(bg.lightened(0.10), border.lightened(0.12), 15)
	var st_press := _make_circle_btn_style(bg.lightened(0.24), Color(1.0, 1.0, 1.0, 1.0), 18)
	b.add_theme_stylebox_override("normal", st_norm)
	b.add_theme_stylebox_override("hover", st_hover)
	b.add_theme_stylebox_override("pressed", st_press)


func _create_arc_button(node_name: String, txt: String, min_sz: Vector2, font_sz: int, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.name = node_name
	_style_circle_button(b, txt, min_sz, font_sz, bg, border)
	return b


func _make_circle_btn_style(bg: Color, border: Color, shadow_px: int = 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 3
	s.border_width_top = 3
	s.border_width_right = 3
	s.border_width_bottom = 3
	s.border_color = border
	s.set_corner_radius_all(999)
	s.shadow_color = Color(border.r, border.g, border.b, 0.44)
	s.shadow_size = shadow_px
	return s


func _build_restart_button() -> void:
	_btn_restart = Button.new()
	_btn_restart.name = "BtnMobileRestart"
	_btn_restart.text = "RACE AGAIN"
	_btn_restart.visible = false
	_btn_restart.focus_mode = Control.FOCUS_NONE
	_btn_restart.custom_minimum_size = Vector2(230, 62)
	_btn_restart.anchors_preset = Control.PRESET_CENTER
	_btn_restart.offset_left = -115.0
	_btn_restart.offset_right = 115.0
	_btn_restart.offset_top = 24.0
	_btn_restart.offset_bottom = 86.0
	_btn_restart.add_theme_font_size_override("font_size", 20)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.10, 0.06, 0.24, 0.92)
	style.border_width_left = 3
	style.border_width_top = 3
	style.border_width_right = 3
	style.border_width_bottom = 3
	style.border_color = Color(1.0, 0.86, 0.24, 1.0)
	style.set_corner_radius_all(18)
	style.shadow_color = Color(1.0, 0.82, 0.20, 0.45)
	style.shadow_size = 14
	_btn_restart.add_theme_stylebox_override("normal", style)
	_btn_restart.add_theme_stylebox_override("hover", style)
	_btn_restart.add_theme_stylebox_override("pressed", style)
	add_child(_btn_restart)


func _process(dt: float) -> void:
	if _perf_pill_label != null and dt > 0.0:
		var ms: float = dt * 1000.0
		var fps: int = Engine.get_frames_per_second()
		_perf_pill_label.text = "  ● %.1f ms  (%d FPS)" % [ms, fps]

	# Smooth press scale & glow feedback on Left / Right steering pads
	var scale_rate: float = clampf(18.0 * dt, 0.0, 1.0)
	if _btn_steer_left != null:
		var left_target: Vector2 = Vector2(pressed_scale, pressed_scale) if _steer_value < -0.5 else Vector2.ONE
		_btn_steer_left.scale = _btn_steer_left.scale.lerp(left_target, scale_rate)
	if _btn_steer_right != null:
		var right_target: Vector2 = Vector2(pressed_scale, pressed_scale) if _steer_value > 0.5 else Vector2.ONE
		_btn_steer_right.scale = _btn_steer_right.scale.lerp(right_target, scale_rate)

	# Live Ability Cooldown & Energy Dim Feedback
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
			_handle_mouse_steer_button(event as InputEventMouseButton)
		elif event is InputEventMouseMotion and _steer_mouse_active:
			_update_steer_from_pos((event as InputEventMouseMotion).position)


func _handle_screen_touch(ev: InputEventScreenTouch) -> void:
	var vp_size: Vector2 = get_viewport().get_visible_rect().size
	if ev.pressed:
		var hit_btn: Button = _hit_test_action_button(ev.position)
		if hit_btn != null:
			_button_fingers[ev.index] = hit_btn
			_press_button(hit_btn)
			get_viewport().set_input_as_handled()
		elif _steer_finger_id == -1 and (_is_in_steer_area(ev.position) or (ev.position.x < vp_size.x * 0.42 and ev.position.y > vp_size.y * 0.52)):
			_steer_finger_id = ev.index
			_update_steer_from_pos(ev.position)
			get_viewport().set_input_as_handled()
		elif _look_finger_id == -1:
			_look_finger_id = ev.index
	else:
		if _button_fingers.has(ev.index):
			var released_btn: Button = _button_fingers[ev.index] as Button
			_button_fingers.erase(ev.index)
			if released_btn != null:
				_release_button(released_btn)
		if ev.index == _steer_finger_id:
			_steer_finger_id = -1
			_clear_steer()
		if ev.index == _look_finger_id:
			_look_finger_id = -1


func _handle_screen_drag(ev: InputEventScreenDrag) -> void:
	if ev.index == _steer_finger_id:
		_update_steer_from_pos(ev.position)
	elif ev.index == _look_finger_id and _player != null and _player.camera_rig != null:
		if _player.camera_rig.has_method("add_look_delta_touch"):
			_player.camera_rig.add_look_delta_touch(ev.relative)
		else:
			_player.camera_rig.add_look_delta_mouse(ev.relative * touch_look_sensitivity)


func _handle_mouse_steer_button(ev: InputEventMouseButton) -> void:
	if ev.button_index != MOUSE_BUTTON_LEFT:
		return
	if ev.pressed and _is_in_steer_area(ev.position):
		_steer_mouse_active = true
		_update_steer_from_pos(ev.position)
		get_viewport().set_input_as_handled()
	elif not ev.pressed and _steer_mouse_active:
		_steer_mouse_active = false
		_clear_steer()


func _hit_test_action_button(screen_pos: Vector2) -> Button:
	for btn: Button in _all_buttons:
		if btn != null and btn.visible and btn.get_global_rect().grow(8.0).has_point(screen_pos):
			return btn
	return null


func _is_in_steer_area(screen_pos: Vector2) -> bool:
	if _steer_zone == null:
		return false
	return _steer_zone.get_global_rect().grow(18.0).has_point(screen_pos)


func _update_steer_from_pos(screen_pos: Vector2) -> void:
	var split_x: float = 160.0
	if _steer_zone != null:
		split_x = _steer_zone.get_global_rect().get_center().x
	var next_steer: float = -1.0 if screen_pos.x < split_x else 1.0
	_set_steer_value(next_steer)


func _clear_steer() -> void:
	_set_steer_value(0.0)


func _set_steer_value(val: float) -> void:
	_steer_value = clampf(val, -1.0, 1.0)
	_refresh_steer_pad_styles()
	if _player != null:
		if _player.has_method("set_touch_steer"):
			_player.call("set_touch_steer", _steer_value)
		elif _player.has_method("set_touch_move"):
			_player.set_touch_move(Vector2(_steer_value, 0.0))


func _refresh_steer_pad_styles() -> void:
	if _btn_steer_left != null and _steer_style_idle != null and _steer_style_active != null:
		var left_on: bool = _steer_value < -0.5
		_btn_steer_left.add_theme_stylebox_override("normal", _steer_style_active if left_on else _steer_style_idle)
		_btn_steer_left.modulate = Color(1.22, 1.28, 1.32, 1.0) if left_on else Color.WHITE
	if _btn_steer_right != null and _steer_style_idle != null and _steer_style_active != null:
		var right_on: bool = _steer_value > 0.5
		_btn_steer_right.add_theme_stylebox_override("normal", _steer_style_active if right_on else _steer_style_idle)
		_btn_steer_right.modulate = Color(1.22, 1.28, 1.32, 1.0) if right_on else Color.WHITE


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
