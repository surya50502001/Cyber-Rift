class_name MultiLevelPlatformObstacle
extends ObstacleBase
## Obstacle #10: Multi-Level Elevated Catwalk + Curved Launch Ramp + Lower Underpass.
## - Smooth curved launch ramp (ProceduralMeshLib.create_curved_ramp) rises from z = +(deck_length/2 + ramp_length)
##   up to the elevated chamfered catwalk deck at y = elevation.
## - Outer sculpted hex support pylons leave the lower underpass lane (y = 0 .. elevation - 0.55)
##   completely open for vertical route choice (upper fast catwalk vs. lower underpass).

@export var platform_width: float = 5.4
@export var ramp_length: float = 12.0
@export var deck_length: float = 16.0
@export var elevation: float = 3.4
@export var include_underpass_arch: bool = true

var _chevron_mat: ShaderMaterial = null
var _time_accum: float = 0.0


func configure(
	width: float = 5.4,
	ramp_len: float = 12.0,
	deck_len: float = 16.0,
	elev_y: float = 3.4,
	with_arch: bool = true
) -> MultiLevelPlatformObstacle:
	platform_width = maxf(width, 3.2)
	ramp_length = maxf(ramp_len, 6.0)
	deck_length = maxf(deck_len, 6.0)
	elevation = maxf(elev_y, 2.4)
	include_underpass_arch = with_arch
	return self


func _build_obstacle() -> void:
	obstacle_id = "multi_level_platform"
	hazard_damage = 0.0
	add_to_group("obstacle_multi_level_platform")

	var mat_deck := make_armor_mat(Color(0.16, 0.20, 0.34), Color(0.16, 0.94, 1.0), 0.62, 0.26, Color(0.04, 0.16, 0.24), 0.35, 0.22)
	var mat_pylon := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.64, 0.18), 0.70, 0.28, Color.BLACK, 0.0, 0.18)
	var mat_cyan := make_status_mat(Color(0.14, 0.96, 1.0), 2.4)
	var mat_gold := make_status_mat(Color(1.0, 0.80, 0.18), 2.2)
	_chevron_mat = make_status_mat(COLOR_SAFE, 2.4)

	var body := StaticBody3D.new()
	body.name = "MultiLevelStructure"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)

	# 1. Curved launch ramp leading up to the elevated deck (along -Z)
	var ramp_z_center: float = deck_length * 0.5 + ramp_length * 0.5
	var ramp_mesh := ProceduralMeshLib.create_curved_ramp(platform_width, ramp_length, elevation, 14)
	var ramp_mi := MeshInstance3D.new()
	ramp_mi.mesh = ramp_mesh
	ramp_mi.material_override = mat_deck
	ramp_mi.position = Vector3(0.0, 0.0, ramp_z_center)
	body.add_child(ramp_mi)

	var ramp_col := CollisionShape3D.new()
	ramp_col.shape = ramp_mesh.create_trimesh_shape()
	ramp_col.position = Vector3(0.0, 0.0, ramp_z_center)
	body.add_child(ramp_col)

	# Glowing ramp entry chevron pointing onto the upper route
	var chev_mi := MeshInstance3D.new()
	chev_mi.mesh = create_chevron_mesh(platform_width * 0.55, 1.5, 0.10)
	chev_mi.material_override = _chevron_mat
	chev_mi.position = Vector3(0.0, 0.12, ramp_z_center + ramp_length * 0.42)
	add_child(chev_mi)

	# 2. Elevated chamfered catwalk deck
	var deck_thick: float = 0.52
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = ProceduralMeshLib.create_chamfered_deck(platform_width, deck_thick, deck_length, 0.22)
	deck_mi.material_override = mat_deck
	deck_mi.position = Vector3(0.0, elevation - deck_thick * 0.5, 0.0)
	body.add_child(deck_mi)

	var deck_col := CollisionShape3D.new()
	var deck_box := BoxShape3D.new()
	deck_box.size = Vector3(platform_width, deck_thick, deck_length)
	deck_col.shape = deck_box
	deck_col.position = Vector3(0.0, elevation - deck_thick * 0.5, 0.0)
	body.add_child(deck_col)

	# Low glowing cyan side trim rails along the elevated catwalk
	for side_i in [-1.0, 1.0]:
		var sx: float = float(side_i) * (platform_width * 0.5 - 0.12)
		var rail := MeshInstance3D.new()
		rail.mesh = ProceduralMeshLib.create_chamfered_deck(0.18, 0.28, deck_length, 0.05)
		rail.material_override = mat_cyan
		rail.position = Vector3(sx, elevation + 0.12, 0.0)
		body.add_child(rail)

	# 3. Sculpted outer support pylons leaving the lower underpass wide open!
	var pylon_h: float = maxf(elevation - deck_thick, 1.8)
	var pylon_mesh := ProceduralMeshLib.create_hex_pylon(0.32, pylon_h)
	var px_off: float = platform_width * 0.5 - 0.34
	for pz in [-deck_length * 0.40, 0.0, deck_length * 0.40]:
		for side_i in [-1.0, 1.0]:
			var p_mi := MeshInstance3D.new()
			p_mi.mesh = pylon_mesh
			p_mi.material_override = mat_pylon
			p_mi.position = Vector3(float(side_i) * px_off, 0.0, float(pz))
			body.add_child(p_mi)

			var p_col := CollisionShape3D.new()
			var p_cyl := CylinderShape3D.new()
			p_cyl.radius = 0.34
			p_cyl.height = pylon_h
			p_col.shape = p_cyl
			p_col.position = Vector3(float(side_i) * px_off, pylon_h * 0.5, float(pz))
			body.add_child(p_col)

	# 4. Warm gold underpass guide strip + optional parabolic portal arch over exit
	var under_strip := MeshInstance3D.new()
	under_strip.mesh = ProceduralMeshLib.create_chamfered_deck(platform_width * 0.45, 0.05, deck_length * 0.85, 0.03)
	under_strip.material_override = mat_gold
	under_strip.position = Vector3(0.0, 0.03, 0.0)
	add_child(under_strip)

	if include_underpass_arch:
		var arch_mi := MeshInstance3D.new()
		arch_mi.mesh = ProceduralMeshLib.create_parabolic_arch(platform_width + 0.8, elevation + 2.4, 0.28, 16, 8)
		arch_mi.material_override = mat_cyan
		arch_mi.position = Vector3(0.0, 0.0, -deck_length * 0.48)
		add_child(arch_mi)

	set_telegraph_state(TelegraphState.SAFE)


func _physics_process(dt: float) -> void:
	_time_accum += dt
	var pulse: float = 2.0 + 0.9 * sin(_time_accum * 6.5)
	update_status_mat(_chevron_mat, COLOR_SAFE, pulse)
