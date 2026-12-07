class_name RotatingPlatform
extends AnimatableBody3D
## Rotating futuristic cyber platform from Reference Board 1.

@export var angular_speed_rad: float = 1.15


func _physics_process(dt: float) -> void:
	rotation.y = fposmod(rotation.y + angular_speed_rad * dt, TAU)

