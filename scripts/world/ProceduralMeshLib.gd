class_name ProceduralMeshLib
extends RefCounted
## Generates sculpted, chamfered, curved NPR architectural meshes for Cyber Rift arenas & mazes.
## Avoids flat primitive boxes in favor of beveled decks, parabolic arches, tapered spires, and hex islands.


static func create_chamfered_deck(width: float, height: float, length: float, bevel: float = 0.6) -> ArrayMesh:
	# Extrudes a sleek beveled highway cross-section along Z (-length/2 to +length/2)
	var hw: float = width * 0.5
	var hh: float = height * 0.5
	var b: float = minf(bevel, minf(hw * 0.25, hh * 0.8))
	var profile: Array[Vector2] = [
		Vector2(-hw, hh),
		Vector2(hw, hh),
		Vector2(hw, hh - b * 0.4),
		Vector2(hw - b, -hh),
		Vector2(-hw + b, -hh),
		Vector2(-hw, hh - b * 0.4),
	]
	return _extrude_profile_z(profile, length)


static func create_beveled_barrier(width: float, height: float, depth: float) -> ArrayMesh:
	# Sloped sci-fi jersey/vault barrier profile extruded along X
	var hd: float = depth * 0.5
	var profile_yz: Array[Vector2] = [
		Vector2(-hd, 0.0),
		Vector2(hd, 0.0),
		Vector2(hd * 0.72, height * 0.65),
		Vector2(hd * 0.38, height),
		Vector2(-hd * 0.38, height),
		Vector2(-hd * 0.72, height * 0.65),
	]
	return _extrude_profile_x(profile_yz, width)


static func create_parabolic_arch(span_width: float, peak_height: float, radius: float = 0.55, arc_steps: int = 20, ring_sides: int = 8) -> ArrayMesh:
	# Sweeps an octagonal profile along a parabolic arch in the XY plane
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var rings: Array = []
	for i in range(arc_steps + 1):
		var t: float = float(i) / float(arc_steps)
		var u: float = (t * 2.0) - 1.0 # -1 to +1
		var cx: float = u * (span_width * 0.5)
		var cy: float = peak_height * (1.0 - u * u)
		var center := Vector3(cx, cy, 0.0)

		# Tangent of parabola
		var dx: float = span_width * 0.5
		var dy: float = -2.0 * peak_height * u
		var tangent := Vector3(dx, dy, 0.0).normalized()
		var side_n := Vector3(-tangent.y, tangent.x, 0.0).normalized()
		var fwd_n := Vector3(0.0, 0.0, 1.0)

		var pts := PackedVector3Array()
		for s in range(ring_sides):
			var ang: float = TAU * float(s) / float(ring_sides)
			var offset: Vector3 = side_n * (cos(ang) * radius) + fwd_n * (sin(ang) * radius * 0.85)
			pts.append(center + offset)
		rings.append(pts)

	for i in range(arc_steps):
		var ra: PackedVector3Array = rings[i]
		var rb: PackedVector3Array = rings[i + 1]
		for s in range(ring_sides):
			var sn: int = (s + 1) % ring_sides
			st.add_vertex(ra[s])
			st.add_vertex(rb[s])
			st.add_vertex(rb[sn])

			st.add_vertex(ra[s])
			st.add_vertex(rb[sn])
			st.add_vertex(ra[sn])

	st.generate_normals()
	return st.commit()


static func create_curved_ramp(width: float, length: float, rise: float, steps: int = 12) -> ArrayMesh:
	# Smooth concave-to-level cyber parkour launch ramp along -Z (from z=+length/2 at y=0 to z=-length/2 at y=rise)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = width * 0.5
	var thickness: float = 0.45

	for i in range(steps):
		var t0: float = float(i) / float(steps)
		var t1: float = float(i + 1) / float(steps)
		var z0: float = lerpf(length * 0.5, -length * 0.5, t0)
		var z1: float = lerpf(length * 0.5, -length * 0.5, t1)
		# Smooth S-curve rise for silky wheel/foot transition
		var y0: float = rise * (t0 * t0 * (3.0 - 2.0 * t0))
		var y1: float = rise * (t1 * t1 * (3.0 - 2.0 * t1))

		var tl0 := Vector3(-hw, y0, z0)
		var tr0 := Vector3(hw, y0, z0)
		var tl1 := Vector3(-hw, y1, z1)
		var tr1 := Vector3(hw, y1, z1)

		var bl0 := Vector3(-hw + 0.25, y0 - thickness, z0)
		var br0 := Vector3(hw - 0.25, y0 - thickness, z0)
		var bl1 := Vector3(-hw + 0.25, y1 - thickness, z1)
		var br1 := Vector3(hw - 0.25, y1 - thickness, z1)

		# Top surface
		_add_quad(st, tl0, tr0, tr1, tl1)
		# Bottom surface
		_add_quad(st, br0, bl0, bl1, br1)
		# Left beveled skirt
		_add_quad(st, bl0, tl0, tl1, bl1)
		# Right beveled skirt
		_add_quad(st, tr0, br0, br1, tr1)

	st.generate_normals()
	return st.commit()


static func create_floating_hex_platform(radius: float, deck_height: float = 0.65) -> ArrayMesh:
	# Sculpted hexagonal sky-island with beveled rim and tapered turbine under-hull
	return HumanoidMeshBuilder.build_loft([
		{"y": -deck_height * 2.2, "rx": radius * 0.28, "rz": radius * 0.28},
		{"y": -deck_height * 0.8, "rx": radius * 0.72, "rz": radius * 0.72},
		{"y": -deck_height * 0.2, "rx": radius * 1.0, "rz": radius * 1.0},
		{"y": 0.0, "rx": radius * 0.94, "rz": radius * 0.94},
	], 6, true, true)


static func create_tapered_tower(base_rx: float, base_rz: float, height: float) -> ArrayMesh:
	# Chamfered octagonal multi-setback cyberpunk skyscraper with stylized spire silhouette
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": base_rx, "rz": base_rz},
		{"y": height * 0.48, "rx": base_rx * 0.94, "rz": base_rz * 0.94},
		{"y": height * 0.52, "rx": base_rx * 0.76, "rz": base_rz * 0.76},
		{"y": height * 0.84, "rx": base_rx * 0.70, "rz": base_rz * 0.70},
		{"y": height * 0.88, "rx": base_rx * 0.45, "rz": base_rz * 0.45},
		{"y": height * 0.97, "rx": base_rx * 0.32, "rz": base_rz * 0.32},
		{"y": height, "rx": base_rx * 0.08, "rz": base_rz * 0.08},
	], 8, true, true)


static func create_hex_pylon(radius: float, height: float) -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": radius * 1.15, "rz": radius * 1.15},
		{"y": height * 0.12, "rx": radius * 0.88, "rz": radius * 0.88},
		{"y": height * 0.85, "rx": radius * 0.78, "rz": radius * 0.78},
		{"y": height * 0.96, "rx": radius * 1.05, "rz": radius * 1.05},
		{"y": height, "rx": radius * 0.55, "rz": radius * 0.55},
	], 6, true, true)


static func create_energy_core_mesh(radius: float = 0.45) -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": -radius * 1.35, "rx": 0.02, "rz": 0.02},
		{"y": 0.0, "rx": radius, "rz": radius},
		{"y": radius * 1.35, "rx": 0.02, "rz": 0.02},
	], 6, false, false)


static func _extrude_profile_z(profile: Array[Vector2], length: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hz: float = length * 0.5
	var n: int = profile.size()

	for i in range(n):
		var j: int = (i + 1) % n
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[j]
		var p0 := Vector3(a.x, a.y, hz)
		var p1 := Vector3(b.x, b.y, hz)
		var p2 := Vector3(b.x, b.y, -hz)
		var p3 := Vector3(a.x, a.y, -hz)
		_add_quad(st, p0, p1, p2, p3)

	# Front (+Z) and Back (-Z) caps via fan from centroid
	var c := Vector2.ZERO
	for pt in profile:
		c += pt
	c /= float(max(n, 1))
	for i in range(n):
		var j: int = (i + 1) % n
		st.add_vertex(Vector3(c.x, c.y, hz))
		st.add_vertex(Vector3(profile[j].x, profile[j].y, hz))
		st.add_vertex(Vector3(profile[i].x, profile[i].y, hz))

		st.add_vertex(Vector3(c.x, c.y, -hz))
		st.add_vertex(Vector3(profile[i].x, profile[i].y, -hz))
		st.add_vertex(Vector3(profile[j].x, profile[j].y, -hz))

	st.generate_normals()
	return st.commit()


static func _extrude_profile_x(profile_yz: Array[Vector2], width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx: float = width * 0.5
	var n: int = profile_yz.size()

	for i in range(n):
		var j: int = (i + 1) % n
		var a: Vector2 = profile_yz[i]
		var b: Vector2 = profile_yz[j]
		var p0 := Vector3(-hx, a.y, a.x)
		var p1 := Vector3(-hx, b.y, b.x)
		var p2 := Vector3(hx, b.y, b.x)
		var p3 := Vector3(hx, a.y, a.x)
		_add_quad(st, p0, p1, p2, p3)

	var c := Vector2.ZERO
	for pt in profile_yz:
		c += pt
	c /= float(max(n, 1))
	for i in range(n):
		var j: int = (i + 1) % n
		st.add_vertex(Vector3(-hx, c.y, c.x))
		st.add_vertex(Vector3(-hx, profile_yz[j].y, profile_yz[j].x))
		st.add_vertex(Vector3(-hx, profile_yz[i].y, profile_yz[i].x))

		st.add_vertex(Vector3(hx, c.y, c.x))
		st.add_vertex(Vector3(hx, profile_yz[i].y, profile_yz[i].x))
		st.add_vertex(Vector3(hx, profile_yz[j].y, profile_yz[j].x))

	st.generate_normals()
	return st.commit()


static func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)
