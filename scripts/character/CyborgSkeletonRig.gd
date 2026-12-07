class_name CyborgSkeletonRig
extends Node3D
## Dev-mannequin 15-bone Skeleton3D proxy rig styled after Reference Board 1 & 2 palettes.
## Used automatically by RiggedCharacterLoader ONLY when a rigged .glb file is not yet present in assets/characters/.

@export var preset_id: String = "hero_surya"

var skeleton: Skeleton3D
var thruster_anchor: Node3D
var right_hand_anchor: Node3D
var head_top_anchor: Node3D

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
var _hit_flinch_timer: float = 0.0
var _attack_pose_timer: float = 0.0
var _attack_is_slash: bool = false

var _mat_jacket: ShaderMaterial
var _mat_suit: ShaderMaterial
var _mat_skin_or_visor: ShaderMaterial
var _mat_hair: ShaderMaterial
var _mat_neon_accent: ShaderMaterial
var _mat_sneaker_sole: ShaderMaterial


func _ready() -> void:
	_build_palette(preset_id)
	_build_skeleton()
	_attach_proxy_anatomy()


func _build_palette(p_id: String) -> void:
	# Default: Hero Surya (Spiky white-silver hair, vibrant orange tech jacket, dark joggers, cyan neon core, orange sneaker soles)
	var jacket_col := Color(0.98, 0.44, 0.10, 1.0)
	var suit_col := Color(0.13, 0.15, 0.23, 1.0)
	var hair_col := Color(0.92, 0.94, 1.0, 1.0)
	var neon_col := Color(0.10, 0.94, 1.0, 1.0)
	var sole_col := Color(1.0, 0.50, 0.10, 1.0)
	var head_col := Color(0.94, 0.72, 0.58, 1.0)

	match p_id:
		"rival_07", "rival_kira":
			jacket_col = Color(0.96, 0.22, 0.58, 1.0)
			hair_col = Color(1.0, 0.26, 0.66, 1.0)
			neon_col = Color(0.18, 0.95, 1.0, 1.0)
			sole_col = Color(0.98, 0.24, 0.62, 1.0)
		"rival_voltx", "rival_astra":
			jacket_col = Color(0.88, 0.94, 1.0, 1.0)
			hair_col = Color(0.15, 0.88, 1.0, 1.0)
			neon_col = Color(0.10, 0.95, 1.0, 1.0)
			sole_col = Color(0.12, 0.88, 1.0, 1.0)
		"rival_neorun", "rival_gold":
			jacket_col = Color(0.98, 0.76, 0.12, 1.0)
			hair_col = Color(0.20, 0.16, 0.14, 1.0)
			neon_col = Color(1.0, 0.84, 0.18, 1.0)
			sole_col = Color(1.0, 0.78, 0.14, 1.0)
		"rival_vex", "rival_zero":
			jacket_col = Color(0.48, 0.22, 0.88, 1.0)
			hair_col = Color(0.35, 0.18, 0.68, 1.0)
			neon_col = Color(0.22, 0.88, 1.0, 1.0)
			sole_col = Color(0.56, 0.24, 0.96, 1.0)

	_mat_jacket = HumanoidMeshBuilder.make_npr_material(jacket_col, neon_col, 0.25, 0.34, Color.BLACK, 0.0, 0.10)
	_mat_suit = HumanoidMeshBuilder.make_npr_material(suit_col, neon_col, 0.30, 0.42, Color.BLACK, 0.0, 0.08)
	_mat_skin_or_visor = HumanoidMeshBuilder.make_npr_material(head_col, Color(1.0, 0.72, 0.52), 0.08, 0.48, Color.BLACK, 0.0, 0.0)
	_mat_hair = HumanoidMeshBuilder.make_npr_material(hair_col, neon_col, 0.15, 0.36, Color.BLACK, 0.0, 0.04)
	_mat_neon_accent = HumanoidMeshBuilder.make_npr_material(neon_col, Color.WHITE, 0.20, 0.15, neon_col, 2.8, 0.0)
	_mat_sneaker_sole = HumanoidMeshBuilder.make_npr_material(sole_col, Color(1.0, 0.9, 0.6), 0.25, 0.25, sole_col, 1.1, 0.05)


func _build_skeleton() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "HumanoidSkeleton3D"
	add_child(skeleton)

	_b_hips = _add_bone("Hips", -1, Vector3(0.0, 0.95, 0.0))
	_b_spine = _add_bone("Spine", _b_hips, Vector3(0.0, 0.12, 0.0))
	_b_chest = _add_bone("Chest", _b_spine, Vector3(0.0, 0.18, 0.0))
	_b_neck = _add_bone("Neck", _b_chest, Vector3(0.0, 0.33, 0.0))
	_b_head = _add_bone("Head", _b_neck, Vector3(0.0, 0.08, 0.0))

	_b_l_uarm = _add_bone("LeftUpperArm", _b_chest, Vector3(-0.26, 0.25, 0.0))
	_b_l_farm = _add_bone("LeftForearm", _b_l_uarm, Vector3(0.0, -0.27, 0.0))
	_b_r_uarm = _add_bone("RightUpperArm", _b_chest, Vector3(0.26, 0.25, 0.0))
	_b_r_farm = _add_bone("RightForearm", _b_r_uarm, Vector3(0.0, -0.27, 0.0))

	_b_l_thigh = _add_bone("LeftThigh", _b_hips, Vector3(-0.115, -0.04, 0.0))
	_b_l_shin = _add_bone("LeftShin", _b_l_thigh, Vector3(0.0, -0.41, 0.0))
	_b_l_foot = _add_bone("LeftFoot", _b_l_shin, Vector3(0.0, -0.41, 0.0))

	_b_r_thigh = _add_bone("RightThigh", _b_hips, Vector3(0.115, -0.04, 0.0))
	_b_r_shin = _add_bone("RightShin", _b_r_thigh, Vector3(0.0, -0.41, 0.0))
	_b_r_foot = _add_bone("RightFoot", _b_r_shin, Vector3(0.0, -0.41, 0.0))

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


func _attach_proxy_anatomy() -> void:
	_attach_mesh("Hips", HumanoidMeshBuilder.create_pelvis_mesh(), _mat_suit)
	_attach_mesh("Spine", HumanoidMeshBuilder.create_abdomen_mesh(), _mat_suit)
	var chest_att := _attach_mesh("Chest", HumanoidMeshBuilder.create_chest_mesh(), _mat_jacket)

	# Iconic glowing cyan triangle reactor emblem on back of tech jacket (Reference Image 2!)
	thruster_anchor = Node3D.new()
	thruster_anchor.name = "ThrusterPack"
	thruster_anchor.position = Vector3(0.0, 0.19, 0.165)
	chest_att.add_child(thruster_anchor)

	var tri_back := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.17, 0.15, 0.04)
	tri_back.mesh = prism
	tri_back.material_override = _mat_neon_accent
	tri_back.rotation.z = PI
	thruster_anchor.add_child(tri_back)

	# Front chest neon core
	var front_tri := MeshInstance3D.new()
	front_tri.mesh = prism
	front_tri.material_override = _mat_neon_accent
	front_tri.position = Vector3(0.0, 0.18, -0.155)
	front_tri.scale = Vector3(0.65, 0.65, 0.65)
	front_tri.rotation.z = PI
	chest_att.add_child(front_tri)

	# Stylized Anime Head + Glowing Cyber Visor/Earphones + Spiky Anime Hair Tufts
	_attach_mesh("Neck", HumanoidMeshBuilder.create_neck_mesh(), _mat_skin_or_visor)
	var head_att := _attach_mesh("Head", HumanoidMeshBuilder.create_helmet_mesh(), _mat_skin_or_visor)
	head_top_anchor = Node3D.new()
	head_top_anchor.position = Vector3(0.0, 0.46, 0.0)
	head_att.add_child(head_top_anchor)

	var visor_mi := MeshInstance3D.new()
	visor_mi.mesh = HumanoidMeshBuilder.create_visor_mesh()
	visor_mi.material_override = _mat_neon_accent
	visor_mi.scale = Vector3(1.0, 0.58, 1.0)
	visor_mi.position = Vector3(0.0, 0.04, 0.0)
	head_att.add_child(visor_mi)

	# Spiky sculpted anime hair crown (or twin-tails for pink rival!)
	var spike_mesh := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 0.065, "rz": 0.065},
		{"y": 0.10, "rx": 0.048, "rz": 0.052, "oz": 0.03},
		{"y": 0.21, "rx": 0.008, "rz": 0.012, "oz": 0.07},
	], 8)
	var hair_crown := MeshInstance3D.new()
	var crown_sphere := SphereMesh.new()
	crown_sphere.radius = 0.152
	crown_sphere.height = 0.26
	hair_crown.mesh = crown_sphere
	hair_crown.material_override = _mat_hair
	hair_crown.position = Vector3(0.0, 0.20, 0.015)
	head_att.add_child(hair_crown)

	for i in range(5):
		var ang: float = lerpf(-0.85, 0.85, float(i) / 4.0)
		var sp := MeshInstance3D.new()
		sp.mesh = spike_mesh
		sp.material_override = _mat_hair
		sp.position = Vector3(sin(ang) * 0.09, 0.24, 0.04 + absf(ang) * 0.03)
		sp.rotation = Vector3(-0.62, ang * 0.5, -ang * 0.55)
		head_att.add_child(sp)

	if preset_id == "rival_07" or preset_id == "rival_kira":
		# Twin-tails matching Pink Rival in Reference Image 2
		var tail_mesh := HumanoidMeshBuilder.build_loft([
			{"y": 0.0, "rx": 0.055, "rz": 0.055},
			{"y": -0.18, "rx": 0.072, "rz": 0.072, "oz": 0.06},
			{"y": -0.36, "rx": 0.020, "rz": 0.020, "oz": 0.12},
		], 10)
		for side in [-1.0, 1.0]:
			var tail := MeshInstance3D.new()
			tail.mesh = tail_mesh
			tail.material_override = _mat_hair
			tail.position = Vector3(float(side) * 0.15, 0.22, 0.06)
			tail.rotation.z = float(side) * 0.28
			head_att.add_child(tail)

	# Jacket Sleeves + Cyber Gauntlets
	var uarm_mesh := HumanoidMeshBuilder.create_upper_arm_mesh()
	var farm_mesh := HumanoidMeshBuilder.create_forearm_mesh()
	var pauldron_mesh := HumanoidMeshBuilder.create_pauldron_mesh()
	for side_name in ["Left", "Right"]:
		var is_left: bool = (side_name == "Left")
		var ua_att := _attach_mesh(side_name + "UpperArm", uarm_mesh, _mat_jacket)
		var pauldron := MeshInstance3D.new()
		pauldron.mesh = pauldron_mesh
		pauldron.material_override = _mat_suit
		pauldron.position = Vector3(-0.015 if is_left else 0.015, 0.02, 0.0)
		ua_att.add_child(pauldron)

		var fa_att := _attach_mesh(side_name + "Forearm", farm_mesh, _mat_suit)
		var cuff := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.045
		torus.outer_radius = 0.064
		cuff.mesh = torus
		cuff.material_override = _mat_neon_accent
		cuff.position = Vector3(0.0, -0.22, 0.0)
		fa_att.add_child(cuff)

		if not is_left:
			right_hand_anchor = Node3D.new()
			right_hand_anchor.position = Vector3(0.0, -0.29, -0.04)
			fa_att.add_child(right_hand_anchor)

	# Tech Joggers +Glowing Knee Pads + Chunky Streetwear Cyber-Sneakers (Reference Image 2!)
	var thigh_mesh := HumanoidMeshBuilder.create_thigh_mesh()
	var shin_mesh := HumanoidMeshBuilder.create_shin_mesh()
	var chunky_sneaker := HumanoidMeshBuilder.build_loft([
		{"y": -0.125, "rx": 0.082, "rz": 0.165, "oz": -0.06, "front_pinch": 1.12},
		{"y": -0.075, "rx": 0.080, "rz": 0.158, "oz": -0.055, "front_pinch": 1.08},
		{"y": 0.03, "rx": 0.068, "rz": 0.095, "oz": -0.015},
	], 12)
	var chunky_sole := HumanoidMeshBuilder.build_loft([
		{"y": -0.145, "rx": 0.088, "rz": 0.172, "oz": -0.062},
		{"y": -0.105, "rx": 0.086, "rz": 0.168, "oz": -0.060},
	], 12)

	for side_name in ["Left", "Right"]:
		_attach_mesh(side_name + "Thigh", thigh_mesh, _mat_suit)
		var shin_att := _attach_mesh(side_name + "Shin", shin_mesh, _mat_suit)

		var knee := MeshInstance3D.new()
		var ks := SphereMesh.new()
		ks.radius = 0.064
		ks.height = 0.12
		knee.mesh = ks
		knee.material_override = _mat_neon_accent
		knee.position = Vector3(0.0, -0.02, -0.055)
		knee.scale = Vector3(0.85, 1.0, 0.55)
		shin_att.add_child(knee)

		var foot_att := _attach_mesh(side_name + "Foot", chunky_sneaker, _mat_hair)
		var sole_mi := MeshInstance3D.new()
		sole_mi.mesh = chunky_sole
		sole_mi.material_override = _mat_sneaker_sole
		foot_att.add_child(sole_mi)


func trigger_hit_flinch() -> void:
	_hit_flinch_timer = 0.28


func trigger_attack_pose(is_slash: bool) -> void:
	_attack_pose_timer = 0.30
	_attack_is_slash = is_slash


func update_animation(
	dt: float,
	move_state: int,
	velocity: Vector3,
	lateral_accel: float,
	boost_active: bool
) -> void:
	if skeleton == null or dt <= 0.0:
		return

	if _hit_flinch_timer > 0.0:
		_hit_flinch_timer = maxf(0.0, _hit_flinch_timer - dt)
	if _attack_pose_timer > 0.0:
		_attack_pose_timer = maxf(0.0, _attack_pose_timer - dt)

	var horiz_speed: float = Vector3(velocity.x, 0.0, velocity.z).length()
	var is_air: bool = (move_state == MovementStateMachine.State.AIR)
	var is_slide: bool = (move_state == MovementStateMachine.State.SLIDE)
	var is_wallrun: bool = (move_state == MovementStateMachine.State.WALLRUN)

	if _was_airborne and not is_air:
		_land_compress = 0.16
	_was_airborne = is_air
	_land_compress = move_toward(_land_compress, 0.0, dt * 1.2)

	var bank_roll: float = clampf(-lateral_accel * 0.012, -0.26, 0.26)
	var hips_pos := Vector3(0.0, 0.95 - _land_compress, 0.0)
	var hips_rot := Vector3.ZERO
	var spine_rot := Vector3.ZERO
	var chest_rot := Vector3(0.0, 0.0, bank_roll)
	var head_rot := Vector3.ZERO

	var l_uarm := Vector3(0.08, 0.0, -0.20)
	var l_farm := Vector3(-0.35, 0.0, 0.0)
	var r_uarm := Vector3(0.08, 0.0, 0.20)
	var r_farm := Vector3(-0.35, 0.0, 0.0)

	var l_thigh := Vector3.ZERO
	var l_shin := Vector3.ZERO
	var l_foot := Vector3.ZERO
	var r_thigh := Vector3.ZERO
	var r_shin := Vector3.ZERO
	var r_foot := Vector3.ZERO

	if is_slide:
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
		l_uarm = Vector3(-0.55, 0.0, -0.55)
		l_farm = Vector3(-0.35, 0.0, 0.0)
		r_uarm = Vector3(0.75, 0.0, 0.48)
		r_farm = Vector3(-0.25, 0.0, 0.0)
	elif is_air or is_wallrun:
		var rising: float = clampf(velocity.y / 10.0, -1.0, 1.0)
		hips_pos = Vector3(0.0, 0.96, 0.0)
		spine_rot = Vector3(-0.18 if rising > 0.0 else -0.06, 0.0, bank_roll * (1.5 if is_wallrun else 0.8))
		head_rot = Vector3(0.12, 0.0, 0.0)
		l_thigh = Vector3(-1.05 if rising > 0.0 else -0.48, 0.0, -0.08)
		l_shin = Vector3(1.45 if rising > 0.0 else 0.72, 0.0, 0.0)
		r_thigh = Vector3(0.35 if rising > 0.0 else -0.25, 0.0, 0.08)
		r_shin = Vector3(0.65 if rising > 0.0 else 0.45, 0.0, 0.0)
		l_uarm = Vector3(-0.85 if rising > 0.0 else -0.45, 0.0, -0.45)
		l_farm = Vector3(-0.85, 0.0, 0.0)
		r_uarm = Vector3(0.35 if rising > 0.0 else -0.35, 0.0, 0.45)
		r_farm = Vector3(-0.75, 0.0, 0.0)
	elif horiz_speed > 0.6:
		var speed_norm: float = clampf(horiz_speed / 12.0, 0.25, 1.65)
		var cadence: float = 7.4 + horiz_speed * 0.50
		_run_phase = fposmod(_run_phase + dt * cadence, TAU)
		var s: float = sin(_run_phase)
		var c: float = cos(_run_phase)

		var stride: float = lerpf(0.58, 1.16, clampf(speed_norm, 0.0, 1.25))
		var boost_lean: float = -0.28 if boost_active else -0.16 * clampf(speed_norm, 0.0, 1.2)
		var bob: float = absf(c) * 0.09 * clampf(speed_norm, 0.3, 1.1)

		hips_pos = Vector3(0.0, 0.90 + bob - _land_compress, 0.0)
		hips_rot = Vector3(boost_lean * 0.45, s * 0.18, -s * 0.06)
		spine_rot = Vector3(boost_lean * 0.75, -s * 0.22, bank_roll * 0.5)
		chest_rot = Vector3(boost_lean * 0.45, -s * 0.14, bank_roll)
		head_rot = Vector3(-boost_lean * 1.15, s * 0.12, 0.0)

		var l_hip_ang: float = -s * stride
		var l_knee_bend: float = maxf(0.14, (0.55 + 0.55 * c) * 1.42 * clampf(speed_norm, 0.4, 1.1))
		if s > 0.0:
			l_knee_bend = lerpf(0.16, 0.68, c * 0.5 + 0.5)
		l_thigh = Vector3(l_hip_ang, 0.0, 0.0)
		l_shin = Vector3(l_knee_bend, 0.0, 0.0)
		l_foot = Vector3(-l_hip_ang * 0.35 - 0.15, 0.0, 0.0)

		var r_hip_ang: float = s * stride
		var r_knee_bend: float = maxf(0.14, (0.55 - 0.55 * c) * 1.42 * clampf(speed_norm, 0.4, 1.1))
		if s < 0.0:
			r_knee_bend = lerpf(0.16, 0.68, -c * 0.5 + 0.5)
		r_thigh = Vector3(r_hip_ang, 0.0, 0.0)
		r_shin = Vector3(r_knee_bend, 0.0, 0.0)
		r_foot = Vector3(-r_hip_ang * 0.35 - 0.15, 0.0, 0.0)

		var arm_amp: float = stride * 0.95
		l_uarm = Vector3(s * arm_amp + (0.28 if boost_active else 0.0), 0.0, -0.22)
		l_farm = Vector3(-lerpf(0.95, 1.55, (s + 1.0) * 0.5), 0.0, 0.0)
		r_uarm = Vector3(-s * arm_amp + (0.28 if boost_active else 0.0), 0.0, 0.22)
		r_farm = Vector3(-lerpf(0.95, 1.55, (-s + 1.0) * 0.5), 0.0, 0.0)
	else:
		_idle_phase = fposmod(_idle_phase + dt * 2.1, TAU)
		var breath: float = sin(_idle_phase)
		hips_pos = Vector3(0.0, 0.94 + breath * 0.015 - _land_compress, 0.0)
		hips_rot = Vector3(0.0, 0.08, 0.0)
		spine_rot = Vector3(-0.04 + breath * 0.02, -0.06, 0.0)
		head_rot = Vector3(0.02, sin(_idle_phase * 0.5) * 0.08, 0.0)
		l_thigh = Vector3(-0.06, 0.0, 0.04)
		l_shin = Vector3(0.10, 0.0, 0.0)
		r_thigh = Vector3(0.06, 0.0, -0.04)
		r_shin = Vector3(0.08, 0.0, 0.0)
		l_uarm = Vector3(0.08, 0.0, -0.22)
		l_farm = Vector3(-0.38, 0.0, 0.0)
		r_uarm = Vector3(-0.08, 0.0, 0.22)
		r_farm = Vector3(-0.38, 0.0, 0.0)

	# Upper-body combat arm aim / blade slash override (matches Reference Image 2 right-arm beam cast!)
	if _attack_pose_timer > 0.0:
		if _attack_is_slash:
			var slash_t: float = 1.0 - (_attack_pose_timer / 0.30)
			chest_rot.y += lerpf(0.55, -0.65, slash_t)
			r_uarm = Vector3(-1.15, lerpf(0.7, -0.8, slash_t), -0.45)
			r_farm = Vector3(-0.25, 0.0, 0.0)
		else:
			r_uarm = Vector3(-1.38, 0.08, -0.12)
			r_farm = Vector3(-0.12, 0.0, 0.0)

	# Hit reaction stagger flinch
	if _hit_flinch_timer > 0.0:
		var flinch_w: float = _hit_flinch_timer / 0.28
		spine_rot.x += 0.42 * flinch_w
		chest_rot.z += 0.28 * flinch_w
		head_rot.x += 0.32 * flinch_w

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


func _lerp_bone_pos(bone_idx: int, target_pos: Vector3, weight: float) -> void:
	var cur: Vector3 = skeleton.get_bone_pose_position(bone_idx)
	skeleton.set_bone_pose_position(bone_idx, cur.lerp(target_pos, weight))


func _lerp_bone_rot(bone_idx: int, target_euler: Vector3, weight: float) -> void:
	var cur: Quaternion = skeleton.get_bone_pose_rotation(bone_idx)
	var target_q: Quaternion = Quaternion.from_euler(target_euler)
	skeleton.set_bone_pose_rotation(bone_idx, cur.slerp(target_q, weight))
