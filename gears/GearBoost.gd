# Node Path: Player/GearComponent/GearBoost
# Scene Tree: Test_GearBlock/Player/GearComponent/GearBoost
class_name GearBoost
extends Node

@export_group("Boost Feel")
@export var boost_accel: float = 18.0
@export var top_speed_multiplier: float = 1.4
@export var super_accel_threshold: float = 1.3
@export var decel_duration: float = 0.40
@export var vfx_color: Color = Color(0.68, 0.22, 1.0, 1.0)
@export var sfx_base_freq_hz: float = 190.0

var _particles: GPUParticles3D = null
var _sfx_player: AudioStreamPlayer = null
var _decel_active: bool = false
var _decel_cap_speed: float = 12.0
var _decel_rate: float = 12.0


func _ready() -> void:
	_setup_vfx()
	_setup_sfx()


func on_transform_started() -> void:
	_decel_active = false
	if _particles != null:
		_particles.emitting = true
		_particles.amount_ratio = 0.35
	if _sfx_player != null:
		_sfx_player.pitch_scale = 1.0
		_sfx_player.play()


func on_behavior_activated() -> void:
	_decel_active = false
	if _particles != null:
		_particles.emitting = true
		_particles.amount_ratio = 0.65
	if _sfx_player != null:
		_sfx_player.pitch_scale = 1.25
		_sfx_player.play()


func on_deactivated(current_horiz_speed: float, base_top_speed: float) -> void:
	if _particles != null:
		_particles.emitting = false
	if current_horiz_speed > base_top_speed:
		_decel_active = true
		_decel_cap_speed = current_horiz_speed
		_decel_rate = (current_horiz_speed - base_top_speed) / maxf(decel_duration, 0.05)
	else:
		_decel_active = false


func apply_physics(body: CharacterBody3D, forward_dir: Vector3, base_top_speed: float, dt: float) -> void:
	var dir: Vector3 = Vector3(forward_dir.x, 0.0, forward_dir.z)
	if dir.length_squared() < 0.0001:
		return
	dir = dir.normalized()
	var horiz := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var max_spd: float = base_top_speed * top_speed_multiplier
	horiz = horiz.move_toward(dir * max_spd, boost_accel * dt)
	body.velocity = Vector3(horiz.x, body.velocity.y, horiz.z)
	if _particles != null:
		_particles.emitting = true
		_particles.amount_ratio = 1.0 if is_super_accel(horiz.length(), base_top_speed) else 0.6


func step_decel_cap(base_top_speed: float, dt: float) -> float:
	if not _decel_active:
		return base_top_speed
	_decel_cap_speed = move_toward(_decel_cap_speed, base_top_speed, _decel_rate * dt)
	if _decel_cap_speed <= base_top_speed + 0.01:
		_decel_cap_speed = base_top_speed
		_decel_active = false
	return _decel_cap_speed


func is_super_accel(horiz_speed: float, base_top_speed: float) -> bool:
	return horiz_speed > base_top_speed * super_accel_threshold


func get_tier_label(horiz_speed: float, base_top_speed: float, behavior_active: bool) -> String:
	if not behavior_active:
		return "DECEL" if _decel_active else "OFF"
	return "SUPER-ACCEL (>1.3x)" if is_super_accel(horiz_speed, base_top_speed) else "BOOST"


func _setup_vfx() -> void:
	var thruster: Node3D = get_node_or_null("../../VisualRoot/ThrusterPack") as Node3D
	var attach_parent: Node3D = thruster if thruster != null else (get_node_or_null("../..") as Node3D)
	if attach_parent == null:
		return
	_particles = GPUParticles3D.new()
	_particles.name = "BoostThrusterVFX"
	_particles.emitting = false
	_particles.amount = 36
	_particles.lifetime = 0.28
	_particles.position = Vector3(0.0, 0.0, 0.12)
	var mat := ParticleProcessMaterial.new()
	mat.direction = Vector3(0.0, 0.0, 1.0)
	mat.spread = 22.0
	mat.initial_velocity_min = 3.5
	mat.initial_velocity_max = 7.0
	mat.gravity = Vector3.ZERO
	mat.scale_min = 0.12
	mat.scale_max = 0.28
	mat.color = vfx_color
	_particles.process_material = mat
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.16, 0.16, 0.16)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = vfx_color
	mesh_mat.emission_enabled = true
	mesh_mat.emission = vfx_color
	mesh_mat.emission_energy_multiplier = 3.0
	mesh.material = mesh_mat
	_particles.draw_pass_1 = mesh
	attach_parent.add_child(_particles)


func _setup_sfx() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "BoostSFX"
	_sfx_player.volume_db = -10.0
	var sample_rate: int = 22050
	var length_sec: float = 0.22
	var count: int = int(sample_rate * length_sec)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(sample_rate)
		var env: float = (1.0 - t / length_sec)
		var freq: float = lerpf(sfx_base_freq_hz, sfx_base_freq_hz * 2.4, t / length_sec)
		var sample_val: int = int(clampf(sin(TAU * freq * t) * env * 0.65, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, sample_val)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sample_rate
	wav.data = data
	_sfx_player.stream = wav
	add_child(_sfx_player)
