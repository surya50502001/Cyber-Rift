class_name SpeedBoostPad
extends Area3D
## Launches the player along the pad's forward (-Z) direction with an instant momentum surge.

@export var launch_speed: float = 22.0
@export var upward_kick: float = 1.2


func _ready() -> void:
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _on_body_entered(body: Node3D) -> void:
	if body is PlayerController:
		var player := body as PlayerController
		var dir: Vector3 = -global_basis.z
		dir.y = 0.0
		dir = dir.normalized()
		var cur_horiz: float = Vector3(player.velocity.x, 0.0, player.velocity.z).length()
		var target_spd: float = maxf(cur_horiz + 4.5, launch_speed)
		player.velocity.x = dir.x * target_spd
		player.velocity.z = dir.z * target_spd
		player.velocity.y = maxf(player.velocity.y, upward_kick)
		if player.gear != null:
			player.gear.request_gear(GearType.Type.BOOST, false)

