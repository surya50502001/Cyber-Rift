class_name HighwayAtmosphere
extends Node3D
## Living Sunset Cyberpunk Atmosphere (Addition #4):
## - MultiMesh streams of background glowing highway traffic (2 draw calls)
## - Elevated express cyber-monorail gliding along an overhead viaduct
## - MultiMesh distant high-altitude flying vehicles cruising across the sunset skyline (1 draw call)

var _traffic_fwd_mm: MultiMeshInstance3D = null
var _traffic_rev_mm: MultiMeshInstance3D = null
var _flyers_mm: MultiMeshInstance3D = null
var _monorail_beam_mi: MeshInstance3D = null
var _monorail_train: Node3D = null
var _monorail_cars: Array[MeshInstance3D] = []

var _traffic_count: int = 24
var _flyer_count: int = 16
var _time: float = 0.0

var _traffic_fwd_data: Array = []
var _traffic_rev_data: Array = []
var _flyer_data: Array = []


func _ready() -> void:
	_setup_background_traffic()
	_setup_flying_vehicles()
	_setup_express_monorail()


func set_quality_mobile_balanced(mobile_balanced: bool) -> void:
	var t_vis: int = 10 if mobile_balanced else _traffic_count
	var f_vis: int = 7 if mobile_balanced else _flyer_count
	if _traffic_fwd_mm != null and _traffic_fwd_mm.multimesh != null:
		_traffic_fwd_mm.multimesh.visible_instance_count = t_vis
		_traffic_fwd_mm.visibility_range_end = 300.0 if mobile_balanced else 420.0
	if _traffic_rev_mm != null and _traffic_rev_mm.multimesh != null:
		_traffic_rev_mm.multimesh.visible_instance_count = t_vis
		_traffic_rev_mm.visibility_range_end = 300.0 if mobile_balanced else 420.0
	if _flyers_mm != null and _flyers_mm.multimesh != null:
		_flyers_mm.multimesh.visible_instance_count = f_vis
		_flyers_mm.visibility_range_end = 360.0 if mobile_balanced else 520.0
	var mono_range: float = 320.0 if mobile_balanced else 460.0
	if _monorail_beam_mi != null:
		_monorail_beam_mi.visibility_range_end = mono_range
	for car: MeshInstance3D in _monorail_cars:
		if car != null:
			car.visibility_range_end = mono_range


func _setup_background_traffic() -> void:
	var car_mesh := ProceduralMeshLib.create_chamfered_deck(1.9, 0.72, 4.2, 0.25)

	var mat_cyan := StandardMaterial3D.new()
	mat_cyan.albedo_color = Color(0.14, 0.20, 0.36)
	mat_cyan.emission_enabled = true
	mat_cyan.emission = Color(0.15, 0.92, 1.0)
	mat_cyan.emission_energy_multiplier = 2.0

	var mat_tail := StandardMaterial3D.new()
	mat_tail.albedo_color = Color(0.18, 0.12, 0.28)
	mat_tail.emission_enabled = true
	mat_tail.emission = Color(1.0, 0.26, 0.48)
	mat_tail.emission_energy_multiplier = 2.2

	_traffic_fwd_mm = _make_multimesh(car_mesh, mat_cyan, _traffic_count, 420.0)
	_traffic_rev_mm = _make_multimesh(car_mesh, mat_tail, _traffic_count, 420.0)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8088
	for i in range(_traffic_count):
		var f_entry: Dictionary = {
			"lane_x": -32.0 if (i % 2 == 0) else -36.5,
			"y": -7.5,
			"z": lerpf(-290.0, 120.0, float(i) / float(_traffic_count)),
			"spd": rng.randf_range(26.0, 38.0),
		}
		_traffic_fwd_data.append(f_entry)
		_traffic_fwd_mm.multimesh.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, Vector3(float(f_entry["lane_x"]), float(f_entry["y"]), float(f_entry["z"])))
		)

		var r_entry: Dictionary = {
			"lane_x": 182.0 if (i % 2 == 0) else 186.5,
			"y": -6.5,
			"z": lerpf(-290.0, 120.0, float(i) / float(_traffic_count)),
			"spd": rng.randf_range(24.0, 35.0),
		}
		_traffic_rev_data.append(r_entry)
		_traffic_rev_mm.multimesh.set_instance_transform(
			i, Transform3D(Basis.IDENTITY, Vector3(float(r_entry["lane_x"]), float(r_entry["y"]), float(r_entry["z"])))
		)


func _setup_flying_vehicles() -> void:
	var shuttle_mesh := _create_cyber_shuttle_mesh()
	var mat_fly := StandardMaterial3D.new()
	mat_fly.albedo_color = Color(0.11, 0.13, 0.19)
	mat_fly.metallic = 0.55
	mat_fly.roughness = 0.55
	mat_fly.emission_enabled = true
	mat_fly.emission = Color(0.90, 0.48, 0.16)
	mat_fly.emission_energy_multiplier = 0.55

	_flyers_mm = _make_multimesh(shuttle_mesh, mat_fly, _flyer_count, 520.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for i in range(_flyer_count):
		var fd: Dictionary = {
			"center": Vector3(rng.randf_range(-40.0, 180.0), rng.randf_range(24.0, 56.0), rng.randf_range(-240.0, 60.0)),
			"radius": rng.randf_range(45.0, 95.0),
			"ang": rng.randf_range(0.0, TAU),
			"ang_spd": rng.randf_range(0.18, 0.36) * (1.0 if i % 2 == 0 else -1.0),
		}
		_flyer_data.append(fd)
		var c: Vector3 = fd["center"]
		var rad: float = float(fd["radius"])
		var ang: float = float(fd["ang"])
		var pos := Vector3(c.x + cos(ang) * rad, c.y + sin(ang * 2.0) * 2.2, c.z + sin(ang) * rad)
		_flyers_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, pos))


func _setup_express_monorail() -> void:
	# Overhead viaduct beam running parallel to the West Sunset Straightaway (z = -310..130)
	_monorail_beam_mi = MeshInstance3D.new()
	_monorail_beam_mi.mesh = ProceduralMeshLib.create_chamfered_deck(2.4, 1.1, 440.0, 0.35)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.14, 0.14, 0.28)
	beam_mat.metallic = 0.5
	beam_mat.roughness = 0.4
	_monorail_beam_mi.material_override = beam_mat
	_monorail_beam_mi.position = Vector3(-24.0, 11.5, -90.0)
	_monorail_beam_mi.visibility_range_end = 460.0
	_monorail_beam_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_monorail_beam_mi)

	_monorail_train = Node3D.new()
	_monorail_train.position = Vector3(-24.0, 13.2, 86.0)
	add_child(_monorail_train)

	var car_mat := HumanoidMeshBuilder.make_npr_material(
		Color(0.92, 0.52, 0.18),
		Color(0.15, 0.95, 1.0),
		0.45, 0.25, Color(1.0, 0.72, 0.25), 0.75, 0.12
	)
	var car_mesh := ProceduralMeshLib.create_chamfered_deck(2.8, 2.3, 11.5, 0.45)
	for c in range(4):
		var car := MeshInstance3D.new()
		car.mesh = car_mesh
		car.material_override = car_mat
		car.position = Vector3(0.0, 0.0, float(c) * 12.4)
		car.visibility_range_end = 460.0
		car.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_monorail_train.add_child(car)
		_monorail_cars.append(car)


func _create_cyber_shuttle_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Sleek tapered fuselage (-Z forward)
	_add_box(st, Vector3(0.0, 0.0, 0.0), Vector3(1.15, 0.68, 5.4))
	# Tapered nose cone
	_add_box(st, Vector3(0.0, -0.05, -3.1), Vector3(0.75, 0.44, 1.3))
	# Swept port & starboard wings
	_add_box(st, Vector3(-1.75, -0.04, 0.55), Vector3(2.4, 0.14, 1.55))
	_add_box(st, Vector3(1.75, -0.04, 0.55), Vector3(2.4, 0.14, 1.55))
	# Twin rear thruster nacelles
	_add_box(st, Vector3(-1.05, 0.08, 2.0), Vector3(0.55, 0.50, 1.7))
	_add_box(st, Vector3(1.05, 0.08, 2.0), Vector3(0.55, 0.50, 1.7))
	# Dorsal stabilizer fin
	_add_box(st, Vector3(0.0, 0.52, 1.75), Vector3(0.16, 0.65, 1.3))
	st.generate_normals()
	return st.commit()


func _add_box(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var p000 := center + Vector3(-hx, -hy, -hz)
	var p100 := center + Vector3(hx, -hy, -hz)
	var p110 := center + Vector3(hx, hy, -hz)
	var p010 := center + Vector3(-hx, hy, -hz)
	var p001 := center + Vector3(-hx, -hy, hz)
	var p101 := center + Vector3(hx, -hy, hz)
	var p111 := center + Vector3(hx, hy, hz)
	var p011 := center + Vector3(-hx, hy, hz)
	# Top (+Y)
	_add_quad(st, p011, p111, p110, p010)
	# Bottom (-Y)
	_add_quad(st, p000, p100, p101, p001)
	# Front (-Z)
	_add_quad(st, p000, p010, p110, p100)
	# Back (+Z)
	_add_quad(st, p101, p111, p011, p001)
	# Left (-X)
	_add_quad(st, p001, p011, p010, p000)
	# Right (+X)
	_add_quad(st, p100, p110, p111, p101)


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)
	st.add_vertex(a)
	st.add_vertex(c)
	st.add_vertex(d)


func _make_multimesh(mesh: Mesh, mat: Material, count: int, vis_range: float = 0.0) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if vis_range > 0.0:
		mmi.visibility_range_end = vis_range
	add_child(mmi)
	return mmi


func _process(dt: float) -> void:
	_time += dt

	# Update background highway traffic
	if _traffic_fwd_mm != null:
		var mm_f: MultiMesh = _traffic_fwd_mm.multimesh
		for i in range(mm_f.visible_instance_count):
			var d: Dictionary = _traffic_fwd_data[i]
			var z: float = float(d["z"]) - float(d["spd"]) * dt
			if z < -300.0:
				z += 420.0
			d["z"] = z
			mm_f.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(float(d["lane_x"]), float(d["y"]), z)))

	if _traffic_rev_mm != null:
		var mm_r: MultiMesh = _traffic_rev_mm.multimesh
		for i in range(mm_r.visible_instance_count):
			var d: Dictionary = _traffic_rev_data[i]
			var z: float = float(d["z"]) + float(d["spd"]) * dt
			if z > 130.0:
				z -= 420.0
			d["z"] = z
			mm_r.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(float(d["lane_x"]), float(d["y"]), z)))

	# Update distant flying shuttles along sweeping aerial orbits
	if _flyers_mm != null:
		var mm_air: MultiMesh = _flyers_mm.multimesh
		for i in range(mm_air.visible_instance_count):
			var fd: Dictionary = _flyer_data[i]
			var ang: float = float(fd["ang"]) + float(fd["ang_spd"]) * dt
			fd["ang"] = ang
			var c: Vector3 = fd["center"]
			var rad: float = float(fd["radius"])
			var pos := Vector3(c.x + cos(ang) * rad, c.y + sin(ang * 2.0) * 2.2, c.z + sin(ang) * rad)
			var tangent := Vector3(-sin(ang) * float(fd["ang_spd"]), 0.0, cos(ang) * float(fd["ang_spd"])).normalized()
			var basis := Basis.looking_at(tangent if tangent.length_squared() > 0.01 else Vector3.FORWARD, Vector3.UP)
			mm_air.set_instance_transform(i, Transform3D(basis, pos))

	# Glide express monorail train along viaduct (staying within z = -310..130 beam bounds)
	if _monorail_train != null:
		_monorail_train.position.z -= 42.0 * dt
		if _monorail_train.position.z < -305.0:
			_monorail_train.position.z = 86.0

