# Node Path: Player/HUD (or NeonDistrictArena/HUD)
# Scene Tree: NeonDistrictArena/HUD
class_name CyberRiftHUD
extends CanvasLayer

@export var player_path: NodePath = NodePath("../Player")
@export var race_manager_path: NodePath = NodePath("../RaceManager")
@export var objective_target_z: float = -334.0

@onready var compass_label: Label = $SafeArea/TopCenter/CompassPanel/CompassLabel
@onready var radar_dist_label: Label = $SafeArea/TopRight/RadarPanel/RadarDistLabel
@onready var slot_q: Button = $SafeArea/BottomCenter/GearSlots/SlotQ
@onready var slot_e: Button = $SafeArea/BottomCenter/GearSlots/SlotE
@onready var slot_r: Button = $SafeArea/BottomCenter/GearSlots/SlotR
@onready var quest_title_label: Label = $SafeArea/TopLeft/QuestPanel/VBox/QuestTitleLabel
@onready var quest_sub_label: Label = $SafeArea/TopLeft/QuestPanel/VBox/QuestSubLabel
@onready var hp_label: Label = $SafeArea/TopLeft/ProfilePanel/Margin/VBox/HPLabel

var _player: PlayerController = null
var _race_manager: RaceManager = null
var _slot_map: Dictionary = {}
var _banner_label: Label = null
var _banner_timer: float = 0.0


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
	_race_manager = get_node_or_null(race_manager_path) as RaceManager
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
		quest_title_label.text = "  NEON DISTRICT ARENA  |  0.00s"
		quest_sub_label.text = "  CP 0 / %d   ·   0 CREDITS" % _race_manager.total_checkpoints


func _create_center_banner() -> void:
	_banner_label = Label.new()
	_banner_label.name = "RaceBanner"
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_label.anchors_preset = Control.PRESET_CENTER
	_banner_label.offset_left = -360.0
	_banner_label.offset_right = 360.0
	_banner_label.offset_top = -120.0
	_banner_label.offset_bottom = -20.0
	_banner_label.add_theme_font_size_override("font_size", 36)
	_banner_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.30, 1.0))
	_banner_label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.20, 0.95))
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
	var yaw_deg: float = fposmod(rad_to_deg(_player.camera_rig._current_yaw_rad), 360.0)
	compass_label.text = _format_compass(yaw_deg)

	var horiz_spd: float = Vector3(_player.velocity.x, 0.0, _player.velocity.z).length()
	hp_label.text = "SPEED %.0f km/h  |  %s" % [horiz_spd * 3.6, _player.sm.get_state_name()]

	var dist_to_core: float = maxf(0.0, _player.global_position.z - objective_target_z)
	radar_dist_label.text = "%d m" % int(round(dist_to_core))

	if _race_manager != null:
		quest_title_label.text = "  NEON ARENA  |  %.2fs" % _race_manager.elapsed_time
		quest_sub_label.text = "  CP %d / %d   ·   %d CREDITS" % [
			_race_manager.current_checkpoint,
			_race_manager.total_checkpoints,
			_race_manager.credits,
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


func _on_slot_pressed(gear_type: GearType.Type) -> void:
	if _player != null:
		_player.gear.request_gear(gear_type, true)


func _format_compass(yaw_deg: float) -> String:
	var dirs: PackedStringArray = ["N", "NW", "W", "SW", "S", "SE", "E", "NE"]
	var idx: int = int(round(yaw_deg / 45.0)) % 8
	var left_dir: String = dirs[(idx + 1) % 8]
	var center_dir: String = dirs[idx]
	var right_dir: String = dirs[(idx + 7) % 8]
	return "%s   ·   [ %s ]   ·   %s" % [left_dir, center_dir, right_dir]
