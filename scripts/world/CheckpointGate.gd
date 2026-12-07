class_name CheckpointGate
extends Area3D
## Holographic checkpoint arch that registers race progress and updates its respawn anchor.

@export var checkpoint_index: int = 1
@export var is_shortcut_trigger: bool = false
@export var shortcut_id: String = ""
@export var shortcut_bonus: int = 40

var _triggered: bool = false
var _holo_mesh: MeshInstance3D = null


func set_holo_mesh(mi: MeshInstance3D) -> void:
	_holo_mesh = mi


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if _triggered or not (body is PlayerController):
		return
	_triggered = true
	var rm := get_tree().current_scene.get_node_or_null("RaceManager") as RaceManager
	if rm != null:
		if is_shortcut_trigger:
			rm.register_shortcut(shortcut_id, shortcut_bonus)
		else:
			rm.register_checkpoint(checkpoint_index, global_position + Vector3(0.0, 0.6, 2.0))
	if _holo_mesh != null and _holo_mesh.material_override is ShaderMaterial:
		(_holo_mesh.material_override as ShaderMaterial).set_shader_parameter("holo_color", Color(1.0, 0.86, 0.2, 1.0))

