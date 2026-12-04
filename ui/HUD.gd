# Node Path: Player/HUD (or Test_GearBlock/HUD)
# Scene Tree: Test_GearBlock/HUD
class_name CyberRiftHUD
extends CanvasLayer

@export var player_path: NodePath = NodePath("../Player")
@export var objective_target_z: float = -184.0

@onready var compass_label: Label = $SafeArea/TopCenter/CompassPanel/CompassLabel
@onready var radar_dist_label: Label = $SafeArea/TopRight/RadarPanel/RadarDistLabel
@onready var slot_q: Button = $SafeArea/BottomCenter/GearSlots/SlotQ
@onready var slot_e: Button = $SafeArea/BottomCenter/GearSlots/SlotE
@onready var slot_r: Button = $SafeArea/BottomCenter/GearSlots/SlotR
@onready var quest_sub_label: Label = $SafeArea/TopLeft/QuestPanel/VBox/QuestSubLabel

var _player: PlayerController = null
var _slot_map: Dictionary = {}


func _ready() -> void:
	_player = get_node_or_null(player_path) as PlayerController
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


func _process(_delta: float) -> void:
	if _player == null:
		return
	var yaw_deg: float = fposmod(rad_to_deg(_player.camera_rig._current_yaw_rad), 360.0)
	compass_label.text = _format_compass(yaw_deg)

	var dist_to_core: float = maxf(0.0, _player.global_position.z - objective_target_z)
	radar_dist_label.text = "%d m" % int(round(dist_to_core))
	if dist_to_core <= 8.0:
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
	# Facing -Z corresponds to yaw_rad == 0 (North)
	var dirs: PackedStringArray = ["N", "NW", "W", "SW", "S", "SE", "E", "NE"]
	var idx: int = int(round(yaw_deg / 45.0)) % 8
	var left_dir: String = dirs[(idx + 1) % 8]
	var center_dir: String = dirs[idx]
	var right_dir: String = dirs[(idx + 7) % 8]
	return "%s   ·   [ %s ]   ·   %s" % [left_dir, center_dir, right_dir]
