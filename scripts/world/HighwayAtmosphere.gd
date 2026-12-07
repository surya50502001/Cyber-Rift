class_name HighwayAtmosphere
extends Node3D
## Living Sunset Cyberpunk Atmosphere (Addition #4):
## - MultiMesh streams of background glowing highway traffic (2 draw calls)
## - Elevated express cyber-monorail gliding along an overhead viaduct
## - MultiMesh distant high-altitude flying vehicles cruising across the sunset skyline (1 draw call)

var _traffic_fwd_mm: MultiMeshInstance3D = null
var _traffic_rev_mm: MultiMeshInstance3D = null
var _flyers_mm: MultiMeshInstance3D = null
var _monorail_train: Node3D = null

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
	if _traffic_rev_mm != null and _traffic_rev_mm.multimesh != null:
		_traffic_rev_mm.multimesh.visible_instance_count = t_vis
	if _flyers_mm != null and _flyers_mm.multimesh != null:
		_flyers_mm.multimesh.visible_instance_count = f_vis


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

	_traffic_fwd_mm = _make_multimesh(car_mesh, mat_cyan, _traffic_count)
	_traffic_rev_mm = _make_multimesh(car_mesh, mat_tail, _traffic_count)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8088
	for i in range(_traffic_count):
		_traffic_fwd_data.append({
			"lane_x": -32.0 if (i % 2 == 0) else -36.5,
			"y": -7.5,
			"z": lerpf(-290.0, 120.0, float(i) / float(_traffic_count)),
			"spd": rng.randf_range(26.0, 38.0),
		})
		_traffic_rev_data.append({
			"lane_x": 182.0 if (i % 2 == 0) else 186.5,
			"y": -6.5,
			"z": lerpf(-290.0, 120.0, float(i) / float(_traffic_count)),
			"spd": rng.randf_range(24.0, 35.0),
		})


func _setup_flying_vehicles() -> void:
	var shuttle_mesh := ProceduralMeshLib.create_chamfered_deck(2.6, 0.65, 5.8, 0.30)
	var mat_fly := StandardMaterial3D.new()
	mat_fly.albedo_color = Color(0.20, 0.22, 0.40)
	mat_fly.emission_enabled = true
	mat_fly.emission = Color(1.0, 0.66, 0.24)
	mat_fly.emission_energy_multiplier = 2.4

	_flyers_mm = _make_multimesh(shuttle_mesh, mat_fly, _flyer_count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for i in range(_flyer_count):
		_flyer_data.append({
			"center": Vector3(rng.randf_range(-40.0, 180.0), rng.randf_range(24.0, 56.0), rng.randf_range(-240.0, 60.0)),
			"radius": rng.randf_range(45.0, 95.0),
			"ang": rng.randf_range(0.0, TAU),
			"ang_spd": rng.randf_range(0.18, 0.36) * (1.0 if i % 2 == 0 else -1.0),
		})


func _setup_express_monorail() -> void:
	# Overhead viaduct beam running parallel to the West Sunset Straightaway
	var beam_mi := MeshInstance3D.new()
	beam_mi.mesh = ProceduralMeshLib.create_chamfered_deck(2.4, 1.1, 420.0, 0.35)
	var beam_mat := StandardMaterial3D.new()
	beam_mat.albedo_color = Color(0.14, 0.14, 0.28)
	beam_mat.metallic = 0.5
	beam_mat.roughness = 0.4
	beam_mi.material_override = beam_mat
	beam_mi.position = Vector3(-24.0, 11.5, -100.0)
	add_child(beam_mi)

	_monorail_train = Node3D.new()
	_monorail_train.position = Vector3(-24.0, 13.2, 110.0)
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
		_monorail_train.add_child(car)


func _make_multimesh(mesh: Mesh, mat: Material, count: int) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	mmi.multimesh = mm
	mmi.material_override = mat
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

	# Glide express monorail train along viaduct
	if _monorail_train != null:
		_monorail_train.position.z -= 42.0 * dt
		if _monorail_train.position.z < -310.0:
			_monorail_train.position.z = 130.0

