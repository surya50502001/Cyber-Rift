class_name DystopianSkylineBuilder
extends Node3D
## Batched 3-zone, 3-layer dystopian cyberpunk skyline & overhead infrastructure around TrackSpline.
## Zone A (0.00..0.34): Industrial City (refineries, cooling stacks, tall active towers, dense pipes/cables).
## Zone B (0.34..0.67): Scrap District (lower settlement megablocks, gantry cranes, salvage towers, amber/rust).
## Zone C (0.67..1.00): Battle District (sheared/tilted ruins, skeletal frames, broken bridges, emergency flicker).

@export var spline_path: NodePath = NodePath("../TrackSpline")

const GROUND_Y: float = -20.0
const TRACK_CLEARANCE: float = 24.0
const SHADER_ARCH: Shader = preload("res://shaders/npr/npr_architecture.gdshader")

var _spline: TrackSpline = null
var _placed_buildings: Array[Dictionary] = []

var _layer_multimeshes: Array[Dictionary] = []
var _cables_mi: MeshInstance3D = null


func _ready() -> void:
	_spline = get_node_or_null(spline_path) as TrackSpline
	if _spline == null:
		_spline = TrackSpline.new()

	_build_skyline()


func set_quality_mobile_balanced(mobile_balanced: bool) -> void:
	for entry: Dictionary in _layer_multimeshes:
		var mmi: MultiMeshInstance3D = entry["mmi"]
		var full_count: int = entry["full_count"]
		var mobile_ratio: float = entry["mobile_ratio"]
		if mmi != null and mmi.multimesh != null:
			mmi.multimesh.visible_instance_count = maxi(1, int(round(float(full_count) * mobile_ratio))) if mobile_balanced else full_count
	if _cables_mi != null:
		_cables_mi.visibility_range_end = 180.0 if mobile_balanced else 280.0


func _build_skyline() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2099

	# Zone A: Industrial City materials (active cyan/violet/amber grids)
	var mat_za_ind := _make_arch_mat(
		Color(0.08, 0.09, 0.14), Color(0.18, 0.16, 0.26),
		Color(0.16, 0.94, 1.0), Color(1.0, 0.64, 0.18),
		0.26, 1.20, 56.0, 3.6, 1.0, 0.58, 0.28, 0.26, 0.0
	)
	var mat_za_cool := _make_arch_mat(
		Color(0.11, 0.10, 0.15), Color(0.22, 0.18, 0.26),
		Color(1.0, 0.55, 0.22), Color(0.16, 0.92, 1.0),
		0.0, 0.0, 48.0, 4.5, 0.0, 0.72, 0.18, 0.26, 0.0
	)
	var mat_za_tower := _make_arch_mat(
		Color(0.06, 0.07, 0.17), Color(0.18, 0.12, 0.32),
		Color(0.16, 0.95, 1.0), Color(1.0, 0.34, 0.74),
		0.38, 1.35, 110.0, 4.0, 1.0, 0.42, 0.26, 0.28, 0.0
	)

	# Zone B: Scrap District materials (warmer amber/rust lighting, matte weathered walls)
	var mat_zb_scrap := _make_arch_mat(
		Color(0.11, 0.08, 0.09), Color(0.20, 0.13, 0.11),
		Color(1.0, 0.70, 0.26), Color(0.24, 0.76, 0.80),
		0.30, 1.10, 62.0, 3.2, 1.0, 0.86, 0.16, 0.14, 0.0
	)
	var mat_zb_salvage := _make_arch_mat(
		Color(0.09, 0.08, 0.11), Color(0.18, 0.13, 0.15),
		Color(1.0, 0.74, 0.28), Color(0.95, 0.48, 0.18),
		0.26, 1.05, 76.0, 3.8, 1.0, 0.84, 0.20, 0.14, 0.0
	)
	var mat_zb_rust := StandardMaterial3D.new()
	mat_zb_rust.albedo_color = Color(0.22, 0.13, 0.10)
	mat_zb_rust.metallic = 0.45
	mat_zb_rust.roughness = 0.78

	# Zone B Showcase (0.38..0.60): restrained, dirty, weathered 2040-2070 industrial/tenement look
	var mat_zb_sc_refinery := _make_arch_mat(
		Color(0.08, 0.07, 0.08), Color(0.16, 0.12, 0.11),
		Color(1.0, 0.64, 0.22), Color(0.92, 0.42, 0.14),
		0.22, 1.00, 64.0, 3.0, 1.0, 0.92, 0.24, 0.10, 0.0
	)
	var mat_zb_sc_tenement := _make_arch_mat(
		Color(0.10, 0.09, 0.09), Color(0.19, 0.15, 0.14),
		Color(1.0, 0.72, 0.28), Color(0.28, 0.78, 0.80),
		0.30, 1.05, 72.0, 3.2, 1.0, 0.90, 0.12, 0.10, 0.0
	)
	var mat_zb_sc_podium := _make_arch_mat(
		Color(0.07, 0.07, 0.08), Color(0.14, 0.12, 0.12),
		Color(1.0, 0.52, 0.18), Color(0.85, 0.36, 0.12),
		0.0, 0.0, 20.0, 3.4, 0.0, 0.94, 0.14, 0.08, 0.0
	)

	# Zone C: Battle District materials (scorched monoliths, dimmed red-orange flickering emergency windows)
	var mat_zc_battle := _make_arch_mat(
		Color(0.05, 0.05, 0.07), Color(0.12, 0.08, 0.10),
		Color(1.0, 0.24, 0.12), Color(1.0, 0.46, 0.14),
		0.12, 0.95, 86.0, 3.4, 1.0, 0.92, 0.14, 0.16, 3.5
	)
	var mat_zc_scorched := _make_arch_mat(
		Color(0.04, 0.04, 0.06), Color(0.10, 0.07, 0.09),
		Color(1.0, 0.20, 0.10), Color(0.95, 0.36, 0.12),
		0.06, 0.85, 78.0, 3.2, 1.0, 0.94, 0.18, 0.14, 4.2
	)

	# Distant Background Horizon material
	var mat_distant := _make_arch_mat(
		Color(0.05, 0.04, 0.11), Color(0.14, 0.09, 0.20),
		Color(1.0, 0.62, 0.26), Color(0.24, 0.78, 0.88),
		0.20, 0.82, 240.0, 10.0, 1.0, 0.55, 0.16, 0.24, 0.0
	)

	var mat_steel := StandardMaterial3D.new()
	mat_steel.albedo_color = Color(0.10, 0.11, 0.16)
	mat_steel.metallic = 0.55
	mat_steel.roughness = 0.48

	var mat_pipe := StandardMaterial3D.new()
	mat_pipe.albedo_color = Color(0.16, 0.13, 0.15)
	mat_pipe.metallic = 0.62
	mat_pipe.roughness = 0.42

	# Zone A batches
	var xforms_za_refinery: Array[Transform3D] = []
	var xforms_za_cooling: Array[Transform3D] = []
	var xforms_za_tower: Array[Transform3D] = []
	# Zone B batches
	var xforms_zb_settlement: Array[Transform3D] = []
	var xforms_zb_crane: Array[Transform3D] = []
	var xforms_zb_sc_refinery: Array[Transform3D] = []
	var xforms_zb_sc_tenement: Array[Transform3D] = []
	var xforms_zb_sc_podium: Array[Transform3D] = []
	# Zone C batches
	var xforms_zc_sheared: Array[Transform3D] = []
	var xforms_zc_tilted: Array[Transform3D] = []
	var xforms_zc_skeletal: Array[Transform3D] = []
	# Distant BG batches
	var xforms_bg_arcology: Array[Transform3D] = []
	var xforms_bg_megaspire: Array[Transform3D] = []

	# ---------------------------------------------------------
	# LAYER 1: Foreground Structures along TrackSpline (zoned A / B / C)
	# ---------------------------------------------------------
	var fg_samples: int = 60
	for i in range(fg_samples):
		var frac: float = float(i) / float(fg_samples)
		var zone: int = _zone_from_frac(frac)
		var f: Dictionary = _spline.sample_track(frac * _spline.loop_length)
		for side: float in [-1.0, 1.0]:
			if side > 0.0 and i % 3 == 1:
				continue
			var rx: float = rng.randf_range(6.5, 11.5)
			var rz: float = rng.randf_range(6.5, 11.5)
			var foot_r: float = maxf(rx, rz)
			var dist_out: float = rng.randf_range(34.0, 60.0)
			var pos3: Vector3 = f["pos"] + f["right"] * (side * dist_out)
			var pos2 := Vector2(pos3.x, pos3.z)
			if not _can_place(pos2, foot_r, 3.0):
				continue

			var rot_y: float = rng.randf_range(0.0, TAU)
			if zone == 0:
				var h: float = rng.randf_range(36.0, 58.0)
				_record_building(pos2, foot_r, h, 1, zone, frac)
				var roll: float = rng.randf()
				if roll < 0.40:
					xforms_za_refinery.append(_make_building_transform(pos2, rx, h, rz, rot_y))
				elif roll < 0.72:
					var c_r: float = rng.randf_range(6.0, 9.5)
					xforms_za_cooling.append(_make_building_transform(pos2, c_r, h * 1.06, c_r, rot_y))
				else:
					xforms_za_tower.append(_make_building_transform(pos2, rx, h * 1.15, rz, rot_y))
			elif zone == 1:
				var is_showcase: bool = (frac >= 0.38 and frac <= 0.60)
				if is_showcase:
					var h: float = rng.randf_range(30.0, 52.0)
					_record_building(pos2, foot_r, h, 1, zone, frac)
					var roll: float = rng.randf()
					if roll < 0.44:
						xforms_zb_sc_refinery.append(_make_building_transform(pos2, rx * 1.06, h, rz * 1.06, rot_y))
					elif roll < 0.84:
						xforms_zb_sc_tenement.append(_make_building_transform(pos2, rx * 1.08, h * 1.04, rz * 1.08, rot_y))
					else:
						xforms_zb_crane.append(_make_building_transform(pos2, rx * 0.88, h * 1.08, rz * 0.88, rot_y))
				else:
					# Outer Zone B: lower, dense cyborg settlements & gantry cranes
					var h: float = rng.randf_range(26.0, 44.0)
					_record_building(pos2, foot_r, h, 1, zone, frac)
					var roll: float = rng.randf()
					if roll < 0.68:
						xforms_zb_settlement.append(_make_building_transform(pos2, rx * 1.08, h, rz * 1.08, rot_y))
					else:
						xforms_zb_crane.append(_make_building_transform(pos2, rx * 0.85, h * 1.12, rz * 0.85, rot_y))
			else:
				# Zone C: Battle District damaged foreground ruins & skeletal frames
				var h: float = rng.randf_range(30.0, 52.0)
				_record_building(pos2, foot_r, h, 1, zone, frac)
				var roll: float = rng.randf()
				if roll < 0.36:
					xforms_zc_sheared.append(_make_building_transform(pos2, rx, h, rz, rot_y))
				elif roll < 0.70:
					xforms_zc_tilted.append(_make_tilted_building_transform(pos2, rx * 0.95, h, rz * 0.95, rot_y, rng))
				else:
					xforms_zc_skeletal.append(_make_building_transform(pos2, rx * 0.9, h * 0.95, rz * 0.9, rot_y))

	# ---------------------------------------------------------
	# LAYER 2: Midground Megastructures, Salvage Towers & War-Torn Skyscrapers
	# ---------------------------------------------------------
	for gx in range(-180, 340, 32):
		for gz in range(-340, 190, 32):
			var jx: float = float(gx) + rng.randf_range(-10.0, 10.0)
			var jz: float = float(gz) + rng.randf_range(-10.0, 10.0)
			var pos2 := Vector2(jx, jz)
			var d_track: float = _distance_to_track_xz(pos2)
			if d_track < 66.0 or d_track > 186.0:
				continue

			var rx: float = rng.randf_range(7.5, 13.5)
			var rz: float = rng.randf_range(7.5, 13.5)
			var foot_r: float = maxf(rx, rz)
			if not _can_place(pos2, foot_r, 3.8):
				continue

			var zone: int = _get_zone_for_pos(pos2)
			var rot_y: float = rng.randf_range(0.0, TAU)
			if zone == 0:
				var h: float = rng.randf_range(68.0, 132.0)
				_record_building(pos2, foot_r, h, 2, zone, 0.15)
				if rng.randf() < 0.24:
					xforms_za_refinery.append(_make_building_transform(pos2, rx, h * 0.65, rz, rot_y))
				else:
					xforms_za_tower.append(_make_building_transform(pos2, rx, h, rz, rot_y))
			elif zone == 1:
				var off_m: float = _spline.get_closest_offset(Vector3(pos2.x, 0.0, pos2.y))
				var frac_m: float = fposmod(off_m / maxf(_spline.loop_length, 1.0), 1.0)
				if frac_m >= 0.38 and frac_m <= 0.60:
					var h: float = rng.randf_range(44.0, 84.0)
					_record_building(pos2, foot_r, h, 2, zone, frac_m)
					var roll: float = rng.randf()
					if roll < 0.42:
						xforms_zb_sc_refinery.append(_make_building_transform(pos2, rx * 1.05, h * 0.88, rz * 1.05, rot_y))
					elif roll < 0.84:
						xforms_zb_sc_tenement.append(_make_building_transform(pos2, rx * 1.10, h, rz * 1.10, rot_y))
					else:
						xforms_zb_crane.append(_make_building_transform(pos2, rx * 0.90, h * 0.85, rz * 0.90, rot_y))
				else:
					# Outer Zone B: lower, denser scrap settlements & gantry cranes
					var h: float = rng.randf_range(38.0, 74.0)
					_record_building(pos2, foot_r, h, 2, zone, frac_m)
					var roll: float = rng.randf()
					if roll < 0.72:
						xforms_zb_settlement.append(_make_building_transform(pos2, rx * 1.12, h * 0.85, rz * 1.12, rot_y))
					else:
						xforms_zb_crane.append(_make_building_transform(pos2, rx * 0.9, h * 0.92, rz * 0.9, rot_y))
			else:
				# War-torn skyscrapers, tilted ruins, and collapsed skeletal frames
				var h: float = rng.randf_range(54.0, 114.0)
				_record_building(pos2, foot_r, h, 2, zone, 0.85)
				var roll: float = rng.randf()
				if roll < 0.38:
					xforms_zc_sheared.append(_make_building_transform(pos2, rx, h, rz, rot_y))
				elif roll < 0.72:
					xforms_zc_tilted.append(_make_tilted_building_transform(pos2, rx, h * 0.88, rz, rot_y, rng))
				else:
					xforms_zc_skeletal.append(_make_building_transform(pos2, rx * 0.92, h * 0.82, rz * 0.92, rot_y))

	# ---------------------------------------------------------
	# SHOWCASE GROUND-LEVEL STRUCTURAL PODIUMS & RUIN BASES (0.38..0.60 at GROUND_Y = -20.0)
	# ---------------------------------------------------------
	for s_i in range(28):
		var s_frac: float = lerpf(0.38, 0.60, float(s_i) / 27.0)
		var sf: Dictionary = _spline.sample_track(s_frac * _spline.loop_length)
		for side: float in [-1.0, 1.0]:
			var dist_out: float = rng.randf_range(40.0, 115.0)
			var pos3: Vector3 = sf["pos"] + sf["right"] * (side * dist_out)
			var pos2 := Vector2(pos3.x, pos3.z)
			var rx: float = rng.randf_range(11.0, 20.0)
			var rz: float = rng.randf_range(11.0, 20.0)
			var foot_r: float = maxf(rx, rz)
			if _distance_to_track_xz(pos2) < (TRACK_CLEARANCE + foot_r):
				continue
			if pos2.x > (-42.0 - foot_r) and pos2.x < (-19.0 + foot_r) and pos2.y > (-316.0 - foot_r) and pos2.y < (136.0 + foot_r):
				continue
			if pos2.x > (176.0 - foot_r) and pos2.x < (193.0 + foot_r) and pos2.y > (-316.0 - foot_r) and pos2.y < (136.0 + foot_r):
				continue
			var ph: float = rng.randf_range(6.0, 14.5)
			xforms_zb_sc_podium.append(_make_building_transform(pos2, rx, ph, rz, rng.randf_range(0.0, TAU)))

	# ---------------------------------------------------------
	# LAYER 3: Distant Silhouetted Mega-Towers & Arcologies framing the sunset horizon
	# ---------------------------------------------------------
	var center_xz := Vector2(70.0, -70.0)
	var bg_count: int = 54
	for i in range(bg_count):
		var ang: float = (float(i) / float(bg_count)) * TAU + rng.randf_range(-0.04, 0.04)
		var ring_r: float = rng.randf_range(245.0, 395.0)
		var pos2 := center_xz + Vector2(cos(ang), sin(ang)) * ring_r
		var rx: float = rng.randf_range(18.0, 34.0)
		var rz: float = rng.randf_range(18.0, 34.0)
		var foot_r: float = maxf(rx, rz)
		if not _can_place(pos2, foot_r, 8.0):
			continue

		var sunset_boost: float = 1.25 if pos2.y < -210.0 else 1.0
		var h: float = rng.randf_range(145.0, 265.0) * sunset_boost
		var rot_y: float = rng.randf_range(0.0, TAU)
		var xform := _make_building_transform(pos2, rx, h, rz, rot_y)
		if i % 2 == 0:
			xforms_bg_arcology.append(xform)
		else:
			xforms_bg_megaspire.append(xform)

	# Build MultiMeshInstance3D batches (all cast_shadow = false)
	_add_multimesh_batch("ZA_Refineries", _create_refinery_mesh(), mat_za_ind, xforms_za_refinery, 560.0, 0.75, false)
	_add_multimesh_batch("ZA_CoolingTowers", _create_cooling_tower_mesh(), mat_za_cool, xforms_za_cooling, 560.0, 0.75, false)
	_add_multimesh_batch("ZA_IndustrialTowers", _create_brutalist_industrial_tower_mesh(), mat_za_tower, xforms_za_tower, 620.0, 0.65, false)

	_add_multimesh_batch("ZB_SettlementMegablocks", _create_podium_mesh(), mat_zb_scrap, xforms_zb_settlement, 540.0, 0.70, false)
	_add_multimesh_batch("ZB_GantryCranes", _create_gantry_crane_mesh(), mat_zb_rust, xforms_zb_crane, 500.0, 0.65, false)
	_add_multimesh_batch("ZB_Showcase_Refineries", _create_detailed_refinery_mesh(), mat_zb_sc_refinery, xforms_zb_sc_refinery, 560.0, 0.75, false)
	_add_multimesh_batch("ZB_Showcase_Tenements", _create_tenement_megablock_mesh(), mat_zb_sc_tenement, xforms_zb_sc_tenement, 580.0, 0.75, false)
	_add_multimesh_batch("ZB_Showcase_GroundPodiums", _create_ground_podium_mesh(), mat_zb_sc_podium, xforms_zb_sc_podium, 500.0, 0.65, false)

	_add_multimesh_batch("ZC_ShearedTowers", _create_sheared_tower_mesh(), mat_zc_battle, xforms_zc_sheared, 580.0, 0.65, false)
	_add_multimesh_batch("ZC_TiltedRuins", _create_damaged_ruin_mesh(), mat_zc_battle, xforms_zc_tilted, 540.0, 0.65, false)
	_add_multimesh_batch("ZC_SkeletalFrames", _create_skeletal_frame_mesh(), mat_zc_scorched, xforms_zc_skeletal, 520.0, 0.60, false)

	_add_multimesh_batch("BG_Arcologies", _create_arcology_mesh(), mat_distant, xforms_bg_arcology, 0.0, 0.75, false)
	_add_multimesh_batch("BG_MegaSpires", _create_megaspire_mesh(), mat_distant, xforms_bg_megaspire, 0.0, 0.75, false)

	# Overhead Infrastructure (zone-aware bridges, broken bridges, pipes, cables)
	_build_overhead_infrastructure(rng, mat_steel, mat_pipe, mat_zc_scorched)


func _build_overhead_infrastructure(
	rng: RandomNumberGenerator,
	mat_steel: Material,
	mat_pipe: Material,
	mat_scorched: Material
) -> void:
	var bridge_xforms: Array[Transform3D] = []
	var broken_bridge_xforms: Array[Transform3D] = []
	var pipe_xforms: Array[Transform3D] = []
	var cable_spans: Array[Dictionary] = []

	var n: int = _placed_buildings.size()
	if n < 2:
		return

	var used_pairs: Dictionary = {}
	for i in range(n):
		var a: Dictionary = _placed_buildings[i]
		var pos_a: Vector2 = a["pos"]
		var top_a: float = a["top_y"]
		var rad_a: float = a["radius"]
		var zone_a: int = a["zone"]

		for j in range(i + 1, n):
			var b: Dictionary = _placed_buildings[j]
			var pos_b: Vector2 = b["pos"]
			var is_showcase_pair: bool = (a["frac"] >= 0.38 and a["frac"] <= 0.60) or (b["frac"] >= 0.38 and b["frac"] <= 0.60)
			var max_span: float = 124.0 if is_showcase_pair else 86.0
			var dist: float = pos_a.distance_to(pos_b)
			if dist < 24.0 or dist > max_span:
				continue

			var rad_b: float = b["radius"]
			if dist <= (rad_a + rad_b + 6.0):
				continue

			var pair_key: String = "%d_%d" % [i, j]
			if used_pairs.has(pair_key):
				continue

			var top_b: float = b["top_y"]
			var min_top: float = minf(top_a, top_b)
			var req_min_y: float = _required_clearance_y_along_segment(pos_a, pos_b)
			var zone_b: int = b["zone"]
			var zone: int = maxi(zone_a, zone_b)

			# Zone C: Broken / snapped sky-bridge stubs anchored to each building
			if zone == 2 and broken_bridge_xforms.size() < 18 and dist <= 74.0:
				var bridge_y: float = minf(min_top - 6.0, maxf(req_min_y + 2.0, 17.5))
				if bridge_y >= req_min_y and bridge_y <= min_top - 4.0:
					var stub_a: Vector2 = pos_a.lerp(pos_b, rng.randf_range(0.32, 0.42))
					var stub_b: Vector2 = pos_b.lerp(pos_a, rng.randf_range(0.28, 0.38))
					broken_bridge_xforms.append(_make_span_transform(pos_a, stub_a, bridge_y, 1.0, 1.0))
					broken_bridge_xforms.append(_make_span_transform(pos_b, stub_b, bridge_y - 0.6, 1.0, 1.0))
					used_pairs[pair_key] = true
					continue

			# Zone A & B: Intact sky-bridges
			if zone < 2 and bridge_xforms.size() < 22 and dist <= 74.0:
				var bridge_y: float = minf(min_top - 6.0, maxf(req_min_y + 2.0, 17.5))
				if bridge_y >= req_min_y and bridge_y <= min_top - 4.0:
					bridge_xforms.append(_make_span_transform(pos_a, pos_b, bridge_y, 1.0, 1.0))
					used_pairs[pair_key] = true
					continue

			# Rusted pipe bridges: dense in Zone A and 0.38..0.60 showcase
			if zone < 2 and pipe_xforms.size() < 36 and (a["layer"] == 1 or b["layer"] == 1):
				if zone == 0 or is_showcase_pair or rng.randf() < 0.35:
					var pipe_y: float = minf(min_top - 1.5, maxf(req_min_y + 1.5, 16.5))
					if pipe_y >= req_min_y and pipe_y <= min_top - 1.0:
						pipe_xforms.append(_make_span_transform(pos_a, pos_b, pipe_y, 1.0, 1.0))
						used_pairs[pair_key] = true
						continue

			# Catenary cables & heavy showcase cable bundles
			var cable_chance: float = 1.0 if (zone == 0 or is_showcase_pair) else (0.35 if zone == 1 else 0.12)
			if cable_spans.size() < 68 and rng.randf() < cable_chance:
				var attach_y: float = min_top - rng.randf_range(2.0, 5.0)
				var sag: float = clampf(dist * 0.085, 2.4, 7.0)
				if (attach_y - sag) >= req_min_y:
					var hw: float = 0.21 if is_showcase_pair else 0.10
					cable_spans.append({
						"a": Vector3(pos_a.x, attach_y, pos_a.y),
						"b": Vector3(pos_b.x, attach_y, pos_b.y),
						"sag": sag,
						"half_w": hw,
					})
					if is_showcase_pair and (attach_y - 1.2 - sag * 1.15) >= req_min_y:
						cable_spans.append({
							"a": Vector3(pos_a.x, attach_y - 1.2, pos_a.y),
							"b": Vector3(pos_b.x, attach_y - 1.2, pos_b.y),
							"sag": sag * 1.15,
							"half_w": 0.16,
						})
					used_pairs[pair_key] = true

	if bridge_xforms.size() > 0:
		_add_multimesh_batch("INFRA_SkyBridges", _create_skybridge_mesh(), mat_steel, bridge_xforms, 360.0, 0.65, false)
	if broken_bridge_xforms.size() > 0:
		_add_multimesh_batch("INFRA_BrokenBridges", _create_skybridge_mesh(), mat_scorched, broken_bridge_xforms, 360.0, 0.60, false)
	if pipe_xforms.size() > 0:
		_add_multimesh_batch("INFRA_IndustrialPipes", _create_pipe_bridge_mesh(), mat_pipe, pipe_xforms, 340.0, 0.65, false)
	if cable_spans.size() > 0:
		_cables_mi = MeshInstance3D.new()
		_cables_mi.name = "INFRA_CatenaryCables"
		_cables_mi.mesh = _build_combined_cables_mesh(cable_spans)
		_cables_mi.material_override = mat_steel
		_cables_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_cables_mi.visibility_range_end = 280.0
		add_child(_cables_mi)


func _zone_from_frac(frac: float) -> int:
	var f: float = fposmod(frac, 1.0)
	if f < 0.34:
		return 0
	elif f < 0.67:
		return 1
	return 2


func _get_zone_for_pos(pos2: Vector2) -> int:
	var off: float = _spline.get_closest_offset(Vector3(pos2.x, 0.0, pos2.y))
	var frac: float = off / maxf(_spline.loop_length, 1.0)
	return _zone_from_frac(frac)


func _record_building(pos2: Vector2, foot_r: float, height: float, layer: int, zone: int, frac: float = 0.0) -> void:
	_placed_buildings.append({
		"pos": pos2,
		"radius": foot_r,
		"top_y": GROUND_Y + height * 0.82,
		"layer": layer,
		"zone": zone,
		"frac": frac,
	})


func _required_clearance_y_along_segment(a: Vector2, b: Vector2) -> float:
	var min_y: float = 14.5
	var steps: int = 8
	for s in range(steps + 1):
		var t: float = float(s) / float(steps)
		var p: Vector2 = a.lerp(b, t)
		var off: float = _spline.get_closest_offset(Vector3(p.x, 0.0, p.y))
		var tp: Vector3 = _spline.curve.sample_baked(off, true)
		var d_track: float = Vector2(p.x - tp.x, p.y - tp.z).length()
		if d_track < 15.0:
			min_y = maxf(min_y, tp.y + 15.5)
		if absf(p.x - (-24.0)) < 6.0 and p.y >= -312.0 and p.y <= 115.0:
			min_y = maxf(min_y, 19.5)
	return min_y


func _make_span_transform(a: Vector2, b: Vector2, y: float, scale_x: float, scale_y: float) -> Transform3D:
	var p0 := Vector3(a.x, y, a.y)
	var p1 := Vector3(b.x, y, b.y)
	var mid := (p0 + p1) * 0.5
	var dir := p1 - p0
	var length: float = maxf(dir.length(), 0.1)
	var fwd := dir / length
	var up := Vector3.UP
	var right := fwd.cross(up).normalized()
	if right.length_squared() < 0.0001:
		right = Vector3.RIGHT
	var basis := Basis(right * scale_x, up * scale_y, fwd * length)
	return Transform3D(basis, mid)


func _make_building_transform(pos2: Vector2, rx: float, height: float, rz: float, rot_y: float) -> Transform3D:
	var basis := Basis(Vector3.UP, rot_y).scaled(Vector3(rx, height + 0.4, rz))
	return Transform3D(basis, Vector3(pos2.x, GROUND_Y - 0.4, pos2.y))


func _make_tilted_building_transform(
	pos2: Vector2,
	rx: float,
	height: float,
	rz: float,
	rot_y: float,
	rng: RandomNumberGenerator
) -> Transform3D:
	var tilt_x: float = rng.randf_range(-0.14, 0.14)
	var tilt_z: float = rng.randf_range(-0.14, 0.14)
	var basis := Basis(Vector3.UP, rot_y) * Basis(Vector3.RIGHT, tilt_x) * Basis(Vector3.FORWARD, tilt_z)
	basis = basis.scaled(Vector3(rx, height, rz))
	# Embed base 2.2m into GROUND_Y so tilted corners never float above -20.0
	return Transform3D(basis, Vector3(pos2.x, GROUND_Y - 2.2, pos2.y))


func _can_place(pos2: Vector2, radius: float, min_spacing: float) -> bool:
	if _distance_to_track_xz(pos2) < (TRACK_CLEARANCE + radius):
		return false

	if pos2.x > (-42.0 - radius) and pos2.x < (-19.0 + radius) and pos2.y > (-316.0 - radius) and pos2.y < (136.0 + radius):
		return false

	if pos2.x > (176.0 - radius) and pos2.x < (193.0 + radius) and pos2.y > (-316.0 - radius) and pos2.y < (136.0 + radius):
		return false

	for b: Dictionary in _placed_buildings:
		var bp: Vector2 = b["pos"]
		var br: float = b["radius"]
		if pos2.distance_to(bp) < (radius + br + min_spacing):
			return false

	return true


func _distance_to_track_xz(pos2: Vector2) -> float:
	var off: float = _spline.get_closest_offset(Vector3(pos2.x, 0.0, pos2.y))
	var pt: Vector3 = _spline.curve.sample_baked(off, true)
	return Vector2(pos2.x - pt.x, pos2.y - pt.z).length()


func _add_multimesh_batch(
	batch_name: String,
	mesh: Mesh,
	mat: Material,
	xforms: Array[Transform3D],
	vis_range_end: float,
	mobile_ratio: float,
	cast_shadows: bool
) -> void:
	if xforms.is_empty():
		return
	var mmi := MultiMeshInstance3D.new()
	mmi.name = batch_name
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in range(xforms.size()):
		mm.set_instance_transform(i, xforms[i])
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.visibility_range_end = vis_range_end
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
	_layer_multimeshes.append({
		"mmi": mmi,
		"full_count": xforms.size(),
		"mobile_ratio": mobile_ratio,
	})


func _make_arch_mat(
	base: Color,
	top: Color,
	win_a: Color,
	win_b: Color,
	win_density: float,
	win_emission: float,
	grad_max: float,
	panel_sz: float,
	enable_win: float,
	weathering: float,
	metallic_amt: float,
	rim_amt: float,
	flicker_spd: float
) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_ARCH
	m.set_shader_parameter("base_color", base)
	m.set_shader_parameter("top_color", top)
	m.set_shader_parameter("window_color_a", win_a)
	m.set_shader_parameter("window_color_b", win_b)
	m.set_shader_parameter("window_density", win_density)
	m.set_shader_parameter("window_emission", win_emission)
	m.set_shader_parameter("height_grad_max", grad_max)
	m.set_shader_parameter("height_grad_min", GROUND_Y)
	m.set_shader_parameter("panel_size", panel_sz)
	m.set_shader_parameter("enable_windows", enable_win)
	m.set_shader_parameter("weathering_strength", weathering)
	m.set_shader_parameter("metallic_amount", metallic_amt)
	m.set_shader_parameter("rim_strength", rim_amt)
	m.set_shader_parameter("flicker_speed", flicker_spd)
	return m


# ==============================================================================
# PROCEDURAL NORMALIZED ARCHITECTURAL MESHES (Base at y = 0.0, Top at y = 1.0)
# ==============================================================================

func _create_refinery_mesh() -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 1.0, "rz": 0.92},
		{"y": 0.42, "rx": 0.98, "rz": 0.90},
		{"y": 0.46, "rx": 0.78, "rz": 0.74},
		{"y": 0.76, "rx": 0.74, "rz": 0.70},
		{"y": 0.80, "rx": 0.44, "rz": 0.44},
		{"y": 1.0, "rx": 0.36, "rz": 0.36},
	], 4, true, true)


func _create_cooling_tower_mesh() -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 1.0, "rz": 1.0},
		{"y": 0.25, "rx": 0.82, "rz": 0.82},
		{"y": 0.55, "rx": 0.66, "rz": 0.66},
		{"y": 0.78, "rx": 0.62, "rz": 0.62},
		{"y": 0.94, "rx": 0.72, "rz": 0.72},
		{"y": 1.0, "rx": 0.78, "rz": 0.78},
	], 14, true, true)


func _create_podium_mesh() -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 1.0, "rz": 1.0},
		{"y": 0.52, "rx": 0.96, "rz": 0.96},
		{"y": 0.56, "rx": 0.80, "rz": 0.80},
		{"y": 0.84, "rx": 0.80, "rz": 0.80},
		{"y": 0.88, "rx": 0.92, "rz": 0.92},
		{"y": 1.0, "rx": 0.86, "rz": 0.86},
	], 6, true, true)


func _create_megastructure_mesh() -> ArrayMesh:
	return HumanoidMeshBuilder.build_loft([
		{"y": 0.0, "rx": 1.0, "rz": 0.86},
		{"y": 0.36, "rx": 0.96, "rz": 0.84},
		{"y": 0.40, "rx": 0.84, "rz": 0.76},
		{"y": 0.72, "rx": 0.82, "rz": 0.74},
		{"y": 0.76, "rx": 0.66, "rz": 0.60},
		{"y": 0.96, "rx": 0.62, "rz": 0.56},
		{"y": 1.0, "rx": 0.42, "rz": 0.38},
	], 4, true, true)


func _create_gantry_crane_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Twin A-frame legs rooted at y=0.0
	_add_axis_box(st, Vector3(-0.85, 0.0, -0.45), Vector3(-0.55, 0.88, -0.15))
	_add_axis_box(st, Vector3(0.55, 0.0, -0.45), Vector3(0.85, 0.88, -0.15))
	_add_axis_box(st, Vector3(-0.85, 0.0, 0.15), Vector3(-0.55, 0.88, 0.45))
	_add_axis_box(st, Vector3(0.55, 0.0, 0.15), Vector3(0.85, 0.88, 0.45))
	# Crossbeams & cantilevered salvage boom
	_add_axis_box(st, Vector3(-0.90, 0.42, -0.48), Vector3(0.90, 0.48, 0.48))
	_add_axis_box(st, Vector3(-0.95, 0.84, -0.52), Vector3(1.15, 0.94, 0.52))
	# Upper counterweight & mast
	_add_axis_box(st, Vector3(-0.25, 0.94, -0.25), Vector3(0.25, 1.00, 0.25))
	st.generate_normals()
	return st.commit()


func _create_sheared_tower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Lower intact shaft (0..0.52)
	_add_axis_box(st, Vector3(-0.90, 0.0, -0.84), Vector3(0.90, 0.52, 0.84))
	# Jagged sheared upper section (0.52..1.0)
	var b0 := Vector3(-0.82, 0.52, -0.76)
	var b1 := Vector3(0.82, 0.52, -0.76)
	var b2 := Vector3(0.82, 0.52, 0.76)
	var b3 := Vector3(-0.82, 0.52, 0.76)
	var t0 := Vector3(-0.72, 1.00, -0.64)
	var t1 := Vector3(0.68, 0.68, -0.62)
	var t2 := Vector3(0.66, 0.60, 0.64)
	var t3 := Vector3(-0.70, 0.88, 0.62)
	_add_box_frustum(st, b0, b1, b2, b3, t0, t1, t2, t3)
	st.generate_normals()
	return st.commit()


func _create_skeletal_frame_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 4 corner structural columns
	var corners: Array = [
		Vector2(-0.78, -0.72),
		Vector2(0.78, -0.72),
		Vector2(0.78, 0.72),
		Vector2(-0.78, 0.72),
	]
	for c: Vector2 in corners:
		_add_axis_box(st, Vector3(c.x - 0.12, 0.0, c.y - 0.12), Vector3(c.x + 0.12, 1.0, c.y + 0.12))
	# Exposed floor slabs
	for y_lvl: float in [0.0, 0.24, 0.48, 0.72, 0.90]:
		var shrink: float = y_lvl * 0.12
		_add_axis_box(st, Vector3(-0.82 + shrink, y_lvl, -0.76 + shrink), Vector3(0.82 - shrink, y_lvl + 0.04, 0.76 - shrink))
	st.generate_normals()
	return st.commit()


func _create_damaged_ruin_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var b0 := Vector3(-0.92, 0.0, -0.82)
	var b1 := Vector3(0.92, 0.0, -0.82)
	var b2 := Vector3(0.92, 0.0, 0.82)
	var b3 := Vector3(-0.92, 0.0, 0.82)

	var t0 := Vector3(-0.78, 0.86, -0.70)
	var t1 := Vector3(0.84, 0.54, -0.68)
	var t2 := Vector3(0.82, 0.44, 0.72)
	var t3 := Vector3(-0.80, 0.72, 0.70)

	_add_box_frustum(st, b0, b1, b2, b3, t0, t1, t2, t3)

	var cols: Array = [
		[Vector2(-0.74, -0.68), 0.14, 1.00],
		[Vector2(0.76, -0.66), 0.12, 0.88],
		[Vector2(-0.74, 0.68), 0.13, 0.94],
		[Vector2(0.72, 0.66), 0.12, 0.74],
	]
	for c: Array in cols:
		var cp: Vector2 = c[0]
		var r: float = c[1]
		var ch: float = c[2]
		_add_axis_box(st, Vector3(cp.x - r, 0.0, cp.y - r), Vector3(cp.x + r, ch, cp.y + r))

	st.generate_normals()
	return st.commit()


func _create_brutalist_industrial_tower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat-topped stepped brutalist tower (no pointy cone!)
	_add_axis_box(st, Vector3(-0.92, 0.0, -0.84), Vector3(0.92, 0.48, 0.84))
	_add_axis_box(st, Vector3(-0.78, 0.48, -0.72), Vector3(0.78, 0.86, 0.72))
	_add_axis_box(st, Vector3(-0.64, 0.86, -0.58), Vector3(0.46, 0.94, 0.58))
	# Rooftop HVAC cluster, coolant tank & comms mast
	_add_axis_box(st, Vector3(-0.48, 0.94, -0.38), Vector3(-0.10, 0.98, 0.12))
	_add_axis_box(st, Vector3(0.10, 0.86, -0.44), Vector3(0.56, 0.95, 0.04))
	_add_axis_box(st, Vector3(0.32, 0.95, 0.24), Vector3(0.37, 1.00, 0.29))
	st.generate_normals()
	return st.commit()


func _create_arcology_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Flat-topped stepped brutalist mega-arcology (no pointy cone!)
	_add_axis_box(st, Vector3(-1.0, 0.0, -0.94), Vector3(1.0, 0.34, 0.94))
	_add_axis_box(st, Vector3(-0.84, 0.34, -0.78), Vector3(0.84, 0.68, 0.78))
	_add_axis_box(st, Vector3(-0.68, 0.68, -0.62), Vector3(0.68, 0.90, 0.62))
	# Asymmetric rooftop superstructure, twin HVAC blocks & crane/antenna
	_add_axis_box(st, Vector3(-0.54, 0.90, -0.44), Vector3(0.18, 0.97, 0.36))
	_add_axis_box(st, Vector3(0.24, 0.90, -0.32), Vector3(0.56, 0.95, 0.24))
	_add_axis_box(st, Vector3(-0.36, 0.97, -0.22), Vector3(-0.30, 1.00, -0.16))
	st.generate_normals()
	return st.commit()


func _create_megaspire_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Stepped/sheared brutalist twin-wing monolith (no pointy cone!)
	_add_axis_box(st, Vector3(-0.92, 0.0, -0.82), Vector3(0.92, 0.44, 0.82))
	_add_axis_box(st, Vector3(-0.76, 0.44, -0.70), Vector3(0.22, 0.92, 0.70))
	_add_axis_box(st, Vector3(0.24, 0.44, -0.64), Vector3(0.76, 0.78, 0.56))
	# Exposed rooftop truss crown & crane boom
	_add_axis_box(st, Vector3(-0.62, 0.92, -0.52), Vector3(0.12, 0.96, 0.42))
	_add_axis_box(st, Vector3(-0.44, 0.96, -0.12), Vector3(0.46, 0.99, -0.02))
	_add_axis_box(st, Vector3(-0.30, 0.96, 0.14), Vector3(-0.24, 1.00, 0.20))
	st.generate_normals()
	return st.commit()


func _create_skybridge_mesh() -> ArrayMesh:
	return ProceduralMeshLib.create_chamfered_deck(2.8, 2.4, 1.0, 0.45)


func _create_pipe_bridge_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides: int = 8
	var r: float = 0.56
	# Twin heavy rusted pipes
	for offset_x: float in [-0.85, 0.85]:
		for i in range(sides):
			var a0: float = TAU * float(i) / float(sides)
			var a1: float = TAU * float(i + 1) / float(sides)
			var p00 := Vector3(offset_x + cos(a0) * r, sin(a0) * r, -0.5)
			var p01 := Vector3(offset_x + cos(a1) * r, sin(a1) * r, -0.5)
			var p10 := Vector3(offset_x + cos(a0) * r, sin(a0) * r, 0.5)
			var p11 := Vector3(offset_x + cos(a1) * r, sin(a1) * r, 0.5)
			_add_quad_st(st, p00, p01, p11, p10)
	# Steel truss frame & cross-ties
	_add_axis_box(st, Vector3(-1.45, -0.78, -0.5), Vector3(-1.30, -0.62, 0.5))
	_add_axis_box(st, Vector3(1.30, -0.78, -0.5), Vector3(1.45, -0.62, 0.5))
	_add_axis_box(st, Vector3(-1.45, 0.68, -0.5), Vector3(-1.30, 0.84, 0.5))
	_add_axis_box(st, Vector3(1.30, 0.68, -0.5), Vector3(1.45, 0.84, 0.5))
	for z_rib: float in [-0.35, 0.0, 0.35]:
		_add_axis_box(st, Vector3(-1.45, -0.76, z_rib - 0.025), Vector3(1.45, -0.64, z_rib + 0.025))
		_add_axis_box(st, Vector3(-1.45, 0.70, z_rib - 0.025), Vector3(1.45, 0.82, z_rib + 0.025))
	st.generate_normals()
	return st.commit()


func _create_detailed_refinery_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Main stepped industrial boiler hall
	_add_axis_box(st, Vector3(-0.92, 0.0, -0.82), Vector3(0.76, 0.46, 0.82))
	# Upper distillation / cracker deck
	_add_axis_box(st, Vector3(-0.74, 0.46, -0.64), Vector3(0.46, 0.78, 0.64))
	# Catwalk ledges
	_add_axis_box(st, Vector3(-1.02, 0.42, -0.90), Vector3(0.84, 0.45, 0.90))
	_add_axis_box(st, Vector3(-0.82, 0.74, -0.72), Vector3(0.54, 0.77, 0.72))
	# Twin industrial silos on +X flank
	_add_axis_box(st, Vector3(0.56, 0.0, -0.72), Vector3(0.98, 0.82, -0.18))
	_add_axis_box(st, Vector3(0.56, 0.0, 0.18), Vector3(0.98, 0.76, 0.72))
	# External pipe stacks & smokestack exhausts
	_add_axis_box(st, Vector3(-0.56, 0.78, -0.46), Vector3(-0.28, 1.00, -0.18))
	_add_axis_box(st, Vector3(-0.12, 0.78, 0.18), Vector3(0.16, 0.96, 0.46))
	_add_axis_box(st, Vector3(-0.96, 0.12, -0.20), Vector3(-0.82, 0.88, 0.20))
	st.generate_normals()
	return st.commit()


func _create_tenement_megablock_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Main brutalist tenement core
	_add_axis_box(st, Vector3(-0.86, 0.0, -0.80), Vector3(0.86, 0.84, 0.80))
	# Asymmetric broken / stepped upper housing wing
	_add_axis_box(st, Vector3(-0.82, 0.84, -0.74), Vector3(0.22, 0.93, 0.44))
	# Staggered cantilevered balconies
	_add_axis_box(st, Vector3(-0.98, 0.24, -0.68), Vector3(0.98, 0.28, 0.68))
	_add_axis_box(st, Vector3(-0.96, 0.46, -0.58), Vector3(0.96, 0.50, 0.76))
	_add_axis_box(st, Vector3(-0.94, 0.68, -0.72), Vector3(0.94, 0.72, 0.56))
	# Exposed structural corner frame columns
	for cx: float in [-0.88, 0.88]:
		for cz: float in [-0.82, 0.82]:
			_add_axis_box(st, Vector3(cx - 0.10, 0.0, cz - 0.10), Vector3(cx + 0.10, 0.90, cz + 0.10))
	# Rooftop water tank, HVAC duct cluster, shack, and crane/antenna array
	_add_axis_box(st, Vector3(0.30, 0.84, 0.20), Vector3(0.72, 0.96, 0.62))
	_add_axis_box(st, Vector3(0.22, 0.84, -0.58), Vector3(0.68, 0.91, -0.16))
	_add_axis_box(st, Vector3(-0.74, 0.93, 0.10), Vector3(-0.28, 0.97, 0.42))
	_add_axis_box(st, Vector3(-0.48, 0.93, -0.44), Vector3(-0.42, 1.00, -0.38))
	_add_axis_box(st, Vector3(-0.46, 0.97, -0.43), Vector3(0.18, 0.99, -0.39))
	st.generate_normals()
	return st.commit()


func _create_ground_podium_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_axis_box(st, Vector3(-1.0, 0.0, -0.95), Vector3(1.0, 0.55, 0.95))
	_add_axis_box(st, Vector3(-0.82, 0.55, -0.76), Vector3(0.45, 0.86, 0.72))
	_add_axis_box(st, Vector3(0.48, 0.55, -0.68), Vector3(0.86, 1.0, 0.48))
	st.generate_normals()
	return st.commit()


func _build_combined_cables_mesh(spans: Array[Dictionary]) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs: int = 10

	for span: Dictionary in spans:
		var a: Vector3 = span["a"]
		var b: Vector3 = span["b"]
		var sag: float = span["sag"]
		var half_w: float = span.get("half_w", 0.10)
		var dir_xz := Vector2(b.x - a.x, b.z - a.z).normalized()
		var side := Vector3(-dir_xz.y, 0.0, dir_xz.x) * half_w

		for s in range(segs):
			var t0: float = float(s) / float(segs)
			var t1: float = float(s + 1) / float(segs)
			var p0: Vector3 = a.lerp(b, t0)
			var p1: Vector3 = a.lerp(b, t1)
			p0.y -= sag * 4.0 * t0 * (1.0 - t0)
			p1.y -= sag * 4.0 * t1 * (1.0 - t1)

			_add_quad_st(st, p0 - side, p0 + side, p1 + side, p1 - side)
			_add_quad_st(st, p0 + side, p0 - side, p1 - side, p1 + side)
			_add_quad_st(st, p0 - Vector3(0.0, half_w, 0.0), p0 + Vector3(0.0, half_w, 0.0), p1 + Vector3(0.0, half_w, 0.0), p1 - Vector3(0.0, half_w, 0.0))
			_add_quad_st(st, p0 + Vector3(0.0, half_w, 0.0), p0 - Vector3(0.0, half_w, 0.0), p1 - Vector3(0.0, half_w, 0.0), p1 + Vector3(0.0, half_w, 0.0))

	st.generate_normals()
	return st.commit()


func _add_box_frustum(
	st: SurfaceTool,
	b0: Vector3, b1: Vector3, b2: Vector3, b3: Vector3,
	t0: Vector3, t1: Vector3, t2: Vector3, t3: Vector3
) -> void:
	_add_quad_st(st, b0, b1, t1, t0)
	_add_quad_st(st, b1, b2, t2, t1)
	_add_quad_st(st, b2, b3, t3, t2)
	_add_quad_st(st, b3, b0, t0, t3)
	_add_quad_st(st, t0, t1, t2, t3)


func _add_axis_box(st: SurfaceTool, vmin: Vector3, vmax: Vector3) -> void:
	var b0 := Vector3(vmin.x, vmin.y, vmin.z)
	var b1 := Vector3(vmax.x, vmin.y, vmin.z)
	var b2 := Vector3(vmax.x, vmin.y, vmax.z)
	var b3 := Vector3(vmin.x, vmin.y, vmax.z)
	var t0 := Vector3(vmin.x, vmax.y, vmin.z)
	var t1 := Vector3(vmax.x, vmax.y, vmin.z)
	var t2 := Vector3(vmax.x, vmax.y, vmax.z)
	var t3 := Vector3(vmin.x, vmax.y, vmax.z)
	_add_box_frustum(st, b0, b1, b2, b3, t0, t1, t2, t3)


func _add_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3) -> void:
	st.add_vertex(p0)
	st.add_vertex(p1)
	st.add_vertex(p2)
	st.add_vertex(p0)
	st.add_vertex(p2)
	st.add_vertex(p3)
