class_name WallRunPanelObstacle
extends ObstacleBase
## Obstacle #7: Glowing Neon Billboard / Holo-Rail Wall-Run Panel.
## - Solid StaticBody3D registered in "wallrun_surface" group so PlayerController wall-runs seamlessly.
## - Sculpted chamfered armored backing, glowing cyan holo-rail face, top/bottom neon guide rails,
##   and sequential animated directional chevrons pointing forward (-Z) to guide vertical traversal.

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


func _build_obstacle() -> void:
	obstacle_id = "wallrun_panel"
	hazard_damage = 0.0
	add_to_group("obstacle_wallrun_panel")

	var mat_back := make_armor_mat(COLOR_ARMOR_DARK, Color(0.12, 0.94, 1.0), 0.68, 0.26, Color.BLACK, 0.0, 0.20)
	var mat_rail := make_status_mat(Color(0.12, 0.96, 1.0), 2.6)
	var mat_holo := make_holo_mat(Color(0.10, 0.94, 1.0, 1.0), 0.44, 24.0, 4.2, 2.4)

	_wall_body = StaticBody3D.new()
	_wall_body.name = "WallRunSurface"
	_wall_body.collision_layer = 1
	_wall_body.collision_mask = 0
	_wall_body.add_to_group("wallrun_surface")
	_wall_body.position = Vector3(0.0, elevation + panel_height * 0.5, 0.0)
	add_child(_wall_body)

	# Chamfered structural backing
	var back_mi := MeshInstance3D.new()
	back_mi.mesh = ProceduralMeshLib.create_chamfered_deck(panel_thickness, panel_height, panel_length, 0.16)
	back_mi.material_override = mat_back
	_wall_body.add_child(back_mi)

	# Glowing holo-rail face oriented inward toward track (-X when side=+1, +X when side=-1)
	var inward_x: float = -side * (panel_thickness * 0.5 + 0.03)
	var face_quad := QuadMesh.new()
	face_quad.size = Vector2(panel_length - 0.4, panel_height - 0.55)
	var face_mi := MeshInstance3D.new()
	face_mi.mesh = face_quad
	face_mi.material_override = mat_holo
	face_mi.position = Vector3(inward_x, 0.0, 0.0)
	face_mi.rotation.y = -PI * 0.5 if side > 0.0 else PI * 0.5
	_wall_body.add_child(face_mi)

	# Top & bottom neon grip guide rails
	for y_s in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		rail.mesh = ProceduralMeshLib.create_chamfered_deck(panel_thickness + 0.14, 0.22, panel_length + 0.2, 0.06)
		rail.material_override = mat_rail
		rail.position = Vector3(0.0, float(y_s) * (panel_height * 0.5 - 0.12), 0.0)
		_wall_body.add_child(rail)

	# 4 sequential animated directional chevrons flowing forward along -Z
	var chev_mesh := create_chevron_mesh(1.55, 1.25, 0.12)
	var chev_count: int = 4
	for i in range(chev_count):
		var c_mat := make_status_mat(COLOR_SAFE, 1.8)
		_chevron_mats.append(c_mat)
		var cz: float = lerpf(panel_length * 0.36, -panel_length * 0.36, float(i) / float(chev_count - 1))
		var chev := MeshInstance3D.new()
		chev.mesh = chev_mesh
		chev.material_override = c_mat
		chev.position = Vector3(inward_x - side * 0.06, 0.0, cz)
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
		var col: Color = COLOR_SAFE.lerp(Color(0.25, 0.96, 1.0), wave)
		update_status_mat(_chevron_mats[i], col, 1.4 + wave * 2.4)
