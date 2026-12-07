class_name FinishPortal
extends Area3D
## Towering holographic finish gate that completes the Neon District Arena race.


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		var rm := get_tree().current_scene.get_node_or_null("RaceManager") as RaceManager
		if rm != null:
			rm.finish_race()

