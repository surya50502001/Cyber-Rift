class_name MovingObstacle
extends AnimatableBody3D
## Smoothly oscillating maze door, laser wall, or moving platform driven by sine easing.

@export var move_offset: Vector3 = Vector3(4.5, 0.0, 0.0)
@export var cycle_speed: float = 1.6
@export var phase_offset: float = 0.0

var _origin: Vector3 = Vector3.ZERO
var _time: float = 0.0


func _ready() -> void:
	_origin = position


func _physics_process(dt: float) -> void:
	_time += dt * cycle_speed
	var t: float = sin(_time + phase_offset)
	position = _origin + move_offset * t

