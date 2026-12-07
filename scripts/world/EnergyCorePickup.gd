class_name EnergyCorePickup
extends Area3D
## Spinning faceted Rift Energy Core pickup with hover motion and credit reward.

@export var credit_value: int = 15

var _base_y: float = 0.0
var _time: float = 0.0
var _collected: bool = false


func _ready() -> void:
	_base_y = position.y
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _process(dt: float) -> void:
	if _collected:
		return
	_time += dt
	rotation.y += 2.4 * dt
	position.y = _base_y + sin(_time * 3.4) * 0.22


func _on_body_entered(body: Node3D) -> void:
	if _collected or not (body is PlayerController):
		return
	_collected = true
	var rm := get_tree().current_scene.get_node_or_null("RaceManager") as RaceManager
	if rm != null:
		rm.add_credits(credit_value)
	queue_free()

