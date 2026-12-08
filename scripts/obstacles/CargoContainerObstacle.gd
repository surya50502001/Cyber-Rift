class_name CargoContainerObstacle
extends ObstacleBase
## Obstacle #5: Static Angled Weathered Industrial Cyber-Freight Cargo Container.
## - Dark oxidized/painted steel hull with dirty rust/charcoal corrugated ribs,
##   weathered corner bumper pylons, subtle recessed hazard markings, and a controlled
##   muted-green/amber vaultable roof edge strip.
## - Blocks 1-2 lanes so players dodge into open lanes or jump/vault onto the roof.

@export var container_width: float = 4.2
@export var container_height: float = 2.35
@export var container_length: float = 7.4
@export var yaw_angle_deg: float = 10.0
@export var accent_color: Color = Color(1.0, 0.56, 0.12, 1.0)

var _body: StaticBody3D = null


func configure(
	width: float = 4.2,
	height: float = 2.35,
	length: float = 7.4,
	angle_deg: float = 10.0,
	accent: Color = Color(1.0, 0.56, 0.12, 1.0)
) -> CargoContainerObstacle:
	container_width = width
	container_height = height
	container_length = length
	yaw_angle_deg = angle_deg
	accent_color = accent
	return self


func _make_weathered_mat(
	albedo: Color,
	rim: Color,
	metallic: float,
	roughness: float,
	rim_strength: float,
	panel_strength: float,
	emission: Color = Color.BLACK,
	emission_strength: float = 0.0
) -> ShaderMaterial:
	var mat := make_armor_mat(albedo, rim, metallic, roughness, emission, emission_strength, panel_strength)
	mat.set_shader_parameter("rim_strength", rim_strength)
	mat.set_shader_parameter("shadow_tint", Color(0.08, 0.07, 0.09, 1.0))
	return mat


func _build_obstacle() -> void:
	obstacle_id = "cargo_container"
	hazard_damage = 0.0
	add_to_group("obstacle_cargo_container")

	# Derive a muted, weathered painted-steel hull color from accent_color so containers
	# keep subtle color identity without neon blowout.
	var hull_albedo := Color(0.14, 0.16, 0.18).lerp(accent_color * 0.30, 0.28)
	var mat_hull := _make_weathered_mat(
		hull_albedo, Color(0.32, 0.36, 0.40), 0.28, 0.84, 0.18, 0.20
	)
	var mat_rib := _make_weathered_mat(
		Color(0.12, 0.11, 0.11), Color(0.28, 0.24, 0.22), 0.24, 0.88, 0.14, 0.14
	)
	var mat_rust := _make_weathered_mat(
		Color(0.24, 0.14, 0.10), Color(0.36, 0.22, 0.14), 0.20, 0.90, 0.12, 0.16
	)
	var hazard_col := Color(0.76, 0.48, 0.12).lerp(accent_color, 0.22)
	var mat_hazard := _make_weathered_mat(
		hazard_col * 0.72, hazard_col, 0.15, 0.74, 0.16, 0.06, hazard_col, 0.28
	)
	var vault_col := Color(0.34, 0.76, 0.36).lerp(Color(0.84, 0.64, 0.18), 0.32)
	var mat_top_safe := _make_weathered_mat(
		vault_col * 0.85, vault_col, 0.18, 0.54, 0.22, 0.06, vault_col, 0.85
	)

	_body = StaticBody3D.new()
	_body.name = "CargoHull"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.rotation.y = deg_to_rad(yaw_angle_deg)
	add_child(_body)

	# Main sculpted chamfered freight hull
	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = ProceduralMeshLib.create_chamfered_deck(container_width, container_height, container_length, 0.24)
	hull_mi.material_override = mat_hull
	hull_mi.position = Vector3(0.0, container_height * 0.5, 0.0)
	_body.add_child(hull_mi)

	# 4 weathered oxidized-iron corner structural bumper pylons
	var corner_mesh := ProceduralMeshLib.create_hex_pylon(0.23, container_height + 0.06)
	var hx: float = container_width * 0.5 - 0.14
	var hz: float = container_length * 0.5 - 0.14
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			post.mesh = corner_mesh
			post.material_override = mat_rust
			post.position = Vector3(float(sx) * hx, 0.0, float(sz) * hz)
			_body.add_child(post)

	# Longitudinal oxidized steel top & bottom side frame rails
	var side_rail_mesh := ProceduralMeshLib.create_chamfered_deck(0.14, 0.14, container_length - 0.28, 0.03)
	for sx in [-1.0, 1.0]:
		for ry in [0.14, container_height - 0.14]:
			var rail := MeshInstance3D.new()
			rail.mesh = side_rail_mesh
			rail.material_override = mat_rust
			rail.position = Vector3(float(sx) * (container_width * 0.5 - 0.04), ry, 0.0)
			_body.add_child(rail)

	# Corrugated dirty rust/charcoal side armor ribs along Z
	var rib_count: int = 5
	var rib_mesh := ProceduralMeshLib.create_beveled_barrier(container_width + 0.14, container_height * 0.84, 0.28)
	for i in range(rib_count):
		var t: float = (float(i) + 0.5) / float(rib_count) - 0.5
		var rz: float = t * (container_length - 1.1)
		var rib := MeshInstance3D.new()
		rib.mesh = rib_mesh
		rib.material_override = mat_rib if i % 2 == 0 else mat_rust
		rib.position = Vector3(0.0, 0.14, rz)
		_body.add_child(rib)

	# Subtle recessed hazard plates & muted warning chevrons on front & back
	var plate_mesh := ProceduralMeshLib.create_chamfered_deck(container_width * 0.66, 0.70, 0.08, 0.03)
	var chev_mesh := create_chevron_mesh(container_width * 0.52, 0.48, 0.06)
	var side_stripe_mesh := ProceduralMeshLib.create_chamfered_deck(0.08, 0.18, 0.85, 0.02)
	for sz in [-1.0, 1.0]:
		var end_z: float = float(sz) * (container_length * 0.5 + 0.02)
		var plate := MeshInstance3D.new()
		plate.mesh = plate_mesh
		plate.material_override = mat_rib
		plate.position = Vector3(0.0, container_height * 0.50, end_z)
		_body.add_child(plate)

		var chev := MeshInstance3D.new()
		chev.mesh = chev_mesh
		chev.material_override = mat_hazard
		chev.position = Vector3(0.0, container_height * 0.50, end_z + float(sz) * 0.04)
		chev.rotation.x = PI * 0.5 * float(sz)
		_body.add_child(chev)

		for sx in [-1.0, 1.0]:
			var s_stripe := MeshInstance3D.new()
			s_stripe.mesh = side_stripe_mesh
			s_stripe.material_override = mat_hazard
			s_stripe.position = Vector3(
				float(sx) * (container_width * 0.5 + 0.01),
				0.34,
				float(sz) * (container_length * 0.5 - 0.68)
			)
			_body.add_child(s_stripe)

	# Matte steel roof treadplate + controlled muted-green/amber vaultable roof edge strip
	var roof_deck := MeshInstance3D.new()
	roof_deck.mesh = ProceduralMeshLib.create_chamfered_deck(container_width - 0.44, 0.05, container_length - 0.54, 0.04)
	roof_deck.material_override = mat_rib
	roof_deck.position = Vector3(0.0, container_height + 0.015, 0.0)
	_body.add_child(roof_deck)

	var side_edge_mesh := ProceduralMeshLib.create_chamfered_deck(0.14, 0.06, container_length - 0.42, 0.02)
	for sx in [-1.0, 1.0]:
		var edge_z := MeshInstance3D.new()
		edge_z.mesh = side_edge_mesh
		edge_z.material_override = mat_top_safe
		edge_z.position = Vector3(float(sx) * (container_width * 0.5 - 0.25), container_height + 0.035, 0.0)
		_body.add_child(edge_z)

	var end_edge_mesh := ProceduralMeshLib.create_chamfered_deck(container_width - 0.54, 0.06, 0.14, 0.02)
	for sz in [-1.0, 1.0]:
		var edge_x := MeshInstance3D.new()
		edge_x.mesh = end_edge_mesh
		edge_x.material_override = mat_top_safe
		edge_x.position = Vector3(0.0, container_height + 0.035, float(sz) * (container_length * 0.5 - 0.27))
		_body.add_child(edge_x)

	# Matching solid collision shape (exact dimensions preserved)
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(container_width, container_height, container_length)
	col.shape = box
	col.position = Vector3(0.0, container_height * 0.5, 0.0)
	_body.add_child(col)

	set_telegraph_state(TelegraphState.SAFE)
