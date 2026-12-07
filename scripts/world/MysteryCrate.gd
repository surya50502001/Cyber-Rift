class_name MysteryCrate
extends Area3D
## Glowing golden '?' Mystery Power-Up Crate from Reference Image 2.
## Grants a random competitive Battle Race power-up on contact, bursts with sparks, and respawns after cooldown.

enum PowerUpType {
	SPEED_SURGE,
	SHIELD_DOME,
	EMP_AMMO,
	ENERGY_FULL,
	COIN_MAGNET,
}

const POWERUP_NAMES: Dictionary = {
	PowerUpType.SPEED_SURGE: "TURBO SURGE!",
	PowerUpType.SHIELD_DOME: "HEX SHIELD!",
	PowerUpType.EMP_AMMO: "+1 EMP GRENADE!",
	PowerUpType.ENERGY_FULL: "MAX ENERGY!",
	PowerUpType.COIN_MAGNET: "COIN MAGNET!",
}

@export var respawn_time: float = 6.5

var visual_root: Node3D = null
var _cooldown: float = 0.0
var _spin_t: float = 0.0
var _base_y: float = 0.0
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_base_y = position.y
	collision_layer = 0
	collision_mask = 2
	body_entered.connect(_on_body_entered)


func _process(dt: float) -> void:
	if _cooldown > 0.0:
		_cooldown -= dt
		if _cooldown <= 0.0:
			if visual_root != null:
				visual_root.visible = true
			monitoring = true
		return

	_spin_t += dt
	if visual_root != null:
		visual_root.rotation.y = sin(_spin_t * 1.6) * 0.25
		visual_root.position.y = sin(_spin_t * 2.8) * 0.14


func _on_body_entered(body: Node3D) -> void:
	if _cooldown > 0.0:
		return
	if not body.has_method("receive_mystery_powerup"):
		return

	_cooldown = respawn_time
	if visual_root != null:
		visual_root.visible = false
	set_deferred("monitoring", false)

	var p_type: int = _rng.randi_range(0, 4)
	body.call("receive_mystery_powerup", p_type, str(POWERUP_NAMES.get(p_type, "POWER-UP!")))

