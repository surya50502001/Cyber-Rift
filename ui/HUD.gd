# Node Path: NeonDistrictCircuit/HUD (or Test_GearBlock/HUD)
# Scene Tree: NeonDistrictCircuit/HUD
class_name CyberRiftHUD
extends CanvasLayer
## Esports Battle Race HUD matching Reference Image 2:
## - Top-Left: CYBER RIFT | 3/8 RACE header + 4-row Live Standings Leaderboard with circular avatars
## - Top-Center: Millisecond Race Clock (01:24.763)
## - Top-Right: Lap 1/3 badge + Live 2D Loop Minimap
## - Bottom-Center: Circular Hero Portrait + wide glowing Green HP (with burn-down ghost bar) & Cyan EN bars
## - Full-screen CombatFeedbackOverlay (Red Target-Lock Ring, Rival Overhead HP Bars, Damage Popups)
## Remains 100% backwards-compatible with Test_GearBlock.tscn when RaceManager / TrackSpline is absent.

@export var player_path: NodePath = NodePath("../Player")
@export var race_manager_path: NodePath = NodePath("../RaceManager")
@export var spline_path: NodePath = NodePath("../TrackSpline")
@export var objective_target_z: float = -334.0

@onready var safe_area: MarginContainer = $SafeArea
@onready var top_left_box: VBoxContainer = $SafeArea/TopLeft
@onready var profile_panel: PanelContainer = $SafeArea/TopLeft/ProfilePanel
@onready var quest_panel: PanelContainer = $SafeArea/TopLeft/QuestPanel
@onready var top_center_ctrl: Control = $SafeArea/TopCenter
@onready var top_right_ctrl: Control = $SafeArea/TopRight
@onready var bottom_center_ctrl: Control = $SafeArea/BottomCenter

@onready var compass_label: Label = $SafeArea/TopCenter/CompassPanel/CompassLabel
@onready var radar_panel: PanelContainer = $SafeArea/TopRight/RadarPanel
@onready var radar_dist_label: Label = $SafeArea/TopRight/RadarPanel/RadarDistLabel
@onready var slot_q: Button = $SafeArea/BottomCenter/GearSlots/SlotQ
@onready var slot_e: Button = $SafeArea/BottomCenter/GearSlots/SlotE
@onready var slot_r: Button = $SafeArea/BottomCenter/GearSlots/SlotR
@onready var quest_title_label: Label = $SafeArea/TopLeft/QuestPanel/VBox/QuestTitleLabel
@onready var quest_sub_label: Label = $SafeArea/TopLeft/QuestPanel/VBox/QuestSubLabel

var _player: PlayerController = null
var _race_manager: RaceManager = null
var _spline: TrackSpline = null
var _is_circuit_esports_mode: bool = false

# Esports HUD dynamic nodes
var _rank_header_label: Label = null
var _leaderboard_rows: Array[Dictionary] = []
var _lap_label: Label = null
var _minimap: MinimapControl = null
var _combat_overlay: CombatFeedbackOverlay = null
var _hero_hp_fill: ColorRect = null
var _hero_hp_ghost: ColorRect = null
var _hero_en_fill: ColorRect = null
var _hero_bar_max_w: float = 290.0

var _banner_label: Label = null
var _banner_timer: float = 0.0
var _slot_map: Dictionary = {}
var _portrait_cache: Dictionary = {}
var _last_rank: int = -1
var _last_total_racers: int = -1
var _last_lap: int = -1
var _last_total_laps: int = -1


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_race_manager = get_node_or_null(race_manager_path) as RaceManager
	_spline = get_node_or_null(spline_path) as TrackSpline

	_slot_map = {
		GearType.Type.BOOST: slot_q,
		GearType.Type.JUMP: slot_e,
		GearType.Type.COMBAT: slot_r,
	}
	slot_q.pressed.connect(func() -> void: _on_slot_pressed(GearType.Type.BOOST))
	slot_e.pressed.connect(func() -> void: _on_slot_pressed(GearType.Type.JUMP))
	slot_r.pressed.connect(func() -> void: _on_slot_pressed(GearType.Type.COMBAT))
	for btn: Button in [slot_q, slot_e, slot_r]:
		btn.pivot_offset = btn.custom_minimum_size * 0.5

	_create_center_banner()

	if _race_manager != null:
		_race_manager.banner_requested.connect(_on_banner_requested)

	if _race_manager != null and _spline != null:
		_is_circuit_esports_mode = true
		_setup_esports_circuit_hud()


func _setup_esports_circuit_hud() -> void:
	# Hide legacy prototype widgets and replace with exact Reference Image 2 Esports layout
	profile_panel.visible = false
	quest_panel.visible = false
	radar_panel.visible = false
	$SafeArea/BottomCenter/GearSlots.visible = false

	# 0. Screen-space Combat Feedback Overlay (behind HUD chrome)
	_combat_overlay = CombatFeedbackOverlay.new()
	_combat_overlay.name = "CombatFeedbackOverlay"
	_combat_overlay.player = _player
	_combat_overlay.race_manager = _race_manager
	add_child(_combat_overlay)
	move_child(_combat_overlay, 0)

	# 1. Top-Left: Skewed "CYBER RIFT  |  3/8 RACE" Header + 4-Row Standings Leaderboard
	var header_panel := PanelContainer.new()
	header_panel.custom_minimum_size = Vector2(246, 44)
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.08, 0.18, 0.86), Color(0.15, 0.90, 1.0, 0.90), 8))
	top_left_box.add_child(header_panel)

	_rank_header_label = Label.new()
	_rank_header_label.text = "  CYBER RIFT   |   1/8 RACE"
	_rank_header_label.add_theme_font_size_override("font_size", 17)
	_rank_header_label.add_theme_color_override("font_color", Color(0.88, 0.96, 1.0))
	header_panel.add_child(_rank_header_label)

	var lb_box := VBoxContainer.new()
	lb_box.add_theme_constant_override("separation", 4)
	lb_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_left_box.add_child(lb_box)

	for i in range(4):
		var row_panel := PanelContainer.new()
		row_panel.custom_minimum_size = Vector2(228, 30)
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var normal_style := _make_card_style(Color(0.04, 0.06, 0.14, 0.72), Color(0.25, 0.35, 0.55, 0.45), 6)
		var player_style := _make_card_style(Color(0.06, 0.28, 0.44, 0.88), Color(0.18, 0.95, 1.0, 1.0), 6)
		row_panel.add_theme_stylebox_override("panel", normal_style)
		lb_box.add_child(row_panel)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 8)
		hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_panel.add_child(hbox)

		var pos_lbl := Label.new()
		pos_lbl.custom_minimum_size = Vector2(22, 0)
		pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pos_lbl.text = str(i + 1)
		pos_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(pos_lbl)

		var avatar := TextureRect.new()
		avatar.custom_minimum_size = Vector2(24, 24)
		avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		hbox.add_child(avatar)

		var name_lbl := Label.new()
		name_lbl.text = "---"
		name_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(name_lbl)

		_leaderboard_rows.append({
			"panel": row_panel,
			"pos": pos_lbl,
			"avatar": avatar,
			"name": name_lbl,
			"normal_style": normal_style,
			"player_style": player_style,
			"last_visible": true,
			"last_is_player": false,
			"last_pos": str(i + 1),
			"last_name": "---",
			"last_portrait": "",
		})

	# 2. Top-Center: Millisecond Race Clock (re-uses CompassPanel cleanly!)
	compass_label.add_theme_font_size_override("font_size", 21)
	compass_label.add_theme_color_override("font_color", Color.WHITE)
	compass_label.text = "00:00.000"

	# 3. Top-Right: Lap 1/3 Badge + Live 2D Circuit Minimap
	top_right_ctrl.custom_minimum_size = Vector2(204, 172)
	var tr_vbox := VBoxContainer.new()
	tr_vbox.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	tr_vbox.offset_left = -204.0
	tr_vbox.offset_right = 0.0
	tr_vbox.offset_top = 0.0
	tr_vbox.offset_bottom = 172.0
	tr_vbox.add_theme_constant_override("separation", 4)
	tr_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_right_ctrl.add_child(tr_vbox)

	var lap_panel := PanelContainer.new()
	lap_panel.custom_minimum_size = Vector2(110, 28)
	lap_panel.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	lap_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lap_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.05, 0.08, 0.18, 0.84), Color(0.35, 0.85, 1.0, 0.75), 6))
	tr_vbox.add_child(lap_panel)

	_lap_label = Label.new()
	_lap_label.text = "  Lap 1/%d  " % _race_manager.total_laps
	_lap_label.add_theme_font_size_override("font_size", 15)
	lap_panel.add_child(_lap_label)

	_minimap = MinimapControl.new()
	_minimap.custom_minimum_size = Vector2(200, 134)
	_minimap.spline = _spline
	_minimap.race_manager = _race_manager
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tr_vbox.add_child(_minimap)

	# 4. Bottom-Center: Circular Hero Portrait + Wide HP (Green) & EN (Cyan) Bars
	bottom_center_ctrl.custom_minimum_size = Vector2(390, 68)
	var bc_panel := PanelContainer.new()
	bc_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	bc_panel.offset_left = -195.0
	bc_panel.offset_right = 195.0
	bc_panel.offset_top = -66.0
	bc_panel.offset_bottom = 0.0
	bc_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.04, 0.07, 0.16, 0.84), Color(0.18, 0.90, 1.0, 0.80), 12))
	bottom_center_ctrl.add_child(bc_panel)

	var bc_hbox := HBoxContainer.new()
	bc_hbox.add_theme_constant_override("separation", 10)
	bc_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_panel.add_child(bc_hbox)

	var hero_port := TextureRect.new()
	hero_port.custom_minimum_size = Vector2(54, 54)
	hero_port.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	hero_port.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	hero_port.texture = _load_portrait("res://assets/ui/portraits/hero_surya.jpg")
	bc_hbox.add_child(hero_port)

	var bars_vbox := VBoxContainer.new()
	bars_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bars_vbox.add_theme_constant_override("separation", 6)
	bars_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bc_hbox.add_child(bars_vbox)

	# HP Row
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 8)
	bars_vbox.add_child(hp_row)
	var hp_tag := Label.new()
	hp_tag.text = "HP"
	hp_tag.custom_minimum_size = Vector2(24, 0)
	hp_tag.add_theme_font_size_override("font_size", 13)
	hp_row.add_child(hp_tag)

	var hp_bg := ColorRect.new()
	hp_bg.custom_minimum_size = Vector2(_hero_bar_max_w, 15)
	hp_bg.color = Color(0.08, 0.11, 0.18, 0.95)
	hp_row.add_child(hp_bg)

	_hero_hp_ghost = ColorRect.new()
	_hero_hp_ghost.size = Vector2(_hero_bar_max_w, 15)
	_hero_hp_ghost.color = Color(1.0, 0.86, 0.35, 0.95)
	hp_bg.add_child(_hero_hp_ghost)

	_hero_hp_fill = ColorRect.new()
	_hero_hp_fill.size = Vector2(_hero_bar_max_w, 15)
	_hero_hp_fill.color = Color(0.16, 0.96, 0.42, 1.0)
	hp_bg.add_child(_hero_hp_fill)

	# EN Row
	var en_row := HBoxContainer.new()
	en_row.add_theme_constant_override("separation", 8)
	bars_vbox.add_child(en_row)
	var en_tag := Label.new()
	en_tag.text = "EN"
	en_tag.custom_minimum_size = Vector2(24, 0)
	en_tag.add_theme_font_size_override("font_size", 13)
	en_row.add_child(en_tag)

	var en_bg := ColorRect.new()
	en_bg.custom_minimum_size = Vector2(_hero_bar_max_w, 13)
	en_bg.color = Color(0.08, 0.11, 0.18, 0.95)
	en_row.add_child(en_bg)

	_hero_en_fill = ColorRect.new()
	_hero_en_fill.size = Vector2(_hero_bar_max_w, 13)
	_hero_en_fill.color = Color(0.10, 0.86, 1.0, 1.0)
	en_bg.add_child(_hero_en_fill)


func _make_card_style(bg: Color, border: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 2
	s.border_width_top = 1
	s.border_width_right = 2
	s.border_width_bottom = 1
	s.border_color = border
	s.set_corner_radius_all(radius)
	return s


func _create_center_banner() -> void:
	_banner_label = Label.new()
	_banner_label.name = "RaceBanner"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.anchors_preset = Control.PRESET_CENTER
	_banner_label.offset_left = -380.0
	_banner_label.offset_right = 380.0
	_banner_label.offset_top = -130.0
	_banner_label.offset_bottom = -30.0
	_banner_label.add_theme_font_size_override("font_size", 34)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30, 1.0))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.06, 0.04, 0.18, 0.95))
	_banner_label.add_theme_constant_override("outline_size", 6)
	_banner_label.visible = false
	add_child(_banner_label)


func _on_banner_requested(text: String, duration: float) -> void:
	if _banner_label == null:
		return
	_banner_label.text = text
	_banner_label.visible = true
	_banner_timer = duration


func _process(delta: float) -> void:
	if _banner_timer > 0.0:
		_banner_timer -= delta
		if _banner_timer <= 0.0 and _banner_label != null:
			_banner_label.visible = false

	if _player == null:
		return

	if _is_circuit_esports_mode:
		_update_esports_circuit_hud()
		return

	# Legacy fallback HUD for Test_GearBlock / NeonDistrictArena
	var yaw_deg: float = fposmod(rad_to_deg(_player.camera_rig._current_yaw_rad), 360.0)
	compass_label.text = _format_compass(yaw_deg)
	var dist_to_core: float = maxf(0.0, _player.global_position.z - objective_target_z)
	radar_dist_label.text = "%d m" % int(round(dist_to_core))
	if _race_manager != null:
		quest_title_label.text = "  NEON ARENA  |  %.2fs" % _race_manager.elapsed_time
		quest_sub_label.text = "  CP %d / %d   ·   %d CREDITS" % [
			_race_manager.current_checkpoint, _race_manager.total_checkpoints, _race_manager.credits
		]
	elif dist_to_core <= 8.0:
		quest_sub_label.text = "[x] Reached 200m Rift Core!"

	var gear: GearComponent = _player.gear
	for g_type: int in _slot_map:
		var btn: Button = _slot_map[g_type]
		var is_cur: bool = (gear.current_gear == g_type)
		var target_scale: Vector2 = Vector2(1.10, 1.10) if is_cur else Vector2.ONE
		btn.scale = btn.scale.lerp(target_scale, 0.25)
		btn.modulate = Color(1.25, 1.25, 1.35, 1.0) if is_cur else Color(0.85, 0.9, 1.0, 0.85)


func _update_esports_circuit_hud() -> void:
	compass_label.text = RaceManager.format_race_clock(_race_manager.elapsed_time)
	if _race_manager.player_rank != _last_rank or _race_manager.total_racers != _last_total_racers:
		_last_rank = _race_manager.player_rank
		_last_total_racers = _race_manager.total_racers
		_rank_header_label.text = "  CYBER RIFT   |   %d/%d RACE" % [_last_rank, _last_total_racers]
	if _race_manager.player_lap != _last_lap or _race_manager.total_laps != _last_total_laps:
		_last_lap = _race_manager.player_lap
		_last_total_laps = _race_manager.total_laps
		_lap_label.text = "  Lap %d/%d  " % [_last_lap, _last_total_laps]

	# Populate top 4 rows (always ensuring player is visible in 4th row if ranked > 4!)
	var list: Array[Dictionary] = _race_manager.standings
	for i in range(4):
		var row: Dictionary = _leaderboard_rows[i]
		var row_panel := row["panel"] as PanelContainer
		if i >= list.size():
			if bool(row["last_visible"]):
				row_panel.visible = false
				row["last_visible"] = false
			continue
		if not bool(row["last_visible"]):
			row_panel.visible = true
			row["last_visible"] = true

		var display_idx: int = i
		if i == 3 and _race_manager.player_rank > 4:
			display_idx = _race_manager.player_rank - 1

		var entry: Dictionary = list[clampi(display_idx, 0, list.size() - 1)]
		var is_plr: bool = bool(entry["is_player"])
		var pos_str: String = str(display_idx + 1)
		var name_str: String = str(entry["name"])
		var port_str: String = str(entry["portrait"])

		if pos_str != str(row["last_pos"]):
			row["last_pos"] = pos_str
			(row["pos"] as Label).text = pos_str
		if name_str != str(row["last_name"]):
			row["last_name"] = name_str
			(row["name"] as Label).text = name_str
		if port_str != str(row["last_portrait"]):
			row["last_portrait"] = port_str
			(row["avatar"] as TextureRect).texture = _load_portrait(port_str)
		if is_plr != bool(row["last_is_player"]):
			row["last_is_player"] = is_plr
			row_panel.add_theme_stylebox_override(
				"panel", row["player_style"] if is_plr else row["normal_style"]
			)

	# Bottom-Center Hero HP & EN bars
	if _player.combat != null:
		var cc: CombatController = _player.combat
		var hp_t: float = clampf(cc.hp / maxf(cc.max_hp, 1.0), 0.0, 1.0)
		var ghost_t: float = clampf(cc.ghost_hp / maxf(cc.max_hp, 1.0), 0.0, 1.0)
		var en_t: float = clampf(cc.energy / maxf(cc.max_energy, 1.0), 0.0, 1.0)
		_hero_hp_fill.size.x = _hero_bar_max_w * hp_t
		_hero_hp_ghost.size.x = _hero_bar_max_w * ghost_t
		_hero_en_fill.size.x = _hero_bar_max_w * en_t


func _load_portrait(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _portrait_cache.has(path):
		return _portrait_cache[path]
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_portrait_cache[path] = tex
	return tex


func _on_slot_pressed(gear_type: GearType.Type) -> void:
	if _player != null:
		_player.gear.request_gear(gear_type, true)


func _format_compass(yaw_deg: float) -> String:
	var dirs: PackedStringArray = ["N", "NW", "W", "SW", "S", "SE", "E", "NE"]
	var idx: int = int(round(yaw_deg / 45.0)) % 8
	return "%s   ·   [ %s ]   ·   %s" % [dirs[(idx + 1) % 8], dirs[idx], dirs[(idx + 7) % 8]]
