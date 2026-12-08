class_name DystopianFoundationBuilder
extends Node3D
## Builds the grounded dystopian industrial foundation beneath the Neon District Circuit:
## - Dark industrial ground plane at GROUND_Y = -20.0 (below RaceManager.fall_respawn_y = -16.0)
## - MultiMesh highway viaduct piers (caps, twin columns, footings) along TrackSpline
## - MultiMesh lower-level viaduct roads & piers beneath HighwayAtmosphere traffic lanes
## - MultiMesh monorail support pylons along x = -24.0, z = -300..100
## - MultiMesh industrial ground beacons, light pools, and rising steam/smoke plumes

const SHADER_GRID: Shader = preload("res://shaders/cyber_grid.gdshader")
const GROUND_Y: float = -20.0
const HIGHWAY_THICKNESS: float = 1.45
const ZONE_A_END: float = 0.34
const ZONE_B_END: float = 0.67
const SHOWCASE_START: float = 0.41
const SHOWCASE_END: float = 0.57

@export var spline_path: NodePath = NodePath("../TrackSpline")

var _spline: TrackSpline = null
var _mobile_balanced: bool = false

var _steam_mm: MultiMeshInstance3D = null
var _beacon_glow_mm: MultiMeshInstance3D = null
var _beacon_cone_mm: MultiMeshInstance3D = null
var _lower_hazard_mm: MultiMeshInstance3D = null
var _showcase_slabs_mm: MultiMeshInstance3D = null
var _showcase_trenches_mm: MultiMeshInstance3D = null
var _showcase_debris_mm: MultiMeshInstance3D = null
var _showcase_crossties_mm: MultiMeshInstance3D = null
var _showcase_brazier_mm: MultiMeshInstance3D = null
var _pier_mmi_list: Array[MultiMeshInstance3D] = []

# Pre-allocated object pool for steam & battle smoke plumes (zero per-frame heap allocations)
var _pool_base_pos: PackedVector3Array = PackedVector3Array()
var _pool_phase: PackedFloat32Array = PackedFloat32Array()
var _pool_speed: PackedFloat32Array = PackedFloat32Array()
var _pool_drift_x: PackedFloat32Array = PackedFloat32Array()
var _pool_max_h: PackedFloat32Array = PackedFloat32Array()
var _pool_scale_min: PackedFloat32Array = PackedFloat32Array()
var _pool_scale_max: PackedFloat32Array = PackedFloat32Array()
var _pool_color: PackedColorArray = PackedColorArray()
var _pool_peak_alpha: PackedFloat32Array = PackedFloat32Array()
var _steam_count: int = 90
var _beacon_count: int = 36

# Pre-allocated pool for Scrap Showcase brazier & undercarriage light pools
var _brazier_count: int = 24
var _brazier_phase: PackedFloat32Array = PackedFloat32Array()
var _brazier_speed: PackedFloat32Array = PackedFloat32Array()
var _brazier_color: PackedColorArray = PackedColorArray()
var _brazier_is_spark: PackedByteArray = PackedByteArray()


func _ready() -> void:
	_spline = get_node_or_null(spline_path) as TrackSpline
	if _spline == null and get_parent() != null:
		_spline = get_parent().get_node_or_null("TrackSpline") as TrackSpline

	_build_industrial_ground_plane()
	if _spline != null:
		_build_highway_viaduct_piers()
		_build_scrap_showcase_ground_clutter()
	_build_lower_traffic_viaducts()
	_build_monorail_pylons()
	_build_industrial_beacons_and_steam()


func set_quality_mobile_balanced(mobile_balanced: bool) -> void:
	_mobile_balanced = mobile_balanced
	if _steam_mm != null and _steam_mm.multimesh != null:
		_steam_mm.multimesh.visible_instance_count = 32 if mobile_balanced else _steam_count
		_steam_mm.visibility_range_end = 220.0 if mobile_balanced else 340.0
	if _beacon_cone_mm != null and _beacon_cone_mm.multimesh != null:
		_beacon_cone_mm.multimesh.visible_instance_count = 16 if mobile_balanced else _beacon_count
		_beacon_cone_mm.visibility_range_end = 220.0 if mobile_balanced else 360.0
	if _beacon_glow_mm != null:
		_beacon_glow_mm.visibility_range_end = 260.0 if mobile_balanced else 400.0
	if _lower_hazard_mm != null:
		_lower_hazard_mm.visibility_range_end = 220.0 if mobile_balanced else 340.0
	if _showcase_slabs_mm != null:
		_showcase_slabs_mm.visibility_range_end = 240.0 if mobile_balanced else 360.0
	if _showcase_trenches_mm != null:
		_showcase_trenches_mm.visibility_range_end = 210.0 if mobile_balanced else 320.0
	if _showcase_debris_mm != null and _showcase_debris_mm.multimesh != null:
		_showcase_debris_mm.multimesh.visible_instance_count = 20 if mobile_balanced else 36
		_showcase_debris_mm.visibility_range_end = 200.0 if mobile_balanced else 300.0
	if _showcase_crossties_mm != null:
		_showcase_crossties_mm.visibility_range_end = 220.0 if mobile_balanced else 340.0
	if _showcase_brazier_mm != null and _showcase_brazier_mm.multimesh != null:
		_showcase_brazier_mm.multimesh.visible_instance_count = 10 if mobile_balanced else _brazier_count
		_showcase_brazier_mm.visibility_range_end = 190.0 if mobile_balanced else 280.0
	var pier_range: float = 300.0 if mobile_balanced else 440.0
	for mmi: MultiMeshInstance3D in _pier_mmi_list:
		if mmi != null:
			mmi.visibility_range_end = pier_range


func _build_industrial_ground_plane() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(900.0, 900.0)
	plane.subdivide_width = 1
	plane.subdivide_depth = 1

	var mat := ShaderMaterial.new()
	mat.shader = SHADER_GRID
	mat.set_shader_parameter("base_color", Color(0.032, 0.036, 0.060, 1.0))
	mat.set_shader_parameter("minor_line_color", Color(0.065, 0.105, 0.155, 1.0))
	mat.set_shader_parameter("major_line_color", Color(0.075, 0.28, 0.36, 1.0))
	mat.set_shader_parameter("minor_step", 8.0)
	mat.set_shader_parameter("major_step", 40.0)

	var ground_mi := MeshInstance3D.new()
	ground_mi.name = "IndustrialGroundPlane"
	ground_mi.mesh = plane
	ground_mi.material_override = mat
	ground_mi.position = Vector3(70.0, GROUND_Y, -90.0)
	ground_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ground_mi)


func _build_highway_viaduct_piers() -> void:
	var pier_count: int = clampi(int(round(_spline.loop_length / 22.5)), 20, 28)

	var mat_concrete := _make_industrial_metal_mat(Color(0.11, 0.12, 0.19), 0.35, 0.65)
	var mat_steel := _make_industrial_metal_mat(Color(0.16, 0.18, 0.26), 0.55, 0.45)

	var cap_mesh := ProceduralMeshLib.create_chamfered_deck(13.2, 1.35, 2.2, 0.35)
	var col_mesh := ProceduralMeshLib.create_chamfered_deck(1.8, 1.0, 1.8, 0.26)
	var foot_mesh := ProceduralMeshLib.create_chamfered_deck(12.2, 1.4, 3.4, 0.35)

	var cap_mm := _create_multimesh("HighwayPierCaps", cap_mesh, mat_steel, pier_count, 440.0, false, true)
	var col_mm := _create_multimesh("HighwayPierColumns", col_mesh, mat_concrete, pier_count * 2, 440.0, false, true)
	var foot_mm := _create_multimesh("HighwayPierFootings", foot_mesh, mat_concrete, pier_count, 440.0, false, true)
	_pier_mmi_list.append_array([cap_mm, col_mm, foot_mm])

	var ground_embed: float = GROUND_Y - 0.45
	for i in range(pier_count):
		var dist: float = (float(i) / float(pier_count)) * _spline.loop_length
		var f: Dictionary = _spline.sample_track(dist)
		var pos: Vector3 = f["pos"]
		var fwd: Vector3 = Vector3(f["forward"].x, 0.0, f["forward"].z).normalized()
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var basis := Basis(right, Vector3.UP, -fwd)

		# Pier cap embeds slightly into highway underside (pos.y - HIGHWAY_THICKNESS)
		var underside_y: float = pos.y - HIGHWAY_THICKNESS
		var cap_center := Vector3(pos.x, underside_y - 0.50, pos.z)
		cap_mm.multimesh.set_instance_transform(i, Transform3D(basis, cap_center))

		# Twin columns from pier cap into ground footing
		var col_top_y: float = underside_y - 0.90
		var col_h: float = maxf(col_top_y - ground_embed, 1.0)
		var col_center_y: float = (col_top_y + ground_embed) * 0.5
		var col_basis := basis.scaled(Vector3(1.0, col_h, 1.0))
		for side_idx in range(2):
			var lat: float = -3.9 if side_idx == 0 else 3.9
			var col_pos := Vector3(pos.x, col_center_y, pos.z) + right * lat
			col_mm.multimesh.set_instance_transform(i * 2 + side_idx, Transform3D(col_basis, col_pos))

		# Ground footing plinth anchored into GROUND_Y
		var foot_pos := Vector3(pos.x, GROUND_Y + 0.30, pos.z)
		foot_mm.multimesh.set_instance_transform(i, Transform3D(basis, foot_pos))


func _is_clear_of_lower_roads(pos: Vector3) -> bool:
	if pos.z > -315.0 and pos.z < 135.0:
		if absf(pos.x - (-34.25)) < 8.0 or absf(pos.x - 184.25) < 8.0:
			return false
	return true


func _build_scrap_showcase_ground_clutter() -> void:
	# Eliminates bare grid lines beneath & flanking the 0.42..0.56 Scrap District Showcase
	var rng := RandomNumberGenerator.new()
	rng.seed = 2077

	var slab_count: int = 28
	var slab_mesh := ProceduralMeshLib.create_chamfered_deck(14.0, 0.90, 16.0, 0.25)
	var mat_slab := _make_industrial_metal_mat(Color(0.075, 0.072, 0.088), 0.16, 0.90)
	_showcase_slabs_mm = _create_multimesh("ScrapYardGroundSlabs", slab_mesh, mat_slab, slab_count, 360.0)

	var lat_slots: Array[float] = [-26.0, -14.5, 0.0, 14.5, 26.0]
	var slab_idx: int = 0
	for s in range(slab_count):
		var frac: float = lerpf(SHOWCASE_START, SHOWCASE_END, float(s) / float(slab_count - 1))
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var fwd := Vector3(f["forward"].x, 0.0, f["forward"].z).normalized()
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var lat: float = lat_slots[s % lat_slots.size()] + rng.randf_range(-2.2, 2.2)
		var world_p := Vector3(pos.x, GROUND_Y + 0.05, pos.z) + right * lat
		if not _is_clear_of_lower_roads(world_p):
			world_p = Vector3(pos.x, GROUND_Y + 0.05, pos.z) - right * 14.0
		var yaw_basis := Basis(right, Vector3.UP, -fwd).rotated(Vector3.UP, rng.randf_range(-0.18, 0.18))
		var sc := Vector3(rng.randf_range(0.85, 1.35), 1.0, rng.randf_range(0.85, 1.30))
		_showcase_slabs_mm.multimesh.set_instance_transform(slab_idx, Transform3D(yaw_basis.scaled(sc), world_p))
		slab_idx += 1

	# Rusted pipe trenches & conduit runs embedded -0.4m into GROUND_Y
	var trench_count: int = 20
	var trench_mesh := ProceduralMeshLib.create_chamfered_deck(2.2, 1.10, 18.0, 0.22)
	var mat_trench := _make_industrial_metal_mat(Color(0.16, 0.10, 0.08), 0.28, 0.86)
	_showcase_trenches_mm = _create_multimesh("ScrapYardPipeTrenches", trench_mesh, mat_trench, trench_count, 320.0)
	for t in range(trench_count):
		var frac: float = lerpf(SHOWCASE_START + 0.005, SHOWCASE_END - 0.005, float(t) / float(trench_count - 1))
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var fwd := Vector3(f["forward"].x, 0.0, f["forward"].z).normalized()
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var side: float = -1.0 if (t % 2 == 0) else 1.0
		var world_p := Vector3(pos.x, GROUND_Y + 0.15, pos.z) + right * (side * rng.randf_range(11.5, 24.0))
		if not _is_clear_of_lower_roads(world_p):
			world_p = Vector3(pos.x, GROUND_Y + 0.15, pos.z) - right * (side * 12.5)
		var basis := Basis(right, Vector3.UP, -fwd).rotated(Vector3.UP, rng.randf_range(-0.12, 0.12))
		_showcase_trenches_mm.multimesh.set_instance_transform(t, Transform3D(basis, world_p))

	# Faceted scrap-yard debris mounds embedded >= -0.45m into GROUND_Y (36 instances)
	var debris_count: int = 36
	var debris_mesh := SphereMesh.new()
	debris_mesh.radius = 2.6
	debris_mesh.height = 2.2
	debris_mesh.radial_segments = 7
	debris_mesh.rings = 3
	var mat_debris := StandardMaterial3D.new()
	mat_debris.vertex_color_use_as_albedo = true
	mat_debris.metallic = 0.22
	mat_debris.roughness = 0.90
	_showcase_debris_mm = _create_multimesh("ScrapYardDebrisMounds", debris_mesh, mat_debris, debris_count, 300.0, true)
	for d in range(debris_count):
		var frac: float = lerpf(SHOWCASE_START, SHOWCASE_END, float(d) / float(debris_count - 1))
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var right: Vector3 = f["right"]
		var lat: float = (rng.randf_range(10.5, 28.0) * (-1.0 if d % 2 == 0 else 1.0)) if (d % 3 != 0) else rng.randf_range(-6.0, 6.0)
		var world_p := Vector3(pos.x, GROUND_Y + 0.15, pos.z) + right * lat
		if not _is_clear_of_lower_roads(world_p):
			world_p = Vector3(pos.x, GROUND_Y + 0.15, pos.z) - right * 14.0
		var rot_b := Basis.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU))
		var sc := Vector3(rng.randf_range(0.9, 1.8), rng.randf_range(0.55, 1.15), rng.randf_range(0.9, 1.7))
		_showcase_debris_mm.multimesh.set_instance_transform(d, Transform3D(rot_b.scaled(sc), world_p))
		var col := Color(0.18, 0.11, 0.08) if (d % 3 == 0) else (Color(0.11, 0.11, 0.14) if (d % 3 == 1) else Color(0.22, 0.14, 0.09))
		_showcase_debris_mm.multimesh.set_instance_color(d, col)

	# Heavy concrete pier pads / cross-ties uniting highway viaduct & market piers (-0.4m embedded)
	var tie_count: int = 12
	var tie_mesh := ProceduralMeshLib.create_chamfered_deck(34.0, 1.25, 3.2, 0.28)
	var mat_tie := _make_industrial_metal_mat(Color(0.10, 0.10, 0.13), 0.15, 0.90)
	_showcase_crossties_mm = _create_multimesh("ShowcasePierCrossTies", tie_mesh, mat_tie, tie_count, 340.0)
	for c_idx in range(tie_count):
		var frac: float = lerpf(0.42, 0.56, float(c_idx) / float(tie_count - 1))
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var fwd := Vector3(f["forward"].x, 0.0, f["forward"].z).normalized()
		if fwd.length_squared() < 0.01:
			fwd = Vector3.FORWARD
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var basis := Basis(right, Vector3.UP, -fwd)
		_showcase_crossties_mm.multimesh.set_instance_transform(
			c_idx,
			Transform3D(basis, Vector3(pos.x, GROUND_Y + 0.22, pos.z))
		)

	# Showcase brazier/fire, undercarriage bay accents & electrical spark pools (24 instances)
	var mat_brazier := StandardMaterial3D.new()
	mat_brazier.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_brazier.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_brazier.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_brazier.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_brazier.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_brazier.vertex_color_use_as_albedo = true
	var pool_mesh := CylinderMesh.new()
	pool_mesh.top_radius = 0.35
	pool_mesh.bottom_radius = 5.2
	pool_mesh.height = 3.2
	pool_mesh.radial_segments = 10
	_showcase_brazier_mm = _create_multimesh("ShowcaseBrazierGlows", pool_mesh, mat_brazier, _brazier_count, 280.0, true)

	_brazier_phase.resize(_brazier_count)
	_brazier_speed.resize(_brazier_count)
	_brazier_color.resize(_brazier_count)
	_brazier_is_spark.resize(_brazier_count)

	for b in range(_brazier_count):
		var frac: float = lerpf(0.42, 0.56, float(b) / float(_brazier_count - 1))
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		var pos: Vector3 = f["pos"]
		var right: Vector3 = f["right"]
		var is_undercarriage: bool = (b >= 16)
		var world_p: Vector3
		if is_undercarriage:
			var side_u: float = -1.0 if (b % 2 == 0) else 1.0
			world_p = Vector3(pos.x, GROUND_Y + 2.8, pos.z) + right * (side_u * rng.randf_range(9.0, 14.5))
		else:
			var lat: float = (rng.randf_range(11.0, 22.0) * (-1.0 if b % 2 == 0 else 1.0)) if (b % 4 != 0) else rng.randf_range(-5.0, 5.0)
			world_p = Vector3(pos.x, GROUND_Y + 1.45, pos.z) + right * lat
		_showcase_brazier_mm.multimesh.set_instance_transform(b, Transform3D(Basis.IDENTITY, world_p))
		var is_spark: bool = (not is_undercarriage) and (b % 4 == 3)
		_brazier_is_spark[b] = 1 if is_spark else 0
		_brazier_phase[b] = rng.randf_range(0.0, TAU)
		_brazier_speed[b] = rng.randf_range(10.0, 18.0) if is_spark else rng.randf_range(2.8, 5.5)
		if is_undercarriage:
			_brazier_color[b] = Color(0.92, 0.50, 0.16)
		else:
			_brazier_color[b] = Color(0.55, 0.85, 1.0) if is_spark else (Color(0.95, 0.36, 0.08) if (b % 2 == 0) else Color(0.88, 0.52, 0.14))

	_update_showcase_braziers(0.0)


func _build_lower_traffic_viaducts() -> void:
	# Matches HighwayAtmosphere traffic lanes:
	# West: x = -34.25, car center y = -7.5 (bottom -7.86), z = -310..130 (length 440, center z = -90)
	# East: x = 184.25, car center y = -6.5 (bottom -6.86), z = -310..130 (length 440, center z = -90)
	var road_specs: Array[Dictionary] = [
		{"x": -34.25, "top_y": -7.86},
		{"x": 184.25, "top_y": -6.86},
	]
	var road_len: float = 440.0
	var road_z_center: float = -90.0
	var deck_thickness: float = 1.0

	var mat_deck := _make_industrial_metal_mat(Color(0.08, 0.09, 0.14), 0.25, 0.72)
	var mat_pier := _make_industrial_metal_mat(Color(0.12, 0.13, 0.20), 0.42, 0.58)
	var mat_guard := _make_industrial_metal_mat(Color(0.18, 0.20, 0.28), 0.55, 0.42)

	var deck_mesh := ProceduralMeshLib.create_chamfered_deck(10.0, deck_thickness, road_len, 0.35)
	var guard_mesh := ProceduralMeshLib.create_chamfered_deck(0.45, 0.72, road_len, 0.12)
	var deck_mm := _create_multimesh("LowerRoadDecks", deck_mesh, mat_deck, 2, 460.0)
	var guard_mm := _create_multimesh("LowerRoadGuards", guard_mesh, mat_guard, 4, 420.0)
	_pier_mmi_list.append_array([deck_mm, guard_mm])

	var piers_per_road: int = 13
	var total_piers: int = piers_per_road * 2
	var cap_mesh := ProceduralMeshLib.create_chamfered_deck(8.8, 0.90, 1.8, 0.25)
	var col_mesh := ProceduralMeshLib.create_chamfered_deck(1.6, 1.0, 1.6, 0.22)
	var foot_mesh := ProceduralMeshLib.create_chamfered_deck(7.4, 1.2, 2.8, 0.28)

	var cap_mm := _create_multimesh("LowerRoadPierCaps", cap_mesh, mat_guard, total_piers, 440.0)
	var col_mm := _create_multimesh("LowerRoadPierCols", col_mesh, mat_pier, total_piers * 2, 440.0)
	var foot_mm := _create_multimesh("LowerRoadPierFeet", foot_mesh, mat_pier, total_piers, 440.0)
	_pier_mmi_list.append_array([cap_mm, col_mm, foot_mm])

	var ground_embed: float = GROUND_Y - 0.45
	for r_idx in range(road_specs.size()):
		var spec: Dictionary = road_specs[r_idx]
		var rx: float = float(spec["x"])
		var top_y: float = float(spec["top_y"])

		deck_mm.multimesh.set_instance_transform(
			r_idx,
			Transform3D(Basis.IDENTITY, Vector3(rx, top_y - deck_thickness * 0.5, road_z_center))
		)

		guard_mm.multimesh.set_instance_transform(
			r_idx * 2,
			Transform3D(Basis.IDENTITY, Vector3(rx - 4.75, top_y + 0.30, road_z_center))
		)
		guard_mm.multimesh.set_instance_transform(
			r_idx * 2 + 1,
			Transform3D(Basis.IDENTITY, Vector3(rx + 4.75, top_y + 0.30, road_z_center))
		)

		for p in range(piers_per_road):
			var pz: float = lerpf(-295.0, 115.0, float(p) / float(piers_per_road - 1))
			var p_idx: int = r_idx * piers_per_road + p
			var underside_y: float = top_y - deck_thickness

			cap_mm.multimesh.set_instance_transform(
				p_idx,
				Transform3D(Basis.IDENTITY, Vector3(rx, underside_y - 0.35, pz))
			)

			var col_top_y: float = underside_y - 0.65
			var col_h: float = maxf(col_top_y - ground_embed, 1.0)
			var col_center_y: float = (col_top_y + ground_embed) * 0.5
			var col_basis := Basis.IDENTITY.scaled(Vector3(1.0, col_h, 1.0))
			col_mm.multimesh.set_instance_transform(p_idx * 2, Transform3D(col_basis, Vector3(rx - 2.6, col_center_y, pz)))
			col_mm.multimesh.set_instance_transform(p_idx * 2 + 1, Transform3D(col_basis, Vector3(rx + 2.6, col_center_y, pz)))

			foot_mm.multimesh.set_instance_transform(
				p_idx,
				Transform3D(Basis.IDENTITY, Vector3(rx, GROUND_Y + 0.20, pz))
			)

	# Zone C lower-road patched plates & hazard lights (z = -35..115)
	var hazard_z_list: Array[float] = [-30.0, 5.0, 42.0, 78.0, 110.0]
	var hazard_count: int = road_specs.size() * hazard_z_list.size()
	var patch_mesh := ProceduralMeshLib.create_chamfered_deck(4.6, 0.14, 5.5, 0.08)
	var mat_hazard := StandardMaterial3D.new()
	mat_hazard.albedo_color = Color(0.28, 0.14, 0.10)
	mat_hazard.metallic = 0.6
	mat_hazard.roughness = 0.45
	mat_hazard.emission_enabled = true
	mat_hazard.emission = Color(1.0, 0.30, 0.10)
	mat_hazard.emission_energy_multiplier = 0.75
	_lower_hazard_mm = _create_multimesh("LowerRoadZoneCHazards", patch_mesh, mat_hazard, hazard_count, 340.0)
	var h_idx: int = 0
	for r_idx in range(road_specs.size()):
		var spec: Dictionary = road_specs[r_idx]
		var rx: float = float(spec["x"])
		var top_y: float = float(spec["top_y"])
		for hz: float in hazard_z_list:
			var lat_off: float = -1.8 if (h_idx % 2 == 0) else 1.8
			_lower_hazard_mm.multimesh.set_instance_transform(
				h_idx,
				Transform3D(Basis.IDENTITY, Vector3(rx + lat_off, top_y + 0.03, hz))
			)
			h_idx += 1


func _build_monorail_pylons() -> void:
	# Connects HighwayAtmosphere monorail beam (x = -24.0, y = 11.5, height = 1.1) down to GROUND_Y = -20.0
	var pylon_count: int = 17
	var mono_x: float = -24.0
	var beam_underside_y: float = 11.05
	var ground_embed: float = GROUND_Y - 0.45

	var mat_pylon := _make_industrial_metal_mat(Color(0.13, 0.14, 0.24), 0.50, 0.45)
	var cap_mesh := ProceduralMeshLib.create_chamfered_deck(3.2, 1.0, 2.0, 0.25)
	var col_mesh := ProceduralMeshLib.create_chamfered_deck(1.5, 1.0, 1.6, 0.24)
	var foot_mesh := ProceduralMeshLib.create_chamfered_deck(3.6, 1.3, 3.2, 0.30)

	var cap_mm := _create_multimesh("MonorailPylonCaps", cap_mesh, mat_pylon, pylon_count, 440.0)
	var col_mm := _create_multimesh("MonorailPylonCols", col_mesh, mat_pylon, pylon_count, 440.0)
	var foot_mm := _create_multimesh("MonorailPylonFeet", foot_mesh, mat_pylon, pylon_count, 440.0)
	_pier_mmi_list.append_array([cap_mm, col_mm, foot_mm])

	var col_top_y: float = beam_underside_y - 0.35
	var col_h: float = maxf(col_top_y - ground_embed, 1.0)
	var col_center_y: float = (col_top_y + ground_embed) * 0.5
	var col_basis := Basis.IDENTITY.scaled(Vector3(1.0, col_h, 1.0))

	for i in range(pylon_count):
		var pz: float = lerpf(-300.0, 100.0, float(i) / float(pylon_count - 1))
		cap_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(mono_x, beam_underside_y - 0.40, pz)))
		col_mm.multimesh.set_instance_transform(i, Transform3D(col_basis, Vector3(mono_x, col_center_y, pz)))
		foot_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(mono_x, GROUND_Y + 0.25, pz)))


func _get_zone_index(world_pos: Vector3) -> int:
	if _spline == null or _spline.loop_length <= 0.0:
		return 0
	var frac: float = _spline.get_closest_offset(world_pos) / _spline.loop_length
	if frac < ZONE_A_END:
		return 0
	if frac < ZONE_B_END:
		return 1
	return 2


func _build_industrial_beacons_and_steam() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242

	# Zone-tuned industrial ground beacons & additive light pools (36 beacons across Zones A/B/C)
	var beacon_positions: Array[Vector3] = []
	for i in range(_beacon_count):
		var bx: float
		var bz: float
		if i < 24 and _spline != null:
			var frac: float = float(i) / 24.0
			var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
			var p: Vector3 = f["pos"]
			var right: Vector3 = f["right"]
			var side: float = -1.0 if (i % 2 == 0) else 1.0
			var lat: float = side * rng.randf_range(16.0, 26.0)
			var pos_xz: Vector3 = p + right * lat
			bx = pos_xz.x
			bz = pos_xz.z
		elif i % 2 == 0:
			bx = rng.randf_range(-52.0, -40.0)
			bz = lerpf(-280.0, 110.0, float(i - 24) / 12.0)
		else:
			bx = rng.randf_range(190.0, 204.0)
			bz = lerpf(-280.0, 110.0, float(i - 24) / 12.0)
		beacon_positions.append(Vector3(bx, GROUND_Y, bz))

	var mat_post := _make_industrial_metal_mat(Color(0.10, 0.11, 0.16), 0.5, 0.5)
	var post_mesh := CylinderMesh.new()
	post_mesh.top_radius = 0.22
	post_mesh.bottom_radius = 0.34
	post_mesh.height = 3.2
	post_mesh.radial_segments = 6
	var post_mm := _create_multimesh("GroundBeaconPosts", post_mesh, mat_post, _beacon_count, 360.0)
	_pier_mmi_list.append(post_mm)

	var mat_glow := StandardMaterial3D.new()
	mat_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_glow.vertex_color_use_as_albedo = true
	var glow_mesh := SphereMesh.new()
	glow_mesh.radius = 0.42
	glow_mesh.height = 0.84
	glow_mesh.radial_segments = 8
	glow_mesh.rings = 4
	_beacon_glow_mm = _create_multimesh("GroundBeaconGlows", glow_mesh, mat_glow, _beacon_count, 400.0, true)

	var mat_cone := StandardMaterial3D.new()
	mat_cone.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_cone.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_cone.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat_cone.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_cone.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat_cone.vertex_color_use_as_albedo = true
	var cone_mesh := CylinderMesh.new()
	cone_mesh.top_radius = 0.35
	cone_mesh.bottom_radius = 4.0
	cone_mesh.height = 3.6
	cone_mesh.radial_segments = 10
	_beacon_cone_mm = _create_multimesh("GroundBeaconPools", cone_mesh, mat_cone, _beacon_count, 360.0, true)

	for i in range(_beacon_count):
		var bp: Vector3 = beacon_positions[i]
		var zone: int = _get_zone_index(bp)
		var col: Color
		if zone == 0:
			col = Color(0.14, 0.92, 1.0, 1.0) if (i % 2 == 0) else Color(1.0, 0.62, 0.18, 1.0)
		elif zone == 1:
			col = Color(1.0, 0.48, 0.14, 1.0) if (i % 2 == 0) else Color(0.95, 0.72, 0.24, 1.0)
		else:
			col = Color(1.0, 0.18, 0.10, 1.0) if (i % 2 == 0) else Color(1.0, 0.44, 0.10, 1.0)
		var cone_col := Color(col.r, col.g, col.b, 0.18 if zone == 2 else 0.15)
		post_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 1.2, 0.0)))
		_beacon_glow_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 2.95, 0.0)))
		_beacon_glow_mm.multimesh.set_instance_color(i, col * 1.4)
		_beacon_cone_mm.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, bp + Vector3(0.0, 1.4, 0.0)))
		_beacon_cone_mm.multimesh.set_instance_color(i, cone_col)

	# Atmospheric steam vents (14) + Zone C battle smoke stacks (8) + Scrap Showcase vents (8) -> 30 vents x 3 puffs = 90 pooled plumes
	var steam_vents: int = 14
	var battle_vents: int = 8
	var showcase_vents: int = 8
	var total_vents: int = steam_vents + battle_vents + showcase_vents
	_steam_count = total_vents * 3

	var vent_mesh := CylinderMesh.new()
	vent_mesh.top_radius = 0.95
	vent_mesh.bottom_radius = 1.35
	vent_mesh.height = 3.8
	vent_mesh.radial_segments = 8
	var vent_mm := _create_multimesh("IndustrialSteamVents", vent_mesh, mat_post, total_vents, 340.0)
	_pier_mmi_list.append(vent_mm)

	var mat_steam := StandardMaterial3D.new()
	mat_steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat_steam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat_steam.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat_steam.vertex_color_use_as_albedo = true
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.45
	puff_mesh.radial_segments = 8
	puff_mesh.rings = 4
	_steam_mm = _create_multimesh("IndustrialSteamPlumes", puff_mesh, mat_steam, _steam_count, 340.0, true)

	_pool_base_pos.resize(_steam_count)
	_pool_phase.resize(_steam_count)
	_pool_speed.resize(_steam_count)
	_pool_drift_x.resize(_steam_count)
	_pool_max_h.resize(_steam_count)
	_pool_scale_min.resize(_steam_count)
	_pool_scale_max.resize(_steam_count)
	_pool_color.resize(_steam_count)
	_pool_peak_alpha.resize(_steam_count)

	for v in range(total_vents):
		var is_battle: bool = (v >= steam_vents and v < steam_vents + battle_vents)
		var is_showcase: bool = (v >= steam_vents + battle_vents)
		var vpos: Vector3
		if is_battle and _spline != null:
			var b_idx: int = v - steam_vents
			var frac: float = lerpf(0.69, 0.96, float(b_idx) / float(battle_vents - 1))
			var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
			var side: float = -1.0 if (b_idx % 2 == 0) else 1.0
			var lat_pos: Vector3 = f["pos"] + f["right"] * (side * rng.randf_range(16.5, 25.0))
			vpos = Vector3(lat_pos.x, GROUND_Y, lat_pos.z)
		elif is_showcase and _spline != null:
			var s_idx: int = v - (steam_vents + battle_vents)
			var frac: float = lerpf(0.425, 0.555, float(s_idx) / float(showcase_vents - 1))
			var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
			var side: float = -1.0 if (s_idx % 2 == 0) else 1.0
			var lat_pos: Vector3 = f["pos"] + f["right"] * (side * rng.randf_range(15.0, 23.0))
			vpos = Vector3(lat_pos.x, GROUND_Y, lat_pos.z)
		else:
			var vx: float = -45.0 + rng.randf_range(-5.0, 5.0) if (v % 2 == 0) else 195.0 + rng.randf_range(-5.0, 5.0)
			var vz: float = lerpf(-260.0, 95.0, float(v) / float(steam_vents - 1))
			vpos = Vector3(vx, GROUND_Y, vz)

		vent_mm.multimesh.set_instance_transform(v, Transform3D(Basis.IDENTITY, vpos + Vector3(0.0, 1.5, 0.0)))

		var zone: int = _get_zone_index(vpos)
		var base_col: Color
		if is_battle or zone == 2:
			base_col = Color(0.16, 0.14, 0.17) if (v % 2 == 0) else Color(0.32, 0.19, 0.13)
		elif is_showcase or zone == 1:
			base_col = Color(0.42, 0.34, 0.30) if (v % 2 == 0) else Color(0.62, 0.46, 0.34)
		else:
			base_col = Color(0.54, 0.56, 0.68)

		for p in range(3):
			var idx: int = v * 3 + p
			_pool_base_pos[idx] = vpos + Vector3(0.0, 3.6, 0.0)
			_pool_phase[idx] = fmod(float(p) / 3.0 + rng.randf_range(0.0, 0.12), 1.0)
			_pool_speed[idx] = rng.randf_range(0.12, 0.20) if is_battle else rng.randf_range(0.16, 0.26)
			_pool_drift_x[idx] = rng.randf_range(1.0, 2.4) if is_battle else rng.randf_range(0.6, 1.6)
			_pool_max_h[idx] = rng.randf_range(24.0, 34.0) if is_battle else (rng.randf_range(16.0, 25.0) if is_showcase else rng.randf_range(14.0, 22.0))
			_pool_scale_min[idx] = 1.6 if is_battle else 1.1
			_pool_scale_max[idx] = 5.8 if is_battle else (4.6 if is_showcase else 4.2)
			_pool_color[idx] = base_col
			_pool_peak_alpha[idx] = 0.34 if is_battle else (0.26 if is_showcase else 0.22)

	_update_steam_pool(0.0)


func _process(dt: float) -> void:
	_update_steam_pool(dt)
	_update_showcase_braziers(dt)


func _update_showcase_braziers(dt: float) -> void:
	if _showcase_brazier_mm == null or _showcase_brazier_mm.multimesh == null:
		return
	var mm: MultiMesh = _showcase_brazier_mm.multimesh
	var vis_count: int = mini(mm.visible_instance_count, _brazier_count)
	for i in range(vis_count):
		var ph: float = fmod(_brazier_phase[i] + _brazier_speed[i] * dt, TAU)
		_brazier_phase[i] = ph
		var c: Color = _brazier_color[i]
		var alpha: float
		if _brazier_is_spark[i] == 1:
			var pulse: float = maxf(0.0, sin(ph) * sin(ph * 2.7))
			alpha = 0.03 + pulse * 0.22
		else:
			alpha = 0.11 + 0.06 * sin(ph) + 0.03 * cos(ph * 2.3)
		mm.set_instance_color(i, Color(c.r, c.g, c.b, alpha))


func _update_steam_pool(dt: float) -> void:
	if _steam_mm == null or _steam_mm.multimesh == null:
		return
	var mm: MultiMesh = _steam_mm.multimesh
	var vis_count: int = mini(mm.visible_instance_count, _steam_count)
	for i in range(vis_count):
		var phase: float = fmod(_pool_phase[i] + _pool_speed[i] * dt, 1.0)
		_pool_phase[i] = phase
		var base: Vector3 = _pool_base_pos[i]
		var rise: float = phase * _pool_max_h[i]
		var scale_xy: float = lerpf(_pool_scale_min[i], _pool_scale_max[i], phase)
		var scale_y: float = lerpf(_pool_scale_min[i] * 0.85, _pool_scale_max[i] * 0.68, phase)
		var pos := Vector3(base.x + phase * _pool_drift_x[i], base.y + rise, base.z)
		var alpha: float = sin(phase * PI) * _pool_peak_alpha[i]
		var c: Color = _pool_color[i]
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(scale_xy, scale_y, scale_xy)), pos))
		mm.set_instance_color(i, Color(c.r, c.g, c.b, alpha))


func _create_multimesh(
	node_name: String,
	mesh: Mesh,
	mat: Material,
	count: int,
	vis_range: float,
	use_colors: bool = false,
	cast_shadows: bool = false
) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = use_colors
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = count
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = vis_range
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	return mmi


func _make_industrial_metal_mat(albedo: Color, metallic_val: float, rough_val: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = albedo
	mat.metallic = metallic_val
	mat.roughness = rough_val
	return mat
