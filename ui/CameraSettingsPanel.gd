# Node Path: NeonDistrictCircuit/CameraSettingsPanel
# Scene Tree: NeonDistrictCircuit/CameraSettingsPanel
class_name CameraSettingsPanel
extends CanvasLayer
## Toggleable (F6) Camera Settings overlay for Mouse Sensitivity, Touch Sensitivity,
## Follow Smoothing, and Shake Intensity, with one-click comfort/feel presets.

@export var player_path: NodePath = NodePath("../Player")
@export var start_visible: bool = false

var _camera_rig: CameraRig = null
var _panel: PanelContainer = null
var _is_open: bool = false
var _prev_mouse_mode: Input.MouseMode = Input.MOUSE_MODE_CAPTURED
var _syncing_ui: bool = false

var _slider_mouse: HSlider = null
var _label_mouse: Label = null
var _slider_touch: HSlider = null
var _label_touch: Label = null
var _slider_smooth: HSlider = null
var _label_smooth: Label = null
var _slider_shake: HSlider = null
var _label_shake: Label = null


func _ready() -> void:
	layer = 6
	_resolve_targets()
	_build_ui()
	_sync_sliders_from_camera()
	_set_panel_open(start_visible, false)


func _resolve_targets() -> void:
	var player := get_node_or_null(player_path)
	if player != null and player.has_node("CameraRig"):
		_camera_rig = player.get_node("CameraRig") as CameraRig
	if _camera_rig == null:
		var scene := get_tree().current_scene
		if scene != null:
			_camera_rig = scene.find_child("CameraRig", true, false) as CameraRig
	if _camera_rig != null and not _camera_rig.camera_settings_changed.is_connected(_sync_sliders_from_camera):
		_camera_rig.camera_settings_changed.connect(_sync_sliders_from_camera)


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode == KEY_F6:
			_set_panel_open(not _is_open, true)
			get_viewport().set_input_as_handled()
		elif key_ev.keycode == KEY_ESCAPE and _is_open:
			_set_panel_open(false, true)
			get_viewport().set_input_as_handled()


func _set_panel_open(open: bool, manage_mouse: bool) -> void:
	_is_open = open
	if _panel != null:
		_panel.visible = open
	if open:
		if _camera_rig == null:
			_resolve_targets()
		_sync_sliders_from_camera()
	if manage_mouse:
		var is_touch: bool = DisplayServer.is_touchscreen_available() or OS.has_feature("web_android") or OS.has_feature("web_ios")
		if not is_touch:
			if open:
				_prev_mouse_mode = Input.mouse_mode
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			else:
				Input.mouse_mode = _prev_mouse_mode


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "CameraSettingsContainer"
	_panel.anchors_preset = Control.PRESET_CENTER_RIGHT
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -364.0
	_panel.offset_right = -24.0
	_panel.offset_top = -195.0
	_panel.offset_bottom = 195.0
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.14, 0.92)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.18, 0.92, 1.0, 0.90)
	style.set_corner_radius_all(12)
	style.shadow_color = Color(0.0, 0.85, 1.0, 0.25)
	style.shadow_size = 10
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 14)
	margin.add_theme_constant_override("margin_bottom", 14)
	_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	margin.add_child(vbox)

	# Header
	var header_row := HBoxContainer.new()
	vbox.add_child(header_row)

	var title := Label.new()
	title.text = "CAMERA SETTINGS [F6]"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.22, 0.96, 1.0, 1.0))
	header_row.add_child(title)

	var close_btn := _make_button("X", Color(0.24, 0.08, 0.14, 0.9), Color(1.0, 0.35, 0.5, 0.95))
	close_btn.custom_minimum_size = Vector2(30, 26)
	close_btn.pressed.connect(func() -> void: _set_panel_open(false, true))
	header_row.add_child(close_btn)

	# Sliders
	var mouse_pair := _add_slider_row(vbox, "Mouse Sensitivity", 0.2, 3.0, 0.05, _on_mouse_sens_changed)
	_slider_mouse = mouse_pair[0]
	_label_mouse = mouse_pair[1]

	var touch_pair := _add_slider_row(vbox, "Touch Sensitivity", 0.2, 3.0, 0.05, _on_touch_sens_changed)
	_slider_touch = touch_pair[0]
	_label_touch = touch_pair[1]

	var smooth_pair := _add_slider_row(vbox, "Follow Smoothing", 0.3, 2.0, 0.05, _on_smoothing_changed)
	_slider_smooth = smooth_pair[0]
	_label_smooth = smooth_pair[1]

	var shake_pair := _add_slider_row(vbox, "Shake Intensity", 0.0, 1.2, 0.05, _on_shake_changed)
	_slider_shake = shake_pair[0]
	_label_shake = shake_pair[1]

	# Presets label
	var preset_lbl := Label.new()
	preset_lbl.text = "PRESETS"
	preset_lbl.add_theme_font_size_override("font_size", 11)
	preset_lbl.add_theme_color_override("font_color", Color(0.70, 0.80, 0.95, 0.85))
	vbox.add_child(preset_lbl)

	var preset_grid := GridContainer.new()
	preset_grid.columns = 2
	preset_grid.add_theme_constant_override("h_separation", 8)
	preset_grid.add_theme_constant_override("v_separation", 8)
	vbox.add_child(preset_grid)

	_add_preset_button(preset_grid, "Balanced", "balanced", Color(0.08, 0.18, 0.30, 0.92), Color(0.22, 0.94, 1.0, 0.95))
	_add_preset_button(preset_grid, "Snappy", "competitive", Color(0.18, 0.12, 0.06, 0.92), Color(1.0, 0.72, 0.22, 0.95))
	_add_preset_button(preset_grid, "Smooth", "cinematic", Color(0.14, 0.08, 0.26, 0.92), Color(0.78, 0.44, 1.0, 0.95))
	_add_preset_button(preset_grid, "Comfort (No Shake)", "comfort", Color(0.06, 0.22, 0.16, 0.92), Color(0.28, 0.96, 0.62, 0.95))

	# Footer hint
	var hint := Label.new()
	hint.text = "Press F6 or ESC to close & resume look"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color(0.60, 0.70, 0.85, 0.75))
	vbox.add_child(hint)


func _add_slider_row(parent: VBoxContainer, caption: String, min_v: float, max_v: float, step_v: float, callback: Callable) -> Array:
	var row_box := VBoxContainer.new()
	row_box.add_theme_constant_override("separation", 2)
	parent.add_child(row_box)

	var top := HBoxContainer.new()
	row_box.add_child(top)

	var name_lbl := Label.new()
	name_lbl.text = caption
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.add_theme_font_size_override("font_size", 12)
	name_lbl.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 0.95))
	top.add_child(name_lbl)

	var val_lbl := Label.new()
	val_lbl.text = "1.00x"
	val_lbl.add_theme_font_size_override("font_size", 12)
	val_lbl.add_theme_color_override("font_color", Color(0.32, 0.96, 1.0, 1.0))
	top.add_child(val_lbl)

	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step_v
	slider.scrollable = true
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(callback)
	row_box.add_child(slider)

	return [slider, val_lbl]


func _add_preset_button(parent: Control, caption: String, preset_id: String, bg: Color, border: Color) -> void:
	var btn := _make_button(caption, bg, border)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size = Vector2(0, 32)
	btn.pressed.connect(func() -> void:
		if _camera_rig == null:
			_resolve_targets()
		if _camera_rig != null:
			_camera_rig.apply_camera_preset(preset_id)
			_sync_sliders_from_camera()
	)
	parent.add_child(btn)


func _make_button(caption: String, bg: Color, border: Color) -> Button:
	var b := Button.new()
	b.text = caption
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 12)
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 1
	normal.border_color = border
	normal.set_corner_radius_all(6)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.14)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.12)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	return b


func _sync_sliders_from_camera() -> void:
	if _camera_rig == null or _slider_mouse == null:
		return
	_syncing_ui = true
	_slider_mouse.value = _camera_rig.mouse_sensitivity
	_label_mouse.text = "%.2fx" % _camera_rig.mouse_sensitivity

	_slider_touch.value = _camera_rig.touch_sensitivity
	_label_touch.text = "%.2fx" % _camera_rig.touch_sensitivity

	_slider_smooth.value = _camera_rig.follow_smoothing
	_label_smooth.text = "%.2fx" % _camera_rig.follow_smoothing

	_slider_shake.value = _camera_rig.shake_intensity
	_label_shake.text = "OFF" if _camera_rig.shake_intensity <= 0.001 else "%d%%" % int(round(_camera_rig.shake_intensity * 100.0))
	_syncing_ui = false


func _on_mouse_sens_changed(val: float) -> void:
	if _syncing_ui:
		return
	if _camera_rig != null:
		_camera_rig.mouse_sensitivity = val
	_label_mouse.text = "%.2fx" % val


func _on_touch_sens_changed(val: float) -> void:
	if _syncing_ui:
		return
	if _camera_rig != null:
		_camera_rig.touch_sensitivity = val
	_label_touch.text = "%.2fx" % val


func _on_smoothing_changed(val: float) -> void:
	if _syncing_ui:
		return
	if _camera_rig != null:
		_camera_rig.follow_smoothing = val
	_label_smooth.text = "%.2fx" % val


func _on_shake_changed(val: float) -> void:
	if _syncing_ui:
		return
	if _camera_rig != null:
		_camera_rig.shake_intensity = val
	_label_shake.text = "OFF" if val <= 0.001 else "%d%%" % int(round(val * 100.0))
