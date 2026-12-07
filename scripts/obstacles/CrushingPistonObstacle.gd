class_name CrushingPistonObstacle
extends ObstacleBase
## Obstacle #2: Heavy Industrial Crushing Hydraulic Piston.
## - Overhead beveled gantry with twin hydraulic rams & heavy trapezoidal press head.
## - Glowing floor hazard zone flashes amber during WARNING telegraph with pre-drop piston shudder
##   before slamming down cleanly, leaving generous timed safe pass-through windows.

@export var piston_width: float = 4.8
@export var piston_depth: float = 4.0
@export var raised_height: float = 4.8
@export var cycle_duration: float = 3.8
@export var phase_offset: float = 0.0

var _press_body: AnimatableBody3D = null
var _crush_area: Area3D = null
var _ram_left: MeshInstance3D = null
var _ram_right: MeshInstance3D = null
var _floor_mat: ShaderMaterial = null
var _status_mat: ShaderMaterial = null
var _time_accum: float = 0.0
var _slammed_this_cycle: bool = false
var _press_height: float = 1.45


func configure(
	width: float = 4.8,
	depth: float = 4.0,
	height_clear: float = 4.8,
	cycle_sec: float = 3.8,
	phase: float = 0.0
) -> CrushingPistonObstacle:
	piston_width = width
	piston_depth = depth
	raised_height = height_clear
	cycle_duration = maxf(cycle_sec, 1.8)
	phase_offset = phase
	return self


func _build_obstacle() -> void:
	obstacle_id = "crushing_piston"
	hazard_damage = 26.0
	add_to_group("obstacle_crushing_piston")
	_time_accum = phase_offset

	var mat_armor := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.62, 0.16), 0.72, 0.26, Color.BLACK, 0.0, 0.20)
	var mat_ram := make_armor_mat(Color(0.42, 0.46, 0.56), Color(0.7, 0.9, 1.0), 0.85, 0.18, Color.BLACK, 0.0, 0.08)
	_status_mat = make_status_mat(COLOR_SAFE, 2.2)
	_floor_mat = make_holo_mat(COLOR_SAFE, 0.34, 18.0, 2.0, 2.2)

	var gantry_h: float = raised_height + _press_height + 1.1
	var half_span: float = piston_width * 0.5 + 0.65

	# Static overhead gantry frame (side columns + top crossbeam)
	var gantry := StaticBody3D.new()
	gantry.name = "GantryFrame"
	gantry.collision_layer = 1
	gantry.collision_mask = 0
	add_child(gantry)

	var col_mesh := ProceduralMeshLib.create_hex_pylon(0.48, gantry_h)
	for side_i in [-1.0, 1.0]:
		var cx: float = float(side_i) * half_span
		var c_mi := MeshInstance3D.new()
		c_mi.mesh = col_mesh
		c_mi.material_override = mat_armor
		c_mi.position = Vector3(cx, 0.0, 0.0)
		gantry.add_child(c_mi)

		var c_col := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.48
		cyl.height = gantry_h
		c_col.shape = cyl
		c_col.position = Vector3(cx, gantry_h * 0.5, 0.0)
		gantry.add_child(c_col)

	var top_beam := MeshInstance3D.new()
	top_beam.mesh = ProceduralMeshLib.create_chamfered_deck(piston_width + 2.2, 0.85, piston_depth + 0.6, 0.22)
	top_beam.material_override = mat_armor
	top_beam.position = Vector3(0.0, gantry_h, 0.0)
	gantry.add_child(top_beam)

	# Glowing floor hazard zone pad directly beneath piston
	var floor_pad := MeshInstance3D.new()
	floor_pad.mesh = ProceduralMeshLib.create_chamfered_deck(piston_width + 0.25, 0.06, piston_depth + 0.25, 0.05)
	floor_pad.material_override = _floor_mat
	floor_pad.position = Vector3(0.0, 0.03, 0.0)
	add_child(floor_pad)

	var floor_ring := MeshInstance3D.new()
	floor_ring.mesh = create_danger_ring_mesh(minf(piston_width, piston_depth) * 0.36, minf(piston_width, piston_depth) * 0.48, 20, 0.05)
	floor_ring.material_override = _status_mat
	add_child(floor_ring)

	# Twin hydraulic guide rams connecting gantry to press head
	var ram_cyl := CylinderMesh.new()
	ram_cyl.top_radius = 0.22
	ram_cyl.bottom_radius = 0.22
	ram_cyl.height = 1.0
	ram_cyl.radial_segments = 10

	_ram_left = MeshInstance3D.new()
	_ram_left.mesh = ram_cyl
	_ram_left.material_override = mat_ram
	add_child(_ram_left)

	_ram_right = MeshInstance3D.new()
	_ram_right.mesh = ram_cyl
	_ram_right.material_override = mat_ram
	add_child(_ram_right)

	# Heavy sculpted press head (AnimatableBody3D so physics pushes/blocks accurately)
	_press_body = AnimatableBody3D.new()
	_press_body.name = "PistonHead"
	_press_body.collision_layer = 1
	_press_body.collision_mask = 0
	_press_body.sync_to_physics = false
	_press_body.position = Vector3(0.0, raised_height, 0.0)
	add_child(_press_body)

	var head_mi := MeshInstance3D.new()
	head_mi.mesh = ProceduralMeshLib.create_chamfered_deck(piston_width, _press_height, piston_depth, 0.32)
	head_mi.material_override = mat_armor
	head_mi.position = Vector3(0.0, _press_height * 0.5, 0.0)
	_press_body.add_child(head_mi)

	# Glowing hazard bands on front & back of press head
	for z_side in [-1.0, 1.0]:
		var band := MeshInstance3D.new()
		band.mesh = ProceduralMeshLib.create_beveled_barrier(piston_width - 0.35, 0.30, 0.22)
		band.material_override = _status_mat
		band.position = Vector3(0.0, 0.18, float(z_side) * (piston_depth * 0.5 - 0.06))
		_press_body.add_child(band)

	var head_col := CollisionShape3D.new()
	var head_box := BoxShape3D.new()
	head_box.size = Vector3(piston_width, _press_height, piston_depth)
	head_col.shape = head_box
	head_col.position = Vector3(0.0, _press_height * 0.5, 0.0)
	_press_body.add_child(head_col)

	# Crush hazard Area3D underneath the piston head
	var crush_shape := BoxShape3D.new()
	crush_shape.size = Vector3(piston_width - 0.25, 1.85, piston_depth - 0.25)
	_crush_area = create_hazard_area("CrushHazardArea", crush_shape, Vector3(0.0, 0.95, 0.0))
	_crush_area.body_entered.connect(_on_crush_body_entered)
	add_child(_crush_area)

	_update_rams(raised_height)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var phase: float = fposmod(_time_accum, cycle_duration) / cycle_duration
	var target_y: float = raised_height

	if phase < 0.44:
		# SAFE pass-through window
		_slammed_this_cycle = false
		set_telegraph_state(TelegraphState.SAFE)
		target_y = raised_height
		update_status_mat(_status_mat, COLOR_SAFE, 1.8)
		_floor_mat.set_shader_parameter("holo_color", COLOR_SAFE)
		_floor_mat.set_shader_parameter("alpha_base", 0.24)
	elif phase < 0.64:
		# WARNING telegraph: flashing amber + hydraulic pre-drop shudder
		set_telegraph_state(TelegraphState.WARNING)
		var warn_t: float = (phase - 0.44) / 0.20
		var shudder: float = sin(_time_accum * 54.0) * 0.10 * (0.4 + warn_t)
		target_y = raised_height - warn_t * 0.35 + shudder
		var flash: float = 0.5 + 0.5 * sin(_time_accum * 26.0)
		update_status_mat(_status_mat, COLOR_WARNING, 1.8 + flash * 2.2)
		_floor_mat.set_shader_parameter("holo_color", COLOR_WARNING)
		_floor_mat.set_shader_parameter("alpha_base", 0.36 + flash * 0.38)
	elif phase < 0.80:
		# DANGER slam down!
		set_telegraph_state(TelegraphState.DANGER)
		var slam_t: float = clampf((phase - 0.64) / 0.06, 0.0, 1.0)
		target_y = lerpf(raised_height - 0.35, 0.05, slam_t * slam_t)
		update_status_mat(_status_mat, COLOR_DANGER, 3.2)
		_floor_mat.set_shader_parameter("holo_color", COLOR_DANGER)
		_floor_mat.set_shader_parameter("alpha_base", 0.72)
		if slam_t >= 0.98 and not _slammed_this_cycle:
			_slammed_this_cycle = true
			play_mech_sfx()
			spawn_obstacle_vfx_burst(global_position + Vector3(0.0, 0.25, 0.0), true)
		_check_crush_overlaps()
	else:
		# COOLDOWN hydraulic retraction back up
		set_telegraph_state(TelegraphState.COOLDOWN)
		var ret_t: float = (phase - 0.80) / 0.20
		target_y = lerpf(0.05, raised_height, ret_t * ret_t * (3.0 - 2.0 * ret_t))
		update_status_mat(_status_mat, COLOR_COOLDOWN, 1.6)
		_floor_mat.set_shader_parameter("holo_color", COLOR_COOLDOWN)
		_floor_mat.set_shader_parameter("alpha_base", 0.26)

	_press_body.position.y = target_y
	_update_rams(target_y)


func _update_rams(press_y: float) -> void:
	var gantry_top_y: float = raised_height + _press_height + 1.0
	var head_top_y: float = press_y + _press_height
	var ram_len: float = maxf(gantry_top_y - head_top_y, 0.2)
	var mid_y: float = head_top_y + ram_len * 0.5
	var x_off: float = piston_width * 0.28
	_ram_left.position = Vector3(-x_off, mid_y, 0.0)
	_ram_left.scale = Vector3(1.0, ram_len, 1.0)
	_ram_right.position = Vector3(x_off, mid_y, 0.0)
	_ram_right.scale = Vector3(1.0, ram_len, 1.0)


func _check_crush_overlaps() -> void:
	if _crush_area == null or _press_body.position.y > 2.2:
		return
	for b in _crush_area.get_overlapping_bodies():
		_crush_actor(b)


func _on_crush_body_entered(body: Node) -> void:
	if telegraph_state == TelegraphState.DANGER and _press_body.position.y <= 2.2:
		_crush_actor(body)


func _crush_actor(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var diff: Vector3 = actor.global_position - global_position
	diff.y = 0.0
	var eject: Vector3 = diff.normalized() if diff.length_squared() > 0.04 else global_basis.x
	var kb: Vector3 = eject * 11.5 + Vector3.UP * 3.8
	apply_hazard_to_actor(actor, hazard_damage, kb, 0.40, actor.global_position + Vector3(0.0, 1.0, 0.0))
