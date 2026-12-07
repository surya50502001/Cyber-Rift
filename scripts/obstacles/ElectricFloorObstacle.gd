class_name ElectricFloorObstacle
extends ObstacleBase
## Obstacle #6: Recessed Electrified Shock-Grid Floor Panel.
## - Recessed metallic shock-grid deck with raised conductor rails & corner Tesla insulators.
## - Telegraphs with rising electric blue sparks before electrifying (jump over!).
## - Hazard Area3D extends up to y = 1.05m so jumping cleanly clears the shock field.

@export var panel_width: float = 7.6
@export var panel_length: float = 6.0
@export var cycle_duration: float = 3.8
@export var phase_offset: float = 0.0

var _hazard_area: Area3D = null
var _arc_root: Node3D = null
var _sparks: GPUParticles3D = null
var _rail_mat: ShaderMaterial = null
var _field_mat: ShaderMaterial = null
var _time_accum: float = 0.0
var _is_electrified: bool = false


func configure(
	width: float = 7.6,
	length: float = 6.0,
	cycle_sec: float = 3.8,
	phase: float = 0.0
) -> ElectricFloorObstacle:
	panel_width = width
	panel_length = length
	cycle_duration = maxf(cycle_sec, 1.8)
	phase_offset = phase
	return self


func _build_obstacle() -> void:
	obstacle_id = "electric_floor"
	hazard_damage = 18.0
	add_to_group("obstacle_electric_floor")
	_time_accum = phase_offset

	var mat_frame := make_armor_mat(COLOR_ARMOR_DARK, Color(0.18, 0.85, 1.0), 0.72, 0.28, Color.BLACK, 0.0, 0.20)
	_rail_mat = make_status_mat(COLOR_COOLDOWN, 1.2)
	_field_mat = make_holo_mat(Color(0.16, 0.86, 1.0, 1.0), 0.14, 30.0, 6.0, 2.6)
	var mat_arc := make_energy_mat(Color(0.85, 0.98, 1.0), Color(0.10, 0.72, 1.0), 26.0, 3.2)

	# Recessed metallic shock-grid base
	var base_mi := MeshInstance3D.new()
	base_mi.mesh = ProceduralMeshLib.create_chamfered_deck(panel_width, 0.12, panel_length, 0.08)
	base_mi.material_override = mat_frame
	base_mi.position = Vector3(0.0, 0.04, 0.0)
	add_child(base_mi)

	# 5 conductor rails across the shock-grid
	var rail_count: int = 5
	for i in range(rail_count):
		var t: float = (float(i) / float(rail_count - 1)) - 0.5
		var rz: float = t * (panel_length - 1.1)
		var rail := MeshInstance3D.new()
		rail.mesh = ProceduralMeshLib.create_beveled_barrier(panel_width - 0.8, 0.14, 0.24)
		rail.material_override = _rail_mat
		rail.position = Vector3(0.0, 0.06, rz)
		add_child(rail)

	# 4 corner Tesla insulator pylons
	var pylon_mesh := ProceduralMeshLib.create_hex_pylon(0.26, 0.72)
	var hx: float = panel_width * 0.5 - 0.26
	var hz: float = panel_length * 0.5 - 0.26
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var p := MeshInstance3D.new()
			p.mesh = pylon_mesh
			p.material_override = mat_frame
			p.position = Vector3(float(sx) * hx, 0.0, float(sz) * hz)
			add_child(p)

			var cap := MeshInstance3D.new()
			cap.mesh = ProceduralMeshLib.create_energy_core_mesh(0.20)
			cap.material_override = _rail_mat
			cap.position = Vector3(float(sx) * hx, 0.86, float(sz) * hz)
			add_child(cap)

	# Active plasma shock arcs + holographic floor field
	_arc_root = Node3D.new()
	_arc_root.name = "ElectricArcs"
	_arc_root.visible = false
	add_child(_arc_root)

	var field_mi := MeshInstance3D.new()
	field_mi.mesh = ProceduralMeshLib.create_chamfered_deck(panel_width - 0.4, 0.16, panel_length - 0.4, 0.05)
	field_mi.material_override = _field_mat
	field_mi.position = Vector3(0.0, 0.18, 0.0)
	_arc_root.add_child(field_mi)

	var arc_cyl := CylinderMesh.new()
	arc_cyl.top_radius = 0.06
	arc_cyl.bottom_radius = 0.06
	arc_cyl.height = panel_width - 0.8
	arc_cyl.radial_segments = 8

	for a_idx in range(3):
		var az: float = (float(a_idx) - 1.0) * (panel_length * 0.30)
		var arc := MeshInstance3D.new()
		arc.mesh = arc_cyl
		arc.material_override = mat_arc
		arc.position = Vector3(0.0, 0.42 + float(a_idx % 2) * 0.18, az)
		arc.rotation.z = PI * 0.5
		_arc_root.add_child(arc)

	# Rising electric blue telegraph sparks (GPUParticles3D)
	_sparks = GPUParticles3D.new()
	_sparks.name = "WarningSparks"
	_sparks.amount = 24
	_sparks.lifetime = 0.48
	_sparks.emitting = false
	var p_mat := ParticleProcessMaterial.new()
	p_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p_mat.emission_box_extents = Vector3(panel_width * 0.44, 0.1, panel_length * 0.44)
	p_mat.direction = Vector3.UP
	p_mat.spread = 22.0
	p_mat.initial_velocity_min = 2.6
	p_mat.initial_velocity_max = 5.4
	p_mat.gravity = Vector3(0.0, -3.5, 0.0)
	_sparks.process_material = p_mat

	var spark_mesh := CylinderMesh.new()
	spark_mesh.top_radius = 0.025
	spark_mesh.bottom_radius = 0.05
	spark_mesh.height = 0.38
	spark_mesh.radial_segments = 6
	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.albedo_color = Color(0.32, 0.94, 1.0, 1.0)
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mesh.material = spark_mat
	_sparks.draw_pass_1 = spark_mesh
	_sparks.position = Vector3(0.0, 0.18, 0.0)
	add_child(_sparks)

	# Hazard Area3D (0..1.05m high so a standard jump clears it cleanly!)
	var haz_shape := BoxShape3D.new()
	haz_shape.size = Vector3(panel_width - 0.3, 1.05, panel_length - 0.3)
	_hazard_area = create_hazard_area("ElectricHazardArea", haz_shape, Vector3(0.0, 0.525, 0.0))
	_hazard_area.body_entered.connect(_on_shock_body_entered)
	add_child(_hazard_area)

	set_telegraph_state(TelegraphState.SAFE)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var phase: float = fposmod(_time_accum, cycle_duration) / cycle_duration

	if phase < 0.42:
		set_telegraph_state(TelegraphState.SAFE)
		_is_electrified = false
		_arc_root.visible = false
		_sparks.emitting = false
		update_status_mat(_rail_mat, COLOR_SAFE, 1.2)
	elif phase < 0.64:
		set_telegraph_state(TelegraphState.WARNING)
		_is_electrified = false
		_arc_root.visible = false
		_sparks.emitting = true
		var flick: float = 1.6 + 1.8 * absf(sin(_time_accum * 26.0))
		update_status_mat(_rail_mat, Color(0.28, 0.88, 1.0), flick)
	elif phase < 0.92:
		set_telegraph_state(TelegraphState.DANGER)
		_is_electrified = true
		_arc_root.visible = true
		_sparks.emitting = true
		update_status_mat(_rail_mat, Color(0.38, 0.96, 1.0), 3.4)
		_field_mat.set_shader_parameter("alpha_base", 0.58)
		_check_shock_overlaps()
	else:
		set_telegraph_state(TelegraphState.COOLDOWN)
		_is_electrified = false
		_arc_root.visible = false
		_sparks.emitting = false
		update_status_mat(_rail_mat, COLOR_COOLDOWN, 1.1)


func _check_shock_overlaps() -> void:
	if not _is_electrified or _hazard_area == null:
		return
	for b in _hazard_area.get_overlapping_bodies():
		_shock_actor(b)


func _on_shock_body_entered(body: Node) -> void:
	if _is_electrified:
		_shock_actor(body)


func _shock_actor(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var kb: Vector3 = global_basis.z * 5.0 + Vector3.UP * 5.8
	apply_hazard_to_actor(actor, hazard_damage, kb, 0.26, actor.global_position + Vector3(0.0, 0.6, 0.0))
