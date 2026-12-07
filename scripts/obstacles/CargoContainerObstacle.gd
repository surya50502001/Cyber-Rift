class_name CargoContainerObstacle
extends ObstacleBase
## Obstacle #5: Static Angled Cyber-Freight Cargo Container.
## - Sculpted chamfered freight hull with corrugated armor ribs, glowing corner frames,
##   front/back amber warning chevrons, and a cyan-trimmed vaultable top deck.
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


func _build_obstacle() -> void:
	obstacle_id = "cargo_container"
	hazard_damage = 0.0
	add_to_group("obstacle_cargo_container")

	var mat_hull := make_armor_mat(Color(0.16, 0.19, 0.30), accent_color, 0.64, 0.30, Color.BLACK, 0.0, 0.22)
	var mat_rib := make_armor_mat(Color(0.11, 0.13, 0.22), Color(0.32, 0.85, 1.0), 0.76, 0.24, Color.BLACK, 0.0, 0.14)
	var mat_warn := make_status_mat(accent_color, 2.4)
	var mat_top_safe := make_status_mat(COLOR_SAFE, 1.9)

	_body = StaticBody3D.new()
	_body.name = "CargoHull"
	_body.collision_layer = 1
	_body.collision_mask = 0
	_body.rotation.y = deg_to_rad(yaw_angle_deg)
	add_child(_body)

	# Main sculpted chamfered freight hull
	var hull_mi := MeshInstance3D.new()
	hull_mi.mesh = ProceduralMeshLib.create_chamfered_deck(container_width, container_height, container_length, 0.28)
	hull_mi.material_override = mat_hull
	hull_mi.position = Vector3(0.0, container_height * 0.5, 0.0)
	_body.add_child(hull_mi)

	# 4 sculpted corner structural bumper pylons
	var corner_mesh := ProceduralMeshLib.create_hex_pylon(0.24, container_height + 0.08)
	var hx: float = container_width * 0.5 - 0.14
	var hz: float = container_length * 0.5 - 0.14
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var post := MeshInstance3D.new()
			post.mesh = corner_mesh
			post.material_override = mat_warn
			post.position = Vector3(float(sx) * hx, 0.0, float(sz) * hz)
			_body.add_child(post)

	# Corrugated side armor ribs along Z
	var rib_count: int = 4
	for i in range(rib_count):
		var t: float = (float(i) + 0.5) / float(rib_count) - 0.5
		var rz: float = t * (container_length - 1.2)
		var rib := MeshInstance3D.new()
		rib.mesh = ProceduralMeshLib.create_beveled_barrier(container_width + 0.16, container_height * 0.84, 0.34)
		rib.material_override = mat_rib
		rib.position = Vector3(0.0, 0.14, rz)
		_body.add_child(rib)

	# Front & back warning chevron bars
	var chev_mesh := create_chevron_mesh(container_width * 0.62, 0.65, 0.10)
	for sz in [-1.0, 1.0]:
		var chev := MeshInstance3D.new()
		chev.mesh = chev_mesh
		chev.material_override = mat_warn
		chev.position = Vector3(0.0, container_height * 0.52, float(sz) * (container_length * 0.5 + 0.05))
		chev.rotation.x = PI * 0.5 * float(sz)
		_body.add_child(chev)

	# Cyan vaultable roof grip trim so players immediately read top-surface traversal
	var roof_trim := MeshInstance3D.new()
	roof_trim.mesh = ProceduralMeshLib.create_chamfered_deck(container_width - 0.35, 0.08, container_length - 0.45, 0.06)
	roof_trim.material_override = mat_top_safe
	roof_trim.position = Vector3(0.0, container_height + 0.02, 0.0)
	_body.add_child(roof_trim)

	# Matching solid collision shape
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(container_width, container_height, container_length)
	col.shape = box
	col.position = Vector3(0.0, container_height * 0.5, 0.0)
	_body.add_child(col)

	set_telegraph_state(TelegraphState.SAFE)
