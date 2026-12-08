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


static func create_ribbon_road_along_curve(spline: TrackSpline, width: float = 16.0, thickness: float = 1.4, samples: int = 180) -> ArrayMesh:
	# Builds a continuous closed-loop elevated cyberpunk highway with UV.x=[0..1] across width & UV.y=distance_m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var hw: float = width * 0.5
	var bev: float = 0.85
	var frames: Array = []
	for i in range(samples + 1):
		var dist: float = (float(i) / float(samples)) * spline.loop_length
		var f: Dictionary = spline.sample_track(dist)
		f["dist"] = dist
		frames.append(f)

	for i in range(samples):
		var f0: Dictionary = frames[i]
		var f1: Dictionary = frames[i + 1]
		var c0: Vector3 = f0["pos"]
		var c1: Vector3 = f1["pos"]
		var r0: Vector3 = f0["right"]
		var r1: Vector3 = f1["right"]
		var u0: Vector3 = f0["up"]
		var u1: Vector3 = f1["up"]
		var v0: float = float(f0["dist"])
		var v1: float = float(f1["dist"])

		var tl0: Vector3 = c0 - r0 * hw
		var tr0: Vector3 = c0 + r0 * hw
		var tl1: Vector3 = c1 - r1 * hw
		var tr1: Vector3 = c1 + r1 * hw

		var bl0: Vector3 = c0 - r0 * (hw - bev) - u0 * thickness
		var br0: Vector3 = c0 + r0 * (hw - bev) - u0 * thickness
		var bl1: Vector3 = c1 - r1 * (hw - bev) - u1 * thickness
		var br1: Vector3 = c1 + r1 * (hw - bev) - u1 * thickness

		# Top glossy road deck (normal = +up)
		_add_uv_quad(st, tl0, tl1, tr1, tr0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(1.0, v1), Vector2(1.0, v0))
		# Left beveled hull skirt
		_add_uv_quad(st, bl0, bl1, tl1, tl0, Vector2(0.0, v0), Vector2(0.0, v1), Vector2(0.1, v1), Vector2(0.1, v0))
		# Right beveled hull skirt
		_add_uv_quad(st, tr0, tr1, br1, br0, Vector2(0.9, v0), Vector2(0.9, v1), Vector2(1.0, v1), Vector2(1.0, v0))
		# Underside deck
		_add_uv_quad(st, br0, br1, bl1, bl0, Vector2(0.2, v0), Vector2(0.2, v1), Vector2(0.8, v1), Vector2(0.8, v0))

	st.generate_normals()
	return st.commit()


static func create_ribbon_guardrail(spline: TrackSpline, lateral_offset: float, rail_w: float = 0.45, rail_h: float = 0.82, samples: int = 180) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var hw: float = rail_w * 0.5

	var frames: Array = []
	for i in range(samples + 1):
		var dist: float = (float(i) / float(samples)) * spline.loop_length
		frames.append(spline.sample_track(dist))

	for i in range(samples):
		var f0: Dictionary = frames[i]
		var f1: Dictionary = frames[i + 1]
		var b0: Vector3 = f0["pos"] + f0["right"] * lateral_offset
		var b1: Vector3 = f1["pos"] + f1["right"] * lateral_offset
		var r0: Vector3 = f0["right"]
		var r1: Vector3 = f1["right"]
		var u0: Vector3 = f0["up"]
		var u1: Vector3 = f1["up"]

		var bl0: Vector3 = b0 - r0 * hw
		var br0: Vector3 = b0 + r0 * hw
		var tl0: Vector3 = b0 - r0 * (hw * 0.72) + u0 * rail_h
		var tr0: Vector3 = b0 + r0 * (hw * 0.72) + u0 * rail_h

		var bl1: Vector3 = b1 - r1 * hw
		var br1: Vector3 = b1 + r1 * hw
		var tl1: Vector3 = b1 - r1 * (hw * 0.72) + u1 * rail_h
		var tr1: Vector3 = b1 + r1 * (hw * 0.72) + u1 * rail_h

		_add_quad(st, tl0, tl1, tr1, tr0)
		_add_quad(st, bl0, bl1, tl1, tl0)
		_add_quad(st, tr0, tr1, br1, br0)

	st.generate_normals()
	return st.commit()


static func create_circular_mech_portal(inner_radius: float = 8.4, tube_radius: float = 1.25, arc_segments: int = 28) -> ArrayMesh:
	# Iconic segmented Circular Mechanical Ring Portal from Reference Image 2
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	var ring_sides: int = 8
	var rings: Array = []
	var center_y: float = inner_radius * 0.72

	for i in range(arc_segments + 1):
		var a: float = lerpf(-PI * 0.62, PI * 0.62, float(i) / float(arc_segments))
		var cx: float = sin(a) * inner_radius
		var cy: float = center_y + cos(a) * inner_radius
		var center := Vector3(cx, cy, 0.0)
		var radial := Vector3(sin(a), cos(a), 0.0).normalized()
		var fwd := Vector3(0.0, 0.0, 1.0)
		# Mechanical armored rib modulation every 3rd segment
		var seg_scale: float = 1.18 if (i % 3 == 0) else 0.94

		var pts := PackedVector3Array()
		for s in range(ring_sides):
			var sa: float = TAU * float(s) / float(ring_sides)
			var off: Vector3 = radial * (cos(sa) * tube_radius * seg_scale) + fwd * (sin(sa) * tube_radius * 1.35 * seg_scale)
			pts.append(center + off)
		rings.append(pts)

	for i in range(arc_segments):
		var ra: PackedVector3Array = rings[i]
		var rb: PackedVector3Array = rings[i + 1]
		for s in range(ring_sides):
			var sn: int = (s + 1) % ring_sides
			_add_quad(st, ra[s], rb[s], rb[sn], ra[sn])

	st.generate_normals()
	return st.commit()


static func create_mech_portal_stanchions(road_width: float = 16.5) -> ArrayMesh:
	# Paired left/right industrial stanchions that clamp around the highway outer edges/underside
	# and socket both the outer mech portal ring and inner neon ring tips.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = road_width * 0.5

	for side_val in [-1.0, 1.0]:
		var s: float = float(side_val)
		# 1. Under-deck structural clamp / cross-bracket hugging highway underside (y = -1.85..-0.95)
		var under_clamp := create_chamfered_deck(3.6, 0.90, 3.1, 0.18)
		st.append_from(under_clamp, 0, Transform3D(Basis(), Vector3(s * (hw - 0.15), -1.40, 0.0)))

		# 2. Main vertical outer stanchion outside guardrail (|x| = hw+0.10 .. hw+2.05, y = -1.75..2.45)
		var pylon := create_chamfered_deck(1.95, 4.20, 3.55, 0.25)
		st.append_from(pylon, 0, Transform3D(Basis(), Vector3(s * (hw + 1.07), 0.35, 0.0)))

		# 3. Upper socket collar catching both outer ring tip (±8.59, y=3.25) and inner ring tip (±7.52, y=2.85)
		var collar := create_chamfered_deck(2.85, 1.75, 3.85, 0.28)
		st.append_from(collar, 0, Transform3D(Basis(), Vector3(s * (hw + 0.42), 2.95, 0.0)))

		# 4. Outer buttress rib for grounded industrial silhouette
		var buttress := create_chamfered_deck(1.10, 2.90, 4.10, 0.20)
		st.append_from(buttress, 0, Transform3D(Basis(), Vector3(s * (hw + 1.65), -0.30, 0.0)))

	return st.commit()


static func create_crate_bands_mesh(size: float = 1.45) -> ArrayMesh:
	# Amber energy core ring + slotted side vent strips for the armored supply pod
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = size * 0.5
	# Top holographic/energy core ring
	var top_ring := create_chamfered_deck(size * 0.62, 0.12, size * 0.62, 0.08)
	st.append_from(top_ring, 0, Transform3D(Basis(), Vector3(0.0, size * 0.96, 0.0)))
	# Slotted side vent accent bars on X and Z faces
	var vent_z := create_chamfered_deck(size * 0.56, 0.10, 0.08, 0.03)
	var vent_x := create_chamfered_deck(0.08, 0.10, size * 0.56, 0.03)
	for vy in [size * 0.38, size * 0.58]:
		st.append_from(vent_z, 0, Transform3D(Basis(), Vector3(0.0, vy, h * 0.98)))
		st.append_from(vent_z, 0, Transform3D(Basis(), Vector3(0.0, vy, -h * 0.98)))
		st.append_from(vent_x, 0, Transform3D(Basis(), Vector3(h * 0.98, vy, 0.0)))
		st.append_from(vent_x, 0, Transform3D(Basis(), Vector3(-h * 0.98, vy, 0.0)))
	return st.commit()


static func create_mystery_crate_mesh(size: float = 1.45) -> ArrayMesh:
	# Futuristic armored supply pod / cyber-cache: beveled hull, corner shock bumpers, and armored cap
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: float = size * 0.5
	var body := HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": h * 0.84, "rz": h * 0.84},
		{"y": size * 0.14, "rx": h * 1.00, "rz": h * 1.00},
		{"y": size * 0.82, "rx": h * 1.00, "rz": h * 1.00},
		{"y": size * 0.94, "rx": h * 0.86, "rz": h * 0.86},
	], 8, true, true)
	st.append_from(body, 0, Transform3D.IDENTITY)

	# 4 corner shock-absorber bumpers
	var bumper := create_chamfered_deck(size * 0.22, size * 0.84, size * 0.22, 0.06)
	var off: float = h * 0.86
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			st.append_from(bumper, 0, Transform3D(Basis(), Vector3(float(sx) * off, size * 0.48, float(sz) * off)))

	# Base skid plate
	var skid := create_chamfered_deck(size * 1.06, 0.12, size * 1.06, 0.06)
	st.append_from(skid, 0, Transform3D(Basis(), Vector3(0.0, 0.06, 0.0)))
	return st.commit()


static func create_lightning_coin_mesh(radius: float = 0.48, thickness: float = 0.14) -> ArrayMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = thickness
	mesh.radial_segments = 16
	var st := SurfaceTool.new()
	st.create_from(mesh, 0)
	var arr := ArrayMesh.new()
	# Rotate disc 90 deg around X so coin stands upright facing along track
	var xform := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	st.commit(arr)
	var st2 := SurfaceTool.new()
	st2.begin(Mesh.PRIMITIVE_TRIANGLES)
	st2.append_from(arr, 0, xform)
	st2.generate_normals()
	return st2.commit()


static func _add_uv_quad(
	st: SurfaceTool,
	p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
	uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2
) -> void:
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv3)
	st.add_vertex(p3)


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

