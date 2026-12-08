class_name WallRunPanelObstacle
extends ObstacleBase
## Obstacle #7: Industrial Cyber-Rail Wall-Run Panel.
## - Solid StaticBody3D registered in "wallrun_surface" group so PlayerController wall-runs seamlessly.
## - Heavy steel backing frame, vertical stanchions/clamps, diagonal rear gusset braces,
##   controlled cyan holo-rail bays, toned-down top/bottom guide rails, and sequential
##   directional chevrons pointing forward (-Z).

@export var panel_length: float = 16.0
@export var panel_height: float = 4.6
@export var panel_thickness: float = 0.75
@export var side: float = 1.0 # +1.0 = right-side wall (faces -X), -1.0 = left-side wall (faces +X)
@export var elevation: float = 0.55

var _wall_body: StaticBody3D = null
var _chevron_mats: Array[ShaderMaterial] = []
var _time_accum: float = 0.0


func configure(
	length: float = 16.0,
	height: float = 4.6,
	wall_side: float = 1.0,
	elev_y: float = 0.55,
	thickness: float = 0.75
) -> WallRunPanelObstacle:
	panel_length = maxf(length, 4.0)
	panel_height = maxf(height, 2.5)
	side = 1.0 if wall_side >= 0.0 else -1.0
	elevation = elev_y
	panel_thickness = maxf(thickness, 0.4)
	return self


func _make_industrial_mat(albedo: Color, rim: Color, metallic: float, roughness: float, rim_strength: float) -> ShaderMaterial:
	var mat := make_armor_mat(albedo, rim, metallic, roughness, Color.BLACK, 0.0, 0.18)
	mat.set_shader_parameter("rim_strength", rim_strength)
	mat.set_shader_parameter("shadow_tint", Color(0.08, 0.07, 0.09, 1.0))
	return mat


func _build_obstacle() -> void:
	obstacle_id = "wallrun_panel"
	hazard_damage = 0.0
	add_to_group("obstacle_wallrun_panel")

	var mat_back := _make_industrial_mat(Color(0.14, 0.15, 0.18), Color(0.28, 0.42, 0.48), 0.34, 0.80, 0.20)
	var mat_clamp := _make_industrial_mat(Color(0.11, 0.11, 0.13), Color(0.32, 0.30, 0.28), 0.28, 0.86, 0.15)
	var mat_rust_brace := _make_industrial_mat(Color(0.23, 0.14, 0.10), Color(0.34, 0.22, 0.14), 0.20, 0.90, 0.12)

	var mat_rail := make_status_mat(Color(0.12, 0.86, 0.94), 1.05)
	mat_rail.set_shader_parameter("roughness_val", 0.44)
	mat_rail.set_shader_parameter("rim_strength", 0.26)

	var mat_holo := make_holo_mat(Color(0.10, 0.84, 0.94, 1.0), 0.30, 26.0, 3.6, 1.15)

	_wall_body = StaticBody3D.new()
	_wall_body.name = "WallRunSurface"
	_wall_body.collision_layer = 1
	_wall_body.collision_mask = 0
	_wall_body.add_to_group("wallrun_surface")
	_wall_body.position = Vector3(0.0, elevation + panel_height * 0.5, 0.0)
	add_child(_wall_body)

	# Chamfered industrial steel backing plate
	var back_mi := MeshInstance3D.new()
	back_mi.mesh = ProceduralMeshLib.create_chamfered_deck(panel_thickness, panel_height, panel_length, 0.16)
	back_mi.material_override = mat_back
	_wall_body.add_child(back_mi)

	# Controlled holo-rail face oriented inward toward track (-X when side=+1, +X when side=-1)
	var inward_x: float = -side * (panel_thickness * 0.5 + 0.03)
	var outer_x: float = side * (panel_thickness * 0.5)
	var face_quad := QuadMesh.new()
	face_quad.size = Vector2(panel_length - 0.5, panel_height - 0.65)
	var face_mi := MeshInstance3D.new()
	face_mi.mesh = face_quad
	face_mi.material_override = mat_holo
	face_mi.position = Vector3(inward_x, 0.0, 0.0)
	face_mi.rotation.y = -PI * 0.5 if side > 0.0 else PI * 0.5
	_wall_body.add_child(face_mi)

	# Top & bottom heavy steel C-channel housings + toned-down cyan guide rails
	var housing_mesh := ProceduralMeshLib.create_chamfered_deck(panel_thickness + 0.18, 0.30, panel_length + 0.30, 0.05)
	var rail_mesh := ProceduralMeshLib.create_chamfered_deck(panel_thickness + 0.10, 0.14, panel_length + 0.16, 0.04)
	for y_s in [-1.0, 1.0]:
		var housing := MeshInstance3D.new()
		housing.mesh = housing_mesh
		housing.material_override = mat_clamp
		housing.position = Vector3(side * 0.05, float(y_s) * (panel_height * 0.5 - 0.04), 0.0)
		_wall_body.add_child(housing)

		var rail := MeshInstance3D.new()
		rail.mesh = rail_mesh
		rail.material_override = mat_rail
		rail.position = Vector3(-side * 0.04, float(y_s) * (panel_height * 0.5 - 0.22), 0.0)
		_wall_body.add_child(rail)

	# End-cap industrial steel bumpers framing the front & back of the panel
	var end_cap_mesh := ProceduralMeshLib.create_chamfered_deck(panel_thickness + 0.22, panel_height + 0.10, 0.36, 0.06)
	for z_s in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		cap.mesh = end_cap_mesh
		cap.material_override = mat_clamp
		cap.position = Vector3(side * 0.04, 0.0, float(z_s) * (panel_length * 0.5 - 0.10))
		_wall_body.add_child(cap)

	# Structural backing braces, vertical stanchions, rear gusset struts & wraparound clamps
	var brace_count: int = 5
	var full_stand_h: float = panel_height + elevation + 0.20
	var stanchion_mesh := ProceduralMeshLib.create_chamfered_deck(0.42, full_stand_h, 0.38, 0.05)
	var foot_mesh := ProceduralMeshLib.create_chamfered_deck(1.25, 0.24, 0.76, 0.04)
	var strut_mesh := ProceduralMeshLib.create_chamfered_deck(0.24, 2.15, 0.24, 0.03)
	var clamp_collar_mesh := ProceduralMeshLib.create_chamfered_deck(panel_thickness + 0.28, 0.38, 0.44, 0.05)
	var mullion_mesh := ProceduralMeshLib.create_chamfered_deck(0.08, panel_height - 0.48, 0.16, 0.02)

	for i in range(brace_count):
		var t: float = float(i) / float(brace_count - 1) - 0.5
		var bz: float = t * (panel_length - 1.6)

		# Heavy vertical outer stanchion extending down to deck level
		var stanchion := MeshInstance3D.new()
		stanchion.mesh = stanchion_mesh
		stanchion.material_override = mat_clamp if i % 2 == 0 else mat_rust_brace
		stanchion.position = Vector3(outer_x + side * 0.24, -elevation * 0.5 + 0.05, bz)
		_wall_body.add_child(stanchion)

		# Anchor base foot at deck level
		var foot := MeshInstance3D.new()
		foot.mesh = foot_mesh
		foot.material_override = mat_rust_brace
		foot.position = Vector3(outer_x + side * 0.55, -(panel_height * 0.5 + elevation) + 0.12, bz)
		_wall_body.add_child(foot)

		# Diagonal rear gusset strut bracing the panel against the anchor base foot
		var strut := MeshInstance3D.new()
		strut.mesh = strut_mesh
		strut.material_override = mat_rust_brace
		strut.position = Vector3(outer_x + side * 0.52, -(panel_height * 0.5 + elevation) + 0.98, bz)
		strut.rotation.z = side * 0.44
		_wall_body.add_child(strut)

		# Top & bottom steel clamp collars gripping the rail frame
		for y_s in [-1.0, 1.0]:
			var collar := MeshInstance3D.new()
			collar.mesh = clamp_collar_mesh
			collar.material_override = mat_clamp
			collar.position = Vector3(side * 0.06, float(y_s) * (panel_height * 0.5 - 0.12), bz)
			_wall_body.add_child(collar)

		# Slim vertical bay divider mullion across the inward face to break up the solid cyan span
		if i > 0 and i < brace_count - 1:
			var mullion := MeshInstance3D.new()
			mullion.mesh = mullion_mesh
			mullion.material_override = mat_clamp
			mullion.position = Vector3(inward_x - side * 0.01, 0.0, bz)
			_wall_body.add_child(mullion)

	# Horizontal rear cross-tie beam linking the vertical stanchions
	var cross_beam := MeshInstance3D.new()
	cross_beam.mesh = ProceduralMeshLib.create_chamfered_deck(0.28, 0.34, panel_length - 0.6, 0.04)
	cross_beam.material_override = mat_rust_brace
	cross_beam.position = Vector3(outer_x + side * 0.32, 0.15, 0.0)
	_wall_body.add_child(cross_beam)

	# 4 sequential animated directional chevrons flowing forward along -Z
	var chev_mesh := create_chevron_mesh(1.45, 1.15, 0.10)
	var chev_count: int = 4
	for i in range(chev_count):
		var c_mat := make_status_mat(COLOR_SAFE, 0.95)
		c_mat.set_shader_parameter("roughness_val", 0.46)
		c_mat.set_shader_parameter("rim_strength", 0.24)
		_chevron_mats.append(c_mat)
		var cz: float = lerpf(panel_length * 0.36, -panel_length * 0.36, float(i) / float(chev_count - 1))
		var chev := MeshInstance3D.new()
		chev.mesh = chev_mesh
		chev.material_override = c_mat
		chev.position = Vector3(inward_x - side * 0.05, 0.0, cz)
		# Rotate chevron so its flat face sits parallel to the YZ wall and its arrow tip points toward -Z
		chev.rotation.z = PI * 0.5 if side > 0.0 else -PI * 0.5
		_wall_body.add_child(chev)

	# Matching solid collision shape (flush with visual wall)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(panel_thickness, panel_height, panel_length)
	col.shape = box
	_wall_body.add_child(col)

	set_telegraph_state(TelegraphState.SAFE)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var n: int = _chevron_mats.size()
	for i in range(n):
		var wave: float = sin(_time_accum * 6.0 - float(i) * 1.15) * 0.5 + 0.5
		var col: Color = COLOR_SAFE.lerp(Color(0.22, 0.88, 0.96), wave)
		update_status_mat(_chevron_mats[i], col, 0.75 + wave * 0.65)
