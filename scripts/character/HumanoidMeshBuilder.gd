class_name HumanoidMeshBuilder
extends RefCounted
## Generates smooth, organically contoured NPR humanoid cyborg body meshes using lofted SurfaceTool rings.
## Zero rigid BoxMesh cubes — every segment has athletic taper, beveled curves, and smooth normals.

const NPR_ARMOR_SHADER: Shader = preload("res://shaders/npr/npr_cel_armor.gdshader")


static func make_npr_material(
	albedo: Color,
	rim: Color,
	metallic: float = 0.35,
	roughness: float = 0.32,
	emission: Color = Color.BLACK,
	emission_strength: float = 0.0,
	panel_strength: float = 0.10
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = NPR_ARMOR_SHADER
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("shadow_tint", Color(0.14, 0.10, 0.32, 1.0))
	mat.set_shader_parameter("rim_color", rim)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("roughness_val", roughness)
	mat.set_shader_parameter("emission_color", emission)
	mat.set_shader_parameter("emission_strength", emission_strength)
	mat.set_shader_parameter("rim_strength", 0.72)
	mat.set_shader_parameter("panel_strength", panel_strength)
	return mat


static func build_loft(rings: Array, segments: int = 14, cap_bottom: bool = true, cap_top: bool = true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var ring_verts: Array = []
	for r_idx in range(rings.size()):
		var ring: Dictionary = rings[r_idx]
		var y: float = float(ring["y"])
		var rx: float = float(ring["rx"])
		var rz: float = float(ring["rz"])
		var ox: float = float(ring.get("ox", 0.0))
		var oz: float = float(ring.get("oz", 0.0))
		var squash_front: float = float(ring.get("front_pinch", 1.0))
		var pts: PackedVector3Array = PackedVector3Array()
		for s in range(segments):
			var a: float = TAU * float(s) / float(segments)
			var vx: float = cos(a) * rx
			var vz: float = sin(a) * rz
			if vz < 0.0:
				vz *= squash_front
			pts.append(Vector3(ox + vx, y, oz + vz))
		ring_verts.append(pts)

	# Side quads
	for r in range(rings.size() - 1):
		var a_ring: PackedVector3Array = ring_verts[r]
		var b_ring: PackedVector3Array = ring_verts[r + 1]
		var v0: float = float(r) / float(max(rings.size() - 1, 1))
		var v1: float = float(r + 1) / float(max(rings.size() - 1, 1))
		for s in range(segments):
			var sn: int = (s + 1) % segments
			var u0: float = float(s) / float(segments)
			var u1: float = float(s + 1) / float(segments)

			var p00: Vector3 = a_ring[s]
			var p10: Vector3 = a_ring[sn]
			var p01: Vector3 = b_ring[s]
			var p11: Vector3 = b_ring[sn]

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u0, v1))
			st.add_vertex(p01)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)

			st.set_uv(Vector2(u0, v0))
			st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1))
			st.add_vertex(p11)
			st.set_uv(Vector2(u1, v0))
			st.add_vertex(p10)

	# Bottom cap
	if cap_bottom and rings.size() > 0:
		var first_r: Dictionary = rings[0]
		var center_b := Vector3(float(first_r.get("ox", 0.0)), float(first_r["y"]), float(first_r.get("oz", 0.0)))
		var pts_b: PackedVector3Array = ring_verts[0]
		for s in range(segments):
			var sn: int = (s + 1) % segments
			st.add_vertex(center_b)
			st.add_vertex(pts_b[s])
			st.add_vertex(pts_b[sn])

	# Top cap
	if cap_top and rings.size() > 0:
		var last_r: Dictionary = rings[rings.size() - 1]
		var center_t := Vector3(float(last_r.get("ox", 0.0)), float(last_r["y"]), float(last_r.get("oz", 0.0)))
		var pts_t: PackedVector3Array = ring_verts[rings.size() - 1]
		for s in range(segments):
			var sn: int = (s + 1) % segments
			st.add_vertex(center_t)
			st.add_vertex(pts_t[sn])
			st.add_vertex(pts_t[s])

	st.generate_normals()
	return st.commit()


static func create_pelvis_mesh() -> ArrayMesh:
	return build_loft([
		{"y": -0.09, "rx": 0.13, "rz": 0.11},
		{"y": -0.02, "rx": 0.185, "rz": 0.135},
		{"y": 0.08, "rx": 0.17, "rz": 0.125},
		{"y": 0.14, "rx": 0.145, "rz": 0.11},
	], 14)


static func create_abdomen_mesh() -> ArrayMesh:
	return build_loft([
		{"y": 0.0, "rx": 0.145, "rz": 0.11},
		{"y": 0.10, "rx": 0.155, "rz": 0.115},
		{"y": 0.20, "rx": 0.185, "rz": 0.135, "oz": -0.01},
	], 14)


static func create_chest_mesh() -> ArrayMesh:
	return build_loft([
		{"y": 0.0, "rx": 0.185, "rz": 0.135, "oz": -0.01},
		{"y": 0.11, "rx": 0.245, "rz": 0.165, "oz": -0.02, "front_pinch": 1.12},
		{"y": 0.24, "rx": 0.255, "rz": 0.155, "oz": -0.015, "front_pinch": 1.08},
		{"y": 0.31, "rx": 0.18, "rz": 0.115, "oz": 0.0},
		{"y": 0.35, "rx": 0.09, "rz": 0.08, "oz": 0.0},
	], 16)


static func create_neck_mesh() -> ArrayMesh:
	return build_loft([
		{"y": 0.0, "rx": 0.075, "rz": 0.075},
		{"y": 0.09, "rx": 0.064, "rz": 0.068},
	], 12)


static func create_helmet_mesh() -> ArrayMesh:
	return build_loft([
		{"y": 0.0, "rx": 0.085, "rz": 0.095, "oz": -0.015, "front_pinch": 1.15},
		{"y": 0.06, "rx": 0.118, "rz": 0.138, "oz": -0.01, "front_pinch": 1.12},
		{"y": 0.14, "rx": 0.136, "rz": 0.155, "oz": 0.0, "front_pinch": 1.04},
		{"y": 0.22, "rx": 0.125, "rz": 0.145, "oz": 0.015},
		{"y": 0.27, "rx": 0.085, "rz": 0.105, "oz": 0.02},
		{"y": 0.30, "rx": 0.025, "rz": 0.04, "oz": 0.02},
	], 16)


static func create_visor_mesh() -> ArrayMesh:
	# Curved aerodynamic wrap-around visor shield
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var cols: int = 12
	var rows: int = 4
	var grid: Array = []
	for r in range(rows + 1):
		var v: float = float(r) / float(rows)
		var y: float = lerpf(0.09, 0.19, v)
		var row_pts: PackedVector3Array = PackedVector3Array()
		for c in range(cols + 1):
			var u: float = float(c) / float(cols)
			var ang: float = lerpf(-1.18, 1.18, u)
			var radius_x: float = 0.142 - absf(v - 0.5) * 0.015
			var radius_z: float = 0.162 - absf(v - 0.5) * 0.012
			var px: float = sin(ang) * radius_x
			var pz: float = -cos(ang) * radius_z - 0.006
			row_pts.append(Vector3(px, y, pz))
		grid.append(row_pts)
	for r in range(rows):
		for c in range(cols):
			var p00: Vector3 = grid[r][c]
			var p10: Vector3 = grid[r][c + 1]
			var p01: Vector3 = grid[r + 1][c]
			var p11: Vector3 = grid[r + 1][c + 1]
			st.add_vertex(p00)
			st.add_vertex(p11)
			st.add_vertex(p01)
			st.add_vertex(p00)
			st.add_vertex(p10)
			st.add_vertex(p11)
	st.generate_normals()
	return st.commit()


static func create_pauldron_mesh() -> ArrayMesh:
	return build_loft([
		{"y": -0.07, "rx": 0.095, "rz": 0.095},
		{"y": 0.0, "rx": 0.115, "rz": 0.115},
		{"y": 0.06, "rx": 0.09, "rz": 0.105, "ox": -0.015},
		{"y": 0.09, "rx": 0.03, "rz": 0.04, "ox": -0.02},
	], 12)


static func create_upper_arm_mesh() -> ArrayMesh:
	# Extending downward from shoulder joint (0) to elbow (-0.28)
	return build_loft([
		{"y": -0.28, "rx": 0.052, "rz": 0.055},
		{"y": -0.18, "rx": 0.064, "rz": 0.068},
		{"y": -0.08, "rx": 0.072, "rz": 0.076},
		{"y": 0.0, "rx": 0.068, "rz": 0.068},
	], 12)


static func create_forearm_mesh() -> ArrayMesh:
	# Extending downward from elbow (0) to sculpted cyber gauntlet/hand (-0.30)
	return build_loft([
		{"y": -0.31, "rx": 0.042, "rz": 0.058, "oz": -0.01},
		{"y": -0.24, "rx": 0.048, "rz": 0.052},
		{"y": -0.13, "rx": 0.062, "rz": 0.066},
		{"y": 0.0, "rx": 0.054, "rz": 0.056},
	], 12)


static func create_thigh_mesh() -> ArrayMesh:
	# Athletic tapered thigh from hip (0) down to knee (-0.42)
	return build_loft([
		{"y": -0.42, "rx": 0.068, "rz": 0.074},
		{"y": -0.28, "rx": 0.088, "rz": 0.098, "oz": -0.008},
		{"y": -0.12, "rx": 0.102, "rz": 0.112, "oz": -0.005},
		{"y": 0.0, "rx": 0.092, "rz": 0.096},
	], 14)


static func create_shin_mesh() -> ArrayMesh:
	# Tapered athletic calf & cyber shin guard from knee (0) to ankle (-0.42)
	return build_loft([
		{"y": -0.42, "rx": 0.050, "rz": 0.054},
		{"y": -0.28, "rx": 0.066, "rz": 0.076, "oz": 0.012},
		{"y": -0.14, "rx": 0.076, "rz": 0.086, "oz": 0.010},
		{"y": 0.0, "rx": 0.068, "rz": 0.074},
	], 14)


static func create_boot_mesh() -> ArrayMesh:
	# Forward-swept aerodynamic cyber-runner boot
	return build_loft([
		{"y": -0.11, "rx": 0.066, "rz": 0.135, "oz": -0.055, "front_pinch": 1.15},
		{"y": -0.05, "rx": 0.064, "rz": 0.125, "oz": -0.045, "front_pinch": 1.08},
		{"y": 0.02, "rx": 0.056, "rz": 0.075, "oz": -0.01},
	], 12)


static func create_thruster_pod_mesh() -> ArrayMesh:
	return build_loft([
		{"y": -0.17, "rx": 0.068, "rz": 0.058},
		{"y": -0.06, "rx": 0.092, "rz": 0.076},
		{"y": 0.10, "rx": 0.084, "rz": 0.070},
		{"y": 0.19, "rx": 0.045, "rz": 0.042},
	], 12)

