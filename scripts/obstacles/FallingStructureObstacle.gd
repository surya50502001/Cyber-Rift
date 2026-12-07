class_name FallingStructureObstacle
extends ObstacleBase
## Obstacle #9: Overhead Falling Neon Truss / Industrial Debris.
## - Suspended overhead steel truss assembly with hazard beacons + ground danger reticle.
## - Telegraphs with intense pre-drop shake & pulsing crimson ground reticle before crashing
##   onto the lane with impact VFX, resting briefly as solid debris, then resetting overhead.

@export var structure_width: float = 5.2
@export var structure_length: float = 4.6
@export var drop_height: float = 10.5
@export var cycle_duration: float = 4.6
@export var phase_offset: float = 0.0

var _debris_body: AnimatableBody3D = null
var _debris_col: CollisionShape3D = null
var _crush_area: Area3D = null
var _reticle_root: Node3D = null
var _reticle_mat: ShaderMaterial = null
var _beacon_mat: ShaderMaterial = null

var _time_accum: float = 0.0
var _crashed_this_cycle: bool = false
var _truss_height: float = 1.35


func configure(
	width: float = 5.2,
	length: float = 4.6,
	height_drop: float = 10.5,
	cycle_sec: float = 4.6,
	phase: float = 0.0
) -> FallingStructureObstacle:
	structure_width = maxf(width, 2.5)
	structure_length = maxf(length, 2.5)
	drop_height = maxf(height_drop, 5.0)
	cycle_duration = maxf(cycle_sec, 2.2)
	phase_offset = phase
	return self


func _build_obstacle() -> void:
	obstacle_id = "falling_structure"
	hazard_damage = 24.0
	add_to_group("obstacle_falling_structure")
	_time_accum = phase_offset

	var mat_steel := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.52, 0.16), 0.74, 0.28, Color.BLACK, 0.0, 0.22)
	_beacon_mat = make_status_mat(COLOR_WARNING, 2.6)
	_reticle_mat = make_holo_mat(COLOR_WARNING, 0.34, 24.0, 3.8, 2.5)

	# Ground danger reticle (outer ring + inner ring + crossbars)
	_reticle_root = Node3D.new()
	_reticle_root.name = "GroundDangerReticle"
	add_child(_reticle_root)

	var r_outer: float = maxf(structure_width, structure_length) * 0.54
	var outer_ring := MeshInstance3D.new()
	outer_ring.mesh = create_danger_ring_mesh(r_outer - 0.28, r_outer, 28, 0.05)
	outer_ring.material_override = _reticle_mat
	_reticle_root.add_child(outer_ring)

	var inner_ring := MeshInstance3D.new()
	inner_ring.mesh = create_danger_ring_mesh(r_outer * 0.44, r_outer * 0.56, 20, 0.06)
	inner_ring.material_override = _beacon_mat
	_reticle_root.add_child(inner_ring)

	for rot_y in [0.0, PI * 0.5]:
		var cross := MeshInstance3D.new()
		cross.mesh = ProceduralMeshLib.create_chamfered_deck(r_outer * 1.8, 0.04, 0.14, 0.02)
		cross.material_override = _reticle_mat
		cross.position.y = 0.04
		cross.rotation.y = float(rot_y)
		_reticle_root.add_child(cross)

	# Overhead falling sculpted truss assembly
	_debris_body = AnimatableBody3D.new()
	_debris_body.name = "FallingTruss"
	_debris_body.collision_layer = 1
	_debris_body.collision_mask = 0
	_debris_body.sync_to_physics = false
	_debris_body.position = Vector3(0.0, drop_height, 0.0)
	add_child(_debris_body)

	# Main twin longitudinal beams + 3 transverse ribs
	for sx in [-1.0, 1.0]:
		var beam := MeshInstance3D.new()
		beam.mesh = ProceduralMeshLib.create_chamfered_deck(0.62, _truss_height, structure_length, 0.14)
		beam.material_override = mat_steel
		beam.position = Vector3(float(sx) * (structure_width * 0.5 - 0.35), _truss_height * 0.5, 0.0)
		_debris_body.add_child(beam)

	for r_idx in range(3):
		var rz: float = (float(r_idx) - 1.0) * (structure_length * 0.38)
		var rib := MeshInstance3D.new()
		rib.mesh = ProceduralMeshLib.create_beveled_barrier(structure_width, _truss_height * 0.72, 0.48)
		rib.material_override = mat_steel
		rib.position = Vector3(0.0, 0.18, rz)
		_debris_body.add_child(rib)

	# Corner hazard warning beacons on the truss
	var beacon_mesh := ProceduralMeshLib.create_energy_core_mesh(0.24)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var b_mi := MeshInstance3D.new()
			b_mi.mesh = beacon_mesh
			b_mi.material_override = _beacon_mat
			b_mi.position = Vector3(float(sx) * (structure_width * 0.44), _truss_height + 0.12, float(sz) * (structure_length * 0.42))
			_debris_body.add_child(b_mi)

	_debris_col = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(structure_width, _truss_height, structure_length)
	_debris_col.shape = box
	_debris_col.position = Vector3(0.0, _truss_height * 0.5, 0.0)
	_debris_body.add_child(_debris_col)

	# Ground impact crush hazard Area3D
	var crush_shape := BoxShape3D.new()
	crush_shape.size = Vector3(structure_width, 2.2, structure_length)
	_crush_area = create_hazard_area("FallImpactArea", crush_shape, Vector3(0.0, 1.1, 0.0))
	_crush_area.body_entered.connect(_on_impact_body_entered)
	add_child(_crush_area)

	set_telegraph_state(TelegraphState.SAFE)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var phase: float = fposmod(_time_accum, cycle_duration) / cycle_duration
	_reticle_root.rotation.y += dt * 0.85

	if phase < 0.38:
		# SAFE: Suspended overhead
		_crashed_this_cycle = false
		set_telegraph_state(TelegraphState.SAFE)
		_debris_body.position = Vector3(0.0, drop_height, 0.0)
		_debris_body.rotation = Vector3.ZERO
		_debris_col.disabled = true
		_reticle_root.scale = Vector3.ONE * 0.85
		update_status_mat(_beacon_mat, COLOR_SAFE, 1.6)
		_reticle_mat.set_shader_parameter("holo_color", COLOR_SAFE)
		_reticle_mat.set_shader_parameter("alpha_base", 0.22)
	elif phase < 0.60:
		# WARNING: Pre-drop shake & pulsing amber/red reticle
		set_telegraph_state(TelegraphState.WARNING)
		var w_t: float = (phase - 0.38) / 0.22
		_debris_body.position = Vector3(
			sin(_time_accum * 48.0) * 0.14 * (0.3 + w_t),
			drop_height - w_t * 0.65,
			cos(_time_accum * 42.0) * 0.10 * (0.3 + w_t)
		)
		_debris_body.rotation.z = sin(_time_accum * 36.0) * 0.08 * (0.3 + w_t)
		_debris_col.disabled = true
		var pulse: float = 0.5 + 0.5 * sin(_time_accum * 26.0)
		_reticle_root.scale = Vector3.ONE * lerpf(0.92, 1.08, pulse)
		update_status_mat(_beacon_mat, COLOR_WARNING, 2.0 + pulse * 2.2)
		_reticle_mat.set_shader_parameter("holo_color", COLOR_WARNING)
		_reticle_mat.set_shader_parameter("alpha_base", 0.42 + pulse * 0.34)
	elif phase < 0.78:
		# DANGER: Gravity crash onto the lane + resting debris
		set_telegraph_state(TelegraphState.DANGER)
		var fall_t: float = clampf((phase - 0.60) / 0.07, 0.0, 1.0)
		_debris_body.position = Vector3(0.0, lerpf(drop_height - 0.65, 0.05, fall_t * fall_t), 0.0)
		_debris_body.rotation = Vector3.ZERO
		_debris_col.disabled = fall_t < 0.75
		_reticle_root.scale = Vector3.ONE
		update_status_mat(_beacon_mat, COLOR_DANGER, 3.2)
		_reticle_mat.set_shader_parameter("holo_color", COLOR_DANGER)
		_reticle_mat.set_shader_parameter("alpha_base", 0.74)
		if fall_t >= 0.98 and not _crashed_this_cycle:
			_crashed_this_cycle = true
			play_mech_sfx()
			spawn_obstacle_vfx_burst(global_position + Vector3(0.0, 0.4, 0.0), true)
		if fall_t >= 0.55:
			_check_impact_overlaps()
	else:
		# COOLDOWN: Retracting smoothly back overhead
		set_telegraph_state(TelegraphState.COOLDOWN)
		var ret_t: float = (phase - 0.78) / 0.22
		var smooth: float = ret_t * ret_t * (3.0 - 2.0 * ret_t)
		_debris_body.position = Vector3(0.0, lerpf(0.05, drop_height, smooth), 0.0)
		_debris_body.rotation = Vector3.ZERO
		_debris_col.disabled = true
		update_status_mat(_beacon_mat, COLOR_COOLDOWN, 1.5)
		_reticle_mat.set_shader_parameter("holo_color", COLOR_COOLDOWN)
		_reticle_mat.set_shader_parameter("alpha_base", 0.20)


func _check_impact_overlaps() -> void:
	if _crush_area == null or _debris_body.position.y > 2.6:
		return
	for b in _crush_area.get_overlapping_bodies():
		_hit_with_truss(b)


func _on_impact_body_entered(body: Node) -> void:
	if telegraph_state == TelegraphState.DANGER and _debris_body.position.y <= 2.6:
		_hit_with_truss(body)


func _hit_with_truss(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var diff: Vector3 = actor.global_position - global_position
	diff.y = 0.0
	var eject: Vector3 = diff.normalized() if diff.length_squared() > 0.04 else global_basis.x
	var kb: Vector3 = eject * 10.5 + Vector3.UP * 4.2
	apply_hazard_to_actor(actor, hazard_damage, kb, 0.38, actor.global_position + Vector3(0.0, 1.1, 0.0))
