class_name RiftCoin
extends Area3D
## Golden Lightning Rift Coin pickup arranged in curving highway arcs (Reference Image 2).
## Supports coin-magnet pull toward nearby magnetized runners and respawns on subsequent laps.

@export var coin_value: int = 10
@export var energy_bonus: float = 8.0
@export var respawn_time: float = 14.0

var visual_root: Node3D = null
var _cooldown: float = 0.0
var _spin_t: float = 0.0
var _origin_pos: Vector3 = Vector3.ZERO


func _ready() -> void:
	_origin_pos = global_position
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _process(dt: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= dt
		if _cooldown <= 0.0:
			global_position = _origin_pos
			if visual_root != null:
				visual_root.visible = true
			monitoring = true
		return

	_spin_t += dt
	if visual_root != null:
		visual_root.rotation.y += dt * 3.1

	# Magnet pull check toward player if magnet active
	var scene := get_tree().current_scene
	if scene != null:
		var player := scene.get_node_or_null("Player") as Node3D
		if player != null and player.get("magnet_timer") != null and float(player.get("magnet_timer")) > 0.0:
			var d: float = global_position.distance_to(player.global_position + Vector3(0, 1.0, 0))
			if d < 11.0:
				global_position = global_position.move_toward(player.global_position + Vector3(0, 1.0, 0), 28.0 * dt)


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if body.has_method("collect_rift_coin"):
		_cooldown = respawn_time
		if visual_root != null:
			visual_root.visible = false
		set_deferred("monitoring", false)
		body.call("collect_rift_coin", coin_value, energy_bonus)

