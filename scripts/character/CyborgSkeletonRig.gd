class_name CyborgSkeletonRig
extends Node3D
## Genuine 15-bone Skeleton3D humanoid rig with sculpted NPR anatomy and fluid procedural skeletal animation.
## Drives real hip/spine counter-rotation, knee/elbow bending, ankle flex, sprint aero-lean, jump tuck, and parkour slide.

var skeleton: Skeleton3D
var thruster_anchor: Node3D

# Bone indices
var _b_hips: int
var _b_spine: int
var _b_chest: int
var _b_neck: int
var _b_head: int
var _b_l_uarm: int
var _b_l_farm: int
var _b_r_uarm: int
var _b_r_farm: int
var _b_l_thigh: int
var _b_l_shin: int
var _b_l_foot: int
var _b_r_thigh: int
var _b_r_shin: int
var _b_r_foot: int

var _run_phase: float = 0.0
var _idle_phase: float = 0.0
var _was_airborne: bool = false
var _land_compress: float = 0.0

var _mat_primary: ShaderMaterial
var _mat_secondary: ShaderMaterial
var _mat_joint: ShaderMaterial
var _mat_cyan_glow: ShaderMaterial
var _mat_magenta_glow: ShaderMaterial


func _ready() -> void:
	_build_materials()
	_build_skeleton()
	_attach_sculpted_anatomy()


func _build_materials() -> void:
	# Vibrant stylized Subway-Surfers-meets-Cyberpunk palette (high contrast, never dull grey)
	_mat_primary = HumanoidMeshBuilder.make_npr_material(
		Color(0.92, 0.95, 1.0, 1.0),     # Crisp pearlescent cyber-white shell
		Color(0.15, 0.95, 1.0, 1.0),     # Cyan Fresnel rim
		0.42, 0.28, Color.BLACK, 0.0, 0.12
	)
	_mat_secondary = HumanoidMeshBuilder.make_npr_material(
		Color(0.14, 0.22, 0.48, 1.0),    # Deep cobalt racing suit
		Color(1.0, 0.32, 0.72, 1.0),     # Magenta rim
		0.32, 0.36, Color.BLACK, 0.0, 0.10
	)
	_mat_joint = HumanoidMeshBuilder.make_npr_material(
		Color(0.16, 0.16, 0.26, 1.0),    # Dark indigo cyber-musculature
		Color(0.35, 0.85, 1.0, 1.0),
		0.55, 0.40, Color.BLACK, 0.0, 0.06
	)
	_mat_cyan_glow = HumanoidMeshBuilder.make_npr_material(
		Color(0.15, 0.96, 1.0, 1.0),
		Color(0.55, 1.0, 1.0, 1.0),
		0.20, 0.15, Color(0.12, 0.95, 1.0, 1.0), 2.6, 0.0
	)
	_mat_magenta_glow = HumanoidMeshBuilder.make_npr_material(
		Color(1.0, 0.24, 0.64, 1.0),
		Color(1.0, 0.65, 0.88, 1.0),
		0.25, 0.20, Color(1.0, 0.22, 0.62, 1.0), 2.1, 0.0
	)


func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "HumanoidSkeleton3D"
	add_child(skeleton)

	_b_hips = _add_bone("Hips", -1, Vector3(0.0, 0.95, 0.0))
	_b_spine = _add_bone("Spine", _b_hips, Vector3(0.0, 0.12, 0.0))
	_b_chest = _add_bone("Chest", _b_spine, Vector3(0.0, 0.18, 0.0))
	_b_neck = _add_bone("Neck", _b_chest, Vector3(0.0, 0.33, 0.0))
	_b_head = _add_bone("Head", _b_neck, Vector3(0.0, 0.08, 0.0))

	_b_l_uarm = _add_bone("LeftUpperArm", _b_chest, Vector3(-0.27, 0.25, 0.0))
	_b_l_farm = _add_bone("LeftForearm", _b_l_uarm, Vector3(0.0, -0.28, 0.0))
	_b_r_uarm = _add_bone("RightUpperArm", _b_chest, Vector3(0.27, 0.25, 0.0))
	_b_r_farm = _add_bone("RightForearm", _b_r_uarm, Vector3(0.0, -0.28, 0.0))

	_b_l_thigh = _add_bone("LeftThigh", _b_hips, Vector3(-0.115, -0.04, 0.0))
	_b_l_shin = _add_bone("LeftShin", _b_l_thigh, Vector3(0.0, -0.42, 0.0))
	_b_l_foot = _add_bone("LeftFoot", _b_l_shin, Vector3(0.0, -0.42, 0.0))

	_b_r_thigh = _add_bone("RightThigh", _b_hips, Vector3(0.115, -0.04, 0.0))
	_b_r_shin = _add_bone("RightShin", _b_r_thigh, Vector3(0.0, -0.42, 0.0))
	_b_r_foot = _add_bone("RightFoot", _b_r_shin, Vector3(0.0, -0.42, 0.0))

	skeleton.reset_bone_poses()


func _add_bone(b_name: String, parent_idx: int, rest_pos: Vector3) -> int:
	var idx: int = skeleton.get_bone_count()
	skeleton.add_bone(b_name)
	if parent_idx >= 0:
		skeleton.set_bone_parent(idx, parent_idx)
	skeleton.set_bone_rest(idx, Transform3D(Basis.IDENTITY, rest_pos))
	return idx


func _attach_mesh(bone_name: String, mesh: Mesh, mat: Material, local_pos: Vector3 = Vector3.ZERO, local_rot: Vector3 = Vector3.ZERO) -> BoneAttachment3D:
	var att := BoneAttachment3D.new()
	att.bone_name = bone_name
	skeleton.add_child(att)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = local_pos
	mi.rotation = local_rot
	att.add_child(mi)
	return att


func _attach_sculpted_anatomy() -> void:
	# Core torso
	_attach_mesh("Hips", HumanoidMeshBuilder.create_pelvis_mesh(), _mat_secondary)
	_attach_mesh("Spine", HumanoidMeshBuilder.create_abdomen_mesh(), _mat_joint)
	var chest_att := _attach_mesh("Chest", HumanoidMeshBuilder.create_chest_mesh(), _mat_primary)

	# Glowing chest reactor core
	var core_mi := MeshInstance3D.new()
	var core_sphere := SphereMesh.new()
	core_sphere.radius = 0.068
	core_sphere.height = 0.136
	core_mi.mesh = core_sphere
	core_mi.material_override = _mat_cyan_glow
	core_mi.position = Vector3(0.0, 0.17, -0.155)
	core_mi.scale = Vector3(1.15, 0.95, 0.45)
	chest_att.add_child(core_mi)

	# Winged twin-nozzle thruster pack mounted directly on Chest bone
	thruster_anchor = Node3D.new()
	thruster_anchor.name = "ThrusterPack"
	thruster_anchor.position = Vector3(0.0, 0.17, 0.175)
	chest_att.add_child(thruster_anchor)
	var pod_mesh := HumanoidMeshBuilder.create_thruster_pod_mesh()
	for side in [-1.0, 1.0]:
		var pod := MeshInstance3D.new()
		pod.mesh = pod_mesh
		pod.material_override = _mat_secondary
		pod.position = Vector3(float(side) * 0.095, 0.0, 0.0)
		pod.rotation.z = float(side) * -0.14
		thruster_anchor.add_child(pod)

		var vent := MeshInstance3D.new()
		var v_cyl := CylinderMesh.new()
		v_cyl.top_radius = 0.052
		v_cyl.bottom_radius = 0.036
		v_cyl.height = 0.05
		vent.mesh = v_cyl
		vent.material_override = _mat_cyan_glow
		vent.position = Vector3(float(side) * 0.11, -0.17, 0.01)
		thruster_anchor.add_child(vent)

	# Neck + Aerodynamic Helmet + Curved Visor + Cyber Ear Fins
	_attach_mesh("Neck", HumanoidMeshBuilder.create_neck_mesh(), _mat_joint)
	var head_att := _attach_mesh("Head", HumanoidMeshBuilder.create_helmet_mesh(), _mat_primary)
	var visor_mi := MeshInstance3D.new()
	visor_mi.mesh = HumanoidMeshBuilder.create_visor_mesh()
	visor_mi.material_override = _mat_cyan_glow
	head_att.add_child(visor_mi)

	# Swept-back magenta cyber aero-fins on helmet sides
	for side in [-1.0, 1.0]:
		var fin := MeshInstance3D.new()
		fin.mesh = HumanoidMeshBuilder.build_loft([
			{"y": 0.0, "rx": 0.015, "rz": 0.055},
			{"y": 0.09, "rx": 0.010, "rz": 0.032, "oz": 0.035},
		], 8)
		fin.material_override = _mat_magenta_glow
		fin.position = Vector3(float(side) * 0.132, 0.14, 0.01)
		fin.rotation = Vector3(-0.38, 0.0, float(side) * -0.25)
		head_att.add_child(fin)

	# Arms + Pauldrons + Glowing Wrist Bands
	var uarm_mesh := HumanoidMeshBuilder.create_upper_arm_mesh()
	var farm_mesh := HumanoidMeshBuilder.create_forearm_mesh()
	var pauldron_mesh := HumanoidMeshBuilder.create_pauldron_mesh()
	for side_name in ["Left", "Right"]:
		var is_left: bool = (side_name == "Left")
		var ua_att := _attach_mesh(side_name + "UpperArm", uarm_mesh, _mat_joint)
		var pauldron := MeshInstance3D.new()
		pauldron.mesh = pauldron_mesh
		pauldron.material_override = _mat_magenta_glow if not is_left else _mat_primary
		pauldron.position = Vector3(-0.02 if is_left else 0.02, 0.02, 0.0)
		ua_att.add_child(pauldron)

		var fa_att := _attach_mesh(side_name + "Forearm", farm_mesh, _mat_primary)
		var cuff := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.044
		torus.outer_radius = 0.062
		cuff.mesh = torus
		cuff.material_override = _mat_cyan_glow
		cuff.position = Vector3(0.0, -0.21, 0.0)
		fa_att.add_child(cuff)

	# Legs + Sculpted Knee Guards + Sleek Cyber Runner Boots
	var thigh_mesh := HumanoidMeshBuilder.create_thigh_mesh()
	var shin_mesh := HumanoidMeshBuilder.create_shin_mesh()
	var boot_mesh := HumanoidMeshBuilder.create_boot_mesh()
	for side_name in ["Left", "Right"]:
		_attach_mesh(side_name + "Thigh", thigh_mesh, _mat_secondary)
		var shin_att := _attach_mesh(side_name + "Shin", shin_mesh, _mat_primary)

		# Sculpted knee guard sphere
		var knee := MeshInstance3D.new()
		var ks := SphereMesh.new()
		ks.radius = 0.062
		ks.height = 0.12
		knee.mesh = ks
		knee.material_override = _mat_magenta_glow
		knee.position = Vector3(0.0, -0.02, -0.055)
		knee.scale = Vector3(0.85, 1.0, 0.6)
		shin_att.add_child(knee)

		var foot_att := _attach_mesh(side_name + "Foot", boot_mesh, _mat_secondary)
		var sole := MeshInstance3D.new()
		sole.mesh = HumanoidMeshBuilder.build_loft([
			{"y": -0.115, "rx": 0.068, "rz": 0.138, "oz": -0.055},
			{"y": -0.092, "rx": 0.068, "rz": 0.138, "oz": -0.055},
		], 10)
		sole.material_override = _mat_cyan_glow
		foot_att.add_child(sole)


func update_animation(
	dt: float,
	move_state: int,
	velocity: Vector3,
	lateral_accel: float,
	boost_active: bool
) -> void:
	if skeleton == null or dt <= 0.0:
		return

	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()
	var is_air: bool = (move_state == MovementStateMachine.State.AIR)
	var is_slide: bool = (move_state == MovementStateMachine.State.SLIDE)

	if _was_airborne and not is_air:
		_land_compress = 0.18
	_was_airborne = is_air
	_land_compress = move_toward(_land_compress, 0.0, dt * 1.15)

	var bank_roll: float = clampf(-lateral_accel * 0.012, -0.24, 0.24)
	var hips_pos := Vector3(0.0, 0.95 - _land_compress, 0.0)
	var hips_rot := Vector3.ZERO
	var spine_rot := Vector3.ZERO
	var chest_rot := Vector3(0.0, 0.0, bank_roll)
	var head_rot := Vector3.ZERO

	var l_uarm := Vector3(0.08, 0.0, 0.14)
	var l_farm := Vector3(-0.35, 0.0, 0.0)
	var r_uarm := Vector3(0.08, 0.0, -0.14)
	var r_farm := Vector3(-0.35, 0.0, 0.0)

	var l_thigh := Vector3.ZERO
	var l_shin := Vector3.ZERO
	var l_foot := Vector3.ZERO
	var r_thigh := Vector3.ZERO
	var r_shin := Vector3.ZERO
	var r_foot := Vector3.ZERO

	if is_slide:
		# Authentic low parkour baseball slide
		hips_pos = Vector3(0.0, 0.42, 0.08)
		hips_rot = Vector3(0.68, -0.28, 0.14)
		spine_rot = Vector3(-0.22, 0.22, 0.0)
		head_rot = Vector3(-0.42, 0.12, 0.0)
		l_thigh = Vector3(-1.35, 0.0, -0.12)
		l_shin = Vector3(0.18, 0.0, 0.0)
		l_foot = Vector3(0.35, 0.0, 0.0)
		r_thigh = Vector3(-0.55, 0.0, 0.32)
		r_shin = Vector3(1.65, 0.0, 0.0)
		r_foot = Vector3(0.40, 0.0, 0.0)
		l_uarm = Vector3(-0.55, 0.0, 0.65)
		l_farm = Vector3(-0.35, 0.0, 0.0)
		r_uarm = Vector3(0.75, 0.0, -0.55)
		r_farm = Vector3(-0.25, 0.0, 0.0)
	elif is_air:
		# Dynamic heroic jump tuck -> braced fall pose
		var rising: float = clampf(velocity.y / 10.0, -1.0, 1.0)
		hips_pos = Vector3(0.0, 0.96, 0.0)
		spine_rot = Vector3(-0.18 if rising > 0.0 else -0.06, 0.0, bank_roll * 0.8)
		head_rot = Vector3(0.12, 0.0, 0.0)
		l_thigh = Vector3(-1.05 if rising > 0.0 else -0.48, 0.0, -0.08)
		l_shin = Vector3(1.45 if rising > 0.0 else 0.72, 0.0, 0.0)
		r_thigh = Vector3(0.35 if rising > 0.0 else -0.25, 0.0, 0.08)
		r_shin = Vector3(0.65 if rising > 0.0 else 0.45, 0.0, 0.0)
		l_uarm = Vector3(-0.85 if rising > 0.0 else -0.45, 0.0, 0.55)
		l_farm = Vector3(-0.85, 0.0, 0.0)
		r_uarm = Vector3(0.35 if rising > 0.0 else -0.35, 0.0, -0.55)
		r_farm = Vector3(-0.75, 0.0, 0.0)
	elif horiz_speed > 0.6:
		# Real athletic humanoid sprinting stride with full knee/elbow/hip articulation
		var speed_norm: float = clampf(horiz_speed / 12.0, 0.25, 1.65)
		var cadence: float = 7.2 + horiz_speed * 0.48
		_run_phase = fposmod(_run_phase + dt * cadence, TAU)
		var s: float = sin(_run_phase)
		var c: float = cos(_run_phase)

		var stride: float = lerpf(0.55, 1.12, clampf(speed_norm, 0.0, 1.25))
		var boost_lean: float = -0.26 if boost_active else -0.14 * clampf(speed_norm, 0.0, 1.2)
		var bob: float = absf(c) * 0.085 * clampf(speed_norm, 0.3, 1.1)

		hips_pos = Vector3(0.0, 0.90 + bob - _land_compress, 0.0)
		hips_rot = Vector3(boost_lean * 0.45, s * 0.18, -s * 0.06)
		spine_rot = Vector3(boost_lean * 0.75, -s * 0.22, bank_roll * 0.5)
		chest_rot = Vector3(boost_lean * 0.45, -s * 0.14, bank_roll)
		head_rot = Vector3(-boost_lean * 1.15, s * 0.12, 0.0)

		# Left leg cycle
		var l_hip_ang: float = -s * stride
		var l_knee_bend: float = maxf(0.12, (0.55 + 0.55 * c) * 1.38 * clampf(speed_norm, 0.4, 1.1))
		if s > 0.0:
			l_knee_bend = lerpf(0.15, 0.65, c * 0.5 + 0.5)
		l_thigh = Vector3(l_hip_ang, 0.0, 0.0)
		l_shin = Vector3(l_knee_bend, 0.0, 0.0)
		l_foot = Vector3(-l_hip_ang * 0.35 - 0.15, 0.0, 0.0)

		# Right leg cycle (opposite phase)
		var r_hip_ang: float = s * stride
		var r_knee_bend: float = maxf(0.12, (0.55 - 0.55 * c) * 1.38 * clampf(speed_norm, 0.4, 1.1))
		if s < 0.0:
			r_knee_bend = lerpf(0.15, 0.65, -c * 0.5 + 0.5)
		r_thigh = Vector3(r_hip_ang, 0.0, 0.0)
		r_shin = Vector3(r_knee_bend, 0.0, 0.0)
		r_foot = Vector3(-r_hip_ang * 0.35 - 0.15, 0.0, 0.0)

		# Counter-swinging athletic arms with bent elbows
		var arm_amp: float = stride * 0.95
		l_uarm = Vector3(s * arm_amp + (0.28 if boost_active else 0.0), 0.0, 0.14)
		l_farm = Vector3(-lerpf(0.95, 1.55, (s + 1.0) * 0.5), 0.0, 0.0)
		r_uarm = Vector3(-s * arm_amp + (0.28 if boost_active else 0.0), 0.0, -0.14)
		r_farm = Vector3(-lerpf(0.95, 1.55, (-s + 1.0) * 0.5), 0.0, 0.0)
	else:
		# Relaxed athletic combat-ready idle breathing
		_idle_phase = fposmod(_idle_phase + dt * 2.1, TAU)
		var breath: float = sin(_idle_phase)
		hips_pos = Vector3(0.0, 0.94 + breath * 0.015 - _land_compress, 0.0)
		hips_rot = Vector3(0.0, 0.08, 0.0)
		spine_rot = Vector3(-0.04 + breath * 0.02, -0.06, 0.0)
		head_rot = Vector3(0.02, sin(_idle_phase * 0.5) * 0.08, 0.0)
		l_thigh = Vector3(-0.06, 0.0, -0.04)
		l_shin = Vector3(0.10, 0.0, 0.0)
		r_thigh = Vector3(0.06, 0.0, 0.04)
		r_shin = Vector3(0.08, 0.0, 0.0)
		l_uarm = Vector3(0.05, 0.0, 0.16 + breath * 0.02)
		l_farm = Vector3(-0.42, 0.0, 0.0)
		r_uarm = Vector3(-0.05, 0.0, -0.16 - breath * 0.02)
		r_farm = Vector3(-0.42, 0.0, 0.0)

	# Smoothly blend all bone poses
	var blend: float = clampf(dt * 16.0, 0.0, 1.0)
	_lerp_bone_pos(_b_hips, hips_pos, blend)
	_lerp_bone_rot(_b_hips, hips_rot, blend)
	_lerp_bone_rot(_b_spine, spine_rot, blend)
	_lerp_bone_rot(_b_chest, chest_rot, blend)
	_lerp_bone_rot(_b_head, head_rot, blend)
	_lerp_bone_rot(_b_l_uarm, l_uarm, blend)
	_lerp_bone_rot(_b_l_farm, l_farm, blend)
	_lerp_bone_rot(_b_r_uarm, r_uarm, blend)
	_lerp_bone_rot(_b_r_farm, r_farm, blend)
	_lerp_bone_rot(_b_l_thigh, l_thigh, blend)
	_lerp_bone_rot(_b_l_shin, l_shin, blend)
	_lerp_bone_rot(_b_l_foot, l_foot, blend)
	_lerp_bone_rot(_b_r_thigh, r_thigh, blend)
	_lerp_bone_rot(_b_r_shin, r_shin, blend)
	_lerp_bone_rot(_b_r_foot, r_foot, blend)

	if thruster_anchor != null:
		var target_scale: Vector3 = Vector3(1.22, 1.18, 1.25) if boost_active else Vector3.ONE
		thruster_anchor.scale = thruster_anchor.scale.lerp(target_scale, clampf(dt * 10.0, 0.0, 1.0))


func _lerp_bone_pos(bone_idx: int, target_pos: Vector3, weight: float) -> void:
	var cur: Vector3 = skeleton.get_bone_pose_position(bone_idx)
	skeleton.set_bone_pose_position(bone_idx, cur.lerp(target_pos, weight))


func _lerp_bone_rot(bone_idx: int, target_euler: Vector3, weight: float) -> void:
	var cur: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	var target_q: Quaternion = Quaternion.from_euler(target_euler)
	skeleton.set_bone_pose_rotation(bone_idx, cur.slerp(target_q, weight))
