class_name LaserGateObstacle
extends ObstacleBase
## Obstacle #1: Slide-under Laser Gate.
## - Bottom beam sits at clearance_height (~1.18m) so sliding (0.9m) cleanly clears it
##   while standing (1.8m) hits the plasma curtain.
## - Sculpted hex emitter pylons, beveled header gantry, pulsing emitter rings,
##   triple crackling plasma beams, holographic curtain, and cyan safe-slide floor guide.
## - Set pulse_cycle_sec > 0 for timed off/warning/active cycling, or 0 for continuous active slide gate.

@export var gate_width: float = 14.5
@export var clearance_height: float = 1.18
@export var beam_band_height: float = 1.75
@export var pulse_cycle_sec: float = 0.0
@export var phase_offset: float = 0.0

var _beam_root: Node3D = null
var _hazard_area: Area3D = null
var _emitter_mat: ShaderMaterial = null
var _curtain_mat: ShaderMaterial = null
var _beam_mat: ShaderMaterial = null
var _time_accum: float = 0.0
var _beams_active: bool = true


func configure(
	width: float = 14.5,
	clearance: float = 1.18,
	band_height: float = 1.75,
	cycle_sec: float = 0.0,
	phase: float = 0.0
) -> LaserGateObstacle:
	gate_width = width
	clearance_height = clearance
	beam_band_height = band_height
	pulse_cycle_sec = cycle_sec
	phase_offset = phase
	return self


func _build_obstacle() -> void:
	obstacle_id = "laser_gate"
	hazard_damage = 18.0
	add_to_group("obstacle_laser_gate")
	_time_accum = phase_offset

	var mat_armor := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.28, 0.52), 0.68, 0.25, Color.BLACK, 0.0, 0.18)
	_emitter_mat = make_status_mat(COLOR_DANGER, 2.8)
	_curtain_mat = make_holo_mat(Color(1.0, 0.14, 0.36, 1.0), 0.52, 34.0, 4.5, 2.6)
	_beam_mat = make_energy_mat(Color(1.0, 0.90, 0.94), Color(1.0, 0.12, 0.38), 22.0, 3.0)
	var mat_safe_guide := make_status_mat(COLOR_SAFE, 2.0)

	var total_h: float = clearance_height + beam_band_height + 0.65
	var half_w: float = gate_width * 0.5

	# Left & right sculpted hex emitter pylons with solid colliders
	var pylon_body := StaticBody3D.new()
	pylon_body.name = "PylonFrame"
	pylon_body.collision_layer = 1
	pylon_body.collision_mask = 0
	add_child(pylon_body)

	var pylon_mesh := ProceduralMeshLib.create_hex_pylon(0.56, total_h)
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.52
	ring_mesh.outer_radius = 0.68

	for side_i in [-1.0, 1.0]:
		var px: float = float(side_i) * half_w
		var p_mi := MeshInstance3D.new()
		p_mi.mesh = pylon_mesh
		p_mi.material_override = mat_armor
		p_mi.position = Vector3(px, 0.0, 0.0)
		pylon_body.add_child(p_mi)

		# Glowing emitter rings marking the active laser band
		for r_idx in range(3):
			var ry: float = clearance_height + (float(r_idx) / 2.0) * (beam_band_height - 0.18) + 0.09
			var r_mi := MeshInstance3D.new()
			r_mi.mesh = ring_mesh
			r_mi.material_override = _emitter_mat
			r_mi.position = Vector3(px, ry, 0.0)
			pylon_body.add_child(r_mi)

		var p_col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.58
		cyl.height = total_h
		p_col.shape = cyl
		p_col.position = Vector3(px, total_h * 0.5, 0.0)
		pylon_body.add_child(p_col)

	# Overhead beveled gantry lintel
	var header_mi := MeshInstance3D.new()
	header_mi.mesh = ProceduralMeshLib.create_beveled_barrier(gate_width + 0.9, 0.58, 0.92)
	header_mi.material_override = mat_armor
	header_mi.position = Vector3(0.0, total_h - 0.25, 0.0)
	pylon_body.add_child(header_mi)

	# Safe slide-under cyan floor guide chevrons
	var guide_strip := MeshInstance3D.new()
	guide_strip.mesh = ProceduralMeshLib.create_chamfered_deck(gate_width - 1.4, 0.05, 1.15, 0.04)
	guide_strip.material_override = mat_safe_guide
	guide_strip.position = Vector3(0.0, 0.025, 0.0)
	add_child(guide_strip)

	# Active laser beams + hologram curtain
	_beam_root = Node3D.new()
	_beam_root.name = "LaserBeams"
	add_child(_beam_root)

	var span_w: float = maxf(gate_width - 0.8, 2.0)
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.085
	beam_cyl.bottom_radius = 0.085
	beam_cyl.height = span_w
	beam_cyl.radial_segments = 10

	for b_idx in range(3):
		var by: float = clearance_height + 0.12 + (float(b_idx) / 2.0) * (beam_band_height - 0.24)
		var b_mi := MeshInstance3D.new()
		b_mi.mesh = beam_cyl
		b_mi.material_override = _beam_mat
		b_mi.position = Vector3(0.0, by, 0.0)
		b_mi.rotation.z = PI * 0.5
		_beam_root.add_child(b_mi)

	var curtain_mi := MeshInstance3D.new()
	curtain_mi.mesh = ProceduralMeshLib.create_chamfered_deck(span_w, beam_band_height, 0.22, 0.05)
	curtain_mi.material_override = _curtain_mat
	curtain_mi.position = Vector3(0.0, clearance_height + beam_band_height * 0.5, 0.0)
	_beam_root.add_child(curtain_mi)

	# Hazard Area3D strictly matching the visible laser curtain [clearance_height .. clearance_height + beam_band_height]
	var haz_shape := BoxShape3D.new()
	haz_shape.size = Vector3(span_w, beam_band_height, 0.52)
	_hazard_area = create_hazard_area("LaserHazardArea", haz_shape, Vector3(0.0, clearance_height + beam_band_height * 0.5, 0.0))
	_hazard_area.body_entered.connect(_on_laser_body_entered)
	add_child(_hazard_area)

	set_telegraph_state(TelegraphState.DANGER)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	if pulse_cycle_sec <= 0.05:
		# Always-active slide gate with subtle high-energy emitter flicker
		_beams_active = true
		var pulse: float = 2.4 + 0.7 * sin(_time_accum * 9.5)
		update_status_mat(_emitter_mat, COLOR_DANGER, pulse)
		_beam_root.visible = true
		_check_overlapping_actors()
		return

	var phase: float = fposmod(_time_accum, pulse_cycle_sec) / pulse_cycle_sec
	if phase < 0.32:
		set_telegraph_state(TelegraphState.SAFE)
		_beams_active = false
		_beam_root.visible = false
		update_status_mat(_emitter_mat, COLOR_SAFE, 1.8)
	elif phase < 0.50:
		set_telegraph_state(TelegraphState.WARNING)
		_beams_active = false
		var flick: bool = sin(_time_accum * 38.0) > 0.0
		_beam_root.visible = flick
		_curtain_mat.set_shader_parameter("holo_color", COLOR_WARNING)
		_curtain_mat.set_shader_parameter("alpha_base", 0.24 if flick else 0.08)
		update_status_mat(_emitter_mat, COLOR_WARNING, 3.2 if flick else 1.1)
	else:
		set_telegraph_state(TelegraphState.DANGER)
		_beams_active = true
		_beam_root.visible = true
		_curtain_mat.set_shader_parameter("holo_color", COLOR_DANGER)
		_curtain_mat.set_shader_parameter("alpha_base", 0.56)
		update_status_mat(_emitter_mat, COLOR_DANGER, 2.8 + 0.5 * sin(_time_accum * 12.0))
		_check_overlapping_actors()


func _check_overlapping_actors() -> void:
	if not _beams_active or _hazard_area == null:
		return
	for b in _hazard_area.get_overlapping_bodies():
		_hit_actor(b)


func _on_laser_body_entered(body: Node) -> void:
	if _beams_active:
		_hit_actor(body)


func _hit_actor(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var push_dir: Vector3 = global_basis.z # Push backward along gate normal
	push_dir.y = 0.0
	if push_dir.length_squared() < 0.01:
		push_dir = Vector3.BACK
	var kb: Vector3 = push_dir.normalized() * 8.5 + Vector3.UP * 2.2
	apply_hazard_to_actor(actor, hazard_damage, kb, 0.24, actor.global_position + Vector3(0.0, 1.35, 0.0))
