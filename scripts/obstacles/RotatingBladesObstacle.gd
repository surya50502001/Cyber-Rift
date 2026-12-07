class_name RotatingBladesObstacle
extends ObstacleBase
## Obstacle #4: Sweeping Rotating Energy Blades.
## - Central armored hex hub with glowing energy core sweeping twin or triple sculpted blades.
## - Ground rotating danger warning ring clearly marks the sweep perimeter with readable safe openings.

@export var blade_count: int = 2
@export var blade_radius: float = 4.8
@export var hub_height: float = 1.15
@export var rotation_speed_rad: float = 1.65
@export var clockwise: bool = true

var _rotor_pivot: Node3D = null
var _ring_pivot: Node3D = null
var _blade_areas: Array[Area3D] = []
var _core_mat: ShaderMaterial = null


func configure(
	blades: int = 2,
	radius: float = 4.8,
	speed_rad: float = 1.65,
	is_clockwise: bool = true,
	height_y: float = 1.15
) -> RotatingBladesObstacle:
	blade_count = clampi(blades, 2, 4)
	blade_radius = maxf(radius, 2.5)
	rotation_speed_rad = speed_rad
	clockwise = is_clockwise
	hub_height = height_y
	return self


func _build_obstacle() -> void:
	obstacle_id = "rotating_blades"
	hazard_damage = 20.0
	add_to_group("obstacle_rotating_blades")

	var mat_hub := make_armor_mat(COLOR_ARMOR_DARK, Color(1.0, 0.25, 0.56), 0.72, 0.24, Color.BLACK, 0.0, 0.20)
	_core_mat = make_status_mat(COLOR_DANGER, 2.8)
	var mat_blade_edge := make_energy_mat(Color(1.0, 0.92, 0.96), Color(1.0, 0.16, 0.44), 20.0, 2.9)
	var mat_ring := make_holo_mat(COLOR_WARNING, 0.46, 22.0, 3.5, 2.2)

	# Central solid armored hub
	var hub_body := StaticBody3D.new()
	hub_body.name = "CentralHub"
	hub_body.collision_layer = 1
	hub_body.collision_mask = 0
	add_child(hub_body)

	var hub_mi := MeshInstance3D.new()
	hub_mi.mesh = ProceduralMeshLib.create_hex_pylon(0.88, hub_height + 0.95)
	hub_mi.material_override = mat_hub
	hub_body.add_child(hub_mi)

	var core_mi := MeshInstance3D.new()
	core_mi.mesh = ProceduralMeshLib.create_energy_core_mesh(0.52)
	core_mi.material_override = _core_mat
	core_mi.position = Vector3(0.0, hub_height + 1.35, 0.0)
	hub_body.add_child(core_mi)

	var hub_col := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.92
	cyl.height = hub_height + 1.1
	hub_col.shape = cyl
	hub_col.position = Vector3(0.0, (hub_height + 1.1) * 0.5, 0.0)
	hub_body.add_child(hub_col)

	# Rotating ground warning ring showing exact sweep radius
	_ring_pivot = Node3D.new()
	_ring_pivot.name = "GroundWarningRing"
	add_child(_ring_pivot)

	var ring_mi := MeshInstance3D.new()
	ring_mi.mesh = create_danger_ring_mesh(blade_radius - 0.35, blade_radius + 0.12, 32, 0.05)
	ring_mi.material_override = mat_ring
	_ring_pivot.add_child(ring_mi)

	# Rotor pivot holding the sculpted sweeping energy blades + matching Area3Ds
	_rotor_pivot = Node3D.new()
	_rotor_pivot.name = "BladeRotor"
	_rotor_pivot.position = Vector3(0.0, hub_height, 0.0)
	add_child(_rotor_pivot)

	var fin_len: float = blade_radius - 0.72
	var fin_mesh := create_blade_fin_mesh(fin_len, 0.54, 0.14, 0.18)

	for i in range(blade_count):
		var angle: float = TAU * float(i) / float(blade_count)
		var arm := Node3D.new()
		arm.name = "BladeArm_%d" % i
		arm.rotation.y = angle
		_rotor_pivot.add_child(arm)

		# Metallic blade emitter root
		var root_mi := MeshInstance3D.new()
		root_mi.mesh = ProceduralMeshLib.create_chamfered_deck(0.75, 0.36, 0.52, 0.08)
		root_mi.material_override = mat_hub
		root_mi.position = Vector3(0.78, 0.0, 0.0)
		arm.add_child(root_mi)

		# Swept crackling energy blade fin
		var fin_mi := MeshInstance3D.new()
		fin_mi.mesh = fin_mesh
		fin_mi.material_override = mat_blade_edge
		fin_mi.position = Vector3(0.72, 0.0, 0.0)
		arm.add_child(fin_mi)

		# Matching blade hazard Area3D
		var b_shape := BoxShape3D.new()
		b_shape.size = Vector3(fin_len, 0.58, 0.44)
		var area := create_hazard_area("BladeHazard_%d" % i, b_shape, Vector3(0.72 + fin_len * 0.5, 0.0, 0.0))
		area.body_entered.connect(_on_blade_body_entered)
		arm.add_child(area)
		_blade_areas.append(area)

	set_telegraph_state(TelegraphState.DANGER)


func _physics_process(dt: float) -> void:
	var dir_sign: float = -1.0 if clockwise else 1.0
	_rotor_pivot.rotation.y += dir_sign * rotation_speed_rad * dt
	_ring_pivot.rotation.y -= dir_sign * rotation_speed_rad * 0.45 * dt

	var pulse: float = 2.4 + 0.6 * sin(Time.get_ticks_msec() * 0.008)
	update_status_mat(_core_mat, COLOR_DANGER, pulse)

	for area in _blade_areas:
		for b in area.get_overlapping_bodies():
			_hit_actor_with_blade(b)


func _on_blade_body_entered(body: Node) -> void:
	_hit_actor_with_blade(body)


func _hit_actor_with_blade(body: Node) -> void:
	if not (body is Node3D):
		return
	var actor := body as Node3D
	var radial: Vector3 = actor.global_position - global_position
	radial.y = 0.0
	if radial.length_squared() < 0.01:
		radial = Vector3.RIGHT
	radial = radial.normalized()
	var tangent: Vector3 = Vector3(-radial.z, 0.0, radial.x) * (-1.0 if clockwise else 1.0)
	var kb: Vector3 = (radial * 6.5 + tangent * 6.5) + Vector3.UP * 3.0
	apply_hazard_to_actor(actor, hazard_damage, kb, 0.28, actor.global_position + Vector3(0.0, hub_height, 0.0))
